use strict;

## Package: IBEX::Problem::Episode::Interface
##
## Purpose: Handle episodes of problems from the interfaces
##
## Methods: account_number
##          add_ccd_indicator
##          delete
##          get_warning_message
##          interface_type
##          save
##          save_interface_properties
##          site
##          _find_episode_id
##          _generate_instance_id
##          _get_site_license
##          _save_for_pre_triage_patient
##          _set_warning_message
##          _should_save_for_existing_patient
##
## Tests: IBEX_Problem_Episode_Interface.t
package IBEX::Problem::Episode::Interface;
use base 'IBEX::Problem::Episode';

use constant {
  PROPERTIES => [
    @{__PACKAGE__->SUPER::PROPERTIES()},
    qw(
      account_number
      site
    ),
  ],
  
  INTERFACE_PROPERTIES => [
    'ccd_count',
  ],

  COLUMNS => [qw(
    action_date
    comment
    entered_by
    external_id
    onset_date
    problem_code
    problem_code_system
    problem_name
    resolution_date
    site
    status_code
    status_code_system
    status_display
  )],

  SYSTEM_USER => __PACKAGE__->SUPER::SYSTEM_USER(),
  STATUS_EXTERNAL => __PACKAGE__->SUPER::STATUS_EXTERNAL(),

  CCD => 'c',
  HL7 => 'h',

  ERROR_MESSAGE   => 'e',
  WARNING_MESSAGE => 'w',

  WARNING_MESSAGE_PREFIX => '%s not saved: ',
  
  ## Error and warning messages
  WARN_ARCHIVED            => 'Patient is archived.',
  WARN_MISSING_ACTION_DATE => 'Action date is missing.',
  WARN_MISSING_PROB_NAME   => 'Problem name is missing.',
  WARN_OLD_ACTION_DATE     => 'Action date is not more recent than the last change.',
  WARN_PC_USER_EDIT        => 'Problem has been edited by an ED PulseChek user.',
};

## Method: new
##
## Purpose: Create a new IBEX::Episode object
##
## Parameters: 0 - a hash reference with the following entries:
##                 account_number      - the patient's account number
##                 comment             - a comment on the episode
##                 db                  - an IBEX::DB object
##                 entered_by          - the person who entered the episode
##                 episode_id          - the id of the episode (loads the episode with that id)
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
##                 site                - the current site
##                 status_code         - the code of the episode's status
##                 status_code_system  - the code system of the episode's status
##                 status_display      - the wording for the episode's status
##
## Returns: a new IBEX::Problem::Episode::Interface object
sub new {
  my $class = shift;
  my $data  = shift;

  my $self = __PACKAGE__->SUPER::new();

  ## if we have an external/instance id, check for the existence of the problem  
  if (my $id = $self->_find_episode_id($data->{'external_id'}, $data->{'ibex'})) {
    $self->_load_episode_by_id($id);
  }

  $self->_init($data);

  return $self;
}

## Method: account_number
##
## Purpose: Get/set the account number for the patient
##
## Parameters: 0 (optional) - the account number
##
## Returns: the account number
sub account_number {
  my $self = shift;
  my $account_number = shift;

  return $self->_property_value('account_number', $account_number);
}

## Method: add_ccd_indicator
##
## Purpose: Add the CCD indicator for a new problem
##
## Parameters: None
##
## Returns: None
sub add_ccd_indicator {
  my $self = shift;

  require IBEX::Patient;
  if ($self->ibex) {
    ## we have a patient, so update pat
    $self->patient->add_ccd_indicators(IBEX::Patient::CCD_PROBLEM_LIST());
  }
  else {
    ## we don't have a patient triaged, so update the adt table
    my $ccd_confirmation = $self->_db->select_row('select adt.ccd_confirmation from adt where adt.acctnum = ? and adt.site = ?', $self->account_number, $self->site)->{'ccd_confirmation'};
    unless ($ccd_confirmation =~ /${\IBEX::Patient::CCD_PROBLEM_LIST()}/) {
      $ccd_confirmation .= IBEX::Patient::CCD_PROBLEM_LIST();
      $self->_db->execute('update adt set adt.ccd_confirmation = ? where adt.acctnum = ? and adt.site = ?',
                          $ccd_confirmation, $self->account_number, $self->site, 
      );
    }
  }

  return;
}

## Method: delete
##
## Purpose: delete an episode
##
## Parameters: none
##
## Returns: a boolean indicating whether episode was deleted
sub delete {
  my $self = shift;

  my $result;
  if ($self->ibex) {
    ## if we have a patient, make sure the episode_id is set for the episode
    $self->_property_value('episode_id', $self->_find_episode_id);
    $result = $self->SUPER::delete();
  }
  else {
    ## no patient, so just delete from the table
    $result = $self->_db->execute('delete from interface_problem_episode where account_number = ? and site = ? and external_id = ?',
                                  $self->account_number,
                                  $self->site,
                                  $self->external_id,
    );
  }

  return $result;
}

## Method: get_warning_message
##
## Purpose: Get the warning message about why a problem wasn't saved
##
## Parameters: none
##
## Returns: The warning message explaining why a problem wasn't saved
sub get_warning_message {
  my $self = shift;
  return unless $self->{'warning_message'};

  return sprintf(WARNING_MESSAGE_PREFIX, ($self->get_problem_display || $self->get_problem_name)) . $self->{'warning_message'};
}

## Method: interface_type
##
## Purpose: Get/set the interface type (CCD or HL7, e.g.)
##
## Parameters: 0 (optional) - the interface type
##
## Returns: the interface type
sub interface_type {
  my $self = shift;
  my $type = shift;

  if (defined $type) {
    $self->{'interface_type'} = $type;
  }

  return $self->{'interface_type'};
}

## Method: save
##
## Purpose: Save the episode, either using the parent class' save
##          or an internal one, if we have enough info
##
## Parameters: None
##
## Returns: A boolean indicating whether a successful save was done or not
sub save {
  my $self = shift;

  if ($self->interface_type eq CCD) {
    $self->ccd_count($self->ccd_count() + 1);
  }

  my $saved;
  if ($self->ibex) {
    ## if we have an ibex number, check if we should do a save
    if ($self->_should_save_for_existing_patient()) {
      ## Indicate it was the interface doing a change
      $self->modify_user(SYSTEM_USER);
      $self->internal_status(STATUS_EXTERNAL);

      ## if we didn't get the name of someone who entered the problem, mark it as System
      unless ($self->get_entered_by) {
        require IBEX::Drs;
        $self->_property_value('entered_by', IBEX::Drs::SYSTEM_USER_NAME());
      }

      require IBEX::OrgOptions;
      my $org_opts;
      unless ($IBEX::AUTH::MasterPage && $IBEX::AUTH::MasterPage->org && ($org_opts = $IBEX::AUTH::MasterPage->org->org_options)) {
        require IBEX::Org;
        $org_opts = IBEX::Org->new($self->site)->org_options;
      }

      unless ($org_opts->get_option(IBEX::OrgOptions::PROB_LIST_CONFIRM_INTERFACE()) eq IBEX::OrgOptions::AUTO_CONFIRM()) {
        $self->confirm_status(__PACKAGE__->SUPER::UNCONFIRMED());
      }

      $saved = $self->SUPER::save();
    }
    elsif ($self->interface_type() eq CCD) {
      $self->save_interface_properties();
    }
  }
  elsif ($self->account_number && $self->site) {
    $saved = $self->_save_for_pre_triage_patient();
  }

  if ($saved && $self->interface_type eq CCD) {
    $self->add_ccd_indicator;
  }

  return $saved;
}

## Method: save_interface_properties
##
## Purpose: Update the propperties for an episode that are only needed for the interfaces
##
## Parameters: None
##
## Returns: Boolean indicating success of update
sub save_interface_properties {
  my $self = shift;
  
  my (@updates, @update_values);
  foreach my $property (@{INTERFACE_PROPERTIES()}) {
    if ($self->_is_dirty_property($property)) {
      push @updates,       $property . '=?';
      push @update_values, $self->{'properties'}->{$property}->{'value'};
    }
  }
  
  if (@updates) {
    my $sql = 'Update problem_episode set ' . join(',', @updates) . ' where episode_id = ?';
    
    return $self->{'db'}->execute($sql, @update_values, $self->get_id); 
  }
  
  return;
}

## Method: site
##
## Purpose: Get/set the site number
##
## Parameters: 0 (optional) - the site number
##
## Returns: the site number
sub site {
  my $self = shift;
  my $site = shift;

  return $self->_property_value('site', $site);
}

## Method: _find_episode_id
##
## Purpose: Find the episode id for the episode, which may be based of the external_id
##
## Parameters: None
##
## Returns: The episode's id
sub _find_episode_id {
  my $self = shift;
  my $external_id = shift || $self->external_id;
  my $ibex = shift || $self->ibex;

  my $id = $self->get_id();
  
  unless ($id) {
    return unless $external_id =~ /\S/ && $ibex =~ /\S/;
    $id = $self->_db->select_row('select problem_episode.episode_id from problem_episode where problem_episode.ibex = ? and problem_episode.external_id = ?',
	                         $ibex,
                                 $external_id,
    )->{'episode_id'};
  }

  return $id;
}

## Method: _save_for_pre_triage_patient
##
## Purpose: Save the episode for a patient who isn't in PulseCheck yet
##
## Parameters: None
##
## Returns: a boolean indicating whether the episode was saved or not
sub _save_for_pre_triage_patient {
  my $self = shift;

  ## try doing an update first, then do an insert if there wasn't anything to update
  my $sql = 'update interface_problem_episode set problem_code = ?, problem_code_system = ?,'
          . 'problem_name = ?, status_code = ?, status_display = ?, status_code_system = ?, onset_date = ?, resolution_date = ?,'
          . 'entered_by = ?, comment = ?, action_date = ?, added_datetime = GETDATE() '
          . 'where external_id = ? and account_number = ? and site = ?';

  my $saved = $self->_db->execute($sql, $self->get_problem_code,
                                  $self->get_problem_code_system, $self->get_problem_name, $self->status_code,
                                  $self->status_display, $self->status_code_system, $self->onset_date,
                                  $self->resolution_date, $self->get_entered_by, $self->comment,
                                  $self->{'properties'}->{'action_date'}->{'value'}, $self->external_id,
                                  $self->account_number, $self->site,
  );

  ## specifically check for zero rows to be updated
  ## !$saved cannot be used because DBI can return 0E0, which equals zero, but is true
  if ($saved == 0) {
    $sql = 'insert into interface_problem_episode(account_number, site, problem_code, problem_code_system,'
         . 'problem_name, status_code, status_display, status_code_system, onset_date, resolution_date,'
         . 'entered_by, comment, action_date, external_id, added_datetime) '
         . 'Values(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, GETDATE())';

    $saved = $self->_db->execute($sql, $self->account_number, $self->site, $self->get_problem_code,
                                 $self->get_problem_code_system, $self->get_problem_name, $self->status_code,
                                 $self->status_display, $self->status_code_system, $self->onset_date,
                                 $self->resolution_date, $self->get_entered_by, $self->comment,
                                 $self->{'properties'}->{'action_date'}->{'value'}, $self->external_id,
    );
  }

  if (!$saved) {
    require IBEX::Utils;
    IBEX::Utils::dtfl( $sql, $self->_db->error->text, undef, $self->site );
    $self->{'has_error'} = 1;
  }
  return $saved;
}

## Method: _set_warning_message
##
## Purpose: Set the details for a warning message for a failed save
##
## Parameters: 0 - the message details
##
## Returns: None
sub _set_warning_message {
  my $self = shift;
  my $message = shift;

  $self->{'warning_message'} = $message;
  return;
}

## Method: _should_save_for_existing_patient
##
## Purpose: Determine if the episode should be saved for the patient
##
## Parameters: None
##
## Returns: A boolean indicating the episode should be saved
sub _should_save_for_existing_patient {
  my $self = shift;

  ## don't save for archived patients
  if ($self->patient->archived) {
    $self->_set_warning_message(WARN_ARCHIVED());
    return;
  }
  elsif ($self->get_problem_name() !~ /\S/) {
    $self->_set_warning_message(WARN_MISSING_PROB_NAME());
    return; 
  }

  if ($self->get_id || $self->external_id) {
    my ($col, @sql_params);
    if ($self->get_id) {
      $col = 'episode_id';
      @sql_params = ($self->get_id);
    }
    else {
      $col = 'external_id';
      @sql_params = ($self->external_id);
    }

    my $sql_fmt = 'select top 1 episode_id, action_date, modify_user, ibex, internal_status, problem_name '
                . 'from %s '
                . "where $col = ?";

    ## If problem_code or problem_code_system is not defined, we need to handle
    ## searching for NULLs
    $sql_fmt .= ' and problem_code ';
    if ($self->get_problem_code) {
      $sql_fmt .= '= ? ';
      push @sql_params, $self->get_problem_code;
    }
    else {
      $sql_fmt .= 'IS NULL';
    }

    $sql_fmt .= ' and problem_code_system ';
    if ($self->get_problem_code_system) {
      $sql_fmt .= '= ? ';
      push @sql_params, $self->get_problem_code_system;
    }
    else {
      $sql_fmt .= 'IS NULL';
    }

    if ($self->external_id) {
      require IBEX::Patient;
      my $patient = IBEX::Patient->new($self->ibex);
      my $ibexes = $patient->get_all_visits({'only_current_site' => 1});
      $sql_fmt .= ' and ibex in ('. (join ',', ('?') x @{$ibexes}) . ')';
      push @sql_params, @{$ibexes};
    }

    $sql_fmt .= ' order by modify_date desc';

    my $existing_episode_data = $self->_db->select_row((sprintf $sql_fmt, 'problem_episode'), @sql_params);
    
    if (!$existing_episode_data->{'episode_id'} && $self->external_id) {
      $existing_episode_data = $self->_db->select_row((sprintf $sql_fmt, 'problem_episode_history'), @sql_params);
    }
    
    ## if we have an action date, convert it to an ibex-format timestamp
    if ($existing_episode_data->{'action_date'}) {
      require IBEX::Time;
      $existing_episode_data->{'action_date'} = IBEX::Time::sql_datetime_to_timestamp($existing_episode_data->{'action_date'});
    }

    if ($existing_episode_data->{'episode_id'}) {
      my $existing_episode = __PACKAGE__->SUPER::new($existing_episode_data);
      ## if we don't have an id, use the one found based off the external id
      unless ($self->get_id) {
        $self->_property_value('episode_id', $existing_episode->get_id);
      }
      ## Don't do an update if:
      ##   A change happened on the current visit by a real user
      ##   The interface already updated the episode with more-recent info
      ##   The last system change has more recent info
      if ($self->action_date !~ /\S/) {
        $self->_set_warning_message(WARN_MISSING_ACTION_DATE());
        return;
      }
      elsif ($existing_episode->action_date ge $self->action_date || 
             ($existing_episode->modify_date ge $self->action_date && $existing_episode->modify_user != SYSTEM_USER)
      ) {
        $self->_set_warning_message(WARN_OLD_ACTION_DATE());
        return;
      }
      elsif ($existing_episode->modify_user != SYSTEM_USER && $existing_episode->ibex eq $self->ibex) {
        $self->_set_warning_message(WARN_PC_USER_EDIT());
        return;
      }
    }
    else {
      ## Just to be safe, blank out the id.
      ## If the code didn't match (which could be why we don't have an episode id),
      ##   we want an insert, not an update
      $self->_property_value('episode_id', '');
    }
  }

  return 1;
}

1;
