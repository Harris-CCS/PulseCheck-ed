use strict;

use Test::More 'no_plan';
use_ok('IBEX::AUTH');
use_ok('IBEX::DB');
use_ok('IBEX::EMR');
use_ok('IBEX::localeconv');
use_ok('IBEX::OrgOptions');
use_ok('IBEX::Patient');
use_ok('IBEX::PatientSummary');
use_ok('IBEX::PostScript');
use_ok('IBEX::Time');
use_ok('IBEX::Utils');
use_ok('TestMethods');

END{ cleanup(1); }
$SIG{INT} = sub { exit; };
$SIG{BREAK} = sub { exit; };
$SIG{TERM} = sub { exit; };

my $DB = IBEX::DB->create();
my $SITE = $IBEX::AUTH::USER_SITE = 255;
my $ROOT = get_root();

my $ibex = IBEX::Time::timestamp();
my $PAT = get_test_patient({'ibex' => $ibex, 'site' => $SITE})->get_all_fields();
delete $PAT->{'complaint'};

my $username = 'IBEX PatientSummary Test';
my $file = $ROOT . '\\temp\\patient_summary_test.txt';
my %inserts;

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
my $recnotes = "I am a doctor, so I must put in some reconciliation notes for this patient.";

my $emr_opts = { 'keep-raw-lines' => 1, 'for_writing' => 1 };
my $EMR = IBEX::EMR->new($SITE, $ibex, $emr_opts);

cleanup();

while (<DATA>) {
  $EMR->add_new_lines( IBEX::EMR::emr_line($_) );
}

foreach my $cs ('medunitcs', 'medroutecs', 'tidcs') {
  set_field('org', "site=$SITE", $cs, $SITE);
}
my $ORG = $DB->select_row('SELECT * FROM org WHERE site=?', $SITE);

my $losecs = IBEX::Time::diff_seconds($ibex) + int(rand(1000));
my $give_time = IBEX::Time::timestamp();
my $dateadd = substr $give_time, 0, 12;

# Patient with no DOB
$PAT->{'dob'} = '';
my @h = IBEX::PatientSummary::patient_summary_header($PAT, $ORG);
check_header(\@h, $PAT);

# Patient with a DOB
$PAT->{'dob'} = '20120627';
my @h = IBEX::PatientSummary::patient_summary_header($PAT, $ORG);
check_header(\@h, $PAT);

# Patient with zero weight
$PAT->{'weight'} = 0;
my @h = IBEX::PatientSummary::patient_summary_header($PAT, $ORG);
check_header(\@h, $PAT);

# Patient with regular weight
$PAT->{'weight'} = 20;
my @h = IBEX::PatientSummary::patient_summary_header($PAT, $ORG);
check_header(\@h, $PAT);

# Patient with estimated weight
$PAT->{'weight'} = -20;
my @h = IBEX::PatientSummary::patient_summary_header($PAT, $ORG);
check_header(\@h, $PAT);

# Test trimming of fields
$PAT->{'ward'} = 'ASLASDFKJAHSDFKLADHFAKLJSDFHA';
$PAT->{'bed'}  = 'SDFLKJGDHSFLUIYE4WIUHSDFKLJSDFLKGJHSDFGJKHSDF';
my @h = IBEX::PatientSummary::patient_summary_header($PAT, $ORG);
check_header(\@h, $PAT);

# Patient with a complaint
$PAT->{'complaint'} = '<IT HURTS REAL BAD>';
my @h = IBEX::PatientSummary::patient_summary_header($PAT, $ORG);
check_header(\@h, $PAT);

# Patient without a complaint
$PAT->{'complaint'} = '';
my @h = IBEX::PatientSummary::patient_summary_header($PAT, $ORG);
check_header(\@h, $PAT);

# Start testing patient_summary.
substr($ORG->{'opts'}, IBEX::OrgOptions::PRINT_SUMMARY(), 1, IBEX::OrgOptions::COST());
my $localeconv = IBEX::localeconv->new();

# Patient is starting off without allergies,
# current meds, medication services, orders, etc., so make sure those headings
# aren't in the output.
my $current_meds_header = 'Current Medications';
my $allergies_header    = 'Medication Allergies';
my $med_svc_header      = 'Department/Medication Service Medications';
my $rx_header           = 'Prescriptions';
my $orders_header       = 'Orders';

my $first_size = $EMR->get_highest_line_number();
$PAT->{'weight'} = 200;
foreach my $ptype ('P', 'C') {
  check_summary(
    [$current_meds_header, $allergies_header, $med_svc_header, $rx_header, $orders_header], $ptype, 1
  );
  check_summary($localeconv->float_value(abs $PAT->{'weight'}), $ptype);
}

my $second_size = $EMR->get_highest_line_number();
cmp_ok($second_size, '>', $first_size, 'Patient summary print wrote something to the chart');
my @lines = @{$EMR->get_emr_lines(22)};
my $last_line = $lines[-1];
like(IBEX::EMR::change_to_emr_line($last_line), qr/\Q|22|ADMIN|SUMMARY PRINT\/FAX|\E/, 'Summary print/fax line written to chart file');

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

# Patient now has various current medications. Check those.
$PAT->{'weight'} = 0;
foreach my $ptype ('P', 'C') {
  check_summary(
    [$current_meds_header, $rec_med_name, $not_rec_med_name, $ft_med_name,
     $non_med_ft_med_name, $med_w_recnotes_name], $ptype
  );
  check_summary(
    [$unconfirmed_med_name, $inactive_med_name, $rejected_med_name], $ptype, 1
  )
}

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

$PAT->{'weight'} = -40;
foreach my $ptype ('P', 'C') {
  my $unconfirmed_match = "$unconfirmed_allergy_name (Unconfirmed)";
  check_summary(
    [($localeconv->float_value(abs $PAT->{'weight'}) . ' (est.)'), $allergies_header, $confirmed_allergy_name, $unconfirmed_match], $ptype);
  check_summary($inactive_allergy_name, $ptype, 1);
}

# Add a diagnosis, make sure it shows up.
my $diagnosis_name = 'Abdominal Pain - Super Severe';
my $rx = {
  'bed' => '',
  'extender' => '0',
  'lmrp' => 'N',
  'mins' => '0',
  'cr' => 'N',
  'rvu' => '.00',
  'cpt' => '',
  'usrchg' => '0',
  'svctype' => '262',
  'amt' => '.00',
  'apc' => '1',
  'trxday' => '0',
  'name' => $diagnosis_name,
  'datechg' => '',
  'service' => '201',
  'riskgreen' => '',
  'type' => 'Q',
  'resident' => '0',
  'nurse' => '0',
  'trxdate' => $dateadd,
  'dept' => 'ED',
  'status' => 'A',
  'losecs' => ($losecs + int(rand(1000))),
  'ward' => 'TREAT',
  'tid' => '',
  'face' => '',
  'thrudate' => '',
  'usr' => '15',
  'alienkey' => '',
  'ibex' => $ibex,
  'lvlpts' => '0',
  'dispense' => '',
  'qty' => '1',
  'losecslink' => '0',
  'riskred' => '',
  'site' => $SITE,
  'doctor' => '0',
  'drextender' => '0',
};
push(@{$inserts{'trx'}}, $rx);
table_insert('trx', $rx);

foreach my $ptype ('P', 'C') {
  check_summary(['Diagnosis', $diagnosis_name], $ptype);
}

# Add various medication services entries and check the output
my $given_medsvc_name  = 'Amoxicillin (As Trihydrate)';
my $ordered_medsvc_name = 'Ibuprofen (As L-Lysine)';
my $ft_medsvc_name = 'Fluffy Puff Marshmallows';
my $ft_medsvc_notes = 'The fluffiest of all marshmallows';
my $ft_medsvc_route = 'BONFIRE!';
my $acknowledged_medsvc_name = 'Nitro-Bid';
my $held_medsvc_name = 'PredniSONE';
my $inactive_medsvc_name = 'Vicodin Tablet';
my $combo_medsvc_name = 'Banana Bag';
my $combo_medsvc_comp_1_name = 'Bananas';
my $combo_medsvc_comp_2_name = 'A Bag';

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
  {
    'ibex'          => $ibex,
    'site'          => $SITE,
    'losecs'        => ($losecs + 3),
    'status'        => 'A',
    'type'          => 'M',
    'name'          => $acknowledged_medsvc_name,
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
    'give_date'     => $dateadd,
    'ack_date'      => $dateadd,
  },
  {
    'ibex'          => $ibex,
    'site'          => $SITE,
    'losecs'        => ($losecs + 4),
    'status'        => 'A',
    'type'          => 'M',
    'name'          => $held_medsvc_name,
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
    'hold_date'     => $dateadd,
  },
  {
    'ibex'          => $ibex,
    'site'          => $SITE,
    'losecs'        => ($losecs + 5),
    'status'        => 'I',
    'type'          => 'M',
    'name'          => $inactive_medsvc_name,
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
    'losecs'        => ($losecs + 6),
    'status'        => 'A',
    'type'          => 'M',
    'name'          => $combo_medsvc_name,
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
  {
    'ibex'             => $ibex,
    'site'             => $SITE,
    'losecs'           => ($losecs + 3),
    'entered_dose'     => '',
    'entered_unit'     => '',
    'brand_name'       => $acknowledged_medsvc_name,
    'active_name'      => $acknowledged_medsvc_name,
    'drug_route'       => 'Rectal',
    'drug_form'        => 'Suppository',
    'drug_strength'    => '40000 G',
    'drug_db_type'     => 'M',
    'active_id'        => '',
    'drug_id'          => '',
    'packaging_id'     => '',
    'drug_category_id' => '',
  },
  {
    'ibex'             => $ibex,
    'site'             => $SITE,
    'losecs'           => ($losecs + 4),
    'entered_dose'     => '',
    'entered_unit'     => '',
    'brand_name'       => $held_medsvc_name,
    'active_name'      => $held_medsvc_name,
    'drug_route'       => 'Ear',
    'drug_form'        => 'mist',
    'drug_strength'    => '1 g/l',
    'drug_db_type'     => 'M',
    'active_id'        => '',
    'drug_id'          => '',
    'packaging_id'     => '',
    'drug_category_id' => '',
  },
  {
    'ibex'             => $ibex,
    'site'             => $SITE,
    'losecs'           => ($losecs + 5),
    'entered_dose'     => '',
    'entered_unit'     => '',
    'brand_name'       => $inactive_medsvc_name,
    'active_name'      => $inactive_medsvc_name,
    'drug_route'       => 'IV',
    'drug_form'        => 'liquid',
    'drug_strength'    => '1 mg/mL',
    'drug_db_type'     => 'M',
    'active_id'        => '',
    'drug_id'          => '',
    'packaging_id'     => '',
    'drug_category_id' => '',
  },
  {
    'ibex'             => $ibex,
    'site'             => $SITE,
    'losecs'           => ($losecs + 6),
    'entered_dose'     => '',
    'entered_unit'     => '',
    'brand_name'       => $combo_medsvc_comp_1_name,
    'active_name'      => $combo_medsvc_comp_1_name,
    'drug_route'       => 'IV',
    'drug_form'        => 'liquid',
    'drug_strength'    => '1 mg/mL',
    'drug_db_type'     => 'M',
    'active_id'        => '',
    'drug_id'          => '',
    'packaging_id'     => '',
    'drug_category_id' => '',
  },
  {
    'ibex'             => $ibex,
    'site'             => $SITE,
    'losecs'           => ($losecs + 6),
    'entered_dose'     => '',
    'entered_unit'     => '',
    'brand_name'       => $combo_medsvc_comp_2_name,
    'active_name'      => $combo_medsvc_comp_2_name,
    'drug_route'       => 'IV',
    'drug_form'        => 'liquid',
    'drug_strength'    => '1 mg/mL',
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

foreach my $ptype ('P', 'C') {
  my @status_matches = ('Held', 'Acknowledged', 'Given', 'Ordered');
  if ($ptype ne 'P') {
    $_ = "Status:$_" foreach @status_matches;
  }
  check_summary(
    [@status_matches, $med_svc_header, $given_medsvc_name, $ordered_medsvc_name,
     $ft_medsvc_name, $acknowledged_medsvc_name, $held_medsvc_name,
     $combo_medsvc_name, $combo_medsvc_comp_1_name, $combo_medsvc_comp_2_name,
    ], $ptype);
  check_summary($inactive_medsvc_name, $ptype, 1);
}

# Add a prescription and check the output
my $rx_name = 'Coumadin : Powder For Injection : 5 mg : Intravenous';
my $rx = {
	'ibex'        => $ibex,
	'site'        => $SITE,
	'usr'         => 15,
	'losecs'      => $losecs,
	'sysdate'     => $dateadd.'00',
	'chgdate'     => '',
	'status'      => 'A',
	'ndc'         => '00059032435',
	'name'        => $rx_name,
	'form_id'     => 3625,
	'drug_id'     => 'd00022',
	'drug_cat'    => 262,
	'dose'        => 2,
	'unit'        => 'mg',
	'schedule'    => '1X7',
	'dispense'    => 5,
	'substitute'  => 'N',
	'refills'     => 0,
	'notes'       => '',
	'short_notes' => '',
	'opt_notes'   => '',
};
my $rx2_name = 'Acetaminophen : Liquid : 12 L : Intravenous';
my $rx2 = {
	'ibex'        => $ibex,
	'site'        => $SITE,
	'usr'         => 15,
	'losecs'      => ($losecs + int(rand(10000))),
	'sysdate'     => $dateadd.'00',
	'chgdate'     => '',
	'status'      => 'A',
	'ndc'         => '00059032435',
	'name'        => $rx_name,
	'form_id'     => 3625,
	'drug_id'     => 'd00023',
	'drug_cat'    => 263,
	'dose'        => 'NO_BUENO',
	'unit'        => 'mg',
	'schedule'    => 'Forevs',
	'dispense'    => 'ZOMG_WTF',
	'substitute'  => 'N',
	'refills'     => 0,
	'notes'       => '',
	'short_notes' => '',
	'opt_notes'   => '',
};
foreach ($rx, $rx2) {
  push(@{$inserts{'rrx'}}, $_);
  table_insert('rx', $_);
}

# Need to clear out %INC for lib47 and bring lib47 back in so we can use
# words_from_numbers here. Awesome.
delete $INC{'lib47.ibx'};
require_ok('lib47.ibx');

foreach ($rx, $rx2) {
  my $name_match = (split(' : ', $_->{'name'}))[0];
  my $dispense_words = words_from_numbers($_->{'dispense'});
  my $dispense_match = $_->{'dispense'};
  if ($dispense_words) {
    $dispense_match .= " ($dispense_words)";
  }
  my $qty_words = words_from_numbers($_->{'qty'});
  my $qty_match = $_->{'qty'};
  if ($qty_words) {
    $qty_match .= " ($qty_words)";
  }
  foreach my $ptype ('P', 'C') {
    check_summary([$rx_header, $name_match, $dispense_match, $qty_match], $ptype);
  }
}

# Now add some orders and check that output
my $order_should_not_appear_name = 'Endovasc repair of abdominal aortic aneurysm';
my $order_should_not_appear = {
  'bed' => '',
  'extender' => '0',
  'lmrp' => 'N',
  'mins' => '0',
  'cr' => 'N',
  'rvu' => '.00',
  'cpt' => '',
  'usrchg' => '0',
  'svctype' => '262',
  'amt' => '2.00',
  'apc' => '1',
  'trxday' => '0',
  'name' => $order_should_not_appear_name,
  'datechg' => '',
  'service' => '220',
  'riskgreen' => '',
  'type' => 'Q',
  'resident' => '0',
  'nurse' => '0',
  'trxdate' => $dateadd,
  'dept' => 'ED',
  'status' => 'A',
  'losecs' => ($losecs + int(rand(10000))),
  'ward' => 'TREAT',
  'tid' => '1X7',
  'face' => 'P',
  'thrudate' => '',
  'usr' => '15',
  'alienkey' => '0006T',
  'ibex' => $ibex,
  'lvlpts' => '0',
  'dispense' => '5',
  'qty' => '2',
  'losecslink' => '0',
  'riskred' => '',
  'site' => $SITE,
  'doctor' => '0',
  'drextender' => '0',
};

my $order_should_appear_name = 'BRNCHSC BRUSHING/PROTECTED BRUSHINGS';
my $order_should_appear = {
  'bed' => '',
  'extender' => '0',
  'lmrp' => 'N',
  'mins' => '0',
  'cr' => 'N',
  'rvu' => '.00',
  'cpt' => '',
  'usrchg' => '0',
  'svctype' => '262',
  'amt' => '5.00',
  'apc' => '1',
  'trxday' => '0',
  'name' => $order_should_appear_name,
  'datechg' => '',
  'service' => '210',
  'riskgreen' => '',
  'type' => 'Q',
  'resident' => '0',
  'nurse' => '0',
  'trxdate' => $dateadd,
  'dept' => 'ED',
  'status' => 'A',
  'losecs' => ($losecs + int(rand(10000))),
  'ward' => 'TREAT',
  'tid' => '1X7',
  'face' => 'P',
  'thrudate' => '',
  'usr' => '15',
  'alienkey' => '0005T',
  'ibex' => $ibex,
  'lvlpts' => '0',
  'dispense' => '5',
  'qty' => '2',
  'losecslink' => '0',
  'riskred' => '',
  'site' => $SITE,
  'doctor' => '0',
  'drextender' => '0',
};

my $no_amount_order_name = 'ANES INVG PLSTC RPR CL LIP';
my $no_amount_order = {
  'bed' => '',
  'extender' => '0',
  'lmrp' => 'N',
  'mins' => '0',
  'cr' => 'N',
  'rvu' => '.00',
  'cpt' => '',
  'usrchg' => '0',
  'svctype' => '262',
  'amt' => '.00',
  'apc' => '1',
  'trxday' => '0',
  'name' => $no_amount_order_name,
  'datechg' => '',
  'service' => '210',
  'riskgreen' => '',
  'type' => 'Q',
  'resident' => '0',
  'nurse' => '0',
  'trxdate' => $dateadd,
  'dept' => 'ED',
  'status' => 'A',
  'losecs' => ($losecs + int(rand(10000))),
  'ward' => 'TREAT',
  'tid' => '1X7',
  'face' => 'P',
  'thrudate' => '',
  'usr' => '15',
  'alienkey' => '0001T',
  'ibex' => $ibex,
  'lvlpts' => '0',
  'dispense' => '5',
  'qty' => '2',
  'losecslink' => '0',
  'riskred' => '',
  'site' => $SITE,
  'doctor' => '0',
  'drextender' => '0',
};

my $credited_order_name = 'Delivery of high power, magnetic pulse';
my $credited_order = {
  'bed' => '',
  'extender' => '0',
  'lmrp' => 'N',
  'mins' => '0',
  'cr' => 'Y',
  'rvu' => '.00',
  'cpt' => '',
  'usrchg' => '0',
  'svctype' => '262',
  'amt' => '8.00',
  'apc' => '1',
  'trxday' => '0',
  'name' => $credited_order_name,
  'datechg' => '',
  'service' => '210',
  'riskgreen' => '',
  'type' => 'Q',
  'resident' => '0',
  'nurse' => '0',
  'trxdate' => $dateadd,
  'dept' => 'ED',
  'status' => 'A',
  'losecs' => ($losecs + int(rand(10000))),
  'ward' => 'TREAT',
  'tid' => '1X7',
  'face' => 'P',
  'thrudate' => '',
  'usr' => '15',
  'alienkey' => '0004T',
  'ibex' => $ibex,
  'lvlpts' => '0',
  'dispense' => '5',
  'qty' => '2',
  'losecslink' => '0',
  'riskred' => '',
  'site' => $SITE,
  'doctor' => '0',
  'drextender' => '0',
};

my $pro_order_name_1 = 'UNLIS PX LARX';
my $pro_order_1 = {
  'bed' => '',
  'extender' => '0',
  'lmrp' => 'N',
  'mins' => '0',
  'cr' => 'Y',
  'rvu' => '.00',
  'cpt' => '',
  'usrchg' => '0',
  'svctype' => '262',
  'amt' => '3.00',
  'apc' => '1',
  'trxday' => '0',
  'name' => $pro_order_name_1,
  'datechg' => '',
  'service' => '300',
  'riskgreen' => '',
  'type' => 'Q',
  'resident' => '0',
  'nurse' => '0',
  'trxdate' => $dateadd,
  'dept' => 'ED',
  'status' => 'A',
  'losecs' => ($losecs + int(rand(10000))),
  'ward' => 'TREAT',
  'tid' => '1X7',
  'face' => 'P',
  'thrudate' => '',
  'usr' => '15',
  'alienkey' => '0003T',
  'ibex' => $ibex,
  'lvlpts' => '0',
  'dispense' => '5',
  'qty' => '1',
  'losecslink' => '0',
  'riskred' => '',
  'site' => $SITE,
  'doctor' => '0',
  'drextender' => '0',
};

my $pro_order_name_2 = 'Cervicography';
my $pro_order_2 = {
  'bed' => '',
  'extender' => '0',
  'lmrp' => 'N',
  'mins' => '0',
  'cr' => 'Y',
  'rvu' => '.00',
  'cpt' => '',
  'usrchg' => '0',
  'svctype' => '262',
  'amt' => '3.00',
  'apc' => '1',
  'trxday' => '0',
  'name' => $pro_order_name_2,
  'datechg' => '',
  'service' => '301',
  'riskgreen' => '',
  'type' => 'Q',
  'resident' => '0',
  'nurse' => '0',
  'trxdate' => $dateadd,
  'dept' => 'ED',
  'status' => 'A',
  'losecs' => ($losecs + int(rand(10000))),
  'ward' => 'TREAT',
  'tid' => '1X7',
  'face' => 'P',
  'thrudate' => '',
  'usr' => '15',
  'alienkey' => '0002T',
  'ibex' => $ibex,
  'lvlpts' => '0',
  'dispense' => '5',
  'qty' => '1',
  'losecslink' => '0',
  'riskred' => '',
  'site' => $SITE,
  'doctor' => '0',
  'drextender' => '0',
};

my @orders = ($order_should_not_appear, $order_should_appear, $no_amount_order, $credited_order, $pro_order_1, $pro_order_2);
foreach(@orders) {
  table_insert('trx', $_);
  push(@{$inserts{'trx'}}, $_);
}

foreach my $ptype ('P', 'C') {
  foreach my $summary_type (IBEX::OrgOptions::COST(), IBEX::OrgOptions::SERVICE_CODE()) {
    my $match_header;
    if ($ptype eq 'P') {
      $match_header = ($summary_type eq IBEX::OrgOptions::COST() ? 'Order Name' : 'Orders:');
    } else {
      $match_header = ($summary_type eq IBEX::OrgOptions::COST() ? 'Orders:'    : 'Order:');
    }
    my (@name_matches, @name_no_matches);
    foreach(@orders) {
      my $name = $_->{'name'};
      my $substr_pos = ($summary_type eq IBEX::OrgOptions::COST() ? 49 : 59);
      $substr_pos -= 9 if ($_->{'cr'} eq 'Y');
      $name = substr($name, 0, $substr_pos);
      $name .= ' *CREDIT*' if ($_->{'cr'} eq 'Y');
      my @names;
      if (length($name) > 48 && $ptype eq 'C') {
        push(@names, substr($name, 0, 48), substr($name, 49));
      } else {
        @names = ($name);
      }
      if ($summary_type eq IBEX::OrgOptions::COST()) {
        if ($_->{'service'} == 210 && $_->{'amt'} > 0) {
          push(@name_matches, @names);
        } else {
          push(@name_no_matches, @names);
        }
      } else {
        push(@name_matches, @names);
      }
    }
    substr($ORG->{'opts'}, IBEX::OrgOptions::PRINT_SUMMARY(), 1, $summary_type);
    check_summary([$match_header, @name_matches], $ptype);
    if (@name_no_matches) {
      check_summary(\@name_no_matches, $ptype, 1);
    }
    
    # Check order math if necessary
    if ($summary_type eq IBEX::OrgOptions::COST()) {
      my @cost_orders = grep { $_->{'service'} == 210 && $_->{'amt'} > 0 } @orders;
      my $total;
      my @cost_matches;
      foreach(@cost_orders) {
        my $val = ($_->{'amt'} * $_->{'qty'});
        $val = $val * -1 if ($_->{'cr'} eq 'Y');
        $total += $val;
        push(@cost_matches, $localeconv->currency_from_value($val));
      }
      my $fmt = ($total > 0) ? '$%0.2f' : '-$%0.2f';
      $total = sprintf($fmt, abs($total));
      check_summary([$total, @cost_matches], $ptype);
      
    # Otherwise look for service codes
    } else {
      my @matches = map { $_->{'alienkey'} } @orders;
      check_summary(['Pro ICD', @matches], $ptype);
    }
  }
}

# TODO: Actually check vitals display values

sub check_header {
  my ($h, $PAT) = @_;

  my %pat = %{$PAT};
  my $psPAT = \%pat;
  my $localeconv = IBEX::localeconv->new();

  my @months = IBEX::Time::abbrev_months();
  my $TDATE = $months[ substr($psPAT->{'ibex'}, 4, 2) - 1 ] . ' ' . substr($psPAT->{'ibex'}, 6, 2) . ' ' . substr($psPAT->{'ibex'}, 0, 4);
  my $DOB = ($psPAT->{'dob'} =~ /\S/) ? IBEX::Time::date2str($psPAT->{'dob'}, 1) : '';
  my $WEIGHT = ($psPAT->{'weight'} == 0.0) ? " " : $localeconv->float_value(abs $psPAT->{'weight'});
  $WEIGHT .= ' (est.)' if ($psPAT->{'weight'} < 0.0);

  my $drs = $DB->select_row('SELECT first,last FROM drs WHERE num=? AND site=?',$psPAT->{'doctor'}, $psPAT->{'site'});
  $psPAT->{'doctor'} = $drs->{'first'} . ' ' . $drs->{'last'};

  my $patient = IBEX::Patient->new({'ibex' => $psPAT, 'site' => $ORG});
  my $name = $patient->get_name({'truncate' => 1});
  my $bed = substr($psPAT->{'ward'} . ' ' . $psPAT->{'bed'}, 0, 29);

  ok((grep { /Patient: \Q$name/ }      @{$h}), "Found expected name '$name' in header");
  ok((grep { /Triage Date: \Q$TDATE/ } @{$h}), "Found expected triage date '$TDATE' in header");
  ok((grep { /Weight: \Q$WEIGHT/ }     @{$h}), "Found expected weight '$WEIGHT' in header");
  ok((grep { /DOB: \Q$DOB/ }           @{$h}), "Found expected DOB '$DOB' in header");
  ok((grep { /Bed: \Q$bed/ }           @{$h}), "Found expected bed '$bed' in header");
  ok((grep { /Complaint: \Q$psPAT->{'complaint'}/ } @{$h}), "Found expected complaint '$psPAT->{'complaint'}' in header");

  return;
}

sub check_summary {
  my ($match, $ptype, $negate) = @_;
  
  IBEX::PatientSummary::patient_summary($PAT, $ORG, $username, $file, $ptype);
  open my $summary, '<', $file;
  my @lines = <$summary>;
  close $summary;
  
  my %matched;
  $match = [$match] unless (ref $match eq ref []);
  foreach my $val (@{$match}) {
    next unless $val =~ /\S/;
    $val = IBEX::PostScript::escape($val) if ($ptype eq 'P');
    $matched{$val} = 0;
  }
  
  return unless %matched;
  
  my $match_str = '(' . join('|', map { quotemeta($_) } keys %matched) . ')';
  foreach(@lines) {
    if (/$match_str/) {
      my @matches = ($_ =~ /$match_str/g);
      @matched{@matches} = ((1) x @matches);
    }
    last if !grep { $_ == 0 } values %matched;
  }
  
  my $failures = 0;
  foreach my $match_text (sort { lc $a cmp lc $b } keys %matched) {
    my $found_match = $matched{$match_text};
    my $match_type = 'Found';
    if ($negate) {
      $found_match = !$found_match;
      $match_type = 'Did not find';
    }
    
    my $summary_type = substr($ORG->{'opts'}, IBEX::OrgOptions::PRINT_SUMMARY(), 1);
    unless(ok($found_match, "$match_type '$match_text' in patient summary type '$ptype' output with print summary '$summary_type'")) {
      $failures++;
    }
  }
  if ($failures) {
    diag("Summary content:");
    diag(join('', @lines));
  }
}

sub cleanup {
  unlink $file if ($file && -e $file);
  if ($DB) {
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
}

__DATA__
20100629133542:2542:|1|TRIAGE|ADMISSION|^sTRANSPORT:^TRIAGEHEADER5=Carried&^sDEPT:^TRIAGEHEADER10=Emergency&^sBED:^TRIAGEHEADER11=WAIT
20100629133542:2542:|1|TRIAGE|PATIENT|^sNAME:=Test, Alg7&^sTIME OF GREET:=&^sTIME OF CALL IN:=&^sLANGUAGE:=English&^sAdmissions:=Kidney Stone Protocol&^sMedications:=No meds&^sLatex allergy:=Maybe&^sDomestic Violence:=Other&^sLanguage Barrier:=Blind&^sIsolation:=TB&^sProtocols:=Bed Acknowledged&^sCash:=Not Applicable&^sPATIENT HAS WITHDRAWN CONSENT:=Y
20100629133542:2542:::I|1|TRIAGE|PATIENT|^sIBEX NUMBER:=20100629133542
20100629133542:2542|10|FLOWSHEET|VITAL SIGNS|BP^PULSE^RESP^TEMP^PAIN^O2 SAT^TIME
20100728092814:3249|5|ADMIN|CHART VIEW|
20100728092823:3249|9|ADMIN|PATIENT DATA CHANGE|^s=Gender: other
20100728092824:3249|5|ADMIN|CHART VIEW|
20100728092833:3249:::::::::::20100728092827|201|EKG INTERPRETATION|12 LEAD EKG INTERPRETATION|^D=12 lead EKG interpreted by ED Physician&^D=Compared with previous EKG
20120306204449:2542::::b322::::::53251747:20120301204440|11|FLOWSHEET||200/100^^^^^^3/1/2012 20:44
20120306204449:2542::::b322::::::53251747:20120301204440|11|FLOWSHEET ATTRIBUTES||(Sitting Down)^^^^^^
20120307070330:2542|10|FLOWSHEET|MPIS Total Score|Total Score
20120307070338:2542::::df61::::::53288876:20120307070331|11|FLOWSHEET||^^^^^^3/7/2012 07:03^50
20120307070338:2542::::df61::::::53288876:20120307070331|11|FLOWSHEET ATTRIBUTES||(Sitting Down)^^^^^^^
20121022060356:2542::::7960::::::73067294:20121022055459|11|FLOWSHEET||190/50^15^53^2^5^6^10/22/2012 05:54^
20121022060356:2542::::7960::::::73067294:20121022055459|11|FLOWSHEET ATTRIBUTES||(Sitting Down)^(Neck)^(Mouth)^(A)^^on Room Air^^
20120307070357:2542|11|FLOWSHEET SHENANIGANS|WTF|IS THIS?!
20120307070358:2542:::I:2b85::::::53251735:20120306204431|11|FLOWSHEET||190/70^^^^^^3/6/2012 20:44
20120307070358:2542:::I:2b85::::::53251735:20120306204431|11|FLOWSHEET ATTRIBUTES||(Sitting Down)^^^^^^
20121022060404:2542::::984f::::::73067302:20121022060357|11|FLOWSHEET||^^45^^^^10/22/2012 06:03^
20121022060404:2542::::984f::::::73067302:20121022060357|11|FLOWSHEET ATTRIBUTES||^^^^^^^
