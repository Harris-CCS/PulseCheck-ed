#
#
# package Update::Session
#
#  Manage and create sessions
#     Session id transfered as cookie to user
#     Session content saved as file
#
package Update::Session;
use strict;

use base 'Exporter';

use CGI;
use CGI::Cookie;
use Digest::SHA qw (sha1_hex sha512 sha512_hex);
use MIME::Base64 qw (encode_base64 decode_base64);
use Crypt::CBC;
use List::Util qw (shuffle);
use Update::Config;
use Data::Dumper;
use CGI::Carp qw(warningsToBrowser fatalsToBrowser);

                                      

use constant ROOT_SESSION_DIR  =>  'C:\\perl_sessions\\';
use constant MAX_SESSION_TIME  =>  60 * 60 * 10;   # 10 Hours
use constant SENTINEL          =>  '[END_OF_ENCRYPTION]';





sub new {

  my ($class, %args) = @_;

  my $self;



  $self->{ '_username'      }  = $args{ 'username'      } || die "Need username";
  $self->{ '_session_id'    }  = $args{ 'session_id'    } || die "Need session_id";
  $self->{ '_auth_token'    }  = $args{ 'auth_token'    } || die "Need auth token";
  $self->{ '_session_vars'  }  = {};
  $self->{ '_ajax'          }  = 0;  # Session variables are getting deleted from ajax calls.
                                     # Set this to explicit 1 if doing ajax calls 

  bless $self, $class;

  $self->_init();



  return $self;

}



sub _init {
	my $self = shift;
  $self->_generate_encryption_handler();
  $self->_read_in_session_vars();
	

}



# ---------------------------------------------------------
# Accessors -----------------------------------------------
# ---------------------------------------------------------


sub get_ajax {
  my $self = shift;
  return $self->{'_ajax'};
}


sub get_auth_token {
  my $self = shift;
  return $self->{'_auth_token'};
}


sub get_cipher {
  my $self = shift;
  return $self->{'_cipher'};
}

sub get_session_id {
  my $self = shift;
  return $self->{'_session_id'};
}


sub get_session_vars {
  my $self = shift;
  return %{ $self->{'_session_vars'} } ;
}


sub get_username {
  my $self = shift;
  return $self->{'_username'};
}


# ---------------------------------------------------------
# Mutators ------------------------------------------------
# ---------------------------------------------------------

sub set_session_id {
  my ($self, $value) = @_;
  $self->{'_session_id'} = $value;
}


sub set_username {
  my ($self, $value) = @_;
  $self->{'_username'} = $value;
}

sub set_ajax {
  my ($self) = @_;
  $self->{'_ajax'} = 1;
}


# -------------------------------------------------------------------------------
# Static Functions --------------------------------------------------------------
# -------------------------------------------------------------------------------

# Create a new session that is empty and return the generated session_id
# ARGUMENTS  -   Expire     [Time in seconds, minutes, etc] (Default: 1 day)
#                Time_unit  [s(econd) m(inute), h(our), y(ear)]  (Default: 1 day)
#              * name       [Cookie Name]
#              * username
# RETURNS    - Session object
sub create_new_empty_session {
  my ($class, %args) = @_;

  unless (defined $args{'expire'}) {
    $args{'expire'} = 60*60*24; # 24 hours
  }
  unless (defined $args{'time_unit'}) {
  $args{'time_unit'} = 'm';
  }



  # Generate some random bytes as the nonce/one time pad to hash algorithm
  my $RANDOM_DATA_LENGTH = { 'long'  =>  2048,
                             'short' =>  256};
  my $random_data = _generate_psuedorandom_data( $RANDOM_DATA_LENGTH->{'long'} );
  my $auth_token  = sha512_hex(_generate_psuedorandom_data( $RANDOM_DATA_LENGTH->{'long'}, 0));

  my $cipher = Crypt::CBC->new( '-key'     =>  $auth_token,
                                '-cipher'  =>  'Blowfish');


  # Create a "Cryptographically" secure Session ID
  my $session_id = sha512_hex( $args{'username'} . time . $random_data );



  # Create the session file and store username/expire info into it
  open my $session, '>', ROOT_SESSION_DIR . $session_id . '.session' or die "Can't open $session_id.session: $!";

  my $max_expire = time + $args{'expire'} ;
  print $session  $cipher->encrypt("expire=$max_expire") . SENTINEL;





  close $session;
   
  # Send session cookie to browser
  my $QUERY    =  CGI->new;
  my $cookie   =  $QUERY->cookie('-name'    =>  $args{'name'},
                                 '-value'   =>  {'username'       => $args{'username'},
                                                 'session_id'     => $session_id,
                                                 'auth_token'     => $auth_token
                                                },
                                 '-expires' =>  "+$args{'expire'}$args{'time_unit'}",
                                 '-path'    =>  '/'
                              );
  print $QUERY->header('-cookie'  =>  $cookie);


   #Create the Session object and return it
  return new Update::Session( 'username'       =>  $args{'username'},
                              'session_id'     =>  $session_id,
                              'auth_token'     =>  $auth_token
                            );
  


}







# Create a new session after a successful login (Static Accessor)
#   Returns a new session object
# ARGUMENTS  - username
sub create_new_session {
	my ($class, $username) = @_;

  # Generate some random bytes as the nonce/one time pad to hash algorithm
  my $RANDOM_DATA_LENGTH = { 'long'  =>  2048,
                             'short' =>  256};
  my $random_data = _generate_psuedorandom_data( $RANDOM_DATA_LENGTH->{'long'} );
  my $auth_token  = sha512_hex(_generate_psuedorandom_data( $RANDOM_DATA_LENGTH->{'long'}, 0));

  my $cipher = Crypt::CBC->new( '-key'     =>  $auth_token,
                                '-cipher'  =>  'Blowfish');


 

  # Create a "Cryptographically" secure Session ID
  my $session_id = sha512_hex( $username . time . $random_data );



  # Create the session file and store username/expire info into it
  open my $session, '>', ROOT_SESSION_DIR . $session_id . '.session' or die "Can't open $session_id.session: $!";


  print $session $cipher->encrypt("username=$username") . SENTINEL;

  my $max_expire = time + MAX_SESSION_TIME ;
  print $session  $cipher->encrypt("expire=$max_expire") . SENTINEL;





  close $session;
   
  # Send session cookie to browser
  my $QUERY = CGI->new;
  my $auth_cookie =  $QUERY->cookie('-name'    =>  'ACCOUNT_COOKIE',
                                    '-value'   =>  {'username'       => $username,
                                                    'session_id'     => $session_id,
                                                    'auth_token'     => $auth_token
                                                   },
                                    '-expires' =>  '+2h',
                                    '-path'    =>  '/'
	                               );
  print "Set-Cookie: $auth_cookie\n";


  # Clear out old sessions
  Update::Session->_delete_zombie_sessions();

  
   #Create the Session object and return it
  return new Update::Session( 'username'       =>  $username,
                              'session_id'     =>  $session_id,
                              'auth_token'     =>  $auth_token
  	                        );

}


# Load an existing session and validate it
# ARGUMENTS  - None
sub load_session {
	my ($class) = @_;



  

  my $QUERY = CGI->new;
  my %account = $QUERY->cookie('ACCOUNT_COOKIE');


  


  if(!%account) {
  	_redirect();
  }

  unless (-e ROOT_SESSION_DIR . $account{'session_id'} . '.session'){
    _redirect();
  }

  open my $session_fh, '<',  ROOT_SESSION_DIR . $account{'session_id'} . '.session' or _redirect();


  my $time = (stat($session_fh))[8];
  my $expire = $time + MAX_SESSION_TIME;
  close $session_fh;

  if( time > $expire ){
  	 _redirect();
  }




  return new Update::Session( 'username'   => $account{'username'   },
  	                          'session_id' => $account{'session_id' },
                              'auth_token' => $account{'auth_token' }
  	                        );



}





# Load a session using a supplied session id
# ARGUMENTS  - session id
#              cookie_name
sub load_session_with_id {
  my ($class, $session_id, $cookie_name) = @_;

  my $QUERY = CGI->new;
  my %cookie = $QUERY->cookie($cookie_name);


  unless (%cookie) {
    return undef;
  }

  return new Update::Session( 'username'   => $cookie{'username'   },
                              'session_id' => $cookie{'session_id' },
                              'auth_token' => $cookie{'auth_token' }
                            );


}





# Return the ROOT_SESSION_DIR constant as a static call
# ARGUMENTS  - None
sub get_root_session_dir {
  return 'C:\\perl_sessions\\';

}






  





# -------------------------------------------------------------------------------
# Public Functions --------------------------------------------------------------
# -------------------------------------------------------------------------------


# Return the session expiration time
# ARGUMENTS  - None
sub get_expire_time {
  my ($self) = @_;

  open my $session_fh, '<',  ROOT_SESSION_DIR . $self->get_session_id() . '.session' or return undef;


  my $time = (stat($session_fh))[8];
  my $expire = $time + MAX_SESSION_TIME;
  close $session_fh;

  return $expire;

}





# Extend the session by increasing the file modified date,
#  and the access time, and the key: 'expire'
# ARGUMENTS  - None
sub extend_session {
  my ($self) = @_;
  my $success = 1;
  my $new_time = time() + MAX_SESSION_TIME;

  $self->set('expire', $new_time);
  unless (utime $new_time, $new_time, ROOT_SESSION_DIR . $self->get_session_id() . '.session') {
    $success = 0;
  }
  
  
  return $success;

}









# Log out and delete session
# ARGUMENTS  - None
sub logout {
	my ($self) = @_;
  
  $self->_delete_session_cookie();
  $self->_delete_zombie_sessions();
  print "Location: index.ibx\n\n";
  exit(0);
}






# Set session variable into session object
# ARGUMENTS  - Key
#              Value
sub set {
	my ($self, $key, $value) = @_;

	$self->{'_session_vars'}->{ $key } = $value;
}


# Get session variable from session file
# ARGUMENTS  - Key name
sub get {
	my ($self, $key) = @_;
	return $self->{'_session_vars'}->{$key} || undef;
}




# Encrypt the plaintext
# ARGUMENTS  - plaintext
sub encrypt {
  my ($self, $plaintext) = @_;

  return $self->get_cipher()->encrypt($plaintext);

}



# Decrypt the ciphertext
# ARGUMENTS  - ciphertext
sub decrypt {
  my ($self, $ciphertext) = @_;

  return $self->get_cipher()->decrypt($ciphertext);

}

















# -------------------------------------------------------------------------------
# Private Functions -------------------------------------------------------------
# -------------------------------------------------------------------------------


# Delete the session cookie on client and server side
# ARGUMENTS  - None
sub _delete_session_cookie {
	my ($self) = @_;
  my $QUERY = CGI->new;

  my $cookie = $QUERY->cookie('-name'    =>  'ACCOUNT_COOKIE',
                              '-value'   =>  '',
                              '-expires' =>  '-1y',
                              '-path'    =>  '/'
    	                        );
  print "Set-Cookie: $cookie\n";


  # Delete session file
  if (-e ROOT_SESSION_DIR . $self->get_session_id() . '.session') {
    unlink ROOT_SESSION_DIR . $self->get_session_id() . '.session';;
  }

}






# Delete any expired session files that have become zombies. These are files that have
#    expired and the user has moved on
# ARGUMENTS  - None
sub _delete_zombie_sessions {
	my ($self) = @_;

  opendir my $dir, ROOT_SESSION_DIR;
  my @files = readdir $dir;

  for my $file (@files) {
  	# Skip . and ..
  	if ($file =~ /^[\.]{1, 2}$/) {
  		next;
  	}

  	open my $fh, '<', ROOT_SESSION_DIR . $file or next;

    # Get the session expire time without parsing file, use create time + MAX_SESSION_TIME
  	my $time = (stat($fh))[8];
  	my $expire = $time + MAX_SESSION_TIME;

  	close $fh;

    if( time > $expire ){
    	unlink ROOT_SESSION_DIR . $file;
    }

  }
}





# Generate the Encryption Module Crypt::CBC
# ARGUMENTS  - None
sub _generate_encryption_handler {
  my ($self) = @_;

  my $cipher = Crypt::CBC->new( '-key'    =>  $self->get_auth_token(),
                                '-cipher' =>  'Blowfish'
                              );
  $self->{'_cipher'} = $cipher;

}





# Generate random
sub _generate_psuedorandom_data {
  my ($self, $length, $not_sha_512) = @_;

  my $random_data = '';
  my @possible_inputs = [('a'..'z'), ('A'..'Z'), (0..9)];

  # Shuffle the selection indexes for increased entropy
  @possible_inputs = shuffle(@possible_inputs);

  while ($length > 0) {

  	$random_data .= $possible_inputs[rand @possible_inputs];
  	$length -= 1;
  }

  if ($not_sha_512 == 1) {
  	return $random_data;  
  } 
  return sha512( $random_data );
  

  
}







# Read in the session variables into the session object
sub _read_in_session_vars {
	my $self = shift;

	open my $session, '<', ROOT_SESSION_DIR . $self->get_session_id() . '.session' or die "Can not open session";
  my $file_contents = '';

  while (my $line = <$session>) {
    $file_contents .= $line;
  }

  # Split on the sentinel to get each key=value encrypted block
  my $sentinel = quotemeta SENTINEL;
  my @ciphertexts = split /$sentinel/, $file_contents;

  for my $ciphertext (@ciphertexts) {
    my $plaintext = $self->decrypt($ciphertext);

    # Split on key=value
    my @pair = split '=', $plaintext;
    $self->set($pair[0], $pair[1]);

  }

 close ($session);
    

}





# No session for user, redirect to login page
sub _redirect {
	my $self = shift;
	print "Location:" . URI_ROOT . "index.ibx\n\n";
	exit(0);
}





# Check if user passed in a session cookie and verify existance server side
sub _session_exists {
  my $self = shift;


  # Create a CGI Query to get cookies
  my $QUERY = CGI->new();
 
  my %account = $QUERY->cookie('ACCOUNT_COOKIE');

  # No Cookie, generate a new session
  if(!%account) {
    return 0;
  }

  if( -e ROOT_SESSION_DIR . $account{'session_id'} . '.session') {

    $self->{'_session_id'    }   = $account{'session_id'};
  	return 1;
  }


  return 0;

}




# Save the session details into the session file
# ARGUMENTS  - None
sub save {
  my ($self) = @_;
  return;

  unless ( -e ROOT_SESSION_DIR . $self->get_session_id() . '.session') {
    return;
  }



  open my $session, '>', ROOT_SESSION_DIR . $self->get_session_id() . '.session' or die "Can't save session: $!";

  my %session_vars =  $self->get_session_vars();


  # Save all new variables by clearing out session file. NOT overwriting as this will clear the 
  #    file creation date used to determine expiration time efficiently
  # truncate $session, 0;

  
  
  while (my ($session_key, $session_value) = each %session_vars){

    my $line = $self->encrypt("$session_key=$session_value") . SENTINEL;


    print $session $line;
  }

  close $session;
  
}









# Save session variables to session file automatically
sub DESTROY {
	my $self = shift;




  $self->save();



}




1;
