################################################################################
##
##  Name:   cvfdbidx.pl
##
##  Input:  N/A
##
##  Return: N/A
##
##  Description: This program updates the drug categories to FDB
##
##  Author:   Nick D'Andrea (ND), <Nick_D'Andrea@picis.com>
##  Company:  PICIS, Inc.
##  Version:  1.0
##  Created:  5/27/2009 9:06:49 AM Central Standard Time
##
################################################################################
use strict;
use Win32::ODBC;

my $DB = new Win32::ODBC('ibex');

$DB->Sql("SELECT root FROM org WHERE site = 1");
$DB->FetchRow();
my $root = $DB->Data('root');
$root =~ s/\s+$//;

## open log file
my $log_file_name = "${root}logs\\Drug DB Update\\update.log";
print "\n\n\n\n\nOpening log file - $log_file_name\n\n";
my $LOG;
unless ( open $LOG, '>>', $log_file_name ) {
  print "\n$0 : failed to open output file '$log_file_name' : $!\n";
  exit 0;
}

## remove the Drug Category entries for Database categories except 'Other'
$DB->Sql("DELETE idx WHERE misc = 'M' AND type ='BC' AND name <> 'Other'");
log_output( "\n\n\n\n\nCould not delete Drug Database categories: ", $DB->Error(), "\n" ) if $DB->Error();


## clear idx.misc4 (if idx.misc4 exists) for type = 'AC' because drug routes need to be re-entered
log_output ( "\n\n\n\n\nClearing Medication Routes for Database Route info (must be re-entered)\n" );
$DB->Sql("SELECT site, id, name, misc4 FROM idx WHERE type = 'AC'and ( misc3 <> '' OR misc4 <> '' ) order by site");
while ( $DB->FetchRow() ) {
  log_output ( 'Site: '.$DB->Data('site')." -- Route description: '".$DB->Data('name')."'\n" );
}
$DB->Sql("UPDATE idx SET misc4 = NULL WHERE type = 'AC'");
log_output( "Failed to clear Medication Routes: ", $DB->Error(), "\n" ) if $DB->Error();


## clear Barcode info, needs to be re-entered
log_output ( "\n\n\n\n\nClearing Barcode info (must be re-entered)\n" );
$DB->Sql("SELECT site, barcode, brand FROM bcm order by site, brand");
while ( $DB->FetchRow() ) {
  log_output ( 'Site: '.$DB->Data('site')." -- Brand: '".$DB->Data('brand')." -- Barcode: '".$DB->Data('barcode')."'\n" );
}
$DB->Sql("DELETE FROM bcm");
log_output( "Failed to clear Bar Code Mapping: ", $DB->Error(), "\n" ) if $DB->Error();

sub log_output {
  my $test = shift;
  print $test;
  print $LOG scalar( localtime() ), , ' ', $test;
}


$DB->Close();

close $LOG;
