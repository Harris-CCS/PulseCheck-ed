use strict;

## Package: generic_transfer
##
## Purpose: POE component to monitor PulseCheck queue for trigger files
##          and convert them to XML.
##
## Methods: check_required_fields 
##          convert_to_xml
##          get_files
##          get_ibex
##          patient
##          process_file
##          process_trigger
##          queue
##          sort_files
##          validate
##          _call_convert
##          _load_module
##          _log_configuration
##
## Test: TransferTool_generic_transfer.t

package generic_transfer;

use POE;
use File::Basename;
use Scalar::Util qw(blessed);

use TransferTool::Util qw(is_blank pad_title);

use TransferTool::Constants qw(:all);

use base 'TransferTool::POE::Queue';

# Error messages
use constant {
  ERROR_INVALID_IBEX_NUMBER => 'Invalid IBEX (%s) number',
  ERROR_UNABLE_DELETE_FILE  => 'Unable to delete file %s: %s',
  ERROR_UNABLE_DETERMINE_IBEX =>
      'Unable to determine IBEX number from file %s',
  ERROR_UNABLE_TO_SAVE_TRIGGER_XML =>
      'Unable to save trigger xml to file (%s) because of the following error: %s',
  ERROR_UNABLE_TO_STAGE_FILE =>
      'Unable to create staging trigger file. The PulseCheck trigger file (%s)
      will be reprocessed.',
  ERROR_REQUIRED_FIELD_MISSING => 'Required field (%s) is empty or not
  defined. Required by interface option (%s)',
  ERROR_PATIENT_IS_INACTIVE => 'Patient is Inactive',
};

# Default arguments
use constant DEFAULT_ARGUMENTS =>
    { %{ __PACKAGE__->SUPER::DEFAULT_ARGUMENTS() }, 'patient' => undef, };

# These queue options are required.  When the _verify_queue_options
# method is called,it will fail if one of these is not defined.
# Blank by default, but will be populated by children
use constant REQUIRED_QUEUE_OPTIONS => [ @{ __PACKAGE__->SUPER::REQUIRED_QUEUE_OPTIONS() }, 'directory' ];

# Settings in the interface options page determine if these fields are
# required or not. Key is the option, value is the patient field that is 
# required. e.g. key: require_medrec, value: medrec
use constant { 
    REQUIRED_FIELDS => {
        'require_medrec' => 'medrec',
        'require_acctnum' => 'acctnum',
    },
};

# These options are required.  If they are not defined,
# the triggerxml_transfer::validate command will fail
use constant REQUIRED_INTERFACE_OPTIONS => 
    [ @{ __PACKAGE__->SUPER::REQUIRED_INTERFACE_OPTIONS() } ];

## Method:  check_required_fields
## Purpose: Check required fields based on interface options.
##          Return errors if specific patient data missing. 
##
## Parameters: none 
##
## Returns:    Array of errors if any
sub check_required_fields {

  my $self = shift;

  my @req_errors;

  foreach my $field ( keys $self->REQUIRED_FIELDS() ){

    my $field_value = $self->REQUIRED_FIELDS()->{ $field };

    if ( $self->configuration()->option($field) eq YES ) {

        my $patient_field = $self->patient()->get_field( $field_value );

        if( is_blank( $patient_field ) ){

            push @req_errors, { message => sprintf(
                    ERROR_REQUIRED_FIELD_MISSING(), $field_value, $field ) };
        }

    }

  }

  return @req_errors;

}

## Method:  convert_to_xml
## Purpose: Converts the PulseCheck trigger file to
##          XML trigger file that can be processed by Ensemble
##
## Params:  PulseCheck trigger file
## Returns: boolean
sub convert_to_xml {
  my ( $self, $trigger ) = @_;

  # Log Message
  $self->info( $trigger->{ message_id }, 'Converting to trigger XML ...' );

  # Initialize trigger XML module
  my $module = $self->_load_module( $trigger->{ module } );

  # Set Type
  $module->type( $trigger->{ type } );

  # Convert PulseCheck trigger to XML
  my $xml_triggers = $self->_call_convert( $module, $trigger );

  # Display any warnings
  if ( scalar @{ $module->warnings() } ) {
    $self->info( $trigger->{ message_id }, @{ $module->warnings() } );
  }

  # If no XML is defined, an error has occured while converting trigger
  unless ( ref($xml_triggers) eq 'HASH' ) {
    $self->error( $trigger->{ message_id }, @{ $module->errors() } );

    return FAILURE();
  }

  # Log if multiple entries were returned
  if ( keys %{ $xml_triggers } > 1 ) {
    $self->info(
      $trigger->{ message_id },
      sprintf( 'PulseCheck trigger was separated into multiple trigger XML documents: %s.',
        join( ',', sort { $a <=> $b } keys %{ $xml_triggers } ) )
    );
  }

  # Save each XML document.  Process in order of trigger id (hash key)
  foreach my $key ( sort { $a <=> $b } keys %{ $xml_triggers } ) {

    # Create XML trigger filename
    my $filename = sprintf( '%s\%d.xml', $self->trigger_directory(), $key );

    # Log information about original trigger file if trigger id
    # does not match message id
    if ( $key != $trigger->{ message_id } ) {
      $self->info(
        $key,
        sprintf(
          'PulseCheck trigger: %s - %d',
          basename( $trigger->{ stage_file } ),
          $trigger->{ message_id }
        )
      );
    }
    $self->info( $key,
      sprintf( 'Saving XML Trigger file %s', basename($filename) ) );

    # Save XML to file
    my $fh;
    unless ( open( $fh, '>', $filename ) ) {
      $self->error(
        $key,
        { message =>
              sprintf( ERROR_UNABLE_TO_SAVE_TRIGGER_XML(), basename($filename), $! )
        }
      );
    }
    print $fh $xml_triggers->{ $key };
    close $fh;
  }

  return SUCCESS();
}

## Method:  get_ibex
## Purpose: Retrieve the patient's IBEX number from
##          the PulseCheck trigger file
##
## Params:  filename
##          regex to find IBEX
## Returns: IBEX number
sub get_ibex {
  my ( $self, $filename, $regex ) = @_;

  # Match legacy filename
  if ( $filename =~ /_(\d{14})$/ ) {
    return $1;
  }
  
  # Match if regex group is defined in trigger regex
  if (defined $regex && $filename =~ $regex) {
    my $ibex = $1;
    return $ibex if defined $ibex && $ibex =~ /^\d{14}$/;
  }

  return;
}

## Method:  get_files
## Purpose: Search directory for files that match
##          file regular expression.  The matches
##          are sorted before they are returned.
##
## Params:  0: directory path
##
## Returns: Matching files (arrayref)
sub get_files {
  my ( $self, $directory ) = @_;

  # Get Regular expression
  my $triggers = $self->configuration()->triggers();

  my $matches = {};
  opendir( my $dh, $directory )
      || die "can't opendir " . $directory . ": $!";
  while ( defined( my $filename = readdir($dh) ) ) {
    next if $filename =~ /^\.\.?$/;    # Skip . and ..

    # Next if not a normal file
    my $full_path = sprintf( '%s\%s', $directory, $filename );
    next unless -f $full_path;

    # Loop through each trigger type until
    # a match is found
    foreach my $trigger_name ( keys %{ $triggers } ) {
      my $trigger = $triggers->{ $trigger_name };
      next unless $filename =~ $trigger->{ compiled_regex };

      # Initialize priority array
      my $priority = $trigger->{ priority };
      unless ( defined $matches->{ $priority } ) {
        $matches->{ $priority } = [];
      }

      # Add match to priority array
      push @{ $matches->{ $priority } },
          {
        filename => $full_path,
        module   => $trigger->{ module },
        type     => $self->configuration()->option($trigger_name),
        regex    => $trigger->{ compiled_regex },
          };

      last;
    }
  }
  closedir($dh);

  return $self->sort_files($matches);
}

## Method: patient
## Purpose: IBEX::Patient object to retrieve patient
##          data use to populate trigger XML.
##
## Params:  IBEX::Patient
## Returns: IBEX::Patient
sub patient {
  my ( $self, $patient ) = @_;

  if ( defined $patient ) {
    if ( blessed($patient) ne 'IBEX::Patient' ) {
      die ERROR_DB_NOT_IBEX_PATIENT();
    }
    $self->{ 'patient' } = $patient;
  }

  return $self->{ 'patient' };
}

## Method:  sort_files
## Purpose: Sorts a list of files by last
##          modified date.
##
## Params:  0: array of file paths
##
## Returns: Sorted list of files
sub sort_files {
  my ( $self, $matches ) = @_;

  my @sorted;

  foreach my $key ( sort keys %{ $matches } ) {
    push @sorted,
        sort { -M $b->{ filename } <=> -M $a->{ filename } }
        @{ $matches->{ $key } };
  }

  return \@sorted;
}

## Method:  process_file
## Purpose: Process PulseCheck trigger file
##
## Parameters: 0: POE Heap (hashref)
##             1: PulseCheck trigger file
##
## Returns:    Nothing
sub process_file {
  my ( $self, $kernel, $heap, $trigger ) = @_[ OBJECT, KERNEL, HEAP, ARG0 ];

  # Log message
  $self->log( sprintf( "Processing file %s", $trigger->{ filename } ) );
  
  # Reset errors
  my @errors;
  
  if (defined (my $error = $self->process_trigger($heap, $trigger) )) {
     push @errors, { message => $error };
  }

  # Check required fields from interface options
  push @errors, $self->check_required_fields();
    
  # Move file from PulseCheck queue to staging directory
  $trigger->{ stage_file } = $self->stage_file($trigger);
  
  # Continue processing if no errors have been found
  if ( @errors == 0 ) {

    if (! defined $trigger->{ stage_file }) {
      $self->error( $trigger->{ message_id },
        sprintf( ERROR_UNABLE_TO_STAGE_FILE(), basename( $trigger->{ filename } )));  
    } else {

    my $filetype = "";
    if ($trigger->{ filename } eq $trigger->{ stage_file }) {
      $filetype = "staging";

      # If we're processing a staging file, it means that a missing
      # acctnum or medrec was finally entered, allowing processing 
      # of this staging file to proceed. However, one or both were missing
      # when the create_message_id() call originally created the
      # touchpoint.pie_hl7_log record identified by message_id.
      # Update this touchpoint.pie_hl7_log record to include the
      # newly entered acctnum & medrec so that they will display
      # on the PulseCheck TouchPoint log.

      $self->update_staging_file_pie_hl7_log_entry($trigger->{ message_id });
    }
    else {
      $filetype = "trigger";
    }
	  $self->info($trigger->{ message_id },
        sprintf( 'Processing PulseCheck %s file %s', $filetype, basename( $trigger->{ filename } ) ));

      # Create Trigger XML
      if ( $self->convert_to_xml($trigger) == SUCCESS() ) {

        # delete the stage file heap variable if it exists
        if ( exists $heap->{ message_ids }->{ $trigger->{ stage_file } } ) {
          $self->log(sprintf ( 'Conversion to XML successful; deleting heap->{ message_ids}->{ %s }', $trigger->{ stage_file } ) );
          delete $heap->{ message_ids }->{ $trigger->{ stage_file } };
        }

        # Remove stage file if XML is successful
        unless ( unlink( $trigger->{ stage_file } ) ) {
          $self->error(
            $trigger->{ message_id },
            sprintf( ERROR_UNABLE_DELETE_FILE(), $trigger->{ stage_file }, $! )
          );
        }
      } else {

            # Move trigger file to errors directory
            $self->error( $trigger->{ message_id }, 'Moving file to errors directory.  See error log for futher details.' );
            unless ( $self->move_to_errors_directory( $trigger->{ stage_file }, $trigger->{ message_id } ) ) {
            $self->error( $trigger->{ message_id },
                'Unable to move file from staging folder.  This file must be removed manually before trigger processing can continue.'
            );  
            }
      }
    }

  } else { # errors found; see if they are only that required fields are missing

    my $message_id;
    if (defined $trigger->{ message_id }) {
      $message_id = $trigger->{ message_id };
    }
    elsif (defined $heap->{ message_ids }->{ $trigger->{ stage_file }}) {
      $message_id = $heap->{ message_ids }->{ $trigger->{ stage_file }} ;
    }
    else {
      $message_id = $self->_create_message_id;
    };

    if ( $self->only_errors_are_missing_required_fields( @errors ) ) {
      
        # don't move this file to errors directory since
        # missing required fields are the only errors;
        # leave file in staging directory where it will be reprocessed
        # until either the required fields have been entered
        # and processing can be completed
        # or the file "ages out" and is deleted
		
        $self->log( "Only errors are missing required fields. See if this is a staging file." );
     
      if ( $trigger->{ filename } eq $trigger->{ stage_file } ) {

        # processing stage file but required fields missing;
        # since this file has been processed before only write
        # errors to log file

        $heap->{ message_ids }->{ $trigger->{ stage_file } } = $message_id;
        $self->log( sprintf( "Processing file %s but missing required field(s). This staging file will be reprocessed.", basename( $trigger->{ filename } ) ) );

      } else {

        # this is not a stage file which indicates that
        # this is the first pass at a trigger file;
        # write errors to both db & stderr log

        $self->error( $message_id, sprintf( "Processing file %s but missing required field(s). This trigger file will be reprocessed.", basename( $trigger->{ filename } ) ) );
        $self->error( $message_id, @errors );
      }
    } else { # there are errors other than missing required fields

      # Output errors
      $self->error( $message_id, @errors );
    
      # Move trigger file (which at this point has already
      # been moved to staging directory) 
      $self->error( $message_id, 'Moving file to errors directory.  See error log for futher details.' );
      unless ( $self->move_to_errors_directory( $trigger->{ stage_file }, $message_id ) ) {
        $self->error( $message_id,
          'Unable to move file from staging folder.  This file has to be removed manually before trigger processing can continue.'
        );  
      }
    }

  }

  # Process remaining files.  If no files remain, schedule next check_queue
  if ( defined $heap->{ files } && scalar @{ $heap->{ files } } ) {
    $kernel->yield( 'process_file', shift @{ $heap->{ files } } );
  }
  else {

    # Schedule next check
    $kernel->delay(
      check_queue => $self->configuration()->option('interval') );
  }

}

## Method:  update_staging_file_pie_hl7_log_entry
## Purpose: Returns true if missing required fields are the
##          only errors found, false otherwise.
##
## Parameters: 1: error hashref
##
## Returns:    error message
sub update_staging_file_pie_hl7_log_entry {
  my ($self, $message_id) = @_;

  my  $query =  "UPDATE touchpoint.dbo.pie_hl7_log SET ";
      $query .= " patient_medrec = ? ";
      $query .= " , patient_acctnum = ? ";
      $query .= " WHERE message_id = ? ";

  my @query_args;
  push @query_args, $self->patient()->get_field('medrec');
  push @query_args, $self->patient()->get_field('acctnum');
  push @query_args, $message_id;

  unless ( $self->db()->execute($query,
                                $self->patient()->get_field('medrec'),
                                $self->patient()->get_field('acctnum'),
                                $message_id  ) ) {
  die sprintf(
        TransferTool::Logger::ERROR_LOG_MESSAGE_SQL_ERROR(),
        $query,
        @query_args,
        $self->db()->error()
      );
  }
}

## Method:  only_errors_are_missing_required_fields
## Purpose: Returns true if missing required fields are the
##          only errors found, false otherwise.
##
## Parameters: 1: error hashref
##
## Returns:    error message
sub only_errors_are_missing_required_fields {
  my ($self, @errors) = @_;

  my $missing_required_fields_count = 0;

  if ( scalar(@errors) == 0 ) {
    return( FALSE() );
  }

  foreach my $href (@errors) {
    $self->log("error_string = '$href->{ message }'");
    if ($href->{ message } =~ /^Required field/) {
      ++$missing_required_fields_count;
    }
  }

  $self->log("missing_required_fields_count = $missing_required_fields_count\tnumber of errors = " . scalar(@errors));
  $missing_required_fields_count == scalar( @errors ) ? return( TRUE() ) : return( FALSE() );

}

## Method:  process_trigger
## Purpose: Responsible for preliminary processing of the trigger
##         (setup message id, check initial values, etc ...)
##         If successful, it returns null.  In the event of a
##         an error, an error message is returned.
##
## Parameters: 1: PulseCheck trigger hashref
##
## Returns:    error message
sub process_trigger {
  my ( $self, $heap, $trigger ) = @_;
  
  # Get IBEX number from trigger filename and load patient data
  my $ibex = $self->get_ibex( basename($trigger->{ filename }), $trigger->{ regex } );
  unless(defined $ibex) {
    return sprintf( ERROR_UNABLE_DETERMINE_IBEX(), basename( $trigger->{ filename } ) );
  }
  
  unless ( defined $self->patient()->load($ibex) ) {
    return sprintf( ERROR_INVALID_IBEX_NUMBER(), $ibex );
  }

  # Add initial entry to touchpoint.pie_hl7_log
  # Use absolute value for site in case of negative value (indicating an inactive patient)
  # create a new message id unless this is a staging file being reprocessed
  #
  # NOTE: $trigger->{ stage_file } has not yet been set when process_trigger()
  #   is called. However, the value of $trigger->{ filename } 
  #   IS EQUIVALENT TO $trigger->{ stage_file } if we are reprocessing
  #   a staging file; this is why $heap->{ $trigger->{ filename } } can
  #   be used to see if there is an existing message id under which
  #   we should log messages related to the reprocessing of a staging file.
  #
  $trigger->{ message_id } = defined $heap->{ message_ids }->{ $trigger->{ filename } }  ?  $heap->{ message_ids }->{ $trigger->{ filename } }  :  $self->logger()->create_message_id(
    { 'site'            => abs( $self->patient()->get_field('site') ), 
      'path'            => $self->alias(),
      'instance_id'     => $self->instance(),
      'patient_fname'   => $self->patient()->get_field('fname'),
      'patient_lname'   => $self->patient()->get_field('lname'),
      'patient_mname'   => $self->patient()->get_field('mname'),
      'patient_medrec'  => $self->patient()->get_field('medrec'),
      'patient_acctnum' => $self->patient()->get_field('acctnum'),
      'patient_dob'     => $self->patient()->get_field('dob'),
    }
  );
  
  # Ensure patient is active
  if( $self->patient()->get_field('site') < 0 ){
    return ERROR_PATIENT_IS_INACTIVE();
  }
  
  return;
}

## Method:  queue
## Purpose: The directory that will be searched when
##          TransferTool::POE::Queue::check_queue is called
##
## Parameters: none
## Returns:    The configuration option 'directory'
sub queue {
  my $self = shift;

  return $self->configuration()->queue('directory');

}

## Method:  validate
## Purpose: Verifies interface has all required values defined
##          and correctly configured.  If any value is not defined,
##          correctly, an error message will be added to the
##          generic_transfer::errors() array
## Params:  None
## Returns: boolean
sub validate {
  my ($self) = shift;

  # Call parent load first
  my $result = $self->SUPER::validate();
  if ( $result == SUCCESS() ) {

    # Load Patient (if not already defined)
    if ( !defined $self->patient() ) {
      $self->patient( IBEX::Patient->new( db => $self->db() ) );
    }

  }

  return $result;
}

## Method:  _call_convert
## Purpose: Calls the $module->convert method.  This method can
##          be overridden to allow different parameters
## Params:  1: module
##          2: trigger hashref
##
## Returns: xml trigger hashref
sub _call_convert {
  my ($self, $module, $trigger) = @_;
  
  # Convert PulseCheck trigger to XML
  return $module->convert(
    patient            => $self->patient(),
    pulsecheck_trigger => $trigger->{ stage_file },
    message_id         => $trigger->{ message_id },
  );
  
}

## Method:  _load_module
## Purpose: Will load the module and initialize an object.  If
##          the module has already been loaded, it will use
##          a cached version
## Params:  0: module name
## Returns: object
sub _load_module {
  my ( $self, $module_name ) = @_;

  # Initialize trigger_modules
  if ( !defined $self->{ _load_module } ) {
    $self->{ _load_module } = {};
  }

  # Create module object
  if ( !defined $self->{ _load_module }->{ $module_name } ) {
    eval "require $module_name";
    $self->{ _load_module }->{ $module_name } = $module_name->new(
      db       => $self->db(),
      logger   => $self->logger(),
      alias    => $self->alias(),
      instance => $self->instance()
    );
  }

  return $self->{ _load_module }->{ $module_name };
}

## Method:  _log_configuration
## Purpose: Print the current queue configuration to
##          the log file.
##
## Params:  None
## Returns: None
sub _log_configuration {
  my $self = shift;

  return unless defined $self->configuration();

  $self->SUPER::_log_configuration();

  $self->log(
    pad_title( 'TRIGGERS ' . $self->configuration()->name(), '60', '#' ) );

  my $triggers = $self->configuration()->triggers();
  foreach my $trigger_name ( sort keys %{ $triggers } ) {
    my $trigger = $triggers->{ $trigger_name };
    $self->log(
      sprintf( '%s - priority %s', $trigger_name, $trigger->{ priority } ) );
    $self->log(
      sprintf(
        '%s - file_regex: %s',
        $trigger_name, $trigger->{ file_regex }
      )
    );
    $self->log(
      sprintf( '%s - module: %s', $trigger_name, $trigger->{ module } ) );
  }

}

1;
