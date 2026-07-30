use strict;

## Package: IBEX::WS::ERx::update_rxchange
##
## Purpose: Process the e-Rx operations for updating the status of the submitted prescription
##
## Methods: new
##          get_event_code_description
##          get_event_info
##          get_incomplete_erx
##          store
##
##    event_type codes;
##      'E' - from update_prescription_events <TransmissionHistory>
##      'C' - from update_prescription_events <Cancellation>
##      'P' - from update_prescription_events <PDMPReportStatusList>
##
##      'X' - from operations not associated with update_prescription_events (Java submits)
##
##      'R' - from update_rxchange <RxChange>
##
##      'F' - from update_rxfill <RxFill>
##
##      'R' - from update_prescription_events <RxChange>
##
##      'L' - from update_notification  (Refills)
##

package IBEX::WS::ERx::update_rxchange;

use base 'IBEX::WS::ERx';

use LWP::UserAgent;
use HTTP::Cookies;
use JSON;
use IBEX::Time;
use IBEX::DrugDB;

use constant REQUEST_TYPE_MAP => {
                                  'G' => 'Generic Substitution',
                                  'T' => 'Therapeutic Interchange',
                                  'P' => 'Prior Authorization',
                                  'D' => 'Drug Use Evaluation',
                                  'S' => 'Script Clarification',
                                  'OS' => 'Pharmacy Out of Stock',
                                  'U' => 'Prescriber Authorization',
                                 };

## Method - new
##
## Purpose - base object creator
##
## Parameters - 1: database handle
##              2: optional parameters
##
## Returns - object ref
##
sub new {
  my $class = shift;
  my $db = shift;
  my $params = ref $_[0] eq ref {} ? shift : {@_};
  
  unless ( $db ) {
    # only for getting the code descriptions
    my $self = bless {}, $class;
    return $self;
  }
  # create the object
  my $self = bless {'db' => $db, 'params' => $params}, $class;

  # Get the most recent last_update_date associated with an 'R - update_rxchange' transaction
  my $res = $db->select_row( 'SELECT TOP 1 last_update_date FROM ibex..rcopia_erx_events WHERE event_type=? ORDER by rcopia_erx_events_id DESC', 'R' );
  # If no 'R' entries in rcopia_erx_events, get the most recent last_update_date for any transaction date
  $res = $db->select_row( 'SELECT TOP 1 last_update_date FROM ibex..rcopia_erx_events ORDER by rcopia_erx_events_id DESC' ) unless $res->{'last_update_date'};
  # Should only need this when client first gets 5.7.1 since the last_update_date column did not exist before that.
  # After the first update_prescription_events is processed in 5.7.1, we should no longer land here.
  $res = $db->select_row( 'SELECT TOP 1 event_date AS last_update_date FROM ibex..rcopia_erx_events ORDER by rcopia_erx_events_id DESC' ) unless $res->{'last_update_date'};
  
  $params->{'last_update_date'} = $res->{'last_update_date'};

  $self->_init($params);
  return $self;
}

## Method - store
##
## Purpose - get the display values of schedules from the idx table
##
## Parameters - 0 - package specification
##              1 - a referenct to an 'response' hash
##
## Returns - a reference an array of hashes containing the historical drug information
##
sub store {
  my $self = shift;
  my $resp = shift;

  return unless exists $resp->{'RxChangeList'};

  my $drugdb = $self->{'drugdb'} = IBEX::DrugDB->new($self->{'params'}->{'org'}, $self->{'db'});
  for my $erx ( @{$resp->{'RxChangeList'}->{'RxChange'}} ) {
  
    # skip not associated with a known prescription or if the entry has been processed 
    next unless $erx->{'OriginalPrescription'}->{'RcopiaID'};
    my $res = $self->{'db'}->select_row( 'SELECT rx_notification_id FROM ibex..rcopia_rxchange_base WHERE rx_rcopia = ? AND rx_notification_id = ?', $erx->{'OriginalPrescription'}->{'RcopiaID'}, $erx->{'NotificationID'} );
    next if $res->{'rx_notification_id'};
    
    # Process the base Rx Change information
    
    my $pat = $erx->{'SourcePatient'};
	# Dr First sends LastActionDate as '04/11/2017 00:00:00 EDT'. Need to convert to local timezone.
    my $last_action_date = IBEX::Time::formatted_timezone_change($erx->{'LastActionDate'},IBEX::WS::ERx::DR_FIRST_DATETIME_FORMAT(),$self->{'params'}->{'org'}->get_field('site'));
    my @info = (
      $last_action_date,
      $erx->{'NotificationID'},
      $erx->{'OriginalPrescription'}->{'RcopiaID'},
      $erx->{'OriginalPrescription'}->{'PrescriberOrderNumber'},
      $erx->{'RequestType'},
      $erx->{'PriorAuthConfirmation'} || '',
      $pat->{'Prefix'},
      $pat->{'FirstName'},
      $pat->{'MiddleName'},
      $pat->{'LastName'},
      $pat->{'Suffix'},
      $pat->{'Sex'},
      $pat->{'DOB'},
      $pat->{'Address1'},
      $pat->{'Address2'},
      $pat->{'City'},
      $pat->{'State'},
      $pat->{'Zip'},
      get_phone( $pat->{'Communication'} ),
      $erx->{'Pharmacy'}->{'RcopiaID'} || $pat->{'DefaultPharmacy'} || '',
    );
    $self->{'db'}->execute( '
      INSERT INTO ibex..rcopia_rxchange_base (
        timestamp, rx_notification_id, rx_rcopia, rx_order_number,
        change_type, auth_id,
        pat_prefix, pat_first_name, pat_middle_name, pat_last_name, pat_suffix, pat_sex, pat_dob, pat_address1, pat_address2, pat_city, pat_state, pat_zip, pat_phone,
        pharmacy)
      VALUES (?,?, ?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)',
      @info
    );
   
    # Process the drugs for the Rx Change
    my $res = $drugdb->get_drug_info_by_brand($erx->{'MedicationOrdered'}->{'Sig'}->{'Drug'}->{'BrandName'}, 'rx')->[0];
    my $drug_id = $res->{'drug'};
    
    my @entry;
    push @entry, make_entry( $last_action_date, 'O', $erx, $erx->{'MedicationOrdered'}->{'Sig'}, $self->{'params'}->{'org'}->get_field('site'), $res->{'drug'} );
    if ( $erx->{'RequestType'} ne 'P' ) {
      for my $change ( @{$erx->{'MedicationRequestedList'}->{'MedicationRequested'}} ) {
        my $res = $drugdb->get_drug_info_by_brand($change->{'Drug'}->{'BrandName'}, 'rx')->[0];
        
        push @entry, make_entry( $last_action_date, 'R', $erx, $change, $self->{'params'}->{'org'}->get_field('site'), $res->{'drug'} );
      }
    }
  
    # drugs submitted for approval
    for my $info ( @entry ) {
      $self->{'db'}->execute( '
        INSERT INTO ibex..rcopia_rxchange_drugs (
          timestamp, change_type,
          rx_rcopia, rx_notification_id,
          drug_rcopia, drug_ndc, drug_source_ndc, drug_description, drug_brand, drug_form, drug_strength, drug_route, drug_brand_type, drug_schedule,
          sig_action, sig_dose, sig_dose_unit, sig_route, sig_dose_timing, sig_dose_other, sig_duration, sig_quantity, sig_quantity_unit,
          sig_refills, sig_substitution, sig_other_notes, sig_patient_notes, sig_comments, sig_date_written, drug_id)
        VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)',
        @{$info} );
    }
    #
    
    # Create an event entry
    my $change_code = $erx->{'RequestType'};
    my $change_type = REQUEST_TYPE_MAP()->{$change_code} =~ /\S/ ? REQUEST_TYPE_MAP()->{$change_code} : "Unknown ($change_code)";

    $self->{'db'}->execute(
      'INSERT INTO ibex..rcopia_erx_events (rcopia,event_date,event_code,event_type,action,reason,last_update_date) VALUES (?,?,?,?,?,?,?)',
      $erx->{'OriginalPrescription'}->{'RcopiaID'}, $last_action_date, 'rxchg', 'R', 'e-Rx Change Request', $change_type, $resp->{'LastUpdateDate'}
    );

      # update the 'rx' entry with the erx_notification_id
    $self->{'db'}->execute(
      'UPDATE rx SET erx_notification_id = ? WHERE rcopia = ?', 
      $erx->{'NotificationID'}, $erx->{'OriginalPrescription'}->{'RcopiaID'}
    );
  }
}


sub get_phone {
  my $phones = shift;
  
  for my $prefix ( 'HP', 'CP', 'WP', 'NP', 'EM' ) {
    for my $phone ( @{$phones} ) {
      return $phone if substr ( $phone, 0, 2 ) eq $prefix;
    }
  }
  return $phones->[0];
}


sub make_entry {
  my $update_date = shift;
  my $type = shift;
  my $erx = shift;
  my $sig = shift;
  my $site = shift;
  my $drug_id = shift;
  my $drug =  $sig->{'Drug'};

  my @params;
  push @params,    
    $update_date,
    $type,

    $erx->{'OriginalPrescription'}->{'RcopiaID'} || '',
    $erx->{'NotificationID'} || '',

    $drug->{'RcopiaID'} || 0,
    $drug->{'NDCID'} || '',
    $sig->{'SourceDrug'}->{'SourceDrugNDCID'} || '',
    $sig->{'SourceDrug'}->{'SourceDrugDescription'} || '',
    $drug->{'BrandName'} || '',
    $drug->{'Form'} || '',
    $drug->{'Strength'} || '',
    $drug->{'Route'} || '',
    $drug->{'BrandType'} || '',
    $drug->{'Schedule'} || '',

    $sig->{'Action'} || '',
    $sig->{'Dose'} || '',
    $sig->{'DoseUnit'} || '',
    $sig->{'Route'} || '',
    $sig->{'DoseTiming'} || '',
    $sig->{'DoseOther'} || '',
    $sig->{'Duration'} || 0,
    $sig->{'Quantity'} || '',
    $sig->{'QuantityUnit'} || '',
    $sig->{'Refills'} || '',
    $sig->{'SubstitutionPermitted'} || '',
    $sig->{'OtherNotes'} || '',
    $sig->{'PatientNotes'} || '',
    $sig->{'Comments'} || '',
    ((length $sig->{'WrittenDate'} > 10) ? 
    IBEX::Time::formatted_timezone_change($sig->{'WrittenDate'},IBEX::WS::ERx::DR_FIRST_DATETIME_FORMAT(),$site) :
    ($sig->{'WrittenDate'} || '')),
    $drug_id;
  return \@params;
}

1;
