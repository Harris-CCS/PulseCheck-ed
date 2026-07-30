#################################################################
#                                                               #
#                      dtfl_file_proc.t                         #
#                                                               #
#   This program uses the Test::More module to determine if     #
#   a dtfl.txt file exists in the site directories. If they     #
#   exist and are not empty, the test will fail.                #
#                                                               #
#   Debug Mode: Change the value of $debug to 1                 #
#      and the dtfl file will not be rolled over.               #
#                                                               #
#   Program Flow:                                               #
#      open database                                            #
#      while (reading sites)                                    #
#        retrieve root dir and site from org table              #
#        if dtfl.txt exists with data                           #
#          print error message                                  #
#          call log print routine                               #
#        else                                                   #
#          print ok message                                     #
#        endif                                                  #
#      endwhile                                                 #
#                                                               #
#   P. Milindawad  7/17/2006                                    #
#                                                               #
#################################################################

use strict;
use Test::More 'no_plan';
use_ok('IBEX::DB');
use TestMethods;

my $DB = IBEX::DB->create();
ok($DB, "Got database");

my @sites;
my $debug = 0;
my $root_dir = get_root();

my $SQL = "SELECT site FROM org";
while (my $res = $DB->select_rows($SQL)) {
  push(@sites, $res->{'site'}) unless $res->{'site'} == 255;
}

foreach(@sites) {
  my $working_dir = $root_dir.'inc\\'.$_;
  my $dtfl_file   = $working_dir.'\\dtfl.txt';
  $debug && diag("\nVerifying file [$dtfl_file]\n");

  if (-e $dtfl_file && -s $dtfl_file) {
    # The following test will fail
    ok (!-e $dtfl_file, "dtfl.txt exists for site [$_]");
    write_log_msgs($dtfl_file);
  } else {
    if (!-e $dtfl_file) {
      ok (!-e $dtfl_file, "dtfl.txt does not exist for site [$_]");
    } else {
      ok (-e $dtfl_file, "dtfl.txt exists but is empty for site [$_]");
    }
  }
}

sub write_log_msgs {
  my $old_dtfl_file = shift;

  # Rename dtfl.txt by appending date and time
  my $log_file_out=$old_dtfl_file.'.'. IBEX::Time::timestamp();
  rename $old_dtfl_file, $log_file_out;

  open my $log_file, "$log_file_out" || die "Cannot open $log_file_out";
  my $content = join('', <$log_file>);
  close $log_file;

  my %seen = ();
  my $skipped = 0;
  my @failures = split(/\n\n/, $content);
  foreach(@failures) {
    my @lines = split(/\n/, $_);

    # Create an identification 'key' from line numbers present in the dtfl.txt
    # entry.  Any other entries in the file with this key will not be displayed
    my $key_lines = join('', @lines[0..((@lines > 5) ? 4 : $#lines)]);
    my $key = join('', ($key_lines =~ /, line \d+/gim));
    if ($seen{$key}++) {
      $skipped++;
      next;
    }
    if (/\d{4}\t(\d+)/) {
      my $user = $DB->select_row("SELECT first + ' ' + last as name FROM drs where num=?", $1)->{'name'};
      if ($user =~ /\S/) {
        $_ .= " ($user)";
      }
    }
    diag("$_\n\n");
  }

  diag("\n$skipped duplicates removed") if $skipped;

  # In debug mode, the log file will be renamed back to dtfl.txt
  $debug && rename $log_file_out, $old_dtfl_file;
}