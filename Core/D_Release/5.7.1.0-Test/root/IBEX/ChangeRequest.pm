use strict;

## Package: IBEX::ChangeRequest
##
## Purpose: Create and update change requests
##
## Methods: new
##          respond
##
## Tests: IBEX_ChangeRequest.t

package IBEX::ChangeRequest;

use IBEX::Mail::Internal;
use IBEX::Utils;
use IBEX::Escape;

use constant {
  OPEN     => 'O',
  CANCELED => 'I',
  CLOSED   => 'C'
};

use constant STATUS_DESCRIPTIONS => {
  OPEN()     => 'Open',
  CANCELED() => 'Canceled',
  CLOSED()   => 'Closed'
};

## Method: new
##
## Purpose: Create a new IBEX::ChangeRequest object
##
## Parameters: 0 - an IBEX::DB object
##             1 - root directory
##             2 - undef or mail root path for sending PulseMail
##             3 - a hash reference with the following entries:
##                 id                  - the id of a change request to load
##                   OR
##                 ibex                - patient's ibex number
##                 site                - site number
##                 request_description - description of request
##                 entered_by          - num of user who entered request
##                 documenter          - num of user who entered documentation to be changed
##                 requester           - source of the request
##
## Returns: a new IBEX::ChangeRequest object
sub new {
  my $class = shift;
  my $db  = shift;
  my $root = shift;
  my $mail_root = shift;
  my $request = shift;

  my $self = bless {}, $class;
  $self->{'db'} = $db;
  $self->{'root'} = $root;
  $self->{'mail_root'} = $mail_root;
  if (exists $request->{'id'}) {
    # load existing change request
    my $sql = "SELECT * FROM change_requests WHERE id = ?";
    my $row = $db->select_row($sql, $request->{'id'});
    if ($row->{'id'}) {
      foreach my $key (keys %{$row}) {
        $self->{$key} = $row->{$key};
      }
    }
  }
  else {
    # create new change request
    my $sql = "INSERT into change_requests
                 (ibex, site, request_status, request_description, entered_by, documenter, requester)
               VALUES
                 (?, ?, ?, ?, ?, ?, ?)";
    my $insert_result = $db->execute($sql,
      $request->{'ibex'},
      $request->{'site'},
      OPEN(),
      $request->{'request_description'},
      $request->{'entered_by'},
      $request->{'documenter'},
      $request->{'requester'},
    );
    if ($insert_result) {
      $sql = "SELECT \@\@IDENTITY AS change_request_id";
      my $row = $db->select_row($sql);
      $self->{'id'} = $row->{'change_request_id'};
      foreach my $key (keys %{$request}) {
        $self->{$key} = $request->{$key};
      }
      $self->{'request_status'} = OPEN();
      if ($mail_root) {
        my $pulsemail = IBEX::Mail::Internal->new({
          'db' => $db,
          'site' => $request->{'site'},
          'mailroot' => $mail_root
        });
        my $chart_url = "ibex70.mpex?f=d&p=$request->{'ibex'}";
        my $report_url = "rep84.ibx?adfrom_val=$request->{'ibex'}&adthru_val=$request->{'ibex'}&person=$request->{'documenter'}";
        my $report_ack_url = "ibex57.ibx?ack=\$\$MAILID\$\$&ackbut=1&redirect="
          .IBEX::Escape::url_escape($report_url);
        my $message = <<"EOF";
A change request has been made by $request->{'requester'}:

$request->{'request_description'}

The chart can be viewed <a href="$chart_url">here</a>
View <a href="$report_url">Change Request Report</a>
View <a href="$report_ack_url">report and acknowledge this message</a>
EOF
        my $mail_result = $pulsemail->send_message({
          'to' => $request->{'documenter'},
          'subject' => 'Change Request',
          'message' => $message,
          'from' => $request->{'entered_by'}
        });
        unless ($mail_result) {
          $self->{'error'} = $pulsemail->geterrors();
        }
      }
    }
    else {
      IBEX::Utils::dtfl($sql, "Unable to insert change request", $root, $request->{'site'});
      $self->{'error'} = "Unable to insert change request";
    }
  }
  return $self;
}

## Method: respond
##
## Purpose: Update the change request response fields
##
## Parameters: 0 - a hash reference with the following entries:
##                 response       - text response
##                 response_by    - num of user who responded
##                 request_status - updated status of request
##                 notify_users   - array ref containing user nums to notify of response
##
## Returns: true if response fields are successfully updated
sub respond {
  my $self = shift;
  my $response = shift;

  my $sql = <<"END";
UPDATE
  change_requests
SET
  response = ?,
  request_status = ?,
  response_datetime = GETDATE(),
  response_by = ?
WHERE
  id = ?
END
  my @sql_params = (
    $response->{'response'},
    $response->{'request_status'}, 
    $response->{'response_by'},
    $self->{'id'}
  );
  if ($self->{'db'}->execute($sql, @sql_params)) {
    @{$self}{'response', 'request_status', 'response_by'} = @{$response}{'response', 'request_status', 'response_by'};
    if ($self->{'mail_root'} && exists $response->{'notify_users'}) {
      foreach my $notify_user (@{$response->{'notify_users'}}) {
        my $chart_url = "ibex70.mpex?f=d&p=$self->{'ibex'}";
        my $report_url = "rep84.ibx?adfrom_val=$self->{'ibex'}&adthru_val=$self->{'ibex'}&person=$notify_user";
        my $report_ack_url = "ibex57.ibx?ack=\$\$MAILID\$\$&ackbut=1&redirect="
          .IBEX::Escape::url_escape($report_url);
        my $responder_name = $self->_get_doctor_name($self->{'response_by'});
        my $status_description = IBEX::ChangeRequest::STATUS_DESCRIPTIONS()->{$self->{'request_status'}};
        my $message = <<"END";
A change request has been updated by $responder_name:

Status: $status_description
$self->{'response'}

The chart can be viewed <a href="$chart_url">here</a>
View <a href="$report_url">Change Request Report</a>
View <a href="$report_ack_url">report and acknowledge this message</a>
END
        my $pulsemail = IBEX::Mail::Internal->new({
          'db' => $self->{'db'},
          'site' => $self->{'site'},
          'mailroot' => $self->{'mail_root'}
        });
        my $mail_result = $pulsemail->send_message({
          'to' => $notify_user,
          'subject' => 'Change Request Update',
          'message' => $message,
          'from' => $self->{'response_by'}
        });
        unless ($mail_result) {
          $self->{'error'} = $pulsemail->geterrors();
        }
      }
    }
  }
  else {
    IBEX::Utils::dtfl($sql, "Unable to update change request", $self->{'root'}, $self->{'site'});
    $self->{'error'} = "Unable to update change request";
    return undef;
  }
  return 1;
}

sub _get_doctor_name {
  my $self = shift;
  my $drs_num = shift;

  return $self->{'db'}->select_row('SELECT first + \' \' + last AS docname FROM drs WHERE num=?',$drs_num)->{'docname'};
}

1;