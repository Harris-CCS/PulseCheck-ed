############################################################################
##                                                                        ##
##                           lib52.t                                      ##
##                                                                        ##
##        Tests the functionality of lib52.pm, the login library          ##
##                                                                        ##
############################################################################

use strict;
use Crypt::OpenSSL::DSA;
use Digest::SHA1( 'sha1', 'sha1_hex' );

use Test::More 'no_plan';
use TestMethods;

use_ok('IBEX::DB');
use_ok('IBEX::Utils');
use_ok('lib52');

## set up biometric constants
## may be a moving target but here's first crack
use constant {
  BIOMETRICS_GOTBIO => 'A',
  BIOMETRICS_IP     => 'localhost',
  BIOMETRICS_PORT   => '47777',

  SITELIC => '6a85c11f18986e',
};

my $IDB = IBEX::DB->create();
my $SITE = 255;

## set the GLPAGE to check event logging
$IBEX::AUTH::GLPAGE = 'lib52 test';

my $site = $IDB->select_row('SELECT * FROM org WHERE site=?', $SITE);
my $opts = $site->{'opts'};
substr($opts, 62, 1, 'N');
set_field('org', "site=$SITE", 'opts', $opts);
set_field('org', "site=$SITE", 'status', 'A');
set_field('org', "site=$SITE", 'ldapserver', '');
set_field('org', "site=$SITE", 'ldapport', '');

my $root = get_root();
$site->{'sitelic'} = SITELIC;
ok($root, 'Got root');

my $initials = 'L52T';
my $loginid = 'Lib52test';
my $userinfo = $IDB->select_row("select * from drs where loginid = '$loginid' and site = $SITE");
my $pw = crypt $initials, $initials;
unless ($userinfo->{'num'}) {
  my $sql = "select top 1 * from drs";
  my $existinguser = $IDB->select_row($sql);
  delete $existinguser->{'num'};
  $existinguser->{'site'} = $SITE;
  $existinguser->{'last'} = 'Test';
  $existinguser->{'first'} = 'Lib52';
  $existinguser->{'init'}  = $initials;
  $existinguser->{'loginid'} = $loginid;
  $existinguser->{'status'} = 'A';
  $existinguser->{'type'} = 'A';
  $existinguser->{'password'} = $pw;
  $existinguser->{'ordonly'} = 'N';
  $existinguser->{'ctr'} = 0;

  my (@vals, @cols);
  foreach (keys %{$existinguser}){
    push @cols, $_;
    push @vals, "'$existinguser->{$_}'";
  }

  my $cols = join ',', @cols;
  my $vals = join ',', @vals;

  $sql = "Insert into drs($cols) Values($vals)";

  if(! $IDB->execute($sql)){
    diag("ERROR adding test user: " . $IDB->error());
  }
  $userinfo = $IDB->select_row("select * from drs where loginid = '$loginid' and site = $SITE");
}

ok($userinfo->{'num'}, 'Got Lib52 Test user');

set_field('drs', "num=$userinfo->{'num'}", 'ctr', 0);
set_field('drs', "num=$userinfo->{'num'}", 'ordonly', 'N');
set_field('drs', "num=$userinfo->{'num'}", 'status', 'A');
set_field('drs', "num=$userinfo->{'num'}", 'password', $pw);

set_field('org', "site=$SITE", 'ccowsuffix', 'ccow|ibex||' . SITELIC);
set_field('org', "site=$SITE", 'sitelic', SITELIC);

my $pwlogin = IBEX::LOGIN->new($SITE, $IDB); ##regular password logging in
ok ($pwlogin, 'Created a password login object');
ok ($pwlogin->{'site'} == $SITE && ref($pwlogin->{'db'}) eq 'IBEX::DB' && $pwlogin->{'ldap_required'} ne 'Y', 'Password login object values correct ');

my $user;

eval { $user = $pwlogin->login_num('', ''); };
like($@, qr/Blank user id/, 'Logging in with no user failed');

my $nopass = IBEX::_LOGIN::USER_LOOKUP::MISSING_PASSWORD();
eval { $user = $pwlogin->login_num($userinfo->{'num'}, ''); };
like($@, qr/$nopass/, 'Logging in with blank password failed');

my $logg_sql = "SELECT count(*) AS cnt FROM logg WHERE site=$SITE AND usr = $userinfo->{num}";
my $login_count = $IDB->select_row($logg_sql)->{'cnt'};

$user = $pwlogin->login_num($userinfo->{'num'}, $initials);##password == initials
is($user, $userinfo->{'num'}, 'Logged in with password');

is($IDB->select_row($logg_sql)->{'cnt'}, $login_count + 1, "login_audit success 1");

$user = $pwlogin->login_loginid($userinfo->{'loginid'}, $initials);
ok ($user, 'Logged in with login id');

is($IDB->select_row($logg_sql)->{'cnt'}, $login_count + 2, "login_audit success 2");

##TODO: test LDAP and domain

my $binoutfile = $root . 'temp\\' . IBEX::Utils::crand() . 'binout.dat';
my $bininfile  = $root . 'temp\\' . IBEX::Utils::crand() . 'binin.dat';

open BININ, ">$bininfile";
print BININ $site->{'sitelic'} . $userinfo->{'num'};##CCOW login
close BININ;

##going to use the ccow login for the user, but need to encrypt it with openssl first
my $currtime = IBEX::Time::timestamp();
my $key =
    'd634cc4395ca'
  . substr($currtime, 8, 2)
  . '886697ff'
  . substr($currtime, 0, 2)
  . '12c0ac'
  . substr($currtime, 6, 2)
  . '596ed8c'
  . substr($currtime, 2, 2)
  . '51f3357';
system($root . 'utils'
  . $IBEX::DIR
  . 'openssl enc -des3 -e -k '
  . $key
  . ' -nosalt -out '
  . $binoutfile
  . ' -in '
  . $bininfile);

open BINOUT, $binoutfile;
binmode BINOUT;
my $ccowbin;
while (<BINOUT>){
  $ccowbin .= $_;
}
chomp $ccowbin;
close BINOUT;

unlink $binoutfile;
unlink $bininfile;

my $ccowhex = unpack "H*", $ccowbin;
$ccowhex =~ s/\s$//;

my $ccow;
eval { $ccow = IBEX::LOGIN::CCOW->new(199, $ccowhex, $IDB); };
like($@, qr/\S/, 'Error message thrown when using CCOW login with invalid site');


eval { $ccow = IBEX::LOGIN::CCOW->new($SITE, $ccowhex, $IDB); };
ok($ccow, "Logged in with CCOW: $@");

ok($ccow->login(), 'login() method call worked on CCOW object');
$ccow->{'ccow_user'} = undef;
eval { $ccow->login(); };
like($@, qr/\S/, 'Error message thrown when CCOW user not set in CCOW login object');

#trusted login
require_ok('lib09.ibx');

my $sdk_key=Crypt::OpenSSL::DSA->read_priv_key($root.'sign'.$IBEX::DIR.'ibexsdk.prv');
ok($sdk_key, "got SDK private key");
my $trusted_query_string = 'param1=1&param2=2';
my $hash = sha1($trusted_query_string);
ok($hash, "SHA1 OK");
my $sig = $sdk_key->sign($hash);
ok($sig, "SDK digital signature OK");
$trusted_query_string .= '&sig=' . IBEX::SIGN::bin2hex($sig);
my $trusted;
eval { $trusted = IBEX::LOGIN::TRUSTED->new($userinfo->{'num'},0,$SITE,$IDB); };
if(! ok(! $@, "trusted object created")){
  diag("trusted object not created: $@");
}
eval{ $trusted->login($trusted_query_string); };
if(! ok(! $@, "trusted login success")){
  diag("trusted login failed: $@");
}
ok($trusted, "Logged in via trusted connection");

my $domaincheck = IBEX::LOGIN::DOMAIN::assemble_domain_user_id('', 'domain', 'user');
ok ($domaincheck eq 'domain\\user', 'Properly assemble domain user id'); ##for the foreseeable future, use \\ as the domain separator

ok ($pwlogin->type() eq 'crypt', 'type() returns correct type');  ##TODO: check ldap and domain types once those logins are tested

eval { my $fail = IBEX::_LOGIN::USER_LOOKUP->new('a', $IDB); };
like($@, qr/Invalid user/, 'Correct error message thrown when constructor has invalid params');

eval { my $fail = IBEX::_LOGIN::USER_LOOKUP->new(0, $IDB); };
like($@, qr/Invalid user/, 'Correct error message thrown when constructor has invalid params');

%IBEX::_LOGIN::USER_LOOKUP::drs_info = ();
set_field('drs', "num=$userinfo->{'num'}", 'status', 'I');
eval { my $fail = IBEX::_LOGIN::USER_LOOKUP->new($userinfo->{'num'}, $IDB); };
like($@, qr/Active user.+not found/i, 'Correct error message thrown when constructor has inactive user number');
set_field('drs', "num=$userinfo->{'num'}", 'status', 'A');

%IBEX::_LOGIN::USER_LOOKUP::drs_info = ();
set_field('drs', "num=$userinfo->{'num'}", 'ordonly', 'Y');
eval { my $fail = IBEX::_LOGIN::USER_LOOKUP->new($userinfo->{'num'}, $IDB); };
like($@, qr/Ordering\-only users are prohibited/i, 'Correct error message thrown when constructor has ordering-only physician user number');

%IBEX::_LOGIN::USER_LOOKUP::drs_info = ();
set_field('drs', "num=$userinfo->{'num'}", 'ordonly', 'N');

my $lul = IBEX::_LOGIN::USER_LOOKUP->new($userinfo->{'num'}, $IDB);
my $goodsite;
eval { $goodsite = $lul->site_info($SITE, $IDB); };
my $goodsite_err = $@;

%IBEX::_LOGIN::USER_LOOKUP::drs_info = ();
set_field('drs', "num=$userinfo->{'num'}", 'ctr', ($goodsite->{'retry'} + 1));
eval { my $fail = IBEX::_LOGIN::USER_LOOKUP->new($userinfo->{'num'}, $IDB, $IDB); };
is($@, IBEX::_LOGIN::USER_LOOKUP::RETRY_LIMIT_EXCEEDED(), 'Correct error message thrown when login retry limit exceeded');

%IBEX::_LOGIN::USER_LOOKUP::drs_info = ();
set_field('drs', "num=$userinfo->{'num'}", 'ctr', 1);

eval { my $fail = IBEX::_LOGIN::USER_LOOKUP::login() };
like($@, qr/\S/, 'Error message thrown for attempted use of un-implemented method');

eval { $lul->site_info('b', $IDB); };
my $lettersite = $@ ne '';
eval { $lul->site_info('256', $IDB); };
my $highsite = $@ ne '';
eval { $lul->site_info('-2', $IDB); };
my $lowsite = $@ ne '';
eval { $lul->site_info('', $IDB); };
my $nosite = $@ ne '';
eval { $lul->site_info('1a', $IDB); };
my $numletsite = $@ ne '';
eval { $lul->site_info('2.56', $IDB); };
my $decimalsite = $@ ne '';
eval { $lul->site_info(0, $IDB); };
my $undefsite = $@ ne '';

ok ($lettersite && $highsite && $lowsite && $nosite && $numletsite && $decimalsite && $undefsite, 'Invalid sites do not work');

eval { $lul->site_info(199, $IDB); };
like($@, qr/No valid site found/i, 'Correct error message thrown when site number cannot be found in org');

ok ($goodsite->{'site'} == $SITE, 'site_info returns hash of good site' . $goodsite_err);

eval { my $fail = IBEX::_LOGIN::BY_TYPE->new($userinfo->{'num'}, undef, $SITE, $IDB); };
like($@, qr/\S/, 'Error message thrown by constructor when using an undefined user type');

eval { my $fail = IBEX::_LOGIN::BY_TYPE->new($userinfo->{'num'}, undef, $SITE, {}); };
like($@, qr/\S/, 'Error message thrown by constructor when using an invalid DB handle');

eval { my $fail = IBEX::_LOGIN::BY_TYPE->new('A', IBEX::_LOGIN::BY_TYPE::LOGIN_ID(), $SITE, $IDB); };
like($@, qr/\S/, 'Error message thrown by constructor when using a non-numeric user number');

foreach my $login_type (
  IBEX::_LOGIN::BY_TYPE::LOGIN_NUM(),
  IBEX::_LOGIN::BY_TYPE::LOGIN_ID(),
  IBEX::_LOGIN::BY_TYPE::LOGIN_HOSPID(),
  IBEX::_LOGIN::BY_TYPE::LOGIN_HOSPID2(),
  IBEX::_LOGIN::BY_TYPE::LOGIN_DOMAIN(),
  IBEX::_LOGIN::BY_TYPE::LOGIN_LDAP(),
) {

  unless ($login_type == IBEX::_LOGIN::BY_TYPE::LOGIN_NUM()) {
    eval { my $fail = IBEX::_LOGIN::BY_TYPE->new($userinfo->{'num'}, $login_type, $SITE, $IDB); };
    like($@, qr/\S/, 'Error message thrown by constructor when using an invalid user number');
  }

  eval { my $fail = IBEX::_LOGIN::BY_TYPE->new('A', $login_type, $SITE, $IDB); };
  like($@, qr/\S/, 'Error message thrown by constructor when using a non-numeric user number');

  eval { my $fail = IBEX::_LOGIN::BY_TYPE->new('A', $login_type, 0, $IDB); };
  like($@, qr/\S/, 'Error message thrown by constructor when using a non-existent site');
}

# Biometrics
my $bio;
eval { $bio = IBEX::LOGIN::BIOMETRICS->new(undef, $IDB); };
like($@, qr/\S/, 'Error message thrown by constructor when biometrics session id not provided');
ok(!$bio, 'No biometrics object returned');

eval { $bio = IBEX::LOGIN::BIOMETRICS->new(-1, $IDB); };
like($@, qr/\S/, 'Error message thrown by constructor when biometrics session id not provided');

eval { $bio = IBEX::LOGIN::BIOMETRICS->new('4892374o', $IDB); };
like($@, qr/\S/, 'Error message thrown by constructor when biometrics session id is not valid');

my %site_one = $lul->site_info(1, $IDB);
set_field('org', "site=1", 'bio_ip', '');
%IBEX::_LOGIN::USER_LOOKUP::site_info = ();
eval { $bio = IBEX::LOGIN::BIOMETRICS->new('4892374o', $IDB); };
like($@, qr/not set.*up/i, 'Error message thrown by constructor when biometrics is not set up on the site');

set_field('org', "site=1", 'bio_ip', $site_one{'bio_ip'});
set_field('org', "site=1", 'bio_port', '');
%IBEX::_LOGIN::USER_LOOKUP::site_info = ();
eval { $bio = IBEX::LOGIN::BIOMETRICS->new('4892374o', $IDB); };
like($@, qr/not set.*up/i, 'Error message thrown by constructor when biometrics is not set up on the site');

set_field('org', "site=1", 'bio_ip', '');
%IBEX::_LOGIN::USER_LOOKUP::site_info = ();
eval { $bio = IBEX::LOGIN::BIOMETRICS->new('4892374o', $IDB); };
like($@, qr/not set.*up/i, 'Error message thrown by constructor when biometrics is not set up on the site');

set_field('org', "site=1", 'bio_ip', $site_one{'bio_ip'});
set_field('org', "site=1", 'bio_port', $site_one{'bio_port'});
$lul->{'biometric_user'} = 'A';
eval { $bio = IBEX::LOGIN::BIOMETRICS::login($lul); };
is($bio, $lul->{'biometric_user'}, 'Got expected biometrics response');

# Domain
my $domain;
eval { $domain = IBEX::LOGIN::DOMAIN->new('domain', 'domain_user', $SITE, $IDB); };
eval { $domain = IBEX::LOGIN::DOMAIN->new_from_num($userinfo->{'num'}, $IDB); };
isa_ok($domain, 'IBEX::LOGIN::DOMAIN', 'Got IBEX::LOGIN::DOMAIN object back');

eval { $domain->login(); };
is($@, IBEX::_LOGIN::USER_LOOKUP::MISSING_PASSWORD(), 'Missing password error thrown when performing domain login without password');

my $pass = 'ABC';
$ENV{'win32_logon_password'} = undef;
eval { $domain->login($pass); };
is($ENV{'win32_logon_password'}, $pass, 'Domain login environment variable set');

my $backup = $domain->{'user'}->{'windowsdomainuser'};
my $not_configured = 'user not configured for domain authentication';

$domain->{'user'}->{'windowsdomainuser'} = '';
eval { $domain->login($pass); };
like($@, qr/$not_configured/i, 'Got expected error message back when user not configured for domain authentication');

$domain->{'user'}->{'windowsdomainuser'} = IBEX::LOGIN::DOMAIN::DOMAIN_SEP() . 'A';
eval { $domain->login($pass); };
like($@, qr/$not_configured/i, 'Got expected error message back when user not configured for domain authentication');

$domain->{'user'}->{'windowsdomainuser'} = 'B' . IBEX::LOGIN::DOMAIN::DOMAIN_SEP();
eval { $domain->login($pass); };
like($@, qr/$not_configured/i, 'Got expected error message back when user not configured for domain authentication');

$domain->{'user'}->{'windowsdomainuser'} = 'B' . IBEX::LOGIN::DOMAIN::DOMAIN_SEP() . 'A';
eval { $domain->login($pass); };
unlike($@, qr/$not_configured/i, 'Did not get an error message back when user is configured for domain authentication');

$domain->{'user'}->{'windowsdomainuser'} = $backup;
$domain->{'site'} = $SITE;
$domain->{'db'} = $IDB;
eval { IBEX::LOGIN::login_domain($domain, 'domain', 'domain_user', 'password'); };

$pwlogin->{'windowsdomains'} = 'ABC';
eval { my $ret = $pwlogin->login_num($userinfo->{'num'}, $initials); };
like($@, qr/$not_configured/i, 'Got expected error message back when user not configured for domain authentication');

# LDAP
my $ldap;

%IBEX::_LOGIN::USER_LOOKUP::site_info = ();
set_field('org', "site=$SITE", 'ldapserver', '');
set_field('org', "site=$SITE", 'ldapport', '');
eval { $ldap = IBEX::LOGIN::LDAP->new($userinfo->{'num'}, $SITE, $IDB); };
like($@, qr/LDAP not configured for site/i, 'Got expected LDAP not configured error response for site not set up for LDAP login');

%IBEX::_LOGIN::USER_LOOKUP::site_info = ();
set_field('org', "site=$SITE", 'ldapserver', 'localhost');
set_field('org', "site=$SITE", 'ldapport', '');
eval { $ldap = IBEX::LOGIN::LDAP->new($userinfo->{'num'}, $SITE, $IDB); };
like($@, qr/LDAP not configured for site/i, 'Got expected LDAP not configured error response for site not set up for LDAP login');

%IBEX::_LOGIN::USER_LOOKUP::site_info = ();
set_field('org', "site=$SITE", 'ldapserver', '');
set_field('org', "site=$SITE", 'ldapport', 25);
eval { $ldap = IBEX::LOGIN::LDAP->new($userinfo->{'num'}, $SITE, $IDB); };
like($@, qr/LDAP not configured for site/i, 'Got expected LDAP not configured error response for site not set up for LDAP login');

%IBEX::_LOGIN::USER_LOOKUP::site_info = ();
set_field('org', "site=$SITE", 'ldapserver', 'localhost');
set_field('org', "site=$SITE", 'ldapport', 25);
eval { $ldap = IBEX::LOGIN::LDAP->new($userinfo->{'num'}, $SITE, $IDB); };
unlike($@, qr/LDAP not configured for site/i, 'Did not get LDAP not configured error response for site set up for LDAP login');

eval { $ldap->login(); };
is($@, IBEX::_LOGIN::USER_LOOKUP::MISSING_PASSWORD(),  'Missing password error thrown when performing LDAP login without password');

my $backup = $ldap->{'user'}->{'ldapdn'};
$ldap->{'user'}->{'ldapdn'} = undef;
eval { $ldap->login('A'); };
like($@, qr/User not configured for LDAP/i, 'Got expected error message when user not configured for LDAP authentication');
$ldap->{'user'}->{'ldapdn'} = $backup;

$pwlogin->{'windowsdomains'} = undef;
$pwlogin->{'ldap_required'} = 1;
eval { my $ret = $pwlogin->login_num($userinfo->{'num'}, $initials); };
like($@, qr/\S/, 'Got error message back when user not set up for LDAP authentication');

%IBEX::_LOGIN::USER_LOOKUP::site_info = ();

# Crypt
my $crypt;
eval { $crypt = IBEX::LOGIN::CRYPT->new($userinfo->{'loginid'}, $SITE, $IDB); };
isa_ok($crypt, 'IBEX::LOGIN::CRYPT', 'Got IBEX::LOGIN::CRYPT object back');

# All finished...  Cleanup
my $logg_delete = 'DELETE FROM logg WHERE site=? AND usr=?';
$IDB->execute($logg_delete, $SITE, $userinfo->{'num'}); ##get rid of the current invalid logins
$pwlogin->error_audit($userinfo->{'num'});
my $loggcount = $IDB->select_row("select count (*) as loggcount from logg where site = $SITE and usr = $userinfo->{'num'}")->{'loggcount'};
ok ($loggcount == 1, 'error_audit created an entry in the logg table');

$IDB->execute($logg_delete, $SITE, $userinfo->{'num'});

sub check_log {
my ($user,$page,$site,$status) = @_;

my $num_rows = @{$status};
my $sql = "SELECT TOP $num_rows * FROM logg WHERE usr=? AND site=? AND ref=? ORDER BY logdate DESC";
my $i;
while (my $row = $IDB->select_rows($sql,$user,$site,$page)) {
  ok($row->{'status'} eq $status->[$i++], "log entry $i with status $row->{'status'} matches");
}
}
