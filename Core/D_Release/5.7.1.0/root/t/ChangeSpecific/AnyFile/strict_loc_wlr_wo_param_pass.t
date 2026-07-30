#################################################################
#                                                               #
#                strict_loc_wlr_wo_param_pass.t                 #
#                                                               #
#   This program uses the Test::More module to determine if     #
#   any of the core .mpex, .ibx, or .pm scripts contain calls   #
#   to loc or wlr, are using strict, and do not pass a value to #
#   loc or wlr.  This is bad because the if the program is      #
#   using strict, the variable used for the value assignment    #
#   is most likely scoped locally, making it impossible for     #
#   lib40 to access the variable.  So they must be passed in.   #
#																																#
#   Note that any file names that start with "site" are skipped.#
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
#            1. Check to see if file is using strict.           #
#            2. If file is using strict, find all non-comment   #
#               calls to wlr and loc, and store the file name   #
#               if any of the calls are not passing the value   #
#               to the subroutines.                             #
#      When the loop is finished, check to ensure that the list #
#         of bad loc/wlr calls does not contain any entries.    #
#         If it does, print out dialogs that show the offending #
#         filenames.                                            #
#                                                               #
#   R. Rarey  12/13/2007                                        #
#                                                               #
#################################################################

use Test::More tests => 4;
use strict;

my $ignore_files = join('|', qw(apache_deny_attack site));

#################################################################
# Test code starts below.  Nothing else needs to be changed.    #
#################################################################

# Get the 'ROOT' information from the database
use_ok('TestMethods');
our $ROOT = get_root();
ok($ROOT,'$ROOT has value');
ok(-e $ROOT, '$ROOT exists');

my (@files, @bad_files);
my $ignore_files_regex = qr/(?:$ignore_files)/;

if (@ARGV) {
	@files = @ARGV;
} else {
	@files = get_file_list($ROOT);
}
@files =  grep { /\.(?:ibx|pm|mpex)$/ } @files;

# Examine each file in the directory
foreach my $file (@files) {

  # Ignore files that start with "site" or are in the ignore list
  if ($file !~ $ignore_files_regex) {
    chomp;

    open(F, $file);
    my @lines = grep { !/^\s*#/ } (<F>);
    close(F);

    my $strict = grep { /use strict/ } @lines;
    next unless $strict;

    my @bad_lines = grep { !/#.*(?:wlr|loc)/ } (grep { /\W(?:wlr|loc)\(\)/ } @lines);
    push(@bad_files, $file) if (@bad_lines);
  }
}

# If there are bad calls to loc/wlr found
if (!(ok((@bad_files==0),"No parameterless calls to loc or wlr found in programs using strict"))) {
  diag("  Files calling loc/wlr without passing parameters:");

foreach my $entry (@bad_files) {
    diag("    File: $entry" . vss_last_modified($entry, 1));
  }
}
