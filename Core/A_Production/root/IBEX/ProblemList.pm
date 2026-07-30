use strict;

## Package: IBEX::ProblemList
##
## Purpose: Get a list of problems for a patient
##
## Methods: new
##          get_free_text_problems
##          get_non_problems
##          get_problems
##          get_structured_problems
##          reload_problems
##          revert_problems
##          save
##          unconfirm_previous_problems
##          _add_problem_episode
##          _db
##          _load_interface_problems
##          _load_problems
##          _patient
##          _remove_current_interface_problems
##
## Tests: IBEX_ProblemList.t
package IBEX::ProblemList;

use IBEX::Problem;
use IBEX::Problem::Episode;

## Method: new
##
## Purpose: Create a new IBEX::ProblemList object
##
## Parameters: 0 - hash or hash reference with the following entries:
##                 patient (required)         - ibex number or IBEX::Patient object
##                 db      (optional)         - IBEX::DB object
##                 interface_only (optional)  - boolean indicating only the interface problems should be used
##                 include_deleted (optional) - load deleted problems on the first load
##
## Returns: An IBEX::ProblemList object
sub new {
  my $class = shift;
  my $data = ref $_[0] eq ref {} ? shift : {@_};

  ## We need to know what patient we're getting the problems for
  die 'patient is required' unless $data->{'patient'};

  my $self = bless {'problems' => {}, 'non_problems' => [], 'free_text_problems' => []}, $class;

  ## Assign the properties passed in
  foreach my $property ('db', 'patient') {
    my $property_method = '_' . $property;
    $self->$property_method($data->{$property});
  }

  if (exists $data->{'interface_only'} && $data->{'interface_only'}) {
    ## If we want to add problems that previously came in on the interface,
    ## the existing interface problems need to be removed first.
    $self->_remove_current_interface_problems;
    $self->_load_interface_problems;    
  }
  else {
    $self->_load_problems($data->{'include_deleted'});
  }

  return $self;
}

## Method: get_free_text_problems
##
## Purpose: Get the free text problems for the list
##
## Parameters: None
##
## Returns: an array of free text IBEX::Problem objects
sub get_free_text_problems {
  my $self = shift;

  return @{$self->{'free_text_problems'}};
}

## Method: get_non_problems
##
## Purpose: Get the non-problems for the list ("No Known Problems" is an example)
##
## Parameters: None
##
## Returns: an array of non-problem IBEX::Problem objects
sub get_non_problems {
  my $self = shift;

  return @{$self->{'non_problems'}};
}

## Method: get_problems
##
## Purpose: Get the problems in the list
##
## Parameters: 0: flag to keep non problems (if deleted problems were loaded)
##
## Returns: An array of IBEX::Problem objects
sub get_problems {
  my $self = shift;
  my $keep_non_problems = shift;

  if (!$keep_non_problems && $self->get_non_problems && (%{$self->{'problems'}} || @{$self->{'free_text_problems'}})) {
    my @non_episode_ids;
    foreach my $non_problem (@{$self->{'non_problems'}}) {
      foreach my $non_episode ($non_problem->get_episodes()) {
        $non_episode->delete();
      }
    }
    $self->{'non_problems'} = [];
  }

  my @returns = ($self->get_non_problems, $self->get_structured_problems, $self->get_free_text_problems);

  return @returns;
}

## Method: get_structured_problems
##
## Purpose: Get the structured problems for the list
##
## Parameters: None
##
## Returns: an array of problem IBEX::Problem objects
sub get_structured_problems {
  my $self = shift;

  return values %{ $self->{'problems'} };
}

## Method: reload_problems
##
## Purpose: reload problems after if changes were made
##
## Parameters: none
##
## Returns: none
sub reload_problems {
  my $self = shift;

  $self->{'problems'} = {};
  $self->{'non_problems'} = [];
  $self->{'free_text_problems'} = [];
  $self->{'remove_interface_problems'} = 0;

  $self->_load_problems();
  return;
}

## Method: revert_problems
##
## Purpose: Revert problems to the previous visit
##
## Parameters: none
##
## Returns: none
sub revert_problems {
  my $self = shift;

  my @problems = $self->get_problems(1);
  my $ibex = $self->_patient->ibex();

  foreach my $problem (@problems) {
    my @episodes = $problem->get_episodes();
    foreach my $episode (@episodes) {
      if ($episode->ibex() eq $ibex) {
        if ($episode->has_history()) {
          if (!$episode->is_deleted() && $episode->is_edited()) {
            my $clone = $episode->clone();
            $clone->transfer_history($episode->get_id());
          }
          $episode->revert_changes();
        }
        elsif ($episode->internal_status() eq IBEX::Problem::Episode::STATUS_EXTERNAL()) {
          $episode->delete();
        }
      }
    }
  }
  return;
}

## Method: save
##
## Purpose: Save the problem list
##
## Parameters: None
##
## Returns: A boolean indicating whether or not all of the episodes
##          were successfully saved
sub save {
  my $self = shift;

  my $saved_all = 1;
  foreach my $problem ($self->get_non_problems, $self->get_structured_problems, $self->get_free_text_problems) {
    foreach my $episode ($problem->get_episodes) {
      $saved_all &&= $episode->save;
    }
  }

  ## if we saved problems from an interface to a current patient, remove the problems from the interface table
  if ($self->{'remove_interface_problems'}) {
    $self->_db->execute('delete from interface_problem_episode where site = ? and account_number = ?',
                        $self->_patient->get_field('site'),
                        $self->_patient->get_field('acctnum'),
    );
  }

  return $saved_all;
}

## Method: unconfirm_previous_problems
##
## Purpose: Auto-unconfirm problems from previous visit if the org opts setting is set to unconfirm
##
## Parameters: none
##
## Returns: number of episodes updated
sub unconfirm_previous_problems {
  my $self = shift;

  require IBEX::OrgOptions;
  my $org_options = $self->_patient()->org()->org_options();
  my $unconfirm = $org_options->get_option(IBEX::OrgOptions::PROB_LIST_CONFIRM_PULSECHECK()) eq IBEX::OrgOptions::AUTO_UNCONFIRM();
  return if !$unconfirm;

  my @problems = $self->get_problems();
  my $ibex = $self->_patient->ibex();

  my $updated;
  foreach my $problem (@problems) {
    my @episodes = $problem->get_episodes();
    foreach my $episode (@episodes) {
      if ($episode->ibex() ne $ibex && $episode->is_confirmed()) {
        $updated += $episode->save({
            'ibex'           => $ibex,
            'modify_user'    => IBEX::Problem::Episode::SYSTEM_USER(),
            'confirm_status' => IBEX::Problem::Episode::UNCONFIRMED(),
          });
      }
    }
  }
  return $updated;
}

## Method: _add_problem_episode
##
## Purpose: Adds an episode of a problem to the object
##
## Parameters: 0 - the episode of the problem that is getting added
##
## Returns: None
sub _add_problem_episode {
  my $self    = shift;
  my $episode = shift;

  my $problem_code = $episode->get_problem_code();
  my $problem_data = {
    'problem_code'        => $problem_code,
    'problem_code_system' => $episode->get_problem_code_system(),
    'problem_display'     => $episode->get_problem_display(),
    'problem_name'        => $episode->get_problem_name(),
  };

  my $problem;
  if ( $problem_code =~ /\S+/ ) {
    unless ( exists $self->{'problems'}->{ $problem_code } ) {
      $self->{'problems'}->{ $problem_code } = IBEX::Problem->new($problem_data);
    }
    $problem = $self->{'problems'}->{$problem_code};
  }
  else {
    $problem = IBEX::Problem->new($problem_data);
    my $problem_type = $episode->is_non_problem() ? 'non_problems' : 'free_text_problems';
    push @{$self->{$problem_type}}, $problem;
  }
  $problem->add_episode($episode);

  return;
}

## Method: _db
##
## Purpose: Get/set the internal IBEX::DB property
##
## Parameters: 0 (optional) - an IBEX::DB object
##
## Returns: The IBEX::DB object the property is set to
sub _db {
  my $self = shift;
  my $db   = shift;

  if ( ref $db eq 'IBEX::DB' ) {
    $self->{'db'} = $db;
  }
  elsif ( !$self->{'db'} ) {
    require IBEX::DB;
    $self->{'db'} = IBEX::DB->allocate();
  }

  return $self->{'db'};
}

## Method: _load_interface_problems
##
## Purpose: Load the problems for the patient that previously came over the interface
##
## Parameters: None
##
## Returns: None
sub _load_interface_problems {
  my $self = shift;

  my $site = $self->_patient->get_field('site');
  my $account_number = $self->_patient->get_field('acctnum');

  ## site and account number are required to find the problems
  return unless $site && $account_number;
  require IBEX::Problem::Episode::Interface;

  my $db = $self->_db;

  my $cols = join ',', @{ IBEX::Problem::Episode::Interface::COLUMNS() };
  my $sql = "select $cols from interface_problem_episode where site = ? and account_number = ?";

  while ( my $res = $db->select_rows($sql, $site, $account_number) ) {
    my $episode = IBEX::Problem::Episode::Interface->new($res);
    ## set the ibex number so the routines will know it's for a current patient
    $episode->ibex($self->_patient->get_field('ibex'));
    $self->_add_problem_episode($episode);
    $self->{'remove_interface_problems'} = 1;
  }

  return;
}

## Method: _load_problems
##
## Purpose: Load the problems for the patient
##
## Parameters: None
##
## Returns: None
sub _load_problems {
  my $self = shift;
  my $include_deleted = shift;

  my $db = $self->_db;

  ## keep track of the previous visits of the patient
  my @ibexes = $self->_patient->get_all_visits({'only_current_site' => 1});

  my ( $sql, @params );

  ## The properties for the episode match up to the columns
  my $cols = join ',', @{ IBEX::Problem::Episode::PROPERTIES() };

  ## If we are using an archived patient with more recent visits, we need to make sure we find the episode
  ## data at or before the patient's visit.
  my $ibex = $self->_patient->ibex;
  if ( $ibex != $ibexes[0]  || $include_deleted ) {
    ## Remove the newer visits from the list of ibex numbers,
    ## in case we got a list of "future" visits from a patient.
    my @prev_visits = @ibexes;
    foreach my $prev_visit_ibex (@prev_visits) {
      last if $ibex == $prev_visit_ibex;
      shift @ibexes;
    }

    my $ibex_place_holders = join ',', ('?') x @ibexes;
    ## Because we're selecting from two tables with the same criteria, we need to push @ibexes onto @params twice
    push @params, @ibexes, @ibexes;
    $sql = "WITH all_episodes as (
              SELECT ROW_NUMBER() OVER(PARTITION by episode_id order by modify_date desc) as row_num, *
              FROM (SELECT $cols from problem_episode where ibex in ($ibex_place_holders)
                    UNION
                    SELECT $cols from problem_episode_history where ibex in ($ibex_place_holders)
              ) temp
            )
            SELECT *
            FROM all_episodes
            WHERE row_num = 1";
  }
  else {
    $sql = "select $cols from problem_episode where ibex in (" . ( join ',', ('?') x @ibexes ) . ')';
    push @params, @ibexes;
  }

  while ( my $res = $db->select_rows($sql, @params) ) {
    my $episode = IBEX::Problem::Episode->new($res);
    next if !$include_deleted && $episode->is_deleted();
    $self->_add_problem_episode($episode);
  }

  return;
}

## Method: _patient
##
## Purpose: Get/set the IBEX::Patient property of the object
##
## Parameters: 0 - an IBEX::Patient object
##                 or
##                 an ibex number
##                 or
##                 a hash reference with patient information
##
## Returns: the IBEX::Patient object the property is set to
sub _patient {
  my $self    = shift;
  my $patient = shift;

  if ( defined $patient ) {
    if ( ref $patient eq 'IBEX::Patient' ) {
      $self->{'patient'} = $patient;
    }
    elsif ( ref $patient eq ref {} || $patient =~ /^\d{14}$/ ) {
      require IBEX::Patient;
      $self->{'patient'} = IBEX::Patient->new($patient);
    }
    else {
      die 'patient is not valid';
    }
  }

  return $self->{'patient'};
}

## Method: _remove_current_interface_problems
##
## Purpose: Remove the problems for the patient that came over the interface on this visit
##
## Parameters: None
##
## Returns: None
sub _remove_current_interface_problems {
  my $self = shift;

  my $sql = 'select * from problem_episode where ibex = ? and internal_status = ? and modify_user = ?';
  my $db = $self->_db;
  my $ibex = $self->_patient->ibex();
  my @interface_problems;
  while (my $res = $db->select_rows($sql, $ibex, IBEX::Problem::Episode::STATUS_EXTERNAL(), IBEX::Problem::Episode::SYSTEM_USER())) {
    push @interface_problems, IBEX::Problem::Episode->new($res);
  }
  
  foreach my $interface_problem (@interface_problems) {
    $interface_problem->delete();
  }
  
  return;  
}

1;
