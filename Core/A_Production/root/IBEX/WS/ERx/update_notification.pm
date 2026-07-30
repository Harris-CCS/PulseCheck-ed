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
package IBEX::WS::ERx::update_notification;

use base 'IBEX::WS::ERx';

use LWP::UserAgent;
use HTTP::Cookies;
use JSON;
use IBEX::Time;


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

  # Get the most recent last_update_date associated with an 'L - update_notification' transaction
  my $res = $db->select_row( 'SELECT TOP 1 last_update_date FROM ibex..rcopia_erx_events WHERE event_type=? ORDER by rcopia_erx_events_id DESC', 'L' );
  # If no 'L' entries in rcopia_erx_events, get the most recent last_update_date for any transaction date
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

  return unless exists $resp->{'NotificationList'};

  for my $erx ( @{$resp->{'NotificationList'}->{'Notification'}} ) {
  
    # Check if we've seen this Notification before
	my $res = $self->{'db'}->select_row( 'SELECT notification_id FROM ibex..rcopia_refill WHERE notification_id = ?', $erx->{'RcopiaID'} );
	
	# If found, update existing row with status
	if ($res->{'notification_id'}){
	  my $sql = 'UPDATE ibex..rcopia_refill SET status = ? where notification_id = ?';
	  $self->{'db'}->execute( $sql, $erx->{'Status'}, $erx->{'RcopiaID'} );
	} else {
	
	# If this is a new Notification but the status is not 'pending', then skip it.  It's an update to a Notification that is unknown to us.
	next unless ( $erx->{'Status'} eq 'pending' );
	
	# Process the new pending Refill notification
    
	my $provider = $erx->{'Provider'};
	my $pat = $erx->{'Patient'};
    my $source_pat = $erx->{'SourcePatient'};
	my $pharmacy = $erx->{'Pharmacy'};
	my $sig = $erx->{'Sig'};
	my $sig_drug = $erx->{'Sig'}->{'Drug'};
	my $sigdisp = $erx->{'SigDispensed'};
	my $sigdisp_drug = $erx->{'SigDispensed'}->{'Drug'};
	
	# Dr First sends CreationDate as 'mm/dd/yyyy xx:xx:xx EDT'. Need to convert to local timezone.
    my $creation_date = IBEX::Time::formatted_timezone_change($erx->{'CreationDate'}->{'OriginalRequestDate'},IBEX::WS::ERx::DR_FIRST_DATETIME_FORMAT(),$self->{'params'}->{'org'}->get_field('site'));
    
	# Populate the rcopia_refill table
	my @columns;
	my @values;
	
	push @columns, 'timestamp'; push @values, $creation_date;
	push @columns, 'type'; push @values, $erx->{'Type'};
	push @columns, 'status'; push @values, $erx->{'Status'};
	push @columns, 'notification_id'; push @values, $erx->{'RcopiaID'};
	push @columns, 'sysdate'; push @values, IBEX::Time::timestamp();
	
    push @columns, 'rx_order_number'; push @values, '';
	push @columns, 'erx_status'; push @values, '';
	
	my $result = $self->get_drs_and_ibex($provider->{'Username'}, $pat->{'RcopiaID'}); 
    push @columns, 'ibex'; push @values, $result->{'ibex'};
	push @columns, 'site'; push @values, $result->{'site'};
	push @columns, 'drs_num'; push @values, $result->{'num'};
	push @columns, 'drs_status'; push @values, $result->{'status'};
		
	push @columns, 'provider_rcopia'; push @values, $provider->{'RcopiaID'};
	push @columns, 'provider_lname'; push @values, $provider->{'LastName'};
	push @columns, 'provider_fname'; push @values, $provider->{'FirstName'};
	push @columns, 'provider_username'; push @values, $provider->{'Username'};
	push @columns, 'provider_address1'; push @values, $provider->{'Address1'};
	push @columns, 'provider_address2'; push @values, $provider->{'Address2'};
	push @columns, 'provider_city'; push @values, $provider->{'City'};
	push @columns, 'provider_state'; push @values, $provider->{'State'};
	push @columns, 'provider_zip'; push @values, $provider->{'Zip'};
	push @columns, 'provider_phone'; push @values, $provider->{'Phone'};
	
	push @columns, 'pat_rcopia'; push @values, $pat->{'RcopiaID'};
	push @columns, 'pat_prefix'; push @values, $pat->{'Prefix'};
	push @columns, 'pat_last_name'; push @values, $pat->{'LastName'};
	push @columns, 'pat_first_name'; push @values, $pat->{'FirstName'};
	push @columns, 'pat_middle_name'; push @values, $pat->{'MiddleName'};
	push @columns, 'pat_suffix'; push @values, $pat->{'Suffix'};
	push @columns, 'pat_sex'; push @values, $pat->{'Sex'};
	push @columns, 'pat_dob'; push @values, $pat->{'DOB'};
	push @columns, 'pat_address1'; push @values, $pat->{'Address1'};
	push @columns, 'pat_address2'; push @values, $pat->{'Address2'};
	push @columns, 'pat_city'; push @values, $pat->{'City'};
	push @columns, 'pat_state'; push @values, $pat->{'State'};
	push @columns, 'pat_zip'; push @values, $pat->{'Zip'};
	push @columns, 'pat_home_phone'; push @values, $pat->{'HomePhone'};
	push @columns, 'pat_work_phone'; push @values, $pat->{'WorkPhone'};
	
	push @columns, 'pharmacy_rcopia'; push @values, $pharmacy->{'RcopiaID'};
	push @columns, 'refill_text'; push @values, $erx->{'Text'};
	
    push @columns, 'sig_source_ndc'; push @values, $sig->{'SourceDrug'}->{'SourceDrugNDCID'};
	push @columns, 'sig_source_description'; push @values, $sig->{'SourceDrug'}->{'SourceDrugDescription'};
	push @columns, 'sig_action'; push @values, $sig->{'Action'};
	push @columns, 'sig_dose'; push @values, $sig->{'Dose'};
	push @columns, 'sig_dose_unit'; push @values, $sig->{'DoseUnit'};
	push @columns, 'sig_route2'; push @values, $sig->{'Route'}; 
	push @columns, 'sig_dose_timing'; push @values, $sig->{'DoseTiming'};
	push @columns, 'sig_dose_other'; push @values, $sig->{'DoseOther'};
	push @columns, 'sig_duration'; push @values, $sig->{'Duration'};
	push @columns, 'sig_quantity'; push @values, $sig->{'Quantity'};
	push @columns, 'sig_quantity_unit'; push @values, $sig->{'QuantityUnit'};
	push @columns, 'sig_refills'; push @values, $sig->{'Refills'};
	push @columns, 'sig_substitution'; push @values, $sig->{'SubstitutionPermitted'};
	push @columns, 'sig_other_notes'; push @values, $sig->{'OtherNotes'};
	push @columns, 'sig_patient_notes'; push @values, $sig->{'PatientNotes'};
	push @columns, 'sig_comments'; push @values, $sig->{'Comments'};
	push @columns, 'sig_date_written'; push @values, $sig->{'WrittenDate'};
	push @columns, 'sig_date_last_filled'; push @values, $sig->{'LastFillDate'};
	
	push @columns, 'sig_strength'; push @values, $sig_drug->{'Strength'};
    push @columns, 'sig_schedule'; push @values, $sig_drug->{'Schedule'};
    push @columns, 'sig_form'; push @values, $sig_drug->{'Form'};
	push @columns, 'sig_route'; push @values, $sig_drug->{'Route'};
    push @columns, 'sig_rcopia'; push @values, $sig_drug->{'RcopiaID'};
    push @columns, 'sig_ndc'; push @values, $sig_drug->{'NDCID'};
    push @columns, 'sig_brand_type'; push @values, $sig_drug->{'BrandType'};
    push @columns, 'sig_brand'; push @values, $sig_drug->{'BrandName'};
	
	push @columns, 'sigdisp_source_ndc'; push @values, $sigdisp->{'SourceDrug'}->{'SourceDrugNDCID'};
	push @columns, 'sigdisp_source_description'; push @values, $sigdisp->{'SourceDrug'}->{'SourceDrugDescription'};
	push @columns, 'sigdisp_action'; push @values, $sigdisp->{'Action'};
	push @columns, 'sigdisp_dose'; push @values, $sigdisp->{'Dose'};
	push @columns, 'sigdisp_dose_unit'; push @values, $sigdisp->{'DoseUnit'};
	push @columns, 'sigdisp_route2'; push @values, $sigdisp->{'Route'};
	push @columns, 'sigdisp_dose_timing'; push @values, $sigdisp->{'DoseTiming'};
	push @columns, 'sigdisp_dose_other'; push @values, $sigdisp->{'DoseOther'};
	push @columns, 'sigdisp_duration'; push @values, $sigdisp->{'Duration'};
	push @columns, 'sigdisp_quantity'; push @values, $sigdisp->{'Quantity'};
	push @columns, 'sigdisp_quantity_unit'; push @values, $sigdisp->{'QuantityUnit'};
	push @columns, 'sigdisp_refills'; push @values, $sigdisp->{'Refills'};
	push @columns, 'sigdisp_substitution'; push @values, $sigdisp->{'SubstitutionPermitted'};
	push @columns, 'sigdisp_other_notes'; push @values, $sigdisp->{'OtherNotes'};
	push @columns, 'sigdisp_patient_notes'; push @values, $sigdisp->{'PatientNotes'};
	push @columns, 'sigdisp_comments'; push @values, $sigdisp->{'Comments'};
	push @columns, 'sigdisp_date_written'; push @values, $sigdisp->{'WrittenDate'};
	push @columns, 'sigdisp_date_last_filled'; push @values, $sigdisp->{'LastFillDate'};
	
	push @columns, 'sigdisp_strength'; push @values, $sigdisp_drug->{'Strength'};
    push @columns, 'sigdisp_schedule'; push @values, $sigdisp_drug->{'Schedule'};
    push @columns, 'sigdisp_form'; push @values, $sigdisp_drug->{'Form'};
	push @columns, 'sigdisp_route'; push @values, $sigdisp_drug->{'Route'};
    push @columns, 'sigdisp_rcopia'; push @values, $sigdisp_drug->{'RcopiaID'};
    push @columns, 'sigdisp_ndc'; push @values, $sigdisp_drug->{'NDCID'};
    push @columns, 'sigdisp_brand_type'; push @values, $sigdisp_drug->{'BrandType'};
    push @columns, 'sigdisp_brand'; push @values, $sigdisp_drug->{'BrandName'};
    
    my $sql = 'INSERT INTO ibex..rcopia_refill (' . join(", ",@columns) . ') VALUES (' . join(',', (('?') x @values)) . ')';
	
	$self->{'db'}->execute( $sql, @values );
	
    # Create an event entry
    $self->{'db'}->execute(
      'INSERT INTO ibex..rcopia_erx_events (rcopia,event_date,event_code,event_type,action,reason,last_update_date) VALUES (?,?,?,?,?,?,?)',
      $erx->{'RcopiaID'}, $creation_date, $erx->{'Type'}, 'L', 'e-Rx Refill Request', $erx->{'Status'}, $resp->{'LastUpdateDate'}
    );

  }
  }
}

# Needed if we process <Notification><SourcePatient><Communication>
sub get_phone {
  my $phones = shift;
  
  for my $prefix ( 'HP', 'CP', 'WP', 'NP', 'EM' ) {
    for my $phone ( @{$phones} ) {
      return $phone if substr ( $phone, 0, 2 ) eq $prefix;
    }
  }
  return $phones->[0];
}

# Method:  get_drs_and_ibex
# Purpose: Given an rcopia_username of the provider and rcopia id of a patient, attempt to determine the user num from drs and patient ibex, as well as the site to 
#   which they belong.  Try to locate the site in which the provder and patient can both be found.  If multiple matches, choose the most recent patient visit, and the
#   highest (latest) user 'num'.  If patient and doctor can't be found at the same site, just look to make a match on the doctor, and the patient will not be matched
#   to an ibex number in our system.  In that case, only the patient info passed from Dr First will be presented to the user in the Refill report.
#
# Params:  rcopia_username of the provider, rcopia id of the patient
#
# Returns: sql result hash of drs.num, drs.status, drs.site and pat/hst.ibex if matches for those values were found
sub get_drs_and_ibex {
  my $self = shift;
  my $rcopia_username = shift;
  my $rcopia_patient = shift;
  
  # Best case scenario.. we are able to match an active doc and patient at the same site.
  #  First check pat table..
  my $res = $self->{'db'}->select_row( 'SELECT TOP 1 drs.num, drs.status, drs.site, pat.ibex 
                                        FROM drs JOIN pat ON drs.site = pat.site 
										WHERE drs.rcopia_username = ? AND drs.status = ? AND pat.rcopia = ?
										ORDER BY pat.ibex DESC, drs.num DESC', 
                                        $rcopia_username, 'A', $rcopia_patient);
  #  Then check hst table..
  unless ( $res->{'num'} ) {
    $res = $self->{'db'}->select_row( 'SELECT TOP 1 drs.num, drs.status, drs.site, hst.ibex 
                                       FROM drs JOIN hst ON drs.site = hst.site 
									   WHERE drs.rcopia_username = ? AND drs.status = ? AND hst.rcopia = ?
									   ORDER BY hst.ibex DESC, drs.num DESC', 
                                       $rcopia_username, 'A', $rcopia_patient);
  }
  # Second best scenario.. we match the patient and doctor at the same site, but the doctor is inactive.
  #  First check pat table..  
  unless ( $res->{'num'} ) {
    $res = $self->{'db'}->select_row( 'SELECT TOP 1 drs.num, drs.status, drs.site, pat.ibex 
                                       FROM drs JOIN pat ON drs.site = pat.site 
									   WHERE drs.rcopia_username = ? AND pat.rcopia = ?
									   ORDER BY pat.ibex DESC, drs.num DESC', 
                                       $rcopia_username, $rcopia_patient);
  # Then check hst table..									   
  } 
  unless ( $res->{'num'} ) {
    $res = $self->{'db'}->select_row( 'SELECT TOP 1 drs.num, drs.status, drs.site, hst.ibex 
                                       FROM drs JOIN hst ON drs.site = hst.site 
									   WHERE drs.rcopia_username = ? AND hst.rcopia = ?
									   ORDER BY hst.ibex DESC, drs.num DESC', 
                                       $rcopia_username, $rcopia_patient);
  } 
  # At this point we've determined that the doctor and patient don't exist within the same site.  Ibex column in rcopia_refill will not be populated (patient will be 'free text').
  # Third best scenario.. match to any active doctor.  If multiple docs match, choose highest num.  
  unless ( $res->{'num'} ) {
    $res = $self->{'db'}->select_row( 'SELECT TOP 1 drs.num, drs.status, drs.site
                                       FROM drs  
									   WHERE drs.rcopia_username = ? drs.status = ?
									   ORDER BY drs.num DESC',
                                       $rcopia_username, 'A');
  } 
  # Lastly, see if there is a doctor match to any inactive docs.  If not found here, the doctor rcopia sent to us is unrecognized by PulseCheck.
  unless ( $res->{'num'} ) {
    $res = $self->{'db'}->select_row( 'SELECT TOP 1 drs.num, drs.status, drs.site
                                       FROM drs  
									   WHERE drs.rcopia_username = ?
									   ORDER BY drs.num DESC',
                                       $rcopia_username);
  }
  
  return $res;
}

1;
