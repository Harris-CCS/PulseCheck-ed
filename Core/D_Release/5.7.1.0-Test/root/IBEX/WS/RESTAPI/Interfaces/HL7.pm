use strict;

## Package: IBEX::WS::RESTAPI::Interfaces::HL7;
##
## Purpose: Common functionality for all inbounds 
##
## Methods: db
##	    logger 
##	    xml 
##	    error 
##
package IBEX::WS::RESTAPI::Interfaces::HL7;

use IBEX::DB;
use IBEX::WS::RESTAPI::Interfaces::TPED::Logger;

use constant {
  TRUE  => 1,
  FALSE => 0,
};

## Interface ID
use constant INSTANCE_IDS => {
  'ADT' => 600,
};

# Method: new
# Purpose: creates instance of class 
#
# Params: 0: lass name 
#         1:
#
# Returns: object instance 
#
sub new {
  my $class = shift;

  my $self = {};
  bless $self, $class;
  
  return $self;
}

# Method: db
# Purpose: Getter/Setter IBEX::DB handle property 
#
# Params: 1: IBEX::DB - optional 
# Returns: Property value 
#
sub db {
  my ( $self, $value ) = @_;

  if ( defined $value && ref $value eq 'IBEX::DB' ) {
    $self->{ db } = $value;
  } elsif ( ! defined $self->{ db } ) {
      $self->{ db } = IBEX::DB->allocate();
  }
  return $self->{ db };
}

# Method: logger
# Purpose: Getter/Setter for property 
#
# Params: IBEX::WS::RESTAPI::Interfaces::TPED::Logger instance 
# Returns: Property value 
#
sub logger {
  my ( $self, $value ) = @_;

  return $self->{ 'logger' } if ( ref $self->{ 'logger' } eq 'IBEX::WS::RESTAPI::Interfaces::TPED::Logger' );

  if ( ref $value eq 'IBEX::WS::RESTAPI::Interfaces::TPED::Logger' ) {
    $self->{ 'logger' } = $value;
  } else {
      $self->{ 'logger' } = $self->get_tped_logger( $self->xml() );
  }

  return $self->{ 'logger' };
}

# Method: xml
# Purpose: Getter/Setter for property 
#
# Params: 0: IBEX::WS::RESTAPI::Interfaces::XML 
# Returns: Property value 
#
sub xml {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ 'xml' } = $value;
  } else {
      return $self->{ 'xml' };
  }
}

# Method: get_tped_logger
# Purpose: Creates TPED logger object IBEX::WS::RESTAPI::Interfaces::TPED::Logger
#
# Params:  0: hash ref of required key/value pairs
#          1: IBEX::WS::RESTAPI::Interfaces::XML::ADT
# 
# Returns: boolean (SUCCESS/FAILURE)
#
sub get_tped_logger {
  my ( $self, $parsed_xml ) = @_;

  # populate message id arguments
  my $tped_message_id_args = {
    'db'              => $self->{ db },
    'instance_id'     => INSTANCE_IDS()->{ $parsed_xml->message_type() },
    'message_type'    => $parsed_xml->message_type(),
    'message_event'   => $parsed_xml->event_type(),
    'path'            => lc( $parsed_xml->message_type() ),
    'patient_fname'   => $parsed_xml->first_name(),
    'patient_lname'   => $parsed_xml->last_name(),
    'patient_acctnum' => $parsed_xml->account_number(),
    'patient_medrec'  => $parsed_xml->medical_record_number(),
    'site'            => $parsed_xml->site(),
  };


  # create logger instance
  my $logger = IBEX::WS::RESTAPI::Interfaces::TPED::Logger->new();
  my $tped_message_id = $logger->log( $tped_message_id_args );

  unless( $tped_message_id ) {
    return FAILURE();
  }

  return $logger;
}

#  Method: error 
# Purpose: Getter/Setter for error messages
#
#  Params:  string
# Returns: property value
# 
sub error {
  my ( $self, $value ) = @_;

  # initialize error array
  unless( exists $self->{error} && ref $self->{error} eq 'ARRAY' ) {
    $self->{error} = [];
  }

  if ( defined $value ) {
    push( @ { $self->{error} }, $value );
  } else {
      return $self->{error};
  }
}

#  Method: any_errors 
# Purpose: Getter for error check 
#
#  Params: string
# Returns: property value
# 
sub any_errors {
  my $self = shift;

  if ( scalar( $self->error() ) ) {
    return TRUE();
  } else { 
      return FALSE();
  }

}

# add_log_response()
#   Purpose: this will populate a property 'log_response' with log that 
#            messages that is used to be sent back to caller in response 
#
# Parameters: 
#    0: object
#    1: string
#
# Returns: no return 
#
sub add_log_response {
  my ( $self, $message ) = @_;

  push( @ { $self->log_response() }, $message );
}

# log_response()
#   Purpose: List of logging messages, ARRAY ref
#
# Parameters: 
#    0: object
#
# Returns: ARRAY ref 
#
sub log_response {
  my ( $self ) = @_;

  unless ( ref $self->{ 'log_response' } eq 'ARRAY' ) {
    $self->{ 'log_response' } = [];
  }

  return $self->{ 'log_response' };
}

1;
