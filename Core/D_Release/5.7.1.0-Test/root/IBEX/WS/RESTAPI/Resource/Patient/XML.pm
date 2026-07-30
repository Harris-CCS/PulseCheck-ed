## Package: IBEX::WS::RESTAPI::Resource::Patient::XML
##
## Purpose: Returns the patient's chart xml (ibex5l)
##
## Methods: get_site_emr
##          handler
##          patient_xml
##
## Tests: IBEX_WS_RESTAPI_Patient.t

package IBEX::WS::RESTAPI::Resource::Patient::XML;

use strict;

use Apache2::Const qw(:methods OK HTTP_METHOD_NOT_ALLOWED HTTP_UNSUPPORTED_MEDIA_TYPE NOT_FOUND);
use Apache2::RequestRec ();
use Apache2::RequestIO  ();

use base 'IBEX::WS::RESTAPI::Resource';
use IBEX::Org;
use IBEX::EMR::XML;
use IBEX::WS::RESTAPI::HTTPErrors qw(http_error);

use constant {
  APPLICATION_XML   => 'application/xml',
  INTERFACE_USER_ID => 1,
  TEXT_XML          => 'text/xml',
  
};

# Error messages
use constant {
  ERROR_INVALID_IBEX        => 'Invalid IBEX number (%s).',
  ERROR_PATIENT_IS_INACTIVE => 'Invalid IBEX number (%s). Patient is inactive.',
};

# Default argument
use constant DEFAULT_ARGUMENTS =>
    { %{ __PACKAGE__->SUPER::DEFAULT_ARGUMENTS() }, 'emr' => {}, };

## Method:  get_site_emr
## Purpose: Return site's IBEX::EMR::XML object.  
##
## Params:  0: site ID
## Returns: IBEX::EMR::XMl
sub get_site_emr {
  my ($self, $site) = @_;
  
  # Get site information
  my $org = IBEX::Org->new($site);
  
  # Load site's EMR if not defined or site options have changed
  # PC-21948: Always create a new EMR XML object
  #if ((! defined $self->{ sites }->{ $site } ) || ($org->get_field('datechg') > $self->{ sites_timestamp }->{ $site }) ) {
    $self->{ sites }->{ $site } = IBEX::EMR::XML->new( INTERFACE_USER_ID(), $site );
    $self->{ sites_timestamp}->{ $site } = $org->get_field('datechg');
  #}
  
  return $self->{ sites }->{ $site };
  
}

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

## Method:  patient_xml
## Purpose: Displays patient's XML
##
## Params:  0: Apache2::RequestRec
##          1: ibex
## Returns: HTTP status code
sub patient_xml {
  my ( $self, $r, $ibex ) = @_;

  # Only process 'application/xml' requests
  if ( $self->get_format($r) ne APPLICATION_XML() ) {
    return http_error($r, HTTP_UNSUPPORTED_MEDIA_TYPE);
  }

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

  # Create patients xml
  my $xml;
  my $emr = $self->get_site_emr( $site );
  $emr->add_to_patient_list($ibex);
  $emr->output( \$xml );
    
  # Set Content-type to xml
  $r->content_type('text/xml');
  $r->print($xml);

  return OK;

}

1;

