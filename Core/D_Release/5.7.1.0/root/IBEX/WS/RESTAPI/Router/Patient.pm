## Package: IBEX::WS::RESTAPI::Router::Patient;
##
## Purpose: The IBEX::WS::RESTAPI::Router::Patient package routes the incoming
##          request to the correct resource according to the URI.
##
## Methods: handler
##
## Tests: IBEX_WS_RESTAPI_Patient.t

package IBEX::WS::RESTAPI::Router::Patient;

use strict;

use Apache2::Const -compile => qw(:methods OK NOT_FOUND);
use Apache2::RequestRec ();
use Apache2::RequestIO  ();

use IBEX::WS::RESTAPI::Resource::Patient;
use IBEX::WS::RESTAPI::Resource::Patient::XML;
use IBEX::WS::RESTAPI::Resource::Patient::Insurance;
use IBEX::WS::RESTAPI::Resource::Patient::ChartView;
use IBEX::WS::RESTAPI::Resource::Patient::DischargeInstructions;

# Routes
our %routes;
$routes{ 'api/patient/(\d{14})/patientxml$' } = IBEX::WS::RESTAPI::Resource::Patient::XML->new();
$routes{ 'api/patient/(\d{14})/insurance$' } = IBEX::WS::RESTAPI::Resource::Patient::Insurance->new();
$routes{ 'api/patient/(\d{14})/dischargeinstructions$' } = IBEX::WS::RESTAPI::Resource::Patient::DischargeInstructions->new();
$routes{ 'api/patient/(\d{14})/chartview/(\d+)$' } = IBEX::WS::RESTAPI::Resource::Patient::ChartView->new();
$routes{ 'api/patient/(\d{14})/(?!patientxml|chartview|dischargeinstructions|insurance)' } = IBEX::WS::RESTAPI::Resource::Patient->new();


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

