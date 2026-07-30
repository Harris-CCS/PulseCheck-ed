## Package: IBEX::WS::RESTAPI::Resource::Patient::Billing
##
## Purpose: Returns the patient's billing information 
##
## Methods: handler
##          output
##          populate
##          cpts_requested
##          svcs_requested
##          _add_services
##          _add_cpts
##
## Tests: IBEX_WS_RESTAPI_Resource_Patient_Billing.t

package IBEX::WS::RESTAPI::Resource::Patient::Billing;

use strict;

use XML::Writer;
use Apache2::Const qw(:methods OK HTTP_METHOD_NOT_ALLOWED HTTP_UNSUPPORTED_MEDIA_TYPE NOT_FOUND FORBIDDEN);
use Apache2::RequestRec ();
use Apache2::RequestIO  ();

use base 'IBEX::WS::RESTAPI::Resource';

use IBEX::WS::RESTAPI::Resource::Patient::Billing::Services;
use IBEX::WS::RESTAPI::Resource::Patient::Billing::CPTs;
use IBEX::WS::RESTAPI::HTTPErrors qw(http_error);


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

  return http_error( $r, FORBIDDEN );
}

## Method:  output
## Purpose: Handle the inbound request and route according
##          to method type
##
## Params:  0: Apache2::RequestRec
##          1: IBEX::Patient
## Returns: HTTP status code
sub output {
  my ( $self, $r, $patient, $writer ) = @_;

  $writer->startTag('Billing');
  foreach my $section ( @{ $self->sections() } ) {
    $section->output( $r, $patient, $writer );
  }
  $writer->endTag('Billing');

  return $writer;
}

## Method:  populate
## Purpose: Handle the inbound request and route according
##          to method type
##
## Params:  0: Apache2::RequestRec
##          1: IBEX::Patient
## Returns: Status code
sub populate {
  my ( $self, $r, $patient ) = @_;

  # Reset errors
  $self->_reset();

  my $status = FAILURE();

  $self->{'billing_request'} = NO_BILLING_REQUESTED;
  if ($r->uri() =~ /api\/patient\/\d{14}\/billing$/) {

      $self->{'billing_request'} = SVCS_REQUESTED + CPTS_REQUESTED;
  }
  elsif ($r->uri() =~ /api\/patient\/\d{14}\/billing\/services$/) {
      $self->{'billing_request'} = SVCS_REQUESTED;
  }
  elsif ($r->uri() =~ /api\/patient\/\d{14}\/billing\/cpts$/) {
      $self->{'billing_request'} = CPTS_REQUESTED;
  }
  $status = $self->_add_services($r, $patient ) && $self->_add_cpts($r, $patient);

  return $status;
}

## Method:  _add_cpts
## Purpose: Add CPT section to the output XML 
##
## Params:  0: Apache2::RequestRec
##          1: IBEX::Patient
## Returns: Status code
sub _add_cpts{

  my ( $self, $r, $patient ) = @_;

  # Add CPTs
  my $cpts = IBEX::WS::RESTAPI::Resource::Patient::Billing::CPTs->new();
  if ($self->cpts_requested()) {
    if ( $cpts->populate( $r, $patient ) == FAILURE() ) {
      $self->_add_error( $cpts->errors() );
      return FAILURE();
    }
  }
  $self->_add_section($cpts);

  return SUCCESS();
}

## Method:  _add_services
## Purpose: Add CPT section to the output XML 
##
## Params:  0: Apache2::RequestRec
##          1: IBEX::Patient
## Returns: Status code
sub _add_services{

  my ( $self, $r, $patient ) = @_;

  # Add Services
  my $services = IBEX::WS::RESTAPI::Resource::Patient::Billing::Services->new();
  if ($self->services_requested()) {
    if ( $services->populate( $r, $patient ) == FAILURE() ) {
      $self->_add_error( $services->errors() );
      return FAILURE();
    }
  }
  $self->_add_section($services);

  return SUCCESS();
}

## Method:  cpts_requested
## Purpose: check to see if cpts were requested
##
## Returns: Boolean
sub cpts_requested {
  my $self = shift;

  if (exists $self->{'billing_request'} ) {
    return ($self->{'billing_request'} & CPTS_REQUESTED);
  }
  return FALSE;
}

## Method:  services_requested
## Purpose: check to see if services were requested
##
## Returns: Boolean
sub services_requested {
  my $self = shift;

  if (exists $self->{'billing_request'} ) {
    return ($self->{'billing_request'} & SVCS_REQUESTED);
  }
  return FALSE;
}

1;
