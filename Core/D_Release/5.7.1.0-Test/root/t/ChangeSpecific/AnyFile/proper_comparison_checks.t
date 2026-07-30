#################################################################
#                                                               #
#               proper_comparison_checks.t                      #
#                                                               #
#   This program uses the Test::More module to determine if     #
#   any of the core .mpex, .ibx, or .pm scripts contain         #
#   logic that is testing values for whitespace using gt ' ',   #
#   lt ' ', le ' ', or ne ' '.  We have decided these are bad,  #
#   and are enforcing the use of =~ /\S/ and !~ /\S/ as the     #
#   correct alternative.                                        @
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
#            1. Check for improper whitespace checks            #
#      When the loop is finished, output any offending files    #
#                                                               #
#   R. Rarey  11/05/2008                                        #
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
my (@list, @files);

if (@ARGV) {
	@files = @ARGV;
} else {
	@files = get_file_list($ROOT);
}
@files = grep { /\.(?:ibx|pm|mpex)$/ } @files;

# Examine each file in the directory
foreach my $file (@files) {

  # Ignore files that start with "site" or are in the ignore list
  if ($file !~ $ignore_files_regex) {
    chomp($file);

    open(F, $file);
    my @lines = <F>;
    close(F);

    my $errs;
    my $i = 1;
    foreach(@lines) {
    	if (/((gt|ne|l[te])\s*(?:' '|" "))/) {
    		my $check = $1;
    		unless (/#.+\Q$check/) {
	    		$errs++;
  	  		diag("Found an improper whitespace check $1 in $file at line $i");
  	  	}
    	}
    	$i++;
    }
   	unless(ok(!$errs, "No improper whitespace checks found in $file")) {
   		diag("Found $errs improper whitespace checks in $file" . vss_last_modified($file, 1));
   	}
  }
}