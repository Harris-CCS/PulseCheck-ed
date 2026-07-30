use strict;

## Package: IBEX::WS::ERx::update_rxfill
##
## Purpose: Process the e-Rx operations for updating the Rx Fill status of the submitted prescription
##
## Methods: new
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

package IBEX::WS::ERx::update_rxfill;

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

  # Get the most recent last_update_date associated with an 'F - update_rxfill' transaction
  my $res = $db->select_row( 'SELECT TOP 1 last_update_date FROM ibex..rcopia_erx_events WHERE event_type=? ORDER by rcopia_erx_events_id DESC', 'F' );
  # If no 'F' entries in rcopia_erx_events, get the most recent last_update_date for any transaction date
  $res = $db->select_row( 'SELECT TOP 1 last_update_date FROM ibex..rcopia_erx_events ORDER by rcopia_erx_events_id DESC' ) unless $res->{'last_update_date'};
  # Should only need this when client first gets 5.7.1 since the last_update_date column did not exist before that.
  # After the first update_prescription_events is processed in 5.7.1, we should no longer land here.
  $res = $db->select_row( 'SELECT TOP 1 event_date AS last_update_date FROM ibex..rcopia_erx_events ORDER by rcopia_erx_events_id DESC' ) unless $res->{'last_update_date'};
  
  $params->{'last_update_date'} = $res->{'last_update_date'};

  $self->_init($params);
  return $self;
}

sub store {
  my $self = shift;
  my $resp = shift;

  if ( $resp->{'Status'} eq 'ok' && $resp->{'PharmacyFillEventList'} ) {
    for my $sel ( @{ $resp->{'PharmacyFillEventList'}->{'PharmacyFillEvent'} } ) {
      next unless $sel->{'OriginalPrescription'}->{'RcopiaID'};
      $self->{'db'}->execute(
        "UPDATE rx SET erx_fill=? WHERE order_number=?",
        $sel->{'FillStatus'}, $sel->{'OriginalPrescription'}->{'PrescriberOrderNumber'}
      );
      # Dr First sends FillDate as '04/11/2017 00:00:00 EDT'. Need to convert to local timezone.
      my $fill_date = IBEX::Time::formatted_timezone_change($sel->{'FillDate'},IBEX::WS::ERx::DR_FIRST_DATETIME_FORMAT(),$self->{'params'}->{'org'}->get_field('site'));
      $self->{'db'}->execute(
        'INSERT INTO ibex..rcopia_erx_events (rcopia,event_date,event_code,event_type,action,reason,last_update_date) VALUES (?,?,?,?,?,?,?)',
        $sel->{'OriginalPrescription'}->{'RcopiaID'}, $fill_date, 'rxfill', 'F', $sel->{'FillStatus'}, $sel->{'FillNote'}, $resp->{'LastUpdateDate'}
      );
    }
  }
  
  return 1;
}

1;
