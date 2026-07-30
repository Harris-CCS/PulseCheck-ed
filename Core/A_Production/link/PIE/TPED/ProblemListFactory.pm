##################################################################
## TocuhPoint ProblemListFactory abstraction class that uses IBEX::ProblemList
## This class will create problem entries for a patient using
## the IBEX::Problem::Episode::Interface sub class.  The problem
## data is received either by HL7 2.x or CCD XML format.
##
## public methods
##   new         - creates object
##   create_ccd  - creates CCD problem entries
##   create_hl7  - creates HL7 2.x problem entries
##
## private methods
##   _init           - checks parameters passed into sub new()
##   _parse_hl7_map  - translates HL7 mapping to required parameter name/values
##   _get_parameters - creates the IBEX::Problem::Episode::Interface parameters
##   _problem_entry  - adds, updates or deletes problem entries for patient
##   _handle_episode_entry_exception - Creates STDERR entries and sets error for Log Viewer
##
## test programs
##
## TPED_ProblemListFactory.t
##
package TPED::ProblemListFactory;

use strict;
use base 'TPED';
use Data::Dumper;
use TPED::Exception;
use Scalar::Util qw(blessed);
use IBEX::Problem::Episode::Interface;

## Global constants used for setting return values
## from sub routine calls or for setting object
## properties values
##
use constant {
  'FAIL'        => 0,
  'SUCCESS'     => 1,
  'DELIMITER'   => "\n" . '<BR>&nbsp&nbsp-&nbsp',
  'ERROR_TITLE' => "Problem List failed one or more episode entries\n"
};

## These template id values are defined in the IHE standards.
## Each of these templates refers to a particular type of episode
##
use constant OBSERVATION_TEMPLATE => {
  '2.16.840.1.113883.10.20.1.27'   => 'Problem Action',
  '2.16.840.1.113883.10.20.1.28'   => 'Problem Observation',
  '2.16.840.1.113883.10.20.1.18'   => 'Alert Observation',
  '2.16.840.1.113883.10.20.1.40'   => 'Comments',
  '2.16.840.1.113883.10.20.22.4.4' => 'Problem Observation'
};

## HL7 2.x Supported problem Action codes
##
use constant PROBLEM_ACTIONS => {
  'AD' => 'ADD',
  'CO' => 'CORRECT',
  'DE' => 'DELETE',
  'UP' => 'UPDATE',
};

## This list of keys that should be defined for a insert or update
use constant VALIDATE_PARAMETERS => [
  'problem_name',
  'problem_code',
  'problem_code_system',
  'status_code',
  'status_display'
];

## new() - class instance constructor should use a eval{} to capture $@
##
## parameters
##
##   1. object TPED::ProblemListFactory
##   2. args hash
##     a. patient - ( TPED::Patient )
##     b. mapping
##        i. HIEParser object for CCD
##       ii. hash ref for HL7 which is mapped data values
##
##  returns
##    success - TPED::ProblemListFactory plain object
##    failure - TPED::Exception object or undef
##
sub new {
  my ( $class, %args ) = @_;
  my $self = bless( {}, $class );
  return ( $self->_init( %args ) );
}

## _init() - validates arguments passed to new() and sets properties
##
## parameters
##   1. object TPED::ProblemListFactory
##   2. args hash
##     a. patient - ( TPED::Patient )
##     b. mapping - ( hash ref - either HL7 mapped values or HIEParser object )
##     c. interface_type - ( 'ccd' or 'hl7' )
##
## returns
##   success - 1 boolean constant SUCCESS
##   failure - TPED::Exception object
##
sub _init {
  my ( $self, %args ) = @_;

  unless ( blessed( $args{ 'patient' } ) && $args{ 'patient' }->isa('TPED::Patient') ) {
    die TPED::Exception->new( 'error_message' => __PACKAGE__.'::_init() - parameter patient is not valid TPED::Patient object' );
  }

  if ( $args{ 'interface_type' } =~ /ccd/i ) {
    unless ( blessed( $args{ 'mapping' } ) && $args{ 'mapping' }->isa('TPED::Parse::Document') ) {
      die TPED::Exception->new( 'error_message' => __PACKAGE__.'::_init() - mapping parameter is not valid TPED::Parse::Document object' );
    }
  }
  elsif ( $args{ 'interface_type' } =~ /hl7/i ) {
    unless ( ref $args{ 'mapping' } eq ref {} ) {
      die TPED::Exception->new( 'error_message' => __PACKAGE__.'::_init() - mapping parameter is not valid HL7 hash reference' );
    }
  }
  else {
    die TPED::Exception->new( 'error_message' => __PACKAGE__.'::_init() - parameter interface_type [' . $args{ 'interface_type'} . '] is not valid' );
  }

  ## Add properties to ProblemListFactory object
  ##
  $self->set( %args, 'episode_entry_status' => SUCCESS );

  ## Return class instance object
  ##
  return $self;
}

## adds problem list entries from HL7 hash mapping and patient data
##
## parameters
##   1. object ( TPED::ProblemListFactory )
##
## returns
##  success - boolean 1
##  failure - dies with TPED::Exception object
##
sub create_hl7 {
  my ( $self, %args ) = @_;

  for my $episode ( @{ $self->_parse_hl7_map() } ) {
    ## Check to see if problem action is supported
    ##
    if ( exists PROBLEM_ACTIONS->{ $episode->{ 'actioncode' } } ) {
      $self->set( 'action_code' => $episode->{ 'actioncode' } );
      my $interface_parameters = $self->_get_parameters( 'episode' => $episode, 'patient' => $self->get_patient() );

      if ( $self->_verify_episode( $interface_parameters ) ) {
        unless ( $self->_problem_entry( 'parameters' => $interface_parameters ) ) {
          $self->set( 'episode_entry_status' => FAIL );
        }
      }
    }
  }

  ## Status of episode entries if error throw exception
  ##
  unless( $self->get_episode_entry_status() ) {
    die TPED::Exception->new( 'error_message' => ERROR_TITLE . $self->get_error() );
  }

  return SUCCESS;
}

## adds problem list entries from CCD/CDA mapping and patient data
##
## parameters
##   1. object ( TPED::ProblemListFactory )
##
## returns
##  success - boolean 1
##  failure - dies with TPED::Exception object
##
sub create_ccd {
  my ( $self, %args ) = @_;

  ## TPED::Parse::Document object
  my $document_map = $self->get_mapping();  
  
  ## the document date has an offset, so we need to adjust
  require IBEX::Time;
  my $document_date = IBEX::Time::get_utc_timestamp($document_map->get_header()->[0]->{'effectivetime'}->{'value'});

  for my $problem ( @{ $document_map->get_problems() } ) {
    for my $episode ( @{ $problem->{ 'problem'} } ) {
      ## OBSERVATION_TEMPLATE is a constant list of supported IHE standards
      if ( exists OBSERVATION_TEMPLATE->{ $episode->{ 'problem_template_id' } } ) {
        $episode->{'problem_action_date'} = $document_date;
        ## IBEX::Problem::Episode::Interface parameters hash ref
        my $interface_parameters = $self->_get_parameters( 'episode' => $episode, 'patient' => $self->get_patient() );
        ## verify that there is a problem entry
        if ( $self->_verify_episode( $interface_parameters ) ) {
          unless ( $self->_problem_entry( 'parameters' => $interface_parameters ) ) {
            $self->set( 'episode_entry_status' => FAIL );
          }
        }
      }
    }
  }
  unless( $self->get_episode_entry_status() ) {
    die TPED::Exception->new( 'error_message' => ERROR_TITLE . $self->get_error() );
  }

  return SUCCESS;
}

## converts hl7 mapping to problem list array like CCD/CDA mapping
##
## parameters
##   1. object ( TPED::ProblemListFactory )
##
## returns
##  success - array list of hash references
##  failure - [];
##
sub _parse_hl7_map {
  my ( $self ) = @_;

  my $problem_list = [];

  ## HL7 mapping from ...\modules\Parser.pm, sub map_message()
  ##
  my $hl7_map = $self->get_mapping();

  require IBEX::CodeSystem;
  my %systems_to_oids = (
    'icd9'   => IBEX::CodeSystem->new(IBEX::CodeSystem::ICD9_DIAG())->get_oid(),
    'icd10'  => IBEX::CodeSystem->new(IBEX::CodeSystem::ICD10_DIAG())->get_oid(),
    'snomed' => IBEX::CodeSystem->new(IBEX::CodeSystem::SNOMED())->get_oid(),
    'cdcs'   => IBEX::CodeSystem->new(IBEX::CodeSystem::CUSTOM_DIAGNOSIS())->get_oid(),
  );

  my $options = $self->get_config_options();
  my %code_system_mappings;
  foreach my $code_system (keys %systems_to_oids) {
    foreach my $mapped_code_system (split /\|/, $options->{$code_system . 'codesystems'}->{'val'}) {
      if ( $systems_to_oids{$code_system} =~ /\S/ ) {
        $code_system_mappings{$mapped_code_system} = $systems_to_oids{$code_system};
      }
    }
  }  

  ## Translate HL7 mapping key names to CCD mapping key names
  ## for creating IBEX::Problem::Episode::Interface parameters
  for my $problem_entry (@{$hl7_map->{'problem'}}) {
    ## We want to save the oids for the systems sent in.
    ## If we don't have an oid, just use the value.
    my $problem_code_system = $problem_entry->{'codesource'};
    my $status_code_system = $problem_entry->{'statussource'};
    if (exists $code_system_mappings{$problem_code_system}) {
      $problem_code_system = $code_system_mappings{$problem_code_system};
    }
    if (exists $code_system_mappings{$status_code_system}) {
      $status_code_system = $code_system_mappings{$status_code_system};
    }

    push @{$problem_list}, {
      'actioncode'             => $problem_entry->{'actioncode'},
      'episode_id'             => $problem_entry->{'instanceid'},
      'problem_action_date'    => $problem_entry->{'actiondate'},
      'problem_code'           => $problem_entry->{'code'},
      'problem_resolved_date'  => $problem_entry->{'resolutiondate'},
      'problem_comment'        => $problem_entry->{'comment'},
      'problem_onset_date'     => $problem_entry->{'onsetdate'},
      'problem_description'    => $problem_entry->{'description'},
      'problem_code_system'    => $problem_code_system,
      'episode_status_code'    => $problem_entry->{'statuscode'},
      'episode_status_display' => $problem_entry->{'statusdesc'},
      'episode_status_system'  => $status_code_system,
    };
  }

  return $problem_list;
}

## creates IBEX::Problem::Episode::Interface pararameters
##
## parameters
##   1. object ( TPED::ProblemListFactory )
##   2. args
##     a. patient object ( 'patient' => TPED::Patient )
##     b. episode hash ref ( 'problem' => hash ref )
##       - all mappings from CCD document
##
## returns hash ref
##
sub _get_parameters {
  my ( $self, %args ) = @_;

  my $episode = $args{'episode'}; ## HASH ref episode mappings from CCD
  my $patient = $args{'patient'}; ## TPED::Patient Object

  ## Build IBEX::Problem::Episode::Interface HASH parameters
  ##
  my $parameters = {
                    'site'                => $patient->get_site(),
                    'comment'             => $episode->{'problem_comment'},
                    'external_id'         => $episode->{'episode_id'},
                    'onset_date'          => ( $episode->{'problem_onset_date'} =~ /\S/ ? $episode->{'problem_onset_date'} :  undef ),
                    'action_date'         => ( $episode->{'problem_action_date'} =~ /\S/ ? $episode->{'problem_action_date'} :  undef ),
                    'resolution_date'     => ( $episode->{'problem_resolved_date'} =~ /\S/ ? $episode->{'problem_resolved_date'} :  undef ),
                    'account_number'      => $patient->get_acctnum(),
                    'problem_code'        => $episode->{'problem_code'},
                    'problem_name'        => $episode->{'problem_description'},
                    'status_code'         => $episode->{'episode_status_code'},
                    'status_display'      => $episode->{'episode_status_display'},
                    'status_code_system'  => $episode->{'episode_status_system'},
                    'problem_code_system' => $episode->{'problem_code_system'},
  };

  ## If patient object has the ibex property set then this patient is
  ## currently on the tracking board.  The ibex value has precedence over
  ## account number in the IBEX::Problem::Episode::Interface class.
  ##
  if ( $patient->get_ibex() =~ /\d{14}/ ) {
    $parameters->{ 'ibex' } = $patient->get_ibex();
  }

  return $parameters;
}

## This will add, update or delete a problem episode
##
## parameters
##   1. object ( TPED::ProblemListFactory )
##   2. args hash ref
##     a. key->parameter ( keys defined below)
##         site                    - patients site
##         ibex                    - patients ibex number
##         comment                 - plain text entry comments about episode
##         onset_date              - date problem/episode was last modified
##         status_code             - Vocabulary code SNOMED represents "active, reloved, new episode"
##         external_id             - unique id identifying episode
##         problem_code            - Vocabulary code ( SNOMED, LOINC, ICD9, ... )
##         problem_name            - Description or Name of problem
##         account_number          - Patients account number
##         status_display          - SNOMED code display name e.g.( active, resolved, chronic )
##         resolution_date         - date problem/episode was resolved
##         status_code_system_oid  - Vocabulary system OID Identifier
##         problem_code_system_oid - Vocabulary system OID Identifier
##
## returns ( boolean )
##  1 - success : constant SUCCESS
##  0 - failure : constant FAIL
##
sub _problem_entry {
  my ( $self, %args ) = @_;

  my $action_name  = PROBLEM_ACTIONS->{ $self->get_action_code() } || 'ADD';
  my $return_value = SUCCESS;

  my $interface_episode = IBEX::Problem::Episode::Interface->new( $args{ 'parameters' } );

  if ( $self->get_interface_type() =~ /hl7/i ) {
    if ( $action_name eq 'DELETE' ) {
      unless ( $interface_episode->delete() ) {
        $return_value = FAIL;
      }
    }
    else {
      unless ( $interface_episode->save() ) {
        $return_value = FAIL;
      }
    }
  }
  elsif ( $self->get_interface_type() =~ /ccd/i ) {
    $interface_episode->interface_type( IBEX::Problem::Episode::Interface::CCD() );
    unless ( $interface_episode->save() ) {
      $return_value = FAIL;
    }
  }

  ## Handle episode entry exception
  ##
  unless ( $return_value ) {
    return $self->_handle_episode_entry_exception( 'db_error'           => $interface_episode->has_error(),
                                                   'problem_action'     => $action_name,
                                                   'episode_parameters' => $args{ 'parameters' },
                                                   'warning_message'    => $interface_episode->get_warning_message() );
  }

  ## Boolean return 0 | 1
  ##
  return $return_value;
}

## This will set the error exception and create formatted
## STDERR entries for IBEX::Problem::Episode::Interface
## entry failures
##
## parameters 2
##   1. oject TPED::ProblemListFactory
##   2. hash
##     a. db_error           - boolean 1 | 0
##     b. problem_action     - string ADD, DELETE, UPDATE and only with HL7
##     c. episode_parameters - IBEX::Problem::Episode::Interface entry parameters
##
## no return
##
sub _handle_episode_entry_exception {
  my ( $self, %args ) = @_;

  my $return_value = FAIL;
  my $duplicate_error; ## adds extra info to STDERR

  if ( $args{ 'warning_message' } =~ /\S/ ) {
    $self->set( 'error' => $self->get_error() . DELIMITER . $args{ 'warning_message' } );
  } 
  elsif ( $args{ 'db_error' } ) {
    ## DB error occurred
    $self->set('error' => $self->get_error() . "\n<BR>(" . $args{ 'episode_parameters' }->{ 'problem_name' } . ') ' .
                          'unable to '. lc( $args{ 'problem_action' } ) . ' due to a database error' );
  } 
  else {
    ## Duplicate entries don't report error for web log viewer but
    ## will write discrete error information to STDERR
    ##
    if ( $self->get_interface_type() =~ /hl7/i && $args{ 'problem_action' } eq 'ADD' ) {
      $return_value    = SUCCESS;
      $duplicate_error = '( duplicate entry ) ';
    } 
    else {
      $self->set('error' => $self->get_error() . "\n<BR>(" . $args{ 'episode_parameters' }->{ 'problem_name' } . ') ' .
                            'unable to '. lc( $args{ 'problem_action' } ) . ' due to an unknown error' );
    }
  }

  print STDERR "[". $self->error_time() . "]" . __PACKAGE__ . "::_problem_entry() " . $self->get_interface_type() . " $args{ 'problem_action' } episode failed $duplicate_error\r\n";
  print STDERR "############ Problem Entry parameters ############",Dumper( $args{ 'episode_parameters' } ),"\r\n";

  return $return_value;
}

## _verify_episode - used to make sure there is a problem entry to add or update.
##                   This function will validate the parameters from the constant VALIDATE_PARAMETERS
##                   below prior to attempting a insert or update.
## parameters 2
##   1. oject TPED::ProblemListFactory
##   2. hash - created from _get_parameters() method
##
## returns boolean
##
sub _verify_episode {
  my ( $self, $episode ) = @_;

  my $empty_parameter_count = 0;
  my $valid_parameter_count = scalar(@{VALIDATE_PARAMETERS()});

  for my $parameter ( @ { VALIDATE_PARAMETERS() } ) {
    unless ( $episode->{ $parameter } =~ /\S/ ) {
      $empty_parameter_count++;
    } 
  }

  # if all the fields are empty then return 0 or if the values are populated return 1
  ( $valid_parameter_count == $empty_parameter_count ) ? FAIL() : SUCCESS();
}

1;

__END__
