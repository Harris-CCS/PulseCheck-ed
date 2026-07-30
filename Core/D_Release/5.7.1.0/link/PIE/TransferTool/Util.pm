use strict;

# Package: TransferTool::Util
#
# Purpose: Common functions to be used by TransferTool
#
# Methods: is_blank
#          pad_title
#          require_module
#          slurp
#          
# Test:    TransferTool_Util.t
package TransferTool::Util;

# Setup Exporter
# http://perldoc.perl.org/Exporter.html#Good-Practices
our (@ISA, @EXPORT_OK);
BEGIN {
  require Exporter;
  @ISA = qw(Exporter);
  
  # symbols to export on request
  @EXPORT_OK = qw(is_blank slurp pad_title); 
}

# Load constants
use TransferTool::Constants qw(:all);

# Error messages
use constant {
  ERROR_MISSING_FILENAME =>
      'Unable to load module %s. The file %s does not exist.',
  ERROR_INVALID_MODULE =>
      'Unable to load module %s. The file %s has the following error: %s.',
};

# Method:  is_blank
# Purpose: Return true if a scalar is not defined or
#          contains only non-whitespace
#
# Params:  string
# Returns: boolean
sub is_blank {
  my $value = shift;

  return TRUE() unless defined $value;
  return TRUE() unless $value =~ /\S/;

  return FALSE();
}

# Method:  pad_title
# Purpose: Formats a string by adding characters to
#          the left and right side.  Example:
#          pad_title('TITLE', '18', '-' )
#          ------ TITLE -----
# Params:  0: string
#          1: length
#          2: character used to pad
# Returns: formatted string
sub pad_title {
  my ($string, $length, $pad_character) = @_;
  
  my $padding = $length - (length($string) - 2);
  my $left = int($padding/2);
  my $right = int($padding/2) + ($padding % 2);
  
  return sprintf('%s %s %s', $pad_character x $left, $string, $pad_character x $right );
  
}

# Method:  slurp
# Purpose: Reads in a whole file into a scalar
#
# Params:  file path
# Returns: file_contents
sub slurp {
  my $file = shift;
  
  local $/ = undef;
  open (FILE, '<', $file)
    || die "Cannot read contents of file $file: $!";
  binmode FILE;
  my $string = <FILE>;
  close FILE;

  return $string;
}

# Method:  require_module
# Purpose: Loads perl module using require.
#
# Params:  0: module's parent directory
#          1: module name
# Returns:
sub require_module {
  my ( $directory, $module ) = @_;

  # Verify module file exists
  my $filename = sprintf( '%s\%s.pm', $directory, $module );
  if ( !-e $filename ) {
    return sprintf( ERROR_MISSING_FILENAME(), $module, $filename );
  }

  # Require module filename
  eval { require $filename; };
  
  # If error occurs, return formatted message
  if ($@) {
    return sprintf( ERROR_INVALID_MODULE(), $module, $filename, $@ );
  }

  # Success
  return;
}

1;
