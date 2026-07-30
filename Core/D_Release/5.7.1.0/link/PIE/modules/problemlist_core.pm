## problemlist_core class is designed to process problem list HL7 messages.
##
## public methods
##   new()             - package constructor, returns object 
##   process_message() - main method invoked by caller to process HL7 message
##
## private methods
##                      _add_logger_title_info() - adds the initial title entry for log viewing
##                           _get_patient_ibex() - returns a patients ibex based on their account number
##     _get_problem_and_comment_mapping_values() - returns a hash ref of comment segment map values and segment name values
##                      _order_problem_entries() - will order the problem mapping array in the order of Add, Update, Delete
##                       _process_problem_list() - calls TPED::ProblemListFactory and processes problem entries
##                    _update_problem_comments() - updates mapped problem segments comment fields with values from comment segments 
##                           _validate_message() - validates message event i.e. PC1, PC2, PC3
##
## Test Programs
##  problemlist_core.t
## 
package problemlist_core;

use strict;
use corelib;
use TPED::DB;
use libcore01;
use Data::Dumper;
use TPED::Patient;
use Scalar::Util qw(blessed);
use TPED::ProblemListFactory;
use base qw(PIE::CORELIBS);

use constant {
  ## Boolean return codes
  ##
  ON                => 1,
  OFF               => 0,
  BLANK             => q{},
  FAILURE           => 0,
  SUCCESS           => 1,
  TRACE_PACKAGE     => 'Pie_Trace',
  INTERFACE_TYPE    => 'hl7',
  CARRIAGE_RETURN   => chr(13),
  COMMENT_DELIMITER => ', ',

  ## Used for measuring segment title length which is 3 i.e. NTE, PRB
  ##
  SEGMENT_TITLE_LENGTH => 3,

  ## Used as the initial start for the amount of comment segments fields
  ##
  COMMENT_FIELDS_START => 0,

  ## Mapping values used for linking and concatenating linked comment segments with problem segments
  ##
  MAPPED_PROBLEM_SEGMENT_COMMENT      => '@problem.comment',
  MAPPED_PROBLEM_COMMENT_SEGMENT_LINK => 'linked.problemcomments',

  ## Problem action codes and sort order add, update, delete
  ##
  ADD_PROBLEM    => 'AD',
  UPDATE_PROBLEM => 'UP',
  DELETE_PROBLEM => 'DE',
};

## new() - used to create the problemlist_core() class instance
##
## parameters - 3
##   1. class - problemlist_core
##   2. paths - paths hash to all file locations
##
## returns
##   success - problemlist_core object
##   failure - undef
##
sub new {
  my ( $class, $paths) = @_;
  my $self = bless( {}, $class );

  require $paths->{ 'local_root' } . "root\\" . 'lib02.ibx';	
  require $paths->{ 'local_root' } . "root\\" . 'lib12.ibx';

  if ( blessed( $self ) && $self->isa( __PACKAGE__ ) ) {
    return $self;
  }
  
  return undef;
}

## process_message() - checks message type, logs messages, main method from caller i.e. pie.ibx::session_process()
##
## parameters - 2
##  1. object - problemlist_core instance
##  2. hash   - POE Session heap, hash ref
##
## no return
##
sub process_message {
  my ( $self, $heap ) = @_;
  
  $self->{options}    = $heap->{options};  
  $self->{'msh_site'} = $heap->{'msh_site'};
  $self->{fields}     = $heap->{message}->{mapped};		 
  
  $self->{__PACKAGE__} = __PACKAGE__; 
  $self->{site_match} = 'N';
  
  ## Set local trace variables
  ##
  my ( $trace_enabled, $trace_object );

  if ( exists $heap->{ 'msgtrace' }->{ 'trace_on' }
     && $heap->{ 'msgtrace' }->{ 'trace_on' } ) {
       $trace_enabled = ON();
       $trace_object  = $heap->{ 'msgtrace' };
       $trace_object->{ 'dump_opts_fields' }->();
  }

  ## Mapped values from HL7 segments created in a hash from the map rules in n.xml  
  ##
  my $message_id             = $heap->{ 'message_id' } || $heap->{ 'message id' };
  my $mapped_fields          = $heap->{ 'message' }->{ 'mapped' };         ## all map rule values ##
  my $database_handle        = $heap->{ 'dbh' } || TPED::DB->new();
  my $message_map_type       = $mapped_fields->{ 'message' }->{ 'type' };  ## PPR ##
  my $message_map_event_type = $mapped_fields->{ 'message' }->{ 'event' }; ## PC1, PC2, PC3 ##

  ## check for message type match i.e. PPR against MSH field 9 mapping and event PC1, PC2, ...
  ##
  unless( $self->_validate_message(
                                    'message_id'           => $message_id,
                                    'log_handle'           => $heap->{ 'logger' },
                                    'map_message_event'    => $message_map_event_type,
                                    'option_message_event' => $heap->{ 'options' }->{ 'messageeventtypes' }->{ 'val' } ) ) {
    return;
  }

  ## Create title entry in log viewer with patient and message information
  ##
  $self->_add_logger_title_info(
                                'message_event' => $message_map_event_type,
                                'message_type'  => $message_map_type,
                                'config_path'   => $heap->{ 'path' },
                                'message_id'    => $message_id,
                                'log_handle'    => $heap->{ 'logger' },
                                'patient'       => $mapped_fields->{ 'patient' },
                               );
                               
	$self->process_options();  
  ## Make sure there is a patient account number otherwise do not process
  ##
  unless ( $mapped_fields->{ 'patient'}->{ 'acctnum' } =~ /\S/ ) {
    $heap->{ 'logger' }->add_info( $message_id, 'PE_111', "Unable to process, patient's account number missing" );
    return;
  }
   
  if ( $self->{site_match} eq 'N' ) {
		$heap->{ 'logger' }->add_info($message_id,
					  'PE_31',
					  $self->{fields}->{'message'}->{'facility'}
		);
		$heap->{ 'logger' }->add_info($message_id,
					  'PE_20',
					  $self->{siteconf}->{'name'}
		);

		$trace_object->{ 'add' }->( 'PIE_ERROR_INVALID_SITE: '.$self->{fields}->{'message'}->{'facility'},
					 'PIE_ERROR_DEFAULT_SITE: '.$self->{siteconf}->{'name'}
		) if ( $trace_enabled );
	}
	
  my $parsed_map_values = $self->_get_problem_and_comment_mapping_values( 
                                                                          'config_path' => $heap->{ 'path' },
                                                                          'map_rules'   => $heap->{ 'map rules' }
                                                                        );

  ## Update the mapped problem segments comment field values
  ##
  my $comments_updated = OFF();
  if ( $parsed_map_values ) {
    $comments_updated = $self->_update_problem_comments( 
                                                        'subcomponent_delimiter' => $heap->{ 'message' }->{ 'delimiters' }->{ 'subcomponent' },
                                                        'problem_segment_name'   => $parsed_map_values->{ 'problem_segment_name' }, 
                                                        'comment_segment_name'   => $parsed_map_values->{ 'comment_segment_name' }, 
                                                        'comment_subcomponent'   => $parsed_map_values->{ 'comment_subcomponent' },
                                                        'component_delimiter'    => $heap->{ 'message' }->{ 'delimiters' }->{ 'component' },
                                                        'comment_component'      => $parsed_map_values->{ 'comment_component' },
                                                        'problem_map_list'       => $mapped_fields->{ 'problem' },
                                                        'field_delimiter'        => $heap->{ 'message' }->{ 'delimiters' }->{ 'field' },
                                                        'comment_field'          => $parsed_map_values->{ 'comment_field' },
                                                        'hl7_message'            => $heap->{ 'message' }->{ 'raw' }
                                                       );
  }

  ## Sort the problem mappings in the order of ADD, UPDATE, DELETE
  ##
  $mapped_fields->{ 'problem' } = $self->_order_problem_entries( 'message_map'  => $mapped_fields );

  ## Tracing add comment list info and problem mapping 
  ##
  if ( $trace_enabled ) {
    my $trace_message  = 'Problem mapped fields' . ( $comments_updated ? '' : ' NOT' ) . ' updated' . "\n" . Dumper( $mapped_fields->{ 'problem' } );
    $trace_object->{ 'add' }->( $trace_message );
    $trace_object->{ 'write' }->( (caller(0))[1..3] );
  }

  ## Process problem entries
  ##
  unless ( $self->_process_problem_list(
                                         'account_number' => $mapped_fields->{ 'patient'}->{ 'acctnum' },
                                         'message_id'     => $message_id,
                                         'log_handle'     => $heap->{ 'logger' },
                                         'mapping'        => $mapped_fields,
                                         'options'        => $heap->{ 'options' },
                                         'site'           => $heap->{ 'msh_site' },
                                         'dbh'            => $database_handle
                                       ) ) {
    print STDERR '[' . corelib::errortime() . '] - ' . __PACKAGE__."::process_message() Failed problem list entry\r\n";
  }

  return;
}

## _add_logger_title_info - adds the patient and message info for the log viewer
## 
## parameters - 2
##  1. object - problemlist_core instance
##  2. hash - 2 key/value pairs
##   a. patient     => hash ref of patient information 
##   b. message     => hash ref of message info
##   c. message_id  => value identifies entry in log viewer
##   d. config_path => value identifies interface from n.xml
##   e. log_handle  => Logger instance
## 
## no return
## 
sub _add_logger_title_info {
  my ( $self, %args ) = @_;

  my $patient_log_entry = {
    'patient_fname'   => $args{ 'patient' }->{ 'fname' },
    'patient_lname'   => $args{ 'patient' }->{ 'lname' },
    'patient_mname'   => $args{ 'patient' }->{ 'mname' },
    'patient_medrec'  => $args{ 'patient' }->{ 'medrec' },
    'patient_acctnum' => $args{ 'patient' }->{ 'acctnum' },
    'patient_dob'     => $args{ 'patient' }->{ 'dob' },
    'message_type'    => $args{ 'message_type' },
    'message_event'   => $args{ 'message_event' }
  };

  ## Add entry to pie_info_log
  ## 
  $args{ 'log_handle' }->update_hl7( $args{ 'message_id' }, $args{ 'config_path' }, $patient_log_entry );

  return;
}

## _get_patient_ibex() - Get patient ibex number
##
## parameters 2
##   1. object
##   2. hash - 3 key/value pair
##     a. account_number - patients account number
##     b. site           - patients hospital site
##     c. TPED::DB instance ( database handle )
##
## returns
##  failure - boolean FAIL
##  success - ibex number returned
##
sub _get_patient_ibex {
  my ( $self, %args ) = @_;

  my ( $account_number, $ibex );

  eval { $account_number = $args{ 'dbh' }->exec_sql(
      "SELECT acctnum FROM adt WHERE acctnum = '$args{ 'account_number' }' AND site = '$args{ 'site' }'", 'ibex')->[0]->{ 'acctnum' };
  };

  ## If acctnum is returned then patient is still in triage and no ibex#
  ##
  if ( $@ || $account_number =~ /\S/ ) {
    unless( $account_number =~ /\S/ ) {
      print STDERR '[' . corelib::errortime() . '] - ' . __PACKAGE__."::_get_patient_ibex() Failed [ $@ ]\r\n";
    }
    return FAILURE;
  }

  ## No account_number from query try the pat table for ibex
  ##
  eval { $ibex = $args{ 'dbh' }->exec_sql(
      "SELECT ibex FROM pat WHERE acctnum = '$args{ 'account_number' }' AND site = '$args{ 'site' }'", 'ibex')->[0]->{ 'ibex' };
  };

  if ( $@ ) {
    print STDERR '[' . corelib::errortime() . '] - ' . __PACKAGE__."::_get_patient_ibex() Failed pat query [ $@ ]\r\n";
    return FAILURE;
  }

  ## If ibex is returned then patient is on tracking board
  ##
  if ( $ibex =~ /^\d{14}$/ ) {
    return $ibex;
  }

  ## No ibex from pat table query try the hst table for ibex
  ##
  eval { $ibex = $args{ 'dbh' }->exec_sql(
      "SELECT ibex FROM hst WHERE acctnum = '$args{ 'account_number' }' AND site = '$args{ 'site' }'", 'ibex')->[0]->{ 'ibex' };
  };

  if ( $@ ) {
    print STDERR '[' . corelib::errortime() . '] - ' . __PACKAGE__."::_get_patient_ibex() Failed hst query [ $@ ]\r\n";
    return FAILURE;
  }

  ## If ibex is returned then patient is in archive
  ##
  if ( $ibex =~ /^\d{14}$/ ) {
    return $ibex;
  }

  print STDERR '[' . corelib::errortime() . '] - ' . __PACKAGE__."::_get_patient_ibex() ibex number not returned from pat or hst [ ibex: $ibex ]\r\n";
  return FAILURE;
}

## _get_problem_and_comment_mapping_values - parses the map rules to find the problem comment link segment field, component values
##                                           and also finds the problem segment value to which they are linked.
## parameters - 2
##  1. problemlist_core object 
##  2. hash ( 2 key/value pairs )
##    a. map_rules   => a hash ref of rules from the n.xml 
##    b. config_path => the path value for the interface in the n.xml
##
## returns
##
##   SUCCESS - hash ref with 5 key/values
##     1. problem_segment_name - problems segment name defined in n.xml map rules i.e. PRB 
##     2. comment_field        - comment segment field location 
##     3. comment_segment_name - comment segment linked to problem segment from n.xml i.e. NTE
##     4. comment_component    - comment segment component location
##     5. comment_subcomponent - comment segment sub component location
##
##   FAILURE - undef
##     - failure would indicate that there is no comment mapping associated
##
sub _get_problem_and_comment_mapping_values {
  my ( $self, %args ) = @_;

  ## problem segment is normally 'PRB'
  ##
  my $problem_segment = BLANK();
  
  ## hash ref of NTE comment mapping values that link to PRB segment comment mapped value
  ##
  my $problem_comment_hash = {};

  ## Flag values used to shorten the iteration 
  ##
  my ( $found_segment_flag, $found_segment_link_flag ) = ( 0, 0 );

  ## Iterate through the mapping rules from n.xml 
  ##
  for my $segment ( keys % { $args{ 'map_rules' }->{ $args{ 'config_path' } } } ) {
    for my $rule ( @ { $args{ 'map_rules' }->{ $args{ 'config_path' } }->{ $segment } } ) {

      ## Find the comment segment type usually 'NTE' that is linked to the problem segment from map rules
      ## 
      if ( $found_segment_link_flag != SUCCESS() && $rule->{ 'to' }->{ 'field' } eq MAPPED_PROBLEM_COMMENT_SEGMENT_LINK() ) {
        $found_segment_link_flag = SUCCESS();
        ## $rule->{ 'from' } - is a hash ref of key values, component, subcomponent, segment and field
        ##
        $problem_comment_hash = $rule->{ 'from' };
      }

      ## Find the problem segment type i.e. PRB from map rules
      ## 
      if ( $found_segment_flag != SUCCESS() && $rule->{ 'to' }->{ 'field' } eq MAPPED_PROBLEM_SEGMENT_COMMENT() ) {
        $found_segment_flag = SUCCESS();
        $problem_segment = $segment;
      }
    }
  
    if ( $found_segment_flag == SUCCESS() && $found_segment_link_flag == SUCCESS() ) {
      last;
    }
  }

  ## Minimal requirement for comment segment mapping is the segment title 3 characters and field value is zero
  ## or greater.  If the minimal requirement for comment segments is not valid then the map rule is unmapped.
  ##
  if (  length( $problem_comment_hash->{ 'segment' } ) == SEGMENT_TITLE_LENGTH() 
     && $problem_comment_hash->{ 'field' } >= COMMENT_FIELDS_START() ) { 
       ## return hash ref of mapped segment comment and problem segment comment values 
       ##
       return {
               'problem_segment_name' => $problem_segment,
               'comment_segment_name' => $problem_comment_hash->{ 'segment' },
               'comment_subcomponent' => $problem_comment_hash->{ 'subcomponent' },
               'comment_component'    => $problem_comment_hash->{ 'component' },
               'comment_field'        => $problem_comment_hash->{ 'field' }
              };
  } else {
      return undef;
  }
}

## _order_problem_entries - will order the problem mapping array in the order of Add, Update, Delete
##
## parameters - 2
##  1. object - problemlist_core object
##  2. hash   - 1 key/value pair
##    a. message_map - hash ref of all mapping
##
## returns an array ref of updated problem comment fields and ordered mapping for problems
##
sub _order_problem_entries {
  my ( $self, %args ) = @_;

  my @temp_add    = ();
  my @temp_update = ();
  my @temp_delete = ();

  ## order all entries and store in temp arrays by actioncode
  ##
  for my $problem_entry ( @ { $args{ 'message_map' }->{ 'problem' } } ) {
    ## This will create the sorting of the entries AD, UP, DE
    ##
    if ( $problem_entry->{ 'actioncode' } =~ /${\ADD_PROBLEM}/i ) {
      push @temp_add, $problem_entry;
    } elsif ( $problem_entry->{ 'actioncode' } =~ /${\UPDATE_PROBLEM}/i ) {
        push @temp_update, $problem_entry;
    } elsif ( $problem_entry->{ 'actioncode' } =~ /${\DELETE_PROBLEM}/i ) {
        push @temp_delete, $problem_entry;
    } 
  }

  return [ @temp_add, @temp_update, @temp_delete ];
}

## _process_problem_list() - Process problem entries
##
## parameters 2
##   1. object
##   2. hash - 5 key/value pairs
##     a. account_number - patients account number
##     b. message_id     - Logger message id value
##     c. log_handle     - Logger instance
##     d. mapping        - mapped fields hash ref
##     e. options        - hash ref of options from n.xml 
##     f. site           - patients site
##     g. dbh            - TPED::DB instance ( database handle )
##
## return - boolean
##   FAILURE - 0
##   SUCCESS - 1
##
sub _process_problem_list {
  my ( $self, %args ) = @_;

  ## Get patients ibex number
  ##
  my $patient_ibex = $self->_get_patient_ibex(
                                              'account_number' => $args{ 'account_number' },
                                              'site'           => $args{ 'site' },
                                              'dbh'            => $args{ 'dbh' }
                                             );

  ## Create TPED::Patient object
  ##
  my $tped_patient = TPED::Patient->new(
                                        'acctnum' => $args{ 'account_number' },
                                        'ibex'    => ( $patient_ibex ? $patient_ibex : BLANK() ),
                                        'site'    => $args{ 'site' }
                                       );

  ## Create TPED::ProblemListFactory object 
  ##
  eval {
    my $problem_list = TPED::ProblemListFactory->new(
                                                     'patient'        => $tped_patient,
                                                     'mapping'        => $args{ 'mapping' },
                                                     'config_options' => $args{ 'options' },
                                                     'interface_type' => INTERFACE_TYPE()
                                                    );
    ## Process HL7 problem entries
    ##
    $problem_list->create_hl7();
  };

  ## Check for eval failure
  ##
  if ( $@ ) {
    my $error_message;
    if ( blessed( $@ ) && $@->isa( 'TPED::Exception' ) ) {
      $error_message = $@->error_message;
    } else {
        $error_message = $@;
    }

    ## add 'Error - ' entry to log viewer
    ##
    $args{ 'log_handle' }->add_info( $args{ 'message_id' }, 'PE_111', $error_message );

    return FAILURE;
  }
  return SUCCESS;
}

## _update_problem_comments() - update the problem mapped segments value with comment segment values
##
## parameters - 2
##  1. object - problemlist_core instance
##  2. hash   - 10 key/value pairs
##    1. subcomponent_delimiter - delimits sub component values usually '&'
##    2. problem_segment_name   - problem segment entry names i.e. 'PRB'
##    3. comment_segment_name   - comment segment entry names i.e. 'NTE'
##    4. comment_subcomponent   - numeric value location of sub component 0 or greater
##    5. component_delimiter    - delimits values in a field usually '^'
##    6. comment_component      - numeric value for component in a field 0 or greater
##    7. problem_map_list       - array ref list of hash refs from mapped PRB segments
##    8. field_delimiter        - delimits fields in HL7 segment usually '|'
##    9. comment_field          - numeric value for field in HL7 segment 0 or greater
##   10. hl7_message            - full HL7 message and segments are delimited by hex 0D
## 
## return boolean 
##  SUCCESS - true
##  FAILURE - false
##
sub _update_problem_comments {
  my ( $self, %args ) = @_;

  ## initialize return array and local variables
  ##
  my ( $return_value, $problem_flag, $problem_segment_ctr, @comments ) = ( OFF(), OFF(), -1, () );

  for my $segment ( split/${\CARRIAGE_RETURN()}/, $args{ 'hl7_message' } ) {
    ## Find the problem segment i.e. PRB ...
    ##
    if ( $segment =~ /^$args{ 'problem_segment_name' }/i ) {
      if ( $problem_flag != ON() ) {
        $problem_flag = ON();
      } else {
          ## update problem segment mapping comment field and append new comments from comment segmnts
          ##
          if ( @comments ) {
            $args{ 'problem_map_list' }->[ $problem_segment_ctr ]->{ 'comment' } .= COMMENT_DELIMITER() . join( COMMENT_DELIMITER(), @comments );
            @comments = ();
            $return_value = SUCCESS();
          }
      }
      $problem_segment_ctr++;
      next;
    }

    ## Find the comment segment i.e. NTE and get values
    ##
    if ( $problem_flag == ON() && $segment =~ /^$args{ 'comment_segment_name' }/i ) {
       ## we found a comment segment, get the comment field value
       ##
       my $comment_field_value = ( split/\Q$args{ 'field_delimiter' }/, $segment ) [ $args{ 'comment_field' } ];
       if ( $comment_field_value =~ /\S/ ) {
         if ( $args{ 'comment_component' } ) {
           my $comment_component_value = ( split/\Q$args{ 'component_delimiter' }/, $comment_field_value ) [ $args{ 'comment_component' } ];
           if ( $args{ 'comment_subcomponent' } ) {
              push( @comments, ( split/\Q$args{ 'subcomponent_delimiter' }/, $comment_component_value ) [ $args{ 'comment_subcomponent' } ] . COMMENT_DELIMITER() );
           } else {
                push( @comments, $comment_component_value );
           }
         } else {
             push( @comments, $comment_field_value );
         }
       }
       next;
    }

    ## We found a segment that is not the problem or problem comment segment such as OBX
    ##
    if (   $problem_flag == ON() 
        && $segment !~ /^[$args{ 'comment_segment_name' }|$args{ 'problem_segment_name' }]/i ) {
          ## update problem segment mapping comment field and append new comments from comment segments
          ##
          if ( @comments ) {
            $args{ 'problem_map_list' }->[ $problem_segment_ctr ]->{ 'comment' } .= COMMENT_DELIMITER() . join( COMMENT_DELIMITER(), @comments );
            $return_value = SUCCESS();
          }
          ## reset flag and comment array
          ##
          @comments     = ();
          $problem_flag = OFF();
    }
  }

  ## when iteration ends update problem segment mapping comment field and append new comments from comment segmnts
  ##
  if ( $problem_flag == ON() && @comments ) {
    $args{ 'problem_map_list' }->[ $problem_segment_ctr ]->{ 'comment' } .= COMMENT_DELIMITER() . join( COMMENT_DELIMITER(), @comments );
    $return_value = SUCCESS();
  }

  return $return_value;
}

## _validate_message() - validates message event i.e. PC1, PC2, PC3
##
## parameters - 2
##   1. object
##   2. hash - 4 key/value pairs
##     b. map_message_event    => HL7 message event from field 9 component 2
##     d. option_message_event => option value from n.xml options 'messageeventtypes'
##     e. log_handle    => Logger instance
##     f. message_id    => used by log entry for log viewer
##
## return boolean
##  SUCCESS - true
##  FAILURE - false
##
sub _validate_message {
  my ( $self, %args ) = @_;

  ## this is from field 9 component 1 of the mapping for the MSH segment i.e. PC1, PC2, PC3
  ##
  unless ( $args{ 'option_message_event' } =~ /$args{ 'map_message_event' }/i ) {
    my $error = ' - Invalid message event: ' . $args{ 'map_message_event' };
    $args{ 'log_handle' }->add_info( $args{ 'message_id' }, 'PE_36', $error );
    return FAILURE;
  }

  return SUCCESS;
}

1;
