#Authenticate against the advanced administration password in the PulseCheck database (ibex2d)
#The primary purpose of the this handler is to protect the /perl-status branch.
#
#This is a reusable handler though and could be used for any web server branch that you wanted to protect from end users
#There are two packages/handlers here because security happens in two steps:
#
#apache_advanced_admin_handler does the database lookup to determine if the supplied password is correct
#apache_authz_handler determines if the specified user is alllowed in on every subsequent request
#
#The User value in the popup is ignored but the user must supply something
#
package apache_advanced_admin_handler;
use Apache2::Access      ();
use Apache2::RequestUtil ();
use Apache2::Const -compile => qw(OK DECLINED HTTP_UNAUTHORIZED);

use DBI;
use strict;

sub handler {
  my $r = shift;

  #get password from headers or return an error
  my ( $status, $password ) = $r->get_basic_auth_pw();
  return $status unless $status == Apache2::Const::OK;

  require lib40;
  my $db = IBEX::DB::opendb_DBI();
  my $res =
    $db->selectrow_arrayref( 'SELECT admpass FROM org WHERE site=1' );
  $db->disconnect();
  my $org_admpass = $res->[0];

  my $crypt = crypt( $password, $org_admpass );
  if ( $crypt eq $org_admpass ) {
    $r->push_handlers(
                   PerlAuthzHandler => \&apache_authz_handler::handler )
      ;    #chain a handler to handle the User header
    return Apache2::Const::OK;
  }
  else {
    $r->note_basic_auth_failure();
    return Apache2::Const::HTTP_UNAUTHORIZED;
  }
}

#this goes hand-in-hand with the apache_advanced_admin_handler above
#basically, if we get a user from above, that user is allowed in here (otherwise we would have returned HTTP_UNAUTHORIZED above)
package apache_authz_handler;

sub handler {
  my $r = shift;
  if ( $r->user() ) { return Apache2::Const::OK; }
  $r->note_basic_auth_failure();
  Apache2::Const::HTTP_UNAUTHORIZED;
}

1;
