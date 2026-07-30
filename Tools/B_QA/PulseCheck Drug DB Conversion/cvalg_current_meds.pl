################################################################################
##
##  Name:   cvfdbalg_current_meds.pl
##
##  Input:  N/A
##
##  Return: N/A
##
##  Description: This program converts all the allergies and current medications
##               in the alg table to free text for the First DataBank
##               conversion.
##
##  Author:   Nick D'Andrea (ND), <Nick_D'Andrea@picis.com>
##  Company:  PICIS, Inc.
##  Version:  1.0
##  Created:  3/6/2009 9:01:27 AM Central Standard Time
##
################################################################################
use strict;
use Win32::ODBC;

my $alg_ibex_cnt_sql         = "SELECT COUNT(DISTINCT(ibex)) AS cnt FROM alg WHERE type = 'A'";
my $current_med_ibex_cnt_sql = "SELECT COUNT(DISTINCT(ibex)) AS cnt FROM alg WHERE type = 'M'";
my $alg_update_sql           = "UPDATE alg SET drug = 'ft', parent_id = 'ft', alg_drug_id = 'ft', cat = 0, class = 0 WHERE type = 'A'";
my $current_med_update_sql   = "UPDATE alg SET drug = 'ftm', cat = 0, class = 0 WHERE type = 'M' AND drug != 'ft'";

my $DB = new Win32::ODBC('ibex');

## open log file
$DB->Sql("SELECT root FROM org WHERE site = 1");
$DB->FetchRow();
my $root = $DB->Data('root');
$root =~ s/\s+$//;

$| = 1;
my $debug_file_name = "${root}logs\\Drug DB Update\\debug.log";
my $DBG;
unless ( open $DBG, '>>', $debug_file_name ) {
  print "\n$0 : failed to open output file '$debug_file_name' : $!";
  exit 0;
}

open STDERR, '>>', $debug_file_name;

my $log_file_name = "${root}logs\\Drug DB Update\\update.log";
debug_log("Opening log file - $log_file_name\n");
my $LOG;
unless ( open $LOG, '>>', $log_file_name ) {
  debug_log("\n$0 : failed to open output file '$log_file_name' : $!");
  exit 0;
}

my( $alg_cnt, $cm_cnt, $alg_pat_cnt, $cm_pat_cnt );

$DB->Sql($alg_ibex_cnt_sql);
$DB->FetchRow();
$alg_pat_cnt = $DB->Data('cnt');

$DB->Sql($current_med_ibex_cnt_sql);
$DB->FetchRow();
$cm_pat_cnt = $DB->Data('cnt');

debug_log("Updating Allergies to free text\n");
if ( defined $DB->Sql($alg_update_sql) ) {
  debug_log( "Unable to perform update drug to 'ft' in the alg table for Allergies: " . $DB->Error() );
} else {
  $alg_cnt = $DB->RowCount();
}
debug_log("Updating Allergies to free text completed\n");

debug_log("Updating Current Meds to free text\n");
if ( defined $DB->Sql($current_med_update_sql) ) {
  debug_log( "Unable to perform update the alg table for Current Meds: " . $DB->Error() );
} else {
  $cm_cnt = $DB->RowCount();
}
debug_log("Updating Current Meds to free text completed\n");

my $msg = "Patient Allergies,,,,Converted $alg_cnt Allergies for $alg_pat_cnt patients to free text\n";
debug_log($msg);
print $LOG $msg;

$msg = "Patient Current Meds,,,,Converted $cm_cnt Current Meds for $cm_pat_cnt patients to free text\n";
debug_log($msg);
print $LOG $msg;

close $LOG;
close $DBG;

################################################################################
##
##  Subname: debug_log
##
##  Parameter(s): $string - string to be logged into debug file
##
##  Return(s): N/A
##
##  Description: loggs info into debug file
##
################################################################################
sub debug_log {
  my $string = shift;

  print "$string";
  print $DBG scalar( localtime() ), " $string";
}
