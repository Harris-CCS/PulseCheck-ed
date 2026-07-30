################################################################################
##
##  Name:   cvmain.pl
##
##  Input:  optional (any combination of options is acceptable)
##            -acm XXXXX = $alg_cm - the oldest ibex number thatr you wish to
##                                   start from for the alg table
##                                   (cvfdbalg_current_meds.pl)
##            Example: cvmain_bcp.pl -- do all ibex numbers for all programs
##                     cvmain_bcp.pl -trx 200006 -- do all ibex numbers from
##                                                     200006 to recent ibex number
##                                                     for trx table
##
##
##  Return: N/A
##
##  Description: The main routine to be run for the converting from one 
##            drug database to another
##
##  Author:   Nick D'Andrea (ND), <Nick_D'Andrea@picis.com>
##  Company:  PICIS, Inc.
##  Version:  1.0
##  Created:  3/5/2009 1:46:45 PM Central Standard Time
##
################################################################################
use strict;
use Win32::ODBC;
use File::Copy;
use Archive::Zip;

my $cv_db;
if ( $ARGV[0] eq 'to' && -e "$ARGV[1] tables" && -e "$ARGV[1] tables/rxaccept.txt" ) {
    $cv_db = $ARGV[1] , '\\';
}
unless ( $cv_db ) {
  opendir my $dir, '.';
  my @db_sel = map { $_ =~ s/ tables$//; $_ } grep { $_ =~ / tables$/ } readdir $dir;
  print "Invalid DB selecteion ($ARGV[1])\n  valid selections: ", join ( ', ', @db_sel ), "\nCommand format: perl cvmain.pl to <selection>";
  exit;
}

## get timestamp to append to file name once a copy is moved to <ROOT>\ibex - YYYYMMDDmmddhhmmss
## this way a copy is always kept for each run
my $now =
  sprintf( "%04d%02d%02d%02d%02d%02d", (localtime)[5] + 1900, (localtime)[4] + 1, (localtime)[3], (localtime)[2], (localtime)[1], (localtime)[0] );

my $DB = new Win32::ODBC('ibex');

## see if there are any patients left on the tracking board
$DB->Sql("SELECT COUNT(ibex) AS cnt FROM pat WHERE site > 0");
$DB->FetchRow();
if ( $DB->Data('cnt') != 0 ) {
    print "There are patients still on the tracking board that must be removed\n";
 #  exit 1;
}

## get root and check PulseCheck version
$DB->Sql("SELECT root,mversion FROM org WHERE site = 1");
$DB->FetchRow();
my $ROOT = $DB->Data('root');
my $mversion = $DB->Data('mversion');
if ( $mversion lt '0504' ) {
  print "PulseCheck must be version 5.4 or newer for this conversion package.\n";
  exit 1;
}

my $LOG_DIR        = "${ROOT}logs";
my $UPDATE_LOG_DIR    = "${ROOT}logs\\Drug DB Update";
my $LOG_FILE   = "${ROOT}logs\\Drug DB  Update\\update.log";
my $DEBUG_FILE = "${ROOT}logs\\Drug DB  Update\\debug.log";

## make sure the directory exists for the log file
## Note: The log file is a comma delimited file:
##       Type,User Name,Multum Name,FDB Name,Comment
print "Checking to see if " . $LOG_DIR . " exists\n";

unless ( -d $LOG_DIR ) {
    print "Creating " . $LOG_DIR . "\n";
    mkdir $LOG_DIR;
}

print "\nChecking to see if " . $UPDATE_LOG_DIR . " exists\n";
unless ( -d $UPDATE_LOG_DIR ) {
    print "Creating " . $UPDATE_LOG_DIR . "\n";
    mkdir $UPDATE_LOG_DIR;
}

## preload column headers
debug_log( "Opening log file " . $LOG_FILE . " and load header\n" );
my $LOG;
unless ( open $LOG, '>', $LOG_FILE ) {
    debug_log( "\n $0 : failed to open output file " . $LOG_FILE . " : $!" );
    exit 0;
}
print $LOG "Type, User Name, Multum Name, FDB Name, Comment \n";
close $LOG;

## set the Rx / Med SVC Interactions setting to Show All (0) and turn Historical Recall off
debug_log("Setting rxalert to 0 in the org table for all sites");
debug_log("Setting opts bit 218 (Historical Recall) to N in the org table for all sites");
$DB->Sql("UPDATE org SET rxalert = '0',
                         opts = SUBSTRING(opts, 1, 218) + 'N' + SUBSTRING(opts, 220, LEN(opts))");

## set the drug acknowledgment value to 'N' in drs for all users on all sites
debug_log("Setting drug acknowledgment value to 'N' in drs for all users on all sites");
$DB->Sql("UPDATE drs SET shw = SUBSTRING(shw, 1, 12) + 'N' + SUBSTRING(shw, 14, LEN(shw))");
$DB->Close();

## replace the rxaccept.txt file
debug_log("Copying rxaccept.txt file to ${ROOT}inc\\<SITE>");
foreach my $site ( 1 .. 255 ) {
  next unless -f "${ROOT}inc\\$site";
  unlink "${ROOT}inc\\$site\\rxaccept.txt";
  copy( $cv_db."rxaccept.txt", "${ROOT}inc\\$site\\rxaccept.txt" );
}

## replace the ques.gif file
debug_log("Copying new image ques.gif file to ${ROOT}root\\rmi\\images");
copy( "ques.gif", "${ROOT}root\\rmi\\images\\ques.gif" );

## Checking to see that scripts are in the proper location
debug_log("Verify that the scripts are ready to run in the current directory");

## keys determine the order in which the programs will be run
my %scripts = (
                1 => 'cvgrp.pl',                 ## converts the grp table
                2 => 'cvrxl.pl',                 ## clears the rxl table
                3 => 'cvmed_med_details.pl',     ## converts the med and the med_details tables
                4 => 'cvrx_prescription.pl',     ## converts the rx table
                5 => 'cvalg_current_meds.pl',    ## converts the allergy and current meds for each patient
                6 => 'cvfrm.pl',                 ## clears the frm table and the inpat/outpat/pyxis values in formulary match
                7 => 'cvidx.pl'                  ## converts the idx table
              );

my %pl_files;
opendir( my $DIR, "." ) or die "Can't opendir the current directory : $!";
foreach my $file ( grep { /^cv\w*\.pl$/ } readdir($DIR) ) {
    $pl_files{$file} = 1;
}
foreach my $file ( values %scripts ) {
    if ( $pl_files{$file} ) {
        debug_log("$file - exists");
    }
    else {
        debug_log("Missing file(s) in the current directory files needed: '$file'\n");
        exit 0;
    }
}
closedir($DIR);

debug_log("Begin running programs\n");
foreach my $prog_id ( sort { $a <=> $b } keys %scripts ) {
    debug_log("Running $scripts{$prog_id}");
    system("perl .\\$scripts{$prog_id}");
    debug_log("$scripts{$prog_id} completed\n");
}

## replace the medsvc.grps file
debug_log("Copying medsvc.grps file to ${ROOT}inc\\1\\");
unlink "${ROOT}inc\\1\\medsvc.grps";
move( "medsvc.grps", "${ROOT}inc\\1\\medsvc.grps" );

debug_log("Conversion complete");

my $new_name = $LOG_FILE . "_" . $now;
## copy log file to ibex\root directory so it can be accessed through the web
copy( $LOG_FILE, "${ROOT}root\\update.log" )
  or die "Copying of log file failed: $!\nNeed to copy ", $LOG_FILE, " to ${ROOT}root to access it through the browser and rename the ",
  $LOG_FILE, " to $new_name to preserve the file";

## rename the log file it can't be overwriten if script needs to be run again
## get timestamp to append to file name - YYYYMMDDmmddhhmmss
move( $LOG_FILE, $new_name )
  or die "Renaming of log file failed: $!\nNeed to rename ", $LOG_FILE, " to $new_name to preserve the file";

## rename the debug file it can't be overwriten if script needs to be run again
## get timestamp to append to file name - YYYYMMDDmmddhhmmss
$new_name = $DEBUG_FILE . "_" . $now;
move( $DEBUG_FILE, $new_name )
  or die "Renaming of log file failed: $!\nNeed to rename ", $DEBUG_FILE, " to $new_name to preserve the file";

################################################################################
##
##  Subname: delete_dir
##
##  Parameter(s): $dir - directory to be deleted
##
##  Return(s): N/Acatname
##
##  Description: deletes the directory passed in and all the files and
##               directories in the directory.
##
################################################################################
sub delete_dir {
    my $dir = shift;

    opendir my $DR, $dir or die "opendir $dir: $!";
    foreach ( readdir $DR ) {
        next if /^\.{1,2}$/;
        my $path = "$dir/$_";
        unlink $path      if -f $path;
        delete_dir($path) if -d $path;
    }
    closedir $DR;
    rmdir $dir or debug_log("Could not delete $dir - $!");
}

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

    print "$string\n";

    my $DBG;
    unless ( open $DBG, '>>', $DEBUG_FILE ) {
        print "\n$0 : failed to open output file '", $DEBUG_FILE, "' : $!\n";
    }
    print $DBG scalar( localtime() ), " $string\n";
    close $DBG;
}
