#################################################################
#                                                               #
#              valid_permission_constants.t                     #
#                                                               #
#   This program uses the Test::More and Test::Exception        #
#   modules to determine if  any of the core .mpex, .ibx, or    #
#   .pm scripts contain attempted uses of constants within the  #
#   IBEX::Permission and IBEX::Permission::Admin packages that  #
#   do not exist.  This situation would arise if a programmer   #
#   made a typo in the code and it was within a block that was  #
#   not always executed.                                        #
#   This type of situation would result in a fatal error if     #
#   the user were to encounter this code.                       #
#                                                               #
#   Program Flow:                                               #
#     Open database                                             #
#     Retrieve root dir from org table                          #
#     Retrieve all *.pm, *.mpex, and *.ibx files in $ROOT\root  #
#     and $ROOT\root\IBEX                                       #
#     Start looping through list of files                       #
#       If filename does not start with "site" and is not in    #
#       the list of file names to ignore...                     #
#         1. Get all IBEX::Permission::* constant uses          #
#         2. Attempt to use the constant.  If this does not     #
#            work, push the constant on to the list of          #
#            invalid constants.  If it does work, store the     #
#            constant as valid.                                 #
#         3. Report the list gathered from #2.                  #
#                                                               #
#   R. Rarey  07/07/2008                                        #
#                                                               #
#################################################################

use strict;
use Test::More 'no_plan';
use Test::Exception;

use lib '..';
use IBEX::Permission;
use IBEX::Permission::Admin;

#################################################################
# Test code starts below.  Nothing else needs to be changed.    #
#################################################################

# Get the 'ROOT' information from the database
use_ok('TestMethods');
our $ROOT = get_root();
ok($ROOT,'$ROOT has value');
ok(-e $ROOT, '$ROOT exists');

my @files;
if (@ARGV) {
	@files = @ARGV;
} else {
	@files = get_file_list($ROOT);
}
@files = grep { /\.(?:ibx|pm|mpex)$/ } @files;


# Store known valid constants as they are found, so we don't keep rechecking
# the same constants across multiple files
my %known_valid;

# Examine each file in the directory
foreach my $file (@files) {

  # Ignore files that start with "site"
  if ($file !~ /^site/i) {
    chomp;

    # Get IBEX::Permission::(Admin::)?CONSTANT uses
    open(F, $file);
    my @current_perms = grep(/IBEX::Permission(?:::Admin)?(?:::|\->)\w+\s*(?:\(?\W)/, (<F>));
    close(F);

    next unless @current_perms;

    my (@bad_perms, %standard_matches, %admin_matches);

    foreach(@current_perms) {
      map { $standard_matches{$_}++ } /IBEX::Permission(?:::|\->)(\w+)\s*(?:\(\)|;|[^\$])/g;
      map { $admin_matches{$_}++ }    /IBEX::Permission::Admin(?:::|\->)(\w+)\s*\(\)/g;
    }

    foreach(sort {$a cmp $b} keys(%standard_matches)) {
      next if $known_valid{$_} || ($_ eq 'Admin');
      unless (lives_ok(sub { IBEX::Permission->$_; }, "$_ is a valid permission constant")) {
        push(@bad_perms, $_);
      } else {
        $known_valid{$_}++;
      }
    }
    foreach(sort {$a cmp $b} keys(%admin_matches)) {
      next if $known_valid{"Admin::$_"};
      unless (lives_ok(sub { IBEX::Permission::Admin->$_; }, "Admin::$_ is a valid permission constant")) {
        push(@bad_perms, "Admin::$_");
      } else {
        $known_valid{"Admin::$_"}++;
      }
    }

    unless(ok(!@bad_perms, "All IBEX::Permission constants used by $file appear valid")) {
      diag("Invalid IBEX::Permission constants in $file" . vss_last_modified($file, 1) . ":");
      foreach(@bad_perms) {
        diag("  IBEX::Permission::$_");
      }
    }
  }
}
