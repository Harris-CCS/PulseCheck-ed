#===============================================================================
#
#         FILE:  IBEX_AlgMed_Reconciliation.t
#
#  DESCRIPTION:  This code tests the IBEX::AlgMed::CurrentMeds::Reconciliation.pm module.
#
#       AUTHOR:  Jim Hoos (JH), <jim_hoos@picis.com>
#      COMPANY:  PICIS, Inc.
#      VERSION:  1.0
#      CREATED:  05/07/2009 04:05:59 PM Central Daylight Time
#===============================================================================
use strict;

use Test::More qw/no_plan/;
use Test::Exception;
use_ok('IBEX::AUTH');
use_ok('IBEX::Drug');
use_ok('IBEX::EMR');
use_ok('TestMethods');
use_ok('IBEX::AlgMed::CurrentMeds::Reconciliation');
use_ok('Data::Dumper');
require_ok('lib34.ibx');

END{ cleanup(); }
$SIG{INT} = sub { exit; };
$SIG{BREAK} = sub { exit; };
$SIG{TERM} = sub { exit; };

my $DB = IBEX::DB->create();
my $SITE = $IBEX::AUTH::USER_SITE = 255;

my $DRS = $DB->select_row('SELECT TOP 1 num FROM DRS WHERE site=? AND status=? ORDER BY num DESC', $SITE, 'A');
foreach my $cs ('medunitcs', 'medroutecs', 'tidcs') {
  set_field('org', "site=$SITE", $cs, $SITE);
}
my $ORG = $DB->select_row('SELECT * FROM org WHERE site=?', $SITE);

my $patient = get_test_patient();
my $PAT = $patient->get_all_fields();
my $ibex = $patient->{'ibex'};

cleanup();

my $EMR = IBEX::EMR->new($SITE, $ibex, { 'for_writing' => 1 });
my $chart = $EMR->{'emr_file'};
my $chart_dir = $chart;
$chart_dir =~ s/\d{14}\.txt$//;
IBEX::Utils::create_directory($chart_dir);

my $rec_med_name             = 'Viagra';
my $rec_med_cmt              = 'Patient loves this stuff';
my $rec_med_taken            = '2AM this morning';
my $not_rec_med_name         = 'Tylenol';
my $unconfirmed_med_name     = 'Albuterol';
my $ft_med_name              = 'Headache drug';
my $non_med_ft_med_name      = 'Patient confirms NONE';
my $inactive_med_name        = 'Amoxicillin';
my $rejected_med_name        = 'Femring';
my $med_w_recnotes_name      = 'Allopurinol';
my $confirmed_allergy_name   = 'Guanabenz Acetate';
my $unconfirmed_allergy_name = 'Nitrek';
my $inactive_allergy_name    = 'TraZODONE Hydrochloride';

my $notes = "These are my notes. Enjoy them, patient!";
my $opt_id = 'CONT';
my $opt_name = 'Continue as prescribed';
my $inactive_notes = "I should not see these notes in the printout";
my $recnotes = "I am a doctor, so I must put in some reconciliation notes for this patient.";

my $losecs = IBEX::Time::diff_seconds($ibex);
my $give_time = IBEX::Time::timestamp();
my $dateadd = substr $give_time, 0, 12;

my @chart_lines = (
  "$ibex:5699:|1|TRIAGE|COMPLAINT|^s^TRIAGEHEADER0=Irregular heart rate",
  "$ibex:5699:|1|TRIAGE|PROVIDERS|^sTRIAGE NURSE:=Shirley Corpus Rn",
  "$ibex:5699:|1|TRIAGE|ADMISSION|^sURGENCY:^TRIAGEHEADER6=Fast Track&^sTRANSPORT:^TRIAGEHEADER5=Walked&^sDEPT:^TRIAGEHEADER10=Pediatric&^sBED:^TRIAGEHEADER11=PWT",
  "$ibex:5699:|1|TRIAGE|PATIENT|^sNAME:=Parsons, Gabriela&^sAGE:^TRIAGEHEADER1=115&^sGENDER:^TRIAGEHEADER2=female&^sDOB:=Wed, October 14, 1896&^sTIME OF GREET:=&^sTIME OF CALL IN:=&^sLANGUAGE:=English&^sMEDICAL RECORD NUMBER:=78931381&^sACCOUNT NUMBER:=6544704",
  "$ibex:5699|10|FLOWSHEET|VITAL SIGNS|BP^PULSE^RESP^TEMP^PAIN^O2 SAT^TIME",
  "$ibex:5699::::4e0a::::::0:$ibex|11|FLOWSHEET||134/78^74^20^98^8^98^02/01/2012 10:15",
  "$ibex:5699::::4e0a::::::0:$ibex|11|FLOWSHEET ATTRIBUTES||(Sitting down)^(Sitting)^(Bad breath)^(forehead)^(High)^on Room Air",
  "$ibex:5699::::4e0a::::::0:$ibex|1|TRIAGE|VITAL SIGNS|^sBP^TRIAGEHEADER12=134/78&^s^TRIAGEHEADER19=(Sitting down)&^sPulse^TRIAGEHEADER13=74&^s^TRIAGEHEADER20=(Sitting)&^sResp^TRIAGEHEADER14=20&^s^TRIAGEHEADER21=(Bad breath)&^sTemp^TRIAGEHEADER15=98&^s^TRIAGEHEADER22=(forehead)&^sPain^TRIAGEHEADER16=8&^s^TRIAGEHEADER23=(High)&^sO2 Sat^TRIAGEHEADER17=98&^s^TRIAGEHEADER17=on Room Air&^sTime^TRIAGEHEADER18=02/01/2012 10:15",
  "$ibex:5699::::::::::0:$ibex|218|MEDICATION RECONCILIATION|$rec_med_name|^c=",  
  "$ibex:5699::::::::::0:$ibex|218|MEDICATION RECONCILIATION|$rec_med_name|^c=$notes&^d=$opt_id&^d=$opt_name",
  "$ibex:5699:::I:::::::0:$ibex|218|MEDICATION RECONCILIATION|$rec_med_name|^c=$inactive_notes",  
  "$ibex:5699::::::::A::0:$ibex|218|MEDICATION RECONCILIATION|$rec_med_name|^c=$inactive_notes",    
);

open my $chart_fh, '<', $chart;
my @original_lines = <$chart_fh>;
close $chart_fh;

open my $chart_fh, '>', $chart;
print $chart_fh join("\n", @chart_lines), "\n";
close $chart_fh;

$ORG->{'gotmeds'} = 'Y';
$ORG->{'gotrx'} = 'Y';

my $args = {
  'ibex' => $ibex,
  'site' => $SITE,
  'drs'  => $DRS,
  'org'  => $ORG,
};

# Test simple constructor and routines - These routines just call
# other routines in IBEX::DRUG::DISPLAY, so more advanced testing
# is done in the IBEX_DRUG_DISPLAY.t test.
my $Recon = IBEX::AlgMed::CurrentMeds::Reconciliation->new($args);
lives_ok(sub { $Recon->alg_hist() }, 'alg_hist() works w/ meds/rx');
lives_ok(sub { $Recon->curr_med_serv() } , 'curr_med_serv() works w/ meds/rx');
lives_ok(sub { $Recon->curr_rx() } , 'curr_rx works w/ meds/rx');
lives_ok(sub { $Recon->hie_confirmation() } , 'hie_confirmation() works w/ meds/rx');

$ORG->{'gotmeds'} = 'N';
$ORG->{'gotrx'} = 'N';
my $Recon = IBEX::AlgMed::CurrentMeds::Reconciliation->new($args);
lives_ok(sub { $Recon->alg_hist() }, 'alg_hist() works w/o meds/rx');
lives_ok(sub { $Recon->curr_med_serv() } , 'curr_med_serv() works w/o meds/rx');
lives_ok(sub { $Recon->curr_rx() } , 'curr_rx works w/o meds/rx');
lives_ok(sub { $Recon->hie_confirmation() } , 'hie_confirmation() works w/o meds/rx');

my %inserts = (
  'idx' => [
    {
      'type'   => IBEX::AlgMed::PRESCRIPTION_SCHEDULE_TYPE(),
      'site'   => $SITE,
      'id'     => 'ONCE',
      'status' => 'A',
      'name'   => 'once',
      'misc'   => '',
      'misc2'  => '000',
    },      
    {
      'type'   => IBEX::AlgMed::RECONCILIATION_STATUS_TYPE(),
      'site'   => $SITE,
      'id'     => 'STOP',
      'status' => 'A',
      'name'   => 'Stop this medication',
      'misc'   => '',
      'misc2'  => '000',
    },   
    {
      'type'   => 'RO',
      'site'   => $SITE,
      'id'     => $opt_id,
      'status' => 'Y',
      'name'   => $opt_name,
      'misc'   => $opt_name,
      'misc2'  => '001',
    }, 
    {
      'type'   => 'RO',
      'site'   => $SITE,
      'id'     => 'STOP',
      'status' => 'Y',
      'name'   => 'Stop it now!',
      'misc'   => 'Stop stop stop',
      'misc2'  => '002',
    }, 
    {
      'type'   => IBEX::AlgMed::MEDICATION_UNIT_TYPE(),
      'site'   => $SITE,
      'id'     => 'ea',
      'status' => 'A',
      'name'   => 'ea',
      'misc'   => 'each',
      'misc2'  => '100',
    },  
    {
      'type'   => IBEX::AlgMed::MEDICATION_ROUTE_TYPE(),
      'site'   => $SITE,
      'id'     => 'OS',
      'status' => 'A',
      'name'   => 'OS',
      'misc'   => 'eye',
      'misc2'  => '021',
    },      
  ],
);

# FT entries for unit, route, and schedule in current med first
my $unit = 'Recon_Unit Test! '   . sprintf('%02d', int(rand(100)));
my $route = 'Recon_Route Test! ' . sprintf('%02d', int(rand(100)));
my $sched = 'Recon_Sched Test! ' . sprintf('%02d', int(rand(100)));

push(@{$inserts{'alg'}}, 
  {
    'ibex'         => $ibex,
    'class'        => 160,
    'cat'          => 220,
    'drug'         => 'd04299',
    'usrchg'       => 0,
    'usr'          => 0,
    'dateadd'      => $dateadd,
    'datechg'      => '',
    'status'       => IBEX::AlgMed::ACTIVE(),
    'site'         => $SITE,
    'name'         => $rec_med_name,
    'med_name'     => $rec_med_name,
    'type'         => IBEX::AlgMed::CURRENT_MEDICATIONS(),
    'recstat'      => 'STOP',
    'unit'         => $unit,
    'route'        => $route,
    'sched'        => $sched,
    'actionstatus' => IBEX::AlgMed::CONFIRMED(),
  },
  {
    'ibex'         => $ibex,
    'class'        => 0,
    'cat'          => 0,
    'drug'         => 'd00049',
    'usrchg'       => 0,
    'usr'          => 0,
    'dateadd'      => $dateadd,
    'datechg'      => '',
    'status'       => IBEX::AlgMed::ACTIVE(),
    'site'         => $SITE,
    'name'         => $not_rec_med_name,
    'med_name'     => $not_rec_med_name,
    'type'         => IBEX::AlgMed::CURRENT_MEDICATIONS(),
    'recstat'      => '',
    'unit'         => '',
    'route'        => '',
    'sched'        => '',
    'actionstatus' => IBEX::AlgMed::CONFIRMED(),
  },
  {
    'ibex'         => $ibex,
    'class'        => 0,
    'cat'          => 0,
    'drug'         => 'd00749',
    'usrchg'       => 0,
    'usr'          => 0,
    'dateadd'      => $dateadd,
    'datechg'      => '',
    'status'       => IBEX::AlgMed::ACTIVE(),
    'site'         => $SITE,
    'name'         => $unconfirmed_med_name,
    'med_name'     => $unconfirmed_med_name,
    'type'         => IBEX::AlgMed::CURRENT_MEDICATIONS(),
    'recstat'      => 'FOO',
    'unit'         => '',
    'route'        => '',
    'sched'        => '',
    'actionstatus' => IBEX::AlgMed::UNCONFIRMED(),
  },
  {
    'ibex'         => $ibex,
    'class'        => 0,
    'cat'          => 0,
    'drug'         => IBEX::AlgMed::FREE_TEXT(),
    'usrchg'       => 0,
    'usr'          => 0,
    'dateadd'      => $dateadd,
    'datechg'      => '',
    'status'       => IBEX::AlgMed::ACTIVE(),
    'site'         => $SITE,
    'name'         => $ft_med_name,
    'type'         => IBEX::AlgMed::CURRENT_MEDICATIONS(),
    'recstat'      => '',
    'unit'         => '',
    'route'        => '',
    'sched'        => '',
    'actionstatus' => IBEX::AlgMed::CONFIRMED(),
  },    
  {
    'ibex'         => $ibex,
    'class'        => 0,
    'cat'          => 0,
    'drug'         => IBEX::AlgMed::FREE_TEXT(),
    'usrchg'       => 0,
    'usr'          => 0,
    'dateadd'      => $dateadd,
    'datechg'      => '',
    'status'       => IBEX::AlgMed::ACTIVE(),
    'site'         => $SITE,
    'name'         => $non_med_ft_med_name,
    'type'         => IBEX::AlgMed::CURRENT_MEDICATIONS(),
    'nonmed'       => 'Y',
    'recstat'      => '',
    'unit'         => '',
    'route'        => '',
    'sched'        => '',
    'actionstatus' => IBEX::AlgMed::CONFIRMED(),
  },      
  {
    'ibex'         => $ibex,
    'class'        => 0,
    'cat'          => 0,
    'drug'         => 'd00088',
    'usrchg'       => 0,
    'usr'          => 0,
    'dateadd'      => $dateadd,
    'datechg'      => '',
    'status'       => IBEX::AlgMed::INACTIVE(),
    'site'         => $SITE,
    'name'         => $inactive_med_name,
    'med_name'     => $inactive_med_name,    
    'type'         => IBEX::AlgMed::CURRENT_MEDICATIONS(),
    'recstat'      => '',
    'unit'         => '',
    'route'        => '',
    'sched'        => '',
    'actionstatus' => IBEX::AlgMed::CONFIRMED(),
  },      
  {
    'ibex'         => $ibex,
    'class'        => 0,
    'cat'          => 0,
    'drug'         => 'd00537',
    'usrchg'       => 0,
    'usr'          => 0,
    'dateadd'      => $dateadd,
    'datechg'      => '',
    'status'       => IBEX::AlgMed::ACTIVE(),
    'site'         => $SITE,
    'name'         => $rejected_med_name,
    'med_name'     => $rejected_med_name,    
    'type'         => IBEX::AlgMed::CURRENT_MEDICATIONS(),
    'recstat'      => '',
    'unit'         => '',
    'route'        => '',
    'sched'        => '',
    'actionstatus' => IBEX::AlgMed::REJECTED(),
  },        
  {
    'ibex'         => $ibex,
    'class'        => 0,
    'cat'          => 0,
    'drug'         => 'd00023',
    'usrchg'       => 0,
    'usr'          => 0,
    'dateadd'      => $dateadd,
    'datechg'      => '',
    'status'       => IBEX::AlgMed::ACTIVE(),
    'site'         => $SITE,
    'name'         => $med_w_recnotes_name,
    'med_name'     => $med_w_recnotes_name,    
    'type'         => IBEX::AlgMed::CURRENT_MEDICATIONS(),
    'recstat'      => '',
    'unit'         => '',
    'route'        => '',
    'sched'        => '',
    'recnotes'     => $recnotes,
    'actionstatus' => IBEX::AlgMed::CONFIRMED(),
  },     
);

foreach my $tbl (keys %inserts) {
  foreach my $entry (@{$inserts{$tbl}}) {
    table_insert($tbl, $entry); 
  } 
}

# Create some variables with which to test the IBEX::AlgMed::CurrentMeds::Reconciliation objects' methods
# Note: give these some reasonable values.  Then try unreasonable values :)
my $medrec_report = {};
my $recstat       = '';
my @medinfo       = ({});

# And now to test the methods/subroutines.
ok(!IBEX::AlgMed::CurrentMeds::Reconciliation::_med_info($medrec_report, $recstat, @medinfo), 'can call $obj->_med_info()');
ok(!IBEX::AlgMed::CurrentMeds::Reconciliation::_med_info(), 'can call $obj->_med_info() without params');
ok(IBEX::AlgMed::CurrentMeds::Reconciliation::_title_font(), 'can call $obj->_title_font() without params');

my @chart_line_refs;
foreach my $line (@chart_lines) {
	push @chart_line_refs, IBEX::EMR::emr_line($line);
}

my @params = ($SITE, $PAT, $ORG, $DRS, \@chart_line_refs);
my $res = ok(IBEX::AlgMed::CurrentMeds::Reconciliation::get_med_rec_print(@params), 'can call $obj->get_med_rec_print()');
unless($res) {
  diag("Initial printout test failed. Will not continue testing.");
  exit;
}

my $medrec_print_top = join('\\', $ORG->{'root'}, 'inc', $SITE, 'medrectop.txt');
my $medrec_print_top_bak = $medrec_print_top . '.bak';
rename($medrec_print_top, $medrec_print_top_bak) if -e $medrec_print_top;

my $medrec_print_bot = join('\\', $ORG->{'root'}, 'inc', $SITE, 'medrecend.txt');
my $medrec_print_bot_bak = $medrec_print_bot . '.bak';
rename($medrec_print_bot, $medrec_print_bot_bak) if -e $medrec_print_bot;

clear_caches();
my $printout = IBEX::AlgMed::CurrentMeds::Reconciliation::get_med_rec_print(@params);
my $match_text = join(' ', $unit, $route, $sched);
my $match = grep { $_ =~ /\Q$match_text\E/ } @{$printout};
unless(ok($match, 'Found expected non-coded unit, route, and schedule in printout information')) {
  diag("Printout:\n" . Dumper($printout)); 
}

# Add header and footer text and check for it.
my @top_lines = ('This is the medication reconciliation header', 'It is important that you read the following!');
open my $f, '>', $medrec_print_top;
print $f join("\n", @top_lines);
close $f;

my @bot_lines = ('Thank you for reading this document', 'You are a better person for it.');
open my $f, '>', $medrec_print_bot;
print $f join("\n", @bot_lines);
close $f;

clear_caches();
my $printout = IBEX::AlgMed::CurrentMeds::Reconciliation::get_med_rec_print(@params);
foreach(@top_lines) {
  ok(match($_, $printout), "Found header line '$_'");
}
foreach(@bot_lines) {
  ok(match($_, $printout), "Found footer line '$_'");
}

# Now convert entry to have coded results and make sure those work.
my $unit_row  = (grep { $_->{'type'} eq IBEX::AlgMed::MEDICATION_UNIT_TYPE()  }      @{$inserts{'idx'}})[0];
my $route_row = (grep { $_->{'type'} eq IBEX::AlgMed::MEDICATION_ROUTE_TYPE() }      @{$inserts{'idx'}})[0];
my $sched_row = (grep { $_->{'type'} eq IBEX::AlgMed::PRESCRIPTION_SCHEDULE_TYPE() } @{$inserts{'idx'}})[0];

$DB->execute('UPDATE alg SET unit=?, route=?, sched=? WHERE ibex=? AND type=? AND name=?', $unit_row->{'id'}, $route_row->{'id'}, $sched_row->{'id'}, $ibex, IBEX::AlgMed::CURRENT_MEDICATIONS(), $rec_med_name);
clear_caches();
my $printout = IBEX::AlgMed::CurrentMeds::Reconciliation::get_med_rec_print(@params);
my $match_text = join(' ', $unit_row->{'name'}, $route_row->{'name'}, $sched_row->{'name'});
my $match = match($match_text, $printout);
unless(ok($match, 'Found expected coded unit, route, and schedule in printout information')) {
  diag("Printout:\n" . Dumper($printout));     
}

my $match = match($notes, $printout);  
ok($match, 'Found expected notes from active chart line in printout information');

my $match = match($inactive_notes, $printout);  
ok(!$match, 'Did not find notes from inactive chart line in printout information');

# Add an alternate name for this med and make sure it shows up
my $alt_name = 'CM Alt Name.';
$DB->execute('UPDATE alg SET alt_name=? WHERE ibex=? AND type=? AND name=?', $alt_name, $ibex, IBEX::AlgMed::CURRENT_MEDICATIONS(), $rec_med_name);
clear_caches();
my $printout = IBEX::AlgMed::CurrentMeds::Reconciliation::get_med_rec_print(@params);
my $match_text = "$rec_med_name ($alt_name)";
my $match = match($match_text, $printout);  
unless(ok($match, 'Found expected alternate name display in printout information')) {
  diag("Printout:\n" . Dumper($printout));     
}

# Make sure known allergies heading does not appear since the patient does not
# have allergies.
my $match = match('KNOWN ALLERGIES', $printout);  
ok(!$match, 'Did not find "KNOWN ALLERGIES" heading in printout');

# Now add some allergies and make sure those appear (or not) as appropriate.
foreach(
  {
    'ibex'         => $ibex,
    'class'        => 0,
    'cat'          => 0,
    'drug'         => 'd00130',
    'usrchg'       => 0,
    'usr'          => 0,
    'dateadd'      => $dateadd,
    'datechg'      => '',
    'status'       => IBEX::AlgMed::ACTIVE(),
    'site'         => $SITE,
    'name'         => $confirmed_allergy_name,
    'type'         => IBEX::AlgMed::ALLERGIES(),
    'recstat'      => '',
    'unit'         => '',
    'route'        => '',
    'sched'        => '',
    'actionstatus' => IBEX::AlgMed::CONFIRMED(),
  },     
  {
    'ibex'         => $ibex,
    'class'        => 0,
    'cat'          => 0,
    'drug'         => 'd00321',
    'usrchg'       => 0,
    'usr'          => 0,
    'dateadd'      => $dateadd,
    'datechg'      => '',
    'status'       => IBEX::AlgMed::ACTIVE(),
    'site'         => $SITE,
    'name'         => $unconfirmed_allergy_name,
    'type'         => IBEX::AlgMed::ALLERGIES(),
    'recstat'      => '',
    'unit'         => '',
    'route'        => '',
    'sched'        => '',
    'actionstatus' => IBEX::AlgMed::UNCONFIRMED(),
  },  
  {
    'ibex'         => $ibex,
    'class'        => 0,
    'cat'          => 0,
    'drug'         => 'd00395',
    'usrchg'       => 0,
    'usr'          => 0,
    'dateadd'      => $dateadd,
    'datechg'      => '',
    'status'       => IBEX::AlgMed::INACTIVE(),
    'site'         => $SITE,
    'name'         => $inactive_allergy_name,
    'type'         => IBEX::AlgMed::ALLERGIES(),
    'recstat'      => '',
    'unit'         => '',
    'route'        => '',
    'sched'        => '',
    'actionstatus' => IBEX::AlgMed::CONFIRMED(),
  },  
) {
  table_insert('alg', $_);
  push(@{$inserts{'alg'}}, $_);
}

# Make sure known allergies heading now appears after adding allergies for patient
clear_caches();
my $printout = IBEX::AlgMed::CurrentMeds::Reconciliation::get_med_rec_print(@params);
my $match = match('KNOWN ALLERGIES', $printout);  
ok($match, 'Found "KNOWN ALLERGIES" heading in printout now that the patient has allergies');

# Go through each name that should not be appearing in the printout, and make
# sure they really are not appearing.
foreach my $should_not_appear ($unconfirmed_med_name, $inactive_med_name,
  $rejected_med_name, $inactive_allergy_name) {
  my $match = match($should_not_appear, $printout);
  unless(ok(!$match, "Did not find '$should_not_appear' in printout")) {
    diag("Printout:\n" . Dumper($printout));
  }
}

# Go through each name that should be appearing in the printout, and make
# sure they really are appearing.
foreach my $should_appear ($rec_med_name, $not_rec_med_name, $ft_med_name,
  $med_w_recnotes_name, $confirmed_allergy_name, $unconfirmed_allergy_name) {
  if ($should_appear eq $unconfirmed_allergy_name) {
    $should_appear .= ' (Unconfirmed)';
  }
  my $match = match($should_appear, $printout);
  unless(ok($match, "Found '$should_appear' in printout")) {
    diag("Printout:\n" . Dumper($printout));
  }
}

# Now add some meds to the patient and check the headings and content
my $match_text = 'MEDICATIONS GIVEN WHILE IN THE EMERGENCY DEPARTMENT';
ok(!match($match_text, $printout), "Did not find '$match_text' in printout - patient has no given meds");
my $given_medsvc_name  = 'Amoxicillin (As Trihydrate)';
my $ordered_medsvc_name = 'Ibuprofen (As L-Lysine)';
my $ft_medsvc_name = 'Fluffy Puff Marshmallows';
my $ft_medsvc_notes = 'The fluffiest of all marshmallows';
my $ft_medsvc_route = 'BONFIRE!';

push(@{$inserts{'med'}},
  {
    'ibex'          => $ibex,
    'site'          => $SITE,
    'losecs'        => $losecs, 
    'status'        => 'A',
    'type'          => 'M',
    'name'          => '',
    'route'         => '',
    'unit'          => '',
    'schedule'      => '',
    'dose'          => '',
    'med_time'      => '',
    'med_repeat'    => '',
    'med_notes'     => '',
    'med_barcode'   => '',
    'order_for_usr' => 1,
    'order_usr'     => 1,
    'give_usr'      => 2,    
    'give_date'     => $dateadd,
  },
  {
    'ibex'          => $ibex,
    'site'          => $SITE,
    'losecs'        => ($losecs + 1), 
    'status'        => 'A',
    'type'          => 'M',
    'name'          => '',
    'route'         => '',
    'unit'          => '',
    'schedule'      => '',
    'dose'          => '',
    'med_time'      => '',
    'med_repeat'    => '',
    'med_notes'     => '',
    'med_barcode'   => '',
    'order_for_usr' => 1,
    'order_usr'     => 1,
  },
  {
    'ibex'          => $ibex,
    'site'          => $SITE,
    'losecs'        => ($losecs + 2), 
    'status'        => 'A',
    'type'          => 'M',
    'name'          => $ft_medsvc_name,
    'route'         => $ft_medsvc_route,
    'unit'          => '',
    'schedule'      => '',
    'dose'          => '',
    'med_time'      => '',
    'med_repeat'    => '',
    'med_notes'     => $ft_medsvc_notes,
    'med_barcode'   => '',
    'order_for_usr' => 1,
    'order_usr'     => 1,
    'give_date'     => $dateadd,
  },
);

push(@{$inserts{'med_details'}},
  {
    'ibex'             => $ibex,
    'site'             => $SITE,
    'losecs'           => $losecs,
    'entered_dose'     => '',
    'entered_unit'     => '',
    'brand_name'       => 'Amoxil',
    'active_name'      => $given_medsvc_name,
    'drug_route'       => 'Oral',
    'drug_form'        => 'Capsule',
    'drug_strength'    => '500 mg',
    'drug_db_type'     => 'M',
    'active_id'        => '',
    'drug_id'          => '',
    'packaging_id'     => '',
    'drug_category_id' => '',
  },
  {
    'ibex'             => $ibex,
    'site'             => $SITE,
    'losecs'           => ($losecs + 1),
    'entered_dose'     => '',
    'entered_unit'     => '',
    'brand_name'       => 'Motrin',
    'active_name'      => $ordered_medsvc_name,
    'drug_route'       => 'Nasal',
    'drug_form'        => 'Tablet',
    'drug_strength'    => '400 mg',
    'drug_db_type'     => 'M',
    'active_id'        => '',
    'drug_id'          => '',
    'packaging_id'     => '',
    'drug_category_id' => '',
  },
);

foreach my $tbl ('med', 'med_details') {
  foreach my $entry (@{$inserts{$tbl}}) {
    table_insert($tbl, $entry); 
  }
}

my $printout = IBEX::AlgMed::CurrentMeds::Reconciliation::get_med_rec_print(@params);
ok(match($match_text, $printout), "Found '$match_text' in printout now that patient has given meds");
ok(!match('<b>', $printout), "Did not find <b> in printout");
ok(!match('</b>', $printout), "Did not find </b> in printout");
ok(match($given_medsvc_name, $printout), "Found given med '$given_medsvc_name' in printout");
ok(!match($ordered_medsvc_name, $printout), "Did not find ordered med '$ordered_medsvc_name' in printout");
ok(match($ft_medsvc_name, $printout), "Found given FT med '$ft_medsvc_name' in printout");
ok(match($ft_medsvc_notes, $printout), "Found given FT med svc notes '$ft_medsvc_notes' in printout");
ok(match($ft_medsvc_route, $printout), "Found given FT med svc route '$ft_medsvc_route' in printout");
my $match_text = join(' : ', $ft_medsvc_name, $ft_medsvc_notes, $ft_medsvc_route);
ok(match($match_text, $printout), "Found expected FT med svc '$match_text' in printout");

my $match_text = 'Notes from the emergency department';
ok(match($match_text, $printout), "Found '$match_text' in printout");

my $match_text = $rec_med_cmt;
ok(!match($match_text, $printout), "Did not find '$match_text' in printout");

# Add a comment to a med and make sure that appears
clear_caches();
$DB->execute('UPDATE alg SET cmt=? WHERE type=? AND name=? AND ibex=? AND site=?', $rec_med_cmt, IBEX::AlgMed::CURRENT_MEDICATIONS(), $rec_med_name, $ibex, $SITE);
my $printout = IBEX::AlgMed::CurrentMeds::Reconciliation::get_med_rec_print(@params);
ok(match($rec_med_cmt, $printout), "Found med comment '$rec_med_cmt' in printout");

# Add last taken to a med and make sure that appears
clear_caches();
$DB->execute('UPDATE alg SET taken=? WHERE type=? AND name=? AND ibex=? AND site=?', $rec_med_taken, IBEX::AlgMed::CURRENT_MEDICATIONS(), $rec_med_name, $ibex, $SITE);
my $printout = IBEX::AlgMed::CurrentMeds::Reconciliation::get_med_rec_print(@params);
ok(match($rec_med_taken, $printout), "Found med last taken information '$rec_med_taken' in printout");

# Make sure prescriptions header does not initially appear in the printout
my $rx_name = 'Coumadin : Powder For Injection : 5 mg : Intravenous';
my $match_text = 'PRESCRIPTIONS';
ok(!match($match_text, $printout), "Did not find '$match_text' in printout without prescriptions");
my $rx = {
  'ibex' => $ibex,
  'site' => $SITE,
  'usr' => '15',
  'losecs' => $losecs,
  'sysdate' => $dateadd . '00',  
  'name' => $rx_name,
  'drug_cat' => 262,
  'form_id' => '3625',
  'status' => 'A',
  'schedule' => '1X7',
  'unit' => 1,
  'ndc' => '00059032435',
  'drug_id' => 'd00022',
  'form_id' => 0,

  'dispense' => '5',
  'dose' => '1',
};
push(@{$inserts{'trx'}}, $rx);
table_insert('rx', $rx);

my $printout = IBEX::AlgMed::CurrentMeds::Reconciliation::get_med_rec_print(@params);
ok(match($match_text, $printout), "Found '$match_text' in printout with prescriptions");
ok(match($rx_name, $printout), "Found rx '$rx_name' in printout");

# Call _set_reconciliation_notes. TODO: Is this routine actually used anywhere?
my $Recon = IBEX::AlgMed::CurrentMeds::Reconciliation->new({
  'ibex' => $ibex,
  'site' => $SITE,
  'drs'  => $DRS,
  'org'  => $ORG,
});
$Recon->_set_reconciliation_notes();
my $match_text = $notes . "\n" . $opt_id;
is($Recon->{'free_text_note'}, $match_text, '_set_reconciliation_notes() set expected notes');

# Clean up test data
sub cleanup {
  if ($DB) {
    $DB->execute("DELETE FROM alg WHERE site=$SITE AND dateadd='$dateadd'");
    $DB->execute("DELETE FROM trx WHERE site=$SITE AND type=? AND ibex=?", 'P', $ibex);
    foreach my $tbl (keys %inserts) {
      foreach (@{$inserts{$tbl}}) {
        if ($tbl eq 'idx') {
          $DB->execute("DELETE FROM $tbl WHERE site=? AND type=? AND id=?", $_->{'site'}, $_->{'type'}, $_->{'id'});
        } else {
          $DB->execute("DELETE FROM $tbl WHERE site=? AND ibex=?", $_->{'site'}, $_->{'ibex'}); 
        }
      }
    }
  }
  
  if ($chart && @original_lines) {
    open my $chart_fh, '>', $chart;
    print $chart_fh @original_lines;
    close $chart_fh; 
  }
  
  if ($medrec_print_top && -e $medrec_print_top_bak) {
    rename($medrec_print_top_bak, $medrec_print_top);
  }
  
  if ($medrec_print_bot && -e $medrec_print_bot_bak) {
    rename($medrec_print_bot_bak, $medrec_print_bot);
  }
}

sub clear_caches {
  %IBEX::AlgMed::codesets = ();  
  %IBEX::Drug::alg_cache = ();  
}

sub match {
  my ($match_text, $printout) = @_;
  
  return grep { $_ =~ /\Q$match_text\E/ } @{$printout};
}
