################################################################################
##
##  Name:   cvfdbmed_med_details.pl
##
##  Input:  N/A
##
##  Return: N/A
##
##  Description: This program converts the medications in the med and
##               med_details tables to free text for the First DataBank
##               conversion.
##
##  Author:   Nick D'Andrea (ND), <Nick_D'Andrea@picis.com>
##  Company:  PICIS, Inc.
##  Version:  2.0
##  Created:  3/6/2009 8:54:53 AM Central Standard Time
##
################################################################################
use strict;
use DBI;

## create sql to get all medications the have not been converted to free text
my $distinct_ibex_sql = "SELECT DISTINCT(ibex) FROM med_details WHERE losecs NOT LIKE '-%' ORDER BY ibex";

## create db handles for ibex
my $dbhi = DBI->connect('dbi:ODBC:ibex');
unless ($dbhi) {
  print "Failed to connnect to database: $DBI::errstr\n";
  exit;
}

my $sthi = $dbhi->prepare("SELECT root FROM org WHERE site = 1") ||
  print "Failed to prepare to statement (root): $DBI::errstr\n";

$sthi->execute() ||
  print "Failed to execute to statement (root): $DBI::errstr\n";

my $root = $sthi->fetchrow_hashref()->{'root'};
$root =~ s/\s+$//;

$sthi->finish();

chdir $root . '\root';
push @INC, $root . '\root';
require 'lib16.pm';
require 'lib40.pm';

$| = 1;

## open log file
my $debug_file_name = "${root}logs\\Drug DB Update\\debug.log";
my $DBG;
unless ( open $DBG, '>>', $debug_file_name ) {
  print "\n $0 : failed to open output file ", $debug_file_name, " : $!\n";
}

open STDERR, '>>', $debug_file_name;

my $log_file_name = "${root}logs\\Drug DB Update\\update.log";
my $LOG;
unless ( open $LOG, '>>', $log_file_name ) {
  debug_log( $root, "\n$0 : failed to open output file '$log_file_name' : $!" );
  exit 0;
}

debug_log( $root, "Collecting the ibex numbers in the med_details" );
my @ibex;
$sthi = $dbhi->prepare($distinct_ibex_sql) ||
  print "Failed to prepare to statement (distinct ibex): $DBI::errstr\n";
$sthi->execute() ||
  print "Failed to execute to statement (distinct ibex): $DBI::errstr\n";
while ( my $distinct_ref = $sthi->fetchrow_hashref() ) {
  push @ibex, $distinct_ref->{'ibex'};
}
my $pat_cnt = @ibex;
$sthi->finish();

# get the length of the med.name and med.note fields
my( $base_name_len, $base_notes_len, $db_name_len, $db_notes_len, $med_cnt );
$sthi = $dbhi->prepare(
  "SELECT column_name, character_maximum_length FROM information_schema.columns
                         WHERE table_name = 'med' AND column_name IN('name' , 'med_notes')"
  ) ||
  print "Failed to prepare to statement (maxlength): $DBI::errstr\n";
$sthi->execute() ||
  print "Failed to execute to statement (maxlength): $DBI::errstr\n";
while ( my $maxlength = $sthi->fetchrow_hashref() ) {
  if ( $maxlength->{'column_name'} eq 'name' ) {
    $db_name_len = $base_name_len = $maxlength->{'character_maximum_length'};
  } else {
    $db_notes_len = $base_notes_len = $maxlength->{'character_maximum_length'};
  }
}
$sthi->finish();

# gather the 'name' and 'med_notes' for each ibex/losecs element
my %med_info;
my $ibex_db = IBEX::DB->create();
foreach my $ibex (@ibex) {
  $sthi = $dbhi->prepare("SELECT site FROM med_details WHERE ibex = ?") ||
    debug_log("Failed to prepare to statement (site): $DBI::errstr\n");

  $sthi->execute($ibex) ||
    debug_log("Failed to execute to statement (site): $DBI::errstr\n");

  my $site = $sthi->fetchrow_hashref()->{'site'};

  $sthi->finish();

  ## get the list of losecs for each patient (skips free text)
  my @losecs;
  $sthi = $dbhi->prepare("SELECT DISTINCT(losecs) FROM med_details WHERE ibex = ? AND losecs > 0") ||
    debug_log("Failed to prepare to statement (distinct losecs): $DBI::errstr\n");

  $sthi->execute($ibex) ||
    debug_log("Failed to execute to statement (distinct losecs): $DBI::errstr\n");

  while ( my $ref = $sthi->fetchrow_hashref() ) {
    push @losecs, $ref->{'losecs'};
  }
  $sthi->finish();

  debug_log( $root, "Gather medications to free text ibex $ibex" );
  foreach my $losecs (@losecs) {
  	
	  $sthi = $dbhi->prepare("SELECT DISTINCT(ibex) FROM med WHERE ibex = ? AND losecs = ?") ||
	    debug_log("Failed to prepare to statement (med exists): $DBI::errstr\n");
	  $sthi->execute($ibex,$losecs) ||
	    debug_log("Failed to execute to statement (med exists): $DBI::errstr\n");
	  my $ref = $sthi->fetchrow_hashref();
	  
	  unless ( $ref->{'ibex'} ) {
	  	debug_log("No 'med' entry for 'med_details' entry - ibex='$ibex', losecs='$losecs' - med_details inactivated\n");
	  	$sthi = $dbhi->prepare("UPDATE med_details SET losecs = ? WHERE ibex = ? AND losecs = ?") ||
	    	debug_log("Failed to prepare to statement (distinct losecs): $DBI::errstr\n");	
	  	$sthi->execute(-$losecs,$ibex,$losecs) ||
	    	debug_log("Failed to execute to statement (distinct losecs): $DBI::errstr\n");
	  	next;
	  }
  	
    my $med_notes;
    $med_cnt++;    ## combo meds are counted once
    my $med_object = IBEX::MEDICATION->load_from_patient( $ibex_db, 1, $ibex, $site, $losecs );
    my $name = $med_object->get_full_name();
    if ( $med_object->is_combo() ) {
      foreach my $component ( $med_object->get_components() ) {
        $med_notes .= '<BR> ' . $component->get_full_name();
      }
    }
    $med_notes .= "<BR>Notes: $med_object->{'med_notes'}" if $med_object->{'med_notes'} =~ /\S/;

    if ( length $name > $db_name_len ) {
      $db_name_len += ( (length $name) - $db_name_len );
    }

    if ( length $med_notes > $db_notes_len ) {
      $db_notes_len += ( (length $med_notes) - $db_notes_len );
    }

    $med_info{$ibex}{$losecs}{'name'} = $name;
    $med_info{$ibex}{$losecs}{'note'} = $med_notes;
  }
}

# Adjust the length of the notes field in the 'med' table
if ( $db_name_len > $base_name_len ) {
  my $update = "ALTER TABLE med ALTER COLUMN name VARCHAR($db_name_len)";

  unless ( $dbhi->do($update) ) {
    debug_log("Unable to update 'med' table 'name' field length to $db_name_len : $DBI::errstr");
    exit;
  }
}

if ( $db_notes_len > $base_notes_len ) {
  my $update = "ALTER TABLE med ALTER COLUMN med_notes VARCHAR($db_notes_len)";

  unless ( $dbhi->do($update) ) {
    debug_log("Unable to update 'med' table 'med_notes' field length to $db_notes_len : $DBI::errstr");
    exit;
  }
}

# write out the information
my $update             = "UPDATE med SET name = ?, med_notes = ? WHERE ibex = ? AND losecs = ?";
my $update_med_details = "UPDATE med_details SET losecs = ? WHERE ibex = ? AND losecs = ?";
$sthi = $dbhi->prepare($update) || debug_log("Failed to prepare to statement (update med): $DBI::errstr\n");
my $sthi1 = $dbhi->prepare($update_med_details) || debug_log("Failed to prepare to statement (update med_details): $DBI::errstr\n");
foreach my $ibex ( sort keys %med_info ) {
  debug_log( $root, "Converting medications to free text ibex $ibex completed\n" );
  my $losec_cnt;
  foreach my $losecs ( keys %{ $med_info{$ibex} } ) {
    $losec_cnt++;
    my $name = $med_info{$ibex}{$losecs}{'name'} || '';
    $name =~ s/<\/?B>//g;
    my $note = $med_info{$ibex}{$losecs}{'note'} || '';

    unless ( $sthi->execute( $name, $note, $ibex, $losecs ) ) {
      debug_log("Unable to update med table for ibex $ibex and losecs $losecs - $update : $DBI::errstr");
    } else {
      ## update entry in the med_details
      unless ( $sthi1->execute( -$losecs, $ibex, $losecs ) ) {
        debug_log("Unable to update record from med_details for ibex $ibex and losecs $losecs - $update_med_details : $DBI::errstr");
      }
    }
    sleep 1 if $losec_cnt % 50 == 0;
  }
}

my $msg = "Medication Services,,,,Converted $med_cnt medications for $pat_cnt patients to free text\n";
debug_log( $root, $msg );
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
  my $root   = shift;
  my $string = shift;

  print "$string\n";
  print $DBG scalar( localtime() ), " $string\n";
}
