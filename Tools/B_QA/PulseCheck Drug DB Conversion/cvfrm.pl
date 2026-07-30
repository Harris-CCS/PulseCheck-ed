################################################################################
##
##  Name:   cvfdbfrm.pl
##
##  Input:  N/A
##
##  Return: N/A
##
##  Description: This program clears the frm table and the formulary table.
##
##  Author:   Nick D'Andrea (ND), <Nick_D'Andrea@picis.com>
##  Company:  PICIS, Inc.
##  Version:  1.0
##  Created:  3/6/2009 9:06:49 AM Central Standard Time
##
################################################################################
use strict;
use Win32::ODBC;

my $DB = new Win32::ODBC('ibex');

## open log file
$DB->Sql("SELECT root FROM org WHERE site = 1");
$DB->FetchRow();
my $root = $DB->Data('root');
$root =~ s/\s+$//;

my $log_file_name = "${root}logs\\Drug DB Update\\update.log";
print "Opening log file - $log_file_name\n\n";
my $LOG;
unless ( open $LOG, '>>', $log_file_name ) {
  print "\n$0 : failed to open output file '$log_file_name' : $!\n";
  exit 0;
}

$| = 1;
my $debug_file_name = "${root}logs\\Drug DB Update\\debug.log";
print "Opening log file - $debug_file_name\n\n";
my $DBG;
unless ( open $DBG, '>>', $debug_file_name ) {
  print "\n$0 : failed to open output file '$debug_file_name' : $!\n";
  exit 0;
}

open STDERR, '>>', $debug_file_name;

my $error;
if ( $DB->Sql('TRUNCATE TABLE frm') ) {
  print "Failed to to clear frm table", $DB->Error(), "\n\n";
  print $DBG "Failed to to clear frm table - ", $DB->Error(), "\n\n";
  $error = 1;
}

if ( $DB->Sql('TRUNCATE TABLE formulary_match') ) {
  print "Failed to to clear formulary_match table", $DB->Error(), "\n\n";
  print $DBG "Failed to to clear formulary_match table", $DB->Error(), "\n\n";
  $error = 1;
}

$DB->Close();

unless ($error) {
  print "Formulary,Content Deleted\n";
  print $LOG "Formulary,,,,Content Deleted\n";
}

close $LOG;
close $DBG;
