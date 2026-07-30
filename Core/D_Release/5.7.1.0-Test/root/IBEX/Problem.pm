use strict;

## Package: IBEX::Problem
##
## Purpose: Create a patient problem with episodes
##
## Methods: new
##          add_episode
##          get_code
##          get_code_system
##          get_code_system_oid
##          get_description
##          get_display
##          get_episodes
##          get_name
##
## Tests: IBEX_Problem.t
package IBEX::Problem;

## Method: new
##
## Purpose: create a new IBEX::Problem object
##
## Parameters: 0 - a hash reference with the following required entries:
##                 problem_code        - the structured code fpr the problem
##                 problem_code_system - the ibex..code_system.id for the system of structured code
##                 problem_display     - the "pretty" name
##                 problem_name        - the offical name of the problem
##
## Returns: a new IBEX::Problem object
##
## Notes: The parameters for the hash reference match columns in ibex..problem_episode
##        A new problem has no episodes
sub new {
  my $class = shift;
  my $data  = shift;

  my $self = bless {}, $class;

  die 'problem_name is required' unless exists $data->{'problem_name'};

  ## these properties match up to columns in the database
  foreach my $property (qw(problem_code problem_code_system problem_display problem_name)) {
    if ( exists $data->{$property} ) {
      $self->{$property} = $data->{$property};
    }
  }

  ## default to empty, to avoid any issues of not having episodes somehow
  $self->{'episodes'} = [];

  return $self;
}

## Method: add_episode
##
## Purpose: Adds a new episode to the problem
##
## Parameters: 0 - a hash reference with episode information
##                 or
##                 an IBEX::Problem::Episode object
##
## Returns: The episode that was added
sub add_episode {
  my $self    = shift;
  my $episode = shift;
  unless (UNIVERSAL::isa($episode, 'IBEX::Problem::Episode')) {
    require IBEX::Problem::Episode;
    $episode = IBEX::Problem::Episode->new($episode);
  }
    
  push @{ $self->{'episodes'} }, $episode;

  return $episode;
}

## Method: get_code
##
## Purpose: Get the structured code of the problem
##
## Parameters: None
##
## Returns: The structured code of the problem
sub get_code {
  my $self = shift;

  return $self->{'problem_code'};
}

## Method: get_code_system
##
## Purpose: Get the ibex..code_system.id for the system of the code
##
## Parameters: None
##
## Returns: A number used to identify the code system from the ibex..code_system table
sub get_code_system {
  my $self = shift;

  return $self->{'problem_code_system'};
}

## Method: get_code_system_oid
##
## Purpose: Get the ibex..code_system.oid for the system of the code
##
## Parameters: None
##
## Returns: An oid used to identify the code system
sub get_code_system_oid {
  my $self = shift;

  my $oid = $self->{'problem_code_system_oid'};
  
  ## if we don't have the oid, look it up based on the code system
  if (!$oid && (my $code_system = $self->{'problem_code_system'})) {
    require IBEX::CodeSystem::Searcher;
    $oid = $self->{'problem_code_system_oid'} = IBEX::CodeSystem::Searcher::find_by_id($code_system)->get_oid;
  }

  return $oid; 
}

## Method: get_display
##
## Purpose: Get the display/"pretty" name of the problem
##
## Parameters: None
##
## Returns: The preferred name for displaying the problem
sub get_display {
  my $self = shift;

  return $self->{'problem_display'};
}

## Method: get_episodes
##
## Purpose: Get all of the episodes for the problem
##
## Parameters: None
##
## Returns: An array of the episodes for the problem
sub get_episodes {
  my $self = shift;

  return @{ $self->{'episodes'} };
}

## Method: get_name
##
## Purpose: Get the offical name of the problem
##
## Parameters: None
##
## Returns: The official name of the problem
sub get_name {
  my $self = shift;

  return $self->{'problem_name'};
}

1;
