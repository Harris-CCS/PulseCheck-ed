use strict;

## Package: IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Update;
##
## Purpose: patient Updates 
##
## Methods: 
##         process_hl7 - uses property 'xml' to process message 
##
package IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Update;
use IBEX::WS::RESTAPI::Constants qw(:all);
use base 'IBEX::WS::RESTAPI::Interfaces::HL7::ADT';
use IBEX::WS::RESTAPI::Interfaces::TPED::Logger;

## new() method in base

sub process_hl7 {
  my ( $self ) = @_;


  # add entry to display HSF session id link back to ensemble 
  $self->logger()->log_entry( LOG_SUCCESS_CODE(), 'Request received - ' . $self->create_hsf_session_id_link() );


  # Check to see if we need to create a HIE trigger to retrieve CDA documents
  # if patient already exits in system via Triage, Tracking Board or Archive do not create trigger

  #############################
  # FUTURE ADT                #
  ############################# 
  #if ( $self->is_hie_enabled() && ! $self->is_in_triage() && ! $self->is_in_archive() && ! $self->is_on_tracking_board ) {
  #  if ( $self->xml()->directive( 'TreatA08AsA04' ) && 
  #       $self->xml()->action() eq $self->TRIGGER_TYPES()->{ 'UPDATE_PATIENT_INFO' } ) { 
  #         unless( $self->create_hie_triage_trigger() ) {
  #           $self->logger()->log_entry( $self->LOGGER_ERROR_CODE(), "Unable to create HIE trigger" );
  #         }
  #  } 
  #} 
  #############################
 
  # Is the directive <DoNotProcessTriageMessageForArchivePatient> - history filter 
  # enabled and patient is found in archive then skip update 
  if ( $self->xml()->directive( 'DoNotProcessTriageMessageForArchivePatient' ) && $self->is_in_archive() ) {
    $self->logger()->log_entry( BYPASS_TRIAGE_LOG_CODE(), BYPASS_TRIAGE_LOG_CODE_MESSAGE() );
    return SUCCESS();
  }

  # Update Demographic data
  if ( $self->is_on_tracking_board ) {
    unless( $self->update_patient_demographics( $self->ibex() ) ) {
      $self->logger()->log_entry( $self->LOGGER_ERROR_CODE(), 'Unable to update patient demographics' );
    }

    unless( $self->write_obx_data_to_chart() ) {
      $self->logger()->log_entry( $self->LOGGER_ERROR_CODE(), 'Unable to write data to patient chart' );
    }

    unless( $self->write_vital_signs_to_chart() ) {
      $self->logger()->log_entry( $self->LOGGER_ERROR_CODE(), 'Unable to write vital signs to chart/flowsheet' );
    }

  }

  # add patient address information
  #    if ( $self->is_in_triage() || $self->is_on_tracking_board) { # FUTURE ADT
  if ( $self->is_on_tracking_board ) {

    if ( $self->update_patient_address() ) {

      $self->add_log_response( 'Successfully added patient address information' ); 
    }

    # filter out John, Doe requests
    if ( $self->xml()->first_name() eq 'JOHN' && $self->xml()->last_name() eq 'DOE' ) {
      $self->add_log_response( 'John, Doe patient not processed' ); 
      return SUCCESS();
    }

    # populate patient data properties
    #unless ( $self->is_in_triage() ) {
    if ( $self->is_on_tracking_board() || $self->is_in_archive() ) {
      unless( $self->initialize_patient_data_properties() ) {
        $self->add_log_response( "ERROR - failed to initialize patient data" );
        return FAILURE();
      }
    }
    #}
  
    # update complaint field
    if ( $self->xml()->directive( 'UpdateComplaintField' ) eq NO() || 
       ( $self->xml()->directive( 'UpdateComplaintField' ) eq 'OnlyWhenBlank'  && 
         $self->current_patient_data()->{ 'complaint' } =~ /\S/ ) ) {

         $self->current_patient_data()->{ 'complaint' } =~ s/complaint\,//g; 
    }

    # update tracking board table
    if ( $self->update_tracking_board_patient() ) {

      # FUTURE ADT
      # update patient insurance information
      # unless ( $self->update_insurance() ) {
      #   $self->add_log_response( "Error - failed to create patient insurance file" );
      # }

      # update patient follow up doctors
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

1;
