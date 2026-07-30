use strict;

## Package: TransferTool::POE::Queue
##
## Purpose: POE component to monitor PulseCheck directory for PulseCheck trigger files
##
## Methods: check_queue
##          cleanup_directory
##          configuration
##          create_session
##          errors
##          errors_directory
##          is_file_unlocked
##          move_to_errors_directory
##          shutdown
##          stage_file
##          staging_directory
##          state
##          update_session_info
##          validate
##          _add_error
##          _handle_die
##          _log_configuration
##          _reset_errors
##          _start
##          _verify_directories
##          _verify_options
##          _verify_queue_options
##
## Test: TransferTool_POE_Queue.t

package TransferTool::POE::Queue;

use POE;
use Scalar::Util qw(blessed);
use File::Path qw(make_path);
use File::Copy;
use File::Basename;
use Fcntl qw(:flock);

use IBEX::Patient;
use TransferTool::SessionInfo;
use TransferTool::Util qw(is_blank slurp pad_title);
use TransferTool::Constants qw(:all);

use base 'TransferTool::POE::Base';

use constant {
  # Seconds in a day
  SECONDS_IN_DAY => ( 60 * 60 ) * 24,
  LOCK_TIMEOUT => 60,
};

# Default arguments
use constant DEFAULT_ARGUMENTS => {
  %{ __PACKAGE__->SUPER::DEFAULT_ARGUMENTS() },
  'configuration'     => undef,
  'staging_directory' => undef,
};

# These directories are required besides root and local_root.
# The key is the directory's object property name and the
# value is the description that will be used
# in the error message if it does not exist.
use constant REQUIRED_DIRECTORIES => {
  'cmdqueue'          => 'cmdqueue',
  'staging_directory' => 'staging',
  'trigger_directory' => 'trigger',
  'errors_directory'  => 'trigger errors'
};

# These options are required.  When the _verify_options method
# is called,it will fail if one of these is not defined.
use constant REQUIRED_INTERFACE_OPTIONS =>
    [ 'interval', 'scan_on_startup', 'clean_up' ];
    
# These queue options are required.  When the _verify_queue_options
# method is called,it will fail if one of these is not defined.
# Blank by default, but will be populated by children
use constant REQUIRED_QUEUE_OPTIONS => [ ];

# Error messages
use constant {
  ERROR_INVALID_CONFIGURATION_OBJECT =>
      'Configuration is not a valid TransferTool::Config::Interface object',
  ERROR_MISSING_ROOT       => 'Invalid interface.  Missing IBEX root.',
  ERROR_MISSING_LOCAL_ROOT => 'Invalid interface.  Missing local IBEX root.',
  ERROR_MISSING_INSTANCE   => 'Interface has no instance number defined.',
  ERROR_MISSING_LOGGER     => 'Invalid interface.  Missing TransferTool::Logger.',
  ERROR_MISSING_CONFIGURATION => 'Interface has no configuration defined.',
  ERROR_MISSING_CONFIGURATION_OPTION =>
      "Missing configuration option '%s' which is required.",
  ERROR_MISSING_QUEUE_OPTION =>
      "Missing queue option '%s' which is required.",
  ERROR_INVALID_CLEANUP_DIRECTORY =>
      "Unable to clean up queue directory.  Cannot access directory.",
  ERROR_MISSING_DIRECTORY  => 'Invalid configuration.  Missing %s directory.',
};

## Method:  check_queue
## Purpose: Scan directory for any trigger files.  If matches
##          are found, they will be submitted to the process_file
##          event one by one.  In the case the interface is in the middle
##          of processing files, it will reschedule the scan.
##
## Params:  0: POE Session heap (hashref)
##          1: POE Kernel
## Returns: None
sub check_queue {
  my ( $self, $kernel, $heap ) = @_[ OBJECT, KERNEL, HEAP ];

  # If session is in the middle of processing files (heap contains files),
  # reschedule 'check_queue' event.
  if ( defined $heap->{ files } && scalar @{ $heap->{ files } } ) {
    $kernel->delay(
      check_queue => $self->configuration()->option('interval') );
  }

  # Clean-up stale files
  $self->cleanup_directory(
    $self->queue(),
    $self->configuration()->option('clean_up')
  );

  # Must include the staging directory in the cleanup of stale files
  # since the move to automatic error recovery
  # (see process_file() in c:\ibex\link\PIE\modules\generic_transfer.pm
  # for details)
  $self->cleanup_directory(
    $self->staging_directory(),
    $self->configuration()->option('clean_up')
  );

  # Scan both staging and queue directories for new PulseCheck trigger files.
  # Stage files should be added first
  $heap->{ files } = $self->get_files( $self->staging_directory() );
  push @{ $heap->{ files } }, @{ $self->get_files( $self->queue() ) };
  if ( defined $heap->{ files } && scalar @{ $heap->{ files } } ) {
    $kernel->yield( 'process_file', shift @{ $heap->{ files } } );
  }
  else {
    # No matches found, schedule next scan
    $kernel->delay(
      check_queue => $self->configuration()->option('interval') );
  }
  
  return;
}

## Purpose: Removes old files from directory.  It will remove
##          any file that has a modified date less than the
##          current time minus the 'clean_up' option
##
## Params:  1: directory
##          2: number_of_days
## Returns: None
sub cleanup_directory {
  my ( $self, $directory, $number_of_days ) = @_;
  
  # Verify $number_of_days is defined and is an
  # integer greater than 0
  return if is_blank($number_of_days);
  return if $number_of_days !~ /^\d+$/ || $number_of_days <= 0;

  # Determine the cut-off time for files.  If their last modified date is older,
  # they will be deleted.
  my $expire = time - ( $number_of_days * SECONDS_IN_DAY() );

  if ( opendir( my $dh, $directory ) ) {

    # Loop through files
    while ( defined( my $filename = readdir($dh) ) ) {
      next if $filename =~ /^\.\.?$/;    # Skip . and ..

      # Only process files.
      my $full_path = sprintf( '%s\%s', $directory, $filename );
      next unless -f $full_path;

      # Check Timestamps
      my $timestamp = ( stat($full_path) )[9];
      if ( $timestamp < $expire ) {
        $self->log(
          sprintf( 'Removing file %s as part of directory cleanup',
            $full_path )
        );
        unless ( unlink $full_path ) {
          $self->log(
            sprintf( 'Unable to remove file %s: %s', $full_path, $! ) );
        }
      }
      
    }
    closedir($dh);
    
  } else {
     $self->error( $self->_create_message_id(), ERROR_INVALID_CLEANUP_DIRECTORY() );
  }
  
}

## Method:  configuration
## Purpose: Interface's configuration
##
## Params:  0: TransferTool::Config::Interface (optional)
## Returns: 0: TransferTool::Config::Interface
sub configuration {
  my ( $self, $configuration ) = @_;

  # Save TransferTool::Config::Interface object
  if ( defined $configuration ) {
    if ( blessed($configuration) ne 'TransferTool::Config::Interface' ) {
      die ERROR_INVALID_CONFIGURATION_OBJECT();
    }
    $self->{ configuration } = $configuration;
  }

  return $self->{ configuration };

}

# Method:  create_session
# Purpose: Creates the POE::Session for the interface
#
# Params:  0: none
# Returns: 0: boolean (currently always SUCCESS())
sub create_session {
  my $self = shift;

  POE::Session->create(
    object_states => [
      $self,
      { _start              => '_start',
        check_queue         => 'check_queue',
        shutdown            => 'shutdown',
        update_session_info => 'update_session_info',
        process_file        => 'process_file',
        _handle_die         => '_handle_die',
      },
    ]
  );

  return SUCCESS();
}

## Method:  errors
## Purpose: List of errors that have occured
##
## Params:  None
## Returns: errors
sub errors {
  my $self = shift;

  return defined $self->{ errors } ? $self->{ errors } : [];

}

## Method:  errors_directory
## Purpose: Directory to store trigger files that were not able
##          to process.
##
## Params:  None
## Returns: errors
sub errors_directory {
  my ($self, $errors_directory) = @_;
  
  # Set Root directory
  $self->{ 'errors_directory' } = $errors_directory if defined $errors_directory;

  # If errors_directory is not defined and staging directory is,
  # send default directory path local root/link/pie/link/triggers/XXX_name/errors
  if ( !defined $self->{ 'errors_directory' } ) {

    return unless defined $self->staging_directory();
    return sprintf( '%s\errors', $self->staging_directory );

  }
  
  return $self->{ 'errors_directory' };

}

## Method:  is_file_unlocked
## Purpose: Verfies file is unlocked and is not used for by any other process.
##          If it is locked, it will wait the LOCK_TIMEOUT before returning a failure
##
## Parameters: 0: filename
##             1: message_id
##
## Returns:    boolea
sub is_file_unlocked {
  my ($self, $filename, $message_id ) = @_;
  
  # Wait for file lock
  my $fh;
  unless ( open( $fh, "<",$filename ) ) {
    $self->log(
      sprintf('Unable to open file %s: %s', $filename, $!)
    );
    return FAILURE();
  }
  my $timeout = 0;
  while ( !flock( $fh, LOCK_EX() | LOCK_NB() ) ) {
    sleep 1;
    if ( ++$timeout >= LOCK_TIMEOUT() ) {
      close($fh);
      return FAILURE();
    }
  }
  
  return SUCCESS();
}

## Method:  move_to_errors_directory
## Purpose: Moves trigger file into error directory to be stored
##          for further review.
##
## Parameters: 0: source trigger filename
##             1: message_id
##
## Returns:    boolean
sub move_to_errors_directory {
  my ( $self, $source, $message_id ) = @_;

  # Create target filename
  my $target = sprintf( '%s\%s_%s',
    $self->errors_directory(),
    $self->logger->timestamp('%Y%m%d%H%M%S'),
    basename($source) );
  $self->log(
    sprintf( 'Moving trigger file %s -> %s (%s)', $source, $target, $! ),
    $message_id );

  unless ( move( $source, $target ) ) {
    $self->log(
      sprintf(
        'Unable to move trigger file %s -> %s (%s)',
        $source, $target, $!
      ),
      $message_id
    );
    return FAILURE();
  }

  return SUCCESS();
}

## Method:  shutdown
## Purpose: Shuts down POE session. It removes the any
##          outstanding alarms, clears the heap and
##          remove the session alias.
##
## Parameters: none
## Returns:    none
sub shutdown {
  my ( $self, $kernel, $heap, $session ) =
      @_[ OBJECT, KERNEL, HEAP, SESSION ];

  # Remove alarms
  my @removed_alarms = $kernel->alarm_remove_all();

  # Update session info
  $self->state( TransferTool::SessionInfo::STOPPED() );
  $kernel->call( $session, 'update_session_info' );

  # Remove files from internal queue
  delete $heap->{ files };

  # clear your alias
  my $result = $kernel->alias_remove( $self->alias() );

  # Update status
  $self->info(
    $self->_create_message_id(),
    { message => sprintf(
        "Interface %s (%s) has stopped.",
        $self->configuration()->description(),
        $self->configuration()->name()
      )
    }
  );

  # Clear _handle_die event
  $kernel->sig('DIE');

  return SUCCESS();

}

## Method:  stage_file
## Purpose: Stage pulsecheck trigger file by moving it from
##          it's queue to the staging directory preventing
##          any updates to the trigger file
##
## Parameters: 0: message id
##             1: Pulsecheck trigger file
## Returns:    staged filename
sub stage_file {
  my ( $self, $trigger ) = @_;

  my $source = $trigger->{ filename };
  my $target = sprintf( '%s\%s', $self->staging_directory(), basename( $trigger->{ filename } ) );
  
  # return trigger file if names match.  This is a staging file being reprocessed
  if ($source eq $target) {
    return $source;
  }
  
  unless ($self->is_file_unlocked( $source, $trigger->{ message_id })) {
    $self->error( $trigger->{ message_id }, sprintf( 'Unable to process PulseCheck Trigger file %s.  It is locked by another process.' ) );
    return; 
  }
  
  # Do not overwrite an existing file
  if (-e $target) {
    $self->log(
      sprintf(
        'Unable to move trigger file.  An existing staging file %s already exists.',
        $target ), $trigger->{ message_id }
    );
    return;
  }
  
  $self->log( sprintf ('Moving Pulsecheck trigger file %s to %s', $source, $target, $trigger->{ message_id }) );
  unless ( move( $source, $target ) ) {
    $self->log(
      sprintf(
        'Unable to move trigger file %s -> %s (%s)',
        $source, $target, $!
      ), $trigger->{ message_id }
    );
    return;
  }

  return $target;

}

## Method:  staging_directory
## Purpose: Interface staging directory. Trigger files are
##          temporarily moved here to prevent any changes while
##          it is being processed.  The default path is
##          local root/link/pie/link/triggers/XXX_{queue_name}
##
## Parameters: 0: staging directory
## Returns:    local root directory path
sub staging_directory {
  my ( $self, $staging ) = @_;

  # Set Root directory
  $self->{ 'staging' } = $staging if defined $staging;

  # If staging is not defined, send default directory path
  # local root/link/pie/link/triggers/XXX_name
  if ( !defined $self->{ 'staging' } ) {

    return unless defined $self->local_root();
    return unless defined $self->instance();
    return unless defined $self->configuration();
    return unless defined $self->configuration()->name();

    return sprintf( '%s\link\pie\link\triggers\%03d_%s',
      $self->local_root(), $self->instance(),
      $self->configuration()->name() );

  }

  return $self->{ 'staging' };

}

## Method:  state
## Purpose: Queue session state.  The state is a boolean
##          value
##
## Params:  boolean (0:STOPPED or 1:STARTED)
## Returns: boolean (TransferTool::Constants::STOPPED or TransferTool::Constants::STARTED)
sub state {
  my ( $self, $state ) = @_;

  $self->{ state } = $state if defined $state;

  return $self->{ state };
}

## Method:  update_session_info
## Purpose: Update interface's session information.  This information
##          is used by ibex68.ibx to display the interfaces
##          current state.
##
## Params:  POE Session heap (hashref)
## Returns: None
sub update_session_info {
  my ( $self, $heap ) = @_[ OBJECT, HEAP ];

  # Create session info
  if ( !defined $heap->{ session_info } ) {
    $heap->{ session_info } = TransferTool::SessionInfo->new(
      'active'             => $self->configuration()->active(),
      'active_description' => $self->configuration()->description(),
      'alias'              => $self->configuration()->name(),
      'code'               => $self->configuration()->code(),
      'description'        => $self->configuration()->description(),
      'directory'          => $self->cmdqueue(),
      'instance'           => $self->instance(),
      'module'             => $self->configuration()->module(),
      'product'            => $self->configuration()->product(),
    );
  }

  # Update interface's session information
  $heap->{ session_info }->state( $self->state() );

  # Save interface's session information
  $heap->{ session_info }->save();
}

# Method:  validate
# Purpose: Verifies interface has all required values defined
#          and correctly configured.  If any value is not defined,
#          correctly, an error message will be added to the
#          generic_transfer::errors() array
# Params:  None
# Returns: boolean
sub validate {
  my $self = shift;

  # Reset errors
  $self->_reset_errors();
  
  # Verify logger is defined
  if (! defined $self->logger() ) {
    $self->_add_error( ERROR_MISSING_LOGGER() );
  }

  # Check root and local root
  if ( !defined $self->root() ) {
    $self->_add_error( ERROR_MISSING_ROOT() );
  }
  if ( !defined $self->local_root() ) {
    $self->_add_error( ERROR_MISSING_LOCAL_ROOT() );
  }

  # Verify instance is defined
  if ( !defined $self->instance() ) {
    $self->_add_error( ERROR_MISSING_INSTANCE() );
  }

  # Verify configuration is defined
  if ( !defined $self->configuration() ) {
    $self->_add_error( ERROR_MISSING_CONFIGURATION() );
  }
  else {

    # Load interface options
    $self->_verify_options();
    
    # Load interface queue options
    $self->_verify_queue_options();

  }

  # Verify directories
  $self->_verify_directories();

  if ( scalar( @{ $self->errors() } ) ) {
    return FAILURE();
  }
  
  $self->_log_configuration();
  return SUCCESS();

}

## Method:  _add_error
## Purpose: Adds error message to generic_transfer::errors
## Params:  string
## Returns: Nothing
sub _add_error {
  my ( $self, $error ) = @_;

  if ( !defined $self->{ errors } ) {
    $self->{ errors } = [];
  }
  push @{ $self->{ errors } }, $error;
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
  
  $self->log(pad_title( 'OPTIONS ' . $self->configuration()->name(), '60', '#'));
  my $options = $self->configuration()->available_options();
  foreach my $option (@{ $options }) {
    $self->log( sprintf ( '%s: %s', $option, $self->configuration()->option($option) ) );
  }
  
  # Log queue options (if defined)
  $options = $self->configuration()->available_queue_options();
  if( scalar @{ $options }) {
    $self->log(pad_title( 'QUEUE OPTIONS ' . $self->configuration()->name(), '60', '#'));
    foreach my $option (@{ $options }) {
      $self->log( sprintf ( '%s: %s', $option, $self->configuration()->queue($option) ) );
    }
  }
  
}

# Method:  _handle_die
# Purpose: Handle DIE signal
# Params:  none
# Returns: none
sub _handle_die {
  my ( $self, $kernel, $signal, $exception ) =
      @_[ OBJECT, KERNEL, ARG0, ARG1 ];

  # Output message
  $self->error(
    $self->_create_message_id(),
    { message => sprintf( 'FATAL ERROR: %s (%s)', $exception->{ error_str } )
    }
  );

  # Clear signal
  $kernel->sig_handled();

  # Clear _handle_die event
  $kernel->sig('DIE');

  my $result = $kernel->call( $exception->{ source_session }, 'shutdown' );

}

# Method:  _reset_errors
# Purpose: Resets the array generic_transfer::errors
# Params:  none
# Returns: none
sub _reset_errors {
  my $self = shift;

  $self->{ errors } = [];
}

## Method: _start
## Purpose: Initializes the POE session for the interface.
##          This includes setting the die handler,
##          creating the alias and scheduling the next event
##          to fire.
##
## Params:  POE Kernel
## Returns: None
sub _start {
  my ( $self, $kernel ) = @_[ OBJECT, KERNEL ];

  # Add die signal handler
  $kernel->sig( DIE => '_handle_die' );

  # Set and store alias to interface's POE session
  $self->{ _alias } = $self->configuration()->name();
  $kernel->alias_set( $self->alias() );

  # Update session info
  $self->state( TransferTool::SessionInfo::STARTED() );
  $kernel->yield('update_session_info');

  # If scan_on_startup is true, call check_queue event.
  # If false, schedule check_event to fire.
  if ( $self->configuration()->option('scan_on_startup') ) {
    $kernel->yield('check_queue');
  }
  else {
    $kernel->delay(
      check_queue => $self->configuration()->option('interval') );
  }

}

## Method:  _verify_directories
## Purpose: Verify required directories are defined and
##          are valid directory paths.  It will attempt to create the
##          the directory if the path is defined but does not exist.
##
## Parameters: none
## Returns:    none
sub _verify_directories {
  my $self = shift;

  # Verify required directories
  foreach my $property ( keys %{ $self->REQUIRED_DIRECTORIES() } ) {
    my $path = $self->$property;
    if ( is_blank($path) ) {
      $self->_add_error(
        sprintf(
          ERROR_MISSING_DIRECTORY(),
          $self->REQUIRED_DIRECTORIES()->{ $property }
        )
      );
    }
    elsif ( !-d $path ) {
      make_path($path);
    }
  }

}

## Method:  _verify_options
## Purpose: Verify interface options are populated and valid
##
## Parameters: none
## Returns:    none
sub _verify_options {
  my $self = shift;

  # Load options
  foreach my $option ( @{ $self->REQUIRED_INTERFACE_OPTIONS() } ) {
    my $value = $self->configuration()->option( $option, FALSE() );
    if ( is_blank($value) ) {
      $self->_add_error(
        sprintf( ERROR_MISSING_CONFIGURATION_OPTION(), $option ) );
    }
  }
}

## Method:  _verify_queue_options
## Purpose: Verify interface queue options are populated and valid
##
## Parameters: none
## Returns:    none
sub _verify_queue_options {
  my $self = shift;

  # Load options
  foreach my $option ( @{ $self->REQUIRED_QUEUE_OPTIONS() } ) {
    my $value = $self->configuration()->queue( $option, FALSE() );
    if ( is_blank($value) ) {
      $self->_add_error(
        sprintf( ERROR_MISSING_QUEUE_OPTION(), $option ) );
    }
  }
}

1;
