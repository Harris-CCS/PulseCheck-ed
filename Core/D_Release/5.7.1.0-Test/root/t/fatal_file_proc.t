#################################################################
#                                                               #
#                 fatal_file_proc.t                             #
#                                                               #
#   This program uses the Test::More module to determine if     #
#   a fatal.log file exists in the root directory. If the file  #
#   exists and is not empty, the test will fail.                #
#                                                               #
#   Debug Mode: Run with any character at the command line      #
#      and the fatal file will not be rolled over.              #
#                                                               #
#   Program Flow:                                               #
#      Open database                                            #
#      Retrieve root dir from org table                         #
#      Check for fatal.log in root directory                    #
#      If fatal.log exists and is not empty,                    #
#         process file                                          #
#                                                               #
#   P. Milindawad  7/14/2006                                    #
#                                                               #
#################################################################

use strict;
use Test::More tests => 4;
use_ok('IBEX::DB');
use_ok('IBEX::Time');
use TestMethods;

my $DB = IBEX::DB->create();
ok($DB, "Got database");

my $debug = 0;
my $root_root = get_root_root();

$debug && diag("Application Root directory is [$root_root]\n");

# Verify that fatal.log exists and contains something
my $fatal_file = $root_root.'\\fatal.log';
my $error_flag = (-e $fatal_file && -s $fatal_file);
ok(!$error_flag, "$fatal_file does not exist or is empty");

# If a valid file exists, call routine to write out the contents
if ($error_flag) {

  # Rename fatal.log by appending date and time
  my $log_file_out = $fatal_file.'.'.IBEX::Time::timestamp();
  rename $fatal_file, $log_file_out;

  open my $log_file, "$log_file_out" || die "Cannot open $log_file_out";
  my $content = join('', <$log_file>);
  close $log_file;

  my (%seen, $skipped);
  my @failures = split(/\n\n/, $content);
  foreach(@failures) {
    my @lines = split(/\n/, $_);

    # Create an identification 'key' from line numbers present in the first
    # line of the fatal.log entry.  Any other entries in the file with this
    # key will not be displayed.
    my $key = join('', ($lines[0] =~ /(?:;|line )\d+/gi));
    if ($seen{$key}++) {
      $skipped++;
      next;
    }
    if (/by user (\d+)/) {
      my $user = $DB->select_row("SELECT first + ' ' + last as name FROM drs where num=?", $1)->{'name'};
      if ($user =~ /\S/) {
        $_ .= " ($user)";
      }
    }
    diag("$_\n\n");
  }

  diag("\n$skipped duplicates removed") if $skipped;

  # In debug mode, the log file will be renamed back to fatal.log
  $debug && rename $log_file_out, $fatal_file;
}
