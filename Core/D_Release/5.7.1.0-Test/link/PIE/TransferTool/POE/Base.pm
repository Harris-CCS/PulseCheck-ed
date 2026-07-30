use strict;

## Package: TransferTool::POE::Base
##
## Purpose: Base class for all TransferTool POE sessions.
##
## Methods: new
##          alias
##          cmdqueue
##          db
##          debug
##          error
##          info
##          instance
##          local_root
##          log
##          logger
##          root
##          trigger_directory
##          _create_message_id
##          _init
##
## Test: TransferTool_POE_Base.t

package TransferTool::POE::Base;


use Scalar::Util qw(blessed);

use IBEX::DB;

## Error messages
use constant {
  ERROR_DB_NOT_IBEX_DB =>
      'Unable to set db property. The object provided is not IBEX::DB.',
  ERROR_INVALID_INSTANCE_NUMBER =>
      'Instance number (%s) is not valid.  It must be a number.',
  ERROR_INVALID_LOGGER_OBJECT =>
      'Logger is not a valid TransferTool::Logger object.',
};

# Default arguments
use constant DEFAULT_ARGUMENTS => {
  'cmdqueue'           => undef,
  'db'                 => undef,
  'instance'           => undef,
  'local_root'         => undef,
  'logger'             => undef,
  'root'               => undef,
  'trigger_directory'  => undef,
};


## Method:  new
## Purpose: Constructor for TransferTool::POE::Base that will
##          initialize the object
## Params:  none
## Returns: self
sub new {
  my $class = shift;

  # Bless and initialize class
  my $self = bless {}, $class;
  $self->_init(@_);

  return $self;
}

## Method:  alias (read-only)
## Purpose: POE session's alias.
## Params:  none
## Returns: POE session's alias
sub alias {
  my ($self) = shift;

  return $self->{ _alias };

}

## Method:  cmdqueue
## Purpose: cmdqueue directory.  Session information files and
##          command files are stored in this directory.  If not
##          defined, it will default to local root/link/pie/cmdqueue
##
## Parameters: 0: cmdqueue directory
## Returns: local root directory path
sub cmdqueue {
  my ( $self, $cmdqueue ) = @_;

  # Set Root directory
  $self->{ 'cmdqueue' } = $cmdqueue if defined $cmdqueue;

  # If cmdqueue is not defined, send default directory path
  # local root/link/pie/cmdqueue
  if ( !defined $self->{ 'cmdqueue' } && defined $self->root() ) {
    return sprintf( '%s\link\pie\cmdqueue', $self->root() );
  }

  return $self->{ 'cmdqueue' };
}

## Method: db
## Purpose: IBEX::DB database handle to perform SQL queries
##
## Params:  IBEX::DB
## Returns: IBEX::DB
sub db {
  my ( $self, $db ) = @_;

  if ( defined $db ) {
    if ( blessed($db) ne 'IBEX::DB' ) {
      die ERROR_DB_NOT_IBEX_DB();
    }
    $self->{ 'db' } = $db;
  }

  return $self->{ 'db' };
}

## Method:  debug
## Purpose: Logs debug message to log file
##
## Params:  0: message
##          1: message_id (optional)
sub debug {
  my ( $self, $message, $message_id ) = @_;

  $self->logger()->log( $message, 'DEBUG', $self->alias(), $message_id );

}

## Method:  error
## Purpose: Logs error message to touchpoint DB and log file
##
## Parameters: 0: message_id
##             1: array of errors. An error can either be
##                a scalar value or hashref.  The hashref can contain
##                the following keys: message, code
## Returns:    Nothing
sub error {
  my ( $self, $message_id, @errors ) = @_;

  foreach my $error (@errors) {

    # An error can be either a scalar value or hashref
    my $additional_info =
        ref($error) eq 'HASH' ? $error->{ message } : $error;
    my $message_code = ref($error) eq 'HASH' ? $error->{ code } : undef;

    $self->logger()->error(
      { additional_info => $additional_info,
        instance_id     => $self->instance(),
        message_code    => $message_code,
        message_id      => $message_id,
      },
      $self->alias()
    );
    
  }
  
  return;

}

## Method:  info
## Purpose: Logs info message to touchpoint DB and log file
##
## Parameters: 0: error message
##             1: message id
##             2: messages arrayref)
## Returns:    Nothing
sub info {
  my ( $self, $message_id, @messages ) = @_;

  foreach my $message (@messages) {

    # An error can be either a scalar value or hashref
    my $additional_info =
        ref($message) eq 'HASH' ? $message->{ message } : $message;
    my $message_code = ref($message) eq 'HASH' ? $message->{ code } : undef;

    $self->logger()->info(
      { additional_info => $additional_info,
        instance_id     => $self->instance(),
        message_code    => $message_code,
        message_id      => $message_id,
      },
      $self->alias()
    );
    
  }

}

## Method:  instance
## Purpose: Interface's instance number
## Params:  interface number
## Returns: interface number
sub instance {
  my ( $self, $instance ) = @_;

  if ( defined $instance ) {
    if ( $instance !~ /^\d+$/ ) {
      die sprintf( ERROR_INVALID_INSTANCE_NUMBER(), $instance );
    }
    $self->{ instance } = $instance;
  }

  return $self->{ instance };
}

## Method:  local_root
## Purpose: Local IBEX root directory.  Not to be confused with the environment's
##          IBEX root which may exist on another server (normally the database server).
##          This will store the temporary files and log files
##
## Parameters: 0: local root directory path (ie c:\ibex\root)
## Returns:    local root directory path
sub local_root {
  my ( $self, $local_root ) = @_;

  # Set Root directory
  $self->{ 'local_root' } = $local_root if defined $local_root;

  return $self->{ 'local_root' };
}

## Method:  log
## Purpose: Logs message to log file
##
## Params:  0: message
##          1: message_id (optional)
## Returns: nothing
sub log {
  my ( $self, $message, $message_id ) = @_;

  $self->logger()->log( $message, 'LOG', $self->alias(), $message_id );

}

## Method:  logger
## Purpose: Instance's TransferTool::Logger
##
## Params:  TransferTool::Logger
## Returns: TransferTool::Logger
sub logger {
  my ( $self, $logger ) = @_;

  if ( defined $logger ) {
    if ( blessed($logger) ne 'TransferTool::Logger' ) {
      die ERROR_INVALID_LOGGER_OBJECT();
    }
    $self->{ 'logger' } = $logger;
  }

  return $self->{ 'logger' };
}

## Method:  root
## Purpose: IBEX root directory.
##
## Parameters: 0: Root directory path (ie c:\ibex\root)
## Returns:    root directory path
sub root {
  my ( $self, $root ) = @_;

  # Set Root directory
  $self->{ 'root' } = $root if defined $root;

  return $self->{ 'root' };
}

# Method:  trigger_directory
# Purpose: Directory contains trigger XML files awaiting to
#          be submitted to Ensemble
# Params:  directory
# Returns: directory
sub trigger_directory {
  my ( $self, $trigger_directory ) = @_;

  # Set Root directory
  $self->{ 'trigger_directory' } = $trigger_directory
      if defined $trigger_directory;

  # If staging is not defined, send default directory path
  # local root/link/pie/link/triggers/XXX_xml
  if ( !defined $self->{ 'trigger_directory' } ) {

    return unless defined $self->local_root();
    return unless defined $self->instance();

    return sprintf( '%s\link\pie\link\triggers\%03d_xml',
      $self->local_root(), $self->instance() );

  }

  return $self->{ 'trigger_directory' };
}

# Method:  _init
# Purpose: Initializes object with default values
#          which are defined in DEFAULT_ARGUMENTS constant.
#
# Params:  string
# Returns: none
sub _init {
  my $self = shift;
  my $args_ref = ref $_[0] eq 'HASH' ? shift : { @_ };

  foreach my $property ( keys %{ $self->DEFAULT_ARGUMENTS() } ) {
    if ( defined $args_ref->{ $property } ) {
      $self->$property( $args_ref->{ $property } );
    }
    else {
      $self->$property( $self->DEFAULT_ARGUMENTS()->{ $property } );
    }
  }

}

## Method:  _create_message_id
## Purpose: Creates a entry in touchpoint.pie_hl7_log and returns
##          the message_id.  A message_id is required for entries in
##          touchpoint.pie_info_log
##
## Params:  None
## Returns: message_id
sub _create_message_id {
  my ($self, $event) = @_;

  # Set event to blank if not defined.
  $event = '' unless defined $event;

  # Add initial entry to touchpoint.pie_hl7_log
  return $self->logger()->create_message_id(
    { 'site'        => 0,
      'instance_id' => $self->instance(),
      'message_type',  => substr( $self->alias(), 0, 19 ),
      'message_event', => substr( $event, 0, 19 ),
      'path'           => $self->alias(),
    }
  );

}

1

