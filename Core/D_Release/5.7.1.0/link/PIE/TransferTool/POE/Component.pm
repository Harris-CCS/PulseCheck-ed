use strict;

## Package: TransferTool::POE::Component
##
## Purpose: POE component to monitor TransferTool POE sessions.
##
## Methods: new
##          check_configuration
##          configuration
##          configuration_file
##          modules
##          process_cmdqueue_commands
##          read_configuration
##          start_interface_session
##          start_session
##          stop_interface_session
##          stop_session
##          update_interfaces
##
## Test: TransferTool_POE_Component

package TransferTool::POE::Component;

use POE;
use Scalar::Util qw(blessed);
use Cwd 'abs_path';
use Sys::Hostname;
use Win32::File qw(SetAttributes);

use IBEX::DB;

use TransferTool::Config;
use TransferTool::Util;
use TransferTool::Logger;
use TransferTool::SessionInfo;

use TransferTool::Constants qw(:all);

use base 'TransferTool::POE::Base';

# Default arguments
use constant DEFAULT_ARGUMENTS => {
  %{ __PACKAGE__->SUPER::DEFAULT_ARGUMENTS() },
  'configuration_file'     => undef,
};

use constant {
  DEFAULT_INSTANCE_TITLE => 'Transfer Tool',
  ADMIN_SESSION => 'admin',
  CHECK_CONFIG_INTERVAL => 60,
  CHECK_CMDQUEUE_INTERVAL => 10,
};

# Cmdqueue commands
# List of comdqueue commands for the POE session. The keys
# are the commands and the values are the POE action that will
# be fired when found
use constant {
  CMDQUEUE_STOP  => 'stop',
  CMDQUEUE_START => 'start',
};
use constant CMDQUEUE_COMMANDS => {
  CMDQUEUE_STOP()  => 'stop_interface_session',
  CMDQUEUE_START() => 'start_interface_session',
};

# Error messages
use constant {
  ERROR_CONFIG_NOT_TRANSFERTOOL_CONFIG =>
      'Unable to set configuration property. The object provided is not TransferTool::Config.',
  ERROR_INVALID_INSTANCE_CONFIGURATION =>
      'Instance configuration (%s) is invalid.',
  ERROR_UNABLE_TO_START_SESSION => "Unable to start session '%s'.",
  ERROR_UNABLE_TO_SHUTDOWN_SESSION =>
      "Unable to shutdown session '%s'. The following error has occured: %s.",
  ERROR_UNABLE_TO_LOAD_MODULE => "Unable to load module %s. %s"
};

# Messages
use constant {
  SUCCESS_INSTANCE_CONFIGURATION =>
      'Instance configuration (%s) was successfully opened.',
  INFO_RESTARTING_INTERFACE => 'Restarting interface %s.'
};

use constant { DEBUG_UPDATED_CONFIGURATION =>
      'Checking %s to see if it has been updated.' };

## Method: new
## Purpose: Constructor
## Parameters: new object
sub new {
  my $class = shift;

  # Bless and initialize class
  my $self = bless {}, $class;
  $self->_init(@_);

  # Create POE Session
  POE::Session->create(
    object_states => [
      $self => {
        _start                    => 'start_session',
        _stop                     => 'stop_session',
        check_configuration       => 'check_configuration',
        read_configuration        => 'read_configuration',
        update_interfaces         => 'update_interfaces',
        start_interface_session   => 'start_interface_session',
        stop_interface_session    => 'stop_interface_session',
        process_cmdqueue_commands => 'process_cmdqueue_commands',
      },
    ],
  );

  return $self;
}

## Method:  configuration
## Purpose: POE Session/Instance configuration (TransferTool::Config)
##
## Params:  TransferTool::Config
## Returns: TransferTool::Config
sub configuration {
  my ( $self, $configuration ) = @_;

  if ( defined $configuration ) {
    if ( blessed($configuration) ne 'TransferTool::Config' ) {
      die ERROR_CONFIG_NOT_TRANSFERTOOL_CONFIG();
    }
    $self->{ 'configuration' } = $configuration;
  }

  return $self->{ 'configuration' };
}

## Method:  configuration_file
## Purpose: POE Session/Instance configuration file
##
## Params:  filename
## Returns: filename
sub configuration_file {
  my ( $self, $configuration_file ) = @_;

  $self->{ 'configuration_file' } = $configuration_file
      if defined $configuration_file;

  return $self->{ 'configuration_file' };
}


## Method:  check_configuration
## Purpose: Checks configuration file for updates.  If it has
##          been updated, it will send a read_configuration event
##
## Params:  None
## Returns: None
sub check_configuration {
  my ( $self, $kernel, $heap ) = @_[ OBJECT, KERNEL, HEAP ];

  # Check if configuation has been updated
  if ( $self->configuration->updated() == TRUE() ) {
    $self->info( $self->_create_message_id, { message => 'Configuration file has been updated. Restarting queues.' } );
    $kernel->yield('read_configuration');
  }
  else {
    $kernel->delay( 'check_configuration' => CHECK_CONFIG_INTERVAL() );
  }
}

## Method:  modules
## Purpose: modules directory contains all of th perl modules for
##          the interfaces if not defined, it will default to
##          local root/link/pie/modules
##
## Parameters: 0: modules
## Returns: modules directory
sub modules {
  my ( $self, $modules ) = @_;

  # Set modules directory
  $self->{ 'modules' } = $modules if defined $modules;

  # If cmdqueue is not defined, send default directory path
  # local root/link/pie/cmdqueue
  if ( !defined $self->{ 'modules' } && defined $self->local_root() ) {
    return sprintf( '%s\link\pie\modules', $self->local_root() );
  }

  return $self->{ 'modules' };
}

## Method:  read_configuration
## Purpose: Reads instance configuration file
##
## Params:  None
## Returns: None
sub read_configuration {
  my ( $self, $kernel, $heap ) = @_[ OBJECT, KERNEL, HEAP ];

  my $configuration = TransferTool::Config->new();

  # In the event it fails, stop all sessions
  my $filename = $self->configuration_file();
  if ( $configuration->parse($filename) != SUCCESS() ) {

    # Log errors
    my @errors = ( { message => sprintf( ERROR_INVALID_INSTANCE_CONFIGURATION(), $filename ) } );
    foreach my $error ( @{ $configuration->errors() } ) {
      push @errors, { message => $error };
    }
    $self->error( $self->_create_message_id, @errors );
    
    # Stop POE session
    $kernel->yield('_stop');
  }
  else {
    $self->log( sprintf( SUCCESS_INSTANCE_CONFIGURATION(), $filename ) );

    $self->configuration($configuration);
    $kernel->yield('update_interfaces');

    $kernel->delay( 'check_configuration' => CHECK_CONFIG_INTERVAL() );
  }

  return;

}


sub update_interfaces {
  my ( $self, $kernel, $heap ) = @_[ OBJECT, KERNEL, HEAP ];

  # If no interfaces are active, stop admin session
  my $has_active_interfaces = FALSE();
  
  # Loop through configured interfaces
  my @interfaces = $self->configuration->interfaces();
  foreach my $interface_config (@interfaces) {
    
    # Skip processing if interface has been manually stopped
    next if defined $heap->{ stopped }->{ $interface_config->name() };
    
    if ( $interface_config->active() ) {
      $has_active_interfaces = TRUE();
      $kernel->yield( 'start_interface_session', $interface_config );
    }
    else {
      $kernel->yield( 'stop_interface_session', $interface_config );
    }
  }
  
  # Shutdown admin session if no active interfaces
  # are defined
  if ($has_active_interfaces == FALSE() ) {
    
    # Stop POE session
    $kernel->yield('_stop');
    
  }

}

## Method:  start_interface_session
## Purpose: Starts interface session
##
## Params:  0: TransferTool::Config::Interface
## Returns: boolean
sub start_interface_session {
  my ( $self, $kernel, $heap, $configuration ) =
      @_[ OBJECT, KERNEL, HEAP, ARG0 ];
  
  # Create message id to log process to pie_info_log
  my $message_id = $self->_create_message_id();
  $self->info($message_id, { message => sprintf("Starting interface '%s' ...", $configuration->name() ) });

  # Load interface's perl module
  my $module = $configuration->module();
  my $error = TransferTool::Util::require_module( $self->modules(), $module );
  if ($error) {
    $self->error($message_id, { message => sprintf( ERROR_UNABLE_TO_LOAD_MODULE(), $configuration->module(), $error ) });
    return FAILURE();
  }

  # If interface has an active session, stop the session
  my $session = $kernel->alias_resolve( $configuration->name() );
  if ( defined $session ) {
    $self->info( $message_id, { message =>  sprintf( INFO_RESTARTING_INTERFACE(), $configuration->name() ) } );
    my $result = $kernel->call( $session, 'shutdown' );
    if ( $result ne SUCCESS() ) {
      $self->error($message_id, { message => sprintf( ERROR_UNABLE_TO_RESTART_SESSION(), $result ) });

      return FAILURE();
    }
  }

  # Start interface session
  my $interface = $module->new(
    instance      => $self->instance(),
    configuration => $configuration,
    db            => $self->db(),
    logger        => $self->logger(),
    local_root    => $self->local_root(),
    root          => $self->root(),
  );

  if ( $interface->validate() ) {
    $interface->create_session();
  }
  else {
    my @errors = ( { message=> sprintf( ERROR_UNABLE_TO_START_SESSION(), $configuration->name() ) } );
    foreach my $error ( @{ $interface->errors() } ) {
      push @errors, { message=> $error };
      
    }
    $self->error($message_id, @errors);
  }

}

sub start_session {
  my ( $self, $kernel, $heap ) = @_[ OBJECT, KERNEL, HEAP ];

  # Set alias
  $self->{ _alias } = ADMIN_SESSION;
  $kernel->alias_set( $self->alias() );
  
  # Initialize $heap
  # stopped - logs what interfaces/queues have been manually
  #           stopped using cmdqueue file.  When added, it will not
  #           automatically start interface when configuration is updated.
  $heap->{ stopped } = {};
  
  # Create logger if not defined already
  unless (defined $self->logger() ) {
    $self->logger( TransferTool::Logger->new(
      db       => IBEX::DB->create('touchpoint')
    ));
  }

  # Create log filename
  my $filename = sprintf(
    '%s\link\pie\logs\%s_%d_stderr.txt',
    $self->local_root(), $self->logger()->timestamp('%Y%m%d%H%M%S'),
    $self->instance(),
  );
  $self->logger->redirect_output($filename);
  
  # Clear session info
  TransferTool::SessionInfo::clear_session_info( $self->cmdqueue(), $self->instance() );

  # Add Information
  $self->log( sprintf( 'PID: %s',          $$ ) );
  $self->log( sprintf( 'SCRIPT NAME: %s',  abs_path($0) ) );
  $self->log( sprintf( 'MACHINE NAME: %s', hostname ) );
  $self->log( sprintf( 'LOCAL ROOT: %s',   $self->local_root() ) );
  $self->log( sprintf( 'ROOT: %s',         $self->root() ) );
  
  $self->info( $self->_create_message_id(),
    { message => $self->instance(), code => 'PM_14'},
    { message => $self->instance(), code => 'PM_6'},
    { message => $self->instance(), code => 'PM_13'},
  );
  
  # Schedule cmdquque check
  $kernel->delay( 'process_cmdqueue_commands' => CHECK_CMDQUEUE_INTERVAL() );

  # Read configuration
  $kernel->yield('read_configuration');

}

sub stop_interface_session {
  my ( $self, $kernel, $heap, $interface ) = @_[ OBJECT, KERNEL, HEAP, ARG0 ];
  
  my $session = $kernel->alias_resolve( $interface->name() );
  if ( defined $session ) {
    
    # Create message id to log process to pie_info_log
    my $message_id = $self->_create_message_id();
    $self->info($message_id, { message => sprintf("Stopping interface '%s' ...", $interface->name() ) });
    
    my $result = $kernel->call( $session, 'shutdown' );
    if ( $result ne SUCCESS() ) {
      $self->error( $message_id, { message => sprintf( ERROR_UNABLE_TO_SHUTDOWN_SESSION(), $result )  } );
      return FAILURE();
    }
  }
  return SUCCESS();
}

## Method:  process_cmdqueue_commands
## Purpose: Check cmdqueue directory for any cmdqueue files (ie 2_cmd_ensemble_stop)
##          and call the appropriate action.  If the action stop, add the interface to
##          the heap's stopped hash to keep track of manually stopped interfaces.
##
## Params:  0: POE kernel
##          1: POE heap
##          2: Current POE session
## Returns: None
sub process_cmdqueue_commands {
  my ( $self, $kernel, $heap, $session ) = @_[ OBJECT, KERNEL, HEAP, SESSION ];
  
  # Find cmdqueue commands
  # 2_cmd_ensemble_stop
  my $regex = sprintf ('^%s_cmd_([^_].*)_(%s)$',
    $self->instance(), join('|', keys %{ CMDQUEUE_COMMANDS() }));
    
  opendir( my $dh, $self->cmdqueue() )
      || die "can't opendir " . $self->cmdqueue() . ": $!";
  while ( defined( my $filename = readdir($dh) ) ) {
    next if $filename =~ /^\.\.?$/;    # Skip . and ..
    
    # Check for match
    if ($filename =~ /$regex/) {
      my $interface = $1;
      my $action    = $2;
      $kernel->call( $session, CMDQUEUE_COMMANDS()->{ $action }, $self->configuration->interface( $interface ) );
      
      # Keep track of interfaces/session manually stopped so
      # they are not restarted on update_inteface action
      if ($action eq CMDQUEUE_STOP() ) {
        $heap->{ stopped }->{ $interface } = 1;
      } elsif (exists $heap->{ stopped }->{ $interface } ) {
        delete $heap->{ stopped }->{ $interface };
      }
      
      # Remove and properties (ie. Read Only) and file
      SetAttributes(sprintf ('%s\%s', $self->cmdqueue(), $filename), 0);
      unless (unlink sprintf ('%s\%s', $self->cmdqueue(), $filename)) {
        $self->error($self->_create_message_id(),
          sprintf('Unable to remove cmdqueue file %s: %s', $filename, $!));
      }
    }
  
  }
  
  # Reset alarm 
  $kernel->delay( 'process_cmdqueue_commands' => CHECK_CMDQUEUE_INTERVAL() );
  
  return;
}

sub stop_session {
  my ( $self, $kernel, $heap, $session ) =
      @_[ OBJECT, KERNEL, HEAP, SESSION ];
  
  # Create message id to log process to pie_info_log
  my $message_id = $self->_create_message_id();
  $self->info($message_id, 'Stopping administration session...');
      
  # Remove alarms
  my @removed_alarms = $kernel->alarm_remove_all();
  
  if (defined $self->configuration() ) {
    my @intefaces = $self->configuration->interfaces();
    foreach my $interface (@intefaces) {
      $kernel->call( $session, 'stop_interface_session', $interface );
    }  
  }
  
  # clear your alias
  my $result = $kernel->alias_remove( $self->alias() );
  
  $self->info($message_id, 'Administration session has stopped.');
  
  return SUCCESS();

}
1;
