use strict;

## Package: IBEX::WS::RESTAPI::Resource::TPED::Logger::XML
##
## Purpose: Parses XML request 
##
## Methods: 
##          errors
##          is_blank
##          new
##          parse
##          _add_error
##          _reset
##          _reset_errors
##          message_id
##	    raw_message
##	    is_error
##
package IBEX::WS::RESTAPI::Resource::TPED::Logger::XML;

use IBEX::WS::RESTAPI::Constants qw(:all);

use XML::Simple;

use constant {
    ERROR_INVALID_XML            => 'Incoming XML is not valid: %s',
    ERROR_MISSING_XML            => 'Incoming XML is blank or not defined.',
    ERROR_MISSING_REQUIRED_FIELD => 'Unable to parse incoming XML. Missing required field: %s.',
};

# These properties will be reset before every call to parse
use constant RESET_PROPERTIES => [ 'message_id', 'is_error', 'raw_message' ];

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
##          the last call to parse()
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

## Method:  parse
## Purpose: Parses XML for status that need to be updated
##          If any errors occurs, it will return FALSE and populate
##          IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::errors
##          with any error messages.
##
## Params:  0: XML string
## Returns: boolean
##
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
    'KeyAttr'       => '',
    'KeepRoot'      => TRUE(),
    'ForceArray'    => [],
    'SuppressEmpty' => TRUE()
  );

  # Parse XML and return hashref
  my $raw;
  eval { $raw = $parser->XMLin($string); };
  if ($@) {
    $self->_add_error( sprintf( ERROR_INVALID_XML(), $@ ) );
    return FAILURE();
  }

  # Get tped message id
  my $message_id = $raw->{'Request'}->{ 'MessageID' };
  if ( ! defined $message_id ) {
    $self->_add_error(
      sprintf( ERROR_MISSING_REQUIRED_FIELD(), '//MessageID' ) );
    return FAILURE();
  }
  $self->{ message_id } = $message_id;
  
  # Get tped log entry message 
  my $raw_message = $raw->{'Request'}->{ 'Message' };
  if ( ! defined $raw_message ) {
    $self->_add_error(
      sprintf( ERROR_MISSING_REQUIRED_FIELD(), '//Message' ) );
    return FAILURE();
  }
  $self->{ raw_message } = $raw_message;

  # Get status of message either error or success entry
  my $is_error = $raw->{'Request'}->{ 'IsError' };
  if ( ! defined $is_error ) {
    $self->_add_error(
      sprintf( ERROR_MISSING_REQUIRED_FIELD(), '//IsError' ) );
    return FAILURE();
  }
  $self->{ is_error } = ( $is_error eq 'true' ? TRUE() : FALSE() );

  return SUCCESS();
}

# Method: message_id
# Purpose: Return parsed message_id
#          found when the XML was parsed
#
# Params: none
# Returns: integer
#
sub message_id {
  my $self = shift;
  return $self->{ 'message_id' };
}

# Method: raw_message
# Purpose: Return parsed raw_message
#          found when the XML was parsed
#
# Params: none
# Returns: string
#
sub raw_message {
  my $self = shift;
  return $self->{ 'raw_message' };
}

# Method: is_error
# Purpose: Return parsed error_status
#          found when the XML was parsed
#
# Params: none
# Returns: boolean 
#
sub is_error {
  my $self = shift;
  return $self->{ 'is_error' };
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

