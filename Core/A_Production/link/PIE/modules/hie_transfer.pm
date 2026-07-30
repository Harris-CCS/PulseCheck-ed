use strict;

## Package: hie_transfer
##
## Purpose: POE component to monitor PulseCheck HIE queue for trigger files
##          and convert them to XML.  The HIE queue is unique because it stores
##          trigger files by site in there own folder. For example all of site 1
##          trigger files are stored in link/hie/1.
##
## Methods: cleanup_directory
##          get_files
##          get_ibex
##          _get_files
##          _get_sites
##          _load_module
##
## Test: TransferTool_hie_transfer.t

package hie_transfer;

use POE;
use File::Basename;
use Scalar::Util qw(blessed);

use TransferTool::Constants qw(:all);

use base 'generic_transfer';

## Purpose: Removes old files from a HIE queue.  It will remove
##          any file that has a modified date less than the
##          current time minus the 'clean_up' option.  It will
##          first process the parent directory (e.g. /link/hie) then
##          process each site folder.
##
## Params:  1: directory
##          2: number_of_days
## Returns: None
sub cleanup_directory {
  my ( $self, $directory, $number_of_days ) = @_;

  # Cleanup hie directory
  $self->SUPER::cleanup_directory( $directory, $number_of_days );

  # Cleanup site directories
  foreach my $site ( @{ $self->_get_sites() } ) {
    my $site_directory = sprintf( '%s\%s', $directory, $site );
    next unless -d $site_directory;
    $self->SUPER::cleanup_directory( $site_directory, $number_of_days );
  }

}

## Method:  get_files
## Purpose: Search site directories for files that match
##          a file regular expression.  The matches
##          are sorted before they are returned.
##
## Params:  0: directory path
##
## Returns: Matching files (arrayref)
sub get_files {
  my ( $self, $directory ) = @_;

  # Initialize matches
  my $matches = {};
  
  # If directory is staging directory, only process the staging folder.
  if ($directory eq $self->staging_directory() ) {
    $self->_get_files( $matches, $directory );  
  } else {
    foreach my $site ( @{ $self->_get_sites() } ) {
      my $site_directory = sprintf( '%s\%s', $directory, $site );
      next unless -d $site_directory;

      $self->_get_files( $matches, $site_directory );
    }  
  }

  

  return $self->sort_files($matches);

}

## Method:  get_ibex
## Purpose: Retrieve the patient's IBEX number from
##          the HIE PulseCheck trigger file
##
## Params:  filename
##          regex to find IBEX
##
## Returns: IBEX number
sub get_ibex {
  my ( $self, $filename, $regex ) = @_;

  if ( $filename =~ /^(\d{14})$/ ) {
    return $1;
  }

  return;
}

## Method:  _get_files
## Purpose: Search directory for files that match
##          a file regular expression.  The matches
##          are sorted before they are returned.
##
## Params:  0: directory path
##
## Returns: Matching files (arrayref)
sub _get_files {
  my ( $self, $matches, $directory ) = @_;

  # Get Regular expression
  my $triggers = $self->configuration()->triggers();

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
}

## Method:  _get_sites
## Purpose: Retrieve a list of active sites
##
## Params:  none
## Returns: arrayref with active site IDs
sub _get_sites {
  my $self = shift;

  unless ( defined $self->{ sites } ) {

    # Reset sites array
    $self->{ sites } = [];

    my $query = "SELECT site FROM org WHERE status = 'A'";
    while ( defined( my $row = $self->db->select_rows($query) ) ) {
      push @{ $self->{ sites } }, $row->{ site };
    }

  }

  return $self->{ sites };

}

## Method:  _load_module
## Purpose: Will load the module and initialize an object.  If
##          the module has already been loaded, it will use
##          a cached version
## Params:  0: module name
## Returns: object
sub _load_module {
  my ( $self, $module_name ) = @_;
  
  # Call load_module
  my $module = $self->SUPER::_load_module( $module_name );
  
  # Set document type
  if (blessed($module) eq 'TransferTool::Trigger::HIEProvideAndRegister') {
    $module->document_type( $self->configuration()->option('document_type') );
  }

  return $module;
}

1;
