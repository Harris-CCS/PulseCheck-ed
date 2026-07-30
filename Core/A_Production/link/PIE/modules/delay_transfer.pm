use strict;

## Package: delay_transform
##
## Purpose: POE component to monitor PulseCheck queue for trigger files
##          and convert them to XML.
##
## Methods: delay_trigger
##          get_files
##          validate
##
## Test: TransferTool_delay_transfer.t

package delay_transfer;

use TransferTool::Constants qw(:all);

use base 'generic_transfer';

use constant {
  CLEANUP_OPTION       => 'clean_up',
  TRIGGER_DELAY_OPTION => 'trigger_delay',

  ERROR_DELAY_IS_GREATER_THAN_CLEANUP =>
      'Invalid interface. Trigger delay setting (%s days) is greater than or equal to clean up (%s days).',
};

# These options are required.  If they are not defined,
# the triggerxml_transfer::validate command will fail
use constant REQUIRED_INTERFACE_OPTIONS => [
  @{ __PACKAGE__->SUPER::REQUIRED_INTERFACE_OPTIONS() },
  'trigger_delay',
];

## Method:  delay_trigger
## Purpose: Compare trigger file's timestamp and 'trigger_delay' option
##          to verify if file should be delayed
##
## Params:  0: file path
##
## Returns: boolean (true = trigger should be delayed).
sub delay_trigger {
  my ( $self, $full_path ) = @_;

  # Determine offset
  my $offset =
      $self->configuration()->option( TRIGGER_DELAY_OPTION() )
      * SECONDS_IN_DAY();

  if ( ( ( stat($full_path) )[9] + $offset ) > time ) {
    return TRUE();
  }
  return FALSE();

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

    # Delay processing file
    next if $self->delay_trigger($full_path);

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

## Method:  validate
## Purpose: Verifies interface has all required values defined
##          and correctly configured.  If any value is not defined,
##          correctly, an error message will be added to the
##          generic_transfer::errors() array.  In addition, it will
##          verify clean_up is not gre
## Params:  None
## Returns: boolean
sub validate {
  my ($self) = shift;

  # Call super first
  return unless $self->SUPER::validate() == SUCCESS();

  # Make sure clean_up does not overlap delay
  my $trigger_delay =
      $self->configuration()->option( TRIGGER_DELAY_OPTION() );
  my $cleanup = $self->configuration()->option( CLEANUP_OPTION() );

  if ( $cleanup && $trigger_delay >= $cleanup ) {
    $self->_add_error( sprintf (ERROR_DELAY_IS_GREATER_THAN_CLEANUP(), $trigger_delay, $cleanup ));
    return FAILURE();
  }

  return SUCCESS();
}

1;
