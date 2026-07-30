use strict;

## Package: IBEX::Scanner
##
## Purpose: Network scanner access and image acquisition
##
## Methods: new
##          acquire
##          available_scanners
##          extra_commands
##          is_available
##          resolutions
##          scanner
##          _exec
##          _load_extra_commands
##          
## Tests: IBEX_Scanner.t

package IBEX::Scanner;
use IBEX::AUTH;
use IBEX::Org;
use IBEX::OrgOptions;
use IBEX::OrgOptions::Admin;

use constant {
  # Constants controlling available resolution values. We don't want a site 
  # filling up their server's hard drive because they've decided to scan 
  # documents at 19,200 DPI.
  MAXIMUM_RESOLUTION => 1200,
  MINIMUM_RESOLUTION => 75,
};

use constant MULTIPAGE_SCANNER => {
  ID => -88,
  DESCRIPTION => 'Scanners',
  TYPE => 'S',
};

## Method:  new
##
## Purpose: Create a new IBEX::Scanner object
##
## Params:  0 - Configuration hash reference with the following:
##              scanner: Network scanner device name
##              root:    Path to ibex root ($ROOT)   [required]
##              site:    Site number ($SITE)
##
## Returns: New IBEX::Scanner object if provided scanner device name is
##          valid, otherwise undef.
sub new {
  my ($class, $config) = @_;
  
  my $self = {
    'available'   => [],
    'clscan_path' => $config->{'root'} . 'utils\\clscan.exe',
    'root'        => $config->{'root'},
    'site'        => $config->{'site'},
  };
  
  bless $self, $class;

  return unless -e $self->{'clscan_path'};
  if ($config->{'scanner'} =~ /\S/) {
    return unless $self->scanner($config->{'scanner'});
  }
  
  return $self;
}

## Method:  acquire
##
## Purpose: Acquire an image from the scanner
##
## Params:  0 - Scanner command line arguments hash reference with any
##              of the following:
##              multi:      Boolean flag to specify multi-page document acquire
##              resolution: Resolution setting (from resolutions())
##              
## Returns: Reference to a list of retrieved files. If acquire fails, the list
##          is empty.
sub acquire {
  my ($self, $config) = @_;

  my $ext = 'jpg';
  my @args = (
    {'SetJpegQuality' => '100'},
    {'SetResolution'  => $config->{'resolution'}},
  );
  
  # If configured for multi-page retrieval, set the source and the
  # multi-page flag.
  if ($config->{'multi'}) {
    $ext = 'pdf';
    push(@args, 'SetADF', 'SetMultiPage');
  }
  
  my $file = $self->{'root'} . 'temp\\' . $IBEX::AUTH::USER . '_scan_' . time();
  unshift(@args, {'SetFileName' => "$file.$ext"});  
  
  my @results = $self->_exec(@args);

  # CLScan will rename the file depending on how many pages we actually get.
  # Because someone could scan a single page on a multi-page scanner, we have
  # to check for the existence of two possible resulting files and proceed
  # accordingly.
  my ($check_file, $multiple_pages);
  if (-s "${file}01.$ext") {
    $check_file = "${file}01.$ext";
  } elsif (-s "$file.$ext") {
    $multiple_pages = 1;
    $check_file = "$file.$ext";
  }
  
  my @scan_files = $check_file ? ($check_file) : ();
  if ($multiple_pages) {
    require 'lib31.ibx';
    @scan_files = @{IBEX::IMAGES::convert_format($check_file)};
    
    # When we get back more than one page for a document that was supposed to
    # be multi-page, remove the original file. It is no longer needed.
    unlink $check_file if (@scan_files > 1);
  }
 
  return \@scan_files;
}

## Method:  available_scanners
##
## Purpose: Retrieve a list of available network scanner device names
##
## Params:  None
##
## Returns: List of network scanner device names.
sub available_scanners {
  my $self = shift;

  unless(@{$self->{'available'}}) { 
    my @scanners;
    foreach(reverse ($self->_exec('GetScanners'))) {
      # TODO: These seem to differ by driver. Make them configurable?
      next if /^(?:Supported|Available) scanners:$/i;
      last if /^\QInfinity DllMain()!/;
      push(@scanners, $_);
    }
    
    $self->{'available'} = [sort { lc $a cmp lc $b } @scanners];
  }
  
  return @{$self->{'available'}};
}

## Method:  extra_commands
##
## Purpose: Retrieve a scalar of extra commands to be used for a particular
##          scanner.
##
## Params:  Scanner name (defaults to currently set scanner if not provided)
##
## Returns: Commands hash reference, with 'single' and 'multi' keys for
##          single-page and multi-page retrieval.
sub extra_commands {
  my $self = shift;
  my $scanner = shift;

  $self->_load_extra_commands() unless defined $self->{'extra_commands'};
  
  if ($self->{'scanner'} && !$scanner) {
    $scanner = $self->{'scanner'};
  }
  $scanner = lc $scanner;
  
  if (exists $self->{'extra_commands'}->{$scanner}) {
    return $self->{'extra_commands'}->{$scanner};
  }
  
  return {'single' => '', 'multi' => ''};
}  

## Method:  is_available
##
## Purpose: Determine if a provided network scanner device name is in the
##          list of available scanners
##
## Params:  0 - Network scanner device name
##
## Returns: Boolean for whether or not the device is available
sub is_available {
  my ($self, $scanner) = @_;
  
  return grep { $_ eq $scanner } ($self->available_scanners($scanner));
}

## Method:  resolutions
##
## Purpose: Retrieve a list of resolutions supported by the scanner
##
## Params:  None
##
## Returns: List of resolutions supported by the scanner
sub resolutions {
  my $self = shift;

  my %resolutions;
  foreach($self->_exec('GetResolutions')) {
    next unless (/^\d+/ || /,/); # Looks like a line listing resolutions
    my @matches = (/\b(\d+)\b/g);
    @resolutions{@matches} = ((1) x @matches);
  }
  
  # Additional checks to remove invalid resolutions
  return grep { 
    ($_ >= MINIMUM_RESOLUTION) && 
    ($_ <= MAXIMUM_RESOLUTION) && 
    ($_ % 25 == 0) # Resolutions are generally evenly divisible by this number.
  } sort { $a <=> $b } keys %resolutions;
}

## Method:  scanner
##
## Purpose: Retrieve (and optionally set) the current network scanner
##          device name. For set to work, device must be available
##
## Params:  0 - Optional network scanner device name
##
## Returns: Current network scanner device name
sub scanner {
  my ($self, $scanner) = @_;
  
  if ($scanner =~ /\S/ && $self->is_available($scanner)) {
    $self->{'scanner'} = $scanner;
  }
  
  return $self->{'scanner'}; 
}

## Method: get_all_patient_images
##
## Purpose: Return all images for a given ibex in a single PDF file.
##
## Params: 1 - ibex
##
## Returns: PDF binary
sub get_all_patient_images {
  my ($self, $ibex) = @_;

  my $year = substr($ibex, 0, 4);
  my $month = substr($ibex, 4, 2);
  my $day = substr($ibex, 6, 2);

  my $doc_href;

  # Build the image path.
  my $IMAGE_PATH = $self->{'root'} . $IBEX::DIR . 'scan' . $IBEX::DIR . $year . $IBEX::DIR . $month . $IBEX::DIR . $day;

  return unless -d $IMAGE_PATH;

  my @files;
  opendir my $dir, $IMAGE_PATH;
  # Only get jpg files with the ibex number.
  @files = grep { /^$ibex.*\.jpg$/ } readdir ($dir);
  closedir $dir;

  # Sort filenames on losecs (doc identifer), then page number.
  my @files = sort {
    ($b =~ /^$ibex(\d+)\./)[0] <=> ($a =~ /^$ibex(\d+)\./)[0]
    ||
    ($a =~ /^$ibex\d+\.(\d{3})/)[0] <=> ($b =~ /^$ibex\d+\.(\d{3})/)[0]
    ||
    ($a =~ /^$ibex\d+\.\d{3}-?(\d*)/)[0] <=> ($b =~ /^$ibex\d+\.\d{3}-?(\d*)/)[0]
  } @files;

  # Prepend directory to filenames.
  @files = map { $IMAGE_PATH. $IBEX::DIR . $_ } @files;

  # Generate file list string, separated by spaces.
  my $file_list = join ' ', @files;
  # Generate random temp file name for saving PDF to.
  my $temp_file = $self->{'root'} . $IBEX::DIR . 'temp' . $IBEX::DIR . time() . '_' . int(rand(100000)) . '.pdf';

  # Get the current site DPI and use it with ImageMagick to generate the PDF.
  my $dpi = $self->get_multipage_scanner_dpi();
  $dpi = '-density ' . $dpi if $dpi; # If VALID_OPTS is empty, we are in trouble anyway; leave $dpi entirely blank

  # Finally, execute ImageMagick command to generate PDF.
  my $cmd = $self->{'root'} . $IBEX::DIR . 'utils' . $IBEX::DIR . 'ImageMagick' . $IBEX::DIR . qq[convert $dpi $file_list $temp_file];
  `$cmd`;

  # Read the temp PDF file.
  my $binary;
  open my $file, '<', $temp_file;
  binmode $file;
  while (<$file>) {
    $binary .= $_;
  }
  close $file;

  # Delete the temp file since we no longer need it.
  unlink $temp_file;
  
  # Return the binary data.
  return $binary;
}

## Method:  _exec
##
## Purpose: Execute clscan command line calls and return the execution output
##
## Params:  0+ - Command arugments
##
## Returns: clscan output
sub _exec {
  my $self = shift;
  my @args = @_;
  
  my $cmd;
  foreach my $arg (@args) {
    if (ref $arg eq ref {}) {
      foreach(keys %{$arg}) {
        next unless $arg->{$_} =~ /\S/;
        $cmd .= qq[ /$_ "$arg->{$_}"];
      }
    } else {
      $cmd .= ' /' . $arg;
    }
  }
  
  # Need to set the scanner name unless we are getting the scanner list
  if ($cmd !~ /SetScanner/ && $cmd !~ /GetScanners/) {
    $cmd = ' /SetScanner "' . $self->scanner() . '"' . $cmd;
  }
  
  my $ec = $self->extra_commands($self->{'scanner'});
  my $extra_commands = ($cmd =~ /SetADF/ ? $ec->{'multi'} : $ec->{'single'});
  $cmd .= ' ' . $extra_commands if $extra_commands =~ /\S/;
  
  # Don't write out a log file for simple settings requests, just for
  # actual scans.
  if($cmd =~ /SetFileName/) {
    require IBEX::Time;
    my $log_file = $self->{'root'} . 'temp\\' . $IBEX::AUTH::USER . '_scan_' . IBEX::Time::timestamp() . '.txt';
    $cmd .= ' /LogToFile "' . $log_file . '"';
  }
  
  $cmd = '"' . $self->{'clscan_path'} . '"' . $cmd;
  
  # This $IBEX::AUTH::USER / SetFileName check is for unit testing purposes.
  # `$cmd` should almost always be assigned to $res, but sometimes we skip it for 
  # testing. (Don't want scanners in the office trying to acquire images without
  # any user input.)
  my $res;
  if ($IBEX::AUTH::USER || $cmd !~ /SetFileName/) {
    $res = `$cmd`; 
  }
  
  return grep { /\S/ } split(/\n/, $res);
}

## Method:  _load_extra_commands
##
## Purpose: Some scanners may need additional command line arguments supplied 
##          in order to work. Check for a scanner device config file and, if
##          it exists, load its content for use in _exec.
##
##          The lines in this config file are of the format:
##            Scanner Name=Commands1|Command2
##
##          Where Commands1 are run for single page scans or general operations
##          and Commands2 are run for multi-page scans. Multiple commands can
##          be included in each, and both are not required.
##
## Params:  None
##
## Returns: None
sub _load_extra_commands {
  my $self = shift;
  
  $self->{'extra_commands'} = {};
  my $cfg_file = $self->{'root'} . '\\inc\\' . $self->{'site'} . '\\scanners.cfg';
  if (-e $cfg_file) {
    open my $cfg, '<', $cfg_file; 
    while(<$cfg>) {
      chomp;
      next if (/^\s*#/ || !/\S/);
      my ($scanner, $commands) = split(/\s*=\s*/, $_, 2);
      my ($single, $multi) = split(/\s*\|\s*/, $commands);
      $self->{'extra_commands'}->{lc $scanner} = {
        'single' => $single,
        'multi'  => $multi,
      };
    }
    close $cfg;
  }
  
  return;
}

### Method: get_current_dpi
###
### Purpose: Get the selected resolution from site admin; if that's not valid then use the default.
### 
### Params: 0
###
### Returns: Selected resolution from site admin.
sub get_multipage_scanner_dpi {
  my $self = shift;

  my $dpi_index = IBEX::OrgOptions::SCAN_CONVERT_DPI;
  my $selected_dpi = IBEX::Org->new($IBEX::AUTH::USER_SITE)->org_options(1)->get_option($dpi_index);
  my $dpi;
  
  foreach my $dpi_option (@{ IBEX::OrgOptions::Admin::VALID_OPTS->{$dpi_index}}) {
    $dpi ||= $dpi_option->{'description'}; # First item in VALID_OPTS is default; use this in case $selected_dpi isn't valid ('X' for example)
    if ( $dpi_option->{'value'} eq $selected_dpi ) {
      $dpi = $dpi_option->{'description'};
      last;
    }
  }

  return $dpi;
}

1;
