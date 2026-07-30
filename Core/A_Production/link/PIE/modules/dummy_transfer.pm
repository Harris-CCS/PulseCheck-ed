use strict;

## Package: dummy_transfer
##
## Purpose: Bare bones module essentially to override unneeded TransferTool functions
##          Provides session information for Service Broker interfaces 
##
## Methods:  
##
package dummy_transfer;

use POE;
use File::Basename;
use Scalar::Util qw(blessed);

use TransferTool::Util qw(is_blank pad_title);

use TransferTool::Constants qw(:all);

use base 'TransferTool::POE::Queue';

# Default arguments
use constant DEFAULT_ARGUMENTS => {
  'db'                 => undef,
  'instance'           => undef,
  'local_root'         => undef,
  'logger'             => undef,
  'root'               => undef,
  'configuration'      => undef,
};

use constant REQUIRED_DIRECTORIES => {
};

use constant REQUIRED_QUEUE_OPTIONS => [ ];

use constant { 
    REQUIRED_FIELDS => {
    },
};

use constant REQUIRED_INTERFACE_OPTIONS => [ ];

# Override create session in TransferTool::POE::Queue
# Excludes unneeded function calls
sub create_session {
  my $self = shift;

  POE::Session->create(
    object_states => [
      $self,
      { _start              => '_start',
        shutdown            => 'shutdown',
        update_session_info => 'update_session_info',
        _handle_die         => '_handle_die',
      },
    ]
  );

  return SUCCESS();
}

# Override _start method in TransferTool::POE::Queue
# Excludes checks for 'scan_on_startup' and 'interval' options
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

}

1;
