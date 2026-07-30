#################################################################
#                                                               #
#                possible_debug_files.t                         #
#                                                               #
#   This program uses the Test::More module to determine if     #
#   any of the core .mpex, .ibx, or .pm scripts contain         #
#   what appears to be a debug file created by a programmer     #
#   during development                                          #
#   The test will fail if it finds any file paths that are      #
#   opened in a script and contain variations of "debug" or     #
#   "temp" and do not make reference to "root."                 #
#                                                               #
#   There are certain files that are no longer part of          #
#   Pulsecheck, but are still stored in the $ROOT\root folder.  #
#   These files do not need to be checked, and are stored in    #
#   the @ignore_files list.                                     #
#                                                               #
#   Program Flow:                                               #
#      Open database                                            #
#      Retrieve root dir from org table                         #
#      Retrieve all *.pm, *.mpex, and *.ibx files in $ROOT\root #
#      Start looping through list of files                      #
#         If filename does not start with "site" and is not in  #
#            the list of file names to ignore...                #
#            1. Retrieve all lines that have open in them       #
#            2. Store lines that look like leftover debug files #
#      When the loop is finished, check to ensure that the list #
#         of debug files does not contain any entries.  If      #
#         it does, print out dialogs that show the filename and #
#         its debug files.                                      #
#                                                               #
#   R. Rarey  04/17/2007                                        #
#                                                               #
#################################################################

use Test::More tests => 3;
use strict;
use_ok('TestMethods');
use_ok('CommandLine');

my $ignore_files = join('|', qw(apache_deny_attack site));

#################################################################
# Test code starts below.  Nothing else needs to be changed.    #
#################################################################
my $ignore_files_regex = qr/(?:$ignore_files)/;
my (@files, @list);

if (@ARGV) {
	@files = @ARGV;
} else {
	@files = get_file_list( get_root() );
}
@files = grep { /\.(?:ibx|pm|mpex)$/ } @files;

# Examine each file in the directory
foreach my $file (@files) {
	next unless -e $file;

  # Ignore files that start with "site" or are in the ignore list
  if ($file !~ $ignore_files_regex) {
    chomp;
    my @debug_files;

    open(F, $file);
    my @lines = grep(/open[ (]/, (<F>));
    close(F);

    foreach (@lines) {
      s/^\s+//;

      # Ignore comments, prints, javascript window stuff, and the opendir command
      next if (/^#/ || /^print/ || /javascript|window/ || /opendir/);
      s/^if\s*\(?\s*//;
      s/^open[ (]+//;
      s/\).*$|;$//;
      s/[+>']+//;
      /(?:my |our )?(\$?\w+)[, ]/;

      # Get the filehandle and path specified in this line
      my $fh = $1;
      s/\Q$fh//;
      my $path = $_;
      $path =~ s/^(?:my |our )?[, .]+//;
      $path =~ s/\s+$//;

      # Check it
      if (($fh =~ /(?:te?mp|de?bu?g|nuts|wtf)/i) && ($path =~ /\S/ && $path !~ /(?:template|root|\$)/i)) {
     		push(@debug_files, "FH: \"$fh\"\tPATH: $path");
      }
    }

    if (@debug_files) {
      push(@list, {'file' => $file, 'debug_list' => \@debug_files});
    }
  }
}

# If there are debug files found
if (!(ok((@list==0),"No debug files found"))) {
  diag("  Possible debug files:");

  foreach my $entry (@list) {
    diag("    Script: $entry->{'file'} (Last Modified by: " . responsible_user($entry->{'file'}) . ')');
    diag("    \t" . join(", ", (@{$entry->{'debug_list'}})));
  }
}

sub get_checkout_user {
  my $file = shift;
  
  my $p4 = P4Wrapper::CommandLine->new({'port' => TestMethods::P4PORT()});
  return lc $p4->file_checked_out($file);
}

sub responsible_user {
  my $file = shift;
  
  my $user = get_checkout_user($file);
  if (!$user) {
    my $p4 = P4Wrapper::CommandLine->new({'port' => TestMethods::P4PORT()});
    $user = $p4->last_modified($file);
  }
  
  return P4Wrapper::CommandLine::USERS()->{$user};
}