## Package: IBEX::WS::RESTAPI::Resource::Inbound::HL7::Request
##
## Purpose: Determines type of HL7 and processes accordingly.  This is the primary interface starting point that will
##          parse the inbound XML request, determine message type and event type and then call the class associated
##          to that message for processing.
##
## Methods: 
##          handler
##	        output
##          process_hl7_xml
##

package IBEX::WS::RESTAPI::Resource::Inbound::HL7::Request;

use strict;

use XML::Writer;

use Apache2::Const qw(:methods OK HTTP_METHOD_NOT_ALLOWED HTTP_UNSUPPORTED_MEDIA_TYPE NOT_FOUND HTTP_BAD_REQUEST);
use Apache2::RequestRec ();
use Apache2::RequestIO  ();

use base 'IBEX::WS::RESTAPI::Resource';

use IBEX::WS::RESTAPI::HTTPErrors qw(http_error);

## Inbound HL7 ADT message processing type classes
use IBEX::WS::RESTAPI::Interfaces::HL7::ADT::AllergyMedication;
use IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Merge::Account;
use IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Merge::MedRec;
use IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Remove;
use IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Transfer;
use IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Triage;
use IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Update;

## constants
use constant {
  'ADT' => 'ADT',
  'HTTP_PROCESS_HL7_ERROR' => 'Error - Failed to process message type ( %s ) for action ( %s ).  %s',
  'HTTP_UNSUPPORTED_MESSAGE_TYPE' => 'Error - Invalid message type ( %s )',
  'HTTP_UNSUPPORTED_MESSAGE_ACTION_TYPE' => 'Error - Invalid message event type ( %s )',
};

## Map Message type and message action to proper class
use constant MAP_MESSAGE_TYPE_ACTION_TO_CLASS => {
  # root key is message type i.e. ADT, MFN, ORM, ...
  # sub keys under root key are a value from XML attribute "Action" from XML request
  ADT() => {
     'TRIAGE'                    => 'IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Triage',
     'TRANSFER'                  => 'IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Transfer',
     'REMOVE_FROM_ER'            => 'IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Remove',
     'MERGE_PATIENT_INFO'        => 'IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Merge',
     'UPDATE_PATIENT_INFO'       => 'IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Update',
     'MERGE_PATIENT_ACCOUNT'     => 'IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Merge::Account',
     'MERGE_PATIENT_MEDREC'      => 'IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Merge::MedRec',
     'UPDATE_ALLERGY_MEDICATION' => 'IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Update::AllergyMedication',
     'UPDATE_PATIENT_INFO'       => 'IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Update',
   },
};

## HL7 message types i.e. ADT, MFN, ORM, ...
use constant SUPPORTED_MESSAGE_TYPES => {
  'ADT' => 'ADT',
};

## Interface ID
use constant INSTANCE_IDS => {
  ADT() => 600,
};

# Default argument constants, return status codes, boolean values
use constant DEFAULT_ARGUMENTS => { %{ __PACKAGE__->SUPER::DEFAULT_ARGUMENTS() } };

use IBEX::DB;
use IBEX::WS::RESTAPI::Interfaces::TPED::Logger; 
use IBEX::WS::RESTAPI::Constants qw(:all);
use IBEX::WS::RESTAPI::Interfaces::XML::ADT;
    
## Method:  handler
## Purpose: Handle the inbound request and route according
##          to method type
##
## Params:  0: Apache2::RequestRec
##          1: array of matched message types, strings
## 
## Returns: HTTP status code
## 
sub handler {
  my ( $self, $r, @matches ) = @_;

  # Steps for execution
  # 1. Parse XML into instace of IBEX::WS::RESTAPI::Resource::Inbound::HL7::XML::ADT
  # 2. After XML is parsed determine message type i.e. ADT, ORU, ... and validate
  # 3. After XML is parsed determine message Action i.e. TRIAGE, UPDATE, ... and validate
  # 4. Call appropriate class for message i.e. IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Triage
  # 5. Send status and response HTTP message back to HSF 

  my $status_code = OK;
  my $parsed_xml = IBEX::WS::RESTAPI::Interfaces::XML::ADT->new();

  if ( $r->method() eq 'PUT' ) {
    $status_code = $self->process_xml( $r, $parsed_xml );
  } else {
    $status_code = http_error($r, HTTP_METHOD_NOT_ALLOWED);
    return $status_code;
  }

  if ( $status_code ) {
    # is this a valid message type i.e. ADT, MFN, ORM, ...
    if ( exists SUPPORTED_MESSAGE_TYPES()->{ $parsed_xml->message_type } ) {
      # is this a valid message action i.e. TRIAGE, UPDATE, ...
      if ( exists MAP_MESSAGE_TYPE_ACTION_TO_CLASS()->{ $parsed_xml->message_type() }->{ $parsed_xml->action() } ) {
        # success begin message processing
        $status_code = ( $self->process_request( $r, $parsed_xml ) ? OK : http_error( $r, HTTP_BAD_REQUEST() ) ); 
      } else {
          $status_code = http_error($r, sprintf( HTTP_UNSUPPORTED_MESSAGE_ACTION_TYPE(), $parsed_xml->event_type()) );
      }
    } else {
        $status_code = http_error($r, sprintf( HTTP_UNSUPPORTED_MESSAGE_TYPE(), $parsed_xml->message_type()) );
    }
  }

  # return HTTP status code
  return $status_code;
}

## Method:  process_request
## Purpose: process message, call appropriate class and return status response
##
## Params:  0: class instance
##          1: Apache2::RequestRec
##          2: IBEX::WS::RESTAPI::Interfaces::XML::ADT
##
sub process_request {
  my ( $self, $r, $parsed_xml ) = @_;

  ## Get TPED Logger and set as property
  ## TPED logger object has a property of "message_id"
  my $tped_logger = $self->get_tped_logger( $parsed_xml );
  unless( ref $tped_logger eq 'IBEX::WS::RESTAPI::Interfaces::TPED::Logger' ) {
    return FAILURE();
  }

  # create new instance of correct class to process message via constant MAP_MESSAGE_TYPE_TO_CLASS()
  my $hl7_module = MAP_MESSAGE_TYPE_ACTION_TO_CLASS()->{ $parsed_xml->message_type() }->{ $parsed_xml->action() }->new( $parsed_xml );

  # set the logger property
  unless( ref ( $hl7_module->logger( $tped_logger ) ) eq 'IBEX::WS::RESTAPI::Interfaces::TPED::Logger' ) {
    return FAILURE();
  }  

  # process message return status
  my $process_hl7_status = $hl7_module->process_hl7( $parsed_xml );

  # build response back to caller
  my $status = $self->output( $r, $hl7_module, $tped_logger->message_id(), $process_hl7_status, $parsed_xml );

  return $status;
}

## Method:  process_xml
## Purpose: parse XML body into object instance of IBEX::Interfaces::HL7::XML::ADT 
##
## Params:  0: Apache2::RequestRec
##          1: IBEX::WS::RESTAPI::Interfaces::XML::ADT
##
## Returns: boolean (SUCCESS/FAILURE)
sub process_xml {
  my ( $self, $r, $parsed_xml ) = @_;

  # Retrieve request body
  my $body = $self->body($r);

  unless ( defined $body ) {
      $self->_add_error( ERROR_MISSING_REQUEST_BODY() );
      return FAILURE();
  }

  unless( $parsed_xml->parse( $body ) ) {
      return FAILURE();
  }

  return SUCCESS();
}

## Method:  output
## Purpose: Output populated data
##
## Params:  1: Apache2::Request 
##          2: Dynamic module
##          3: Boolean 
##          4: IBEX::WS::RESTAPI::Interfaces::XML::ADT
##
## Returns: boolean (SUCCESS/FAILURE)
##
sub output {
  my ( $self, $apache_request, $module, $message_id, $status, $parsed_xml ) = @_;

 # Output response
  my $xml;
  my $writer = XML::Writer->new( OUTPUT => \$xml );
  $writer->xmlDecl('ISO-8859-1');

  $writer->startTag('Response');

  $writer->dataElement( 'TPEDMessageId', $message_id );
  $writer->dataElement( 'Status', ( $status == SUCCESS() ? 'Success' : 'Failed' ) );

  if ( $status == SUCCESS() ) {
    $writer->dataElement( 'StatusMessage', 'Message processed successfully' );
  } else {
      $writer->dataElement( 'StatusMessage', $module->error() );
  }

  $writer->dataElement( 'Action', $parsed_xml->action() );
  $writer->dataElement( 'MessageType', $parsed_xml->message_type() );

  $writer->dataElement( 'FirstName', $parsed_xml->identification()->{ FirstName } );
  $writer->dataElement( 'LastName', $parsed_xml->identification()->{ LastName } );
  $writer->dataElement( 'AccountNumber', $parsed_xml->identification()->{ AccountNumber } );

  $writer->endTag('Response');

  $apache_request->content_type('text/xml');
  $apache_request->print( $xml );

  return 1;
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

  unless( exists $self->{db} && ref $self->{db} eq 'IBEX::DB' ) {
    $self->{ db } = IBEX::DB->allocate();
  }

  # populate message id arguments
  my $tped_message_id_args = {
    'db'              => $self->{ db },
    'instance_id'     => INSTANCE_IDS()->{ $parsed_xml->message_type() },
    'message_type'    => $parsed_xml->message_type(),
    'message_event'   => $parsed_xml->event_type(),
    'path'            => lc( $parsed_xml->message_type() ),
    'patient_fname'   => $parsed_xml->identification()->{ FirstName },
    'patient_lname'   => $parsed_xml->identification()->{ LastName },
    'patient_acctnum' => $parsed_xml->identification()->{ AccountNumber },
    'patient_medrec'  => $parsed_xml->identification()->{ MedicalRecordNumber },
    'site'            => $parsed_xml->identification()->{ Site }->{ ID },
  };


  # create logger instance
  my $logger = IBEX::WS::RESTAPI::Interfaces::TPED::Logger->new();
  my $tped_message_id = $logger->log( $tped_message_id_args );

  unless( $tped_message_id ) {
    return FAILURE();
  }

  return $logger;
}

1;
