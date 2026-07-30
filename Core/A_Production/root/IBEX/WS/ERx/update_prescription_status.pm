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
package IBEX::WS::ERx::update_prescription_events;

use base 'IBEX::WS::ERx';

use LWP::UserAgent;
use HTTP::Cookies;
use JSON;

use constant ERX_STATUS_MAP => {
  'S' => 'Submitted',
  'C' => 'Completed',

  'P' => 'Prepared',
  'E' => 'Error',
  'T' => 'Error',     ## It's a "temporary" error, until the e-Rx status monitor would change its status and send any appropriate messages
  'F' => 'Failed',
  'D' => 'Deleted',   ## for EPCS.
  'X' => 'Cancelled', ## for EPCS Authenticated and non-controlled substance orders.
  'U' => 'Changed',   ## Updated due to a Change rrequest from the Pharmacy
  'A' => 'Auth Required',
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

require IBEX::Time;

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

  # Configure for the selected mode of operation
  #  1) patient info includes error, failed and entries in progress
  #  2) report info only includes submitted entries that have not completed/failed
  my ( $sql, $where_sql, @where_parms, $range_sql, @range_parms );
  if ( exists $params->{'patient'} ) {
    $where_sql = 'ibex=? AND site=? AND erx_status IN (?,?,?,?,?,?) AND status <> ? ORDER BY name';
    @where_parms = (
      $params->{'patient'}->get_field('ibex'),
      $params->{'patient'}->get_field('site'),
      'P', 'E', 'F', 'S', 'A', 'T',
      'I'
    );
    $range_sql = '';
    @range_parms = ();

  } elsif ( $params->{'days'} ) {
    # only gather recent entries and entries for any patient on the tracking board.
    my $site = $params->{'org'}->get_field('site');
    my $check_date = IBEX::Time::subtract_days($params->{'days'}, IBEX::Time::timestamp(IBEX::Time::site_time($site)));
    $where_sql = 'site=? AND erx_status IN (?,?) AND status <> ?';
    @where_parms = ( $site, 'S', 'A', 'I' );
    $range_sql = ' AND (sysdate>? OR ibex=(select ibex from pat where ibex=rx.ibex))';
    @range_parms = ( $check_date );

  } else {
    my $site = $params->{'org'}->get_field('site');
    $where_sql = 'site=? AND erx_status IN (?,?) AND status <> ?';
    @where_parms = ( $site, 'S', 'A', 'I' );
    $range_sql = ' AND ibex BETWEEN ? AND ?';
    @range_parms = ( $params->{'fromdate'}, $params->{'thrudate'} );
  }

  # gather the e-Rx entries that need a status check
  my ( @prescriptions, @erx_list );
  $sql = 'SELECT * FROM ibex..rx WHERE ' . $where_sql . $range_sql;
  while ( my $res = $db->select_rows( $sql, @where_parms, @range_parms ) ) {
    $res->{'erx_event'} = 'Not yet submitted to e-Rx' if $res->{'erx_status'} eq 'P';
    push @prescriptions, $res->{'rcopia'} if $res->{'rcopia'};
    push @erx_list, $res;
  }

  # gather the event information for the submitted prescriptions
  my ( @event_list, %event_info );
  $sql = 'SELECT * FROM ibex..rcopia_erx_events
          WHERE rcopia IN (SELECT rcopia FROM ibex..rx WHERE erx_status IN (?,?)' . $range_sql . ')';
  while ( my $res = $db->select_rows( $sql, 'S', 'A', @range_parms ) ) {
    $event_info{$res->{'rcopia'}}{$res->{'event_date'}} = $res->{'event_code'};
    push @event_list, $res;
  }

  $params->{'prescriptions'} = \@prescriptions;
  $params->{'erx_list'}      = \@erx_list;
  $params->{'events'}        = \@event_list;
  $params->{'event_info'}    = \%event_info;

  # create the object
  my $self = bless {'db' => $db, 'params' => $params}, $class;
  $self->_init($params);
  return $self;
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

  # Pulsecheck generated evens
  'pccans' => 'Cancel request was accepted.',
  'pccanf' => 'Cancel request failed.',
  'pcdels' => 'EPCS Delete request was accepted.',
  'pcdelf' => 'EPCS Delete request failed.',
  'PCnts'  => 'EPCS Authentication attempt was successful',
  'PCntf'  => 'EPCS Authentication attempt failed.',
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
  return @{$self->{'params'}->{'erx_list'}};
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

  my ( @erx_info, @erx_list, %status_info );

  # process the XML
  my %erx_update;
  if ( exists $resp->{'PrescriptionList'} ) {
    for my $erx ( @{$resp->{'PrescriptionList'}->{'Prescription'}} ) {
      my $rcopia = $erx->{'RcopiaID'};
      next unless $rcopia;

      if ( $erx->{'Error'} ) {
        next unless $erx->{'RcopiaID'};
        $erx_update{$rcopia}{'erx_status'} = 'E';
        $erx_update{$rcopia}{'erx_event'} = $erx->{'Error'}->{'Description'};
        next;
      }

      my $last_event;
      for my $event ( @{$erx->{'TransmissionHistory'}->{'TransmissionEvent'}} ) {
        # don't store events that have already been stored.
        next if exists $self->{'params'}->{'event_info'}->{$erx->{'RcopiaID'}}{$event->{'EventDate'}};

        # store new events
        $self->{'db'}->execute(
          "INSERT INTO ibex..rcopia_erx_events (rcopia,event_date,event_code) VALUES (?,?,?)",
          $erx->{'RcopiaID'}, $event->{'EventDate'}, $event->{'EventCode'} );
        $last_event = $event;
      }
      # update rx entry for the newest event.
      if ( $last_event ) {
        my $event_code = lc $last_event->{'EventCode'};
        $erx_update{$rcopia}{'erx_status'} = exists fail_code->{$event_code}     ? 'F':
                                             exists complete_code->{$event_code} ? 'C':
                                                                                   'S';
        if ( $erx->{'Status'} eq 'sent' ) {
          $erx_update{$rcopia}{'erx_event'} = "Sent using '$erx->{'SendMethod'}' on $erx->{'SendDate'}";
        }
        $erx_update{$rcopia}{'erx_event'} .= "\n" if $erx_update{$rcopia}{'erx_event'};
        $erx_update{$rcopia}{'erx_event'} .= $self->get_event_code_description ( $event_code );
      }

      if ( $erx->{'Cancellation'} ) {
        my $sel = $erx->{'Cancellation'}->{'CancelResponse'};
        $self->{'db'}->execute(
          "INSERT INTO ibex..rcopia_erx_events (rcopia,event_date,event_code,type,reason) VALUES (?,?,?,?,?)",
          $erx->{'RcopiaID'}, $sel->{'CancelResponseDate'}, $sel->{'Status'}, 'RxCancel', "Notes : $sel->{'Notes'}"
        );
        $self->{'db'}->execute(
          'UPDATE ibex..rx SET erx_status=?, erx_event=? WHERE order_number=?',
          'X', "Cancel '$sel->{'Status'}'", $erx->{'PrescriberOrderNumber'}
        );
      }

      if ( exists $erx->{'RxChange'} ) {
        my $sel = $erx->{'RxChange'};
        if ( $sel->{'Status'} eq 'pending' ) {
          $self->{'db'}->execute(
            "INSERT INTO ibex..rcopia_erx_events (rcopia,event_date,event_code,type,reason) VALUES (?,?,?,?,?)",
            $sel->{'OriginalPrescription'}->{'RcopiaID'}, $sel->{'LastActionDate'}, $sel->{'Status'}, 'RxChange', "Notification ID: $sel->{'NotificationID'}"
          );
          $self->{'db'}->execute(
            'UPDATE ibex..rx SET erx_notification_id=? WHERE order_number=?',
            $sel->{'NotificationID'}, $sel->{'OriginalPrescription'}->{'PrescriberOrderNumber'}
          );
        }
        elsif ( $sel->{'Status'} eq 'accepted') {
          $self->{'db'}->execute(
            "INSERT INTO ibex..rcopia_erx_events (rcopia,event_date,event_code,type,reason) VALUES (?,?,?,?,?)",
            $sel->{'ChangedPrescription'}->{'RcopiaID'}, $sel->{'LastActionDate'}, $sel->{'Status'}, 'RxChange', ''
          );
        }
        elsif ( $sel->{'Status'} eq 'accepted' || $sel->{'Status'} eq 'denied' ) {
          $self->{'db'}->execute(
            "INSERT INTO ibex..rcopia_erx_events (rcopia,event_date,event_code,type,reason) VALUES (?,?,?,?,?)",
            $sel->{'ChangedPrescription'}->{'RcopiaID'}, $sel->{'LastActionDate'}, $sel->{'Status'}, 'RxChange', ''
          );
          $self->{'db'}->execute(
            'UPDATE ibex..rx SET erx_notification_id=? WHERE order_number=?',
            $sel->{'NotificationID'}, $sel->{'ChangedPrescription'}->{'PrescriberOrderNumber'}
          );
        }
      }

      if ( exists $erx->{'PDMPReportStatusList'} ) {
        for my $sel ( @{$erx->{'PDMPReportStatusList'}->{'PDMPReportStatus'}} ) {
          $self->{'db'}->execute(
            "INSERT INTO ibex..rcopia_erx_events (rcopia,event_date,event_code,type,reason) VALUES (?,?,?,?,?)",
            $erx->{'RcopiaID'}, $sel->{'ReportDateTime'}, $sel->{'Code'}, 'PDMP', $sel->{'Message'}
          );
        }
      }
    }

    # Store latest status info in the database
    # and update the package info to reflect the new status/event
    for my $erx ( @{$self->{'params'}->{'erx_list'}} ) {
      my $rcopia = $erx->{'rcopia'};
      if ( exists $erx_update{$rcopia} ) {
        $erx->{'erx_status'} = $erx_update{$rcopia}{'erx_status'} || $erx->{'erx_status'};
        $erx->{'erx_event'}  = $erx_update{$rcopia}{'erx_event'};
      }
      elsif ($erx->{'erx_status'} eq 'P' || $erx->{'erx_status'} eq 'A') {
        if ( $erx->{'erx_status'} eq 'P' ) {
          # return a status/event message in place of the 'prepare' key value.
          $erx->{'erx_event'} = 'The Prescription has not yet been submitted for e-Rx processing';
        }

        # Prepared or EPCS Auth
        # error out if it has been longer than 10 minutes
        my $check_time = IBEX::Time::subtract_minutes(10, IBEX::Time::timestamp(IBEX::Time::site_time($erx->{'site'})));
        next if $erx->{'sysdate'} > $check_time;
        $erx->{'erx_event'} = $erx->{'erx_status'} eq 'P' ? 'Resubmit for e-Rx processing' : ' Resubmit for EPCS Authentication';
        $erx->{'erx_status'} = 'T';
      }
      else {
        next;
      }

      $self->{'db'}->execute(
        'UPDATE ibex..rx SET erx_status=?,erx_event=? WHERE rcopia=?',
        $erx->{'erx_status'}, $erx->{'erx_event'}, $rcopia
      );
    }
  }

  my $ibex_time = IBEX::Time::injection_infusion_date_times($resp->{'ibex'});

  my $fill_data = _invoke_api(
    '/pcng/api/erx/fill',
    {
      'ibex'      => ( $resp->{'ibex'} || '' ),
      'startDate' => ( $ibex_time || '' ),
    },
    'POST'
  );
  if ( $fill_data->{'Status'} eq 'ok' ) {
    for my $sel ( @{ $fill_data->{'PharmacyFillEventList'}->{'PharmacyFillEvent'} } ) {
      $self->{'db'}->execute(
        "UPDATE rx SET erx_fill=? WHERE order_number=?",
        $sel->{'FillStatus'}, $sel->{'OriginalPrescription'}->{'PrescriberOrderNumber'}
      );
    }
  }

  return 1;
}

sub _invoke_api {
  my ( $api_selector, $api_data, $api_type ) = @_;

  my $url = 'http://localhost' . $api_selector;
  my $ua = LWP::UserAgent->new;

  if ( $api_type eq 'GET' ) {
    $url .= '?' . join '&', map { "$_=" . IBEX::Escape::url_escape( $api_data->{$_} ) } keys %{$api_data};
  }
  my $req = HTTP::Request->new($api_type => $url);
  $req->header('content-type' => 'application/json');
  if ( $api_type eq 'POST' ) {
    $req->content(encode_json($api_data));
  }

  my $cookies = HTTP::Cookies->new();
  my ($session_type, $cookie_data) = IBEX::AUTH::cookietype();
  $req->header('Cookie' => IBEX::AUTH::get_cookie_name() . '=' . $session_type . $cookie_data);
  # $cookies->set_cookie(0, IBEX::AUTH::get_cookie_name(), $session_type . $cookie_data, '/');
  # $ua->cookie_jar($cookies);

  my $response = $ua->request($req);

  if ($response->is_success) {
    return decode_json($response->decoded_content);
  }

  require Data::Dumper;
  die "Ibex 'pcng' error: " . $response->status_line() . "\n" . Data::Dumper::Dumper($response);
}
1;
