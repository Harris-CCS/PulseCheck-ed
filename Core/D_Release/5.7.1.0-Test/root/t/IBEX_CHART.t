# Tests methods in IBEX::CHART

BEGIN {
  *CORE::GLOBAL::exit = sub { if ((caller())[1] =~ /\Q$0/) { exit } };
}

use Test::More 'no_plan';
use_ok('TestMethods');
use_ok('IBEX::AUTH');
use_ok('IBEX::MasterPage');
use_ok('IBEX::Utils');
require_ok('lib34.ibx');
use Fcntl qw(:DEFAULT :flock :seek);
use File::Copy;

# Test values
my $SITE = 1;
my $USER = 1;
my $ibex = 20070199999999;

use_ok('Win32::ODBC');
my $DB = new Win32::ODBC('ibex');
ok($DB,"Got database");
$DB->Sql("SELECT root from org WHERE site=$SITE");
$DB->FetchRow();
our $ROOT = $DB->Data('root');
ok($ROOT,'$ROOT has value');
ok(-e $ROOT, '$ROOT exists');

my $base = $ROOT . $IBEX::DIR . 'inc' . $IBEX::DIR . $SITE . $IBEX::DIR . 'nct' . $IBEX::DIR . substr($ibex, 0, 4) . $IBEX::DIR . substr($ibex, 4, 2);
IBEX::Utils::create_directory($base);
$ENV{'REQUEST_METHOD'} = "GET";

# Create a chart file that can be played with
my $newfile = $base . $IBEX::DIR . $ibex . '.txt';
$newfile =~ s/\\(\\)*/\\\\/g;
my ($found_blank, @chart1, @chart2);
while(<DATA>) {
  my $list = $found_blank ? \@chart2 : \@chart1;
  if (!/\S/) {
    $found_blank = 1;
    next;
  }
  push(@{$list}, $_);
}
open my $chart_fh, '>', $newfile;
print $chart_fh @chart1, "\n";
close $chart_fh;
unless(ok((-s $newfile), 'Created test chart file to play with')) {
  exit;
}
$file = $newfile;

# Need to go up to root for proper tmpl output
ok(chdir('..'), "chdir to '..'");

###################################
# Start IBEX::CHART package tests #
###################################

my $moved_dtfl;
my $fpath = join($IBEX::DIR, $ROOT, 'inc', $SITE) . $IBEX::DIR;
if (-e $fpath . 'dtfl.txt1') {
	ok(move($fpath . 'dtfl.txt', $fpath . 'dtfl34.txt'), 'Moved existing dtfl file to temp dtfl file');
	$moved_dtfl = 1;
}
ok(open(F, '>>', $file), 'Test chart file opened for append');
ok((print F "asdflkjh\n          \nasdf3432\n  | |||3A\n20070425141632:1:8303976::::::::::|210|MEDICATION SERVICE|Acidophilus|^s=Order: Acidophilus\n"), "Wrote bad content to test chart file");
ok(close(F), "Closed test chart file after append");

# Lock file for reading
ok(open(F, '<', $file), 'Test chart file opened');
ok(flock(F, LOCK_SH), 'Test chart file locked');

# Read in DATS array, modify it, write it back out, read it again...
# Testing various parts of read_chart subroutine
my @DATS;
ok(@DATS = IBEX::CHART::read_chart($file));
ok(scalar(@DATS) > 0, 'Can read test chart file when it is locked');
ok(flock(F, LOCK_UN), 'Unlocked test chart file');
ok(close(F), 'Closed test chart file read');

# Look for whitespace, non-digit substrings, and missing sub12s, all of which
# should have been removed from the @DATS array when the chart file was read
my ($found_whitespace, $found_non_digit, $no_sub12);
foreach (@DATS) {
	$found_whitespace = 1 if (!/\S/);
	$found_non_digit = 1 if (substr($_,0,8) =~ /\D/);
	my @FLDS = split(/\|/,$_);
	my @isubs = split /\:/, $FLDS[0];
	$no_sub12 = 1 if (!$isubs[12]);
}

ok(!$found_whitespace, "Did not find whitespace lines in \@DATS");
ok(!$found_non_digit, "Did not find non-digit 0,8 substring in \@DATS");
ok(!$no_sub12, "Did not find any lines missing sub 12");

ok(open(F, '<', $file), 'Test chart file opened');
my $IDB = IBEX::DB->allocate();
my $rORG = $IDB->select_row("SELECT * FROM org WHERE site=$SITE");

my $base = {
  'rul' => $rORG->{'root'} . 'link' . $IBEX::DIR . 'rul',
  'txt' => $rORG->{'root'} . 'link' . $IBEX::DIR . 'txt',
  'cln' => $rORG->{'root'} . 'link' . $IBEX::DIR . 'cln',
};

my $rul_path = $base->{'rul'} . $IBEX::DIR . $ibex;
my $txt_path = $base->{'txt'} . $IBEX::DIR . $ibex;
my $cln_path = $base->{'cln'} . $IBEX::DIR . $ibex;

my @created;

foreach my $typ (keys %{$base}) {
  unless (-e $base->{$typ}) {
    ok(mkdir($base->{$typ}), "created path $base->{$typ}");
    push @created, $base->{$typ};
  }
}

# With these settings, no files should be created by on_chart_write
substr($rORG->{'opts'}, 214, 1) = 'Q'; # Not 'P' or 'B'
$rORG->{'gottxt'} = 'N';
substr($rORG->{'opts'}, 185, 1) = 'N';
IBEX::CHART::on_chart_write($IDB, $ibex, $USER, $SITE, $rORG);

ok(!-e $rul_path, 'rul file not created');
ok(!-e $txt_path, 'txt file not created');
ok(!-e $cln_path, 'cln file not created');

# Should create the rul file now
substr($rORG->{'opts'}, 214, 1) = 'P';
IBEX::CHART::on_chart_write($IDB, $ibex, $USER, $SITE, $rORG);
ok(-e $rul_path, 'rul file created');
ok(unlink($rul_path), 'rul file deleted');

# Should also create the rul file
substr($rORG->{'opts'}, 214, 1) = 'B';
IBEX::CHART::on_chart_write($IDB, $ibex, $USER, $SITE, $rORG);
ok(-e $rul_path, 'rul file created');
ok(unlink($rul_path), 'rul file deleted');

# Should create the txt file now, and not create the rul file
substr($rORG->{'opts'}, 214, 1) = 'Q';
$rORG->{'gottxt'} = 'Y';
substr($rORG->{'opts'}, 210, 1) = 'Y';
foreach my $setting ('T', 'D', 'B') {
  substr($rORG->{'opts'}, 79, 1) = $setting;
  IBEX::CHART::on_chart_write($IDB, $ibex, $USER, $SITE, $rORG);
  if ($setting ne 'D') {
    ok(-e $txt_path, 'txt file created');
    ok(unlink($txt_path), 'txt file deleted');
  } else {
    ok(!-e $txt_path, 'txt file not created');
  }
}

# Should create the cln file now, and not create the rul file or txt file
$rORG->{'gottxt'} = 'N';
substr($rORG->{'opts'}, 210, 1) = 'Y';
substr($rORG->{'opts'}, 185, 1) = 'Y';
substr($rORG->{'opts'}, 228, 1) = 'Y';
IBEX::CHART::on_chart_write($IDB, $ibex, $USER, $SITE, $rORG);
ok(-e $cln_path, 'cln file created');
open(CLN, '<', $cln_path);
my @content = <CLN>;
close(CLN);
ok($content[0] eq '4c', "cln file contains '4c'");
ok(unlink($cln_path), 'cln file deleted');

# Make sure a row was inserted into sigaud for these on_chart_write calls
my $clause = "site=$SITE AND ibex='$ibex' AND usr=$USER";
my $href = $IDB->select_row("SELECT count(*) AS cnt FROM sigaud WHERE $clause");
ok($href->{'cnt'} > 0, 'row(s) inserted into sigaud');

# Clear the test row from sigaud
$IDB->execute("DELETE FROM sigaud WHERE $clause");
my $href = $IDB->select_row("SELECT count(*) AS cnt FROM sigaud WHERE $clause");
ok($href->{'cnt'} == 0, 'row(s) removed from sigaud');

# Make sure get_chart_file path returned matches what we are using
my $emr_path = IBEX::EMR->new($SITE, $ibex);
#my $cpath = IBEX::CHART::get_chart_file($SITE, $ibex);
my $cpath = $emr_path->{'emr_file'};
$cpath =~ s/\\(\\)*/\\\\/g;
ok($cpath eq $file, 'Retrieved test chart file path and actual chart file path match');

# Remove any paths that had to be created for testing
foreach my $base (@created) {
  ok(rmdir($base), "removed created path $base");
}

# Test lockerror
$IBEX::AUTH::MasterPage->user($USER);
$IBEX::AUTH::MasterPage->site($SITE);
ok(IBEX::CHART::file_lock(\*F, undef, undef), 'Placed exclusive lock on test chart file');
my $output = redirect_stdout();
my @DATS = IBEX::CHART::read_chart($file);
ok(scalar(@DATS) == 0, 'Cannot read from test chart file when it is locked');
ok(${$output} =~ /\S/, 'Error message was thrown when unable to read chart');
my $message = 'Chart is temporarily unavailable';
unless(like(${$output}, qr/\Q$message/, 'Error message seems correct')) {
  diag("Error message test assumes that it can find '$message' somewhere in the output");
}

{
  my $same_file;
  open($same_file, $file);
  ok(! IBEX::CHART::file_lock($same_file, undef, undef), 'Try to re-lock same file, should fail');
}

# Unlock the test chart file
ok(flock(F, LOCK_UN), 'Unlocked test chart file');
ok(close(F), 'Closed test chart file read');

# Delete the test chart file
ok(unlink($file), 'test chart file deleted');

if ($moved_dtfl) {
  ok(unlink($fpath . 'dtfl.txt'), 'Removed temp dtfl file');
  ok(move($fpath . 'dtfl34.txt', $fpath . 'dtfl.txt'), 'Replaced saved dtfl file');
} else {
	ok(unlink($fpath . 'dtfl.txt'), 'Deleted dtfl file created by test');
}

__DATA__
20070104093844:658:|1|TRIAGE|ADMISSION|^sURGENCY:^TRIAGEHEADER6=Urgent&^sDEPT:^TRIAGEHEADER10=Emergency&^sBED:^TRIAGEHEADER11=Holding
20070104093844:658:|1|TRIAGE|PATIENT|^sNAME:=Med Reconciliation&^sLANGUAGE:=English
20070104093844:658:::I|1|TRIAGE|PATIENT|^sIBEX NUMBER:=20070104093845
20070104093844:658|10|FLOWSHEET|VITAL SIGNS|BP^PULSE^RESP^TEMP^PAIN^O2 SAT^TIME
20070104093900:658::::::::3014|216|CURRENT MEDICATIONS|Aspirin|^c=10 mg Oral 1 to 2 times a day.
20070104094000:658::::::::3015|216|CURRENT MEDICATIONS|Ephedrine Sulfate|^c=50 mg Oral 2 times a day (with meals). Last Taken: Breakfast.
20070104094100:658::::::::3016|216|CURRENT MEDICATIONS|Lac-Dose|^c=5 mg Oral 4 times a day (after meals and at bedtim.
20070104094200:658::::::::3017|216|CURRENT MEDICATIONS|Topical Rubbing Alcahol|
20070104094300:658::::::::3018|216|CURRENT MEDICATIONS|Coricidin|^c=1 LOZ Oral 2 to 4 times a day.
20070104094417:658|-1|||6
20070104094417:658::::::::3016|216|CURRENT MEDICATIONS|Lac-Dose|^c=5 mg Oral 4 times a day (after meals and at bedtim. stopped taking
20070104094447:658|-1|||9
20070104094447:658::::::::3016|216|CURRENT MEDICATIONS|Lac-Dose|^c=5 mg Oral 4 times a day (after meals and at bedtim. needs to refill
20070104094636:658::::::::3018|218|MEDICATION RECONCILIATION|Coricidin - Stop taking this medication|^m=STOP&^c=1 LOZ Oral 2 to 4 times a day
20070104094636:658::::::::3015|218|MEDICATION RECONCILIATION|Ephedrine Sulfate - Change the frequency|^m=CHANGES&^c=50 mg Oral 2 times a day (with meals), Last Taken: Breakfast
20070104094636:658::::::::3016|218|MEDICATION RECONCILIATION|Lac-Dose - Continue as prescribed|^m=CONT&^c=Refill ASAP<LF>5 mg Oral 4 times a day (after meals and at bedtim
20070104094636:658::::::::3017|218|MEDICATION RECONCILIATION|Topical Rubbing Alcahol|^m= &^U=(No Reconciliation Information)
20070104094636:658::::::::3014|218|MEDICATION RECONCILIATION|Aspirin - Continue as prescribed|^m=CONT&^c=10 mg Oral 1 to 2 times a day
20070104094636:658|218|MEDICATION RECONCILIATION|ADDITIONAL NOTES|^c=Nothing unusual&^d=Reviewed with Primary Care Physician
20070104094756:658|19|ALLERGY||^C=nuts, Tigan
20070104094951:948:620|210|MEDICATION SERVICE|Proventil|^s=Order: Proventil : 1 puff(s) : Nebulizer<LF>Notes: Note <LF>Ordered: Thu Jan 04 2007 09:49<LF>Ordered by: Joe Doctor<LF>Entered by: Joseph Toth Thu Jan 04 2007 09:49 
20070104094951:948:620:|210|MEDICATION SERVICE|Proventil|^s=Order: Proventil : 1 puff(s) : Nebulizer<LF>Notes: Note <LF>Ordered: Thu Jan 04 2007 09:49<LF>Ordered by: Joe Doctor<LF>Entered by: Joseph Toth Thu Jan 04 2007 09:49 <LF>Documented as given by: Joseph Toth Thu Jan 04 2007 09:50 <LF>Patient, Medication, Dose, Route and Time verified prior to administration.<LF>With oxygen
20070104095026:658|-1|||18
20070104095120:658:1563|15|PRESCRIPTION|Dynabac|^s=Enteric Coated Tablet : 250 mg : Oral=Quantity: ***1*** Unit: 1 mg Route: Oral Schedule: once (at bedtime) Dispense: ***10***
20070104095327:658|19|ALLERGY||^C=Lovenox - Questionable
20070104095714:658|17|INSTRUCTION|INSTRUCTIONS|PLEASE READ CAREFULLY<BR><BR>You/Your significant other have received examination and treatment on an emergency basis.  Contact your doctor or the physician we have referred you to within 24 hours to arrange for follow up care.  Return to this facility if you have any problems, or are unable to contact your physician.<BR><BR>XRAYS<BR><BR>The interpretation of x-rays at the time of the emergency visit may only be a preliminary report.  You will be notified if there is a change in the interpretation when the x-rays are reviewed by the radiologist.<BR><BR>CULTURES<BR><BR>Cultures taken at the time of the emergency visit are not ready until one to several days afterwards.  If culture results are positive, you will be notified if change in the treatment is necessary.<BR><BR><BR>TREATED BY:<BR><BR><BR>FOLLOWUP CONTACTS<BR><BR><BR>PRESCRIPTIONS<BR><BR>Dynabac : Enteric Coated Tablet : 250 mg : Oral<BR>Dispense: 10, Quantity: 1, Schedule: once (at bedtime)<BR><BR>ENGLISH DISCHARGE FOOTER<BR><br><br><SPAN CLASS="title_info">DISCHARGE INSTRUCTIONS RECEIPT </SPAN><br><br><BR>As Always, You are the most important factor in your recovery.  Please follow these instructions carefully.  If you have problems that we have not discussed, CALL OR VISIT YOUR DOCTOR RIGHT AWAY.  If you can't reach your doctor, return to the emergency department.<BR><BR><BR>YOU WERE TREATED DURING YOUR VISIT BY:<BR><BR><BR>FOLLOWUP CONTACTS<BR><BR><BR>THE FOLLOWING PRESCRIPTIONS WERE GIVEN<BR><BR>Dynabac : Enteric Coated Tablet : 250 mg : Oral<BR>Dispense: 10, Quantity: 1, Schedule: once (at bedtime)<BR><BR>____________________<BR><BR><BR>"I Understand the written and discussed instructions.  My questions have been answered."<BR><BR>_____________________________________________________<BR>Patient or responsible person<BR><BR>_____________________________________________________<BR>Physician or Nurse.<BR><BR>SEATBELTS:  There is no doubt that seatbelts save lives.  Every day in the Emergency Department we see people driving without seatbelts are more severely hurt.  We always buckle up.  Please do the same!<BR>*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-<BR>The end of the discharge instructions is here <br><br><SPAN CLASS="title_info">MEDICATION RECONCILIATION </SPAN><br><br><BR><BR>You were seen in the Emergency Department on: Thu Jan 04 2007<BR><BR>MEDICATIONS GIVEN WHILE IN THE EMERGENCY DEPARTMENT<BR>Proventil  1 puff(s) Nebulizer<BR><BR>HOME MEDICATIONS <BR><BR>Topical Rubbing Alcahol<BR><BR>CHANGE THE FREQUENCY<BR>Ephedrine Sulfate<BR>50 mg Oral 2 times a day (with meals). Last Taken: Breakfast.<BR><BR>CONTINUE AS PRESCRIBED<BR>Aspirin<BR>10 mg Oral 1 to 2 times a day.<BR>Lac-Dose<BR>5 mg Oral 4 times a day (after meals and at bedtim.<BR>Refill ASAP<BR><BR>STOP TAKING THIS MEDICATION<BR>Coricidin<BR>1 LOZ Oral 2 to 4 times a day.<BR><BR>ADDITIONAL NOTES<BR>Nothing unusual<BR>Reviewed with Primary Care Physician<BR><BR>PRESCRIPTIONS<BR>Dynabac<BR>1 x 250 mg, Oral, once (at bedtime)
20070104095737:658|5|ADMIN|CHART VIEW|
20070104095849:658|5|ADMIN|CHART VIEW|
20070104100151:658|17|INSTRUCTION|INSTRUCTIONS|PLEASE READ CAREFULLY<BR><BR>You/Your significant other have received examination and treatment on an emergency basis.  Contact your doctor or the physician we have referred you to within 24 hours to arrange for follow up care.  Return to this facility if you have any problems, or are unable to contact your physician.<BR><BR>XRAYS<BR><BR>The interpretation of x-rays at the time of the emergency visit may only be a preliminary report.  You will be notified if there is a change in the interpretation when the x-rays are reviewed by the radiologist.<BR><BR>CULTURES<BR><BR>Cultures taken at the time of the emergency visit are not ready until one to several days afterwards.  If culture results are positive, you will be notified if change in the treatment is necessary.<BR><BR><BR>TREATED BY:<BR><BR><BR>FOLLOWUP CONTACTS<BR><BR><BR>PRESCRIPTIONS<BR><BR>Dynabac : Enteric Coated Tablet : 250 mg : Oral<BR>Dispense: 10, Quantity: 1, Schedule: once (at bedtime)<BR><BR>ENGLISH DISCHARGE FOOTER<BR><br><br><SPAN CLASS="title_info">DISCHARGE INSTRUCTIONS RECEIPT </SPAN><br><br><BR>As Always, You are the most important factor in your recovery.  Please follow these instructions carefully.  If you have problems that we have not discussed, CALL OR VISIT YOUR DOCTOR RIGHT AWAY.  If you can't reach your doctor, return to the emergency department.<BR><BR><BR>YOU WERE TREATED DURING YOUR VISIT BY:<BR><BR><BR>FOLLOWUP CONTACTS<BR><BR><BR>THE FOLLOWING PRESCRIPTIONS WERE GIVEN<BR><BR>Dynabac : Enteric Coated Tablet : 250 mg : Oral<BR>Dispense: 10, Quantity: 1, Schedule: once (at bedtime)<BR><BR>____________________<BR><BR><BR>"I Understand the written and discussed instructions.  My questions have been answered."<BR><BR>_____________________________________________________<BR>Patient or responsible person<BR><BR>_____________________________________________________<BR>Physician or Nurse.<BR><BR>SEATBELTS:  There is no doubt that seatbelts save lives.  Every day in the Emergency Department we see people driving without seatbelts are more severely hurt.  We always buckle up.  Please do the same!<BR>*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-<BR>The end of the discharge instructions is here <br><br><SPAN CLASS="title_info">MEDICATION RECONCILIATION </SPAN><br><br><BR><BR>You were seen in the Emergency Department on: Thu Jan 04 2007<BR><BR>MEDICATIONS GIVEN WHILE IN THE EMERGENCY DEPARTMENT<BR>Proventil  1 puff(s) Nebulizer<BR><BR>HOME MEDICATIONS <BR><BR>Topical Rubbing Alcahol<BR><BR>CHANGE THE FREQUENCY<BR>Ephedrine Sulfate<BR>50 mg Oral 2 times a day (with meals). Last Taken: Breakfast.<BR><BR>CONTINUE AS PRESCRIBED<BR>Aspirin<BR>10 mg Oral 1 to 2 times a day.<BR>Lac-Dose<BR>5 mg Oral 4 times a day (after meals and at bedtim.<BR>Refill ASAP<BR><BR>STOP TAKING THIS MEDICATION<BR>Coricidin<BR>1 LOZ Oral 2 to 4 times a day.<BR><BR>ADDITIONAL NOTES<BR>Nothing unusual<BR>Reviewed with Primary Care Physician<BR><BR>PRESCRIPTIONS<BR>Dynabac<BR>1 x 250 mg, Oral, once (at bedtime)
20070104100152:658|-1|||22
20070104100218:658|5|ADMIN|CHART VIEW|
20070104101229:658|5|ADMIN|CHART VIEW|
20070104101303:658|5|ADMIN|CHART VIEW|
20070104112110:658|5|ADMIN|CHART VIEW|
20070104112421:658|5|ADMIN|CHART VIEW|
20070104112500:658|5|ADMIN|CHART VIEW|
20070104112615:658|5|ADMIN|CHART VIEW|
20070104112615:658|5|ADMIN|CHART VIEW|
20070104113110:658|5|ADMIN|CHART VIEW|
20070104113328:658::::::::3017|218|MEDICATION RECONCILIATION|Topical Rubbing Alcahol|^m= &^U=(No Reconciliation Information)
20070104113328:658|-1|||14
20070104115439:658|17|INSTRUCTION|DISCHARGE|^s= ABDOMINAL PAIN
20070104115439:658|-1|||25
20070104130332:839|5|ADMIN|CHART VIEW|
20070104131132:688|5|ADMIN|CHART VIEW|
20070104145230:839|5|ADMIN|CHART VIEW|
20070104145322:839|5|ADMIN|CHART VIEW|
20070104145447:839|17|INSTRUCTION|DISCHARGE|^s= ASCITES (ABDOMINAL FLUID)
20070104145447:839|17|INSTRUCTION|INSTRUCTIONS|PLEASE READ CAREFULLY<BR><BR>You/Your significant other have received examination and treatment on an emergency basis.  Contact your doctor or the physician we have referred you to within 24 hours to arrange for follow up care.  Return to this facility if you have any problems, or are unable to contact your physician.<BR><BR>XRAYS<BR><BR>The interpretation of x-rays at the time of the emergency visit may only be a preliminary report.  You will be notified if there is a change in the interpretation when the x-rays are reviewed by the radiologist.<BR><BR>CULTURES<BR><BR>Cultures taken at the time of the emergency visit are not ready until one to several days afterwards.  If culture results are positive, you will be notified if change in the treatment is necessary.<BR><BR><BR>TREATED BY:<BR><BR><BR>FOLLOWUP CONTACTS<BR><BR><BR>MEDICAL INSTRUCTIONS<BR><BR>ASCITES (ABDOMINAL FLUID)<BR>You have been diagnosed with ascites.<BR><BR>Ascites is a build-up of fluid made by the liver that collects in the abdominal cavity.  <BR><BR>Your ascites is chronic (from an ongoing problem).  It is essential that you follow up with your doctor so that your medication can be adjusted or so your doctor can make arrangements to have the fluid drained.<BR><BR>YOU SHOULD RETURN TO THE EMERGENCY DEPARTMENT IMMEDIATELY IF ANY OF THE FOLLOWING OCCUR:<BR><BR>- Fever (temperature of over 100.5 F) or shaking chills.<BR><BR>- Vomiting.<BR><BR>- Abdominal pain.<BR><BR>- Difficulty breathing.<BR><BR><BR>PRESCRIPTIONS<BR><BR>Dynabac : Enteric Coated Tablet : 250 mg : Oral<BR>Dispense: 10, Quantity: 1, Schedule: once (at bedtime)<BR><BR>ENGLISH DISCHARGE FOOTER<BR><br><br><SPAN CLASS="title_info">DISCHARGE INSTRUCTIONS RECEIPT </SPAN><br><br><BR>As Always, You are the most important factor in your recovery.  Please follow these instructions carefully.  If you have problems that we have not discussed, CALL OR VISIT YOUR DOCTOR RIGHT AWAY.  If you can't reach your doctor, return to the emergency department.<BR><BR><BR>YOU WERE TREATED DURING YOUR VISIT BY:<BR><BR><BR>FOLLOWUP CONTACTS<BR><BR><BR>THE FOLLOWING MEDICAL INSTRUCTIONS WERE GIVEN<BR>ASCITES (ABDOMINAL FLUID)<BR><BR><BR>THE FOLLOWING PRESCRIPTIONS WERE GIVEN<BR><BR>Dynabac : Enteric Coated Tablet : 250 mg : Oral<BR>Dispense: 10, Quantity: 1, Schedule: once (at bedtime)<BR><BR>____________________<BR><BR><BR>"I Understand the written and discussed instructions.  My questions have been answered."<BR><BR>_____________________________________________________<BR>Patient or responsible person<BR><BR>_____________________________________________________<BR>Physician or Nurse.<BR><BR>SEATBELTS:  There is no doubt that seatbelts save lives.  Every day in the Emergency Department we see people driving without seatbelts are more severely hurt.  We always buckle up.  Please do the same!<BR>*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-<BR>The end of the discharge instructions is here <br><br><SPAN CLASS="title_info">MEDICATION RECONCILIATION </SPAN><br><br><BR><BR>You were seen in the Emergency Department on: Thu Jan 04 2007<BR><BR>MEDICATIONS GIVEN WHILE IN THE EMERGENCY DEPARTMENT<BR>Proventil  1 puff(s) Nebulizer<BR><BR>HOME MEDICATIONS <BR><BR>Topical Rubbing Alcahol<BR><BR>CHANGE THE FREQUENCY<BR>Ephedrine Sulfate<BR>Change the frequency<BR>50 mg Oral 2 times a day (with meals). Last Taken: Breakfast.<BR><BR>CONTINUE AS PRESCRIBED<BR>Aspirin<BR>Continue as prescribed<BR>10 mg Oral 1 to 2 times a day.<BR>Lac-Dose<BR>Continue as prescribed<BR>5 mg Oral 4 times a day (after meals and at bedtim.<BR>Refill ASAP<BR><BR>STOP TAKING THIS MEDICATION<BR>Coricidin<BR>Stop taking this medication<BR>1 LOZ Oral 2 to 4 times a day.<BR><BR>ADDITIONAL NOTES<BR>Nothing unusual<BR>Reviewed with Primary Care Physician<BR><BR>PRESCRIPTIONS<BR>Dynabac<BR>1 x 250 mg, Oral, once (at bedtime)
20070104145447:839|-1|||36
20070104145504:839|5|ADMIN|CHART VIEW|
20070104145611:839|5|ADMIN|CHART VIEW|
20070104145633:839|7|ADMIN|CHART PRINT|
20070104145633:839|7|ADMIN|CHART PRINT|
20070104145641:839|5|ADMIN|CHART VIEW|
20070104145754:839|17|INSTRUCTION|DISCHARGE|^s= ASCITES (ABDOMINAL FLUID)
20070104145754:839|17|INSTRUCTION|SPECIAL|^s=test
20070104145754:839|17|INSTRUCTION|INSTRUCTIONS|PLEASE READ CAREFULLY<BR><BR>You/Your significant other have received examination and treatment on an emergency basis.  Contact your doctor or the physician we have referred you to within 24 hours to arrange for follow up care.  Return to this facility if you have any problems, or are unable to contact your physician.<BR><BR>XRAYS<BR><BR>The interpretation of x-rays at the time of the emergency visit may only be a preliminary report.  You will be notified if there is a change in the interpretation when the x-rays are reviewed by the radiologist.<BR><BR>CULTURES<BR><BR>Cultures taken at the time of the emergency visit are not ready until one to several days afterwards.  If culture results are positive, you will be notified if change in the treatment is necessary.<BR><BR><BR>TREATED BY:<BR><BR><BR>FOLLOWUP CONTACTS<BR><BR><BR>SPECIAL INSTRUCTIONS<BR>test<BR><BR><BR>MEDICAL INSTRUCTIONS<BR><BR>ASCITES (ABDOMINAL FLUID)<BR>You have been diagnosed with ascites.<BR><BR>Ascites is a build-up of fluid made by the liver that collects in the abdominal cavity.  <BR><BR>Your ascites is chronic (from an ongoing problem).  It is essential that you follow up with your doctor so that your medication can be adjusted or so your doctor can make arrangements to have the fluid drained.<BR><BR>YOU SHOULD RETURN TO THE EMERGENCY DEPARTMENT IMMEDIATELY IF ANY OF THE FOLLOWING OCCUR:<BR><BR>- Fever (temperature of over 100.5 F) or shaking chills.<BR><BR>- Vomiting.<BR><BR>- Abdominal pain.<BR><BR>- Difficulty breathing.<BR><BR><BR>PRESCRIPTIONS<BR><BR>Dynabac : Enteric Coated Tablet : 250 mg : Oral<BR>Dispense: 10, Quantity: 1, Schedule: once (at bedtime)<BR><BR>ENGLISH DISCHARGE FOOTER<BR><br><br><SPAN CLASS="title_info">DISCHARGE INSTRUCTIONS RECEIPT </SPAN><br><br><BR>As Always, You are the most important factor in your recovery.  Please follow these instructions carefully.  If you have problems that we have not discussed, CALL OR VISIT YOUR DOCTOR RIGHT AWAY.  If you can't reach your doctor, return to the emergency department.<BR><BR><BR>YOU WERE TREATED DURING YOUR VISIT BY:<BR><BR><BR>FOLLOWUP CONTACTS<BR><BR><BR>THE FOLLOWING SPECIAL INSTRUCTIONS WERE GIVEN<BR>test<BR><BR><BR>THE FOLLOWING MEDICAL INSTRUCTIONS WERE GIVEN<BR>ASCITES (ABDOMINAL FLUID)<BR><BR><BR>THE FOLLOWING PRESCRIPTIONS WERE GIVEN<BR><BR>Dynabac : Enteric Coated Tablet : 250 mg : Oral<BR>Dispense: 10, Quantity: 1, Schedule: once (at bedtime)<BR><BR>____________________<BR><BR><BR>"I Understand the written and discussed instructions.  My questions have been answered."<BR><BR>_____________________________________________________<BR>Patient or responsible person<BR><BR>_____________________________________________________<BR>Physician or Nurse.<BR><BR>SEATBELTS:  There is no doubt that seatbelts save lives.  Every day in the Emergency Department we see people driving without seatbelts are more severely hurt.  We always buckle up.  Please do the same!<BR>*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-<BR>The end of the discharge instructions is here <br><br><SPAN CLASS="title_info">MEDICATION RECONCILIATION </SPAN><br><br><BR><BR>You were seen in the Emergency Department on: Thu Jan 04 2007<BR><BR>MEDICATIONS GIVEN WHILE IN THE EMERGENCY DEPARTMENT<BR>Proventil  1 puff(s) Nebulizer<BR><BR>HOME MEDICATIONS <BR><BR>Topical Rubbing Alcahol<BR><BR>CHANGE THE FREQUENCY<BR>Ephedrine Sulfate<BR>Change the frequency<BR>50 mg Oral 2 times a day (with meals). Last Taken: Breakfast.<BR><BR>CONTINUE AS PRESCRIBED<BR>Aspirin<BR>Continue as prescribed<BR>10 mg Oral 1 to 2 times a day.<BR>Lac-Dose<BR>Continue as prescribed<BR>5 mg Oral 4 times a day (after meals and at bedtim.<BR>Refill ASAP<BR><BR>STOP TAKING THIS MEDICATION<BR>Coricidin<BR>Stop taking this medication<BR>1 LOZ Oral 2 to 4 times a day.<BR><BR>ADDITIONAL NOTES<BR>Nothing unusual<BR>Reviewed with Primary Care Physician<BR><BR>PRESCRIPTIONS<BR>Dynabac<BR>1 x 250 mg, Oral, once (at bedtime)
20070104145755:839|-1|||41
20070104145755:839|-1|||42
20070104145844:839|5|ADMIN|CHART VIEW|
20070105094459:878:87278|210|MEDICATION SERVICE|Aspirin|^s=Order: Aspirin : 325 mg : Oral<LF>Ordered: Fri Jan 05 2007 09:44<LF>Ordered by: KHALED M ABDELHAMID MD<LF>Entered by: Tereza Garcia Fri Jan 05 2007 09:44 
20070105094459:878:87278:|210|MEDICATION SERVICE|Aspirin|^s=Order: Aspirin : 325 mg : Oral<LF>Ordered: Fri Jan 05 2007 09:44<LF>Ordered by: KHALED M ABDELHAMID MD<LF>Entered by: Tereza Garcia Fri Jan 05 2007 09:44 <LF>Documented as given by: Tereza Garcia Fri Jan 05 2007 09:45 <LF>Patient, Medication, Dose, Route and Time verified prior to administration.
20070105094512:839|-1|||52
20070105094517:995|9|ADMIN|PATIENT DATA CHANGE|^s=  Attending changed from (none) to Ray Rarey (Phys)
20070105094741:839:87145|15|PRESCRIPTION|Albuterol Sulfate|^s=Aerosol : 90 Mcg/Inh : Inhalation=Quantity: ***2*** Unit: puff Route: Inhalation Schedule: every 4 hours Dispense: ***1***
20070108104217:995|9|ADMIN|PATIENT DATA CHANGE|^s=  Primary Nurse changed from (none) to Robert Hilgart Rn
20070109114418:658|5|ADMIN|CHART VIEW|
20070109114908:1256:439905|210|MEDICATION SERVICE|Alinia|^s=Order: Alinia : 100 mg/5 ml : Intervenous<LF>Repeat: 3<LF>Ordered: Tue Jan 09 2007 11:49<LF>Ordered by: Joe Toth, MD<LF>Entered by: Joseph Toth Tue Jan 09 2007 11:49 
20070109114934:1256:440283|210|MEDICATION SERVICE|Protostat|^s=Order: Protostat : 1 : Intravenous<LF>Repeat: 11<LF>Ordered: Tue Jan 09 2007 11:49<LF>Ordered by: Joe Toth, MD<LF>Entered by: Joseph Toth Tue Jan 09 2007 11:49 
20070109114908:1256:439905:::::20070109114955:658|210|MEDICATION SERVICE|(CANCELLED) Alinia|^s=Order: Alinia : 100 mg/5 ml : Intervenous<LF>Repeat: 3<LF>Ordered: Tue Jan 09 2007 11:49<LF>Ordered by: Joe Toth, MD<LF>Entered by: Joseph Toth Tue Jan 09 2007 11:49 <LF>Cancelled by: Joseph Toth. Tue Jan 09 2007 11:49<LF>&^U=Cancel reason: Symptoms resolved
20070109114955:658|-1|||58
20070109115124:1256|5|ADMIN|CHART VIEW|
20070109115148:1256|5|ADMIN|CHART VIEW|
20070109115148:1256|5|ADMIN|CHART VIEW|
20070109115148:1256|5|ADMIN|CHART VIEW|
20070109115238:1256|5|ADMIN|CHART VIEW|
20070109115250:1256|5|ADMIN|CHART VIEW|
20070109115250:1256|5|ADMIN|CHART VIEW|
20070109115250:1256|5|ADMIN|CHART VIEW|
20070109115514:1256|5|ADMIN|CHART VIEW|
20070109115520:1256|5|ADMIN|CHART VIEW|
20070109115520:1256|5|ADMIN|CHART VIEW|
20070109115520:1256|5|ADMIN|CHART VIEW|
20070109115723:1256|5|ADMIN|CHART VIEW|
20070109115742:1256|5|ADMIN|CHART VIEW|
20070109115742:1256|5|ADMIN|CHART VIEW|
20070109115742:1256|5|ADMIN|CHART VIEW|
20070109115810:1256|5|ADMIN|CHART VIEW|
20070109120023:1256|5|ADMIN|CHART VIEW|
20070109120031:1256|5|ADMIN|CHART VIEW|
20070109120031:1256|5|ADMIN|CHART VIEW|
20070109120031:1256|5|ADMIN|CHART VIEW|
20070109120417:1256|7|ADMIN|CHART PRINT|
20070109120645:1256|5|ADMIN|CHART VIEW|
20070109120703:1256|5|ADMIN|CHART VIEW|
20070109120744:1256|5|ADMIN|CHART VIEW|
20070109120753:1256|7|ADMIN|CHART PRINT|
20070109120826:1256|7|ADMIN|CHART PRINT|
20070109120856:1256|7|ADMIN|CHART PRINT|
20070109121030:1256|5|ADMIN|CHART VIEW|
20070109121036:1256|7|ADMIN|CHART PRINT|
20070109121036:1256|7|ADMIN|CHART PRINT|
20070109121036:1256|7|ADMIN|CHART PRINT|
20070109121326:1256|5|ADMIN|CHART VIEW|
20070109121330:1256|5|ADMIN|CHART VIEW|
20070109121330:1256|5|ADMIN|CHART VIEW|
20070109121330:1256|5|ADMIN|CHART VIEW|
20070109121643:1256|5|ADMIN|CHART VIEW|
20070109121650:1256|5|ADMIN|CHART VIEW|
20070109121650:1256|5|ADMIN|CHART VIEW|
20070109121650:1256|5|ADMIN|CHART VIEW|
20070109121751:1256|5|ADMIN|CHART VIEW|
20070109121757:1256|5|ADMIN|CHART VIEW|
20070109121757:1256|5|ADMIN|CHART VIEW|
20070109121757:1256|5|ADMIN|CHART VIEW|
20070131162502:995|5|ADMIN|CHART VIEW|
20070131162521:995:2357319&:::::::::|211|CALL BACK|CALL BACK|^SStatus:=Open&^SReason:=Routine
20070131162521:995::::::::::|211|CALL BACK|FOLLOW UP|^D=Patient improving&^D=Patient asymptomatic
20070202152853:93|17|INSTRUCTION|SPECIAL|^s=test
20070202152853:93|17|INSTRUCTION|INSTRUCTIONS|PLEASE READ CAREFULLY<BR><BR>You/Your significant other have received examination and treatment on an emergency basis.  Contact your doctor or the physician we have referred you to within 24 hours to arrange for follow up care.  Return to this facility if you have any problems, or are unable to contact your physician.<BR><BR>XRAYS<BR><BR>The interpretation of x-rays at the time of the emergency visit may only be a preliminary report.  You will be notified if there is a change in the interpretation when the x-rays are reviewed by the radiologist.<BR><BR>CULTURES<BR><BR>Cultures taken at the time of the emergency visit are not ready until one to several days afterwards.  If culture results are positive, you will be notified if change in the treatment is necessary.<BR><BR><BR>TREATED BY:<BR>Attending Physician/Resident(s)<BR>- Rarey (Phys), Ray<BR>Primary Nurse(s)<BR>- Hilgart Rn, Robert<BR><BR><BR>FOLLOWUP CONTACTS<BR><BR><BR>SPECIAL INSTRUCTIONS<BR>test<BR><BR><BR>PRESCRIPTIONS<BR><BR><BR>Dynabac : Enteric Coated Tablet : 250 mg : Oral<BR>Dispense: 10, Quantity: 1, Schedule: once (at bedtime)<BR><BR><BR>Albuterol Sulfate : Aerosol : 90 Mcg/Inh : Inhalation<BR>Dispense: 1, Quantity: 2, Schedule: every 4 hours<BR><BR>ENGLISH DISCHARGE FOOTER<BR><br><br><SPAN CLASS="title_info">DISCHARGE INSTRUCTIONS RECEIPT </SPAN><br><br><BR>Header<BR><BR><BR>YOU WERE TREATED DURING YOUR VISIT BY:<BR>Attending Physician/Resident(s)<BR>- Rarey (Phys), Ray<BR>Attending Nurse(s)<BR>- Hilgart Rn, Robert<BR><BR><BR>FOLLOWUP CONTACTS<BR><BR><BR>THE FOLLOWING SPECIAL INSTRUCTIONS WERE GIVEN<BR>test<BR><BR><BR>THE FOLLOWING PRESCRIPTIONS WERE GIVEN<BR><BR><BR>Dynabac : Enteric Coated Tablet : 250 mg : Oral<BR>Dispense: 10, Quantity: 1, Schedule: once (at bedtime)<BR><BR><BR>Albuterol Sulfate : Aerosol : 90 Mcg/Inh : Inhalation<BR>Dispense: 1, Quantity: 2, Schedule: every 4 hours<BR><BR>____________________<BR><BR><BR>"I Understand the written and discussed instructions.  My questions have been answered."<BR><BR>_____________________________________________________<BR>Patient or responsible person<BR><BR>_____________________________________________________<BR>Physician or Nurse.<BR><BR>SEATBELTS:  There is no doubt that seatbelts save lives.  Every day in the Emergency Department we see people driving without seatbelts are more severely hurt.  We always buckle up.  Please do the same!<BR>*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-*-<BR>The end of the discharge instructions is here <br><br><SPAN CLASS="title_info">MEDICATION RECONCILIATION </SPAN><br><br><BR>Header<BR><BR>You were seen in the Emergency Department on: Thu Jan 04 2007<BR><BR>KNOWN ALLERGIES<BR>Lovenox - Questionable<BR>nuts<BR>Tigan<BR><BR>MEDICATIONS GIVEN WHILE IN THE EMERGENCY DEPARTMENT<BR>Aspirin  325 milligram(s) Oral<BR>Proventil  1 puff(s) Nebulizer<BR><BR>HOME MEDICATIONS <BR><BR><BR>Topical Rubbing Alcahol<BR><BR>CHANGE THE FREQUENCY<BR><BR>Ephedrine Sulfate<BR>Change the frequency<BR>50 milligram(s) Oral 2 times a day (with meals). Last Taken: Breakfast.<BR><BR>CONTINUE AS PRESCRIBED<BR><BR>Aspirin<BR>Continue as prescribed<BR>10 milligram(s) Oral 1 to 2 times a day.<BR><BR>Lac-Dose<BR>Continue as prescribed<BR>5 milligram(s) Oral 4 times a day (after meals and at bedtim. needs to refill.<BR>Refill ASAP.<BR><BR>STOP TAKING THIS MEDICATION<BR><BR>Coricidin<BR>Stop taking this medication<BR>1 lozenge Oral 2 to 4 times a day.<BR><BR>ADDITIONAL NOTES<BR>Nothing unusual<BR>Reviewed with Primary Care Physician<BR><BR>PRESCRIPTIONS<BR><BR>Albuterol Sulfate<BR>1 x 90 Mcg/Inh, Inhalation, every 4 hours<BR>Dynabac<BR>1 x 250 mg, Oral, once (at bedtime)
20070202152854:93|-1|||48
20070202152854:93|-1|||49
20070202152854:93|-1|||50
20070202152910:93|5|ADMIN|CHART VIEW|
20070202152921:93|5|ADMIN|CHART VIEW|
20070202153023:93|5|ADMIN|CHART VIEW|
20070208150731:93|5|ADMIN|CHART VIEW|
20070208150814:93|5|ADMIN|CHART VIEW|
20070208150842:93|5|ADMIN|CHART VIEW|
200702121051:93|9|ADMIN|PATIENT DATA CHANGE|^s=Primary nurse changed from Hilgart Rn Robert to Ahlborn Cathy
20070212105339:93|9|ADMIN|PATIENT DATA CHANGE|^s=Gender: Unknown
20070212105413:93|9|ADMIN|PATIENT DATA CHANGE|^s=Admitting Doctor: Teset Admit&^s=Referring Doctor: Test Refer&^s=Family Doctor: Test Family
20070212105536:93|9|ADMIN|PATIENT DATA CHANGE|^s=Withdraw Consent: Y&^s=Domestic Violence 1: number four&^s=Changed 1: number eleven&^s=Custom Code 3: number eight&^s=customized 45: number eighteen&^s=New115: red5&^s=customized 65: Jacket&^s=testing color5: Test 1&^s=Tetanus in last 5: No tetanus in 5 yrs.
20070212105839:93|16|DISPOSITION|PATIENT|^s=Disposition:     Home&^s=Condition: Guarded
20070222150843:995|16|DISPOSITION|PATIENT|^s=Complaint: Back Pain&^s=Remove from ER
20070222150844:995|7|ADMIN|CHART PRINT|
20070222150844:995|7|ADMIN|CHART PRINT|
20070921134150:1|5|ADMIN|CHART VIEW|^C=XML view
20070921134153:0|7|ADMIN|CHART PRINT|^s=Chart sent by text interface
20090417113343:1|5|ADMIN|CHART VIEW|^C=XML view
20100721094526:1|5|ADMIN|CHART VIEW|^C=XML view
20100722083150:1|5|ADMIN|CHART VIEW|^C=XML view

20060721093134:2444:|1|TRIAGE|PATIENT|^sNAME:=Jane Smith&^sLANGUAGE:=English&^sIBEX NUMBER:=20060721093134
20060721093134:2444::|10|FLOWSHEET|VITAL SIGNS|BP^PULSE^RESP^TEMP^PAIN^O2 SAT^TIME
20060721093204:2444|9|ADMIN|PATIENT DATA CHANGE|^s=Urgency:  Urgent
20060721093332:2444|18|DIAGNOSIS|FINAL|^SPRIMARY:=APHASIA^^U
20061103091809:2444::::::::::1812561|210|MEDICATION SERVICE|ACTH-80|^D=No signs or symptoms of allergic reaction noted
20070906081812:2444:::::::::::20070906074327|2|ROS|EYES|^D=Negative eye review of systems
20061103091809:2444:12345:3:I:e45b:Y:20070906111305:2444:654:15649:20070906074327|210|MEDICATION SERVICE|ACTH-80|^D=No signs or symptoms of allergic reaction noted
