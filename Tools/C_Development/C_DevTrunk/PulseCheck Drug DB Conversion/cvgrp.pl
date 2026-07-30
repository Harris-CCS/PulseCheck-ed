################################################################################
##
##  Name:   cvfdbgrp.pl
##
##  Input:  N/A
##
##  Return: N/A
##
##  Description: This program converts all the medicaitons in the grp table to
##               to First DataBank from Multum.
##
##  Company:  PICIS, Inc.
##  Version:  1.0
##  Created:  3/6/2009 8:45:35 AM Central Standard Time
################################################################################
use strict;
use Win32::ODBC;

my $DB = new Win32::ODBC('ibex');

## open log file
$DB->Sql("SELECT root FROM org WHERE site = 1");
$DB->FetchRow();
my $root = $DB->Data('root');
$root =~ s/\s+$//;

my $log_file_name = "${root}logs\\Drug DB Update\\fdb_update.log";
my $LOG;
unless ( open $LOG, '>>', $log_file_name ) {
    debug_log("\n$0 : failed to open output file '$log_file_name' : $!");
    exit 0;
}

debug_log("Clearing Medications from Groups/Combo Medications");
$DB->Sql("
  select
    cde1.site, cde1.num as cde_num, cde1.name as cde_name,
    cde2.num as grp_num, cde2.name as grp_name,
    grp.type as grp_type, grp.code as grp_code, grp.name as drug_name
  from cde cde1
  left join cde cde2 on cde2.grptype = cde1.num AND cde2.site=cde1.site
  left join grp on grp.num = cde2.num AND grp.site=cde1.site
  where cde1.type='T' AND cde2.num > 0 and grp.type='M'
  order by site
");
my ( %group_med );
while ( $DB->FetchRow() ) {
  $group_med{$DB->Data('site')}{$DB->Data('cde_name').' ('.$DB->Data('cde_num').')'}{$DB->Data('grp_name')}{$DB->Data('grp_num')}{'Code: '.$DB->Data('grp_code').' --- Drug Name: '.$DB->Data('drug_name')} = 1;
}

for my $site ( sort keys %group_med ) {
  debug_log("Site: $site");
  for my $cde_name ( keys %{$group_med{$site}} ) {
    debug_log("    $cde_name");
    for my $grp_name ( keys %{$group_med{$site}->{$cde_name}} ) {
      debug_log("        -$grp_name");
      for my $grp_num ( keys %{$group_med{$site}{$cde_name}{$grp_name}} ) {
        debug_log("        -$grp_num");
        for my $med ( keys %{$group_med{$site}{$cde_name}{$grp_name}{$grp_num}} ) {
          debug_log("                $med");
        }
        print "DELETE FROM grp WHERE site = $site AND type = 'M' AND num = $grp_num\n";
        $DB->Sql( "DELETE FROM grp WHERE site = $site AND type = 'M' AND num = $grp_num" );
        debug_log( "Failed to clear Group Medications: ", $DB->Error(), "\n" ) if $DB->Error();
      }
    }
  }
}

$DB->Close();

debug_log("Converting grp table completed\n");

close $LOG;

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
    print $LOG scalar( localtime() ), " $string\n";
}
