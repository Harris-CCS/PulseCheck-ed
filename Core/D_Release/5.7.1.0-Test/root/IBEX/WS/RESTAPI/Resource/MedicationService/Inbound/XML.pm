use strict;

## Package: IBEX::WS::RESTAPI::Resource::MedicationService::Inound::XML
##
## Purpose: Parses XML request 
##
## Methods: 
##          doctor_elements
##          errors
##          is_blank
##          medication_elements
##          new
##          parse
##          patient_elements
##          raw
##          user_elements
##          _add_error
##          _reset
##          _reset_errors
##
package IBEX::WS::RESTAPI::Resource::MedicationService::Inbound::XML;

use IBEX::WS::RESTAPI::Constants qw(:all);

use XML::Simple;

use constant {
    FAILURE                      => 0,
    SUCCESS                      => 1,
    ORDERED_MEDICATION_STATUS    => 'ORDERED',
    ERROR_INVALID_XML            => 'Incoming XML is not valid: %s',
    ERROR_MISSING_XML            => 'Incoming XML is blank or not defined ',
    ERROR_MISSING_REQUIRED_FIELD => 'Missing required field: %s ',
    ERROR_NO_PATIENT_ELEMENTS    => 'Missing Patient XML Source element (%s) ',
    ERROR_NO_MEDICATION_ELEMENTS => 'Missing Medication XML Source element (%s) ',
    ERROR_NO_DOCTOR_ELEMENTS     => 'Missing Doctor XML Source element (%s) ',
    ERROR_NO_USER_ELEMENTS       => 'Missing User XML Source element (%s) ',
    ERROR_NO_DRUG_NAME_OR_CODE_ELEMENTS => 'Missing both medication DrugCode and DrugName elements from XML ',
};

# User elements
use constant REQUIRED_USER_ELEMENTS => qw[ HospitalId ];

# Doctor elements
use constant REQUIRED_DOCTOR_ELEMENTS => qw[ HospitalId ];

# Patient elements
use constant REQUIRED_PATIENT_ELEMENTS => qw[ Site AccountNumber ];

# Medication elements
use constant REQUIRED_MEDICATION_ELEMENTS => qw[ DrugName ];

# These properties will be reset before every call to parse
use constant RESET_PROPERTIES => qw[ patient_elements medication_elements doctor_elements user_elements raw escaped_xml ];

## Method: new
## Purpose: Constructor
## Parameters: new object
##
sub new {
  my $class = shift;

  # Bless class
  my $self = bless {}, $class;

  return $self;
}

## Method:  errors
## Purpose: List of errors that occured during the
##          the last call to
##          IBEX::WS::RESTAPI::Resource::MedicationService::Inbound::XML::parse.
##
## Params:  None
## Returns: arrayref
##
sub errors {
  my ($self) = @_;
  return defined $self->{ errors } ? $self->{ errors } : [];
}

# Method:  is_blank
# Purpose: Return true if a scalar is not defined or
#          contains only non-whitespace
#
# Params:  string
# Returns: boolean
#
sub is_blank {
  my ($self, $value) = @_;

  return TRUE() unless defined $value;
  return TRUE() unless $value =~ /\S/;

  return FALSE();
}

# Method:  parse
# Purpose: Parses XML for status that need to be updated
#          If any errors occurs, it will return FALSE and populate
#          IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::errors
#          with any error messages.
#
# Params:  0: XML string
# Returns: boolean
#
sub parse {
  my ( $self, $string ) = @_;

  # Reset
  $self->_reset();
  $self->_reset_errors();
  
  # Verify $string is populated
  if ($self->is_blank($string)) {
    $self->_add_error( ERROR_MISSING_XML() );
    return FAILURE();  
  }
  
  # Create parser
  my $parser = new XML::Simple(
    'KeyAttr'       => '',
    'KeepRoot'      => TRUE(),
    'ForceArray'    => [],
    'SuppressEmpty' => FALSE()
  );

  # Parse XML and return hashref
  my $raw;
  eval { $raw = $parser->XMLin($string); };

  if ($@) {
    $self->_add_error( sprintf( ERROR_INVALID_XML(), $@ ) );
    return FAILURE();
  }

  # Get medication service
  my $medication_service = $raw->{ 'MedicationService' };
  if ( ! defined $medication_service || ref $medication_service ne 'HASH' ) {
    $self->_add_error(
      sprintf( ERROR_MISSING_REQUIRED_FIELD(), '//MedicationService' ) );
    return FAILURE();
  }

  # Initialize properties for sections ( Patient, Medication, Doctor, User )
  $self->patient_elements( $medication_service->{ 'Patient' } );
  $self->doctor_elements( $medication_service->{ 'Medication' }->{ 'Doctor' } );
  $self->user_elements( $medication_service->{ 'Medication' }->{ 'User' } );
  $self->medication_elements( $medication_service->{ 'Medication' } );

  # Save raw hash results and xml reqest escaped
  $self->{ 'raw' } = $raw;
  $self->{ 'escaped_xml' } = $parser->escape_value($string);

  # Validate required values for processing
  unless( $self->validate_required_elements() ) {
    return FAILURE();
  }

  return SUCCESS();
}

# Method: raw
# Purpose: Stores the unaltered hashref results
#          from XML::Simple
#
# Params: none
# Returns: hashref
#
sub raw {
  my $self = shift;
  return $self->{ 'raw' };
}

# Method: escaped_xml 
# Purpose: Stores the source xml string escaped
#
# Params: none
# Returns: source escaped xml string 
#
sub escaped_xml {
  my $self = shift;
  return $self->{ 'escaped_xml' };
}

# Method: patient_elements
# Purpose: Getter/Setter Return the patient elements that were
#          found when the XML was parsed
#
# Params: none
# Returns: hashref
#
sub patient_elements {
  my ($self,$value) = @_;

  if ( defined $value and ref $value eq 'HASH' ) {
    $self->{ 'patient_elements' } = $value;
    return '';
  }

  return defined $self->{ 'patient_elements' } ? $self->{ 'patient_elements' } : {};
}

# Method: medication_elements
# Purpose: Getter/Setter Return the medication elements that were
#          found when the XML was parsed
#
# Params: none
# Returns: hashref
#
sub medication_elements {
  my ($self,$value) = @_;

  if ( defined $value and ref $value eq 'HASH' ) {
    $self->{ 'medication_elements' } = $value;
    return '';
  }
  
  return ( defined $self->{ 'medication_elements' } ? $self->{ 'medication_elements' } : {} );
}

# Method: doctor_elements
# Purpose: Getter/Setter Return the doctor elements that were
#          found when the XML was parsed
#
# Params: none
# Returns: hashref
#
sub doctor_elements {
  my ($self,$value) = @_;

  if ( defined $value and ref $value eq 'HASH' ) {
    $self->{ 'doctor_elements' } = $value;
    return '';
  }

  return ( defined $self->{ 'doctor_elements' } ? $self->{ 'doctor_elements' } : {} );
}

# Method: user_elements
# Purpose: Getter/Setter Return the user elements that were
#          found when the XML was parsed
#
# Params: none
# Returns: hashref
#
sub user_elements {
  my ($self,$value) = @_;

  if ( defined $value and ref $value eq 'HASH' ) {
    $self->{ 'user_elements' } = $value;
    return '';
  }

  return defined $self->{ 'user_elements' } ? $self->{ 'user_elements' } : {};
}

# Method:  _add_error
# Purpose: Adds error message to Configuration::errors
# Params:  string
# Returns: Nothing
#
sub _add_error {
  my ( $self, $error ) = @_;

  if ( !defined $self->{ errors } ) {
    $self->{ errors } = [];
  }
  
  if (ref($error) eq 'ARRAY') {
    push @{ $self->{ errors } }, @{ $error };  
  } else {
    push @{ $self->{ errors } }, $error;  
  }

}

# Method:  is_error
# Purpose: Checks to see if errors were created 
# Params: none 
# Returns: boolean 
#
sub is_error {
  my ( $self ) = @_;

  if ( exists $self->{ 'errors' } &&
       ref $self->{ 'errors' } eq 'ARRAY' &&
       scalar( @ { $self->{ 'errors' } } ) ) {
         return 1;
  }
  return 0;
  
}

## Method:  _reset
## Purpose: Resets the errors array and any properties
##          that would be populated as part of a
##          call to TransferTool::Config::Parse()
## Params:  none
## Returns: none
##
sub _reset {
  my $self = shift;

  # Reset errors array
  $self->_reset_errors();

  foreach my $property ( RESET_PROPERTIES() ) {
    delete $self->{ $property };
  }

}

## Method:  _reset_errors
## Purpose: Resets the errors array 
##
## Params:  none
## Returns: none
##
sub _reset_errors {
  my $self = shift;

  # Reset errors array
  $self->{ errors } = [];

}

## Method: get_attribute 
## Purpose: Getter for attribute values 
##
## Params: string 
## Returns: empty or string/integer
##
sub get_attribute {
  my ( $self, $attribute ) = @_;

  if ( exists $self->{ 'raw' }->{ 'MedicationService' }->{ $attribute } && 
       defined $self->{ 'raw' }->{ 'MedicationService' }->{ $attribute } ) {
         return $self->{ 'raw' }->{ 'MedicationService' }->{ $attribute };
  }

  return '';
}

# Method: validate_required_elements() 
# Purpose: Make sure required values are in XML for processing 
#
# Params: none 
# Returns: boolean 
#
sub validate_required_elements {
  my ( $self ) = @_;

  # only validate user elements for all update orders other than NEW
  if ( lc( ORDERED_MEDICATION_STATUS() ) ne lc( $self->medication_elements()->{ 'Status' } ) ) {
    for my $key ( REQUIRED_USER_ELEMENTS() ) {
      unless ( exists $self->user_elements()->{ $key } && defined $self->user_elements()->{ $key } ) {
        $self->_add_error( sprintf( ERROR_NO_USER_ELEMENTS(), $key ) );
      }
    }
  }

  # only validate doctor elements for NEW orders
  if ( lc( ORDERED_MEDICATION_STATUS() ) eq lc( $self->medication_elements()->{ 'Status' } ) ) {
    for my $key ( REQUIRED_DOCTOR_ELEMENTS() ) {
      unless ( exists $self->doctor_elements()->{ $key } && defined $self->doctor_elements()->{ $key } ) {
        $self->_add_error( sprintf( ERROR_NO_DOCTOR_ELEMENTS(), $key ) );
      }
    }
  }

  for my $key ( REQUIRED_PATIENT_ELEMENTS() ) {
    unless ( exists $self->patient_elements()->{ $key } && defined $self->patient_elements()->{ $key } ) {
      $self->_add_error( sprintf( ERROR_NO_PATIENT_ELEMENTS(), $key ) );
    }
  }

  unless ( exists $self->medication_elements()->{ 'DrugCode' }  && 
           $self->medication_elements()->{ 'DrugCode' } =~ /\S/ ) { 
  }

  unless ( exists $self->medication_elements()->{ 'DrugName' }  && 
           $self->medication_elements()->{ 'DrugName' } =~ /\S/ ) { 
  }

  my $drug_code_flag = 0;
  my $drug_name_flag = 0;
  unless ( exists $self->medication_elements()->{ 'DrugName' }  && 
           $self->medication_elements()->{ 'DrugName' } =~ /\S/ ) { 
             $drug_name_flag = 1;
  }

  unless ( exists $self->medication_elements()->{ 'DrugCode' }  && 
           $self->medication_elements()->{ 'DrugCode' } =~ /\S/ ) {
             $drug_code_flag = 1;
  }

  # must have one or the other for all new, update and free text entries
  if ( $drug_name_flag && $drug_code_flag ) {
    $self->_add_error( sprintf( ERROR_NO_DRUG_NAME_OR_CODE_ELEMENTS() ) );
  }

  # any errors from validation and return failure to caller
  unless( $self->is_error() ) {
    return SUCCESS();
  }

  return FAILURE();
}

# Method: check_attributes() 
# Purpose: Make sure required attribute values are defined 
#
# Params: none 
# Returns: boolean 
#
sub check_attributes {
  my ( $self ) = @_;

  # all values must be defined
  return SUCCESS() if ( defined $self->get_attribute( 'HSFSessionId' )    &&
                        defined $self->get_attribute( 'SourceHost' )      &&
                        defined $self->get_attribute( 'SourcePort' )      &&
                        defined $self->get_attribute( 'SourceProtocol' )  &&
                        defined $self->get_attribute( 'SourceNameSpace' ) );

  return FAILURE();
}

1;
