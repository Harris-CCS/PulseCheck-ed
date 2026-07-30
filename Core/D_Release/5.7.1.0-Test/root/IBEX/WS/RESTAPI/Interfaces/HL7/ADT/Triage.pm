use strict;

## Package: IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Triage;
##
## Purpose: New patient triage 
##
## Methods: 
##         process_hl7 - uses property 'xml' to process message 
##
package IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Triage;
use IBEX::WS::RESTAPI::Constants qw(:all);
use base 'IBEX::WS::RESTAPI::Interfaces::HL7::ADT';
use IBEX::WS::RESTAPI::Interfaces::TPED::Logger;

# Perl Modules
use Time::Local;

# Core Modules
use IBEX::Time;
use IBEX::Transaction;
use IBEX::Patient;
use DateTime;

use constant TRIAGE => 1;

use constant {

  TRIAGE_PARAMS => {

    'greettime'           => 'greet_time_epoch',
    'greetuser'           => 'sending_user',
    'greet_time_display'  => 'greet_time_display',
    'medrec'              => 'medical_record_number',
    'acctnum'             => 'account_number',
    'ward'                => 'admit_area',
    'dept'                => 'ectas_dept',
    'complaint'           => 'complaint',
    'custom_insurance_id' => 'custom_insurance_id',
    'dob_val'             => 'date_of_birth_time',
    'eun'                 => 'urgency',
    'fname'               => 'first_name',
    'gender'              => 'gender',
    'lname'               => 'last_name',
    'mname'               => 'middle_name',
    'ids'                 => 'alt_visit_number',
    'ttranscode'          => 'transport',
    'wtamt'               => 'weight_integer',
    'wtdec'               => 'weight_decimal',
    'age'                 => 'age',
    'ageunits'            => 'age_units',
  },



};


## new() method in base

sub process_hl7 {
  my ( $self ) = @_;

  # add entry to display HSF session id link back to ensemble 
  $self->logger()->log_entry( LOG_SUCCESS_CODE(), 'Request received - ' . $self->create_hsf_session_id_link() );

  # Check to see if we need to create a HIE trigger to retrieve CDA documents
  # if patient already exits in system via Triage, Tracking Board or Archive do not create trigger
  # if ( $self->is_hie_enabled() && ! $self->is_in_triage() && ! $self->is_in_archive() && ! $self->is_on_tracking_board) {
  #  unless( $self->create_hie_triage_trigger() ) {
  #    $self->logger()->log_entry( $self->LOGGER_ERROR_CODE(), "Unable to create HIE trigger" );
  #  }
  #}

  # Is the directive <DoNotProcessTriageMessageForArchivePatient> - history filter 
  # enabled and patient is found in archive then skip triage 
  if ( $self->xml()->directive( 'DoNotProcessTriageMessageForArchivePatient' ) && $self->is_in_archive() ) {
    $self->logger()->log_entry( BYPASS_TRIAGE_LOG_CODE(), BYPASS_TRIAGE_LOG_CODE_MESSAGE() );
    return SUCCESS();
  }

  if ( $self->is_ectas() && ! $self->is_on_tracking_board() ){

    # If new patient triage directly to the tracking board
    unless ( $self->triage_ectas_patient_to_trackingboard() ){
      return FAILURE();
    }
  }

  # Begin Triage processing #
  # Update Demographic data
  if ( $self->is_in_triage() || $self->is_on_tracking_board) {
    my $acctnum_or_ibex = ( $self->is_in_triage() ? $self->xml()->account_number() : $self->ibex() );
    unless( $self->update_patient_demographics( $acctnum_or_ibex ) ) {
      $self->logger()->log_entry( $self->LOGGER_ERROR_CODE(), "Unable to update patient demographics" );
    }

    if ( $self->is_on_tracking_board ) {
      unless( $self->write_obx_data_to_chart() ) {
        $self->logger()->log_entry( $self->LOGGER_ERROR_CODE(), 'Unable to write data to patient chart' );
      }

      # Write vitals to the Chart to both the Vital Signs and Triage sections
      unless( $self->write_vital_signs_to_chart( TRIAGE() ) ) {
        $self->logger()->log_entry( $self->LOGGER_ERROR_CODE(), 'Unable to write vital signs to chart/flowsheet' );
      }
    }

    # add patient address information
    if ( $self->update_patient_address() ) {
      $self->add_log_response( "Successfully added patient address information" ); 
    }

    # FUTURE ADT Maybe ?
    # filter out John, Doe requests
    #if ( $self->xml()->first_name() eq 'JOHN' && $self->xml()->last_name() eq 'DOE' ) {
    #  $self->add_log_response( "John, Doe patient not processed" ); 
    #  return SUCCESS();
    #}

    # populate patient data properties
    #unless ( $self->is_in_triage() ) {
      if ( $self->is_on_tracking_board() || $self->is_in_archive() ) {

        unless( $self->initialize_patient_data_properties() ) {
          $self->add_log_response( "ERROR - failed to initialize patient data" );
          return FAILURE();
        }
      }
    #}

  }
  
  # update TRX "Transaction" for patient
  if ( $self->is_on_tracking_board() ) {

    # creates two properties a04_time() and greet_time() 
    $self->initialize_time_properties();

    unless ( $self->update_greet_time() ) {
      $self->add_log_response( "ERROR - failed update_greet_time() method call" );
    }

    # update complaint field
    if ( $self->xml()->directive( 'UpdateComplaintField' ) eq NO() || 
         ( $self->xml()->directive( 'UpdateComplaintField' ) eq 'OnlyWhenBlank'  && 
           $self->current_patient_data()->{ 'complaint' } =~ /\S/ ) ) {
             $self->current_patient_data()->{ 'complaint' } =~ s/complaint\,//g; 
    }

    # update tracking board table
    if ( $self->update_tracking_board_patient() ) {
      my $error = IBEX::LIB06::time_to_reg( $self->ibex(), $self->site(), 0, 1, 1 );
      unless ( $error =~ /^\d$/ ) {
        $self->logger()->log_entry( REG_TIME_CALC_FAIL_CODE(), $error );
      }

      # FUTURE ADT
      ## update patient insurance information
      #unless ( $self->update_insurance() ) {
      #  $self->add_log_response( "Error - failed to create patient insurance file" );
      #}

      ## update patient insurance information
      #unless ( $self->update_followup_doctors() ) {
      #  $self->add_log_response( "Error - failed to patients followup doctor ids" );
      #}

      # update patient history
      if ( defined $self->history() ) {
        unless( $self->add_past_history_to_chart() ) {
          $self->add_log_response( "Error - failed to add patient history" );
        }
      }
     
    } else {
        $self->logger()->log_entry( $self->LOGGER_ERROR_CODE(), "Unable to update patient data" );
    }

  }

  return SUCCESS();
}


# Method: triage_ectas_patient_to_trackingboard()
# Purpose: Triage an eCTAS patient directly to the Tracking Board  
# Params: none
#
# Returns: boolean 
#
sub triage_ectas_patient_to_trackingboard {

  my ( $self ) = @_;

  my %input_params;
  my %ids;

  # Build input parameters to pass to core subroutine
  foreach my $param (keys ${\( TRIAGE_PARAMS() ) } ){

    my $subroutine = TRIAGE_PARAMS()->{ $param }; 
    my $value = $self->xml()->$subroutine();  

    if ( TRIAGE_PARAMS()->{ $param } eq 'alt_visit_number' ){

      $ids{'ectas'} = $value;
      $input_params{ $param  } = \%ids;
    }
    else{
      $input_params{ $param } =  $value;
    }
  }

  my $params = $self->dob_or_est_age( \%input_params );

  my $user_num = ECTAS_USER_ID();
  
  if ( defined $self->xml()->sending_user() && defined $self->xml()->sending_user() =~ /\S+/ ){
    my $sending_user = $self->xml()->sending_user();
    # Lookup 'num' value from the drs table
    $user_num = IBEX::Drs::lookup_user_by_field('hospid2', $sending_user) || ECTAS_USER_ID();
  }

  my $patient = IBEX::Patient->new( { 'site' => $self->site(), 'user' => $user_num } );

  # Triage the patient
  my ( $error, $error_msgs ) = $patient->triage( $params );

  if ( $error ){
     
    my $error_string = join( ', ',  @{ $error_msgs } );

    $self->logger()->log_entry( $self->LOGGER_ERROR_CODE(), "ERROR - failed to triage patient: $error_string" );

    return FAILURE();
  }
  else{
    # Set patient ibex
    $self->ibex( $patient->ibex() );
    $self->{ 'is_on_tracking_board' } = TRUE();
  }

  return SUCCESS();
}

# Method: dob_or_est_age()
# Purpose: Filter out parameters which aren't needed
#          Use estimated age only if no dob available 
#          ( units must be present for est. age )  
# Params: hashref of parameters
#
# Returns: filtered hashref of parameters 
#
sub dob_or_est_age {

  my ( $self, $params ) = @_;

  if ( defined $params->{ 'dob_val' } ){

    delete $params->{ 'age' };
    delete $params->{ 'ageunits' };
  }
  elsif ( defined $params->{ 'age' } && defined $params->{ 'ageunits' } ) {

    $self->{ 'age' } = $params->{ 'age' };
    $self->{ 'age_units' } = $params->{ 'age_units' };
    delete $params->{ 'dob_val' };
  }
  else{

    delete $params->{ 'dob_val' };
    delete $params->{ 'age' };
    delete $params->{ 'ageunits' };
  }

  return $params;
}


# Method: initialize_time_properties()
# Purpose: calls two local methods to set a04_time() and greet_time() properties  
# Params: none
#
# Returns: none 
#
sub initialize_time_properties {
  my ( $self ) = @_;

  # populate greet_time property from RegistrationTime source
  if ( defined $self->xml()->directive( 'RegistrationDateTimeSource' ) &&
       $self->xml()->directive( 'RegistrationDateTimeSource' ) eq 'RegistrationTime' && 
       defined $self->xml()->registration_time() &&
       $self->xml()->registration_time() =~ /^\d{12,14}$/ ) {
         # set greet_time() property
         unless ( $self->initialize_greet_time( $self->xml()->registration_time() ) ) {
           $self->add_log_response( "ERROR - failed to initialize greet_time" );
         }
  }

  # populate a04_time property
  unless ( $self->initialize_a04_time() ) {
    $self->add_log_response( "ERROR - failed to initialize a04_time" );
  }
}


# Method: initialize_a04_time()
# Purpose: Populates property a04_time() in the IBEX::WS::RESTAPI::Interfaces::HL7::ADT
# Params: none
#
# Returns: boolean 
#
sub initialize_a04_time {
  my ( $self, $time ) = @_;

  # update a04_time property to registration_time() property mapping from XML
  if ( $self->greet_time() =~ /\d+/ ) {
    unless( $self->a04_time( $self->greet_time() ) == $self->greet_time() ) {
      $self->add_log_response( "ERROR - failed to update a04_time() to greet_time() value" );
      # if property update fails reset to system_time
      my $tmp = $self->a04_time( $self->system_time() );
    }
  }

  my ($year, $month, $day, $hours, $min, $sec ) = IBEX::Time::parse_time_info( $self->a04_time() );

  $self->a04_time( 0 ); # initialize to zero
  my $epoch_secs = timelocal( $sec, $min, $hours, $day, $month - 1, $year );

  # updating property to epoch seconds
  unless( $epoch_secs == $self->a04_time( $epoch_secs ) ) {
    $self->add_log_response( "ERROR - failed to update a04_time() to epoch seconds value" );
    return FAILURE();
  }

  return SUCCESS();
}

# Method: initialize_greet_time()
# Purpose: Populates property greet_time() in the IBEX::WS::RESTAPI::Interfaces::HL7::ADT
# Params: none
#
# Returns: empty
#
sub initialize_greet_time {
  my ( $self, $time ) = @_;

  # set greet_time() property
  if ( $time == $self->greet_time( $time ) ) {
     return SUCCESS();
  } 
  return FAILURE();
}

# Method: update_greet_time()
# Purpose: Updates property greet_time() in the IBEX::WS::RESTAPI::Interfaces::HL7::ADT
#          and also will update entry in trx "Transaction" table
# Params: none
#
# Returns: boolean 
#
sub update_greet_time {
  my ( $self ) = @_;

  if ( $self->greet_time() lt $self->ibex() ) {
    unless( $self->greet_time( substr( $self->greet_time() ,0 ,12 ) ) )  {
      $self->add_log_response( "ERROR - failed to update greet_time() to 12 digit length" );
      return FAILURE();
    }

    unless( ref $self->new_patient_data( 'greet_time', $self->greet_time() ) eq 'HASH' ) {
      $self->add_log_response( "ERROR - failed to update new_patient_data() property with greet_time() column and value" );
      return FAILURE();
    }

    unless( $self->update_trxdate() ) {
      $self->add_log_response( "ERROR - failed to update trx transaction for patient losecs" );
      return FAILURE();
    }
  }
  return SUCCESS();
}

# Method: initialize_patient_data_properties()
# Purpose: calls a parent method to create two properties "current_patient_data" and "new_patient_data"
#          in the IBEX::WS::RESTAPI::Interfaces::HL7::ADT
# Params: none
#
# Returns: empty
#
sub initialize_patient_data_properties {
  my ( $self ) = @_;

  # which table?
  my $table = ( $self->is_on_tracking_board() ? $self->TRACKING_BOARD_TABLE() : $self->ARCHIVE_TABLE() );

  if ( $self->is_ectas() ){
    return $self->set_patient_data( $table, ECTAS_ID_COLUMN_NAME(), $self->xml()->alt_visit_number() );
  }
  else{
    return $self->set_patient_data( $table, ACCOUNT_COLUMN_NAME(), $self->xml()->account_number() );
  }

}

#_update_trxdate($self, $ibexkey, $self->{msh_site}, $self->{old_patient_info}, $greet_time);
# Method: update_trxdate()
# Purpose: Adds a transaction entry to ibex.dbo.trx table for patient
#         and only applies when patient is on tracking board
# Params: 0 
#
# Returns: boolean
#
sub update_trxdate {
 my ( $self ) = @_;

  if ( ! $self->get_losecs_for_patient() ) {
    my $losecs = IBEX::Transaction::add_transaction( 
       $self->db(),
       $self->site,
       $self->ibex,
       0,
       $self->current_patient_data(),
       {
         service  =>  1,
         type     => 'S',
         name     => 'Time of Greet',
         mins     => IBEX::Time::diff_minutes( $self->greet_time(), $self->ibex() ),
         trxdate  => $self->greet_time(),
         thrudate => $self->ibex(),
       }
     );
     if ( $losecs ) {
       return SUCCESS();
     } else {
         return FAILURE();
     }
  }

  return SUCCESS();
}

1;
