## Package: IBEX::WS::RESTAPI::MedicationService::Inbound::Order
##
## Purpose: Receives inbound medication service request
##
## Methods: 
##         action_invoked
##         handler
##         doctor_number
##         get_drs_number
##         get_logger
##         get_medorder_details_value
##         get_ndc
##         get_patient_ibex
##         get_tped_message_id
##         set_patient_medrec
##         set_logger
##         set_tped_message_id
##         patient_ibex
##         get_patient_medrec
##         process_order
##         process_request
##         log_tped_error
##         ndc
##         output
##         site
##         user_number
##         _reset_properties
##
## Tests: IBEX_WS_RESTAPI_MedicationService_Inbound_Order.t

package IBEX::WS::RESTAPI::Resource::MedicationService::Inbound::Order;

use strict; 

use XML::Writer;

use Apache2::Const qw(:methods OK HTTP_METHOD_NOT_ALLOWED HTTP_UNSUPPORTED_MEDIA_TYPE NOT_FOUND);
use Apache2::RequestRec ();
use Apache2::RequestIO  ();

use base 'IBEX::WS::RESTAPI::Resource';

use IBEX::Org;
use IBEX::OrgOptions;
use IBEX::Mail::Internal;
use IBEX::Medication::Component;
use IBEX::WS::RESTAPI::Interfaces::TPED::Logger;
use IBEX::WS::RESTAPI::Resource::MedicationService::Inbound::XML;
use IBEX::WS::RESTAPI::HTTPErrors qw(http_error);

# Default argument
use constant DEFAULT_ARGUMENTS => { %{ __PACKAGE__->SUPER::DEFAULT_ARGUMENTS() } };
use IBEX::WS::RESTAPI::Constants qw(:all);

# locally defined constants
use constant {
  FAILURE   => 0,
  SUCCESS   => 1,
  TRUE      => 1,
  PAT_TABLE => 'ibex.dbo.pat',
  HST_TABLE => 'ibex.dbo.hst',
  DRS_TABLE => 'ibex.dbo.drs',
  DEFAULT_SITE => 1,
  INSTANCE_ID  => 100,
  MEDSVC_PATH  => 'MedicationService',
  MEDORDER_DETAILS_TABLE => 'medord_details',
  FAILED_ORDER_ENTRY => 'Failed order update %s',
  SUCCESSFUL_ORDER_ENTRY => 'Successful order',
  CANCELLED_MEDICATION_STATUS => 'cancel',
  CANADA_FDB_CODE_SYSTEM_NAME => 'DIN',
  FDB_CODE_SYSTEM_NAME => 'FDB',
  FRM_CODE_SYSTEM_NAME => 'FRM',
  NDC_CODE_SYSTEM_NAME => 'NDC',
  TRACE_ERROR_CODE => 'PE_111',
  LOG_SUCCESS_CODE => 'PM_59',
  LOG_INFO_CODE    => 'PM_60',
  ORDERED_MEDICATION_STATUS => 'ORDERED',
  ORDER_NUMBER_UNDEFINED => 'Request is missing order number XML element value',
  UPDATED_ORDER => 'med_change_status',
  FREE_TEXT_ORDER => 'med_freetext',
  MEDORD_DETAILS_ORDER_NUMBER_COLUMN => 'order_number',
  MEDORD_DETAILS_LOSECS_COLUMN => 'losecs',
  MEDORD_DETAILS_FAILURE => 'Unable to add medication order to medord_details for order number (%s)',
  NEW_ORDER => 'med_ndc',
  PULSEMAIL_USER => 0,
  PULSEMAIL_MESSAGE => "A Medication Order for ( %s ) has failed to post for %s %s",
  ERROR_NEW_ORDER_VALUES_MISSING => "Error missing xml element ( %s ) for new order entry",
  ERROR_FREETEXT_MISSING_DRUG_NAME => "Freetext error missing drug name",
  ERROR_FAILED_LOGGER_CREATION => "Failed to creat logger handle - %s",
  ERROR_HOSPITAL_ID_UNDEFINED => "%s Hospital ID value is undefined in request",
  ERROR_IBEX_STUB_CALL => "Error message from ibex_stub package method ( %s ) call - Response ( %s )",
  ERROR_INVALID_MED_STATUS_UPDATE_CODE => "Invalid status code <%s> from request\, does not exist in ibex_stub package constant in lib39.ibx",
  ERROR_PARSE_REQUEST_BODY => "Unable to parse request body is either incomplete or missing defined elements.",
  ERROR_MISSING_REQUEST_BODY => "Unable to update medication service request.  Request body is either empty or undefined.",
  ERROR_NO_DOCTOR_NUMBER => "Failed to retrieve doctor num column value from DRS table",
  ERROR_NO_USER_NUMBER => "Failed to retrieve user num column value from DRS table",
  ERROR_PULSEMAIL => "Pulsemail - ( %s )",
  ERROR_PULSEMAIL_RECIPIENT => "Error - Pulsemail to recipient (%s) failed - ( %s )",
  ERROR_SETTING_SITE_PROPERTY => "Unable to set site property from xml parse",
  ERROR_MEDREC_LOOKUP_FAILED => "Patient medical record not found for site: %s and account number: %s",
  ERROR_MISSING_PATIENT_ACCOUNT_NUMBER => "Patients account number missing from request",
  ERROR_PATIENT_ACCOUNT_NUMBER_TOO_LARGE => "Patients account number: %s is greater than 14 characters",
  ERROR_MISSING_PATIENT_IBEX => "Patients IBEX not found for site: %s and account number: %s",
  ERROR_ORDER_ENTRY_ALREADY_EXISTS => "Order entry already exists in medord_details table for order_number (%s)\, site (%s) and ibex (%s)",
  ERROR_ORDER_ENTRY_UPDATE_LOSECS_MISSING => "Order entry update missing losecs value from medord_details table for order_number (%s)\, site (%s) and ibex (%s)",
  RESET_PROPERTIES => [ 'action_invoked', 'doctor_number', 'ndc', 'patient_ibex', 'patient_medrec', 'site', 'user_number' ],
  MAX_LENGTH_ACCOUNT_NUMBER => 14,
};

use constant MESSAGE_TYPE => {
  'MEDICATION_SERVICE_ORM' => 'ORM',
  'MEDICATION_SERVICE_OMP' => 'OMP',
  'MEDICATION_SERVICE_RAS' => 'RAS',
  'MEDICATION_SERVICE_RDE' => 'RDE'
};

# action to message event
use constant MESSAGE_EVENT => {
  'MEDICATION_SERVICE_ORM' => 'O01',
  'MEDICATION_SERVICE_OMP' => 'O09',
  'MEDICATION_SERVICE_RAS' => 'O17',
  'MEDICATION_SERVICE_RDE' => 'O11'
};
  
# main stub call library
require "lib39.ibx";

use IBEX::Org;
use IBEX::DrugDB;
use IBEX::Formulary;
    
## Method:  handler
## Purpose: Handle the inbound request and route according
##          to method type
##
## Params:  0: Apache2::RequestRec
##
## Returns: HTTP status code
sub handler {
  my ( $self, $r ) = @_;
  
  # Only process 'application/xml' requests
  if ( $self->get_format($r) ne APPLICATION_XML() ) {
    return http_error($r, HTTP_UNSUPPORTED_MEDIA_TYPE);
  }

  my $status_code;
  if ( $r->method() eq 'PUT' ) {
    eval { $status_code = $self->process_request( $r ); };

    # return stack error
    if ( $@ ) {
      return $self->output_stack( $r, $@ );
    }

    if ( $status_code == FAILURE() ) {
      # write all errors to TPED log
      return $self->output( $r, $status_code );
    }
  } else {
    return http_error($r, HTTP_METHOD_NOT_ALLOWED);
  }

  # return success response here for apache
  return OK;
}

# Method:  action_invoked
# Purpose: Getter/Setter creates property indicating what call occurred new order, update order or free text
#
# Params: 0 string message 
# Returns: string message 
#
sub action_invoked {
  my ( $self, $action ) = @_;
  if ( defined $action ) {
    $self->{ action_invoked } = $action;
  }

  return $self->{ action_invoked };
}

# Method:  doctor_number
# Purpose: Getter/Setter doctor user number from DRS table for site and hospid
#
# Params: 0 doctor user number 
# Returns: doctors user number
#
sub doctor_number {
  my ( $self, $doctor_number) = @_;

  if ( defined $doctor_number ) {
    $self->{ doctor_number } = $doctor_number;
  }

  return $self->{ doctor_number };
}

# Method:  get_drs_number
# Purpose: Retrieve the DRS table num column value for hospital id
#
# Params: 2 
#   1 - hospital id value 
#   2 - string 
#   3 - string - type of hospital id i.e. User or Doctor
# 
# Returns: num column value
#
sub get_drs_number {
  my ( $self, $hospital_id, $type ) = @_;

  unless( defined $hospital_id ) {
    $self->log_error( sprintf( ERROR_HOSPITAL_ID_UNDEFINED(), $type ) );
    return FAILURE();
  }

  ## query from IBEX DB drs table
  my $query = 'SELECT num FROM ' . DRS_TABLE() . ' WHERE site=? AND hospid=?';
  my $result = $self->db()->select_row( $query, $self->site(), $hospital_id);

  if ( $result->{ num } && $result->{ num } =~ /\d+/ ) {
    return $result->{num};
  } 

  # No results
  return FAILURE();
}

# Method:  get_logger
# Purpose: Get logger instance 
#
# Params: 
# Returns: logger instance for logging tped messages 
#
sub get_logger{

  my $self = shift;

  return $self->{ 'logger' };
}

# Method: get_medorder_details_value
# Purpose: Gets a column value from the medord_details table
#
# Params: 0 medication order number 
#         1 column name to query
# Returns: table column value or boolean false 
#
sub get_medorder_details_value {
  my ( $self, $medication_order_number, $column_name ) = @_;

  ## query from medord_details table
  my $query = "SELECT $column_name FROM " . MEDORDER_DETAILS_TABLE() . " WHERE unit=? AND site=? AND ibex=?";
  my $result = $self->db()->select_row( $query, $medication_order_number, $self->site(), $self->patient_ibex() );

  # if there was a result value send it back to caller
  if ( $result->{$column_name} =~ /\S/  ) {
    return $result->{$column_name};
  }

  return FAILURE();
}

# Method:  get_ndc
# Purpose: Retrieve NCD code from FDB or Formulary
#
# Params: 0 patients ibex 
# Returns: ndc code or blank if free text
#
sub get_ndc {
  my ( $self ) = @_;

  # get XML drug system information
  my $medication = $self->xml()->medication_elements();

  my $drug_code = $medication->{DrugCode};
  my $drug_code_system_name = $medication->{CodeSystemName};

  # validation for NEW order entry  
  if ( lc( $medication->{'Status'} ) eq lc( ORDERED_MEDICATION_STATUS() ) ) {
    for my $entry ( qw[ DrugCode CodeSystemName ] ) {
      unless ( defined $medication->{ $entry } ) { 
        unless ( defined $medication->{ DrugName } ) { 
          $self->log_status( sprintf( ERROR_NEW_ORDER_VALUES_MISSING(), $entry ) );
          $self->log_error( sprintf( ERROR_NEW_ORDER_VALUES_MISSING(), $entry ) );
        }
      }
    }
  }

  my $ndc_code = $drug_code;

  # Is this already a NDC code if so then no lookup
  unless ( lc($drug_code_system_name) eq lc(NDC_CODE_SYSTEM_NAME()) ) {
    # what type are we using FDB or FRM
    if ( lc($drug_code_system_name) eq lc(FDB_CODE_SYSTEM_NAME()) || lc($drug_code_system_name) eq lc(CANADA_FDB_CODE_SYSTEM_NAME()) ) {
      my $org = IBEX::Org->new( $self->site() );
      my $drugdb = IBEX::DrugDB->new( $org, $self->{db} );
      $ndc_code = $drugdb->get_ndc_by_brand_formulation_id( $medication->{DrugName}, $drug_code );
    } elsif ( lc($drug_code_system_name) eq lc(FRM_CODE_SYSTEM_NAME()) ) {
        my $formulary = IBEX::Formulary->new( $self->site(), $self->{db},,);
        # $drug_code is formulary hospital id code
        $ndc_code = $formulary->get_ndc_by_hospital_id( $drug_code );
    }
  }

  # set and return ndc property
  return $self->ndc( $ndc_code );
}

# Method:  get_patient_ibex
# Purpose: Retrieve the patients ibex number from the database and set patient_ibex property
#
# Params: none 
# Returns: ibex number
#
sub get_patient_ibex {
  my ( $self ) = @_;

  # get hash ref of patient elements from XML parse
  my $account_number = $self->xml()->patient_elements()->{AccountNumber};
  
  ## query from IBEX DB pat table
  my $query = 'SELECT ibex FROM ' . PAT_TABLE() . ' WHERE site=? AND acctnum=?';
  my $result = $self->db()->select_row( $query, $self->site(), sprintf("%s", $account_number ) );

  if ( $result->{ ibex } && $result->{ ibex } =~ /\d{14}/ ) {
    return $self->patient_ibex( $result->{ibex} );
  } else {
      ## query from IBEX DB hst table
      $query = 'SELECT ibex FROM ' . HST_TABLE() . ' WHERE site=? AND acctnum=?';
      $result = $self->db()->select_row( $query, $self->site(), sprintf("%s", $account_number) );
      if ( $result->{ ibex } && $result->{ ibex } =~ /\d{14}/ ) {
        return $self->patient_ibex( $result->{ibex} );
      } 
  } 

  # No results
  return FAILURE();
}

# Method:  get_tped_message_id
# Purpose: get the tped message id instance stored 
#
# Params: none 
# Returns: tped message id 
#
sub get_tped_message_id{

    my $self = shift;

    return $self->{ 'tped_message_id' };
}

# Method:  set_patient_medrec
# Purpose: Retrieve the patients medrec number from the database and set patient_medrec property
#
# Params: none 
# Returns: none
#
sub set_patient_medrec {
  my ( $self ) = @_;

  my $account_number = '';

  if( exists $self->xml()->patient_elements()->{AccountNumber} && defined $self->xml()->patient_elements()->{AccountNumber} ) {
    $account_number = $self->xml()->patient_elements()->{AccountNumber};
  }
  else{
    return;
  }
  
  ## query from medrec DB pat table
  my $query = 'SELECT medrec FROM ' . PAT_TABLE() . ' WHERE site=? AND acctnum=?';
  my $result = $self->db()->select_row( $query, $self->site(), sprintf("%s", $account_number ) );

  if ( defined $result->{ medrec } ) {
    $self->{ 'patient_medrec' } = $result->{medrec};
  } else {
    ## query from medrec DB hst table
    $query = 'SELECT medrec FROM ' . HST_TABLE() . ' WHERE site=? AND acctnum=?';
    $result = $self->db()->select_row( $query, $self->site(), $account_number );
    if ( defined $result->{ medrec } ) {
      $self->{ 'patient_medrec' } = $result->{medrec};
    } 
    else{
      # Log error
      $self->log_error( sprintf( ERROR_MEDREC_LOOKUP_FAILED(), $self->site(), $self->xml()->patient_elements()->{AccountNumber}) );
      # No medrec found set to blank
      $self->{ 'patient_medrec' } = '';
    }
  } 

  return;
}

# Method:  set_logger
# Purpose: Set the logger instance to be used when logging in tped
#          Store the tped message id 
#
# Params: 
# Returns:
#
sub set_logger{
  my ( $self ) = @_;

  # populate message id arguments
  my $tped_message_id_args = {
    'db'              => $self->{ 'db' },
    'instance_id'     => INSTANCE_ID(),
    'message_type'    => MESSAGE_TYPE->{ $self->xml()->get_attribute( 'Action' ) },
    'message_event'   => MESSAGE_EVENT->{ $self->xml()->get_attribute( 'Action' ) },
    'path'            => MEDSVC_PATH(),
    'patient_fname'   => $self->xml()->patient_elements()->{ 'FirstName' },
    'patient_lname'   => $self->xml()->patient_elements()->{ 'LastName' },
    'patient_acctnum' => $self->xml()->patient_elements()->{ 'AccountNumber' },
    'patient_medrec'  => $self->get_patient_medrec(),
    'site'            => $self->site(),
  };

  # create logger instance
  my $logger = IBEX::WS::RESTAPI::Interfaces::TPED::Logger->new();
  my $tped_message_id = $logger->log( $tped_message_id_args );

  # initialize logger property
  $self->{ 'logger' } = $logger;

  unless( $tped_message_id ) {
    return FAILURE();
  }

  return SUCCESS();
}

# Method:  set_tped_message_id
# Purpose: Set the tped message id to be used in logging messages 
#
# Params: 0 tped message id
# Returns: 
#
sub set_tped_message_id{

  my ( $self, $message_id ) = @_;

  $self->{ 'tped_message_id' } = $message_id;

  return;
}

# Method:  patient_ibex
# Purpose: Retrieve or assign the patients ibex number to or from property "ibex" 
#
# Params: 0 patients ibex 
# Returns: ibex number
#
sub patient_ibex {
  my ( $self, $patient_ibex ) = @_;

  if ( defined $patient_ibex ) {
    $self->{ patient_ibex } = $patient_ibex;
  }

  return $self->{ patient_ibex };
}

# Method:  get_patient_medrec
# Purpose: Retrieve or assign the patients medrec number to or from property "medrec" 
#
# Params: 0 patients medrec 
# Returns: medrec number
#
sub get_patient_medrec {
  my ( $self ) = @_;

  if( exists $self->{ 'patient_medrec' } && defined $self->{ 'patient_medrec' } ){
    return $self->{ 'patient_medrec' };
  }
  else{
    return '';
  }
}

# Method: process_order  
# Purpose: Retrieve or assign the patients ibex number to or from property "ibex" 
#
# Params : none 
# Returns: boolean 
#
sub process_order {
  my ( $self ) = @_;

  # initialize return value to caller
  my $return_value = SUCCESS();

  # get the ndc code first
  my $ndc_code = $self->get_ndc();

  # medication request elements
  my $medication = $self->xml()->medication_elements();

  # Ordered, Given, Hold, ... 
  my $medication_status = $medication->{Status};
 
  # order number
  my $medication_order_number = $medication->{OrderNumber};

  my $response_output = "";
  my $stub_method     = "";

  # is this a new order or update
  if ( lc($medication_status) eq lc(ORDERED_MEDICATION_STATUS()) ) {
    $self->action_invoked( ( defined $ndc_code ? NEW_ORDER() : FREE_TEXT_ORDER() ) );
    if ( $self->get_medorder_details_value( $medication_order_number, MEDORD_DETAILS_ORDER_NUMBER_COLUMN() ) ) {
      $self->log_error( sprintf( ERROR_ORDER_ENTRY_ALREADY_EXISTS(), $medication_order_number, $self->site(), $self->patient_ibex() ) );
      return FAILURE();
    }

    if ( defined $ndc_code ) {
      # add new medication order with stub call
      $stub_method  = NEW_ORDER();
      $return_value = ibex_stub::med_ndc($self->patient_ibex(), $ndc_code, $self->doctor_number(), $medication->{Route}, $medication->{Dose}, $medication->{Units}, $medication->{Schedule}, $medication->{Repeat}, $medication->{Notes}, \$response_output, $self->logger() );
    } else {
        # add free text order with stub call
        if ( defined $medication->{DrugName} ) {
          $stub_method = FREE_TEXT_ORDER();
          $return_value = ibex_stub::med_freetext( $self->patient_ibex(), $medication->{DrugName}, $medication->{Notes}, $self->doctor_number(), $medication->{Route}, \$response_output, $self->logger() );
        } else {
            $self->log_error( ERROR_FREETEXT_MISSING_DRUG_NAME() );
        }
    }
  } else {
      # update order 
      $self->action_invoked( UPDATED_ORDER() );
      my $losecs = $self->get_medorder_details_value( $medication_order_number, MEDORD_DETAILS_LOSECS_COLUMN() );
      unless( $losecs ) {
        $self->log_error( sprintf( ERROR_ORDER_ENTRY_UPDATE_LOSECS_MISSING(), $medication_order_number, $self->site(), $self->patient_ibex() ) );

        # validate order number
        unless( defined $medication_order_number ) { 
          $self->log_error( ORDER_NUMBER_UNDEFINED() );
        }

        # send pulsemail
        my $status = $self->pulsemail_error_status();
        if ( $status =~ /\S/ ) {
          $self->log_error( sprintf( ERROR_PULSEMAIL(), $status ) );
        }

        return FAILURE();
      }

      # update cancel reason if order was cancelled 
      my $notes = $medication->{Notes};
      if ( lc($medication_status) eq lc(CANCELLED_MEDICATION_STATUS()) ) {
        # add cancel reason
        if ( $medication->{CancelReason} =~ /\S/ ) {
          $notes = $medication->{CancelReason};
        }
      }

      $stub_method  = UPDATED_ORDER();
      $return_value = ibex_stub::med_change_status( $self->patient_ibex(), $losecs, $self->user_number(), $self->user_number(), lc($medication_status), $notes, \$response_output, $self->logger() ); 
  }

  unless($return_value) {
    if ( $response_output =~ /\S/ ) {
      $self->log_error( sprintf( ERROR_IBEX_STUB_CALL(), $stub_method, $response_output ) );
    }

    # send pulsemail
    my $status = $self->pulsemail_error_status();
    if ( $status =~ /\S/ ) {
        $self->log_error( sprintf( ERROR_PULSEMAIL(), $status ) );
    }

  }

  return $return_value;
}

##  Method:  process_request
## Purpose: Parse XML values and process request
##
## Params:  0: Apache2::RequestRec
##
## Returns: boolean (SUCCESS/FAILURE)
##
sub process_request {
  my ( $self, $r ) = @_;

  # Reset errors
  $self->_reset();

  # Reset instance properties 
  $self->_reset_properties();

  # Retrieve request body
  my $body = $self->body($r);

  unless ( defined $body ) {
    $self->log_base_error( ERROR_MISSING_REQUEST_BODY() );
    return FAILURE();
  }

  # Parse inbound XML
  $self->{ 'xml' } = IBEX::WS::RESTAPI::Resource::MedicationService::Inbound::XML->new();

  if ( $self->xml()->parse($body) == FAILURE() ) {
    $self->log_base_error(  join( ',', @{ $self->xml()->errors() }, ERROR_PARSE_REQUEST_BODY() ) );
    return FAILURE();
  }

  # set site property
  unless( defined $self->site( $self->xml()->patient_elements()->{Site} ) ) {
    $self->log_error( ERROR_SETTING_SITE_PROPERTY() );
    return FAILURE();
  }

  # set medrec property
  $self->set_patient_medrec();

  # set Logger property 
  unless( $self->set_logger() ) {
    my $error_message = "";
    if ( ref $self->logger() eq 'IBEX::WS::RESTAPI::Interfaces::TPED::Logger' ) {
      $error_message = join( ',', @{ $self->logger()->error() } );
    }
    $self->_add_error( sprintf(ERROR_FAILED_LOGGER_CREATION(), $error_message) );
    return FAILURE();
  }

  # verify patients account number 
  unless( defined $self->xml()->patient_elements()->{AccountNumber} ) {
    $self->log_error( ERROR_MISSING_PATIENT_ACCOUNT_NUMBER() );
    return FAILURE();
  }

  # verify patients account number length 
  if( length($self->xml()->patient_elements()->{AccountNumber}) > MAX_LENGTH_ACCOUNT_NUMBER() ){
    $self->log_error( sprintf( ERROR_PATIENT_ACCOUNT_NUMBER_TOO_LARGE(), $self->xml()->patient_elements()->{AccountNumber}) );
    return FAILURE();
  }

  # add entry to display HSF session id link back to ensemble 
  $self->logger()->log_entry( LOG_SUCCESS_CODE(), 'Request received - ' . $self->create_hsf_session_id_link() );

  # get/set patients ibex# property 'patient_ibex'
  unless( $self->get_patient_ibex() ) {
    $self->log_error( sprintf( ERROR_MISSING_PATIENT_IBEX(), $self->site(), $self->xml()->patient_elements()->{AccountNumber}) );
    return FAILURE();
  }

  # verify doctor for NEW orders only
  if ( lc( $self->xml()->medication_elements()->{'Status'} ) eq lc( ORDERED_MEDICATION_STATUS() ) ) {
    # set doctors num property "doctor_num"
    my $doctor_hospital_id = $self->xml()->doctor_elements()->{HospitalId};
    unless( $self->doctor_number( $self->get_drs_number( $doctor_hospital_id, 'Doctor' ) ) ) {
      # if there is a drugname defined only throw a status message, a free text can be created
      if ( defined $self->xml()->medication_elements()->{'DrugName'} ) {
        $self->log_status( ERROR_NO_DOCTOR_NUMBER() );
      } else {
          $self->log_error( ERROR_NO_DOCTOR_NUMBER() );
      }
      return FAILURE();
    }
  }

  # set user num property "user_num"
  my $user_hospital_id = $self->xml()->user_elements()->{HospitalId};
  unless( $self->user_number( $self->get_drs_number( $user_hospital_id, 'Users' ) ) ) {
    $self->log_error( ERROR_NO_USER_NUMBER() );
    return FAILURE();
  }

  # process order
  my $http_ok = $self->output( $r, $self->process_order() );

  # return success response to caller
  return SUCCESS();
}

# Method:  log_tped_error
# Purpose: Creates a TouchPoint error log entry
#
# Params: 0 string - error message 
# Returns: empty 
#
sub log_tped_error {
  my ( $self, $error ) = @_;

  # Log error message
  $self->logger()->log_entry( TRACE_ERROR_CODE(), $error );

  return;
}

# Method:  log_base_error
# Purpose: Creates class error entry and a TouchPoint error log entry when XML parsing fails
#
# Params: 0 string - error message 
# Returns: empty 
#
sub log_base_error {
  my ( $self, $error ) = @_;

  # add error for response to caller
  $self->_add_error( $error );

  my $fname = 'MED';
  my $lname = 'SVC';

  if ( defined $self->{xml} && ref $self->xml()->patient_elements() eq 'HASH' ) {
    $fname = $self->xml()->patient_elements()->{FirstName};
    $lname = $self->xml()->patient_elements()->{LastName};
  }

  # populate message id arguments
  my $tped_message_id_args = {
    'db'              => '',
    'instance_id'     => INSTANCE_ID(),
    'message_type'    => MESSAGE_TYPE->{ $self->xml()->get_attribute( 'Action' ) },
    'message_event'   => MESSAGE_EVENT->{ $self->xml()->get_attribute( 'Action' ) },
    'path'            => MEDSVC_PATH(),
    'patient_fname'   => $fname,
    'patient_lname'   => $lname,
    'site'            => ( defined $self->site() && $self->site() =~ /\d+/ ? $self->site() : DEFAULT_SITE() )
  };

  # create logger instance
  my $logger = IBEX::WS::RESTAPI::Interfaces::TPED::Logger->new();
  my $tped_message_id = $logger->log( $tped_message_id_args );

  unless( $tped_message_id ) {
    return FAILURE();
  }

  # Add link entry
  if ( $self->xml()->check_attributes() ) {
     unless( $logger->log_entry( LOG_SUCCESS_CODE(), 'Request received - ' . $self->create_hsf_session_id_link() ) ) {
       return FAILURE();
     }
  }

  # update entry with error
  for my $entry ( split(/\,/,$error) ) {
    unless( $logger->log_entry( TRACE_ERROR_CODE(), $entry ) ) {
      return FAILURE();
    }
  }

  return SUCCESS();
}

# Method: ndc
# Purpose: Getter/Setter for ndc property
#
# Params: 0 ndc code 
# Returns: ndc property value 
#
sub ndc {
  my ( $self, $ndc ) = @_;

  if ( defined $ndc ) {
    $self->{ ndc } = $ndc;
  }

  return $self->{ ndc };
}

## Method:  output
## Purpose: Output populated data
##
## Params:  0: Apache2::RequestRec
##          1: boolean indicating error in process
##
## Returns: boolean (SUCCESS/FAILURE)
sub output {
  my ( $self, $r, $status ) = @_;

  # get medication elements from request
  my $medication = ( ( defined $self->{xml} && ref $self->xml()->medication_elements() eq 'HASH' ) ? $self->xml()->medication_elements() : {} );
  my $patient = ( ( defined $self->{xml} && ref $self->xml()->patient_elements() eq 'HASH' ) ? $self->xml()->patient_elements() : {} );

  # Output response
  my $xml;
  my $writer = XML::Writer->new( OUTPUT => \$xml );
  $writer->xmlDecl('ISO-8859-1');
  $writer->startTag('MedicationServiceResponse');
  $writer->dataElement( 'AccountNumber', $patient->{AccountNumber} );
  $writer->dataElement( 'ActionInvoked', $self->action_invoked() );
  $writer->dataElement( 'IBEX', $self->patient_ibex() );
  $writer->dataElement( 'DoctorNumber', $self->doctor_number() );
  $writer->dataElement( 'DrugCode', $medication->{DrugCode} );
  $writer->dataElement( 'DrugName', $medication->{DrugName} );
  $writer->dataElement( 'NDC', $self->ndc() );
  $writer->dataElement( 'OrderStatus', $medication->{Status} );
  $writer->dataElement( 'OrderNumber', $medication->{OrderNumber} );
  $writer->dataElement( 'Site', $self->site() );
  $writer->dataElement( 'StatusCode', ( $status ? SUCCESS() : FAILURE() ) );

  # error and status messages from XML and Order class
  my $status_message = ' - ' . ( $status ? SUCCESSFUL_ORDER_ENTRY() : sprintf(FAILED_ORDER_ENTRY(), join(',', @{$self->errors()} )) );
  unless( $status ) {
    $status_message .=  ' - ' . sprintf( FAILED_ORDER_ENTRY(), join( ',', @{ $self->xml()->errors() } ) );
  }

  # add information messages to response
  if ( scalar( @ { $self->status() } ) ) {
    $status_message .=  ' - Information status - ' . join( ',', @{ $self->status() } );
  }

  # add status or info messages to response
  $writer->dataElement( 'StatusMessage', $status_message );
  $writer->dataElement( 'UserNumber', $self->user_number() );
  $writer->endTag('MedicationServiceResponse');
  
  $r->content_type('text/xml');
  $r->print( $xml );
  
  return OK;
}

## Method:  output_stack
## Purpose: Output error from processing 
##
## Params:  0: Apache2::RequestRec
##          1: string
##
## Returns: boolean (SUCCESS/FAILURE)
sub output_stack {
  my ( $self, $r, $error ) = @_;

  # also create TPED log entry 
  unless( $self->log_base_error( $error ) ) {
    $error .= " - Unable to create TPED log entry for stack error";
  }

  # Output response
  my $xml;
  my $writer = XML::Writer->new( OUTPUT => \$xml );
  $writer->xmlDecl('ISO-8859-1');
  $writer->startTag('MedicationServiceResponse');
  $writer->dataElement( 'StatusCode', FAILURE() );

  # add status or info messages to response
  $writer->dataElement( 'StatusMessage', $error );
  $writer->endTag('MedicationServiceResponse');
  
  $r->content_type('text/xml');
  $r->print( $xml );
 
  return OK;
}

# Method: site 
# Purpose: Getter/setter for hospital site
#
# Params: 0 integer 
# Returns: integer
#
sub site {
  my ( $self, $site_num ) = @_;

  if ( defined $site_num ) {
    $self->{ site } = $site_num;
  }

  return $self->{ site };
}

# Method: pulsemail_error_status
# Purpose: Sends a PulseMail message indicating failure of update or insert
#
# Params: 0  
#
# Returns: 
#         empty if successful
#         string if failure 
#
sub pulsemail_error_status {
  my ( $self ) = @_;

  # return status
  my $status_message = ''; 

  my $site = $self->site();

  # Verify parameters for PulseMail query
  unless( $self->xml()->patient_elements()->{ 'AccountNumber' } =~ /\S/ && $site > 0 ) {
      $status_message =  'Error Pulse Mail - missing requried account number and site, no message sent';
      return $status_message;
  }
  
  # query list of recipients	
  my $query = 'SELECT primarynurse, resident, doctor FROM ' . PAT_TABLE() . ' WHERE acctnum =? AND site =?';

  my $patient_data = $self->db()->select_row( $query, sprintf( "%s", $self->xml()->patient_elements()->{ 'AccountNumber' } ), $site );
  my $org  = IBEX::Org->new( $site );

  my $mail_object = '';
  eval { $mail_object = IBEX::Mail::Internal->new(  {
                        db       => $self->db(),
                        site     => $site,
                        mailroot => $org->get_field('mailroot')  }  );
  };

  # if error creating pulsemail object report to logger and response
  if ($@) {
        $self->log_status( " Verify your ( mailroot ) setting for site: " . $self->site() );
        return "Failed to send PulseMail";
  }

  if ( $self->xml()->patient_elements()->{LastName} =~ /\S/ ) {
    $status_message = 'recipients failed '; 
    my $subject = 'Medication Order missing';
    my $message = sprintf( PULSEMAIL_MESSAGE(), $self->xml()->medication_elements()->{DrugName},  $self->xml()->patient_elements()->{FirstName}, $self->xml()->patient_elements()->{LastName} );

    # pulsemail parameters
    my %settings = (
                recipient      => '',
                returnreceipt  => 'n',
                subject        => $subject,
                message        => $message,
                othersite      => '',
                sender         => PULSEMAIL_USER()
    );

    # what about resident
    for my $recipient ( qw(doctor resident primarynurse) ) {
      next unless ( $patient_data->{ $recipient } );
      $settings{ recipient } = $patient_data->{ $recipient };

      my $results;
      eval {
        $results = $mail_object->sendmsg( %settings );
      };

      if ( ! $results || $@ ) {

        if ( $recipient =~ /^primarynurse/ ) {
          $recipient =~ s/primarynurse/nurse/g;
        }

        $status_message .= $recipient . " "; 
        $self->_add_error( sprintf( ERROR_PULSEMAIL(), $@ ) );
        $self->log_tped_error( sprintf( ERROR_PULSEMAIL_RECIPIENT(), uc( $recipient ), $mail_object->geterrors() ) );
      } else {
          $self->log_status( " Sent Pulsemail to $recipient" );
      }
    }
  } else {
        $status_message = 'Patients last name is undefined'; 
  }

  # send respnse a string response is a failure
  if ( $status_message =~ /^recipients failed $/ ) {
    # reset to blank if no failure
    $status_message = '';
  } elsif ( $status_message =~ /^recipients failed/ ) {
      return 'Following ' . $status_message . ' to receive pulse mail';
  }

  return $status_message;
}

# Method:  user_number
# Purpose: Getter/Setter user number from DRS table for site and hospid
#
# Params: 0 user number 
# Returns: user number
#
sub user_number {
  my ( $self, $user_number) = @_;

  if ( defined $user_number ) {
    $self->{ user_number } = $user_number;
  }

  return $self->{ user_number };
}

# Method: _reset_properties
# Purpose: Clears all previous property value settings
#
# Params: none  
# Returns: nothing
#
sub _reset_properties {

  my $self = shift;

  foreach my $property ( @{ RESET_PROPERTIES() } ) {
    delete $self->{ $property };
  }
}

# create_hsf_session_id_link()
# Purpose: Creates a URL wrapped in javascript, used for log entries
#
# Parameters: 
#  0: object
#
# Returns: string 
#
sub create_hsf_session_id_link {
  my ( $self ) = @_;

  # all values must be defined
  return '' unless( defined $self->xml()->get_attribute( 'HSFSessionId' )    &&
                    defined $self->xml()->get_attribute( 'SourceHost' )      &&
                    defined $self->xml()->get_attribute( 'SourcePort' )      &&
                    defined $self->xml()->get_attribute( 'SourceProtocol' )  &&
                    defined $self->xml()->get_attribute( 'SourceNameSpace' ) );

  my $protocol = ( defined $self->xml()->get_attribute( 'SourceProtocol' ) && $self->xml()->get_attribute( 'SourceProtocol' ) == TRUE() ? 'https' : 'http' );

  # build URL
  my $url = "javascript:void(window.open('" . $protocol . 
             '://' . $self->xml()->get_attribute( 'SourceHost' ) . ':' .
             $self->xml()->get_attribute( 'SourcePort' ) . '/csp/healthshare/' . 
             $self->xml()->get_attribute( 'SourceNameSpace' ) . "/EnsPortal.VisualTrace.zen?SESSIONID=" . 
             $self->xml()->get_attribute( 'HSFSessionId' ) . "','" . $self->xml()->get_attribute( 'HSFSessionId' ) . "'));" ;
  
  return '<a href="' . $url . '">' . $self->xml()->get_attribute( 'HSFSessionId' ) . '</a>';
}

# Method: xml()
# Purpose: Getter for xml instance
#
# Parameters: 0
#
# returns: undef or object
#
sub xml {
  my ( $self ) = @_;

  if ( defined $self->{ 'xml' } ) {
    return $self->{ 'xml' };
  }

  return undef;
}

# Method: logger()
# Purpose: Getter for ...TPED::Logger instance
#
# Parameters: 0
#
# returns: property value
#                  * IBEX::WS::RESTAPI::Interfaces::TPED::Logger
#
sub logger {
  my ( $self ) = @_;

  unless( defined $self->{ 'logger' } && ref $self->{ 'logger' } eq 'IBEX::WS::RESTAPI::Interfaces::TPED::Logger' ) {
    $self->{ 'logger' } = IBEX::WS::RESTAPI::Interfaces::TPED::Logger->new();
  }
 
  return $self->{ 'logger' };
}

# Method: log_error()
# Purpose: Adds log entry for response and logs to TPED 
#
# Parameters: 0
#
# returns: empty 
#
sub log_error {
  my ( $self, $message ) = @_;

  # add to property errors
  $self->_add_error( $message );

  # log to TPED logs
  if ( defined $self->logger() && ref $self->logger() eq 'IBEX::WS::RESTAPI::Interfaces::TPED::Logger' ) {
    $self->log_tped_error( $message );
  }

  return ''; 
}

# Method: log_status()
# Purpose: Adds status information entry   
#
# Parameters: 0
#
# returns: empty 
#
sub log_status {
  my ( $self, $message ) = @_;

  # add to property errors
  $self->add_status( $message );

  # log to TPED logs
  if ( defined $self->logger() && ref $self->logger() eq 'IBEX::WS::RESTAPI::Interfaces::TPED::Logger' ) {
    $self->logger()->log_entry( LOG_INFO_CODE(), $message );
  }

  return ''; 
}

# Method: add_status()
# Purpose: Adds status information to property "status" and also TPED log entry  
#
# Parameters: 0
#
# returns: empty 
#
sub add_status {
  my ( $self, $message ) = @_;

  # add to property status 
  push( $self->status(), $message );

  return ''; 
}

# Method: status()
# Purpose: Getter for property "status"   
#
# Parameters: 0
#
# returns: array ref 
#
sub status {
  my ( $self ) = @_;

  # add to property status 
  if ( defined $self->{ 'status' } && ref $self->{ 'status' } eq 'ARRAY' ) {
     return $self->{ 'status' };
  }

  $self->{ 'status' } = [];
  return $self->{ 'status' };
}


1;
