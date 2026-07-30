use strict;

# Package: SessionInfo
#
# Purpose: Provides methods to edit TouchPoint's session files.  These
#          files provided detailed information about the current
#          state of an interface.  They are stored in /link/pie/cmdqueue
#
# Methods: new
#          active
#          active_client
#          active_description
#          alias
#          client
#          clear_session_info
#          code
#          description
#          directory
#          instance
#          module
#          processing
#          product
#          save
#          state
#          type
#          _init
# Test: TransferTool_SessionInfo.t
package TransferTool::SessionInfo;

use Storable qw(lock_store lock_retrieve);

use TransferTool::Util qw(is_blank);
use TransferTool::Constants qw(:all);

use constant {
  INBOUND  => 'inbound',
  OUTBOUND => 'outbound',
};

# Default arguments
use constant DEFAULT_ARGUMENTS => {
  'active'             => INACTIVE(),
  'active_client'      => INACTIVE(),
  'active_description' => undef,
  'alias'              => undef,
  'client'             => INACTIVE(),
  'code'               => undef,
  'description'        => undef,
  'directory'          => undef,
  'instance'           => undef,
  'module'             => undef,
  'processing'         => INACTIVE(),
  'product'            => undef,
  'state'              => STOPPED(),
  'type'               => undef,
};

use constant STORABLE_PROPERTIES => (
  'active',             'active_client',
  'active_description', 'alias',
  'client',             'code',
  'description',        'instance',
  'module',             'processing',
  'product',            'state',
  'type'
);

# Error messages
use constant {
  ERROR_DIRECTORY =>
      'Unable to save session information.  No directory is defined.',
  ERROR_INVALID_DIRECTORY =>
      'Unable to save session information.  Invalid directory (%s).',
  ERROR_INVALID_INSTANCE => 'Invalid instance number (%s)',
  ERROR_UNABLE_TO_CLEAR_SESSION_INFO => 'Unable to delete session info file (%s): %s',
};

## Method: new
## Purpose: Constructor
## Parameters: new object
sub new {
  my $class = shift;

  # Bless and initialize class
  my $self = bless {}, $class;
  $self->_init(@_);

  return $self;
}

# Method:  active
# Purpose: Value from interfaces active tag
# <active>
#    <label>Outbound ADT - Cancel Discharge</label>
#    <select>YES|NO</select>
#    <val>YES</val>
# </active>
#
# Params:  active (optional)
# Returns: boolean
sub active {
  my ( $self, $active ) = @_;

  $self->{ 'active' } = $active if defined $active;
  return $self->{ 'active' };
}

# Method:  active_client
# Purpose: If interface has a TCP client, is
#          it currently active
#
# Params:  active client (optional)
# Returns: boolean
sub active_client {
  my ( $self, $active_client ) = @_;

  $self->{ 'active_client' } = $active_client if defined $active_client;
  return $self->{ 'active_client' };

}

# Method:  active_description
# Purpose: Description from interface's active label
# <active>
#    <label>Outbound ADT - Cancel Discharge</label>
#    <select>YES|NO</select>
#    <val>YES</val>
# </active>
# Params:  active description (optional)
# Returns: description
sub active_description {
  my ( $self, $active_description ) = @_;

  $self->{ 'active_description' } = $active_description
      if defined $active_description;
  return $self->{ 'active_description' };
}

# Method:  alias
# Purpose: Interface's POE session alias
# Params:  alias (optional)
# Returns: alias
sub alias {
  my ( $self, $alias ) = @_;

  $self->{ 'alias' } = $alias if defined $alias;
  return $self->{ 'alias' };
}

# Method:  client
# Purpose: Interface has a TCP client
# Params:  client (optional)
# Returns: client
sub client {
  my ( $self, $client ) = @_;

  $self->{ 'client' } = $client if defined $client;
  return $self->{ 'client' };
}

# Method:  clear_session_info 
# Purpose: Remove session info file (if it exists).
#          NOTE: this is a class method
# Params:  0: cmdqueue directory
#          1: instance
# Returns: none
sub clear_session_info {
  my ($directory, $instance) = @_;
  
  # Create filename
  my $filename =
    sprintf( '%s\%d_session_info', $directory,  $instance );
  
  if (-e $filename) {
    unless (unlink $filename) {
      die sprintf (ERROR_UNABLE_TO_CLEAR_SESSION_INFO, $filename, $!);
    }
  }
  
}

# Method:  code
# Purpose: Interface's code
#          <paths>
#		<interface_name code="bil">
#               </interface_name>
#          </paths>
# Params:  code (optional)
# Returns: code
sub code {
  my ( $self, $code ) = @_;

  $self->{ 'code' } = $code if defined $code;
  return $self->{ 'code' };

}

# Method:  description
# Purpose: Interface's description
#          <paths>
#		<interface_name description="interfaces description">
#               </interface_name>
#          </paths>
# Params:  description (optional)
# Returns: description
sub description {
  my ( $self, $description ) = @_;

  $self->{ 'description' } = $description if defined $description;
  return $self->{ 'description' };

}

# Method:  directory
# Purpose: Location of session file
#
# Params:  directory (optional)
# Returns: directory
sub directory {
  my ( $self, $directory ) = @_;

  $self->{ 'directory' } = $directory if defined $directory;
  return $self->{ 'directory' };

}

# Method:  instance
# Purpose: Inteface's instance number
# Params:  instance (optional)
# Returns: instance
sub instance {
  my ( $self, $instance ) = @_;

  if ( defined $instance ) {
    if ( $instance !~ /^\d+$/ ) {
      die sprint( ERROR_INVALID_INSTANCE(), $instance );
    }
    $self->{ 'instance' } = $instance;
  }

  return $self->{ 'instance' };

}

# Method:  module
# Purpose: Inteface's module
# Params:  module (optional)
# Returns: module
sub module {
  my ( $self, $module ) = @_;

  $self->{ 'module' } = $module if defined $module;
  return $self->{ 'module' };

}

# Method:  processing
# Purpose: Is interface currently processing
# Params:  processing (optional)
# Returns: processing
sub processing {
  my ( $self, $processing ) = @_;

  $self->{ 'processing' } = $processing if defined $processing;
  return $self->{ 'processing' };

}

# Method:  product
# Purpose: Interface's product name
# Params:  product (optional)
# Returns: product
sub product {
  my ( $self, $product ) = @_;

  $self->{ 'product' } = $product if defined $product;
  return $self->{ 'product' };

}

# Method:  save
# Purpose: Save interface's status to the session file.  If
#          a session file already exists, it will open and
#          read any entries.

# Params:  product (optional)
# Returns: product
sub save {
  my $self = shift;

  # Verify directory exists
  my $directory = $self->directory();
  if ( is_blank($directory) ) {
    die ERROR_DIRECTORY();
  }
  elsif ( ! -d $directory ) {
    die sprintf( ERROR_INVALID_DIRECTORY(), $directory );
  }

  # Create filename
  my $filename =
      sprintf( '%s\%d_session_info', $directory, $self->instance() );
  my $session_list = {};
  if ( -e $filename ) {
    $session_list = lock_retrieve($filename);
  }

  # Retrieve existing alias information
  my $alias = $self->alias();
  if ( !defined $session_list->{ $alias } ) {
    $session_list->{ $alias } = {};
  }

  # Update alias information
  foreach my $property ( STORABLE_PROPERTIES() ) {
    $session_list->{ $alias }->{ $property } = $self->$property();
  }
  
  lock_store($session_list, $filename);

}

# Method:  state
# Purpose: Interface's current state
# Params:  state (optional)
# Returns: state
sub state {
  my ( $self, $state ) = @_;

  $self->{ 'state' } = $state if defined $state;
  return $self->{ 'state' };

}

# Method:  type
# Purpose: Type of interface (inbound or outbound)
# Params:  type (optional)
# Returns: type
sub type {
  my ( $self, $type ) = @_;

  $self->{ 'type' } = $type if defined $type;
  return $self->{ 'type' };

}

# Method:  _init
# Purpose: Initializes object with default values
#          which are defined in DEFAULT_ARGUMENTS constant.
# Params:  string
# Returns: none
sub _init {
  my $self = shift;
  my $args_ref = ref $_[0] eq 'HASH' ? shift : { @_ };

  # Unpack optional arguments and set defaults ...
  %{ $self } = ( %{ $self->DEFAULT_ARGUMENTS() }, %{ $args_ref } );

}

1;
