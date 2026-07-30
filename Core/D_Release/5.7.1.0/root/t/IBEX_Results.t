#===============================================================================
#
#         FILE:  IBEX_Results.t
#
#  DESCRIPTION:  Tests IBEX::Results
#
#       AUTHOR:  Nick D'Andrea (ND), <Nick_D'Andrea@picis.com>
#      COMPANY:  PICIS, Inc.
#      VERSION:  1.0
#      CREATED:  5/14/2009 3:23:51 PM Central Daylight Time
#===============================================================================
use strict;

use Test::More 'no_plan';
use File::Copy;
use TestMethods;

our %charts;
my $root = get_root();

use_ok('IBEX::AUTH');
use_ok('IBEX::EMR');
use_ok('IBEX::Results');
use_ok('IBEX::Utils');

my $site = 255;
$IBEX::AUTH::USER      = 1351;
$IBEX::AUTH::USER_SITE = $site;

my $link_ord       = "${root}link\\\\ord\\\\";
my $IBEX           = '20030128111945';
my $account_number = '923923';

my @PCHART = (
    'TROPONIN|<0.01 |NG/ML|<   0.05|TROPONIN I|105|D|Collection DT: Sat Jun 10, 2006 02:19||LAB|LABORATORY|00032|F',
    '|RESULT STATUS: FINALIZED.   ORDERING DOCTOR: Matthew Brouchard, MD.<BR><BR>FINDINGS: 1. 6 mm calculus is seen in the proximal left ureter with mild obstructive uropathy. 2. 3 mm nonobstructing calculus is seen in the left kidney. 3. 7 mm gallbladder calculus is evident without evidence of cholecystitis<BR><BR>IMPRESSION:  The liver and spleen are within normal limits. No pancreatic pathology is observed. 7 mm calcified calculus is observed in the gallbladder. The kidneys are within normal limits in size. No renal masses are seen. 3 mm nonobstructing calculus is seen in the left kidney. There is nonspecific perinephric stranding noted bilaterally. 6 mm calculus is seen in the proximal left ureter with mild obstructive uropathy. The abdominal aorta is within normal limits in size. Atheromatous calcification is seen in the abdominal aorta. <BR>IMAGE|||CT PELVIS WITHOUT CONTRAST|99|D|Observe DT: Wed Jun 14, 2006 14:25||RAD|RADIOLOGY|00010|',
    'REPORT|HISTORY:   Left facial numbness.<BR>FINDINGS:<BR>RIGHT:  No significant atherosclerotic plaque is evident.  The peak<BR>systolic velocities are within normal limits, measuring 68 cm/sec and<BR>92 cm/sec within the common carotid artery and internal carotid<BR>artery, respectively.<BR>LEFT:  No significant atherosclerotic plaque is evident.  The peak<BR>systolic velocities are within normal limits, measuring 76 cm/sec and<BR>97 cm/sec within the common carotid artery and the internal carotid<BR>artery, respectively.<BR>Antegrade flow is seen within the vertebral arteries.<BR>IMPRESSION:<BR>Unremarkable carotid duplex.  There is no evidence for hemodynamically<BR>significant stenosis.<BR>Interpreted by 1334 M.D.<BR>Status: P|||US-CAROTID DUPLEX|83|D|Observe DT: Thu Aug 05, 2004 13:25||RAD|RADIOLOGY|X364541-1|',
);

#my $chart_file = IBEX::CHART::get_chart_file($site, $IBEX);
#my $chart_dir = $chart_file;
#$chart_dir =~ s/\d{14}.+$//;
#IBEX::Utils::create_directory($chart_dir);
#open my $chart_fh, '>', $chart_file;
my $emr_opts = { 'keep_raw_lines' => 1, 'for_writing' => 1 };
my $EMR = IBEX::EMR->new($site, $IBEX, $emr_opts);
my @chart_lines = split(/\n/, "20030128111945:3189:|1|TRIAGE|ADMISSION|^sDEPT:^TRIAGEHEADER10=Emergency&^sBED:^TRIAGEHEADER11=WAIT
20030128111945:3189:|1|TRIAGE|PATIENT|^sNAME:=Winwood, Steve&^sLANGUAGE:=English
20030128111945:3189:::I|1|TRIAGE|PATIENT|^sIBEX NUMBER:=20030128111945
20030128111945:3189|10|FLOWSHEET|VITAL SIGNS|BP^PULSE^RESP^TEMP^PAIN^O2 SAT^TIME
20030128111945:3189::::f002::::::0:20090218101347|11|FLOWSHEET||^^^^^12^2/18/2009 10:13
20030128111945:3189::::f002::::::0:20090218101347|11|FLOWSHEET ATTRIBUTES||^^^^^ on ew
20030128111945:3189::::f002::::::0:20090218101347|1|TRIAGE|VITAL SIGNS|^sO2 Sat^TRIAGEHEADER17=12&^son^TRIAGEHEADER17=ew&^sTime^TRIAGEHEADER18=2/18/2009 10:13
20030128111945:3189|5|ADMIN|CHART VIEW|
20090515084340:3189|5|ADMIN|CHART VIEW|
20090515084351:3189|5|ADMIN|CHART VIEW|^D=Results viewed
20090515084445:3189|9|ADMIN|PATIENT DATA CHANGE|^s=Medical Record Number: 123&^s=Account Number: 123&^s=Protocols: (none)&^s=Medications: (none)&^s=Latex allergy: (none)&^s=Domestic Violence: (none)&^s=Language Barrier: (none)&^s=Isolation: (none)&^s=Admissions: (none)&^s=Cash: (none)
20110926083732:1|7|ADMIN|CHART PRINT|
20110926083732:1|7|ADMIN|CHART PRINT|
20110926083732:1|7|ADMIN|CHART PRINT|
20110926083732:1|7|ADMIN|CHART PRINT|^s=Chart sent by text interface
20110926083732:1|5|ADMIN|CHART VIEW|
20110926083732:1|5|ADMIN|CHART VIEW|
20110926083732:1|5|ADMIN|CHART VIEW|
20110926083732:1|5|ADMIN|CHART VIEW|^s=Foo (Test Site)
20111023093708:4091|5|ADMIN|CHART VIEW|
20111213080705:1|7|ADMIN|CHART PRINT|
20111213080705:1|7|ADMIN|CHART PRINT|
20111213080705:1|7|ADMIN|CHART PRINT|
20111213080705:1|7|ADMIN|CHART PRINT|^s=Chart sent by text interface
20111213080705:1|5|ADMIN|CHART VIEW|
20111213080705:1|5|ADMIN|CHART VIEW|
20111213080705:1|5|ADMIN|CHART VIEW|
20111213080705:1|5|ADMIN|CHART VIEW|^s=Foo (Test Site)
20120125083406:1|7|ADMIN|CHART PRINT|
20120125083406:1|7|ADMIN|CHART PRINT|
20120125083406:1|7|ADMIN|CHART PRINT|
20120125083406:1|7|ADMIN|CHART PRINT|^s=Chart sent by text interface
20120125083406:1|5|ADMIN|CHART VIEW|
20120125083406:1|5|ADMIN|CHART VIEW|
20120125083406:1|5|ADMIN|CHART VIEW|
20120125083406:1|5|ADMIN|CHART VIEW|^s=Foo (Test Site)
20120703130905:4091|5|ADMIN|CHART VIEW|
20120703131038:4091|5|ADMIN|CHART VIEW|
");
#close $chart_fh;
foreach my $chart_line (@chart_lines) {
	$EMR->add_new_lines( IBEX::EMR::emr_line($chart_line) );
}

## copy results files
my $results_1 = $link_ord . '255-123.txt';
my $results_2 = $link_ord . '255123456.txt';

unless (-d $link_ord) {
  mkdir($link_ord);
}
foreach($results_1, $results_2) {
  unless (-e $_) {
    open my $f, '>', $_;
    print $f 'MSH|^~@|LAB|08|IBEX||',$IBEX,'||ORU^R01|52300000005|P|2.1',"\n";
    close $f;
  }
}
# And now to test the methods/subroutines.
store_chart($IBEX, $IBEX::AUTH::USER_SITE);
IBEX::Results::pchart( $IBEX, @PCHART );
is(check_chart($IBEX, $IBEX::AUTH::USER_SITE), '3', 'can call $obj->pchart()');

# Overwrite config file with a known file
my $config = $root . '\\inc\\' . $IBEX::AUTH::USER_SITE . '\\configresults.xml';
move($config, $config.'.bak');

my @config_lines;
open my $f, '>', $config;
while(<DATA>) {
  push(@config_lines, $_);
  print $f $_;
}
close($f);

my $results = IBEX::Results->new({'ibex' => $IBEX, 'site' => $IBEX::AUTH::USER_SITE});
$results->pchart($IBEX, @PCHART);
store_chart($IBEX, $IBEX::AUTH::USER_SITE);
is(check_chart($IBEX, $IBEX::AUTH::USER_SITE), '3', 'can call $obj->pchart()');

$results->pchart($IBEX, @PCHART);
is(check_chart($IBEX, $IBEX::AUTH::USER_SITE), '3', 'can call $obj->pchart()');

isa_ok($results->get_results(), ref [], 'Empty results content');

my $results = IBEX::Results->new({'ibex' => $IBEX, 'site' => $IBEX::AUTH::USER_SITE, 'account_number' => $account_number});
isa_ok($results->get_results(), ref [], 'Empty results content w/ account number');
isa_ok($results->get_results(1), ref [], 'Empty results content posted to chart w/ account number');

# TODO: Load sample results data into ord_results and make more calls to get_results


store_chart($IBEX, $IBEX::AUTH::USER_SITE);
IBEX::Results::pchart( $IBEX, @PCHART );
is(check_chart($IBEX, $IBEX::AUTH::USER_SITE), '3', 'can call $obj->pchart()');

# Adding two, but only one is valid
push(@PCHART,
  'R^REPORT^L||Interpreted by 1334 M.D.||||||P|||||',
  'R^REPORT^L||Status: P|||||||||||P',
);
IBEX::Results::pchart( $IBEX, @PCHART );
is(check_chart($IBEX, $IBEX::AUTH::USER_SITE), '4', 'can call $obj->pchart()');

# Abnormal result
push(@PCHART,
  '9620233^TROPONIN^TROPONIN I^SMS||<0.01|NG/ML|<   0.05||U||F|||200606100255|MLBEDO^Ogunkanmi,Ekundayo|MLBEDO^Ogunkanmi,Ekundayo|'
);
IBEX::Results::pchart( $IBEX, @PCHART );
is(check_chart($IBEX, $IBEX::AUTH::USER_SITE, '&^D=<LF>*9620233^TROPONIN^TROPONIN I^SMS   <0.01'), '5', 'can call $obj->pchart()');

# Abnormal result with LAB test type
$PCHART[-1] = '9620233^TROPONIN^TROPONIN I^SMS||<0.01|NG/ML|<   0.05||U||F|LAB||200606100255|MLBEDO^Ogunkanmi,Ekundayo|MLBEDO^Ogunkanmi,Ekundayo|';
IBEX::Results::pchart( $IBEX, @PCHART );
is(check_chart($IBEX, $IBEX::AUTH::USER_SITE, '^G2^=&^g=Measurement&^g=Result                    &^g=Units&^g=Range&^G=&^g=<   0.05 &^D^=<   0.05 &^G1=&^g=9620233^TROPONIN^TROPONIN I^SMS&^g= &^g=<0.01&^U=<LF>*9620233^TROPONIN^TROPONIN I^SMS   <0.01&^g=NG/ML&^D= Range (NG/ML)'), '5', 'can call $obj->pchart()');


# Abnormal result with LAB test type and long result segment
$PCHART[-1] = '9620233^TROPONIN^TROPONIN I^SMS|ABCDEFGHIJKLMNOPQRSTUVWXYZ ABCDEFGHIJKLMNOPQRSTUVWXYZ ABCDEFGHIJKLMNOPQRSTUVWXYZ ABCDEFGHIJKLMNOPQRSTUVWXYZ ABCDEFGHIJKLMNOPQRSTUVWXYZ|<0.01|NG/ML|<   0.05||U||F|LAB||200606100255|MLBEDO^Ogunkanmi,Ekundayo|MLBEDO^Ogunkanmi,Ekundayo|';
IBEX::Results::pchart( $IBEX, @PCHART );
is(check_chart($IBEX, $IBEX::AUTH::USER_SITE, '^G2^=&^g=Measurement&^g=Result                    &^g=Units&^g=Range&^G=&^g=<   0.05 &^D^=<   0.05 &^G1=&^g=9620233^TROPONIN^TROPONIN I^SMS&^g=ABCDEFGHIJKLMNOPQR&^g=<0.01&^U=<LF>*9620233^TROPONIN^TROPONIN I^SMS ABCDEFGHIJKLMNOPQR <0.01&^G1=&^g=&^g=  STUVWXYZ&^g=&^U=<LF>*   STUVWXYZ &^G1=&^g=&^g=  ABCDEFGHIJKLMNOPQR&^g=&^U=<LF>*   ABCDEFGHIJKLMNOPQR &^G1=&^g=&^g=  STUVWXYZ&^g=&^U=<LF>*   STUVWXYZ &^G1=&^g=&^g=  ABCDEFGHIJKLMNOPQR&^g=&^U=<LF>*   ABCDEFGHIJKLMNOPQR &^G1=&^g=&^g=  STUVWXYZ&^g=&^U=<LF>*   STUVWXYZ &^G1=&^g=&^g=  ABCDEFGHIJKLMNOPQR&^g=&^U=<LF>*   ABCDEFGHIJKLMNOPQR &^G1=&^g=&^g=  STUVWXYZ&^g=&^U=<LF>*   STUVWXYZ &^G1=&^g=&^g=  ABCDEFGHIJKLMNOPQR&^g=&^U=<LF>*   ABCDEFGHIJKLMNOPQR &^G1=&^g=&^g=  STUVWXYZ&^g=&^U=<LF>*   STUVWXYZ&^g=NG/ML&^D= Range (NG/ML)'), '5', 'can call $obj->pchart()');

# Abnormal result with LAB test type and standard length result segment
$PCHART[-1] = '9620233^TROPONIN^TROPONIN I^SMS|ABCDEFGHI|<0.01|NG/ML|<   0.05||U||F|LAB||200606100255|MLBEDO^Ogunkanmi,Ekundayo|MLBEDO^Ogunkanmi,Ekundayo|';
IBEX::Results::pchart( $IBEX, @PCHART );
is(check_chart($IBEX, $IBEX::AUTH::USER_SITE, '^G2^=&^g=Measurement&^g=Result&^g=Units&^g=Range&^G=&^g=<0.05&^D^=<0.05&^G1=&^g=9620233^TROPONIN^TROPONINI^SMS&^g=ABCDEFGHI&^g=<0.01&^U=<LF>*9620233^TROPONIN^TROPONINI^SMSABCDEFGHI<0.01&^g=NG/ML&^D=Range(NG/ML)'), '5', 'can call $obj->pchart()');

# Repeat abnormal tests above with a normal result
$PCHART[-1] = '9620233^TROPONIN^TROPONIN I^SMS||<0.01|NG/ML|<   0.05||||F|LAB||200606100255|MLBEDO^Ogunkanmi,Ekundayo|MLBEDO^Ogunkanmi,Ekundayo|';
IBEX::Results::pchart( $IBEX, @PCHART );
is(check_chart($IBEX, $IBEX::AUTH::USER_SITE, '^G2^=&^g=Measurement&^g=Result&^g=Units&^g=Range&^G=&^g=<0.05&^D^=<0.05&^G=&^g=9620233^TROPONIN^TROPONINI^SMS&^g=&^g=<0.01&^D=<LF>9620233^TROPONIN^TROPONINI^SMS<0.01&^g=NG/ML&^D=Range(NG/ML)'), '5', 'can call $obj->pchart()');

$PCHART[-1] = '9620233^TROPONIN^TROPONIN I^SMS|ABCDEFGHIJKLMNOPQRSTUVWXYZ ABCDEFGHIJKLMNOPQRSTUVWXYZ ABCDEFGHIJKLMNOPQRSTUVWXYZ ABCDEFGHIJKLMNOPQRSTUVWXYZ ABCDEFGHIJKLMNOPQRSTUVWXYZ|<0.01|NG/ML|<   0.05||||F|LAB||200606100255|MLBEDO^Ogunkanmi,Ekundayo|MLBEDO^Ogunkanmi,Ekundayo|';
IBEX::Results::pchart( $IBEX, @PCHART );
is(check_chart($IBEX, $IBEX::AUTH::USER_SITE, '^G2^=&^g=Measurement&^g=Result&^g=Units&^g=Range&^G=&^g=<0.05&^D^=<0.05&^G=&^g=9620233^TROPONIN^TROPONINI^SMS&^g=ABCDEFGHIJKLMNOPQR&^g=<0.01&^D=<LF>9620233^TROPONIN^TROPONINI^SMSABCDEFGHIJKLMNOPQR<0.01&^G=&^g=&^g=STUVWXYZ&^g=&^D=<LF>STUVWXYZ&^G=&^g=&^g=ABCDEFGHIJKLMNOPQR&^g=&^D=<LF>ABCDEFGHIJKLMNOPQR&^G=&^g=&^g=STUVWXYZ&^g=&^D=<LF>STUVWXYZ&^G=&^g=&^g=ABCDEFGHIJKLMNOPQR&^g=&^D=<LF>ABCDEFGHIJKLMNOPQR&^G=&^g=&^g=STUVWXYZ&^g=&^D=<LF>STUVWXYZ&^G=&^g=&^g=ABCDEFGHIJKLMNOPQR&^g=&^D=<LF>ABCDEFGHIJKLMNOPQR&^G=&^g=&^g=STUVWXYZ&^g=&^D=<LF>STUVWXYZ&^G=&^g=&^g=ABCDEFGHIJKLMNOPQR&^g=&^D=<LF>ABCDEFGHIJKLMNOPQR&^G=&^g=&^g=STUVWXYZ&^g=&^D=<LF>STUVWXYZ&^g=NG/ML&^D=Range(NG/ML)'), '5', 'can call $obj->pchart()');

$PCHART[-1] = '9620233^TROPONIN^TROPONIN I^SMS|ABCDEFGHI|<0.01|NG/ML|<   0.05||||F|LAB||200606100255|MLBEDO^Ogunkanmi,Ekundayo|MLBEDO^Ogunkanmi,Ekundayo|';
IBEX::Results::pchart( $IBEX, @PCHART );
is(check_chart($IBEX, $IBEX::AUTH::USER_SITE, '^G2^=&^g=Measurement&^g=Result&^g=Units&^g=Range&^G=&^g=<0.05&^D^=<0.05&^G=&^g=9620233^TROPONIN^TROPONINI^SMS&^g=ABCDEFGHI&^g=<0.01&^D=<LF>9620233^TROPONIN^TROPONINI^SMSABCDEFGHI<0.01&^g=NG/ML&^D=Range(NG/ML)'), '5', 'can call $obj->pchart()');

# Now some comment processing checks
# No comment, not lab type
$PCHART[-1] = 'TROPONIN|A|<0.01|NG/ML|< 0.05|||||||200606100255|MLBEDO|MLBEDO|';
IBEX::Results::pchart( $IBEX, @PCHART );
is(check_chart($IBEX, $IBEX::AUTH::USER_SITE, '^D^=<0.05&^D=<LF>TROPONINA<0.01&^D=Range(NG/ML)'), '5', 'can call $obj->pchart()');

# No comment, lab type
$PCHART[-1] = 'TROPONIN|A|<0.01|NG/ML|< 0.05|||||LAB||200606100255|MLBEDO|MLBEDO|';
IBEX::Results::pchart( $IBEX, @PCHART );
is(check_chart($IBEX, $IBEX::AUTH::USER_SITE, '^G2^=&^g=Measurement&^g=Result&^g=Units&^g=Range&^G=&^g=<0.05&^D^=<0.05&^G=&^g=TROPONIN&^g=A&^g=<0.01&^D=<LF>TROPONINA<0.01&^g=NG/ML&^D=Range(NG/ML)'), '5', 'can call $obj->pchart()');

# Short comment, lab type
$PCHART[-1] = 'TROPONIN|A|<0.01|NG/ML|< 0.05||||A|LAB||200606100255|MLBEDO|MLBEDO|';
IBEX::Results::pchart( $IBEX, @PCHART );
is(check_chart($IBEX, $IBEX::AUTH::USER_SITE, '^G2^=&^g=Measurement&^g=Result&^g=Units&^g=Range&^G=&^g=<0.05&^D^=<0.05&^G=&^g=TROPONIN&^g=A&^g=<0.01&^D=<LF>TROPONINA<0.01&^g=NG/ML&^D=Range(NG/ML)&^G=&^g=A&^D=A'), '5', 'can call $obj->pchart()');

# Long comment, lab type
$PCHART[-1] = 'TROPONIN|A|<0.01|NG/ML|< 0.05||||ABCDEFGHIJKLMNOPQRSTUVWXYZ ABCDEFGHIJKLMNOPQRSTUVWXYZ ABCDEFGHIJKLMNOPQRSTUVWXYZ ABCDEFGHIJKLMNOPQRSTUVWXYZ ABCDEFGHIJKLMNOPQRSTUVWXYZ|LAB||200606100255|MLBEDO|MLBEDO|';
IBEX::Results::pchart( $IBEX, @PCHART );
is(check_chart($IBEX, $IBEX::AUTH::USER_SITE, '^G2^=&^g=Measurement&^g=Result&^g=Units&^g=Range&^G=&^g=<0.05&^D^=<0.05&^G=&^g=TROPONIN&^g=A&^g=<0.01&^D=<LF>TROPONINA<0.01&^g=NG/ML&^D=Range(NG/ML)&^G=&^g=ABCDEFGHIJKLMNOPQRSTUVWXYZABCDEFGHIJKLMNOPQRSTUVWXYZ&^D=ABCDEFGHIJKLMNOPQRSTUVWXYZABCDEFGHIJKLMNOPQRSTUVWXYZ&^G=&^g=ABCDEFGHIJKLMNOPQRSTUVWXYZABCDEFGHIJKLMNOPQRSTUVWXYZ&^D=ABCDEFGHIJKLMNOPQRSTUVWXYZABCDEFGHIJKLMNOPQRSTUVWXYZ&^G=&^g=ABCDEFGHIJKLMNOPQRSTUVWXYZ&^D=ABCDEFGHIJKLMNOPQRSTUVWXYZ&^M=1-'), '5', 'can call $obj->pchart()');

# Medium comment, <LF>-delimited
$PCHART[-1] = 'TROPONIN|A|<0.01|NG/ML|< 0.05||||ABCDEFGHIJKLMNO<BR>PQRSTUVWXYZ<BR>AB|LAB||200606100255|MLBEDO|MLBEDO|';
IBEX::Results::pchart( $IBEX, @PCHART );
is(check_chart($IBEX, $IBEX::AUTH::USER_SITE, '^G2^=&^g=Measurement&^g=Result&^g=Units&^g=Range&^G=&^g=<0.05&^D^=<0.05&^G=&^g=TROPONIN&^g=A&^g=<0.01&^D=<LF>TROPONINA<0.01&^g=NG/ML&^D=Range(NG/ML)&^G=&^g=ABCDEFGHIJKLMNO&^D=ABCDEFGHIJKLMNO&^G=&^g=PQRSTUVWXYZ&^D=PQRSTUVWXYZ&^G=&^g=AB&^D=AB&^M=1-'), '5', 'can call $obj->pchart()');

# Change some config flags, rewrite config file, and test again
open $f, '>', $config;
foreach(@config_lines) {
  s/value="N"/value="Y"/ if (/"PRINTSTATUS"/);
  print $f $_;
}
close($f);

# Normal lab
$PCHART[-1] = 'TROPONIN|A|<0.01|NG/ML|< 0.05||||A|LAB||200606100255|MLBEDO|MLBEDO|';
IBEX::Results::pchart( $IBEX, @PCHART );
is(check_chart($IBEX, $IBEX::AUTH::USER_SITE, '^G2^=&^g=Measurement&^g=Result&^g=Units&^g=Range&^g=S&^G=&^g=<0.05&^D^=<0.05&^G=&^g=TROPONIN&^g=A&^g=<0.01&^D=<LF>TROPONINA<0.01&^g=NG/ML&^D=Range(NG/ML)&^g=MLBEDO&^D=Status(MLBEDO)&^G=&^g=A&^D=A&^M=1-'), '5', 'can call $obj->pchart()');

open $f, '>', $config;
foreach(@config_lines) {
  s/value="1"/value="0"/ if (/"print table format"/);
  print $f $_;
}
close($f);

# Normal lab
$PCHART[-1] = 'TROPONIN|A|<0.01|NG/ML|< 0.05||||A|LAB||200606100255|MLBEDO|MLBEDO|';
IBEX::Results::pchart( $IBEX, @PCHART );
is(check_chart($IBEX, $IBEX::AUTH::USER_SITE, '^D^=<0.05&^D=<LF>TROPONINA<0.01&^D=Range(NG/ML)&^D=Status(MLBEDO)&^D=A&^M=1-'), '5', 'can call $obj->pchart()');

# Abnormal lab
$PCHART[-1] = 'TROPONIN|A|<0.01|NG/ML|< 0.05||U||A|LAB||200606100255|MLBEDO|MLBEDO|';
IBEX::Results::pchart( $IBEX, @PCHART );
is(check_chart($IBEX, $IBEX::AUTH::USER_SITE, '^D^=<0.05&^D=<LF>*TROPONINA<0.01&^D=Range(NG/ML)&^D=Status(MLBEDO)&^D=A&^M=1-'), '5', 'can call $obj->pchart()');

push(@PCHART,
  'TROPONIN2|A|<0.01|NG/ML|< 0.05||U||A|LAB||200606100256|MLBEDO|MLBEDO|'
);
IBEX::Results::pchart( $IBEX, @PCHART );
is(check_chart($IBEX, $IBEX::AUTH::USER_SITE, '^D^=<0.05&^D=<LF>*TROPONIN2A<0.01&^D=Range(NG/ML)&^D=Status(MLBEDO)&^D=A&^M=1-'), '6', 'can call $obj->pchart()');

# Change max length
open $f, '>', $config;
foreach(@config_lines) {
  s/max_size="20"/max_size="60"/ if (/"tests\^result"/);
  print $f $_;
}
close($f);
$PCHART[-1] = 'TROPONIN|A|<0.01|NG/ML|< 0.05||||ABCDEFGHIJKLMNOPQRSTUVWXYZ ABCDEFGHIJKLMNOPQRSTUVWXYZ ABCDEFGHIJKLMNOPQRSTUVWXYZ ABCDEFGHIJKLMNOPQRSTUVWXYZ ABCDEFGHIJKLMNOPQRSTUVWXYZ|LAB||200606100255|MLBEDO|MLBEDO|';
IBEX::Results::pchart( $IBEX, @PCHART );
is(check_chart($IBEX, $IBEX::AUTH::USER_SITE, '^D^=<0.05&^D=<LF>*TROPONINA<0.01&^D=Range(NG/ML)&^D=Status(MLBEDO)&^D=A&^M=1-&^D=<LF>TROPONINA<0.01&^D=Range(NG/ML)&^D=Status(MLBEDO)&^D=ABCDEFGHIJKLMNOPQRSTUVWXYZABCDEFGHIJKLMNOPQRSTUVWXYZABCDEFGHIJKLMNOPQRSTUVWXYZABCDEFGHIJKLMNOPQRSTUVWXYZABCDEFGHIJKLMNOPQRSTUVWXYZ&^M=1-'), '5', 'can call $obj->pchart()');

# Restore original configresults.xml file
unlink($config);
move($config.'.bak', $config);

my $return_val = IBEX::Results::results_file('123');
is($return_val, "${link_ord}255-123.txt", "Expected result from IBEX::Results->results_file('123');" );

$return_val = IBEX::Results::results_file('123456');
is($return_val, "${link_ord}255123456.txt", "Expected result from IBEX::Results->results_file('123456');" );

$return_val = IBEX::Results::results_file();
ok( !$return_val, 'can\'t call IBEX::Results->results_file() without params');

my @wrap_tests = (
  ['', ''],
  ['a', 'a'],
  ['alskjdf;laskjdf;alsdkjf', 'alskjdf;~  laskjdf;~  alsdkjf'],
  ['klasfjdfh askljfhaslkjd', 'klasfjdfh~  askljfha~  slkjd'],
);

foreach(@wrap_tests) {
  is(IBEX::Results::_wrap($_->[0], 10), $_->[1], '_wrap returned expected result');
}

################################################################################
##
##  Subname: check_chart
##
##  Parameter(s): $ibex - ibex number
##
##  Return(s): number of results entries found - found results entry
##             0 - couldn't find results entry
##
##  Description: parses the patients chart and looks for the 3 entries for the
##               results and then restores the chart for the next time script
##               is run.
##
################################################################################
sub check_chart {
  my ($ibex, $site, $check_line) = @_;
  
  my $EMR = IBEX::EMR->new($site, $ibex);
  unless($EMR) {
    diag("Could not get EMR object for site $site, ibex $ibex");
    return;
  }
  my @lines = @{$EMR->get_emr_lines('14')};
  my $found_entries = scalar(@lines);
  my $last_line = $lines[-1];
  
  if (defined $check_line && $check_line =~ /\S/) {
    $check_line = IBEX::Escape::chart_unescape($check_line);
    $check_line =~ tr/ //d;
    my $chart_line = IBEX::Escape::chart_unescape(IBEX::EMR::change_to_emr_line($last_line));
    $chart_line =~ tr/ //d;
    like($chart_line, qr/\Q$check_line/, 'Line written to chart appears correct');
  }
  
  # Restore original chart files
  foreach my $site (keys %charts) {
    foreach my $ibex (keys %{$charts{$site}}) {
      open my $f, '>', $EMR->{'emr_file'};
      close $f;
      my $EMR = IBEX::EMR->new($site, $ibex, {'for_writing' => 1});
      $EMR->write_lines(@{$charts{$site}->{$ibex}});
    }
  }
  
  return $found_entries;
}

sub store_chart {
  my ($ibex, $site) = @_;
  
  my $EMR = IBEX::EMR->new($site, $ibex);
  return unless $EMR;
  
  unless(exists $charts{$site}->{$ibex}) {
    $charts{$site}->{$ibex} = $EMR->get_emr_lines();
  }
}

__DATA__
<results_config>
  <default name="HL7_settings">
    <HL7_entry name="account number" column_name="" column_order="" field="18" max_size="14" repeat_code="" repeat_special="" replace="" segment="PID" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="message type" column_name="" column_order="" field="8" max_size="3" repeat_code="" repeat_special="" replace="" segment="MSH" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="name" column_name="" column_order="" field="4" max_size="80" repeat_code="" repeat_special="" replace="" segment="OBR" subfield="1">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="observation date" column_name="" column_order="" field="7" max_size="12" repeat_code="" repeat_special="date" replace="" segment="OBR" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="order number" column_name="" column_order="" field="2" max_size="20" repeat_code="" repeat_special="" replace="" segment="OBR" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="order number 1" column_name="" column_order="" field="4" max_size="20" repeat_code="" repeat_special="" replace="" segment="OBR" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="ordering provider fname" column_name="" column_order="" field="16" max_size="20" repeat_code="" repeat_special="" replace="" segment="OBR" subfield="1">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="ordering provider lname" column_name="" column_order="" field="16" max_size="20" repeat_code="" repeat_special="" replace="" segment="OBR" subfield="2">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="source" column_name="" column_order="" field="2" max_size="20" repeat_code="" repeat_special="" replace="" segment="MSH" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="specimen date" column_name="" column_order="" field="14" max_size="12" repeat_code="" repeat_special="date" replace="" segment="OBR" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="status" column_name="" column_order="" field="1" max_size="20" repeat_code="" repeat_special="" replace="" segment="ORC" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="status description" column_name="" column_order="" field="25" max_size="20" repeat_code="" repeat_special="" replace="" segment="OBR" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="tests^comment" column_name="" column_order="" field="3" max_size="200" repeat_code="A" repeat_special="" replace="" segment="NTE" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="tests^date" column_name="Date" column_order="5" field="14" max_size="12" repeat_code="R" repeat_special="date" replace="observation date" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="tests^flag" column_name="" column_order="" field="8" max_size="20" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
    </HL7_entry>
    <HL7_entry name="tests^link" column_name="" column_order="" field="2" linkref="OBX-5.0" max_size="200" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="tests^name" column_name="Measurement" column_order="1" field="3" max_size="80" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="1">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="tests^range" column_name="Range" column_order="4" field="7" max_size="20" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
    </HL7_entry>
    <HL7_entry name="tests^result" column_name="Result" column_order="2" field="5" max_size="20" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
    </HL7_entry>
    <HL7_entry name="tests^status" column_name="S" column_order="6" field="11" max_size="2" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
    </HL7_entry>
    <HL7_entry name="tests^text" column_name="" column_order="" field="5" max_size="200" repeat_code="A" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="tests^units" column_name="Units" column_order="3" field="6" max_size="20" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
    </HL7_entry>
  </default>
  <default name="global_settings">
    <entry name="ENTER ON CHART" desc="display Enter button to write results to chart (Y/N)" value="Y" />
    <entry name="ENTERRAD" desc="switch to enter rad results into chart or not (Y/N)" value="Y" />
    <entry name="OMITPRELIMINARY" desc="omit preliminary results (Y/N)" value="N" />
    <entry name="PRINTSTATUS" desc="switch to enter test status into chart or not (Y/N)" value="N" />
    <entry name="RESULT_DIAGNOSIS" desc="display result diagnosis (Y/N)" value="Y" />
    <entry name="abnormalarrow" desc="switch to display the abnormal flag arrows or not (Y/N)" value="Y" />
    <entry name="abnormalchart" desc="switch to print the abnormal codes on the chart or not (Y/N)" value="N" />
    <entry name="abnormalflag" desc="switch to display the abnormal flag with results or not (Y/N)" value="N" />
    <entry name="abnormalonly" desc="switch to display option for the critical only or not (Y/N)" value="Y" />
    <entry name="date labels" desc="labels for OBR result dates">
      <entry_key name="observation" value="Observe DT: " />
      <entry_key name="specimen" value="Collection DT: " />
    </entry>
    <entry name="default test name" desc="Default test name(department1&amp;test name1^department2&amp;test name2...)">
      <entry_key name="" value="Other Result" />
      <entry_key name="LAB" value="Lab Result" />
      <entry_key name="RAD" value="Radiology Result" />
    </entry>
    <entry name="dept names" desc="Department descriptions for different results (chart description&amp;dept value)">
      <entry_key name="LAB" value="LABORATORY" />
      <entry_key name="MIC" value="MICROBIOLOGY" />
      <entry_key name="RAD" value="RADIOLOGY" />
    </entry>
    <entry name="flags" desc="abnormal flag values and descriptions (value1&amp;desc1^value2&amp;desc2...)">
      <entry_key name="A" value="ABNORMAL" />
      <entry_key name="H" value="HIGH" />
      <entry_key name="HH" value="HIGH CRITICAL" />
      <entry_key name="L" value="LOW" />
      <entry_key name="LL" value="LOW CRITICAL" />
    </entry>
    <entry name="graph match" desc="Fields we use to match result values for graphing (result/test - field_name1:field_name2)">
      <entry_key name="result" value="name" />
      <entry_key name="test" value="name" />
    </entry>
    <entry name="highlight entire row" desc="tests that have flags will get their entire row highlighted (1 or 0)" value="1" />
    <entry name="lab sources" desc="Department flags for different results (display type&amp;dept value)">
      <entry_key name="LAB" value="LAB" />
      <entry_key name="MIC" value="RAD" />
      <entry_key name="RAD" value="RAD" />
    </entry>
    <entry name="less_prominent_columns" desc="named columns will appear less prominent in results screen">
      <entry_key name="Date" />
      <entry_key name="Diagnosis" />
      <entry_key name="S" />
    </entry>
    <entry name="message types" desc="HL7 message type values for statuses and results">
      <entry_key name="ORM" value="status" />
      <entry_key name="ORU" value="result" />
      <entry_key name="OSU" value="status" />
    </entry>
    <entry name="overwrite" desc="enable switch from most current to all results/display all results always (1 or 0)" value="1" />
    <entry name="preserve comment format" desc="preserve comment format or not (1 or 0) " value="1" />
    <entry name="preserve fixed format" desc="preserve fixed format or not (1 or 0)" value="0" />
    <entry name="preserve result format" desc="preserve result format or not (1 or 0)" value="1" />
    <entry name="print table format" desc="print lab results in table format or not (1 or 0) " value="1" />
    <entry name="status_color" desc="status update flag values and display styles (value1&amp;color1^value2&amp;color2...)">
      <entry_key name="CA" value="#FFFF80" />
      <entry_key name="NW" value="#FF0000" />
      <entry_key name="OC" value="#0080FF" />
      <entry_key name="RC" value="#757575" />
      <entry_key name="SC" value="#FF80FF" />
    </entry>
    <entry name="status_flags" desc="status update flag values and descriptions (value1&amp;desc1^value2&amp;desc2...)">
      <entry_key name="CA" value="Cancel Order" />
      <entry_key name="NW" value="New Order" />
      <entry_key name="OC" value="Completed Order" />
      <entry_key name="RC" value="Receive Order" />
      <entry_key name="SC" value="Status Change" />
    </entry>
    <entry name="status_style_class" desc="status update flag values and display styles (value1&amp;color1^value2&amp;color2...)">
      <entry_key name="CA" value="background-color: #FFFF80;" />
      <entry_key name="NW" value="background-color: #FF0000;" />
      <entry_key name="OC" value="background-color: #0080FF;" />
      <entry_key name="RC" value="background-color: #757575;" />
      <entry_key name="SC" value="background-color: #FF80FF;" />
    </entry>
  </default>
  <site name="HL7_settings">
    <HL7_entry name="account number" column_name="" column_order="" field="18" max_size="14" repeat_code="" repeat_special="" replace="" segment="PID" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="message type" column_name="" column_order="" field="8" max_size="3" repeat_code="" repeat_special="" replace="" segment="MSH" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="name" column_name="" column_order="" field="4" max_size="80" repeat_code="" repeat_special="" replace="" segment="OBR" subfield="1">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="observation date" column_name="" column_order="" field="7" max_size="12" repeat_code="" repeat_special="date" replace="" segment="OBR" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="order number" column_name="" column_order="" field="2" max_size="20" repeat_code="" repeat_special="" replace="" segment="OBR" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="order number 1">
    </HL7_entry>
    <HL7_entry name="ordering provider fname" column_name="" column_order="" field="16" max_size="20" repeat_code="" repeat_special="" replace="" segment="OBR" subfield="1">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="ordering provider lname" column_name="" column_order="" field="16" max_size="20" repeat_code="" repeat_special="" replace="" segment="OBR" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="source" column_name="" column_order="" field="2" max_size="20" repeat_code="" repeat_special="" replace="" segment="MSH" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="specimen date" column_name="" column_order="" field="14" max_size="12" repeat_code="" repeat_special="date" replace="" segment="OBR" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="status" column_name="" column_order="" field="1" max_size="20" repeat_code="" repeat_special="" replace="" segment="ORC" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="status description">
    </HL7_entry>
    <HL7_entry name="tests^comment" column_name="" column_order="" field="3" max_size="200" repeat_code="A" repeat_special="" replace="" segment="NTE" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="tests^date" column_name="Date" column_order="5" field="14" max_size="12" repeat_code="R" repeat_special="date" replace="observation date" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="tests^flag" column_name="" column_order="" field="8" max_size="20" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
    </HL7_entry>
    <HL7_entry name="tests^link" column_name="" column_order="" field="2" linkref="OBX-5.0" max_size="200" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="tests^name" column_name="Measurement" column_order="1" field="3" max_size="80" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="1">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="tests^range" column_name="Range" column_order="4" field="7" max_size="20" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
    </HL7_entry>
    <HL7_entry name="tests^result" column_name="Result" column_order="2" field="5" max_size="20" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
    </HL7_entry>
    <HL7_entry name="tests^status" column_name="S" column_order="6" field="11" max_size="2" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
    </HL7_entry>
    <HL7_entry name="tests^text" column_name="" column_order="" field="5" max_size="200" repeat_code="A" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="tests^units" column_name="Units" column_order="3" field="6" max_size="20" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
    </HL7_entry>
  </site>
  <site name="global_settings">
    <entry name="ENTERRAD" desc="to enter rad results (Y/N)" value="Y" />
    <entry name="OMITPRELIMINARY" desc="omit prelim results (Y/N)" value="N" />
    <entry name="PRINTSTATUS" desc="switch to enter test status into chart or not (Y/N)" value="N" />
    <entry name="RESULT_DIAGNOSIS" desc="display result diagnosis (Y/N)" value="Y" />
    <entry name="abnormalarrow" desc="switch to display the abnormal flag arrows or not (Y/N)" value="Y" />
    <entry name="abnormalchart" desc="switch to print the abnormal codes on the chart or not (Y/N)" value="N" />
    <entry name="abnormalflag" desc="switch to display the abnormal flag with results or not (Y/N)" value="N" />
    <entry name="abnormalonly" desc="switch to display option for the critical only or not (Y/N)" value="Y" />
    <entry name="date labels" desc="labels for OBR result dates">
      <entry_key name="observation" value="Observe DT: " />
      <entry_key name="specimen" value="Collection DT: " />
    </entry>
    <entry name="default test name" desc="Default test name(department1&amp;test name1^department2&amp;test name2...)">
      <entry_key name="" value="Other Result" />
      <entry_key name="LAB" value="Lab Result" />
      <entry_key name="RAD" value="Radiology Result" />
    </entry>
    <entry name="dept names" desc="Department descriptions for different results (chart description&amp;dept value)">
      <entry_key name="LAB" value="LABORATORY" />
      <entry_key name="MIC" value="MICROBIOLOGY" />
      <entry_key name="RAD" value="RADIOLOGY" />
    </entry>
    <entry name="flags" desc="abnormal flag values and descriptions (value1&amp;desc1^value2&amp;desc2...)">
      <entry_key name="A" value="ABNORMAL" />
      <entry_key name="H" value="HIGH" />
      <entry_key name="HH" value="HIGH CRITICAL" />
      <entry_key name="L" value="LOW" />
      <entry_key name="LL" value="LOW CRITICAL" />
    </entry>
    <entry name="graph match" desc="Fields we use to match result values for graphing (result/test - field_name1:field_name2)">
      <entry_key name="result" value="name" />
      <entry_key name="test" value="name" />
    </entry>
    <entry name="lab sources" desc="Department flags for different results (display type&amp;dept value)">
      <entry_key name="LAB" value="LAB" />
      <entry_key name="MIC" value="RAD" />
      <entry_key name="RAD" value="RAD" />
    </entry>
    <entry name="message types" desc="HL7 message type values for statuses and results">
      <entry_key name="ORM" value="status" />
      <entry_key name="ORU" value="result" />
      <entry_key name="OSU" value="status" />
    </entry>
    <entry name="overwrite" desc="option to overwrite old results or not (1 or 0)" value="1" />
    <entry name="preserve comment format" desc="preserve comment format or not (1 or 0) " value="1" />
    <entry name="preserve fixed format" desc="preserve fixed format or not (1 or 0)" value="0" />
    <entry name="preserve result format" desc="preserve result format or not (1 or 0)" value="1" />
    <entry name="print table format" desc="print lab results in table format or not (1 or 0) " value="1" />
    <entry name="status_color" desc="status update flag values and display colors (value1&amp;color1^value2&amp;color2...)">
      <entry_key name="CA" value="#FFFF80" />
      <entry_key name="NW" value="#FF0000" />
      <entry_key name="OC" value="#0080FF" />
      <entry_key name="RC" value="#757575" />
      <entry_key name="SC" value="#FF80FF" />
    </entry>
    <entry name="status_flags" desc="status update flag values and descriptions (value1&amp;desc1^value2&amp;desc2...)">
      <entry_key name="CA" value="Cancel Order" />
      <entry_key name="NW" value="New Order" />
      <entry_key name="OC" value="Completed Order" />
      <entry_key name="RC" value="Receive Order" />
      <entry_key name="SC" value="Started Order" />
    </entry>
  </site>
</results_config>