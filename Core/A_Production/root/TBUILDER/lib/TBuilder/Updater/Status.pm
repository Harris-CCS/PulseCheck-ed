use strict;

# Package: TBuilder::Updater::Status
#
# Purpose: Object to store progress for ajax actions.
#
# Methods: new
#          init
#          actions
#          delete_response
#          delete_progress
#          errors
#          finished
#          get_json
#          get_file_name
#          get_progress
#          get_response
#          notification
#          notify
#          conflicts
#          default
#          pid
#          respond
#          cancel
#          load_progress
#          load_response
#          load_data
#          return_file
#          log_file
#          log_handle
#          log_message
#          save_progress
#          save_response
#          site
#          finish
#          _save_data
#          _get_data


package TBuilder::Updater::Status;
use TBuilder::Updater::Result;
use TBuilder::Utils::Config;
use JSON;

use constant {
    # file reads
    RETRY => 10,
};

use constant FIELDS => {
  'progress' => {
    'actions'      => [],
    'errors'       => [],
    'return_file'  => '',
    'notification' => '',
    'finished'     => '',
  },
  'response' => {
    'cancel'       => '',
    'notification' => '',
    'default'      => TBuilder::Updater::Result::SKIP(),
  },
};

# Method:  new
# Purpose: Create a new TBuilder::Updater::Status
# Params:  0: site number
#          1: ajax pid
#          2: array ref of actions (optional)
#             format for each row is {'key' => 'Display text'}
# Returns: self
sub new {
  my $class   = shift;
  my $site    = shift;
  my $pid     = shift;
  my $actions = shift;

  die "Site id and ajax pid are required.\n" if (!$site || !$pid);
  my $self = bless {}, $class;
  $self->site($site);
  $self->pid($pid);
  $self->init();
  $self->actions( $actions ) if $actions;
  return $self;
}

# Method:  init
# Purpose: Initialize internal parameters
# Params:  0: type ('progress', 'response', or none defaults to both)
# Returns: none
sub init {
  my $self = shift;
  my $type = shift;

  my $fields = {};
  if (!$type || $type eq 'progress') {
    $fields->{'data'} = {};
    @{$fields}{keys %{FIELDS()->{'progress'}}} = values %{FIELDS()->{'progress'}};
  }
  if (!$type || $type eq 'response') {
    @{$fields}{keys %{FIELDS()->{'response'}}} = values %{FIELDS()->{'response'}};
  }
  foreach my $field (keys %{$fields}) {
    my $default = $fields->{$field};
    $self->{$field} = ref $default eq ref {} ? {} : ref $default eq ref [] ? [] : $default;
  }
  return;
}

# Method:  actions
# Purpose: Add actions to Status object
# Params:  0: array or arrayref of actions (optional)
#             format for each row is {'key' => 'Display text'}
# Returns: arrayref of actions
sub actions {
  my $self = shift;
  my @actions = ref $_[0] eq ref [] ? @{$_[0]} : @_;

  foreach my $item (@actions) {
    my ($action, $text) = %{$item};
    my $data = {
      'action'  => $action,
      'text'    => $text,
      'percent' => 0,
    };
    $self->{'data'}->{$action} = $data;
    push @{$self->{'actions'}}, $data;
  }
  return $self->{'actions'};
}

# Method:  delete_response
# Purpose: Deletes the associated response file
# Params:  none
# Returns: none
sub delete_response {
  my $self = shift;
  unlink $self->get_file_name('response');
  return;
}

# Method:  delete_progress
# Purpose: Deletes the associated progress file
# Params:  none
# Returns: none
sub delete_progress {
  my $self = shift;
  unlink $self->get_file_name('progress');
  return;
}

# Method:  errors
# Purpose: Add and get errors
# Params:  0: array or arrayref of errors (optional)
# Returns: arrayref of errors
sub errors {
  my $self = shift;
  my @errors = ref $_[0] eq ref [] ? @{$_[0]} : @_;

  if (@errors) {
    push @{$self->{'errors'}}, @errors;
    foreach my $error (@errors) {
      $self->log_message($error, -2);
    }
  }

  return $self->{'errors'};
}

# Method:  finished
# Purpose: Set and get flag to indicate finished
# Params:  0: flag for finished (optional)
# Returns: flag for finished
sub finished {
  my $self = shift;
  my $finished = shift;

  if (defined $finished) {
    $self->{'finished'} = $finished;
  }
  return $self->{'finished'};
}

# Method:  get_json
# Purpose: Get json string for progress or response
# Params:  0: type (progress or response)
# Returns: json string
sub get_json {
  my $self = shift;
  my $type = shift;

  my $data = {};
  foreach my $field (keys %{FIELDS()->{$type}}) {
    $data->{$field} = $self->$field();
  }
  return to_json($data, {'convert_blessed'=>1,'pretty'=>1});
}

# Method:  get_file_name
# Purpose: Get file name for progress or response
# Params:  0: type (progress or response)
sub get_file_name {
  my $self = shift;
  my $type = shift;

  my $cfg = TBuilder::Utils::Config->new( $self->site() );
  return $cfg->get_config('exp_dir').ucfirst($type).'_'.$self->pid().'.json';
}

# Method:  get_progress
# Purpose: Retrieve data from stored progress file
# Params:  0: delete files if finished
# Returns: hashref of progress data
sub get_progress {
  my $self = shift;
  my $delete = shift;

  my $data = $self->_get_data('progress');
  if ( $delete && $self->finished() ) {
    $self->delete_progress();
    $self->delete_response();
  }
  return $data || {};
}

# Method:  get_response
# Purpose: Retrieve data from stored response file
# Params:  none
# Returns: hashref of response data
sub get_response {
  my $self = shift;

  return $self->_get_data('response') || {};
}

# Method:  notification
# Purpose: Set and get notification
# Params:  0: notification (optional)
# Returns: notification
sub notification {
  my $self = shift;
  my $conflict = shift;

  if (defined $conflict) {
    if ($conflict && ref $conflict ne 'TBuilder::Updater::Result') {
      $conflict = TBuilder::Updater::Result->new($conflict);
    }
    $self->{'notification'} = $conflict;
  }
  return $self->{'notification'};
}

# Method:  notify
# Purpose: Send notification and retrieve response
# Params:  0: notification
# Returns: notification
sub notify {
  my $self = shift;
  my $conflict = shift;

  $conflict = $self->notification($conflict);
  $conflict->response($self->default());

  while ($conflict->response() == TBuilder::Updater::Result::WAIT()) {
    $self->save_progress();
    sleep(1);
    $self->load_response();
    $conflict = $self->notification();
  }

  $self->notification('');
  $self->conflicts($conflict);
  $self->save_progress();
  if ($conflict->response() == TBuilder::Updater::Result::STOP()) {
    $self->finish(1);
  }
  return $conflict;
}

# Method:  conflicts
# Purpose: Set and get conflicts
# Params:  0: array or arrayref of conflicts
# Returns: arryref of conflicts
sub conflicts {
  my $self = shift;
  my @conflicts = ref $_[0] eq ref [] ? @{$_[0]} : @_;

  foreach my $conflict (@conflicts) {
    push @{$self->{'conflicts'}}, $conflict;
  }
  return $self->{'conflicts'};
}

# Method:  default
# Purpose: Set and get default response for notifications
# Params:  0: default response (optional)
# Returns: default response
sub default {
  my $self = shift;
  my $default = shift;

  if (defined $default) {
    $self->{'default'} = $default;
  }
  return $self->{'default'};
}

# Method:  pid
# Purpose: Set and get ajax pid
# Params:  0: ajax pid (optional)
# Returns: ajax pid
sub pid {
  my $self = shift;
  my $pid = shift;

  if ($pid) {
    $self->{'pid'} = $pid;
  }
  return $self->{'pid'};
}

# Method:  respond
# Purpose: Send response to notification
# Params:  0: response
# Returns: none
sub respond {
  my $self = shift;
  my $response = shift;

  if (my $conflict = $self->notification()) {
    if ($response == TBuilder::Updater::Result::SKIP_ALL()) {
      $response = $self->default(TBuilder::Updater::Result::SKIP());
    }
    $conflict->response($response);
  }
  return;
}

# Method:  cancel
# Purpose: Set and get cancel flag
# Params:  0: flag to cancel (optional)
# Returns: flag to cancel
sub cancel {
  my $self = shift;
  my $cancel = shift;

  if (defined $cancel) {
    $self->{'cancel'} = $cancel;
  }
  return $self->{'cancel'};
}

# Method:  load_progress
# Purpose: Load data from progress file
# Params:  none
# Returns: none
sub load_progress {
  my $self = shift;
  $self->load_data('progress');
  return;
}

# Method:  load_response
# Purpose: Load data from response file
# Params:  none
# Returns: none
sub load_response {
  my $self = shift;
  $self->load_data('response');
  return;
}

# Method:  load_data
# Purpose: Loads the saved data into self
# Params:  0: type (progress or response)
# Returns: none
sub load_data {
  my $self = shift;
  my $type = shift;

  $self->init($type);
  my $data = $self->_get_data($type);
  foreach my $field (keys %{FIELDS()->{$type}}) {
    if (exists $data->{$field}) {
      $self->$field($data->{$field});
    }
  }
  return;
}

# Method:  return_file
# Purpose: Set and get file to return
# Params:  0: file name (optional)
# Returns: file name
sub return_file {
  my $self = shift;
  my $file = shift;

  if (defined $file) {
    $self->{'return_file'} = $file;
  }
  return $self->{'return_file'};
}

# Method:  log_file
# Purpose: Set and get file for logging
# Params:  none
# Returns: file name
sub log_file {
  my $self = shift;
  return 'Log_'.$self->pid().'.log';
}

# Method:  log_handle
# Purpose: Set and get file handle for logging
# Params:  none
# Returns: file handle
sub log_handle {
  my $self = shift;

  if (!$self->{'log_handle'}) {
    my $cfg = TBuilder::Utils::Config->new( $self->site() );
    if (open my $log, '>', $cfg->get_config('exp_dir').$self->log_file()) {
      $self->{'log_handle'} = $log;
    }
  }
  return $self->{'log_handle'};
}

# Method:  log_message
# Purpose: Store log message
# Params:  0: message
#          1: level (number of bullets to prepend)
#             positive numbers prepend '-'
#             negitive numbers prepend '*'
# Returns: return
sub log_message {
  my $self = shift;
  my $message = shift;
  my $level = shift;

  if ($message) {
    my $log_handle = $self->log_handle();
    if ($level) {
      my $char = $level > 0 ? '-' : '*';
      my $prefix = $level == 1 ? "\n" : '';
      $prefix .= $char x abs($level);
      $message = $prefix.' '.$message;
    }
    print $log_handle $message."\n";
  }
  return;
}

# Method:  save_progress
# Purpose: Updates progress and saves the current progress to a progress file.
#          Calls die if cancel was called.
# Params:  0: Action key (optional)
#          1: Percent finished (optional)
# Returns: none
sub save_progress {
  my $self    = shift;
  my $action  = shift;
  my $percent = shift;

  if (my $response = $self->get_response()) {
    if ($response->{'cancel'}) {
      $self->finish(1);
      return;
    }
  }

  if ($percent) {
    $self->{'data'}->{$action}->{'percent'} = int( $percent * 100 );
  }

  $self->_save_data('progress');
  return;
}

# Method:  save_response
# Purpose: Creates a response file
# Params:  0: flag to cancel (optional)
# Returns: none
sub save_response {
  my $self = shift;
  my $cancel = shift;

  if ($cancel) {
    $self->cancel($cancel);
  }

  $self->_save_data('response');
  return;
}

# Method:  site
# Purpose: Set and get site number
# Params:  0: site number (optional)
# Returns: site number
sub site {
  my $self = shift;
  my $site = shift;

  if ($site) {
    $self->{'site'} = $site;
  }
  return $self->{'site'};
}

# Method:  finish
# Purpose: Close off files
# Params:  0: end, die if true (optional)
# Returns: none
sub finish {
  my $self = shift;
  my $end = shift;

  $self->finished(1);
  if (my $log_handle = $self->{'log_handle'}) {
    close $log_handle;
  }

  $self->delete_response();
  $self->save_progress();

  die 'Cancel called.' if $end;
  return;
}

# Method:  _save_data
# Purpose: Store data to file as json
# Params:  0: type (progress or response)
# Returns: file name
sub _save_data {
  my $self = shift;
  my $type = shift;

  my $file_name = $self->get_file_name($type);
  open my $file, '>', $file_name || die "Could not open file: $file_name\n";
  print $file $self->get_json($type);
  close $file;

  return $file_name;
}

# Method:  _get_data
# Purpose: Retrieve data from file
# Params:  0: type (progress or response)
# Returns: hashref of data
sub _get_data {
  my $self = shift;
  my $type = shift;

  my $data;
  my $file_name = $self->get_file_name($type);
  for (1..RETRY()) {
    next if !-e $file_name;
    if (open my $file, '<', $file_name) {
      my $json = join '', <$file>;
      close $file;
      if (eval {$data = from_json($json);}) {
        last;
      }
    }
  }
  return $data;
}

1;
