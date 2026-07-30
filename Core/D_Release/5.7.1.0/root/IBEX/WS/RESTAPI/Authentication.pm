use strict;

## The IBEX::WS::RESTAPI::Authentication provides basic authentication for REST API
##
## Package: IBEX::WS::RESTAPI::Authentication
##
## Purpose: PerlAuthenHandler to authenticate API users.
## http://perl.apache.org/docs/2.0/user/handlers/http.html#PerlAuthenHandler
##
## Methods: authenticate
##          handler
##          _audit_login
##          _get_api_user
##          _get_dbh
##
## Tests: IBEX_WS_RESTAPI_Authentication.t

package IBEX::WS::RESTAPI::Authentication;

use warnings FATAL=>'closure';
use diagnostics;

use Apache2::RequestRec ();
use Apache2::RequestIO  ();
use Apache2::Access ();
use Apache2::Const qw(OK HTTP_OK AUTH_REQUIRED HTTP_UNAUTHORIZED);

use Digest::SHA1 qw(sha1_base64);
use DBI;

use IBEX::WS::RESTAPI::HTTPErrors qw(http_error);

use constant {
    AUTHENTICATE_QUERY => 'SELECT id, drs_num, username, password, salt, active from api_users where username = ?',
    SUCCESSFUL_LOGIN => 'UPDATE api_users set last_login = SYSUTCDATETIME(), ip_address = ? where id = ?',
};

## Method: authenticate
##
## Purpose: Authenticate user by verifying their username and password.
##
## Parameters: 0 - Apache2::RequestRec
##             1 - username
##             2 - password
##
## Returns: Apache2::Const::OK if the user is successfully authenticated
##          Apache2::Const::HTTP_UNAUTHORIZED if the user has invalid credentials.
sub authenticate {
    my ($r, $username, $password ) = @_;
    
    # Connect to IBEX database
    my $dbh = DBI->connect('dbi:ODBC:IBEX')
        || die "Unable to connect to IBEX database to validate authentication: $DBI::errstr";
    
    # Retrieve user's information from IBEX.api_users table
    if (defined (my $user = _get_api_user($r, $dbh, $username))) {
        
        # Deny access if user is not active
        if ($user->{active} == 0) {
            $r->log_reason(sprintf("User %s is not active.", $username), $r->filename);
            return HTTP_UNAUTHORIZED;
        }
        
        # Deny access if password hashes do not match
        my $password_hash = sha1_base64($password . $user->{ salt } );
        if ($user->{password} ne $password_hash) {
            $r->log_reason(sprintf("Invalid password for user %s.", $username), $r->filename);
            return HTTP_UNAUTHORIZED;
        }
        
        # Save drs_num in request's pnotes for future retrieval
        $r->pnotes( drs_num => $user->{ drs_num } );
        _audit_login($r, $dbh, $user);
        return OK;
        
    }
    
    # User does not exist
    $r->log_reason(sprintf("User %s does not exist in IBEX.api_users table.", $username), $r->filename);
    return HTTP_UNAUTHORIZED;
}

## Method: handler
##
## Purpose: Handle incoming mod_perl request.
##
## Parameters: 0 - Apache2::RequestRec
##
## Returns: Apache2::Const Constant
sub handler {
  my $r = shift;
  
  # Get user's password using Apache2::Access::get_basic_auth_pw from the request header.
  # The $result should be Apache2::Const::OK if the $passwd value is set (and assured a correct
  # value in $r->user); otherwise it returns an error code, either Apache2::Const::HTTP_INTERNAL_SERVER_ERROR
  # if things are really confused, Apache2::Const::HTTP_UNAUTHORIZED if no authentication at
  # all seemed to be in use, or Apache2::Const::DECLINED if there was authentication,
  # but it wasn't Basic (in which case, the caller should presumably decline as well).
  my ($result, $password) = $r->get_basic_auth_pw();
  return $result if $result != OK;
  
  # Get request's username
  my $username = $r->user;
  
  # If either $username or $password is not defined
  unless ($username && $password) {
    $r->note_basic_auth_failure();
    return AUTH_REQUIRED;
  }
  
  # Autenticate user
  my $status_code = authenticate($r, $username, $password);
  
  # Display custom error message if response
  # is not Apache2::Const::OK
  if ($status_code != OK) {
    return http_error($r, $status_code);
  }
  
  return $status_code;
  
}

## Method: _audit_login
##
## Purpose: Audit user's successful login
##
## Parameters: 0 - Apache2::RequestRec
##             1 - IBEX database handler
##             2 - User
##
## Returns: Apache2::Const Constant
sub _audit_login {
    my ($r, $dbh, $user ) = @_;
    
    unless ( $dbh->do(SUCCESSFUL_LOGIN(), undef, $r->connection->remote_ip(), $user->{'id'}) ) {
        $r->log_error(sprintf "Unable to create audit entry for user %s (%s).",  $user->{'username'}, $user->{'id'});    
    }
    
}

## Method: _get_api_user
##
## Purpose: Retrieves the user's information from the IBEX.api_user table
##          (id, drs_num, username, password, salt, active) t
##
## Parameters: 0 - Apache2::RequestRec
##             1 - IBEX database handler
##             2 - username
##
## Returns: hashref containing results from IBEX.api_user table
sub _get_api_user {
    my ($r, $dbh, $username) = @_;
    
    # Query table api_users for user's information
    my $sth;
    
    # Prepare SQL query
    unless (defined ($sth = $dbh->prepare( AUTHENTICATE_QUERY() ) )) {
        $r->log_error("Unable to prepare query to retrieve api information: $DBI::errstr" );
        return;
    }
    
    # Execute SQL query
    my $user_information;
    if ( $sth->execute($username) ) {
        if (my $data = $sth->fetchrow_hashref()) {
            $user_information = $data;
        }
    } else {
        $r->log_error("Unable to execute query to retrieve api user information: $DBI::errstr" );
    }
    
    # Finish statement handle
    $sth->finish();
    
    return $user_information;
    
}

1;
