################################################################################
##
##  Name:   cvfdbtrx_prescription.pl
##
##  Input:  N/A
##
##  Return: N/A
##
##  Description: This program converts the medications on the trx table to
##               free text for the First DataBank conversion.
##
##  Author:   Nick D'Andrea (ND), <Nick_D'Andrea@picis.com>
##  Company:  PICIS, Inc.
##  Version:  2.0
##  Created:  3/6/2009 9:05:15 AM Central Standard Time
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

$| = 1;
my $debug_file_name = "${root}logs\\Drug DB Update\\debug.log";
my $DBG;
unless ( open $DBG, '>>', $debug_file_name ) {
    print "\n $0 : failed to open output file ", $debug_file_name, " : $!\n";
}

open STDERR, '>>', $debug_file_name;

my $log_file_name = "${root}logs\\Drug DB Update\\update.log";
my $LOG;
unless ( open $LOG, '>>', $log_file_name ) {
    debug_log( "\n$0 : failed to open output file '$log_file_name' : $!" );
    exit 0;
}

debug_log( "Gather the rx table info for past prescriptions." );
my $drug_count = 0;
$DB->Sql("SELECT count(ibex) as cnt FROM rx");
$DB->FetchRow();
$drug_count = $DB->Data('cnt');
$DB->Sql("SELECT COUNT(DISTINCT(ibex)) AS cnt FROM rx WHERE type = 'A'");
$DB->FetchRow();
my $pat_cnt = $DB->Data('cnt');
debug_log( "loaded $drug_count prescriptions for $pat_cnt patients." );

debug_log( "Updating the trx table for past active prescriptions." );
if ( defined $DB->Sql("UPDATE rx SET status='C' WHERE status='A'") ) {
  debug_log( "Unable to perform update of the trx table: " . $DB->Error() );
}
debug_log( "Updating the rx table for past prescriptions. Completed\n" );

$DB->Sql("SELECT count(ibex) as cnt FROM rx WHERE status = 'C'");
$DB->FetchRow();
$drug_count = $DB->Data('cnt');
my $msg = "Prescriptions,,,,Converted $drug_count Prescriptions for $pat_cnt patients to free text\n";
debug_log( $msg );
print $LOG $msg;

close $LOG;
close $DBG;

################################################################################
##
##  Subname: debug_log
##
##  Parameter(s): $root   - root directory
##                $string - string to be logged into debug file
##
##  Return(s): N/A
##
##  Description: loggs info into debug file
##
################################################################################
sub debug_log {
    my $string = shift;

    print "$string\n";
    print $DBG scalar( localtime() ), " $string\n";
}
