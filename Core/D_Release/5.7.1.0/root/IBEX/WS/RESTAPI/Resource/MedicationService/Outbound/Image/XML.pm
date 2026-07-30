use strict;

## Package: IBEX::WS::RESTAPI::Resource::MedicationService::Outbound::Image::XML
##
## Purpose: 
##
## Methods: new
##          errors
##          get_image_barcode_option
##          get_image_content
##          get_image_title
##          is_blank
##          parse
##          raw
##          _add_error
##          _reset
##          _reset_errors

package IBEX::WS::RESTAPI::Resource::MedicationService::Outbound::Image::XML;

use MIME::Base64;
use XML::Simple;

use IBEX::Patient;
use IBEX::Print;
use IBEX::Org;

use IBEX::WS::RESTAPI::Constants qw(:all);
use IBEX::WS::RESTAPI::Utils::FormatFiles;

use constant {
    ERROR_INVALID_XML => 'Incoming XML is not valid: %s',
    ERROR_MISSING_XML => 'Incoming XML is blank or not defined.',
    ERROR_MISSING_REQUIRED_FIELD =>
      'Unable to parse incoming XML. Missing required field: %s.',
    ERROR_NO_IMAGE_CONTENT =>
      'Unable to parse incoming XML. No <Image> tag found or <Image> content empty',
};

# These properties will be reset before every call to parse
use constant RESET_PROPERTIES => [ 'raw' ];

## Method: new
## Purpose: Constructor
## Parameters: new object
sub new {
  my $class = shift;

  # Bless class
  my $self = bless {}, $class;

  return $self;
}

## Method:  errors
## Purpose: List of errors that occured 
##
## Params:  None
## Returns: arrayref
sub errors {
  my ($self) = @_;

  return defined $self->{ 'errors' } ? $self->{ 'errors' } : [];
}

## Method: get_image_barcode_option
## Purpose: Return stored image barcode option sent in the request
##
## Params: none
## Returns: hashref
sub get_image_barcode_option {
  my $self = shift;
  
  return defined $self->{ 'ImageBarcodeStat' } ? $self->{ 'ImageBarcodeStat' } : [];
}

## Method: get_image_content
## Purpose: Return stored image content sent in the request
##
## Params: none
## Returns: hashref
sub get_image_content {
  my $self = shift;
  
  return defined $self->{ 'ImageContent' } ? $self->{ 'ImageContent' } : [];
}

## Method: get_image_title
## Purpose: Return the stored image title sent in the request
##
## Params: none
## Returns: hashref
sub get_image_title {
  my $self = shift;
  
  return defined $self->{ 'ImageTitle' } ? $self->{ 'ImageTitle' } : '';
}

## Method:  is_blank
## Purpose: Return true if a scalar is not defined or
##          contains only non-whitespace
##
## Params:  string
## Returns: boolean
sub is_blank {
  my ($self, $value) = @_;

  return TRUE() unless defined $value;
  return TRUE() unless $value =~ /\S/;

  return FALSE();
}

## Method:  parse
## Purpose: Parses XML and store image content,title and barcode option
##          If any errors occurs, it will return FALSE and populate
##          IBEX::WS::RESTAPI::Resource::MedicationService::Outbound::Image::XML::errors
##          with any error messages.
##
## Params:  0: XML string
## Returns: boolean
sub parse {
  my ( $self, $string ) = @_;

  # Reset
  $self->_reset();
  
  # Verify $string is populated
  if ($self->is_blank($string)) {
    $self->_add_error( ERROR_MISSING_XML() );
    return FAILURE();  
  }
  
  # Create parser
  my $parser = new XML::Simple(
      'KeepRoot'      => TRUE(),
  );

  # Parse XML and return hashref
  my $raw;
  eval { $raw = $parser->XMLin($string); };

  if ($@) {
    $self->_add_error( sprintf( ERROR_INVALID_XML(), $@ ) );
    return FAILURE();
  }

  # Get Image
  my $med_svc_image = $raw->{ 'Image' };

  if ( !defined $med_svc_image ) {

    $self->_add_error(
      sprintf( ERROR_MISSING_REQUIRED_FIELD(), 'Image' ) );
    return FAILURE();
  }

  # Get Image tag content
  my $image = $med_svc_image->{ 'content' };

  if ( !defined $image ) {

    $self->_add_error( ERROR_NO_IMAGE_CONTENT() );

    return FAILURE();
  }

  my $decoded_image = decode_base64($image);

  my @lines = split /\n/, $decoded_image;

  unless ( @lines ){

    $self->_add_error( ERROR_NO_IMAGE_CONTENT() );

    return FAILURE();
  }

  $self->{ 'ImageContent' } = \@lines;
  $self->{ 'ImageTitle' } = $med_svc_image->{ 'Title' };
  $self->{ 'ImageBarcodeStat' } = $med_svc_image->{ 'BarcodeStat' };

  # Save raw results
  $self->{ 'raw' }       = $raw;

  return SUCCESS();
}

## Method: raw
## Purpose: Stores the unaltered hashref results
##          from XML::Simple
##
## Params: none
## Returns: hashref
sub raw {
  my $self = shift;

  return $self->{ 'raw' };
}

## Method:  _add_error
## Purpose: Adds error message to Configuration::errors
## Params:  string
## Returns: Nothing
sub _add_error {
  my ( $self, $error ) = @_;

  if ( !defined $self->{ 'errors' } ) {
    $self->{ 'errors' } = [];
  }
  
  if (ref($error) eq 'ARRAY') {
    push @{ $self->{ 'errors' } }, @{ $error };  
  } else {
    push @{ $self->{ 'errors' } }, $error;  
  }

}

## Method:  _reset
## Purpose: Resets the errors array and any properties
##          that would be populated as part of a
##          call to TransferTool::Config::Parse()
## Params:  none
## Returns: none
sub _reset {
  my $self = shift;

  # Reset errors array
  $self->_reset_errors();

  foreach my $property ( @{ RESET_PROPERTIES() } ) {
    delete $self->{ $property };
  }

}

## Method:  _reset_errors
## Purpose: Resets the errors array 
##
## Params:  none
## Returns: none
sub _reset_errors {
  my $self = shift;

  # Reset errors array
  $self->{ 'errors' } = [];

}

1;

