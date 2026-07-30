#Copyright 2019 Picis Clinical Solutions, Inc. (hereinafter referred to as “PulseCheck”). - All rights reserved.
#
#Login library
#
#Not to be confused with the authentication routines in IBEX::AUTH which are used AFTER you have a cookie,
#this package provides the core routines for determining IF a user is authenticated using one of several
#external means. This library does not set a cookie because that may not be the correct action to perform (i.e. signature PIN)
#
#This library is made up of several classes, a couple of which are abstract base classes
#that are usually not meant to be substantiated directly.
#
#The paradigm here are classes that inherit from the base classes, sometimes overload the new()
#method and provide a login() method appropriate to the type of login they are performing.
#
#If you are just trying to login with a password, the convience class IBEX::LOGIN provides a hiearchial login that uses
#the three password based login methods as a one-stop shop.
use IBEX::die_handler;

package IBEX::_LOGIN::USER_LOOKUP;
use strict;

use IBEX::DB;
use IBEX::Time;

use constant {
  LOGIN_AUTH => 'A',
  
  PWD_AUTH => 'Y',
  BIO_AUTH => 'Z',
};

use constant AUTH_TYPE => PWD_AUTH();

#This package authenticates the credentials provided to determine if the specified user can login or not.
#A single instance of this object can authenticate one user at a time due to site constraints.
#
#This is an abstract base class to several super classes that do not know the drs.num user number until they look it up
#You should probably not create an instance of this class directly
#
#This class can and does throw exceptions.
use constant {
  LOGIN_FAILED         => "Login failed\n",
  MISSING_PASSWORD     => "No password supplied\n",
  RETRY_LIMIT_EXCEEDED => "Password retry limit exceeded.\n"
  . "Please contact your system administrator/super user.\n"
  . "Due to security restrictions, the Picis support line cannot reset your password.\n",
};

our (%site_info, %drs_info) = ();

#0: $class
#1: $user number (drs.num)
#2: $db database handle converted to IBEX::DB
sub new {
  my ( $class, $user ) = @_;
  my $db = IBEX::DB->allocate( pop );

  if ( !$user || $user =~ /\D/ ) { die( "Invalid user\n" ); }

  my $self = bless( {}, $class );

  unless (exists $drs_info{$user}) {
    my $drs = $db->select_row("SELECT * FROM drs WHERE num=? AND status='A'", $user);
    if ( !$drs->{ 'num' } ) { die( "Active user $user not found\n" ); }
    if ( $drs->{ 'ordonly' } eq 'Y') {
      die( "Ordering-only users are prohibited from logging in\n" );
    }
    $drs_info{$user} = $drs;
  }
  $user = $drs_info{$user};

  my $site_info = $self->site_info( $user->{ 'site' }, $db );

  if ( $user->{ 'ctr' } >= $site_info->{ 'retry' } ) {
    require IBEX::Event;
    my $event_reason = $user->{ 'ctr' } . ' failed login attempts';
    IBEX::Event::log( $user->{'num'}, $user->{ 'site' },
                      'lib52', 'Q', 0, 0, $event_reason );
    die RETRY_LIMIT_EXCEEDED;
  }

  %{ $self } = ( user => $user, db => $db, site => $site_info );
  $self;
}

sub login { die( "Un-implemented\n" ); }    #abstract method

#lookup org info
#0: $self
#1: $site number
#2: $db handle
#3: Flag indicating whether this request is for a biometrics login, which should
#   ignore site status.
sub site_info {
  my ( $self, $site, $db, $for_biometrics ) = @_;

  die "Invalid site $site\n"
    if $site =~ /\D/ || $site > 255 || $site < 1 || !$site;

  unless (exists $site_info{$site}) {
    my $sql = 'SELECT * FROM org WHERE site=?' . (!$for_biometrics ? " AND status='A'" : '');
    my $org = $db->select_row( $sql, $site );

    if ( !$org->{ 'site' } ) { die( "No valid site found\n" ); }

    unless ($site == 1) {
      my $bio = $db->select_row('SELECT bio_ip,bio_port FROM org WHERE site=?', 1);
      @{$org}{'bio_ip','bio_port'} = @{$bio}{'bio_ip','bio_port'};
    }

    $site_info{$site} = $org;
 }

 return $site_info{$site};
}

#get the value of a setting from the org table
#0: $self
#1: column to get
sub get_site_setting {
  my ($self, $setting_to_get) = @_;

  return $self->{ 'site' }->{ $setting_to_get };
}

#decode a hex encoded string into binary
#0: $self
#1: hex encoded string
sub hex_decode {
  my ($self, $hex_string) = @_;

  my $return_value;
  my $i;
  for ( $i = 0; $i < length( $hex_string ); $i += 2 ) {
    $return_value .= chr( hex( substr( $hex_string, $i, 2 ) ) );
  }

  return $return_value;
}

#audit a successful login
sub login_audit {
  my $self = shift;

  my $user = $self->{ 'user' }->{ 'num' };
  my $db   = $self->{'db'};

  ## determine if we're logging in (coming from ibex24) or authenticating
  my ($auth_type, $reason);  
  if ($IBEX::AUTH::GLPAGE eq 'ibex24') {
    $auth_type = LOGIN_AUTH;
    my $now  = time();
    $db->execute("UPDATE drs SET ctr=?, lastlogin=? WHERE num=?", 0, $now, $user);
  }
  else {
    $reason = IBEX::LOGIN::KNOWN_AUTH_PAGES()->{$IBEX::AUTH::GLPAGE};
    $auth_type = $self->AUTH_TYPE();
    ## reset ctr only if not biometric authentication
    if ($self->isa('IBEX::LOGIN::LDAP') || $self->isa('IBEX::LOGIN::CRYPT')) {
      $db->execute("UPDATE drs SET ctr=? WHERE num=?", 0, $user);
    }
  }
  
  require IBEX::Event;
  IBEX::Event::log($user, $self->{'user'}->{'site'}, $IBEX::AUTH::GLPAGE, $auth_type, 0, 0, $reason);

  return;
}

#Abstract Base package inheriting from IBEX::LOGIN.
#Converts a login id of one of several types to a drs.num
#You should not create an instance of this class directly
package IBEX::_LOGIN::BY_TYPE;
use strict;

use base('IBEX::_LOGIN::USER_LOOKUP');

use IBEX::DB;

use constant {
  LOGIN_NUM     => 0,
  LOGIN_ID      => 1,
  LOGIN_HOSPID  => 2,
  LOGIN_HOSPID2 => 3,
  LOGIN_DOMAIN  => 4,
  LOGIN_LDAP    => 5,
};

#0: $class
#1: user id
#2: user id type for above id
#3: site number (required for any login id type except drs.num)
#4: database handle converted to IBEX::DB here
sub new {
  my ( $class, $id, $id_type, $site ) = @_;
  my $db = IBEX::DB->allocate( pop );

  my $column;
  my $need_site = 1;

  #sanity check user id to prevent tampering
  if ( !$id ) { die( "Blank user id\n" ); }

  if ( defined( $id_type ) && $id_type == LOGIN_NUM ) {
    $column    = 'num';
    $need_site = 0;
    if ( $id =~ /\D/ ) { die( "Invalid user id $id\n" ); }
  }
  elsif ( $id_type == LOGIN_ID ) {
    $column = 'loginid';
  }
  elsif ( $id_type == LOGIN_HOSPID ) {
    $column = 'hospid';
  }
  elsif ( $id_type == LOGIN_HOSPID2 ) {
    $column = 'hospid2';
  }
  elsif ( $id_type == LOGIN_DOMAIN ) {
    $column = 'windowsdomainuser';
  }
  elsif ( $id_type == LOGIN_LDAP ) {
    $column = 'ldapdn';
  }
  else {
    die( "Invalid or missing user type $id_type\n" );
  }

  if ( !ref( $db ) ) { die( "Invalid database\n" ); }
  if ( $need_site && !$site ) { die( "Site is required\n" ); }
  if ( $site ) {    #sanity check site specification to forbid tampering
    $class->site_info( $site, $db );
  }

  my $count = 0;
  my $num   = 0;
  my @params = ('A', $id);

  my $single_sql = "SELECT num,status from drs where status=? AND $column=?";
  if ($site) {
    push(@params, $site);
    $single_sql .= ' AND site=?';
  }

  while ( my $res = $db->select_rows( $single_sql, @params ) ) {
    $num = $res->{ 'num' };
    $count++;
  }
  if ( $count > 1 ) {
    die( "Login Failed.  More than one user match was found.\n" );
  }
  elsif ( $count < 1 ) {
    require IBEX::Event;
    IBEX::Event::log(0, $site || 0, $IBEX::AUTH::GLPAGE, 'U', 0, 0, "Invalid $column: $id");
    die( IBEX::_LOGIN::USER_LOOKUP::LOGIN_FAILED() );
  }

  return $class->SUPER::new( $num, $db );
}

#CCOW login. Need to lookup user number from encoded CCOW hex string.
#Superclasses IBEX::LOGIN
package IBEX::LOGIN::CCOW;
use strict;

use base('IBEX::_LOGIN::BY_TYPE');

use IBEX::DB;
use IBEX::Time;
use IBEX::Utils;

use constant {
  OPENSSL_TMP => '%s' . 'temp' . $IBEX::DIR . '%sbinhex.txt',
};

#0: $class
#1: $site (needed for getting site specific CCOW params)
#2: CCOW hex string from VB CCOW application
#3: database handle converted to IBEX::DB here
sub new {
  my ( $class, $site, $ccow_hex ) = @_;
  my $db = IBEX::DB->allocate( pop );

  my $site_info = $class->site_info( $site, $db );

  #write tmp file for openssl
  my $bin_file =
    sprintf( OPENSSL_TMP, $site_info->{ 'root' }, IBEX::Utils::crand( 16 ) );
  my $tmpfh;
  open $tmpfh, '>', $bin_file;
  binmode $tmpfh;
  print $tmpfh $class->hex_decode( $ccow_hex );
  close $tmpfh;

  #decode using openssl and get user number
  my ( $CCSUFF, $CCUSER, $CCMAST, $SITELIC ) = split /\|/,
    $site_info->{ 'ccowsuffix' };
  my $ccwdate = IBEX::Time::timestamp();
  my $key =
      'd634cc4395ca'
    . substr( $ccwdate, 8, 2 )
    . '886697ff'
    . substr( $ccwdate, 0, 2 )
    . '12c0ac'
    . substr( $ccwdate, 6, 2 )
    . '596ed8c'
    . substr( $ccwdate, 2, 2 )
    . '51f3357';    #shared secret key with CCOW VB app
  open $tmpfh,,
      $site_info->{ 'root' } . 'utils'
    . $IBEX::DIR
    . 'openssl enc -des3 -d -k '
    . $key
    . ' -nosalt -in '
    . $bin_file . ' |';
  my $user_data;
  read( $tmpfh, $user_data, 1024 );
  chomp $user_data;
  close $tmpfh;
  unlink( $bin_file );
  $user_data =~ s/\s$//;

  if ( !$user_data ) {
    die(
      "Received no decrypted data.  Possible failure on openssl call.\n"
    );
  }

  my ( $sent_site_lic, $user ) =
    ( substr( $user_data, 0, 14 ), substr( $user_data, 14 ) );
  if ( $sent_site_lic ne $SITELIC ) {
    die( "Sent Site License does not match Server Site License\n" );
  }
  my $self =
    $class->SUPER::new( $user, IBEX::_LOGIN::BY_TYPE::LOGIN_NUM(),
                        $site, $db )
    ;    #call super constructor to see if everything is OK
  if ( $self ) {
    $self->{ 'ccow_user' } = $user;
  }      #if it makes it this far... login will be successful;

  return $self;
}

#0: $self
#throw exception on login failure or return true on success
sub login {    #all the real work done in new()
  my $self = shift;

  if ( !$self->{ 'ccow_user' } ) {
    die('CCOW ' . IBEX::_LOGIN::USER_LOOKUP::LOGIN_FAILED() );
  }
  $self->login_audit();

  return $self->{ 'ccow_user' };
}

#Trusted login from SDK.
package IBEX::LOGIN::TRUSTED;
use strict;

use base('IBEX::_LOGIN::BY_TYPE');

use Crypt::OpenSSL::DSA;
use Digest::SHA1('sha1', 'sha1_hex');

use constant {
  KEY_VALID_VERIFY     => 1,
  KEY_VALID_NOT_VERIFY => 0,
  KEY_NOT_VALID        => -1,
};

#inherits BY_TYPE::new(user_id, user_id_type,site,db);

#0:$self
#1:query_string (containing trusted login paramters)
#throw exception on login failure or return true on success
sub login {
  my ( $self, $query_string ) = @_;

  #setup DSA public key
  my $pub =
      $self->{ 'site' }->{ 'root' } . 'sign'
    . $IBEX::DIR
    . 'ibexsdk.pub';    #SDK public key
  if ( !-e $pub ) { die( "Public key missing\n" ); }
  my $pub_key = Crypt::OpenSSL::DSA->read_pub_key( $pub );
  if ( !$pub_key ) { die( "Public key error.\n" ); }

  my ( $qrystr, $sig ) = split( /&sig=/, $query_string );

  my $digest = sha1( $qrystr );    #digest from rest of query string
  my $sgn = $self->hex_decode( $sig )
    ;    #decode DSA signature in other part of query string
  if ( !$sgn ) { die( "Signature missing.\n" ); }
  my $ret = $pub_key->verify( $digest, $sgn );    #validate signature
  if ( $ret == KEY_VALID_VERIFY ) {
    $self->login_audit();
    return ( $self->{ 'user' }->{ 'num' } );      #login success
  }
  elsif ( $ret == KEY_NOT_VALID ) {
    die( "Signature not verified with invalid public key.\n" );
  }
  else {
    die( "Signature not verified with valid public key.\n" );
  }

  return;
}

#Biometrics login.
package IBEX::LOGIN::BIOMETRICS;
use strict;

use base('IBEX::_LOGIN::BY_TYPE');

use IBEX::DB;
use Socket;

use constant AUTH_TYPE => IBEX::_LOGIN::USER_LOOKUP::BIO_AUTH();

#0: $class
#1: biometric session id from the biometric client ActiveX control
#2: database handle converted to IBEX::DB here
sub new {
  my ($class, $biometric_session_id, $db, $site, $bio_user, $bio_token) = @_;
  my $db = IBEX::DB->allocate($db);

  if (!$biometric_session_id || $biometric_session_id eq '-1') {
    require IBEX::Event;
    IBEX::Event::log($IBEX::AUTH::USER, $site, $IBEX::AUTH::GLPAGE, 'R', 0, 0, IBEX::LOGIN::KNOWN_AUTH_PAGES()->{$IBEX::AUTH::GLPAGE});

    die "Invalid biometrics logon attempt\n";
  }

  # Authenticate fingerprint with the authentication service.
  my $session_id = (IBEX::AUTH::cookietype())[1];
  my $user = _authenticate_biometrics_service(session_id => (defined $bio_token ? $bio_token : $session_id),
                                              site       => $site,
                                              user       => (defined $bio_user ? $bio_user : $IBEX::AUTH::USER),
                                              fmd        => $biometric_session_id
                                             );
  unless ($user > 0) {
    die "Can not connect to biometrics service\n";
  }

  my $self = $class->SUPER::new($user, IBEX::_LOGIN::BY_TYPE::LOGIN_NUM(), undef, $db);

  # If we make it here, we have success login
  $self->{'biometric_user'} = $user;
  
  return $self;
}

sub _authenticate_biometrics_service {
  use LWP::UserAgent;
  use JSON;

  my %args = @_;
  my $session_id = $args{'session_id'} || die 'Session required';
  my $site = $args{'site'} || die 'Site required';
  my $user = $args{'user'} || die 'User required';
  my $fmd =  $args{'fmd'} || die 'Fingerprint data required';

  my $endpoint = 'http://localhost/pcng/api/authentication/biometrics/authenticate';
  my $data = {
    'site' => $site,
    'userId' => $user,
    'fmd' => $fmd
  };

  my $ua = LWP::UserAgent->new;

  my $req = HTTP::Request->new(POST => $endpoint);
  $req->header('content-type' => 'application/json');
  $req->header('cookie' => 'seedG77a=u' . $session_id);
  $req->content(encode_json($data));

  my $response = $ua->request($req);

  if ($response->is_success) {
    my $response_hash = decode_json($response->decoded_content);
    if ($response_hash->{'userId'} > 0) {
      return $response_hash->{'userId'};
    }
  }

  return 0;
}

#login.
#0: $self
#returns user number for success or throws an exception on failed login
sub login {
  my $self = shift;

  if ( !$self->{ 'biometric_user' } ) {
    $self->error_audit();
    die 'Biometrics ' . IBEX::_LOGIN::USER_LOOKUP::LOGIN_FAILED(); #most of the work done in new()
  }
  $self->login_audit();

  return $self->{ 'biometric_user' };
}

#Domain login. Need to look up the drs.num based upon domain credentials.
package IBEX::LOGIN::DOMAIN;
use strict;

use base('IBEX::_LOGIN::BY_TYPE');

use IBEX::DB;

use constant {
  DOMAIN_SEP => '\\',
};

#0: $class
#1: domain user id
#2: domain
#3: PulseCheck site
#4: database handle converted to IBEX::DB here
sub new {
  my ( $class, $domain, $domain_user, $site ) = @_;
  my $db = IBEX::DB->allocate( pop );

  return $class->SUPER::new(
                                 $class->assemble_domain_user_id(
                                                   $domain, $domain_user
                                 ),
                                 IBEX::_LOGIN::BY_TYPE::LOGIN_DOMAIN(),
                                 $site, $db
                               );
}

#new instance of obect using drs.num
sub new_from_num {
  my ( $class, $user ) = @_;
  my $db = IBEX::DB->allocate( pop );

  return $class->SUPER::new( $user, IBEX::_LOGIN::BY_TYPE::LOGIN_NUM(),
                      undef, $db );
}

#0: $self
#1: password
sub login {
  my ( $self, $password ) = @_;

  if ( !$password ) {
    die( IBEX::_LOGIN::USER_LOOKUP::MISSING_PASSWORD() );
  }
  $ENV{ 'win32_logon_password' } = $password;
  my $p =
      $self->{ 'site' }->{ 'root' } . 'utils'
    . $IBEX::DIR
    . 'win32_logon';

  my ( $domain, $duser ) = split quotemeta( DOMAIN_SEP ),
    $self->{ 'user' }->{ 'windowsdomainuser' };
  if ( !$domain || !$duser ) {
    die( "User not configured for Domain authentication" );
  }

  if ( open( my $P, $p . ' ' . $domain . ' ' . $duser . ' |') ) {
    my $d = <$P>;
    close( $P );
    chomp( $d );

    my @parts = split /:/, $d;

    if ( $parts[0] ne 'win32_logon' || $parts[1] ne '1') {
      die(
        "Not authorized OR PulseCheck server is not a member of the specified domain\n"
      );
    }
  }
  else {
    die( "Internal domain login configuration error\n" );
  }

  #if we get here, login successful
  $self->login_audit();

  return $self->{ 'user' }->{ 'num' };
}

sub assemble_domain_user_id {
  my ( $self, $domain, $domain_user ) = @_;

  return join(DOMAIN_SEP, $domain, $domain_user);
}

#use LDAP to login.
#Lookup drs.num from ldapdn
package IBEX::LOGIN::LDAP;
use strict;

use base('IBEX::_LOGIN::BY_TYPE');
use Net::LDAP;

use IBEX::DB;

#0: $class
#1: ldap dn
#2: PulseCheck site
#3: database handle converted to IBEX::DB here
sub new {
  my ( $class, $user, $site ) = @_;
  my $db = IBEX::DB->allocate( pop );

  my $self =
    $class->SUPER::new( $user, IBEX::_LOGIN::BY_TYPE::LOGIN_NUM(),
                        $site, $db );
  if (    !$self->{ 'site' }->{ 'ldapserver' }
       || !$self->{ 'site' }->{ 'ldapport' } )
  {
    die( "LDAP not configured for site $site\n" );
  }

  return $self;
}

#0: $self
#1: password
sub login {
  my ( $self, $password ) = @_;

  if ( !$password ) {
    die( IBEX::_LOGIN::USER_LOOKUP::MISSING_PASSWORD() );
  }
  if ( !$self->{ 'user' }->{ 'ldapdn' } ) {
    die( "User not configured for LDAP authentication\n" );
  }
  my ( $server, $port ) =
    map { $self->{ 'site' }->{ $_ } } ('ldapserver', 'ldapport');
  my $conn = 0;
  my $netldap = Net::LDAP->new( $server, port => $port );
  if ( $netldap ) {
    $conn = $netldap->bind( $self->{ 'user' }->{ 'ldapdn' },
                            password => $password );
    ( $conn->code() )
      ? die('LDAP ' . IBEX::_LOGIN::USER_LOOKUP::LOGIN_FAILED() )
      : 1;    #in Net::LDAP 0 = good login, true = bad login
    if ( $netldap ) { $netldap->unbind(); }
  }
  else {
    die(
      "Invalid configuration for Net::LDAP object (server: $server port: $port)\n"
    );
  }
  $self->login_audit();

  return $self->{ 'user' }->{ 'num' };    #if we get here, login successful
}

#login via builtin Perl crypt
package IBEX::LOGIN::CRYPT;
use strict;

use base('IBEX::_LOGIN::BY_TYPE');

use IBEX::DB;

#0: $class
#1: login id
#2: PulseCheck site
#3: database handle converted to IBEX::DB here
sub new {
  my ( $class, $loginid, $site ) = @_;
  my $db = IBEX::DB->allocate( pop );

  return $class->SUPER::new( $loginid, IBEX::_LOGIN::BY_TYPE::LOGIN_ID(), $site, $db );
}

#0: plaintext password
#1: salt value for crypt
sub encrypt_pw {
  my ($password, $salt) = @_;
 
  require IBEX::Constants;
  my $num_chunks = int(IBEX::Constants::PASSWORD_MAXLENGTH() / 8);
  $num_chunks++ if (IBEX::Constants::PASSWORD_MAXLENGTH() % 8);
  my @chunks = unpack('A8' x $num_chunks, $password);
 
  return join('', map { crypt($_, $salt) } grep { /\S/ } @chunks);
}

#0: $self
#1: password
sub login {
  my ($self, $orig_password) = @_;

  my $case_sensitive = substr($self->get_site_setting('opts'), 251, 1);
  my $password = $case_sensitive eq 'Y' ? $orig_password : uc($orig_password);

  if ($password !~ /\S/ || !$self->{'user'}->{'password'}) {
    die(IBEX::_LOGIN::USER_LOOKUP::MISSING_PASSWORD());
  }
  
  my $crypt = IBEX::LOGIN::CRYPT::encrypt_pw($password, $self->{'user'}->{'password'});
  if ($crypt !~ /\S/ || $crypt ne $self->{'user'}->{'password'}) {
    die(IBEX::_LOGIN::USER_LOOKUP::LOGIN_FAILED());
  }
  $self->login_audit();

  return $self->{'user'}->{'num'};    #if we get here, login success
}

#new using drs.num if known
#0: $class
#1: drs.num
#2: database handle converted to IBEX::DB here
sub new_from_num {
  my ( $class, $user ) = @_;
  my $db = IBEX::DB->allocate( pop );

  return $class->SUPER::new( $user, IBEX::_LOGIN::BY_TYPE::LOGIN_NUM(), undef, $db );
}

#Login package for password based logins.
#This package uses the above classes to login a user IF that user is logging in using some sort of password.
#Since PulseCheck currently has 3 forms of password authentication,
#this package executes the hiearchial login.
#
#First: Domain, Second: LDAP, Third: local password
package IBEX::LOGIN;
use strict;

use IBEX::DB;

use constant KNOWN_AUTH_PAGES => {
  'ibex24' => 'Login',
  'ibex5a' => 'Chart Signature',
  'ibex7i' => 'Medication Service',
  'ibex7t' => 'Prescription',
};


#0: $class
#1: PulseCheck site
#2: database handle converted to IBEX::DB here
#3: optional reference to a hash of org information
sub new {
  my ( $class, $site, $db, $site_info ) = @_;
  my $db = IBEX::DB->allocate( $db );

  if (ref $site_info) {
    $IBEX::_LOGIN::USER_LOOKUP::site_info{$site_info->{'num'}} = $site_info;
  } else {
    $site_info = IBEX::_LOGIN::USER_LOOKUP->site_info( $site, $db );
  }
  my $self = {
           site          => $site,
           db            => $db,
           ldap_required => ( substr( $site_info->{ 'opts' }, 62, 1 ) eq 'Y'),
           windowsdomains => $site_info->{ 'windowsdomains' }
  };

  return bless( $self, $class );
}

#login using drs.num as user identifier
#0: $self
#1: drs.num
#2: password
sub login_num {
  my ( $self, $user, $password ) = @_;

  my $login_obj;
  my $return = undef;
  if ( $self->{ 'windowsdomains' } ) {
    $self->{'t'} = 'domain';
    $login_obj = IBEX::LOGIN::DOMAIN->new_from_num($user, $self->{ 'db' });    #try domain login first
    $return = $login_obj->login( $password );
  }
  else {
    #try LDAP login
    my $error;
    eval {
      $self->{ 't' } = 'ldap';
      $login_obj = IBEX::LOGIN::LDAP->new($user, $self->{ 'site' }, $self->{ 'db' });
      $return = $login_obj->login( $password );
    };
    if ($@) {
      if ($self->{ 'ldap_required' }) {#LDAP login is required (no local login allowed)... stop here rethrowing LDAP login error
        $error = $@;
      }
      else {
        $self->{ 't' } = 'crypt';
        $login_obj = IBEX::LOGIN::CRYPT->new_from_num($user, $self->{ 'db' }); #try Perl crypt login, let fail if no good
        eval { $return = $login_obj->login( $password ); };
        $error = $@;
      }
    }
    
    if ($error) {
      my $audit_message = $self->error_audit($user);
      ## If we hit the retry limit, let the user know, because that's the most important message
      if ($self->{'fail_counts'} == $self->{'fail_retries'}) {
        $error = IBEX::_LOGIN::USER_LOOKUP::RETRY_LIMIT_EXCEEDED();
      }
      else {
        $error .= $audit_message;
      }
      die $error;
    }
  }

  #basically, if we get here, login succeeded, through technically the calling program should check for true
  return $return;
}

#audit a failed login attempt
#this is here instead of in each IBEX::LOGIN::XX class to allow for
#a cascading login attempt
#0: $self
#1: drs.num
sub error_audit {
  my $self = shift;
  my $user = shift || $IBEX::AUTH::USER;

  my $now  = time();
  my $db   = $self->{ 'db' };
  $db->execute("UPDATE drs SET ctr=ctr + 1, lastlogin=? WHERE num=?", $now, $user);

  my $audit = $db->select_row("SELECT org.retry, drs.ctr, drs.site FROM org,drs WHERE drs.site=org.site AND drs.num=?", $user);
  
  require IBEX::Event;
  IBEX::Event::log($user, $audit->{'site'}, $IBEX::AUTH::GLPAGE, 'P', 0, 0, IBEX::LOGIN::KNOWN_AUTH_PAGES()->{$IBEX::AUTH::GLPAGE});  
  
  $self->{'fail_retries'} = $audit->{'retry'};
  $self->{'fail_counts'}  = $audit->{'ctr'};
  
  return sprintf(" Attempt %i of %i\n", $audit->{'ctr'}, $audit->{'retry'});
}

#login using drs.login_id as user identifier
#0: $self
#1: drs.login_id
#2: password
sub login_loginid {
  my ( $self, $loginid, $password ) = @_;

  #lookup drs.num from drs.loginid
  my $login_type_obj =
    IBEX::_LOGIN::BY_TYPE->new(
                                $loginid,
                                IBEX::_LOGIN::BY_TYPE::LOGIN_ID(),
                                $self->{ 'site' },
                                $self->{ 'db' }
                              );

  return $self->login_num( $login_type_obj->{ 'user' }->{ 'num' }, $password );
}

#login using Windows Domain and Windows domain user as id
#0: $self
#1: domain
#2: domain user id
#3: password
sub login_domain {
  my ( $self, $domain, $domain_user, $password ) = @_;

  #lookup drs.num from domain and domain user
  my $login_type_obj =
    IBEX::_LOGIN::BY_TYPE->new(
                           IBEX::LOGIN::DOMAIN->assemble_domain_user_id(
                                                   $domain, $domain_user
                           ),
                           IBEX::_LOGIN::BY_TYPE::LOGIN_DOMAIN(),
                           $self->{ 'site' },
                           $self->{ 'db' }
    );

  return $self->login_num( $login_type_obj->{ 'user' }->{ 'num' }, $password );
}

#return type of login actually performed
sub type {
  my $self = shift;

  return $self->{'t'};
}

1;
