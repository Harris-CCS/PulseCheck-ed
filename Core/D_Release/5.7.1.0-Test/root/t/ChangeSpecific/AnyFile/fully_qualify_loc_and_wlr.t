#################################################################
#                                                               #
#               fully_qualify_loc_and_wlr.t                     #
#                                                               #
#   This program uses the Test::More module to determine if     #
#   any of the core .mpex, .ibx, or .pm scripts contain         #
#   calls to the loc() and/or wlr() subroutines that are now    #
#   defined in the IBEX::Utils package, but are not fully-      #
#   qualified and are within a script that is not using lib40.  #
#   This type of situation would result in a fatal error if     #
#   the user were to encounter a call to loc() or wlr().        #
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
#            1. Retrive all lines with loc/wlr calls in them    #
#            2. See if the program is using lib40.  If not, it  #
#               may have problems:                              #
#                 - Parse the lines.  Store any that are making #
#                   calls to loc() or wlr(), but are not fully- #
#                   qualifying the call.                        #
#            3. Report the list gathered from #2.               #
#                                                               #
#   R. Rarey  06/06/2008                                        #
#                                                               #
#################################################################

use Test::More 'no_plan';
use lib '..';
use strict;

my $ignore_files = join('|', qw(apache_deny_attack site));

#################################################################
# Test code starts below.  Nothing else needs to be changed.    #
#################################################################

# Get the 'ROOT' information from the database
use_ok('Win32::ODBC');
use_ok('TestMethods');
my $DB = new Win32::ODBC('ibex');
ok($DB,"got database");
$DB->Sql("SELECT root from org WHERE site=1");
$DB->FetchRow();
our $ROOT = $DB->Data('root');
ok($ROOT,'$ROOT has value');
ok(-e $ROOT, '$ROOT exists');

my $ignore_files_regex = qr/(?:$ignore_files)/;
my (@files, @list);

if (@ARGV) {
	@files = @ARGV;
} else {
	@files = get_file_list($ROOT);
}
@files = grep { /\.(ibx|pm|mpex)$/ } @files;

# Examine each file in the directory
foreach my $file (@files) {

  # Ignore files that start with "site" or are in the ignore list
  if ($file !~ $ignore_files_regex) {
    chomp;

    open(F, $file);
    my @lines = (<F>);
    close(F);

    # Get loc/wlr subroutine calls
    my @loc_wlr_lines = grep(/\&?(?:loc|wlr)(\(.*\))?\s*(?:;|\s+|\})/, @lines);
    next unless @loc_wlr_lines;

    # See if this script is using lib40
    my $use_lib40 = grep(/use lib40/, @lines);

    # See if this script is using IBEX::Utils
    my $use_utils = grep(/use IBEX::Utils/, @lines);

    my @sub_lines = grep(/sub\s+(loc|wlr)/, @lines);

    # If this script is not using lib40...
    unless ($use_lib40) {
      my @final_lines;
      my @DB_package_lines;

      # Parse each line that had loc/wlr calls
      foreach(@loc_wlr_lines) {

        # Remove the extra whitespace
        s/^\s+//;
        s/\s+$//;

        # See what subroutine is being called
        /(loc|wlr)/;

        my $f = $1;

        next if grep { /$f/ } @sub_lines;

        # If this is a call to IBEX::DB::(loc|wlr), and the script is using
        # IBEX::Utils, store the line because the script should be using
        # IBEX::Utils::(loc|wlr), not IBEX::DB::(loc|wlr).
        if (/DB::$f/ && $use_utils) {
          push(@DB_package_lines, $_);

        # Skip this call if this is a subroutine declaration,
        # or appears to be a fully-qualified call
        # or appears to be a variable declaration
        # or has a comment preceding the call
        # or does not appear to be an actual subroutine call
        # or is a call to a subroutine that ends with wlr or loc
        } else {
          next if /sub\s+$f/ || /::$f/ || /\$$f/ || /#.*$f/ || (!/\&$f/ && !/$f\s*\(/) || /\w$f/;
          push(@final_lines, $_);
        }
      }

      # Test the outcome
      unless(ok(!@DB_package_lines, "$file is not calling loc or wlr in the IBEX::DB package")) {
        diag("IBEX::DB::loc and/or IBEX::DB::wlr calls in $file" . vss_last_modified($file, 1) . ":");
        foreach(@DB_package_lines) {
          diag("  $_");
        }
      }

      unless(ok(!@final_lines, "$file only has fully-qualified calls to loc and wlr")) {

        # If we get here, this file has non-fully-qualified loc/wlr calls.
        # Report them.
        diag("Non-fully qualified loc and/or wlr calls in $file" . vss_last_modified($file, 1) . ":");
        foreach (@final_lines) {
          diag("  $_");
        }
      }
    }
  }
}