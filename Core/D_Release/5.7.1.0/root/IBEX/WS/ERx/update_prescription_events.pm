use strict;

## Package: IBEX::WS::ERx::update_prescription_events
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
##      'M' - from update_prescription_events <RxChange>
##
##      'R' - from update_rxchange <RxChange>
##
##      'F' - from update_rxfill <RxFill>
##
##      'X' - from operations not associated with update_prescription_events (Java submits)
##
##      'L' - from update_notification  (Refills)
##

package IBEX::WS::ERx::update_prescription_events;

use base 'IBEX::WS::ERx';

use LWP::UserAgent;
use HTTP::Cookies;
use JSON;
use IBEX::Time;

use Date::Parse;
use DateTime;
use DateTime::TimeZone;
use POSIX qw(strftime);

use constant ERX_STATUS_MAP => {
  'A' => 'Auth Required',
  'S' => 'Submitted',
  'V' => 'Verified',
  'C' => 'Completed',
  'P' => 'Prepared',
  'E' => 'Error',
  'F' => 'Failed',
  'D' => 'Deleted',   ## for EPCS.
  'X' => 'Cancelled', ## for EPCS Authenticated and non-controlled substance orders.
  'U' => 'Changed',   ## Updated due to a Change request from the Pharmacy
};

use constant {
  complete_code => {
    'edv'  => 1,
    'fdv'  => 1,
    'cedv' => 1,
    'cfdv' => 1,
    'xedv' => 1,
  },

  fail_code => {
    'um'  => 1,
    'ua'  => 1,
    'cun' => 1,
  },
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

  # Get the most recent last_update_date associated with an 'E - update_prescription_events' transaction
  my $res = $db->select_row( 'SELECT TOP 1 last_update_date FROM ibex..rcopia_erx_events WHERE event_type IN (?,?,?,?) ORDER by rcopia_erx_events_id DESC', 'E', 'C', 'M', 'P' );
  # If no 'E' entries in rcopia_erx_events, get the most recent last_update_date for any transaction date
  $res = $db->select_row( 'SELECT TOP 1 last_update_date FROM ibex..rcopia_erx_events ORDER by rcopia_erx_events_id DESC' ) unless $res->{'last_update_date'};
  # Should only need this when client first gets 5.7.1 since the last_update_date column did not exist before that.
  # After the first update_prescription_events is processed in 5.7.1, we should no longer land here.
  $res = $db->select_row( 'SELECT TOP 1 event_date AS last_update_date FROM ibex..rcopia_erx_events ORDER by rcopia_erx_events_id DESC' ) unless $res->{'last_update_date'};
  
  $params->{'last_update_date'} = $res->{'last_update_date'};

  $self->_init($params);
  return $self;
}

sub collect_data {
  my $self = shift;
  my $db = $self->{'db'};

  my $params = $self->{'params'};
  # Configure for the selected mode of operation
  #  1) patient info includes error, failed and entries in progress
  #  2) report info only includes submitted entries that have not completed/failed
  my ( $sql, $where_sql, @where_parms, $range_sql, @range_parms );
  if ( exists $params->{'patient'} ) {
    # used by Prescription Writer and Dispo pages
    $where_sql = 'ibex=? AND site=? AND erx_status IN (?,?,?,?,?,?) AND status <> ? ORDER BY name';
    @where_parms = (
      $params->{'patient'}->get_field('ibex'),
      $params->{'patient'}->get_field('site'),
      'P', 'E', 'F', 'S', 'V', 'A',
      'I'
    );
    $range_sql = '';
    @range_parms = ();

  } elsif ( $params->{'days'} ) {
    # used by the erx-status-monitor
    # only gather recent entries and entries for any patient on the tracking board.
    my $site = $params->{'org'}->get_field('site');
    require IBEX::Time;
    my $check_date = IBEX::Time::subtract_days($params->{'days'}, IBEX::Time::timestamp(IBEX::Time::site_time($site)));
    $where_sql = 'site=? AND ( erx_status IN (?,?)  OR (erx_notification_id > ?) ) AND status <> ?';
    @where_parms = ( $site, 'S', 'A', '', 'I' );
    $range_sql = ' AND (sysdate>? OR ibex=(select ibex from pat where ibex=rx.ibex))';
    @range_parms = ( $check_date );
  } else {
    # used for Pulsecheck reports.
    my $site = $params->{'org'}->get_field('site');
    $where_sql = 'site=? AND ( erx_status IN (?,?)  OR (erx_notification_id > ?) ) AND status <> ?';
    @where_parms = ( $site, 'S', 'A', 'I' );
    $range_sql = ' AND ibex BETWEEN ? AND ?';
    @range_parms = ( $params->{'fromdate'}, $params->{'thrudate'} );
  }

  # gather the e-Rx entries that need a status check
  my ( @prescriptions, @erx_list, %erx_info );
  $sql = 'SELECT * FROM ibex..rx WHERE ' . $where_sql . $range_sql;

  while ( my $res = $db->select_rows( $sql, @where_parms, @range_parms ) ) {
    push @prescriptions, $res->{'rcopia'} if $res->{'rcopia'};
    push @erx_list, $res;
    $erx_info{$res->{'rcopia'}} = $res;
  }

  # gather the event information for the submitted prescriptions
  my ( @event_list, %event_info );
  $sql = 'SELECT * FROM ibex..rcopia_erx_events
          WHERE rcopia IN (SELECT rcopia FROM ibex..rx WHERE erx_status IN (?,?) OR (erx_notification_id > ?)' . $range_sql . ')';
  while ( my $res = $db->select_rows( $sql, 'S', 'A', @range_parms ) ) {
    $event_info{$res->{'rcopia'}}{$res->{'event_date'}} = $res->{'event_code'};
    $params->{'last_event'} = $res->{'event_date'} if $res->{'event_type'} eq 'E';
    push @event_list, $res;
  }

  $params->{'prescriptions'} = \@prescriptions;
  $params->{'erx_list'}      = \@erx_list;
  $params->{'events'}        = \@event_list;
  $params->{'event_info'}    = \%event_info;
}

## Method - get_event_code_description
##
## Purpose - get the description of an event code
##
## Parameters - event_code
##
## Returns - The text that describes the meaning of the event_code
##
use constant event_code_description => {
  'edq'   => 'Queued for electronic delivery. An electronic transmission is pending or in transit',
  'ednr'  => 'Electronic delivery not responded, a prescription will attain this event if a verified status has not been received within 24 hours.',
  'ednv'  => 'Electronic delivery completed, not verified',
  'edv'   => 'Electronic delivery completed, verified',
  'edf'   => 'Failed electronic delivery. An error was received for the transmission',
  'fdq'   => 'Queued for delivery by fax. The prescription was sent for fax backup, but has not yet been delivered. This status may be repeated when a prescription is re-queued',
  'fdv'   => 'Fax delivery completed. The prescription was faxed successfully. This is a terminal status. Partners must stop polling for a prescription once this status is received',
  'fdf'   => 'Failed fax delivery. The fax attempt failed',
  'um'    => 'Marked undeliverable. DrFirst staff could not fax the prescription, and so marked the prescription as undeliverable',
  'ua'    => 'Acknowledged undeliverable. Practice staff acknowledged notice of the undeliverable prescription. When this status is present, it must also agree with the presence of in the update_prescription response',
  'cedq'  => 'Cancellation queued for electronic delivery. An electronic transmission is pending or in transit',
  'cednr' => 'Cancellation electronic delivery not received, a prescription will attain this event if a verified status has not been received within 12 hours.',
  'cednv' => 'Cancellation electronic delivery completed, not verified.',
  'cedv'  => 'Cancellation electronic delivery completed, verified.',
  'cedf'  => 'Cancellation failed electronic delivery. An error was received for the transmission',
  'cfdq'  => 'Queued for delivery by fax. The prescription was sent for fax backup, but has not yet been delivered. This status may be repeated when a cancel request is re-queued. This may happen either if the pharmacy does not support electronic cancellations or if the electronic delivery of a cancellation failed',
  'cfdv'  => 'Fax delivery completed. The cancellation was faxed successfully',
  'cfdf'  => 'Cancellation failed fax delivery. The fax attempt failed',
  'cun'   => 'Cancellation marked undeliverable. DrFirst staff could not fax the cancellation, and so marked the cancellationas undeliverable',
  'cua'   => 'Cancellation acknowledged undeliverable. Practice staff acknowledged notice of the undeliverable cancellation',
  # Note: The transaction event codes below will be used for rxchange responses of Type P that are approved or denied and rxchange responses of Type T or G that are denied.',
  'xedq'  => 'Rxchange response queued for electronic delivery. An electronic transmission is pending or in transit.',
  'xedv'  => 'Rxchange response electronic delivery completed, verified.',
  'xedf'  => 'Rxchange response failed electronic delivery.',

  # Caancelation responses
  'canstat' => 'Cancellation status:',
  'canresp' => 'Cancellation response:',

  # rx Changes
  'rxchg' => 'Rx Change Request received',

  # rx Fill
  'rxfill' => 'Rx Fill status',

  # Pulsecheck generated evens
  'pccans'  => 'Cancel request was submitted.',
  'pccanf'  => 'Cancel request failed.',
  'pcdels'  => 'EPCS Delete request was accepted.',
  'pcdelf'  => 'EPCS Delete request failed.',
  'PCnts'   => 'EPCS Authentication attempt was successful',
  'PCntf'   => 'EPCS Authentication attempt failed.',
  'PCrcds' => 'e-Rx Change Request - Deny sent',
  'PCrcdf' => 'e-Rx Change Request - Deny failed',
  'PCrcas' => 'e-Rx Change Request - Accept sent',
  'PCrcaf' => 'e-Rx Change Request - Accept failed',
};

sub get_event_code_description {
  my ( $self, $event_code ) = @_;

  return "Unknown event code ($event_code)" unless exists event_code_description->{lc $event_code};
  return event_code_description->{lc $event_code};
}


## Method - get_event_info
##
## Parameters - None
##
## Returns - an array of the event information
##
sub get_event_info {
  my $self = shift;
  $self->collect_data() unless exists $self->{'params'}->{'events'};
  return @{$self->{'params'}->{'events'}};
}


## Method - get_incomplete_erx
##
## Purpose - get the prescription info for e-Rx entries that have not completed
##
## Parameters - None
##
## Returns - an array/list of hashes containing e-Rx entries not completed (includes errors/failures)
##
sub get_incomplete_erx {
  my $self = shift;
  $self->collect_data() unless exists $self->{'params'}->{'erx_list'};
  return @{$self->{'params'}->{'erx_list'}};
}


## Method - get_prescriptions
##
## Purpose - get the prescription info for e-Rx entries
##
## Parameters - None
##
## Returns - an array/list of hashes containing e-Rx entries (includes errors/failures)
##
sub get_prescriptions {
  my $self = shift;
  $self->collect_data() unless exists $self->{'params'}->{'prescriptions'};
  return @{$self->{'params'}->{'prescriptions'}};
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
  if ( $resp->{'Status'} ne 'ok' ) {
    return 0;
  }

  $self->collect_data() unless exists $self->{'params'}->{'event_info'};
  # process the XML
  if ( $resp->{'PrescriptionList'} ) {

    # determining timezone outside loop since there is a likelihood we'll need it inside
    # using eastern based timezones since currently only supporting Dr. First
    my $timezone = IBEX::Time::is_dst() ? ' EDT' : ' EST';
    for my $erx ( @{$resp->{'PrescriptionList'}->{'Prescription'}} ) {
	  my @event_info;
      my $rcopia = $erx->{'RcopiaID'};
	  my $last_update_date = $resp->{'LastUpdateDate'};
      next unless $rcopia;
      my $last_event;
      for my $event ( @{$erx->{'TransmissionHistory'}->{'TransmissionEvent'}} ) {
        # don't store events that have already been stored.
        next if exists $self->{'params'}->{'event_info'}->{$erx->{'RcopiaID'}}{$event->{'EventDate'}};
		# don't process 'EFR' (fill) events.  These are being processed by update_rxfill.pm
		next if $event->{'EventCode'} eq 'EFR';
        my $sort_date = $event->{'EventDate'};
        $sort_date =~ s/^(\d*)\/(\d*)\/(\d*) (\.*)/$3\/$2\/$1 $4/;
        my $eventDate = IBEX::Time::formatted_timezone_change($event->{'EventDate'}.$timezone,IBEX::WS::ERx::DR_FIRST_DATETIME_FORMAT(),$self->{'params'}->{'org'}->get_field('site'));
        push @event_info, [ $sort_date, $rcopia, $eventDate, $event->{'EventCode'}, 'E', '', '' ];
        $last_event = $event;
      }

      # update rx entry for the newest event.
      my ( $erx_status, $erx_event );
      if ( $erx->{'Status'} eq 'archived' ) {
        $erx_status = 'F';
        $erx_event = "Dr. First was unable to process the order.\nResubmit for e-Rx processing";
      }
      elsif ( $erx->{'Status'} eq 'error' ) {
        $erx_status = 'E';
        $erx_event = "Not sent because of errors (both electronic and fax failed)";
      }
      elsif ( $erx->{'Status'} eq 'sent' ) {
        $erx_status = 'S';
        my $sendDate = IBEX::Time::formatted_timezone_change($erx->{'SendDate'}.$timezone,IBEX::WS::ERx::DR_FIRST_DATETIME_FORMAT(),$self->{'params'}->{'org'}->get_field('site'));
        $erx_event = "Sent using '$erx->{'SendMethod'}' on $sendDate";
      }
      elsif ( $erx->{'Status'} eq 'cancelled' ) {
        $erx_status = 'X';
        $erx_event = 'e-Rx Cancelled';
      }
      elsif ( $erx->{'Status'} eq 'deleted' ) {
        $erx_status = 'D';
        $erx_event = 'e-Rx Deleted';
      }
      elsif ( $last_event ) {
        my $event_code = lc $last_event->{'EventCode'};

        $erx_status = exists fail_code->{$event_code}     ? 'F':
                      exists complete_code->{$event_code} ? 'V':
                                                            'S';
        $erx_event = $self->get_event_code_description ( $event_code );
      }
      if ( $erx_event ) {
        my $sql =  'UPDATE ibex..rx SET erx_status=?,erx_event=? WHERE rcopia=?';
        $self->{'db'}->execute( $sql, $erx_status, $erx_event, $rcopia );
      }

      if ( $erx->{'Cancellation'} ) {
        my $can = $erx->{'Cancellation'};
        my $date = IBEX::Time::formatted_timezone_change($can->{'DateRequested'},IBEX::WS::ERx::DR_FIRST_DATETIME_FORMAT(),$self->{'params'}->{'org'}->get_field('site'));
        my $sort_date = $can->{'DateRequested'};
        $sort_date =~ s/^(\d*)\/(\d*)\/(\d*) (\.*)/$3\/$2\/$1 $4/;
        my $action = $can->{'Status'};
        my $code = 'canstat';
        my $reason = "Reason: $can->{'CancelReason'}";
        my $sel = $can->{'CancelResponse'};
        if ( $sel ) {
          $sort_date = $sel->{'CancelResponseDate'};
          $sort_date =~ s/^(\d*)\/(\d*)\/(\d*) (\.*)/$3\/$2\/$1 $4/;
          $action = $sel->{'Status'};
          $code = 'canresp';
          $reason = "Notes : $sel->{'Notes'}";
        }
        push @event_info, [ $sort_date, $erx->{'RcopiaID'}, $date, $code, 'C', $action, $reason ];
        my $sql = 'UPDATE ibex..rx SET erx_status=?, erx_event=? WHERE rcopia=?';
        my $info = "Reason: '$can->{'CancelReason'}'";
        $info .= "Pharmacist Notes:\n" . $sel->{'Notes'} if $sel->{'Notes'};
        $self->{'db'}->execute( $sql, 'X', $info, $erx->{'RcopiaID'} );
      }

      if ( exists $erx->{'RxChange'} ) {
        my $sel = $erx->{'RxChange'};
        my $lastActionDate = $sel->{'LastActionDate'};
        my $date = IBEX::Time::formatted_timezone_change($lastActionDate,IBEX::WS::ERx::DR_FIRST_DATETIME_FORMAT(),$self->{'params'}->{'org'}->get_field('site'));
        my $sort_date = $lastActionDate;
        $sort_date =~ s/^(\d*)\/(\d*)\/(\d*) (\.*)/$3\/$2\/$1 $4/;
        my $status =  $sel->{'Status'};
        my $rcopia =  ref $sel->{'OriginalPrescription'} ? $sel->{'OriginalPrescription'}->{'RcopiaID'} : $erx->{'RcopiaID'}; # may be an issue with the demo site not up to date
        push @event_info, [ $sort_date, $rcopia, $date, $status, 'M', "RxChange: $status", '' ];
        if ( $status eq 'pending' ) {
          my $sql =  'UPDATE ibex..rx SET erx_notification_id=? WHERE order_number=?';
          $self->{'db'}->execute( $sql, $sel->{'NotificationID'}, $sel->{'OriginalPrescription'}->{'RcopiaID'} );
        }
        elsif ( $status eq 'approved') {
          # removed unneeded coded and keeping 'approved' status block in case it's needed again
        }
        elsif ( $status eq 'denied' ) {
          my $sql = 'UPDATE ibex..rx SET erx_notification_id=? WHERE order_number=?';
          $self->{'db'}->execute( $sql, $sel->{'NotificationID'}, $erx->{'ExternalID'} );
        }
        
        my $approvedWithChangeRcopia =  $erx->{'RcopiaID'};
        my $prescriberOrderNumber = $erx->{'ExternalID'};
        my $fromNotificationID = $erx->{'FromNotificationID'};
        my $approvedWithChangeStatus = $erx->{'Status'};
        
        if ($approvedWithChangeRcopia && $prescriberOrderNumber) {
          my $sql =  'UPDATE ibex..rx SET rcopia=?,erx_status=?,erx_event=?,from_erx_notification_id=? WHERE order_number=?';
          $self->{'db'}->execute( $sql, $approvedWithChangeRcopia, $erx_status, $erx_event, $fromNotificationID, $prescriberOrderNumber );
        }
      }

      if ( exists $erx->{'PDMPReportStatusList'} ) {
        for my $sel ( @{$erx->{'PDMPReportStatusList'}->{'PDMPReportStatus'}} ) {
          my $sort_date = $sel->{'ReportDateTime'};
          $sort_date =~ s/^(\d*)\/(\d*)\/(\d*) (\.*)/$3\/$2\/$1 $4/;
          push @event_info, [ $sort_date, $erx->{'RcopiaID'}, $sel->{'ReportDateTime'}, $sel->{'Code'}, 'P', 'PDMP', $sel->{'Message'} ];
        }
      }

      # store the info in the order of the event date
      for my $info ( sort { $a->[0] cmp $b->[0] } @event_info ) {
        shift @{$info};
        $self->{'db'}->execute( 'INSERT INTO ibex..rcopia_erx_events (rcopia,event_date,event_code,event_type,action,reason,last_update_date) VALUES (?,?,?,?,?,?,?)', @{$info}, $last_update_date );
      }
    }
  }

  return 1;
}


1;
