use strict;

## Package: IBEX::WS::RESTAPI::Interfaces::XML
##
## Purpose: Parses XML request 
##
## Methods: 
##          errors
##          is_blank
##          new
##          _add_error
##          _reset_errors
##
package IBEX::WS::RESTAPI::Interfaces::XML;

use IBEX::WS::RESTAPI::Constants qw(:all);

use XML::Simple;
use MIME::Base64;

use constant {
    ERROR_INVALID_XML => 'Incoming XML is not valid: %s',
    ERROR_MISSING_XML => 'Incoming XML is blank or not defined.',
    ERROR_MISSING_REQUIRED_FIELD =>
      'Unable to parse incoming XML. Missing required field: %s.',
    ERROR_NO_PATIENT_ELEMENTS =>
      'Unable to parse incoming XML.  No <Patient> elements defined.',
    ERROR_NO_MEDICATION_ELEMENTS =>
      'Unable to parse incoming XML.  No <Medication> elements defined.',
    ERROR_NO_DOCTOR_ELEMENTS =>
      'Unable to parse incoming XML.  No <Doctor> elements defined.',
    ERROR_NO_USER_ELEMENTS =>
      'Unable to parse incoming XML.  No <User> elements defined.',
};

# These properties will be reset before every call to parse
use constant RESET_PROPERTIES => [ 'action', 'timestamp', 'allergies', 
                                   'customcodes', 'directives', 'guarantor',
                                   'identification', 'insurance', 'medications',
                                   'merge', 'message', 'nextofkin', 'problems', 
                                   'rawmessage', 'visit', 'vitalsigns', 'raw', 'escaped_xml' ];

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
## Purpose: List of errors that occured during process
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

# Method: action
# Purpose: Getter/Setter that sets property action
#
# Params: none or property value
# Returns: property value or empty
#
sub action {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ action } = $value;
  } else {
      return $self->{ action };
  }
}

# Method: hsf_session_id 
# Purpose: Getter/Setter that sets property hsf_session_id 
#
# Params: none or property value
# Returns: property value or empty
#
sub  hsf_session_id {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ hsf_session_id } = $value;
  } else {
      return $self->{ hsf_session_id };
  }
}

# Method: source_host 
# Purpose: Getter/Setter that sets property source_host 
#
# Params: none or property value
# Returns: property value or empty
#
sub source_host {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ source_host } = $value;
  } else {
      return $self->{ source_host };
  }
}

# Method: source_port
# Purpose: Getter/Setter that sets property source_port 
#
# Params: none or property value
# Returns: property value or empty
#
sub source_port {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ source_port } = $value;
  } else {
      return $self->{ source_port };
  }
}

# Method: source_protocol
# Purpose: Getter/Setter that sets property source_protocol 
#
# Params: none or property value
# Returns: property value or empty
#
sub source_protocol {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ source_protocol } = $value;
  } else {
      return $self->{ source_protocol };
  }
}

# Method: source_name_space 
# Purpose: Getter/Setter that sets property source_name_space 
#
# Params: none or property value
# Returns: property value or empty
#
sub  source_name_space {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ source_name_space } = $value;
  } else {
      return $self->{ source_name_space };
  }
}

# Method: sending_user 
# Purpose: Getter/Setter that sets property sending_user 
#
# Params: none or property value
# Returns: property value or empty
#
sub  sending_user {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ sending_user } = $value;
  } else {
      return $self->{ sending_user };
  }
}

# Method: timestamp
# Purpose: Getter/Setter that sets property timestamp
#
# Params: none or property value
# Returns: property value or empty
#
sub timestamp {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ timestamp } = $value;
  } else {
      return $self->{ timestamp };
  }
}

# Method: message_type 
# Purpose: Getter that gets property message
#
# Params: none
# Returns: string 
#
sub message_type {
  my ( $self ) = @_;
  return $self->{ message_type };
}

# Method: event_type 
# Purpose: Getter that gets property event_type 
#
# Params: none
# Returns: string 
#
sub event_type {
  my ( $self ) = @_;
  return $self->{ event_type };
}

# Method: message 
# Purpose: Getter/Setter that sets property message
#
# Params: none or property value
# Returns: hash ref
#
sub message {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ message } = $value;
    # also set properties message_type and event_type
    $self->{ message_type } = $value->{Type};
    $self->{ event_type } = $value->{Event};
  } else {
      return $self->{ message };
  }
}

# Method: rawmessage 
# Purpose: Getter/Setter that sets property rawmessage
#
# Params: none or property value
# Returns: hash ref
#
sub rawmessage {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    # source is HL7 original message base64 encoded
    $self->{ rawmessage } = decode_base64($value);
  } else {
      return $self->{ rawmessage };
  }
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

  foreach my $property ( @{ RESET_PROPERTIES() } ) {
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

1;



