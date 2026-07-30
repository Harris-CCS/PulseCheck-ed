## Package: IBEX::WS::RESTAPI::Router::LogFiles;
##
## Purpose: The IBEX::WS::RESTAPI::Router::Log package routes the incoming
##          request to the correct resource according to the URI.
##
## Methods: handler
##
## Tests: IBEX_WS_RESTAPI_LogFiles.t

package IBEX::WS::RESTAPI::Router::LogFiles;

use strict;

use Apache2::Const -compile => qw(:methods OK NOT_FOUND);
use Apache2::RequestRec ();
use Apache2::RequestIO  ();

use IBEX::WS::RESTAPI::Resource::ADTLog;
use IBEX::WS::RESTAPI::Resource::TwentyFourHrLog;

# Routes
our %routes;
$routes{ 'api/logfiles/adtlog/(\d{14})/(\d{14})$' } = IBEX::WS::RESTAPI::Resource::ADTLog->new();
$routes{ 'api/logfiles/twentyfourhrlog/(Archived|All)/(\d{14})/(\d{14})$' } = IBEX::WS::RESTAPI::Resource::TwentyFourHrLog->new();

## Method: handler
##
## Purpose: Handle incoming mod_perl request and route them to the
##          correct resource according to the uri.  If no match
##          is found, a 404 NOT FOUND error is returned.
##
## Parameters: 0 - Apache2::RequestRec
##
## Returns: Apache2::Const Constant
sub handler {

  my $r = shift;

  my $status_code = Apache2::Const::NOT_FOUND;

  foreach my $route ( keys %routes ) {

    if ( my @matches = ( $r->uri() =~ /$route/ ) ) {

      $status_code = $routes{ $route }->handler( $r, @matches );
    }
  }

  return $status_code;
} 

1;
