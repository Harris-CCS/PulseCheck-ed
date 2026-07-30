use strict;
use warnings;

use Test::More 'no_plan';
use_ok('TestMethods');
use_ok('IBEX::DB');
use_ok('IBEX::Drs');
use_ok('IBEX::EMR');
use_ok('IBEX::EMR::Print');
use_ok('IBEX::EMR::XML');
use_ok('IBEX::EMR::Print::Font_constants');
use_ok('IBEX::Utils');

my $ibex = 20101130133027; # Hard-coded so we can know the line exists

my $db = IBEX::DB->allocate();
my $site = 1;
my $user = get_test_user($site);
my $pat = get_test_patient({'ibex' => $ibex, 'site' => $site});

my $EMR = IBEX::EMR->new($site, $ibex, {'for_writing' => 1});
my $chart = $EMR->{'emr_file'};
my $chart_dir = $chart;
$chart_dir =~ s/\d{14}.+$//;
IBEX::Utils::create_directory($chart_dir);
open my $chart_fh, '>', $chart;
while(<DATA>) {
  print $chart_fh $_;
}
close $chart_fh;

my $drs = IBEX::Drs->new($user);
my $print_chart;
unless ($print_chart = IBEX::EMR::Print->new($db, $site, {%{$drs}}), 'created IBEX::EMR::Print object') {
  diag(IBEX::EMR::get_last_error());
}
$print_chart->load_pat($ibex);

my $xml_chart;
unless(ok($xml_chart = IBEX::EMR::XML->new($user, $site, $db), 'create IBEX::EMR::XML object')) {
  diag(IBEX::EMR::get_last_error() . " for $user, $site, $db");
  exit; 
}
$xml_chart->add_to_patient_list($ibex);

my $temp_dir = get_root() . '\\temp\\';

my $test_xml_file = $temp_dir . 'testing_xml_before_printing.xml';
open my $xml_file, '>', $test_xml_file;
my $output = '';
$xml_chart->output(\$output);
ok($output, 'XML has content');
ok((print $xml_file $output), 'wrote XML file');
close $xml_file;

my $test_file = $temp_dir . 'testing_printing_after_xml.ps';
open my $file, '>', $test_file;
ok($print_chart->send_chart({'format_type' => 'P', 
                            'sequence' => 'pseq', 
                            'title' => 'testing', 
                            'interface' => 1,
                            'postscript' => 1,
                            'margins' => '0101010100000000',
                            'file_handle' => $file,
                            'output_type' => 'P',
                            'settings' => IBEX::EMR::Print::PRINT_VIEW_SETTINGS()->{'i'},
                           }),
   'Was able to create printed chart');
close $file;

ok((open $file, '<', $test_file), "opened $test_file for reading");
my $found_entry;
while (<$file>) {
  if (/TouchPoint_XML_regular_print/) {
    $found_entry = 1;
    last;
  }  
}
close $file;
ok($found_entry, 'Found the expected entry');

ok((unlink $test_file), "deleted $test_file");
ok((unlink $test_xml_file), "delete $test_xml_file");

__DATA__
20101130133026:840:|1|TRIAGE|COMPLAINT|^s^TRIAGEHEADER0=Infected Toe
20101130133026:840:|1|TRIAGE|PROVIDERS|^sATTENDING PHYSICIAN:=Greg Augustine Md
20101130133026:840:|1|TRIAGE|ADMISSION|^sURGENCY:^TRIAGEHEADER6=Fast Track&^sTRANSPORT:^TRIAGEHEADER5=Walked&^sDEPT:^TRIAGEHEADER10=Emergency&^sBED:^TRIAGEHEADER11=ADMIT
20101130133026:840:|1|TRIAGE|PATIENT|^sNAME:=Valencourt, Vicky&^sAGE:^TRIAGEHEADER1=25&^sGENDER:^TRIAGEHEADER2=female&^sDOB:=Wednesday September 18, 1985 Central Daylight Time&^sTIME OF GREET:=&^sTIME OF CALL IN:=&^sMEDICAL RECORD NUMBER:=78931973&^sACCOUNT NUMBER:=65441231
20101130133026:840:::I|1|TRIAGE|PATIENT|^sIBEX NUMBER:=20101130133027
20101130133026:840|10|FLOWSHEET|VITAL SIGNS|BP^PULSE^RESP^TEMP^PAIN^O2 SAT^TIME
20101130133026:840::::4bc3::::::1:20101130132934|11|FLOWSHEET||120/80^64^16^98.6^1^100^30/11/2010 13:29
20101130133026:840::::4bc3::::::1:20101130132934|11|FLOWSHEET ATTRIBUTES||(Sitting down)^(Standing)^(Bad breath)^(Rectal)^(low)^on test
20101130133026:840::::4bc3::::::1:20101130132934|1|TRIAGE|VITAL SIGNS|^sBP^TRIAGEHEADER12=120/80&^s^TRIAGEHEADER19=(Sitting down)&^sPulse^TRIAGEHEADER13=64&^s^TRIAGEHEADER20=(Standing)&^sResp^TRIAGEHEADER14=16&^s^TRIAGEHEADER21=(Bad breath)&^sTemp^TRIAGEHEADER15=98.6&^s^TRIAGEHEADER22=(Rectal)&^sPain^TRIAGEHEADER16=1&^s^TRIAGEHEADER23=(low)&^sO2 Sat^TRIAGEHEADER17=100&^s^TRIAGEHEADER17=on test&^sTime^TRIAGEHEADER18=30/11/2010 13:29
20101130134937:840|5|ADMIN|CHART VIEW|
20101130135848:1607|5|ADMIN|CHART VIEW|
20101130135907:840|-1|||3
20101130133026:840:|1|TRIAGE|PATIENT|^sNAME:=Valencourt, Vicky&^sAGE:^TRIAGEHEADER1=25&^sGENDER:^TRIAGEHEADER2=female&^sDOB:=Wednesday September 18, 1985 Central Daylight Time&^sMEDICAL RECORD NUMBER:=78931973
20101130135907:840|1|TRIAGE|PATIENT|^sACCOUNT NUMBER:=a35565185
20101130135907:840|9|ADMIN|PATIENT DATA CHANGE|^s=Account number: a35565185
20101130135908:840|5|ADMIN|CHART VIEW|
20101130135924:0|-1|||11
20101130133026:840:|1|TRIAGE|PATIENT|^sNAME:=Valencourt, Vicky&^sAGE:^TRIAGEHEADER1=25&^sGENDER:^TRIAGEHEADER2=female&^sDOB:=Wednesday September 18, 1985 Central Daylight Time
20101130135924:0|1|TRIAGE|PATIENT|^sMEDICAL RECORD NUMBER:=m35565185
20101130135924:0|9|ADMIN|PATIENT DATA CHANGE|^s=A04 1 by Interface&^s=Medical record number: m35565185&^s=Zip Code: 12345&^s=Language: (none)&^s=Person ID: 1000&^s=Phone: 847-720-8411&^s=Race: (none)
20101130135931:840|5|ADMIN|CHART VIEW|
20101130135944:840|5|ADMIN|CHART VIEW|
20101130140419:840|9|ADMIN|PATIENT DATA CHANGE|^s=Language: (none)&^s=Race: (none)
20101130140420:840|5|ADMIN|CHART VIEW|
20101130140719:1:::::::::::20101130140719|1|TRIAGE|BUG 1-19677471|^c=added by ibex4h_1-19677471.t test<LT>LF>I, ibex4h_1-19677471, am testing that inactive chart entries do not cross the text interface
20101130140721:0|7|ADMIN|CHART PRINT|^s=Chart sent by text interface
20101130140721:0|-1|||22
20101130140722:0|7|ADMIN|CHART PRINT|^s=Chart sent by text interface
20101130141104:1|5|ADMIN|CHART VIEW|^C=XML view
20101130150219:840|5|ADMIN|CHART VIEW|
20101130154048:1607|5|ADMIN|CHART VIEW|
20101130154112:1607|9|ADMIN|PATIENT DATA CHANGE|^s=KG Weight: 123.0
20101130154113:1607|5|ADMIN|CHART VIEW|
20101130155429:896:8642|210|MEDICATION SERVICE|Amoxicillin|^s=Order: Amoxicillin (Amoxicillin (As Trihydrate)) - <LT>B>Dose:<LT>/B> 175 milligram(s) : Oral<LF>Notes: Take with food<LF>Ordered by: Greg Augustine Md<LF>Entered by: Jennifer McGuire Tuesday November 30, 2010 Central Daylight Time 15:54 
20101130155429:896:8679|210|MEDICATION SERVICE|Calcium Carbonate|^s=Order: Calcium Carbonate - <LT>B>Dose:<LT>/B> 100 tablet(s) : Injection<LF>Single Dose Exceeded - Rationale: DRC service unavailable<LF>Ordered by: Greg Augustine Md<LF>Entered by: Jennifer McGuire Tuesday November 30, 2010 Central Daylight Time 15:54 
20101201041542:1:::::::::::20101201041542|1|TRIAGE|BUG 1-19677471|^c=added by ibex4h_1-19677471.t test<LT>LF>I, ibex4h_1-19677471, am testing that inactive chart entries do not cross the text interface
20101201041543:0|7|ADMIN|CHART PRINT|^s=Chart sent by text interface
20101201041544:0|-1|||32
20101201041545:0|7|ADMIN|CHART PRINT|^s=Chart sent by text interface
20101201041918:1|5|ADMIN|CHART VIEW|^C=XML view
20101201053704:1:::::::::::20101201053704|1|TRIAGE|BUG 1-19677471|^c=added by ibex4h_1-19677471.t test<LT>LF>I, ibex4h_1-19677471, am testing that inactive chart entries do not cross the text interface
20101201053705:0|7|ADMIN|CHART PRINT|^s=Chart sent by text interface
20101201053705:0|-1|||36
20101201053706:0|7|ADMIN|CHART PRINT|^s=Chart sent by text interface
20101202054035:1|5|ADMIN|CHART VIEW|^C=XML view
20101202090926:1256:158102|15|PRESCRIPTION|Darvocet A500|^s=Tablet : Napsylate 500 Mg-100 Mg : Oral : Quantity: *** 1 *** Unit: CAPPPS Route: Oral Schedule: once a day Dispense: *** 20 ***
20101202090926:1256:158102|15|PRESCRIPTION|NOTES|^s=No refills<LF>Not valid without Physician signature<LF>Allow generic&^m=<LF>Prescriber Medical License Number: <LF>Prescriber NPI: <LF>Attending Name: Augustine Md, Greg<LF>Attending NPI: 789
20101202091010:1256:157864|15|PRESCRIPTION|Darvocet A500|^s=Tablet : Napsylate 500 Mg-100 Mg : Oral : Quantity: *** 1 *** Unit: CAPPPS Route: Oral Schedule: once a day Dispense: *** 20 ***
20101202091010:1256:157864|15|PRESCRIPTION|NOTES|^s=No refills<LF>Not valid without Physician signature<LF>Allow generic&^m=<LF>Prescriber Medical License Number: <LF>Prescriber NPI: <LF>Attending Name: Augustine Md, Greg<LF>Attending NPI: 789
20101202121917:1|5|ADMIN|CHART VIEW|^C=XML view
20101202141118:1|5|ADMIN|CHART VIEW|^C=XML view
20101202145059:840:178094|15|PRESCRIPTION|Acetaminophen|^s=Liquid : 120 Mg/5 Ml : Oral : Quantity: *** 4 *** Unit: gram(s) Route: Oral Schedule: 1-3x/D Dispense: *** * ***<LF>Single Dose Exceeded - Rationale: DRC service unavailable
20101202145059:840:178094|15|PRESCRIPTION|NOTES|^s=No refills<LF>Not valid without Physician signature<LF>Allow generic&^m=<LF>Prescriber Medical License Number: 468456812<LF>Prescriber NPI: <LF>Attending Name: Augustine Md, Greg<LF>Attending NPI: 789
20101202145235:896:177729|210|MEDICATION SERVICE|Alinia|^s=Order: Alinia (Nitazoxanide) - <LT>B>Dose:<LT>/B> 1000 milligram(s) : Intralesional<LF>Repeat: 3<LF>Ordered by: Greg Augustine Md<LF>Entered by: Greg Augustine 48 14:52 
20101202152348:840|5|ADMIN|CHART VIEW|
20101203041906:1|5|ADMIN|CHART VIEW|^C=XML view
20101203054037:1|5|ADMIN|CHART VIEW|^C=XML view
20101203123331:1|5|ADMIN|CHART VIEW|^C=XML view
20101203131432:896:258245|210|MEDICATION SERVICE|Lamictal|^s=Order: Lamictal (Lamotrigine) - <LT>B>Dose:<LT>/B> * : <LF>Notes: Telephone order, Read back and verified<LF>Ordered by: Greg Augustine Md<LF>Entered by: Sarada Koneru Day 337 of 365 in 2010 13:14 
20101203131622:896:258355|210|MEDICATION SERVICE|Tracleer|^s=Order: Tracleer (Bosentan) - <LT>B>Dose:<LT>/B> * : <LF>Notes: individual notes, Telephone order, Verbal Order<LF>Ordered by: Greg Augustine Md<LF>Entered by: Sarada Koneru Day 337 of 365 in 2010 13:16 
20101203131802:896:258455|210|MEDICATION SERVICE|Acetaminophen|^s=Order: Acetaminophen - <LT>B>Dose:<LT>/B> 50 milligram(s) : PO<LF>Notes: test notes1<LF>common notes, Telephone order, Read back and verified<LF>Ordered by: Greg Augustine Md<LF>Entered by: Sarada Koneru Day 337 of 365 in 2010 13:18 
20101203141057:1|5|ADMIN|CHART VIEW|^C=XML view
20101208054026:1|5|ADMIN|CHART VIEW|^C=XML view
20101208074225:840|9|ADMIN|PATIENT DATA CHANGE|^s=Attending Doctor: Support, TIG&^s=Admitting Doctor: Support, TIG
20101208074230:840|5|ADMIN|CHART VIEW|
20101208074256:840|8|ADMIN|CHART FAX|^s=TIG Support 8477208509&
20101208074300:840|8|ADMIN|CHART FAX|^s=TIG Support 8477208509&
20101208075346:840|5|ADMIN|CHART VIEW|
20101208075531:840|9|ADMIN|PATIENT DATA CHANGE|^s=Attending Doctor: Dev, Picis
20101208075532:840|5|ADMIN|CHART VIEW|
20101208075845:840|8|ADMIN|CHART FAX|^s=Picis Dev 8477205199&
20101208075850:840|8|ADMIN|CHART FAX|^s=Picis Dev 8477205199&
20101208121842:1|5|ADMIN|CHART VIEW|^C=XML view
20101215054024:1|5|ADMIN|CHART VIEW|^C=XML view
20101215100504:840|223|ADMISSION REQUEST|ENTRY|^s=Disposition Type: Entered In Error<LF>&^s=Disposition: Accident<LF>&^s=Admitting Doctor: Support, TIG<LF>&^s=Attending Doctor: Dev, Picis<LF>&^s=Bed Type: General Medical<LF>&^s=Precautions: Seizure Precautions<LF>&^s=Mechanical Ventilator Needed?: No<LF>&^s=POA UTI: Not Applicable<LF>&^s=Admission Request text: This is the default value.<LF>&^s=Same as an OE mnemonic: December 15, '10<LF>&^s=sara pager: greg_augustine@picis.com
20101215100504:840|16|DISPOSITION|PATIENT|^s=Disposition Type: Entered In Error&^s=Disposition: Accident
20101215100520:840|223|ADMISSION REQUEST|UPDATE|^s=Admit Room: test
20101215100520:840|9|ADMIN|PATIENT DATA CHANGE|^s=Admit Room: test
20101215100532:840|223|ADMISSION REQUEST|UPDATE|^s=Admit Room: (none)
20101215100532:840|9|ADMIN|PATIENT DATA CHANGE|^s=Admit Room: (none)
20101216035656:1|5|ADMIN|CHART VIEW|^C=XML view
20101216054028:1|5|ADMIN|CHART VIEW|^C=XML view
20101216101141:840|5|ADMIN|CHART VIEW|
20101216103532:840|9|ADMIN|PATIENT DATA CHANGE|^s=  Primary Nurse changed from (none) to Ray Palmer R.N.
20101216103558:840|5|ADMIN|CHART VIEW|
20101216103652:840|5|ADMIN|CHART VIEW|
20101216115641:1|5|ADMIN|CHART VIEW|^C=XML view
20110104141051:1|5|ADMIN|CHART VIEW|^C=XML view
20110104145520:669|5|ADMIN|CHART VIEW|
20110106124126:1|5|ADMIN|CHART VIEW|^C=XML view
20110106141041:1|5|ADMIN|CHART VIEW|^C=XML view
20110106154900:840|5|ADMIN|CHART VIEW|
20110106154920:840|5|ADMIN|CHART VIEW|
20110106154924:840|5|ADMIN|CHART VIEW|^D=Results viewed
20110106154932:840|14|RESULTS|LABORATORY|^G2^=&^g=Measurement&^g=Result                    &^g=Units&^g=Range&^G=&^g=TROPONIN I Saturday June 10 02:19&^D^=TROPONIN I Saturday June 10 02:19&^G=&^g=TROPONIN&^g=<0.01 &^g=NG/ML&^D=<LF>TROPONIN <0.01  NG/ML&^g=<   0.05&^D= Range (<   0.05)&^M=1-105&^G=
20110106154932:840|14|RESULTS|RADIOLOGY|^D^=CT PELVIS WITHOUT CONTRAST Wednesday June 14 14:25&^D=<LF> <pre>RESULT STATUS: FINALIZED.   ORDERING DOCTOR: Matthew Brouchard, MD.<LF><LF>FINDINGS: 1. 6 mm calculus is seen in the proximal left ureter with mild obstructive uropathy. 2. 3 mm nonobstructing calculus is seen in the left kidney. 3. 7 mm gallbladder calculus is evident without evidence of cholecystitis<LF><LF>IMPRESSION:  The liver and spleen are within normal limits. No pancreatic pathology is observed. 7 mm calcified calculus is observed in the gallbladder. The kidneys are within normal limits in size. No renal masses are seen. 3 mm nonobstructing calculus is seen in the left kidney. There is nonspecific perinephric stranding noted bilaterally. 6 mm calculus is seen in the proximal left ureter with mild obstructive uropathy. The abdominal aorta is within normal limits in size. Atheromatous calcification is seen in the abdominal aorta.<LF>IMAGE</pre> &^M=1-99
20110106154932:840|14|RESULTS|LABORATORY|^G2^=&^g=Measurement&^g=Result                    &^g=Units&^g=Range&^G=&^g=PT/INR/PTT Monday October 31 23:38&^D^=PT/INR/PTT Monday October 31 23:38&^G1=&^g=Prothrombin Time&^g=29.4 H&^g=sec&^U=<LF>*Prothrombin Time 29.4 H sec&^g=9.9-11.6&^D= Range (9.9-11.6)&^M=1-89&^G1=&^g=PTT&^g=41 H&^g=sec&^U=<LF>*PTT 41 H sec&^g=24-35&^D= Range (24-35)&^M=1-90&^G=
20110106154932:840|14|RESULTS|RADIOLOGY|^D^=US-CAROTID DUPLEX Thursday August 05 13:25&^D=<LF>REPORT <pre>HISTORY:   Left facial numbness.<LF>FINDINGS:<LF>RIGHT:  No significant atherosclerotic plaque is evident.  The peak<LF>systolic velocities are within normal limits, measuring 68 cm/sec and<LF>92 cm/sec within the common carotid artery and internal carotid<LF>artery, respectively.<LF>LEFT:  No significant atherosclerotic plaque is evident.  The peak<LF>systolic velocities are within normal limits, measuring 76 cm/sec and<LF>97 cm/sec within the common carotid artery and the internal carotid<LF>artery, respectively.<LF>Antegrade flow is seen within the vertebral arteries.<LF>IMPRESSION:<LF>Unremarkable carotid duplex.  There is no evidence for hemodynamically<LF>significant stenosis.<LF>Interpreted by 1334 M.D.<LF>Status: P</pre> &^M=1-83
20110106154932:840|14|RESULTS|LABORATORY|^G2^=&^g=Measurement&^g=Result                    &^g=Units&^g=Range&^G=&^g=ALLEGRA PANEL 10 Tuesday March 14 14:21&^D^=ALLEGRA PANEL 10 Tuesday March 14 14:21&^G=&^g=WBC&^g=10.1 &^g=K/UL&^D=<LF>WBC 10.1  K/UL&^g=4.5-11.0&^D= Range (4.5-11.0)&^M=1-43&^G=&^g=RBC&^g=4.73 &^g=MIL/UL&^D=<LF>RBC 4.73  MIL/UL&^g=4.00-5.20&^D= Range (4.00-5.20)&^M=1-44&^G1=&^g=HEMOGLOBIN&^g=10.7 L&^g=G/DL&^U=<LF>*HEMOGLOBIN 10.7 L G/DL&^g=12.0-16.0&^D= Range (12.0-16.0)&^M=1-45&^G1=&^g=HEMATOCRIT&^g=34.8 L&^g=%&^U=<LF>*HEMATOCRIT 34.8 L %&^g=36.0-46.0&^D= Range (36.0-46.0)&^M=1-46&^G1=&^g=MCV&^g=73.5 L&^g=FL&^U=<LF>*MCV 73.5 L FL&^g=80-99&^D= Range (80-99)&^M=1-47&^G1=&^g=MCH&^g=22.6 L&^g=PG&^U=<LF>*MCH 22.6 L PG&^g=26-34&^D= Range (26-34)&^M=1-48&^G=
20110106154932:840|14|RESULTS|MICROBIOLOGY|^G2^=&^g=Measurement&^g=Result                    &^g=Units&^g=Range&^G=&^g=TRANSCRIPTION Wednesday January 18 11:30&^D^=TRANSCRIPTION Wednesday January 18 11:30&^G=&^g=&^g=DATE OF ADMISSION: &^g=&^D=<LF> DATE OF ADMISSION:  &^G=&^g=&^g=  12/26/2005&^g=&^D=<LF>   12/26/2005 &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=DATE OF DISCHARGE: &^g=&^D=<LF> DATE OF DISCHARGE:  &^G=&^g=&^g=  12/31/2005&^g=&^D=<LF>   12/31/2005 &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=HISTORY OF PRESENT&^g=&^D=<LF> HISTORY OF PRESENT &^G=&^g=&^g=  ILLNESS:  The&^g=&^D=<LF>   ILLNESS:  The &^G=&^g=&^g=  patient is&^g=&^D=<LF>   patient is &^G=&^g=&^g=  28-year-old G1, P-0,&^g=&^D=<LF>   28-year-old G1, P-0, &^G=&^g=&^g=  40-3/7&^g=&^D=<LF>   40-3/7 &^G=&^g=&^g=weeks presenting to&^g=&^D=<LF> weeks presenting to &^G=&^g=&^g=  labor and delivery&^g=&^D=<LF>   labor and delivery &^G=&^g=&^g=  with increase in&^g=&^D=<LF>   with increase in &^G=&^g=&^g=  intensity and&^g=&^D=<LF>   intensity and &^G=&^g=&^g=frequency of&^g=&^D=<LF> frequency of &^G=&^g=&^g=  contractions. &^g=&^D=<LF>   contractions.  &^G=&^g=&^g=  Membranes are&^g=&^D=<LF>   Membranes are &^G=&^g=&^g=  intact.  Good fetal&^g=&^D=<LF>   intact.  Good fetal &^G=&^g=&^g=  movement&^g=&^D=<LF>   movement &^G=&^g=&^g=noted.&^g=&^D=<LF> noted. &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=PAST OBSTETRIC&^g=&^D=<LF> PAST OBSTETRIC &^G=&^g=&^g=  HISTORY: &^g=&^D=<LF>   HISTORY:  &^G=&^g=&^g=  Primigravida.&^g=&^D=<LF>   Primigravida. &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=PAST GYNECOLOGIC&^g=&^D=<LF> PAST GYNECOLOGIC &^G=&^g=&^g=  HISTORY:  Negative.&^g=&^D=<LF>   HISTORY:  Negative. &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=PAST MEDICAL&^g=&^D=<LF> PAST MEDICAL &^G=&^g=&^g=  HISTORY:  Migraine&^g=&^D=<LF>   HISTORY:  Migraine &^G=&^g=&^g=  headaches.&^g=&^D=<LF>   headaches. &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=PAST SURGICAL&^g=&^D=<LF> PAST SURGICAL &^G=&^g=&^g=  HISTORY:  Wisdom&^g=&^D=<LF>   HISTORY:  Wisdom &^G=&^g=&^g=  teeth removal.&^g=&^D=<LF>   teeth removal. &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=MEDICATIONS: &^g=&^D=<LF> MEDICATIONS:  &^G=&^g=&^g=  Prenatal vitamins.&^g=&^D=<LF>   Prenatal vitamins. &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=ALLERGIES:  No known&^g=&^D=<LF> ALLERGIES:  No known &^G=&^g=&^g=  drug allergies.&^g=&^D=<LF>   drug allergies. &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=SOCIAL HISTORY: &^g=&^D=<LF> SOCIAL HISTORY:  &^G=&^g=&^g=  Married and denies&^g=&^D=<LF>   Married and denies &^G=&^g=&^g=  tobacco, alcohol or&^g=&^D=<LF>   tobacco, alcohol or &^G=&^g=&^g=  drug use.&^g=&^D=<LF>   drug use. &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=PHYSICAL&^g=&^D=<LF> PHYSICAL &^G=&^g=&^g=  EXAMINATION:  Within&^g=&^D=<LF>   EXAMINATION:  Within &^G=&^g=&^g=  normal limits&^g=&^D=<LF>   normal limits &^G=&^g=&^g=  including being&^g=&^D=<LF>   including being &^G=&^g=&^g=  afebrile,&^g=&^D=<LF>   afebrile, &^G=&^g=&^g=stable vital signs,&^g=&^D=<LF> stable vital signs, &^G=&^g=&^g=  and fetal heart&^g=&^D=<LF>   and fetal heart &^G=&^g=&^g=  tracing was in the&^g=&^D=<LF>   tracing was in the &^G=&^g=&^g=  130s with good&^g=&^D=<LF>   130s with good &^G=&^g=&^g=beat-to-beat&^g=&^D=<LF> beat-to-beat &^G=&^g=&^g=  variability. &^g=&^D=<LF>   variability.  &^G=&^g=&^g=  Contractions were&^g=&^D=<LF>   Contractions were &^G=&^g=&^g=  every 3-5 minutes on&^g=&^D=<LF>   every 3-5 minutes on &^G=&^g=&^g=  the&^g=&^D=<LF>   the &^G=&^g=&^g=monitor and the&^g=&^D=<LF> monitor and the &^G=&^g=&^g=  vaginal exam was&^g=&^D=<LF>   vaginal exam was &^G=&^g=&^g=  3-4/50/-1.&^g=&^D=<LF>   3-4/50/-1. &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=HOSPITAL COURSE: &^g=&^D=<LF> HOSPITAL COURSE:  &^G=&^g=&^g=  The patient was&^g=&^D=<LF>   The patient was &^G=&^g=&^g=  admitted for&^g=&^D=<LF>   admitted for &^G=&^g=&^g=  delivery.  The&^g=&^D=<LF>   delivery.  The &^G=&^g=&^g=  patient&^g=&^D=<LF>   patient &^G=&^g=&^g=subsequently&^g=&^D=<LF> subsequently &^G=&^g=&^g=  progressed to&^g=&^D=<LF>   progressed to &^G=&^g=&^g=  4-5/25/-1 with a&^g=&^D=<LF>   4-5/25/-1 with a &^G=&^g=&^g=  120s and reactive&^g=&^D=<LF>   120s and reactive &^G=&^g=&^g=  fetal heart&^g=&^D=<LF>   fetal heart &^G=&^g=&^g=tracing and&^g=&^D=<LF> tracing and &^G=&^g=&^g=  contracting every&^g=&^D=<LF>   contracting every &^G=&^g=&^g=  2-4 minutes.  She&^g=&^D=<LF>   2-4 minutes.  She &^G=&^g=&^g=  did receive Nubain&^g=&^D=<LF>   did receive Nubain &^G=&^g=&^g=  at 8:30&^g=&^D=<LF>   at 8:30 &^G=&^g=&^g=p.m. when her&^g=&^D=<LF> p.m. when her &^G=&^g=&^g=  vaginal exam was 5&^g=&^D=<LF>   vaginal exam was 5 &^G=&^g=&^g=  cm dilated.  On the&^g=&^D=<LF>   cm dilated.  On the &^G=&^g=&^g=  morning of the 27th,&^g=&^D=<LF>   morning of the 27th, &^G=&^g=&^g=there were&^g=&^D=<LF> there were &^G=&^g=&^g=  persistent variable&^g=&^D=<LF>   persistent variable &^G=&^g=&^g=  decels to 90 beats&^g=&^D=<LF>   decels to 90 beats &^G=&^g=&^g=  per minute and the&^g=&^D=<LF>   per minute and the &^G=&^g=&^g=Pitocin was&^g=&^D=<LF> Pitocin was &^G=&^g=&^g=  subsequently&^g=&^D=<LF>   subsequently &^G=&^g=&^g=  stopped.  IUPC and a&^g=&^D=<LF>   stopped.  IUPC and a &^G=&^g=&^g=  fetal scalp&^g=&^D=<LF>   fetal scalp &^G=&^g=&^g=  electrode were&^g=&^D=<LF>   electrode were &^G=&^g=&^g=placed with positive&^g=&^D=<LF> placed with positive &^G=&^g=&^g=  scalp stimulation. &^g=&^D=<LF>   scalp stimulation.  &^G=&^g=&^g=  There was also&^g=&^D=<LF>   There was also &^G=&^g=&^g=  rupture of&^g=&^D=<LF>   rupture of &^G=&^g=&^g=membranes with&^g=&^D=<LF> membranes with &^G=&^g=&^g=  moderate&^g=&^D=<LF>   moderate &^G=&^g=&^g=  meconium-stained&^g=&^D=<LF>   meconium-stained &^G=&^g=&^g=  fluid. &^g=&^D=<LF>   fluid.  &^G=&^g=&^g=  Amnioinfusion was&^g=&^D=<LF>   Amnioinfusion was &^G=&^g=&^g=subsequently&^g=&^D=<LF> subsequently &^G=&^g=&^g=  started.  Shortly&^g=&^D=<LF>   started.  Shortly &^G=&^g=&^g=  after the IUPC&^g=&^D=<LF>   after the IUPC &^G=&^g=&^g=  placement, the&^g=&^D=<LF>   placement, the &^G=&^g=&^g=  patient noted&^g=&^D=<LF>   patient noted &^G=&^g=&^g=a bradycardia&^g=&^D=<LF> a bradycardia &^G=&^g=&^g=  lasting to 90 beats&^g=&^D=<LF>   lasting to 90 beats &^G=&^g=&^g=  per minute, lasting&^g=&^D=<LF>   per minute, lasting &^G=&^g=&^g=  4-5 minutes with&^g=&^D=<LF>   4-5 minutes with &^G=&^g=&^g=deeper variables&^g=&^D=<LF> deeper variables &^G=&^g=&^g=  with the&^g=&^D=<LF>   with the &^G=&^g=&^g=  contractions.  IM&^g=&^D=<LF>   contractions.  IM &^G=&^g=&^g=  _____ 0.25 mg was&^g=&^D=<LF>   _____ 0.25 mg was &^G=&^g=&^g=  administered&^g=&^D=<LF>   administered &^G=&^g=&^g=to decrease the&^g=&^D=<LF> to decrease the &^G=&^g=&^g=  contraction&^g=&^D=<LF>   contraction &^G=&^g=&^g=  frequency.  The&^g=&^D=<LF>   frequency.  The &^G=&^g=&^g=  patient subsequently&^g=&^D=<LF>   patient subsequently &^G=&^g=&^g=  dilated to&^g=&^D=<LF>   dilated to &^G=&^g=&^g=7 cm.  Epidural was&^g=&^D=<LF> 7 cm.  Epidural was &^G=&^g=&^g=  placed.  Fetal heart&^g=&^D=<LF>   placed.  Fetal heart &^G=&^g=&^g=  tracing was in the&^g=&^D=<LF>   tracing was in the &^G=&^g=&^g=  110s with 2-8&^g=&^D=<LF>   110s with 2-8 &^G=&^g=&^g=beat-to-beat&^g=&^D=<LF> beat-to-beat &^G=&^g=&^g=  variability and&^g=&^D=<LF>   variability and &^G=&^g=&^g=  occasional accel and&^g=&^D=<LF>   occasional accel and &^G=&^g=&^g=  no decel status post&^g=&^D=<LF>   no decel status post &^G=&^g=&^g=  the&^g=&^D=<LF>   the &^G=&^g=&^g=stopping of the&^g=&^D=<LF> stopping of the &^G=&^g=&^g=  Pitocin.  The&^g=&^D=<LF>   Pitocin.  The &^G=&^g=&^g=  patient subsequently&^g=&^D=<LF>   patient subsequently &^G=&^g=&^g=  dilated to 9/100/+1.&^g=&^D=<LF>   dilated to 9/100/+1. &^G=&^g=&^g=Good _____ scalp&^g=&^D=<LF> Good _____ scalp &^G=&^g=&^g=  noted with the exam.&^g=&^D=<LF>   noted with the exam. &^G=&^g=&^g=   Fetal heart tracing&^g=&^D=<LF>    Fetal heart tracing &^G=&^g=&^g=  remained&^g=&^D=<LF>   remained &^G=&^g=&^g=reassuring with&^g=&^D=<LF> reassuring with &^G=&^g=&^g=  occasional&^g=&^D=<LF>   occasional &^G=&^g=&^g=  accelerations. &^g=&^D=<LF>   accelerations.  &^G=&^g=&^g=  Subsequently, there&^g=&^D=<LF>   Subsequently, there &^G=&^g=&^g=  were noted&^g=&^D=<LF>   were noted &^G=&^g=&^g=to be some&^g=&^D=<LF> to be some &^G=&^g=&^g=  late-appearing&^g=&^D=<LF>   late-appearing &^G=&^g=&^g=  decelerations and&^g=&^D=<LF>   decelerations and &^G=&^g=&^g=  the patient remained&^g=&^D=<LF>   the patient remained &^G=&^g=&^g=  at 9 cm.&^g=&^D=<LF>   at 9 cm. &^G=&^g=&^g=It was decided to&^g=&^D=<LF> It was decided to &^G=&^g=&^g=  proceed to a low&^g=&^D=<LF>   proceed to a low &^G=&^g=&^g=  transverse cesarean&^g=&^D=<LF>   transverse cesarean &^G=&^g=&^g=  section secondary to&^g=&^D=<LF>   section secondary to &^G=&^g=&^g=nonreassuring fetal&^g=&^D=<LF> nonreassuring fetal &^G=&^g=&^g=  heart tracing.  A&^g=&^D=<LF>   heart tracing.  A &^G=&^g=&^g=  viable male infant&^g=&^D=<LF>   viable male infant &^G=&^g=&^g=  was delivered from&^g=&^D=<LF>   was delivered from &^G=&^g=&^g=the vertex&^g=&^D=<LF> the vertex &^G=&^g=&^g=  presentation&^g=&^D=<LF>   presentation &^G=&^g=&^g=  weighing 9 pounds 2&^g=&^D=<LF>   weighing 9 pounds 2 &^G=&^g=&^g=  ounces in the ROP&^g=&^D=<LF>   ounces in the ROP &^G=&^g=&^g=  presentation.&^g=&^D=<LF>   presentation. &^G=&^g=&^g=Light meconium was&^g=&^D=<LF> Light meconium was &^G=&^g=&^g=  noted and the baby&^g=&^D=<LF>   noted and the baby &^G=&^g=&^g=  was suctioned with a&^g=&^D=<LF>   was suctioned with a &^G=&^g=&^g=  DeLee.   NICU&^g=&^D=<LF>   DeLee.   NICU &^G=&^g=&^g=was present and&^g=&^D=<LF> was present and &^G=&^g=&^g=  Apgars were 8 and 9.&^g=&^D=<LF>   Apgars were 8 and 9. &^G=&^g=&^g=   Cord pH was 7.24&^g=&^D=<LF>    Cord pH was 7.24 &^G=&^g=&^g=  and the uterus was&^g=&^D=<LF>   and the uterus was &^G=&^g=&^g=repaired in one&^g=&^D=<LF> repaired in one &^G=&^g=&^g=  layer.  For further&^g=&^D=<LF>   layer.  For further &^G=&^g=&^g=  details, please see&^g=&^D=<LF>   details, please see &^G=&^g=&^g=  separately dictated&^g=&^D=<LF>   separately dictated &^G=&^g=&^g=operative note.  The&^g=&^D=<LF> operative note.  The &^G=&^g=&^g=  patients&^g=&^D=<LF>   patients &^G=&^g=&^g=  postoperative course&^g=&^D=<LF>   postoperative course &^G=&^g=&^g=  was uncomplicated. &^g=&^D=<LF>   was uncomplicated.  &^G=&^g=&^g=  Her&^g=&^D=<LF>   Her &^G=&^g=&^g=postoperative day #1&^g=&^D=<LF> postoperative day #1 &^G=&^g=&^g=  hematocrit was 30.6.&^g=&^D=<LF>   hematocrit was 30.6. &^G=&^g=&^g=   By postoperative&^g=&^D=<LF>    By postoperative &^G=&^g=&^g=  day #4, she had&^g=&^D=<LF>   day #4, she had &^G=&^g=&^g=remained afebrile,&^g=&^D=<LF> remained afebrile, &^G=&^g=&^g=  stable vital signs&^g=&^D=<LF>   stable vital signs &^G=&^g=&^g=  and adequate urine&^g=&^D=<LF>   and adequate urine &^G=&^g=&^g=  output, was&^g=&^D=<LF>   output, was &^G=&^g=&^g=ambulating, voiding,&^g=&^D=<LF> ambulating, voiding, &^G=&^g=&^g=  passing flatus,&^g=&^D=<LF>   passing flatus, &^G=&^g=&^g=  tolerating p.o. pain&^g=&^D=<LF>   tolerating p.o. pain &^G=&^g=&^g=  medication with&^g=&^D=<LF>   medication with &^G=&^g=&^g=relieves and&^g=&^D=<LF> relieves and &^G=&^g=&^g=  tolerating a regular&^g=&^D=<LF>   tolerating a regular &^G=&^g=&^g=  diet without&^g=&^D=<LF>   diet without &^G=&^g=&^g=  difficulty.  By&^g=&^D=<LF>   difficulty.  By &^G=&^g=&^g=postoperative day&^g=&^D=<LF> postoperative day &^G=&^g=&^g=  #4, she was deemed&^g=&^D=<LF>   #4, she was deemed &^G=&^g=&^g=  stable enough for&^g=&^D=<LF>   stable enough for &^G=&^g=&^g=  discharge home and&^g=&^D=<LF>   discharge home and &^G=&^g=&^g=her staples were&^g=&^D=<LF> her staples were &^G=&^g=&^g=  removed prior to&^g=&^D=<LF>   removed prior to &^G=&^g=&^g=  discharge.&^g=&^D=<LF>   discharge. &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=DIAGNOSIS:&^g=&^D=<LF> DIAGNOSIS: &^G=&^g=&^g=1.  Status post low&^g=&^D=<LF> 1.  Status post low &^G=&^g=&^g=  transverse cesarean&^g=&^D=<LF>   transverse cesarean &^G=&^g=&^g=  section for&^g=&^D=<LF>   section for &^G=&^g=&^g=  nonreassuring fetal&^g=&^D=<LF>   nonreassuring fetal &^G=&^g=&^g=heart tracing.&^g=&^D=<LF> heart tracing. &^G=&^g=&^g=2.  Delivery of&^g=&^D=<LF> 2.  Delivery of &^G=&^g=&^g=  viable male infant.&^g=&^D=<LF>   viable male infant. &^G=&^g=&^g=3.  Meconium-stained&^g=&^D=<LF> 3.  Meconium-stained &^G=&^g=&^g=  amniotic fluid.&^g=&^D=<LF>   amniotic fluid. &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=PROGNOSIS:  Good.&^g=&^D=<LF> PROGNOSIS:  Good. &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=DISCHARGE&^g=&^D=<LF> DISCHARGE &^G=&^g=&^g=  MEDICATIONS:&^g=&^D=<LF>   MEDICATIONS: &^G=&^g=&^g=1.  Motrin 600 mg.&^g=&^D=<LF> 1.  Motrin 600 mg. &^G=&^g=&^g=2.  Percocet 5/325.&^g=&^D=<LF> 2.  Percocet 5/325. &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=DISCHARGE&^g=&^D=<LF> DISCHARGE &^G=&^g=&^g=  INSTRUCTIONS:  The&^g=&^D=<LF>   INSTRUCTIONS:  The &^G=&^g=&^g=  patient is to follow&^g=&^D=<LF>   patient is to follow &^G=&^g=&^g=  up with Dr.&^g=&^D=<LF>   up with Dr. &^G=&^g=&^g=  Osterhaus in&^g=&^D=<LF>   Osterhaus in &^G=&^g=&^g=six weeks time.  She&^g=&^D=<LF> six weeks time.  She &^G=&^g=&^g=  is to call the&^g=&^D=<LF>   is to call the &^G=&^g=&^g=  office with any&^g=&^D=<LF>   office with any &^G=&^g=&^g=  questions or&^g=&^D=<LF>   questions or &^G=&^g=&^g=  concerns&^g=&^D=<LF>   concerns &^G=&^g=&^g=including fever&^g=&^D=<LF> including fever &^G=&^g=&^g=  greater than 101,&^g=&^D=<LF>   greater than 101, &^G=&^g=&^g=  incisional problems,&^g=&^D=<LF>   incisional problems, &^G=&^g=&^g=  increase in pain or&^g=&^D=<LF>   increase in pain or &^G=&^g=&^g=increase in vaginal&^g=&^D=<LF> increase in vaginal &^G=&^g=&^g=  bleeding.&^g=&^D=<LF>   bleeding. &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=__________________&^g=&^D=<LF> __________________ &^G=&^g=&^g=  ____________________&^g=&^D=<LF>   ____________________ &^G=&^g=&^g=Kerri E. Osterhaus,&^g=&^D=<LF> Kerri E. Osterhaus, &^G=&^g=&^g=  MD&^g=&^D=<LF>   MD &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=Note dictated by:&^g=&^D=<LF> Note dictated by: &^G=&^g=&^g=  Kerri E. Osterhaus,&^g=&^D=<LF>   Kerri E. Osterhaus, &^G=&^g=&^g=  MD&^g=&^D=<LF>   MD &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=st&^g=&^D=<LF> st &^G=&^g=&^g=000414462/1638492&^g=&^D=<LF> 000414462/1638492 &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=cc:     Kerri E.&^g=&^D=<LF> cc:     Kerri E. &^G=&^g=&^g=  Osterhaus, MD&^g=&^D=<LF>   Osterhaus, MD &^G=&^g=&^g=        David E&^g=&^D=<LF>         David E &^G=&^g=&^g=  Weinstock, MD &^g=&^D=<LF>   Weinstock, MD  &^g=&^M=1-17&^G=
20110106154932:840|14|RESULTS|LABORATORY|^G2^=&^g=Measurement&^g=Result                    &^g=Units&^g=Range&^G=&^g=LIPID PROFILE Thursday November 17 09:03&^D^=LIPID PROFILE Thursday November 17 09:03&^G=&^g=CHOLESTEROL&^g=225 N&^g=MG/DL&^D=<LF>CHOLESTEROL 225 N MG/DL&^g=*&^D= Range (*)&^M=1-10&^G=&^g=LDL&^g=2 N&^g=MG/DL&^D=<LF>LDL 2 N MG/DL&^g=*&^D= Range (*)&^M=1-11&^G=&^g=DIRECT HDL&^g=28 N&^g=MG/DL&^D=<LF>DIRECT HDL 28 N MG/DL&^g=&^M=1-12&^G=
20110106154932:840|14|RESULTS|LABORATORY|^G2^=&^g=Measurement&^g=Result                    &^g=Units&^g=Range&^G=&^g=Surgical Pathology(GHS2) Wednesday August 17 00:00&^D^=Surgical Pathology(GHS2) Wednesday August 17 00:00&^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=(NOTE)&^g=&^D=<LF> (NOTE) &^G=&^g=&^g=STAGING PARAMETERS:&^g=&^D=<LF> STAGING PARAMETERS: &^G=&^g=&^g=Site:      Uterus&^g=&^D=<LF> Site:      Uterus &^G=&^g=&^g=pN0:No regional&^g=&^D=<LF> pN0:No regional &^G=&^g=&^g=  lymph node&^g=&^D=<LF>   lymph node &^G=&^g=&^g=  metastasis histolo.&^g=&^D=<LF>   metastasis histolo. &^G=&^g=&^g=  (ie, none > 0.2mm),&^g=&^D=<LF>   (ie, none > 0.2mm), &^G=&^g=&^g=  no&^g=&^D=<LF>   no &^G=&^g=&^g=exam. for isolated&^g=&^D=<LF> exam. for isolated &^G=&^g=&^g=  tumor cells (ITCs)&^g=&^D=<LF>   tumor cells (ITCs) &^G=&^g=&^g=pMX:Cannot be&^g=&^D=<LF> pMX:Cannot be &^G=&^g=&^g=  assessed&^g=&^D=<LF>   assessed &^G=&^g=&^g=(FIGO)  IA +/or&^g=&^D=<LF> (FIGO)  IA +/or &^G=&^g=&^g=  Grade I: 3-5 points&^g=&^D=<LF>   Grade I: 3-5 points &^G=&^g=&^g=  or whatever else is&^g=&^D=<LF>   or whatever else is &^G=&^g=&^g=  applicable&^g=&^D=<LF>   applicable &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=Patient Name:&^g=&^D=<LF> Patient Name: &^G=&^g=&^g=  TESTER, MEDICARE MSP&^g=&^D=<LF>   TESTER, MEDICARE MSP &^G=&^g=&^g=MR#: 970019244&^g=&^D=<LF> MR#: 970019244 &^G=&^g=&^g=Specimen #M05-2&^g=&^D=<LF> Specimen #M05-2 &^G=&^g=&^g=Source:Uterus&^g=&^D=<LF> Source:Uterus &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=FINAL DIAGNOSIS:&^g=&^D=<LF> FINAL DIAGNOSIS: &^G=&^g=&^g=Uterus: HYSTERECTOMY&^g=&^D=<LF> Uterus: HYSTERECTOMY &^G=&^g=&^g=  WITH&^g=&^D=<LF>   WITH &^G=&^g=&^g=  SALPINGO-OOPHORECT&^g=&^D=<LF>   SALPINGO-OOPHORECT &^G=&^g=&^g=  OMY AND REMOVAL OF&^g=&^D=<LF>   OMY AND REMOVAL OF &^G=&^g=&^g=ATTACHED AND/OR&^g=&^D=<LF> ATTACHED AND/OR &^G=&^g=&^g=  UNATTACHED ORGANS OR&^g=&^D=<LF>   UNATTACHED ORGANS OR &^G=&^g=&^g=  TISSUES:&^g=&^D=<LF>   TISSUES: &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=TUMOR&^g=&^D=<LF> TUMOR &^G=&^g=&^g=HISTOLOGIC TYPE:  &^g=&^D=<LF> HISTOLOGIC TYPE:   &^G=&^g=&^g=  ADULT GRANULOSIS&^g=&^D=<LF>   ADULT GRANULOSIS &^G=&^g=&^g=  TUMOR, DIFFUSE&^g=&^D=<LF>   TUMOR, DIFFUSE &^G=&^g=&^g=  PATTERN.&^g=&^D=<LF>   PATTERN. &^G=&^g=&^g=HISTOLOGIC GRADE:   &^g=&^D=<LF> HISTOLOGIC GRADE:    &^G=&^g=&^g=  N/A&^g=&^D=<LF>   N/A &^G=&^g=&^g=SITE(S) OF ORIGIN: &^g=&^D=<LF> SITE(S) OF ORIGIN:  &^G=&^g=&^g=  LEFT OVARY&^g=&^D=<LF>   LEFT OVARY &^G=&^g=&^g=PRESENCE OF SURFACE&^g=&^D=<LF> PRESENCE OF SURFACE &^G=&^g=&^g=  INVOLVEMENT:   NOT&^g=&^D=<LF>   INVOLVEMENT:   NOT &^G=&^g=&^g=  SEEN.&^g=&^D=<LF>   SEEN. &^G=&^g=&^g=BLOOD/LYMPHATIC&^g=&^D=<LF> BLOOD/LYMPHATIC &^G=&^g=&^g=  VESSEL INVASION:  &^g=&^D=<LF>   VESSEL INVASION:   &^G=&^g=&^g=  NOT SEEN.&^g=&^D=<LF>   NOT SEEN. &^G=&^g=&^g=STATUS OF MARGINS IF&^g=&^D=<LF> STATUS OF MARGINS IF &^G=&^g=&^g=  PRESENT:   MARGIN&^g=&^D=<LF>   PRESENT:   MARGIN &^G=&^g=&^g=  CLEAR.&^g=&^D=<LF>   CLEAR. &^G=&^g=&^g=FALLOPIAN TUBE, IF&^g=&^D=<LF> FALLOPIAN TUBE, IF &^G=&^g=&^g=  PRESENT:   BENIGN&^g=&^D=<LF>   PRESENT:   BENIGN &^G=&^g=&^g=  FALLOPIAN TUBE.&^g=&^D=<LF>   FALLOPIAN TUBE. &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=CONTRALATERAL OVARY:&^g=&^D=<LF> CONTRALATERAL OVARY: &^G=&^g=&^g=  (RIGHT)&^g=&^D=<LF>   (RIGHT) &^G=&^g=&^g=TUMOR, IF PRESENT:  &^g=&^D=<LF> TUMOR, IF PRESENT:   &^G=&^g=&^g=  BENIGN OVARY,&^g=&^D=<LF>   BENIGN OVARY, &^G=&^g=&^g=  NEGATIVE FOR TUMOR&^g=&^D=<LF>   NEGATIVE FOR TUMOR &^G=&^g=&^g=ADDITIONAL&^g=&^D=<LF> ADDITIONAL &^G=&^g=&^g=  PATHOLOGIC FINDINGS,&^g=&^D=<LF>   PATHOLOGIC FINDINGS, &^G=&^g=&^g=  IF PRESENT:   N/A&^g=&^D=<LF>   IF PRESENT:   N/A &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=UTERUS&^g=&^D=<LF> UTERUS &^G=&^g=&^g=TUMOR, IF PRESENT: &^g=&^D=<LF> TUMOR, IF PRESENT:  &^G=&^g=&^g=  NO TUMOR IDENTIFIED.&^g=&^D=<LF>   NO TUMOR IDENTIFIED. &^G=&^g=&^g=ENDOMETRIUM&^g=&^D=<LF> ENDOMETRIUM &^G=&^g=&^g=  UNINVOLVED BY TUMOR:&^g=&^D=<LF>   UNINVOLVED BY TUMOR: &^G=&^g=&^g=   ENDOMETRIUM&^g=&^D=<LF>    ENDOMETRIUM &^G=&^g=&^g=  DEMONSTRATING&^g=&^D=<LF>   DEMONSTRATING &^G=&^g=&^g=COMPLEXHYPERPLASIA&^g=&^D=<LF> COMPLEXHYPERPLASIA &^G=&^g=&^g=  WITHOUT ATYPIA.&^g=&^D=<LF>   WITHOUT ATYPIA. &^G=&^g=&^g=ADDITIONAL&^g=&^D=<LF> ADDITIONAL &^G=&^g=&^g=  PATHOLOGIC FINDINGS,&^g=&^D=<LF>   PATHOLOGIC FINDINGS, &^G=&^g=&^g=  IF PRESENT: &^g=&^D=<LF>   IF PRESENT:  &^G=&^g=&^g=  INTRAMURAL&^g=&^D=<LF>   INTRAMURAL &^G=&^g=&^g=  LEIOMYOMATA;&^g=&^D=<LF>   LEIOMYOMATA; &^G=&^g=&^g=SEROSALADHESIONS.&^g=&^D=<LF> SEROSALADHESIONS. &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=OMENTUM&^g=&^D=<LF> OMENTUM &^G=&^g=&^g=TUMOR, IF PRESENT: &^g=&^D=<LF> TUMOR, IF PRESENT:  &^G=&^g=&^g=  NO TUMOR IDENTIFIED.&^g=&^D=<LF>   NO TUMOR IDENTIFIED. &^G=&^g=&^g=ADDITIONAL&^g=&^D=<LF> ADDITIONAL &^G=&^g=&^g=  PATHOLOGIC FINDINGS,&^g=&^D=<LF>   PATHOLOGIC FINDINGS, &^G=&^g=&^g=  IF PRESENT:  FIBROUS&^g=&^D=<LF>   IF PRESENT:  FIBROUS &^G=&^g=&^g=  ADHESIONS; FAT&^g=&^D=<LF>   ADHESIONS; FAT &^G=&^g=&^g=NECROSIS.&^g=&^D=<LF> NECROSIS. &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=REGIONAL LYMPH NODES&^g=&^D=<LF> REGIONAL LYMPH NODES &^G=&^g=&^g=NUMBER AND NUMBER&^g=&^D=<LF> NUMBER AND NUMBER &^G=&^g=&^g=  INVOLVED BY TUMOR: &^g=&^D=<LF>   INVOLVED BY TUMOR:  &^G=&^g=&^g=  EIGHT LYMPH NODES&^g=&^D=<LF>   EIGHT LYMPH NODES &^G=&^g=&^g=  NEGATIVE FOR&^g=&^D=<LF>   NEGATIVE FOR &^G=&^g=&^g=METASTATICCARCINOMA.&^g=&^D=<LF> METASTATICCARCINOMA. &^G=&^g=&^g=ADDITIONAL&^g=&^D=<LF> ADDITIONAL &^G=&^g=&^g=  PATHOLOGIC FINDINGS,&^g=&^D=<LF>   PATHOLOGIC FINDINGS, &^G=&^g=&^g=  IF PRESENT:  N/A&^g=&^D=<LF>   IF PRESENT:  N/A &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=PATHOLOGIC STAGE&^g=&^D=<LF> PATHOLOGIC STAGE &^G=&^g=&^g=  (TNM AND FIGO):     &^g=&^D=<LF>   (TNM AND FIGO):      &^G=&^g=&^g=     (TNM)  pT1A pN0&^g=&^D=<LF>      (TNM)  pT1A pN0 &^G=&^g=&^g=  MX&^g=&^D=<LF>   MX &^G=&^g=&^g=(FIGO)  IA&^g=&^D=<LF> (FIGO)  IA &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=***ELECTRONICALLY&^g=&^D=<LF> ***ELECTRONICALLY &^G=&^g=&^g=  RELEASED BY vhb***&^g=&^D=<LF>   RELEASED BY vhb*** &^G=&^g=&^g=Amended:  8/18/2005&^g=&^D=<LF> Amended:  8/18/2005 &^G=&^g=&^g=  by vhb&^g=&^D=<LF>   by vhb &^G=&^g=&^g=Reason:    &^g=&^D=<LF> Reason:     &^G=&^g=&^g=  Additional Diagnosis&^g=&^D=<LF>   Additional Diagnosis &^G=&^g=&^g=     testing TMN&^g=&^D=<LF>      testing TMN &^G=&^g=&^g=  Staging field&^g=&^D=<LF>   Staging field &^G=&^g=&^g=Previous Signout&^g=&^D=<LF> Previous Signout &^G=&^g=&^g=  Date:  8/18/2005&^g=&^D=<LF>   Date:  8/18/2005 &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g=&^g=&^D=<LF>  &^G=&^g=&^g= N&^g=&^D=<LF>  N &^g=&^M=1-4
20110106154933:840|5|ADMIN|CHART VIEW|^D=Results viewed
20110107042646:1|5|ADMIN|CHART VIEW|^C=XML view
20110107054056:1|5|ADMIN|CHART VIEW|^C=XML view
20110107112256:1|5|ADMIN|CHART VIEW|^C=XML view
20110107112315:1|7|ADMIN|CHART PRINT|^s=Chart sent by text interface
20110107123406:1|5|ADMIN|CHART VIEW|^C=XML view
20110107132152:1|5|ADMIN|CHART VIEW|^C=XML view
20110107132159:1|7|ADMIN|CHART PRINT|^s=Chart sent by text interface
20110111054144:1|5|ADMIN|CHART VIEW|^C=XML view
20110111105346:840|5|ADMIN|CHART VIEW|
20110112054122:1|5|ADMIN|CHART VIEW|^C=XML view
20110112093019:1|7|ADMIN|CHART PRINT|^s=Chart sent by text interface
20110112102744:1|5|ADMIN|CHART VIEW|^C=XML view
20110112102757:1|7|ADMIN|CHART PRINT|^s=Chart sent by text interface
20110118141245:1|5|ADMIN|CHART VIEW|^C=XML view
20110119042548:1|5|ADMIN|CHART VIEW|^C=XML view
20110119054110:1|5|ADMIN|CHART VIEW|^C=XML view
20110119124008:1|5|ADMIN|CHART VIEW|^C=XML view
20110119141128:1|5|ADMIN|CHART VIEW|^C=XML view
20110119145500:1607|5|ADMIN|CHART VIEW|
20110119145600:1607::::::::350235|19|ALLERGY|Penicillin G Sodium|
20110120042702:1|5|ADMIN|CHART VIEW|^C=XML view
20110131140941:1|5|ADMIN|CHART VIEW|^C=XML view
20110131155016:840|5|ADMIN|CHART VIEW|
20110131155046:840:::::::::::20110131155026|532|ADDENDUM|INDICATION|^c^4MDaddendumgrp_4.wgt_0=This is<LF><LF>a doctor thing<LF><LF>with newlines.
20110201041834:1|5|ADMIN|CHART VIEW|^C=XML view
20110201053935:1|5|ADMIN|CHART VIEW|^C=XML view
20110201123355:1|5|ADMIN|CHART VIEW|^C=XML view
20110201140930:1|5|ADMIN|CHART VIEW|^C=XML view
20110202041834:1|5|ADMIN|CHART VIEW|^C=XML view
20110202053930:1|5|ADMIN|CHART VIEW|^C=XML view
20110202074649:840|5|ADMIN|CHART VIEW|
20110202074705:840:::::::::::20110202074655|211|CALL BACK|FOLLOW UP|^U^4callbackfollowupgrp_3.wgt_0=I will<LF>have<LF>newlines
20110202121749:1|5|ADMIN|CHART VIEW|^C=XML view
20110207053931:1|5|ADMIN|CHART VIEW|^C=XML view
20110207111455:6200|5|ADMIN|CHART VIEW|
20110207111515:6200|9|ADMIN|PATIENT DATA CHANGE|^s=Height: 85cm
20110207111517:6200|5|ADMIN|CHART VIEW|
20110207111534:6200|16|DISPOSITION|PATIENT|^s=Condition: Improved
20110207111536:6200|5|ADMIN|CHART VIEW|
20110207111608:6200|5|ADMIN|CHART VIEW|
20110207111631:6200|5|ADMIN|CHART VIEW|
20110207111653:6200|7|ADMIN|CHART PRINT|
20110207111840:6200|5|ADMIN|CHART VIEW|
20110207111917:6200|7|ADMIN|CHART PRINT|
20110207111922:6200|5|ADMIN|CHART VIEW|
20110207111958:6200|5|ADMIN|CHART VIEW|
20110207111958:6200|7|ADMIN|CHART PRINT|
20110207112031:6200|7|ADMIN|CHART PRINT|
20110211041817:1|5|ADMIN|CHART VIEW|^C=XML view
20110211053931:1|5|ADMIN|CHART VIEW|^C=XML view
20110211094541:840|5|ADMIN|CHART VIEW|
20110211094611:840:::::::::::20110211094549|406|HPI ABDOMINAL PAIN|CRITICAL CARE|^c^4MDCritCareTimegrp_0.wgt_1=one<LF>two<LF><LF>three<LF><LF><LF>done
20110214041722:1|5|ADMIN|CHART VIEW|^C=XML view
20110214053927:1|5|ADMIN|CHART VIEW|^C=XML view
20110214100753:941|5|ADMIN|CHART VIEW|
20110214101500:941|5|ADMIN|CHART VIEW|
20110214101603:941|16|DISPOSITION|PATIENT|^s=Disposition Type: Admission&^s=Disposition: West Wing 4th Floor
20110214101607:941|5|ADMIN|CHART VIEW|
20110214101612:941|5|ADMIN|CHART VIEW|
20110214102600:941::::::::392510|19|ALLERGY|Latex|
20110214102700:941::::::::392511|19|ALLERGY|Seasonal Allergy|^cReaction:=Difficulty Breathing&^cSeverity:=Moderate&^cSource:=Patient
20110214102847:941|-1|||381
20110214102847:941::::::::392510|19|ALLERGY|Latex|^c=Removed&^cReason for inactivation:=Entered in error
20110214102912:941|5|ADMIN|CHART VIEW|
20110214111101:17122|5|ADMIN|CHART VIEW|
20110214111231:17122|5|ADMIN|CHART VIEW|
20110216053916:1|5|ADMIN|CHART VIEW|^C=XML view
20110216085800:840::::::::397002|216|CURRENT MEDICATIONS|Acetaminophen|^c=4 g Oral 1-3x/D. x 120 Mg/5 Ml - Oral - 1-3x/D
20110216085844:840::::::::397002|218|MEDICATION RECONCILIATION|Acetaminophen - Hold medicine until you see your doctor|^m=HOLD&^c=4 g Oral 1-3x/D, x 120 Mg/5 Ml - Oral - 1-3x/D.
20110216085848:840|7|ADMIN|MEDICATION RECONCILIATION PRINT|
20110216092800:840::::::::397011|216|CURRENT MEDICATIONS|Darvocet A500|^c=1 Oral once a day. x Napsylate 500 Mg-100 Mg - Oral - QD
20110216092800:840::::::::397012|216|CURRENT MEDICATIONS|Albuterol|
20110216122656:1|5|ADMIN|CHART VIEW|^C=XML view
20110216140946:1|5|ADMIN|CHART VIEW|^C=XML view
20110217041735:1|5|ADMIN|CHART VIEW|^C=XML view
20110217053913:1|5|ADMIN|CHART VIEW|^C=XML view
20110217111857:7026|5|ADMIN|CHART VIEW|
20110217121706:1|5|ADMIN|CHART VIEW|^C=XML view
20110217140958:1|5|ADMIN|CHART VIEW|^C=XML view
20110222085243:840|223|ADMISSION REQUEST|UPDATE|^s=Disposition: West Wing 4th Floor<LF>&^s=Condition: Improved<LF>&^s=Protocols<LT>tag>: Orthopedic  Protocol<LF>&^s=Admit Room: 7<LF>&^s=Admit Area: ICU<LF>&^s=checkbox: ZERO<LF>&^s=Resident paged: Tuesday, February 22, 2011 Central Daylight Time 08:52<LF>&^s=test pc3006: Tuesday, February 22, 2011 Central Daylight Time 08:52
20110222085243:840|9|ADMIN|PATIENT DATA CHANGE|^s=Protocols<LT>tag>: Orthopedic  Protocol&^s=Admit Room: 7&^s=Admit Area: ICU
20110222122414:1|5|ADMIN|CHART VIEW|^C=XML view
20110222140925:1|5|ADMIN|CHART VIEW|^C=XML view
20110223042529:1|5|ADMIN|CHART VIEW|^C=XML view
20110223053908:1|5|ADMIN|CHART VIEW|^C=XML view
20110223122208:1|5|ADMIN|CHART VIEW|^C=XML view
20110223140948:1|5|ADMIN|CHART VIEW|^C=XML view
20110223150413:840|5|ADMIN|CHART VIEW|
20110224042229:1|5|ADMIN|CHART VIEW|^C=XML view
20110224053914:1|5|ADMIN|CHART VIEW|^C=XML view
20110224122131:1|5|ADMIN|CHART VIEW|^C=XML view
20110224140955:1|5|ADMIN|CHART VIEW|^C=XML view
20110225042200:1|5|ADMIN|CHART VIEW|^C=XML view
20110225053925:1|5|ADMIN|CHART VIEW|^C=XML view
20110225100925:11188|5|ADMIN|CHART VIEW|
20110225101231:11188|5|ADMIN|CHART VIEW|
20110225122253:1|5|ADMIN|CHART VIEW|^C=XML view
20110225132139:840|5|ADMIN|CHART VIEW|^D=Results viewed
20110228124014:1|5|ADMIN|CHART VIEW|^C=XML view
20110228133347:840|5|ADMIN|CHART VIEW|^D=Results viewed
20110304053913:1|5|ADMIN|CHART VIEW|^C=XML view
20110304085339:840|5|ADMIN|CHART VIEW|
20110304085746:0|7|ADMIN|CHART PRINT|^s=Chart sent by text interface
20110304092258:0|7|ADMIN|CHART PRINT|^s=Chart sent by text interface
20110304092317:0|7|ADMIN|CHART PRINT|^s=Chart sent by text interface
20110304092513:0|7|ADMIN|CHART PRINT|^s=Chart sent by text interface
20110304093207:0|7|ADMIN|CHART PRINT|^s=Chart sent by text interface
20110304093603:0|7|ADMIN|CHART PRINT|^s=Chart sent by text interface
20110304093659:0|7|ADMIN|CHART PRINT|^s=Chart sent by text interface
20110304093857:0|7|ADMIN|CHART PRINT|^s=Chart sent by text interface
20110304094011:840|5|ADMIN|CHART VIEW|
20110308053902:1|5|ADMIN|CHART VIEW|^C=XML view
20110308123058:840|5|ADMIN|CHART VIEW|^D=Results viewed
20110308125137:1|5|ADMIN|CHART VIEW|^C=XML view
20110308140939:1|5|ADMIN|CHART VIEW|^C=XML view
20110309043735:1|5|ADMIN|CHART VIEW|^C=XML view
20110309053909:1|5|ADMIN|CHART VIEW|^C=XML view
20110309090207:840|5|ADMIN|CHART VIEW|
20110309090343:840|5|ADMIN|CHART VIEW|
20110309091140:840|5|ADMIN|CHART VIEW|
20110311053905:1|5|ADMIN|CHART VIEW|^C=XML view
20110311123531:1|5|ADMIN|CHART VIEW|^C=XML view
20110311132104:669|5|ADMIN|CHART VIEW|
20110311140915:1|5|ADMIN|CHART VIEW|^C=XML view
20110324043508:1|5|ADMIN|CHART VIEW|^C=XML view
20110324053831:1|5|ADMIN|CHART VIEW|^C=XML view
20110324090613:840|5|ADMIN|CHART VIEW|
20110324091024:840|5|ADMIN|CHART VIEW|
20110331043519:1|5|ADMIN|CHART VIEW|^C=XML view
20110331053820:1|5|ADMIN|CHART VIEW|^C=XML view
20110331101611:840|5|ADMIN|CHART VIEW|
20110331101627:840:::::::::::20110331101618|1|TRIAGE|TRIAGE NOTES|^U^Notes=This is a note to test the TouchPoint issue
20110331104337:840|5|ADMIN|CHART VIEW|
20110331104411:840|5|ADMIN|CHART VIEW|
20110331104509:840|5|ADMIN|CHART VIEW|
20110331104541:840|5|ADMIN|CHART VIEW|
20110331104710:13299|5|ADMIN|CHART VIEW|^C=XML view
20110331105139:840:::::::::::20110331101618|1|TRIAGE|TRIAGE NOTES|^U^Notes=TouchPoint_XML_regular_print
20110331105139:840|-1|||588
20110331105220:13299|5|ADMIN|CHART VIEW|^C=XML view
20110331105522:13299|5|ADMIN|CHART VIEW|^C=XML view
20110331105555:13299|5|ADMIN|CHART VIEW|^C=XML view
20110331105713:13299|5|ADMIN|CHART VIEW|^C=XML view
20110331105748:13299|5|ADMIN|CHART VIEW|^C=XML view
20110331123344:1|5|ADMIN|CHART VIEW|^C=XML view
