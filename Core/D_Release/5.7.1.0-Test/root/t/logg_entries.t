#################################################################
#                                                               #
#                        logg_entries.t                         #
#                                                               #
#   This program uses the Test::More module to report entries   #
#   in the logg table of a certain type that have occurred      #
#   since the most recently-reported entry from the last        #
#   program execution, or in the past 48 hours if there is no   #
#   record of the last execution.                               #
#                                                               #
#   Program Flow:                                               #
#      Connect to database.                                     #
#      Figure out when the last reported error occurred, or     #
#        find a timestamp for 48 hours prior.                   #
#      Read entries from logg table that have a logdate         #
#        timestamp after the last reported timestamp, saving    #
#        the most recent entry's timestamp for later use.       #
#      Print entries if they are found.                         #
#                                                               #
#      When the loop is finished, write the latest timestamp    #
#        out to the __DATA__ section of this file for use the   #
#        next time the script is run.  This script assume that  #
#        the timestamp to replace is the last line of this      #
#        file...  So make sure it stays that way.               #
#                                                               #
#   R. Rarey  01/12/2007                                        #
#                                                               #
#################################################################

use Test::More tests => 3;
use_ok('IBEX::Time');
use_ok('IBEX::DB');
use strict;

use constant SECONDS_IN_MINUTE => 60;
use constant MINUTES_IN_HOUR   => 60;
use constant HOURS_IN_DAY      => 24;
use constant SECONDS_IN_DAY    => SECONDS_IN_MINUTE * MINUTES_IN_HOUR * HOURS_IN_DAY;
use constant LAST_READ         => 'logg_entries.dat';

my @error_codes = qw(G H K L);
my @columns     = qw(logdate site usr ip ref status reason refer);
my @ignore_files= qw(ibex2d ibex2e);

# Get the time of the last error that was reported by this script
open my $logg, '<', LAST_READ;
chomp(my $last_read = <$logg>);
close($logg);

# If the last read time cannot be found, default to previous 48 hours
if ($last_read !~ /\S/) {
  $last_read = IBEX::Time::timestamp((time) - (2 * SECONDS_IN_DAY));
}

my @err_list;
my $status_list = join("','",@error_codes);
my $column_list = join(",",@columns);
my $ignore_list = join("','",@ignore_files);

my $DB = IBEX::DB->create();

# Read appropriate entries from the database
my $sql = "SELECT $column_list FROM logg WHERE logdate>$last_read AND status IN ('$status_list') AND ref NOT IN ('$ignore_list') ORDER BY logdate";
while (my $res = $DB->select_rows($sql)) {
  $last_read = $res->{'logdate'};

  # Skip site 5 K errors since it was set up incorrectly and is a constant
  # problem
  next if ($res->{'site'} eq '5' && $res->{'status'} eq 'K');

  push(@err_list, $res);
}

foreach my $href (@err_list) {
  my $usr = $href->{'usr'};
  my $res;
  if (!$usr && $href->{'reason'} =~ /^seedG77a/) {
    my $athkey = $href->{'reason'};
    $athkey =~ s/^seedG77a=.//;
    $res = $DB->select_row("SELECT drs.first, drs.last FROM drs,ath WHERE drs.num = ath.usr AND ath.athkey='$athkey'");
  } elsif ($usr) {
    $res = $DB->select_row("SELECT first, last FROM drs WHERE num=$usr");
  } else {
    next;
  }
  $href->{'name'} = $res->{'first'} . ' ' . $res->{'last'};
}

$last_read = $last_read || IBEX::Time::timestamp();

# If there were errors found
unless (ok(!@err_list, "No errors found")) {
  diag("  Error listing:");

  # Print them all out
  foreach(@err_list) {
    diag("    " . join("\t",values(%{$_})));
  }

  # Replace the previous timestamp in the dat file with the new one
  open my $logg, '>', LAST_READ;
  print $logg $last_read;
  close($logg);
}