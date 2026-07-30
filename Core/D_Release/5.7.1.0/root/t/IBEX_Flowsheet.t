# Automated tests for Flowsheet printout

use strict;
use Test::More 'no_plan';
use_ok('IBEX::AUTH');
use_ok('IBEX::DB');
use_ok('IBEX::EMR');
use_ok('IBEX::Flowsheet');
use_ok('IBEX::Patient');
use_ok('IBEX::Print');
use_ok('IBEX::Utils');
use_ok('TestMethods');

END { cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT}     = sub { exit; };
$SIG{BREAK}   = sub { exit; };
$SIG{TERM}    = sub { exit; };

my $site = $IBEX::AUTH::USER_SITE = 255;
my $user = $IBEX::AUTH::USER = 1;
my $ibex = IBEX::Time::timestamp();

my $DB = IBEX::DB->create();

my $ORG = $DB->select_row('SELECT * FROM org WHERE site=?', $site);
my $PAT = $DB->select_row('SELECT TOP 1 * FROM pat WHERE site=? ORDER BY ibex DESC', 1);

my $username = 'Flowsheet Tester';
my $output_file = join('\\', get_root_root(), 't', 'flowsheet.txt');

# Creates bad chart file location - should get failure return
$PAT->{'site'} = 1000;
my $ret = IBEX::Flowsheet::flowsheet($PAT, $ORG);
ok(!$ret, 'Failure from call to flowsheet() with bad site');

@{$PAT}{'ibex', 'site'} = ($ibex, $site);

# Test 2.x charts
my $append;
$ORG->{'firstnct'} = IBEX::Time::add_days(365, $ibex);
open my $output_fh, '>', $output_file;
$ret = IBEX::Flowsheet::flowsheet($PAT, $ORG, $output_fh);
close $output_fh;
ok(!$ret, 'Failure from call to flowsheet() for 2.x patient');
ok(!-s $output_file, 'Nothing written to output file');

# Blank org.firstnct causes patient to be treated as a 2.x patient.
$ORG->{'firstnct'} = '';
open my $output_fh, '>', $output_file;
$ret = IBEX::Flowsheet::flowsheet($PAT, $ORG, $output_fh);
close $output_fh;
ok(!$ret, 'Failure from call to flowsheet() for 2.x patient');
ok(!-s $output_file, 'flowsheet() created output file for 2.x patient');

my $chart_file_2x = join('\\', get_root(), 'nurse', substr($ibex, 0, 4), substr($ibex, 4, 2), "${ibex}f.txt");
my $chart_dir_2x = $chart_file_2x;
$chart_dir_2x =~ s/\d{14}f\.txt$//;
my $created_dir_2x;
unless (-d $created_dir_2x) {
  $created_dir_2x = 1;
  IBEX::Utils::create_directory($chart_dir_2x);
}

unless(ok(-d $chart_dir_2x, 'Directory exists for 2.x chart file')) {
  diag("Could not create 2.x test chart file directory $chart_dir_2x. Cannot continue.");
  exit;
}

unlink $chart_file_2x if -e $chart_file_2x;
open my $chart, '>', $chart_file_2x;
print $chart "F|Vital Signs|BP|Pulse|Monitor|Resp Rate|Temp|Mental status
V|200101021351:36:JE|120/80|100|sr|18|101|alert
F|Pain scale|Pain scale (0-10)|Site|Pain scale (0-10)|Site
V|200101021352:36:JE|||||||9|RA||
F|Abdominal Female|Vomiting (cc)|Color|Diarrhea (cc)|Color|PO intake type|PO intake amt|Urine output (cc)|Bowel sounds|Vaginal bleeding (cc)
";
close $chart;

unless(ok(-e $chart_file_2x, 'Created 2.x test chart file')) {
  diag("Could not create 2.x test chart file $chart_file_2x. Cannot continue.");
  exit;
}

my $tf_file = get_root() . 'temp\\' . $ibex . $IBEX::AUTH::USER . '.fsf';
unlink($tf_file) if -e $tf_file;
ok(!-e $tf_file, 'Temp .fsf file does not exist for 2.x patient');

# This should work but create a file in temp.
$ret = IBEX::Flowsheet::flowsheet($PAT, $ORG, undef, $username);
ok($ret, 'Success from flowsheet() for 2.x patient w/o file handle');
my $size = (-s $tf_file);
ok($size, 'Temp .fsf file for 2.x patient has content');

# So should this, but now we're appending.
$ret = IBEX::Flowsheet::flowsheet($PAT, $ORG, undef, $username, 1);
ok($ret, 'Success from flowsheet() for 2.x patient w/o file handle w/ append');
my $new_size = (-s $tf_file);
cmp_ok($new_size, '>', $size, 'Temp .fsf file for 2.x patient had more content appended');

my $patient = IBEX::Patient->new({ 'ibex' => $PAT, 'site' => $ORG });
my $nm = "Name:\\s+" . quotemeta($patient->get_name({'truncate' => 1})) . "\\s+Age:\\s+$PAT->{'age'}$PAT->{'ageunits'}\\s+MR:\\s+" . IBEX::Print::mask_medrec($PAT->{'medrec'}) . "\\s+Acct:\\s+$PAT->{'acctnum'}";

# $FSFIL can be pulled from 'main', or created by IBEX::Flowsheet.
our $FSFIL;
foreach my $ptype ('P', 'C') {
  if ($ptype eq 'C') {
    $FSFIL = $chart_file_2x;
  } else {
    $FSFIL = undef;
  }
  open my $output_fh, '>', $output_file;
  my $ret = IBEX::Flowsheet::flowsheet($PAT, $ORG, $output_fh, $username, undef, $ptype);
  unless(ok($ret, 'Success from flowsheet() for 2.x patient')) {
    close $output_fh;
    next;
  }
  close $output_fh;
  ok(-s $output_file, 'flowsheet() created output file for 2.x patient');

  my $msg = "in type $ptype output for 2.x patient";
  my @fs_content_lines = get_content($output_file);
  my $content = join('', @fs_content_lines);
  like($content, qr/Prepared:.+ by \Q$username/, "Found 'prepared by' $msg");
  like($content, qr/EMERGENCY FLOW SHEET RECORD/, "Found heading $msg");
  like($content, qr/$nm/, "Found patient information $msg");

  if (-e $output_file) {
    ok(unlink($output_file), 'Removed test flowsheet output file');
  }
}

# Test 3.x charts
my $EMR_3x = IBEX::EMR->new($site, $ibex, {'for_writing' => 1});
my $chart_file_3x = $EMR_3x->{'emr_file'};
my $chart_dir_3x = $chart_file_3x;
$chart_dir_3x =~ s/\d{14}\.txt$//;
my $created_dir_3x;
unless (-d $chart_dir_3x) {
  $created_dir_3x = 1;
  IBEX::Utils::create_directory($chart_dir_3x);
}
unless(ok(-d $chart_dir_3x, 'Directory exists for 3.x test chart file')) {
  diag("Could not create 3.x test chart file directory $chart_dir_3x. Cannot continue.");
  exit;
}

unlink $chart_file_3x if -e $chart_file_3x;
open my $chart, '>', $chart_file_3x;
while(<DATA>) {
  print $chart $_;
}
close $chart;

unless(ok(-e $chart_file_3x, 'Created 3.x test chart file')) {
  diag("Could not create 3.x test chart file $chart_file_3x. Cannot continue.");
  exit;
}

$ORG->{'firstnct'} = IBEX::Time::subtract_days(365, $ibex);
foreach my $ptype ('P', 'C') {
  open my $output_fh, '>', $output_file;
  my $ret = IBEX::Flowsheet::flowsheet($PAT, $ORG, $output_fh, $username, undef, $ptype);
  unless(ok($ret, 'Success from flowsheet() for 3.x patient')) {
    close $output_fh;
    next;
  }
  close $output_fh;
  ok(-s $output_file, 'flowsheet() created output file for 3.x patient');

  my $msg = "in type $ptype output for 3.x patient";
  my @fs_content_lines = get_content($output_file);
  my $content = join('', @fs_content_lines);
  like($content, qr/Prepared:.+ by \Q$username/, "Found 'prepared by' $msg");
  like($content, qr/EMERGENCY FLOW SHEET RECORD/, "Found heading $msg");
  unlike($content, qr/Inactive Attribute/, "Did not find inactive entry $msg");
  like($content, qr/This is not a real section/, "Found differing section entry $msg");
  like($content, qr/$nm/, "Found patient information $msg");

  if (-e $output_file) {
    ok(unlink($output_file), 'Removed test flowsheet output file');
  }
}

sub cleanup {
  if (-e $tf_file) {
    ok(unlink($tf_file), 'Removed test .fsf file for 2.x patient');
  }
  if (-e $chart_file_2x) {
    ok(unlink($chart_file_2x), 'Removed 2.x test chart file');
  }
  if ($created_dir_2x) {
    ok(rmdir($chart_dir_2x), 'Removed 2.x test chart file directory');
  }
  if (-e $chart_file_3x) {
    ok(unlink($chart_file_3x), 'Removed 3.x test chart file');
  }
  if ($created_dir_3x) {
    ok(rmdir($chart_dir_3x), 'Removed 3.x test chart file directory');
  }
}

sub get_content {
  my $file = shift;
  open my $f, '<', $file;
  my @lines = <$f>;
  close $f;

  return @lines;
}

# Test 3.x chart file
__DATA__
20100629130051:2542:|1|TRIAGE|ADMISSION|^sTRANSPORT:^TRIAGEHEADER5=Carried&^sDEPT:^TRIAGEHEADER10=Emergency&^sBED:^TRIAGEHEADER11=WAIT
20100629130051:2542:|1|TRIAGE|PATIENT|^sNAME:=Test, Alg3&^sTIME OF GREET:=&^sTIME OF CALL IN:=&^sLANGUAGE:=English&^sAdmissions:=Kidney Stone Protocol&^sMedications:=No meds&^sLatex allergy:=Maybe&^sDomestic Violence:=Other&^sLanguage Barrier:=Blind&^sIsolation:=TB&^sProtocols:=Bed Acknowledged&^sCash:=Not Applicable&^sACCOUNT NUMBER:=AC10454&^sPATIENT HAS WITHDRAWN CONSENT:=Y
20100629130051:2542:::I|1|TRIAGE|PATIENT|^sIBEX NUMBER:=20100629130051
20100629130051:2542|10|FLOWSHEET|VITAL SIGNS|BP^PULSE^RESP^TEMP^PAIN^O2 SAT^TIME
20100629130000:0::::::::29062|216|CURRENT MEDICATIONS|Ciprofloxacin|^c=Entered brand: Cipro 250 mg oral tablet ^c=by System
20100629130001:0::::::::29063|19|ALLERGY|Bactrim|^c-=Dysphagia&^c=by System
20100629130002:0::::::::29064|19|ALLERGY|ampicillin|^c-=Sob&^c=by System
20100629130003:0::::::::29065|19|ALLERGY|Latex|^c-=Latex&^c=by System
20100629130004:0::::::::29066|19|ALLERGY|Codeine Sulfate|^c-=Anaphylaxis&^c=by System
20100629130102:2542|5|ADMIN|CHART VIEW|
20120114132619:2542:::::::::::20120114012612|202|DOCTOR NOTES|OTHER HISTORY|^U=reviewed prior patient visit records.
20120118055349:2542::::b62e::::::49053178:20120118055344|11|FLOWSHEET||190/80^^^^^^1/18/2012 05:53
20120118055349:2542::::b62e::::::49053178:20120118055344|11|FLOWSHEET ATTRIBUTES||(Sitting Down)^^^^^^
20120118055359:2542|-1|||249
20120118055359:2542|-1|||250
20120118055527:2542::::b185::::::49053276:20120118055404|11|FLOWSHEET||190/80^^^^^^1/18/2012 05:54
20120118055527:2542::::b185::::::49053276:20120118055404|11|FLOWSHEET ATTRIBUTES||(Sitting Down)^^^^^^
20120118055532:2542::::3d93::::::49053281:20120118055528|11|FLOWSHEET||^90^^^^^1/18/2012 05:55
20120118055532:2542::::3d93::::::49053281:20120118055528|11|FLOWSHEET||^90^^^^^1/18/2012 05:55
20120118055536:2542::::3d94::::::49053281:20120118055528|11|FLOWSHEET ATTRIBUTES||(Sitting Down)^^^^^^
20120118055536:2542::::3d94::::::49053281:20120118055528|11|FLOWSHEET ATTRIBUTES||(Sitting Down)^^^^^^
20120118055539:2542::::4698::::::49053288:20120118055533|11|FLOWSHEET||^^56 times 4, divided by 12 plus the square root of 5^^^^1/18/2012 05:55
20120118055539:2542::::4698::::::49053288:20120118055533|11|FLOWSHEET ATTRIBUTES||Not standing (Sitting Down on a chair and this is long)^^^^^^
20120118055546:2542::::507a::::::49053295:20120118055540|11|FLOWSHEET||^^^^6^^1/18/2012 05:55
20120118055546:2542::::507a::::::49053295:20120118055540|11|FLOWSHEET ATTRIBUTES||^^^^^^
20120118055554:2542:::I:6851::::::49053303:20120118055547|11|FLOWSHEET||^^^98.6^^^1/18/2012 05:55
20120118055554:2542:::I:6851::::::49053303:20120118055547|11|FLOWSHEET ATTRIBUTES||(Inactive Attribute)^^^^^^
20120126084411:2542::::86d7::::::49754600:20120126084404|11|FLOWSHEET||^^^^^15^1/26/2012 08:44
20120126084411:2542::::86d7::::::49754600:20120126084404|11|FLOWSHEET ATTRIBUTES||(Sitting Down)^^^^^on Room Air^
20120126084417:2542::::86e3::::::49754606:20120126084404|11|FLOWSHEET||^^^^^15^1/26/2012 08:44
20120126084417:2542::::86e3::::::49754606:20120126084404|11|FLOWSHEET ATTRIBUTES||(Sitting Down)^^^^^on Room Air^
20120126084418:2542::::86e4::::::49754607:20120126084404|11|FLOWSHEET||^^^^^15^1/26/2012 08:44
20120126084418:2542::::86e4::::::49754607:20120126084404|11|FLOWSHEET ATTRIBUTES||(Sitting Down)^^^^^on Room Air^
20120126084419:2542::::86e5::::::49754608:20120126084404|11|FLOWSHEET||^^^^^15^1/26/2012 08:44
20120126084419:2542::::86e5::::::49754608:20120126084404|11|FLOWSHEET ATTRIBUTES||(Sitting Down)^^^^^on Room Air^
20120126084420:2542::::86e6::::::49754609:20120126084404|11|FLOWSHEET||^^^^^15^1/26/2012 08:44
20120126084420:2542::::86e6::::::49754609:20120126084404|11|FLOWSHEET ATTRIBUTES||(Sitting Down)^^^^^on Room Air^
20120126084421:2542::::86e7::::::49754610:20120126084404|11|FLOWSHEET||^20^30^40^50^15^1/26/2012 08:44
20120126084421:2542::::86e7::::::49754610:20120126084404|11|FLOWSHEET ATTRIBUTES||(Sitting Down)^Neck^Wrist^Mouth^XXXXXXXXXXXXXXXX^on Room Air^
20120126084422:2542::::86e8::::::49754611:20120126084404|11|FLOWSHEET||^^^^^15^1/26/2012 08:44
20120126084422:2542::::86e8::::::49754611:20120126084404|11|FLOWSHEET ATTRIBUTES||(Sitting Down)^^^^^on Room Air^
20120126084423:2542::::86e9::::::49754612:20120126084404|11|FLOWSHEET||^^^^^15^1/26/2012 08:44
20120126084423:2542::::86e9::::::49754612:20120126084404|11|FLOWSHEET ATTRIBUTES||(Sitting Down)^^^^^on Room Air^
20120126084424:2542::::86f0::::::49754613:20120126084404|11|FLOWSHEET||^^^^^15^1/26/2012 08:44
20120126084424:2542::::86f0::::::49754613:20120126084404|11|FLOWSHEET ATTRIBUTES||(Sitting Down)^^^^^on Room Air^
20120126085424:2542::::86fa::::::49454613:20120126084404|11|FLOWSHEET ATTRIBS||This is not a real section^
20120126084425:2542::::86f0::::::49754614:20120126084404|11|FLOWSHEET||^^^^^15^1/26/2012 08:44
20120126084425:2542::::86f0::::::49754614:20120126084404|11|FLOWSHEET ATTRIBUTES||(Sitting Down)^^^^^on Room Air^
20120126090344:2542|10|FLOWSHEET|Output|Urine^Stool^Emesis^I > than O by:
20120126090353:2542::::6268::::::49755782:20120126090345|11|FLOWSHEET||^^^^^^1/26/2012 09:03^1^2^3^4
20120126090353:2542::::6268::::::49755782:20120126090345|11|FLOWSHEET ATTRIBUTES||(Sitting Down)^^^^^^^^^^
20120126090610:2542|10|FLOWSHEET|Intake|Prehospital^PO^IV^Blood^NGT/OGT^Tube feedings^Other
20120126090622:2542::::6c3a::::::49755931:20120126090611|11|FLOWSHEET||^^^^^^1/26/2012 09:06^^^^^5^6^7^8^9^10^11
20120126090622:2542::::6c3a::::::49755931:20120126090611|11|FLOWSHEET ATTRIBUTES||(Sitting Down)^^^^^^^^^^^^^^^^^
20120119134046:2542|5|ADMIN|CHART VIEW|

