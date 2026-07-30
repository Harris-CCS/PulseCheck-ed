#################################################################
#                                                               #
#                possible_debug_code.t                          #
#                                                               #
#   This program uses the Test::More module to determine if     #
#   any of the core .mpex, .ibx, or .pm scripts contain         #
#   what appears to be a debug code created by a programmer     #
#   during development                                          #
#   The test will fail if it finds any line of code that        #
#   contains possible debug code.                               #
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
#            1. Store all lines that look like they have        #
#               debug code in them                              #
#                                                               #
#      When the loop is finished, check to ensure that the list #
#         of debug files does not contain any entries.  If      #
#         it does, print out dialogs that show the filename and #
#         its debug lines.                                      #
#                                                               #
#   JSH  12/18/2007                                             #
#                                                               #
#################################################################

use Test::More tests => 2;
use strict;

use_ok('TestMethods');

my $ignore_files = join('|', qw(apache_deny_attack site));
my @debug_stmts  = qw/ fatalsToBrowser \$debug\b wtf /;

#################################################################
# Test code starts below.  Nothing else needs to be changed.    #
#################################################################
my $ignore_files_regex = qr/(?:$ignore_files)/;
my (@files, @list, @debug_code);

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

    my @lines;
    open my $fh, $file or die "Cannot open file $file: $!";
    while (my $line = <$fh>) {
      if (grep { $line =~ /$_/; } @debug_stmts) {
        push @lines, $line;
      }
    }
    close $fh;

    if (@lines) {
      push @debug_code, {
                           file  => $file,
                           lines => \@lines
                         };
    }
  }
}

# If there is debug code found
if (!(ok((@debug_code == 0), "No debug code found"))) {
  diag("  Files with possible debug statements:");

  foreach my $entry (@debug_code) {
    diag("    Script: $entry->{'file'}" . vss_last_modified($entry->{'file'}, 1));
    diag("    \t" . join(", ", (@{$entry->{'lines'}})));
  }
}
