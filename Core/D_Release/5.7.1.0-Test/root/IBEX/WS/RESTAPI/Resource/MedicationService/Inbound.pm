## Package: IBEX::WS::RESTAPI::MedicationService::Inbound
##
## Purpose: Receives inbound medication service request
##
## Methods: 
##          handler
##          output
##
## Tests: IBEX_WS_RESTAPI_MedicationService_Inbound.t

package IBEX::WS::RESTAPI::Resource::MedicationService::Inbound;

use strict; 

use XML::Writer;

use Apache2::Const qw(:methods OK HTTP_METHOD_NOT_ALLOWED HTTP_UNSUPPORTED_MEDIA_TYPE NOT_FOUND);
use Apache2::RequestRec ();
use Apache2::RequestIO  ();

use base 'IBEX::WS::RESTAPI::Resource';

use IBEX::WS::RESTAPI::HTTPErrors qw(http_error);

# Default argument
use constant DEFAULT_ARGUMENTS => { %{ __PACKAGE__->SUPER::DEFAULT_ARGUMENTS() } };
  
use IBEX::WS::RESTAPI::Constants qw(:all);
use Data::Dumper;
    
## Method:  handler
## Purpose: Handle the inbound request and route according
##          to method type
##
## Params:  0: Apache2::RequestRec
##
## Returns: HTTP status code
sub handler {
  my ( $self, $r ) = @_;
  
  my $status_code;
  if ( $r->method() eq 'PUT' ) {
    $status_code = $self->output( $r );
  } else {
    $status_code = http_error($r, HTTP_METHOD_NOT_ALLOWED);
  }

  return $status_code;
}

## Method:  output
## Purpose: Output populated data
##
## Params:  0: Apache2::RequestRec
##
## Returns: boolean (SUCCESS/FAILURE)
sub output {
  my ( $self, $r) = @_;

  # Only process 'application/xml' requests
  if ( $self->get_format($r) ne APPLICATION_XML() ) {
    return http_error($r, HTTP_UNSUPPORTED_MEDIA_TYPE);
  }

  # Output response
  my $xml;
  my $writer = XML::Writer->new( OUTPUT => \$xml );
  $writer->xmlDecl('ISO-8859-1');
  $writer->startTag('MedicationServiceResponse');
  $writer->endTag('MedicationServiceResponse');
  
  $r->content_type('text/xml');
  $r->print( $xml );
  
  return OK;
}

1;

