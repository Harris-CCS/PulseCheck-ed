## Package: IBEX::WS::RESTAPI::Resource::Patient
##
## Purpose: Returns the patient's chart xml (ibex5l)
##
## Methods: get_site_emr
##          handler
##          patient_xml
##
## Tests: IBEX_WS_RESTAPI_Resource_Patient.t

package IBEX::WS::RESTAPI::Resource::Patient;

use strict;

use XML::Writer;

use Apache2::Const qw(:methods OK HTTP_METHOD_NOT_ALLOWED HTTP_UNSUPPORTED_MEDIA_TYPE NOT_FOUND);
use Apache2::RequestRec ();
use Apache2::RequestIO  ();

use base 'IBEX::WS::RESTAPI::Resource';

use IBEX::WS::RESTAPI::HTTPErrors qw(http_error);
use IBEX::WS::RESTAPI::Resource::Patient::Billing;

# Default argument
use constant DEFAULT_ARGUMENTS => { %{ __PACKAGE__->SUPER::DEFAULT_ARGUMENTS() } };
  
use IBEX::WS::RESTAPI::Constants qw(:all);
    
## Method:  handler
## Purpose: Handle the inbound request and route according
##          to method type
##
## Params:  0: Apache2::RequestRec
##          1: ibex
## Returns: HTTP status code
sub handler {
  my ( $self, $r, $ibex ) = @_;
  
  my $status_code;
  if ( $r->method() eq 'GET' ) {
    $status_code = $self->patient_xml( $r, $ibex );
  } else {
    $status_code = http_error($r, HTTP_METHOD_NOT_ALLOWED);
  }

  return $status_code;
}

## Method:  output
## Purpose: Output populated data
##
## Params:  0: Apache2::RequestRec
##          1: IBEX::Patient
##          2: XML::Writer
## Returns: boolean (SUCCESS/FAILURE)
sub output {
  my ( $self, $r, $patient, $writer) = @_;

  $writer->startTag('Patient', IBEX => $patient->ibex() );
  foreach my $section (@{ $self->sections() }) {
    $section->output($r, $patient, $writer)
  }
  $writer->endTag('Patient');
  
  return SUCCESS();
}
  

## Method:  patient_xml
## Purpose: Handle the inbound request and route according
##          to method type
##
## Params:  0: Apache2::RequestRec
##          1: ibex
## Returns: HTTP status code
sub patient_xml {
  my ( $self, $r, $ibex ) = @_;
  
  # Get patient information
  my $patient = $self->get_patient( $ibex );
  unless ( defined $patient ) {
    return http_error( $r, NOT_FOUND,
      { message => sprintf( ERROR_INVALID_IBEX(), $ibex ) } );
  }
  my $site = $patient->get_field('site');
  
  # Only process active patients
  if ($site < 1) {
    return http_error( $r, NOT_FOUND,
      { message => sprintf( ERROR_PATIENT_IS_INACTIVE(), $ibex ) } );
  }
  
  # Populate response.  If an error occurs, return an error messages
  if ($self->populate( $r, $patient) == FAILURE() ) {
    return http_error( $r, NOT_FOUND,
      { message => $self->errors() } ); 
  }
  
  # Output response
  my $xml;
  my $writer = XML::Writer->new( OUTPUT => \$xml );
  $writer->xmlDecl('ISO-8859-1');
  $self->output($r, $patient, $writer);
  
  $r->content_type('text/xml');
  $r->print( $xml );
  
  return OK;
}

## Method:  populate
## Purpose: Handle the inbound request and route according
##          to method type
##
## Params:  0: Apache2::RequestRec
##          1: IBEX::Patient
## Returns: HTTP status code
sub populate {
  my ( $self, $r, $patient ) = @_;
  
  # Reset errors and sections
  $self->_reset();
  
  my @sections;
  if ($r->uri() =~ /api\/patient\/(\d{14})\/billing/) {
    my $billing = IBEX::WS::RESTAPI::Resource::Patient::Billing->new();
    if ($billing->populate($r, $patient) == FAILURE()) {
      $self->_add_error( $billing->errors() );
      return FAILURE();  
    }
    $self->_add_section($billing);
  }
  
  return SUCCESS();
}

1;

