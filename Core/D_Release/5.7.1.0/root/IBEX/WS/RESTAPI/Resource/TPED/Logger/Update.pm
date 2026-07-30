## Package: IBEX::WS::RESTAPI::Resource::TPED::Logger::Update
##
## Purpose: Receives inbound medication service request
##
## Methods: 
##          handler
##          output
##
## Tests: IBEX_WS_RESTAPI_TPED_Logger_Update.t

package IBEX::WS::RESTAPI::Resource::TPED::Logger::Update;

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
use IBEX::WS::RESTAPI::Resource::TPED::Logger;
use IBEX::WS::RESTAPI::Resource::TPED::Logger::XML;
    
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
    $status_code = $self->process_request( $r );
  } else {
    $status_code = http_error($r, HTTP_METHOD_NOT_ALLOWED);
  }

  return $status_code;
}

## Method:  process_request
## Purpose: Deterime TPED Log request type and execute
##
## Params:  0: Apache2::RequestRec
##
## Returns: boolean (SUCCESS/FAILURE)
##
sub process_request {
  my ( $self, $r) = @_;

  # Only process 'application/xml' requests
  if ( $self->get_format($r) ne APPLICATION_XML() ) {
    return http_error($r, HTTP_UNSUPPORTED_MEDIA_TYPE);
  }

  # Retrieve request body
  my $body = $self->body($r);

  unless ( defined $body ) {
      $self->_add_error( ERROR_MISSING_REQUEST_BODY() );
      return FAILURE();
  }

  # Parse inbound XML
  my $xml = IBEX::WS::RESTAPI::Resource::TPED::Logger::XML->new();
      
  if ( $xml->parse($body) == FAILURE() ) {
      $self->_add_error( $xml->errors() );
      $self->log_tped_error( join(',', map{$_}@{$xml->errors()}) );
      return FAILURE();
  }

  my $logger = IBEX::WS::RESTAPI::Resource::TPED::Logger->new();

  # Send update
  my $status_code = $logger->update_info( {
    message_id  => $xml->message_id(),
    raw_message => $xml->raw_message(),
    is_error    => $xml->is_error(),
  } );

  # return response to caller
  return $self->output( $r, $status_code);
}

## Method:  output
## Purpose: Output populated data
##
## Params:  0: Apache2::RequestRec
##
## Returns: boolean (SUCCESS/FAILURE)
sub output {
  my ( $self, $r, $status) = @_;

  # Output response
  my $xml;
  my $writer = XML::Writer->new( OUTPUT => \$xml );
  $writer->xmlDecl('ISO-8859-1');
  $writer->startTag('TouchPointLogUpdate');
    $writer->dataElement( 'Status', ( $status ? 'Success' : 'Failure' ) );
  $writer->endTag('TouchPointLogUpdate');
  
  $r->content_type('text/xml');
  $r->print( $xml );
  
  return OK;
}

1;

