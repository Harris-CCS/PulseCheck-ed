use strict;

## Package: IBEX::Problem::Episode
##
## Purpose: Get/set information about a specific episode (or history of an episode) of
##          a patient problem
##
## Methods: new
##          action
##          action_date
##          ccd_count
##          clone
##          comment
##          confirm_status
##          delete
##          external_id
##          find_default_status_info
##          get_entered_by
##          get_id
##          get_problem_code
##          get_problem_code_system
##          get_problem_display
##          get_problem_name
##          get_snomed_code
##          has_error
##          has_history
##          ibex
##          internal_status
##          is_confirmed
##          is_deleted
##          is_edited
##          is_non_problem
##          load_history
##          modify_date
##          modify_user
##          onset_date
##          patient
##          resolution_date
##          revert_changes
##          save
##          site
##          status_code
##          status_code_system
##          status_display
##          transfer_history
##          _action_chart_display
##          _chart_file
##          _confirm_status_chart_display
##          _date_display
##          _db
##          _get_site_license
##          _get_episode_xml_entry
##          _init
##          _is_dirty_property
##          _load_episode_by_id
##          _property_value
##          _trim_date
##          _write_chart_entry
##
## Tests: IBEX_Problem_Episode.t
package IBEX::Problem::Episode;
use IBEX::Time;
use IBEX::Escape;
use IBEX::EMR;
use IBEX::EMR::Line;

use constant {
  DATABASE => 'db',
  SYSTEM_USER => 0,

  ## the properties match up to columns in the database
  PROPERTIES => [qw(
    action
    action_date
    ccd_count
    comment
    confirm_status
    entered_by
    episode_id
    external_id
    ibex
    internal_status
    modify_date
    modify_user
    onset_date
    problem_code
    problem_code_system
    problem_display
    problem_name
    resolution_date
    status_code
    status_code_system
    status_display
    snomed_code
  )],

  NON_DB_PROPERTIES => [qw(
    problem_code_system_oid
    status_code_system_oid
  )],

  PROPERTY_DISPLAY => {
    'comment'         => 'Notes',
    'entered_by'      => 'Entered By',
    'onset_date'      => 'Date Diagnosed',
    'resolution_date' => 'Date Resolved',
    'problem_code'    => 'Code',
    'status_display'  => 'Status',
    'action'          => '', ##display the changes to the action, but don't give it a label
    'confirm_status'  => '', ##append Confirmed/Unconfirmed to represent change
  },

  PROPERTY_VALUE_CLEANUP => {
    'onset_date'      => \&_date_display,
    'resolution_date' => \&_date_display,
    'action'          => \&_action_chart_display,
    'comment'         => \&IBEX::Escape::chart_escape,
    'status_display'  => \&IBEX::Escape::chart_escape,
    'problem_name'    => \&IBEX::Escape::chart_escape,
    'problem_display' => \&IBEX::Escape::chart_escape,
    'confirm_status'  => \&_confirm_status_chart_display,
  },

  DATE_PROPERTIES => {
    'onset_date' => 1,
    'resolution_date' => 1,
  },

  # Internal status constants
  STATUS_INACTIVE    => 'I',
  STATUS_ACTIVE      => 'A',
  STATUS_NO_PROBLEMS => 'N',
  STATUS_EXTERNAL    => 'E', ## from an external system (interfaces)

  # Confirm/unconfirm
  CONFIRMED => 'C',
  UNCONFIRMED => 'U',

  # Actions
  ADDED   => 'A',
  DELETED => 'D',
  EDITED  => 'E',

  ## episode columns
  EPISODE_COLUMNS => [
    'problem_display', 'status_code', 'status_display',
    'status_code_system', 'onset_date', 'resolution_date',
    'entered_by', 'comment', 'modify_date', 'external_id',
    'snomed_code'
  ],

  ## problem columns
  PROBLEM_COLUMNS => [
    'problem_code', 'problem_code_system', 'problem_name',
  ],

  # Outbound queue filename formats
  QUEUE_FORMAT_ADDED   => 'PC1_%s',
  QUEUE_FORMAT_EDITED => 'PC2_%s',
  QUEUE_FORMAT_DELETED => 'PC3_%s',
};

use constant ACTION_DISPLAYS  => {
  ADDED()   => 'Added',
  DELETED() => 'Deleted',
  EDITED()  => 'Edited',
};

use constant CONFIRM_DISPLAYS => {
  CONFIRMED()   => 'Confirmed',
  UNCONFIRMED() => 'Unconfirmed',
};

## Method: new
##
## Purpose: Create a new IBEX::Episode object
##
## Parameters: 0 - a hash reference with the following entries:
##                 action              - the action perfomed on the episode
##                 action_date         - the date the action took place
##                 ccd_count           - the count of ccd's for the episode
##                 comment             - a comment on the episode
##                 confirm_status      - the status of the confirmation
##                 db                  - an IBEX::DB object
##                 entered_by          - the person who entered the episode
##                 episode_id          - the id of the episode (loads the episode with that id)
##                 external_id         - the external id of the episode
##                 ibex                - the ibex number of the patient
##                 internal_status     - the internal status of the episode
##                 modify_date         - the date the episode was modified
##                 modify_user         - the user who modified the episode
##                 onset_date          - the onset date (or diagnosis date) of the episode
##                 problem_code        - the structured problem code
##                 problem_code_system - the system used for the structured problem code
##                 problem_display     - the wording used to display the name of the problem
##                 problem_name        - the official name of the problem
##                 resolution_date     - the episode's resolution date
##                 status_code         - the code of the episode's status
##                 status_code_system  - the code system of the episode's status
##                 status_display      - the wording for the episode's status
##
## Returns: a new IBEX::Problem::Episode object
##
## Notes: With exception to db, the parameters should match the ibex..problem_episode table.
##        If only an episode_id (or episode_id and ibex number) is passed in, it will load that
##          episode
##        The "required" fields aren't enforced by the package.  This could lead to unpleasant
##          side-effects, such as requiring everything that uses the package to use SQL transactions
##          or have data half-entered.  It was decided it would be better to just have the problem
##          fail to insert than to prevent everything else from inserting.
sub new {
  my $class = shift;
  my $data  = shift;

  my $self = bless {}, $class;

  $self->_db( $data->{ DATABASE() } );

  ## If we got an episode_id, but no name, we need to load the episode from the id
  ## and then make sure we use the proper ibex number.
  if (exists $data->{'episode_id'} && !exists $data->{'problem_name'}) {
    $self->_load_episode_by_id( $data->{'episode_id'} );
    if (exists $data->{'ibex'}) {
      $self->ibex($data->{'ibex'});
    }
  }
  ## If we have an episode id and the problem name, figure we have all the data we need,
  ## so don't mark anything as dirty.
  elsif (exists $data->{'episode_id'} && exists $data->{'problem_name'}) {
    $self->_init($data, 1);
  }
  else {
    $self->_init($data);
  }

  return $self;
}

## Method: action
##
## Purpose: get/set the action for the episode
##
## Parameters: 0 - the new action
##
## Returns: the episode's action
sub action {
  my $self    = shift;
  my $action = shift;

  return $self->_property_value( 'action', $action );
}

## Method: action_date
##
## Purpose: Get/set the action date the episode (as noted in the interface message)
##
## Parameters: 0 (optional) - the last action date (in YYYYMMDDHHMMSS format)
##
## Returns: The last action date
##
## Note: Non-interfaces shouldn't really be setting this
sub action_date {
  my $self        = shift;
  my $action_date = shift;

  ## Convert the timestamp to a sql timestamp
  ## Be careful not to set the timestamp to the current time if
  ##   $action_date is passed in as ''
  my $sql_action_date;
  if (defined $action_date && $action_date =~ /\S/) {
    $sql_action_date = IBEX::Time::sql_datetime($action_date);
  }

  my $stored_date = $self->_property_value('action_date', $sql_action_date);

  ## Return a timestamp in ibex number format
  return $stored_date =~ /\S/ ? IBEX::Time::sql_datetime_to_timestamp($stored_date) : $stored_date;
}

## Method: ccd_count
##
## Purpose: get/set the ccd_count for the episode
##
## Parameters: 0 - the new ccd_count
##
## Returns: the episode's ccd_count
sub ccd_count {
  my $self      = shift;
  my $ccd_count = shift;

  return $self->_property_value( 'ccd_count', $ccd_count );
}

# Method:  clone
# Purpose: Create a copy of the current episode
# Params:  0: user number (optional, defaults to SYSTEM_USER)
# Returns: new Episode object
sub clone {
  my $self = shift;
  my $user = shift || SYSTEM_USER();

  my $data = {'modify_user'=>$user};
  foreach my $field (@{PROPERTIES()}) {
    next if $field eq 'episode_id' || $field eq 'external_id' || $field eq 'modify_user' || $field eq 'modify_date';
    $data->{$field} = $self->_property_value($field);
  }
  my $new_episode = __PACKAGE__->new($data);
  $new_episode->save();
  return $new_episode;
}

## Method: comment
##
## Purpose: get/set the comment for the episode
##
## Parameters: 0 - the new comment
##
## Returns: the episode's comment
sub comment {
  my $self    = shift;
  my $comment = shift;

  return $self->_property_value( 'comment', $comment );
}

## Method: confirm_status
##
## Purpose: get/set the confirm_status for the episode
##
## Parameters: 0 - the new confirm_status
##
## Returns: the episode's confirm_status
sub confirm_status {
  my $self           = shift;
  my $confirm_status = shift;

  ## if we're confirming the episode, we want to mark it as active, because we don't care where it came from
  if ($confirm_status eq CONFIRMED) {
    $self->_property_value('internal_status', STATUS_ACTIVE);
  }

  return $self->_property_value( 'confirm_status', $confirm_status );
}

## Method: delete
##
## Purpose: delete an episode
##
## Parameters: 0: user number (optional, defaults to SYSTEM_USER)
##
## Returns: a boolean indicating whether episode was deleted
sub delete {
  my $self = shift;
  my $user = shift || SYSTEM_USER();

  ## mark the action as a delete and use the current time for the delete
  $self->action(DELETED);
  $self->internal_status(STATUS_INACTIVE);
  $self->modify_user($user);
  unless ($self->save() &&
          $self->_db->execute('delete from problem_episode where episode_id = ?', $self->get_id) &&
          $self->_db->execute('update problem_episode_history set internal_status = ? where ibex = ? and episode_id = ?', STATUS_INACTIVE, $self->ibex, $self->get_id) ) {
    require IBEX::Utils;
    IBEX::Utils::dtfl('Could not delete episode ' . $self->get_id, $self->_db->error->text, undef, $self->site() );
    $self->{'has_error'} = 1;
    return;
  }

  return 1;
}

## Method: external_id
##
## Purpose: get/set the external id for the episode
##
## Parameters: 0 - the new external id
##
## Returns: the episode's external id
sub external_id {
  my $self    = shift;
  my $external_id = shift;

  return $self->_property_value('external_id', $external_id);
}

## Method: find_default_status_info
##
## Purpose: Find the name and code for the default status for a new problem episode
##
## Parameters: 0 - $self or an IBEX::DB handle
##             1 - the code share site for problem list
##
## Returns: A hash with the id and name of the default status
sub find_default_status_info {
  my $db;
  ## Check $_[0] so we know how to set $db correctly
  if ( ref $_[0] eq __PACKAGE__ ) {
    my $self = shift;
    $db = $self->_db;
  }
  else {
    $db = shift;
  }
  my $pl_cs = shift;

  my $default_status_info = $db->select_row( 'select name, id from idx where type = ? and site = ? and status = ?', 'PL', $pl_cs, 'D' );

  return $default_status_info;
}

## Method: get_entered_by
##
## Purpose: get the person who entered the episode
##
## Parameters: none
##
## Returns: the person who entered the episode
sub get_entered_by {
  my $self = shift;

  return $self->_property_value('entered_by');
}

## Method: get_id
##
## Purpose: get the id of the episode
##
## Parameters: none
##
## Returns: the episode's id
sub get_id {
  my $self = shift;

  return $self->_property_value('episode_id');
}

## Method: get_problem_code
##
## Purpose: Get the problem code for the episode
##
## Parameters: None
##
## Returns: The structured problem code of the episode
sub get_problem_code {
  my $self = shift;
  my $problem_code = $self->_property_value('problem_code');
  $problem_code =~ s/\s+$//;
  return $problem_code;
}

## Method: get_problem_code_system
##
## Purpose: Get the system for the structured problem code
##
## Parameters: None
##
## Returns: The system of the problem code (matches ibex..code_system entry)
sub get_problem_code_system {
  my $self = shift;

  my $code_system = $self->_property_value('problem_code_system');

  if (!$code_system && (my $oid = $self->_property_value('problem_code_system_oid'))) {
    require IBEX::CodeSystem::Searcher;
    $code_system = $self->_property_value('problem_code_system', IBEX::CodeSystem::Searcher::find_by_oid($oid)->get_id);
  }

  return $code_system;
}

## Method: get_problem_display
##
## Purpose: Get the display value for the problem
##
## Parameters: None
##
## Returns: The problem's "pretty" display
sub get_problem_display {
  my $self = shift;

  return $self->_property_value('problem_display');
}

## Method: get_problem_name
##
## Purpose: Get the official name of the problem
##
## Parameters: None
##
## Returns: The problem's official name
sub get_problem_name {
  my $self = shift;

  return $self->_property_value('problem_name');
}

## Method: get_snomed_code
##
## Purpose: Get the snomed code for the problem
##
## Parameters: None
##
## Returns: The problem's snomed code
sub get_snomed_code {
  my $self = shift;

  my $snomed_code = $self->_property_value( 'snomed_code');
  if (!$snomed_code && (my $code_system = $self->get_problem_code_system())) {
    require IBEX::CodeSystem;
    my $snomed_code_system = IBEX::CodeSystem->new(IBEX::CodeSystem::SNOMED());
    if ($code_system eq $snomed_code_system->get_oid()) {
      $snomed_code = $self->get_problem_code();
    }
  }
 	return $snomed_code;
}

## Method: has_error
##
## Purpose: Find out if there was an error in the object
##
## Parameters: None
##
## Returns: A boolean indicating if there was an error or not
sub has_error {
  my $self = shift;
  return $self->{'has_error'};
}

# Method:  has_history
# Purpose: check if the episode has history from a previous visit
# Params:  none
# Returns: true if history exists
sub has_history {
  my $self = shift;
  my $check_history = 'SELECT count(episode_id) AS found FROM problem_episode_history WHERE episode_id=? AND ibex<?';
  return $self->_db->select_row($check_history, $self->get_id(), $self->ibex())->{'found'};
}

## Method: ibex
##
## Purpose: get/set the ibex number of the patient for the episode entry
##
## Parameters: 0 (optional) - the patient's ibex number
##
## Returns: the patient's ibex number
sub ibex {
  my $self = shift;
  my $ibex = shift;

  return $self->_property_value( 'ibex', $ibex );
}

## Method: internal_status
##
## Purpose: Get/set the internal_status
##
## Parameters: 0 (optional) - the internal status
##
## Returns: The internal status
sub internal_status {
  my $self            = shift;
  my $internal_status = shift;

  return $self->_property_value( 'internal_status', $internal_status );
}

# Method:  is_deleted
# Purpose: check if the episode is confirmed
# Params:  none
# Returns: true if confirmed
sub is_confirmed {
  my $self = shift;
  return $self->confirm_status eq CONFIRMED();
}

# Method:  is_deleted
# Purpose: check if the episode is deleted
# Params:  none
# Returns: true if deleted
sub is_deleted {
  my $self = shift;
  return $self->internal_status() eq STATUS_INACTIVE();
}

# Method:  is_edited
# Purpose: check if the episode has been edited in the current visit by a non-system user
# Params:  none
# Returns: true if edited
sub is_edited {
  my $self = shift;

  # the last update was on this visit
  my $check_current = 'SELECT count(episode_id) AS found FROM problem_episode WHERE episode_id=? AND ibex=? AND modify_user!=?';
  return if !$self->_db->select_row($check_current, $self->get_id(), $self->ibex(), SYSTEM_USER())->{'found'};

  # and existed before this visit
  my $check_history = 'SELECT count(episode_id) AS found FROM problem_episode_history WHERE episode_id=? AND ibex!=?';
  return $self->_db->select_row($check_history, $self->get_id(), $self->ibex())->{'found'};
}

# Method:  is_non_problem
# Purpose: check if the episode is a "non problem"
# Params:  none
# Returns: true if non problem
sub is_non_problem {
  my $self = shift;
  return $self->internal_status() eq STATUS_NO_PROBLEMS();
}

## Method: load_history
##
## Purpose: Load the audit history of the episode
##
## Parameters: None
##
## Returns: An array (or array ref) of IBEX::Problem::Episode objects representing the
##            current episode's history
sub load_history {
  my $self = shift;

  my $id   = $self->get_id;
  my $db   = $self->_db;
  my $ibex = $self->ibex;

  my @history;
  my $sql = 'select * from problem_episode_history where episode_id = ? and ibex <= ? order by modify_date desc';
  while ( my $res = $db->select_rows( $sql, $id, $ibex ) ) {
    ## the history entries are basically episodes, so we'll create episode objects to use
    push @history, __PACKAGE__->new($res);
  }
  return wantarray ? @history : \@history;
}

## Method: modify_date
##
## Purpose: Get/set the date the episode was last modified
##
## Parameters: 0 (optional) - the last modification date (in YYYYMMDDHHMMSS format)
##
## Returns: The last modification date
sub modify_date {
  my $self        = shift;
  my $modify_date = shift;

  ## Convert the timestamp to a sql timestamp
  my $sql_modify_date;
  if (defined $modify_date) {
    $sql_modify_date = IBEX::Time::sql_datetime($modify_date);
  }

  ## Return a timestamp in ibex number format
  return IBEX::Time::sql_datetime_to_timestamp($self->_property_value('modify_date', $sql_modify_date));
}

## Method: modify_user
##
## Purpose: Get/set the user who last modified the episode
##
## Parameters: 0 (optional) - the last modification user
##
## Returns: The last modification user
sub modify_user {
  my $self = shift;
  my $user = shift;

  return $self->_property_value( 'modify_user', $user );
}

## Method: onset_date
##
## Purpose: Get/set the onset (or diagnosis) date of the episode
##
## Parameters: 0 (optional) - the onset date for the episode
##
## Returns: The episode's onset (or diagnosis) date
sub onset_date {
  my $self = shift;
  my $date = shift;

  return $self->_property_value( 'onset_date', $date );
}

## Method: patient
##
## Purpose: Get a patient object
##
## Parameters: None
##
## Returns: A patient object based off the ibex number
sub patient {
  my $self = shift;

  unless ($self->{'patient'}) {
    require IBEX::Patient;
    $self->{'patient'} = IBEX::Patient->new($self->ibex);
  }

  return $self->{'patient'};
}

## Method: resolution_date
##
## Purpose: Get/set the date the episode was last resolved
##
## Parameters: 0 (optional) - the resolution date
##
## Returns: The resolution date
sub resolution_date {
  my $self = shift;
  my $date = shift;

  return $self->_property_value( 'resolution_date', $date );
}

# Method:  revert_changes
# Purpose: revert the episode to its state from the previous visit
# Params:  none
# Returns: true if reverted
sub revert_changes {
  my $self = shift;

  my $db = $self->_db;
  my $find_history = 'SELECT * FROM problem_episode_history WHERE episode_id=? AND ibex<? ORDER BY modify_date DESC';
  my $last_visit = $db->select_row($find_history, $self->get_id(), $self->ibex());

  my $return;
  if ($last_visit->{'episode_id'} && $last_visit->{'internal_status'} ne STATUS_INACTIVE()) {
    my $revert;
    my @properties = grep {$_ ne 'episode_id'} @{PROPERTIES()};
    if ($self->is_deleted()) {
      push @properties, 'episode_id';
      $revert = 'SET IDENTITY_INSERT problem_episode ON; INSERT INTO problem_episode ('.join(',', @properties).') VALUES ('.join(',', ('?')x@properties).'); SET IDENTITY_INSERT problem_episode OFF;';
    }
    else {
      $revert = 'UPDATE problem_episode SET '.join(',', map {$_.'=?'} @properties).' WHERE episode_id=?';
      push @properties, 'episode_id';
    }
    if ($return = $db->execute($revert, @{$last_visit}{@properties})) {
      my $orphans = 'DELETE FROM problem_episode_history WHERE episode_id=? AND ibex=?';
      $db->execute($orphans, $self->get_id(), $self->ibex());
      $self->_init($last_visit,1);
    }
    else {
      require IBEX::Utils;
      IBEX::Utils::dtfl('Could not revert episode ' . $self->get_id, $self->_db->error->text, undef, $self->site());
      $self->{'has_error'} = 1;
    }
  }
  return $return;
}

## Method: save
##
## Purpose: Save the current episode to the database (if changes have been made)
##
## Parameters: None
##
## Returns: a boolean indicating whether changes were saved
sub save {
  my $self = shift;
  my $data = shift;

  $self->_init($data);

  ## if we have an updated status code, but not an updated code system, blank out the system
  if ($self->_is_dirty_property('status_code') && !$self->_is_dirty_property('status_code_system')) {
    $self->_property_value('status_code_system', '');
  }

  ## if we don't have an external id, create one now so it will be properly referenced later
  unless ($self->_property_value('external_id') =~ /\S/) {
    require IBEX::Utils;
    $self->external_id(IBEX::Utils::generate_uuid());
  }

  ## find the properties that changed
  my ( @need_update_properties, $info_has_changed );
  foreach my $property (@{PROPERTIES()}) {
    next if $property eq 'episode_id';## don't try to update the episode_id
    if ( $self->_is_dirty_property($property) ) {
      push @need_update_properties, $property;
      ## if we only changed the user, date, or ibex number, nothing really changed
      if ( $property ne 'modify_date' && $property ne 'modify_user' && $property ne 'ibex' ) {
        $info_has_changed = 1;
      }
    }
  }

  ## if we don't have any changes, return
  return unless $info_has_changed;

  ## Make sure we have a new modify date and don't use the existing one (which could be from a loaded episode)
  unless ($self->_is_dirty_property('modify_date')) {
    $self->_property_value( 'modify_date', IBEX::Time::sql_datetime() );
    ## The modify date would not have been on the array, and we don't want to mark it as dirty earlier,
    ## so that it doesn't look like we need an update if it's the only dirty property
    push @need_update_properties, 'modify_date';
  }

  ## build the sql statement
  my $save_statement;

  my $passed;
  my $id = $self->get_id;

  ## Specifically set the action so it can be recorded
  ## Most actions will be edits, so check if it's dirty or not
  unless ($self->_is_dirty_property('action')) {
    my $action = $id ? EDITED : ADDED;
    $self->action($action);
    ## List the action first
    push @need_update_properties, 'action';
  }

  my @update_values;
  $self->_db->execute('BEGIN TRANSACTION');
  ## If we have an id, we're doing an update.
  ## If the episode is deleted and the internal status is not dirty, it should mean it's
  ##   coming from problem_episode_history, which needs to be dealt with differently.
  ## If not, an insert
  if ($id && !($self->is_deleted() && !$self->_is_dirty_property('internal_status'))) {
    ## Get the columns being updated and the values for them
    my @updates;
    foreach my $property (@need_update_properties) {
      push @updates,       $property . '=?';
      push @update_values, $self->{'properties'}->{$property}->{'value'};
    }

    $save_statement = 'update problem_episode set ' . ( join ', ', @updates ) . ' where episode_id = ?';
    ## when doing the update, the id needs to be the last
    push @update_values, $id;
    $passed = $self->_db->execute( $save_statement, @update_values );
  }
  elsif ($id && $self->is_deleted()) {
    my $insert_cols = join ',', @need_update_properties, 'episode_id';
    foreach my $property (@need_update_properties) {
      push @update_values, $self->{'properties'}->{$property}->{'value'};
    }
    $save_statement = 'SET IDENTITY_INSERT problem_episode ON;'
                    . "insert into problem_episode ($insert_cols) Values(" . ( join ',', ('?') x (@need_update_properties, $id) ) . ');'
                    . 'SET IDENTITY_INSERT problem_episode OFF;';
    $passed = $self->_db->execute( $save_statement, @update_values, $id);
  }
  else {
    my $insert_cols = join ',', @need_update_properties;
    foreach my $property (@need_update_properties) {
      push @update_values, $self->{'properties'}->{$property}->{'value'};
    }
    $save_statement = "insert into problem_episode ($insert_cols) Values(" . ( join ',', ('?') x @need_update_properties ) . ');select SCOPE_IDENTITY() as episode_id';
    if ($id = $self->_db->select_row( $save_statement, @update_values )->{'episode_id'}) {
      $passed = 1;
      $self->_property_value('episode_id', $id);
    }
  }

  if ( $passed ) {
    require IBEX::OrgOptions;
    my ($org_opts, $org);
    unless ($IBEX::AUTH::MasterPage && ($org = $IBEX::AUTH::MasterPage->org) && ($org_opts = $IBEX::AUTH::MasterPage->org->org_options)) {
      require IBEX::Org;
      $org = IBEX::Org->new($self->site);
      $org_opts = $org->org_options;
    }

    my $send_outbound = $org_opts->get_option(IBEX::OrgOptions::PROB_LIST_OUTBOUND());
    if ($send_outbound eq IBEX::OrgOptions::ALL_PROBLEMS() ||
        ($send_outbound eq IBEX::OrgOptions::CONFIRMED_PROBLEMS() && $self->is_confirmed)
    ) {
      my $action = $self->action;
      my $fmt = $action eq ADDED ? QUEUE_FORMAT_ADDED
              : $action eq EDITED ? QUEUE_FORMAT_EDITED
              : QUEUE_FORMAT_DELETED;

      open my $queue, '>>', $org->get_field('root') . 'link/tri/' .sprintf($fmt, $self->ibex);
      print $queue $self->get_id() . '|' . $self->_get_episode_xml_entry() , "\n";
      close $queue;
    }

    if ($self->_write_chart_entry(@need_update_properties)) {
      $self->_db->execute('COMMIT');
      return 1;
    }
  }

  ## If we got here, something went wrong, so we want to log it
  $self->_db->execute('ROLLBACK');
  require IBEX::Utils;
  my $error_text = $passed ? 'Chart write error' : $self->_db->error->text;
  IBEX::Utils::dtfl( $save_statement . ' with params ' . join( ', ', map { "'$_'" } @update_values ), $error_text, undef, $self->site() );
  $self->{'has_error'} = 1;
  return;
}

## Method: site
##
## Purpose: Get/set the site
##
## Parameters: 0 (optional) - the site
##
## Returns: The site
sub site {
  my $self = shift;
  my $site = shift;

  if ( defined $site ) {
    $self->{'site'} = $site;
  }
  elsif ( !exists $self->{'site'} ) {
    $self->{'site'} = $IBEX::AUTH::USER_SITE;
  }

  return $self->{'site'};
}

## Method: status_code
##
## Purpose: Get/set the structured status code
##
## Parameters: 0 (optional) - the structured status code
##
## Returns: The status code
sub status_code {
  my $self = shift;
  my $code = shift;

  return $self->_property_value( 'status_code', $code );
}

## Method: status_code_system
##
## Purpose: Get/set the status code's system
##
## Parameters: 0 (optional) - the status code's system
##
## Returns: The status code's system (should match an entry in ibex..code_system)
sub status_code_system {
  my $self        = shift;
  my $code_system = shift;

  ## if we don't have the code system, look it up based on the oid
  if (!$code_system && !$self->_property_value('status_code_system') && (my $status_code_system_oid = $self->_property_value('status_code_system_oid'))) {
    require IBEX::CodeSystem::Searcher;
    $code_system = IBEX::CodeSystem::Searcher::find_by_id($status_code_system_oid)->get_id;
  }

  return $self->_property_value('status_code_system', $code_system);
}

## Method: status_display
##
## Purpose: Get/set the display value of the status
##
## Parameters: 0 (optional) - the status' display value
##
## Returns: The status' display value
sub status_display {
  my $self   = shift;
  my $status = shift;

  return $self->_property_value( 'status_display', $status );
}

# Method:  transfer_history
# Purpose: Move changes for an episode on the current visit to a different episode
# Params:  0: episode_id to take from
# Returns: Number of rows
sub transfer_history {
  my $self = shift;
  my $old_id = shift;

  my $update_history = 'UPDATE problem_episode_history SET episode_id=? WHERE episode_id=? AND ibex=?';
  my $rows = $self->_db->execute($update_history, $self->get_id(), $old_id, $self->ibex());
  if (!$rows) {
    require IBEX::Utils;
    IBEX::Utils::dtfl('Could not update episode history ' . $self->get_id, $self->_db->error->text, undef, $self->site() );
  }
  return $rows;
}

## Method: _action_chart_display
##
## Purpose: Get the chart display for the new internal status
##
## Parameters: 0 - the episode's new internal_status
##
## Returns: A string of the new internal status, usable for the chart entry
sub _action_chart_display {
  my $action = shift;
  return ACTION_DISPLAYS->{$action};
}

## Method: _chart_file
##
## Purpose: Get/set the patient's chart file
##
## Parameters: None
##
## Returns: The patient's chart file
sub _chart_file {
  my $self = shift;

  unless ( defined $self->{'emr'} ) {
    $self->{'emr'} = IBEX::EMR->new( $self->site, $self->ibex, { 'for_writing' => 1 } );
  }

  return $self->{'emr'};
}

## Method: _confirm_status_chart_display
##
## Purpose: Get the chart display for the new confirm status
##
## Parameters: 0 - the episode's new confirm_status
##
## Returns: A string of the new confirm status, usable for the chart entry
sub _confirm_status_chart_display {
  my $confirm_status = shift;
  return CONFIRM_DISPLAYS->{$confirm_status};
}

## Method: _date_display
##
## Purpose: Get the chart display for a date
##
## Parameters: 0 - a date which should be displayed
##
## Returns: A date/time string, if it is a valid date.
##          Otherwise, the passed-in value is returned.
sub _date_display {
  my $date = shift;
  return IBEX::Time::date2str($date) || $date;
}

## Method: _db
##
## Purpose: Get/set the database object used
##
## Parameters: 0 (optional) - the IBEX::DB object to be used
##
## Returns: The IBEX::DB object
sub _db {
  my $self = shift;
  my $db   = shift;

  if ( ref $db eq 'IBEX::DB' ) {
    $self->{'db'} = $db;
  }
  elsif ( !$self->{'db'} ) {
    require IBEX::DB;
    $self->{'db'} = IBEX::DB->allocate($db);
  }

  return $self->{'db'};
}

## _get_episode_xml_entry()
##
## Purpose: build a XML entry for episode id
##
## Parameters: 0
##
## Returns XML
##
sub _get_episode_xml_entry {
  my ( $self ) = @_;

  my $sql_query     = "SELECT * FROM problem_episode WHERE episode_id = ?";
  my $episode_entry = $self->_db->select_row( $sql_query, $self->get_id() );

  # parent xml path
  my $return = '<problem>';

  # build problem entry
  for my $column ( @{PROBLEM_COLUMNS()} ) {
    $return .= " <$column>" . IBEX::Escape::xml_escape( $episode_entry->{ $column } ) . "</$column>";
  }

  # add episode entry
  $return .= '<episodes><episode>';

  ## add all columns from episode as elements
  for my $column ( @{EPISODE_COLUMNS()} ) {
    # change comment column to 'notes' and change external_id to encounter_id
    my $tag = $column;
    if ( $column eq 'comment' ) {
      $tag = 'notes';
    } elsif ( $column eq 'external_id' ) {
        $tag = 'encounter_id';
    } elsif ( $column eq 'modify_date' ) {
        $episode_entry->{ $column } = IBEX::Time::sql_datetime_to_timestamp( $episode_entry->{ $column } );
    }

    $return .= " <$tag>" . IBEX::Escape::xml_escape( $episode_entry->{ $column } ) . "</$tag>";
  }

  ## problem episode close xml tag
  $return .= '</episode></episodes></problem>';

  return $return;
}

## Method: _get_site_license
##
## Purpose: Get the license for the current site
##
## Parameters: None
##
## Returns: The site license
sub _get_site_license {
  my $self = shift;
  my $site = $self->site;

  my $site_license = $self->_db->select_row('select sitelic from org where site = ?', $site)->{'sitelic'};
  return $site_license;
}

## Method: _init
##
## Purpose: Initialize the object
##
## Parameters: 0 - a hash reference with the following entries (optional, unless noted):
##                 action                    - the action performed on the episode
##                 action_date               - the date the action took place
##                 ccd_count                 - the count of ccd's for the episode
##                 comment                   - a comment on the episode
##                 confirm_status            - the confirmation status
##                 entered_by (required)     - the person who entered the episode
##                 episode_id                - the id of the episode
##                 external_id               - the external id of the episode
##                 ibex                      - the ibex number of the patient
##                 internal_status           - the internal status of the episode
##                 modify_date               - the date the episode was modified
##                 modify_user               - the user who modified the episode
##                 onset_date                - the onset date (or diagnosis date) of the episode
##                 problem_code              - the structured problem code
##                 problem_code_system       - the system used for the structured problem code
##                 problem_display           - the wording used to display the name of the problem
##                 problem_name (required)   - the official name of the problem
##                 resolution_date           - the episode's resolution date
##                 status_code               - the code of the episode's status
##                 status_code_system        - the code system of the episode's status
##                 status_display (required) - the wording for the episode's status
##             1 - a boolean indicating existing data is used, so properties are not marked as dirty
##
## Returns: None
sub _init {
  my $self          = shift;
  my $data          = shift;
  my $existing_data = shift;

  if ($data && ref $data eq ref {} && %{$data}) {
    ## set each of the properties that match up to database columns
    ## we also need to set the properties that are not part of the db table
    foreach my $property ( @{$self->PROPERTIES()}, @{NON_DB_PROPERTIES()} ) {
      ## make sure the value exists before setting it
      if ( exists $data->{$property} ) {
        ## If we aren't loading existing data, treat all the properties as dirty.
        ## Otherwise, just set them.
        if ( !$existing_data ) {
          $self->_property_value( $property, $data->{$property} );
        }
        else {
          $self->{'properties'}->{$property}->{'value'} = $data->{$property};
        }
      }
    }

  }

  ## modify_date and action_date are unique because they come in an ibex number format, but are
  ## stored as a sql date, so they get set here to make sure the proper value
  ## is used.  It's also ok for them to be marked as dirty, because a dirty
  ## modify_date won't be the only thing to cause an update.
  foreach my $sql_date_col ('modify_date', 'action_date') {
    if (exists $data->{$sql_date_col}) {
      $self->$sql_date_col($data->{$sql_date_col});
    }
  }

  $self->{'has_error'} = 0;

  return;
}

## Method: _is_dirty_property
##
## Purpose: Check if a property has changed (i.e. is "dirty")
##
## Parameters: 0 - the property to check
##
## Returns: A boolean indicating if the property has changed
sub _is_dirty_property {
  my $self     = shift;
  my $property = shift;

  if ( exists $self->{'properties'}->{$property} ) {
    return $self->{'properties'}->{$property}->{'is_dirty'};
  }

  return;
}

## Method: _load_episode_by_id
##
## Purpose: Load a specific episode using an episode_id
##
## Parameters: 0 - the id of the episode
##
## Returns: None, but will initialize the object's values with
##          the data in the table for the episode.
sub _load_episode_by_id {
  my $self = shift;
  my $id   = shift;

  if ( $id =~ /^\d+$/ && $id > 0 ) {
    my $res = $self->_db->select_row('select * from problem_episode where episode_id = ?', $id);

    ## check the history table, in case they're loading a deleted problem
    unless ($res->{'episode_id'}) {
      $res = $self->_db->select_row('select * from problem_episode_history where episode_id = ? ORDER BY modify_date DESC', $id);
    }

    $self->_init( $res, 1 );
  }
  return;
}

## Method: _property_value
##
## Purpose: Used to get/set the object's properties
##
## Parameters: 0 - the property to get or set
##             1 (optional) - the new value for the property
##
## Returns: The property's value
sub _property_value {
  my $self     = shift;
  my $property = shift;
  my $value    = shift;

  if ( defined $value ) {
    if (exists DATE_PROPERTIES->{$property}) {
      $value = $self->_trim_date($value);
    }
    $self->{'properties'}->{$property}->{'is_dirty'} = $value ne $self->{'properties'}->{$property}->{'value'};
    $self->{'properties'}->{$property}->{'value'} = $value;
  }

  return $self->{'properties'}->{$property}->{'value'};
}

## Method: _trim_date
##
## Purpose: Used to trim trailing zeros from an ibex format date
##
## Parameters: 0 - date string
##
## Returns: Trimmed date
sub _trim_date {
  my $self = shift;
  my $date = shift;

  if (length $date > 12) {
    $date = substr $date, 0, 12;
  }
  while (length($date) > 4 && substr($date, -2) eq '00') {
    $date = substr $date, 0, -2;
  }
  return $date;
}

## Method: _write_chart_entry
##
## Purpose: Write a change to an episode to the patient's chart
##
## Parameters: None
##
## Returns: A boolean indicating if the chart entry was written or not
sub _write_chart_entry {
  my $self = shift;

  ## Find the properties we care about writing to the chart
  ## Action should always come first, so keep it separate
  my @updated_properties;
  my $action_taken;
  foreach my $updated_property (@_) {
    my $display_value = $self->{'properties'}->{$updated_property}->{'value'};
    if ( exists PROPERTY_DISPLAY->{$updated_property} ) {
      if ( exists PROPERTY_VALUE_CLEANUP->{$updated_property} ) {
        $display_value = PROPERTY_VALUE_CLEANUP->{$updated_property}->($display_value);
      }
      if (PROPERTY_DISPLAY->{$updated_property} =~ /\S/) {
        $display_value = PROPERTY_DISPLAY->{$updated_property} . ": $display_value";
      }

      if ($updated_property eq 'action') {
        $action_taken = $display_value;
      }
      else {
        push @updated_properties, $display_value;
      }
    }
  }

  ## create the EMR line
  my $chart_line = IBEX::EMR::Line->new({
    'sys_time' => IBEX::Time::timestamp(),
    'user'     => $self->modify_user,
    'nct'      => IBEX::EMR::NCT_PROBLEM_LIST_AUDIT(),
    'section'  => IBEX::EMR::SECT_PROBLEM_LIST_AUDIT(),
    'part'     => $self->get_problem_display || $self->get_problem_name,
    'data'     => {'chart_writer' => 's',
                   'value'        => join("\n", $action_taken, sort @updated_properties), ## fake a text box entry
                  },
                                        });

  # separate call to _chart_file() needed to prevent fatal error in files that
  #   invoke IBEX::Problem::Episode::save() or delete(),  like ibex4d.ibx
  my $chart = $self->_chart_file();
  unless ( $chart->write_lines($chart_line) ) {
    $self->{'has_error'} = 1;
    return;
  }

  return 1;
}

1;
