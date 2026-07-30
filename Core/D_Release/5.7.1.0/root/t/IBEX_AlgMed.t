# Tests the IBEX::AlgMed package. Performs all it's work on the test site 255

use strict;
use Test::More 'no_plan';
use Test::Exception;

BEGIN {
  use_ok('Data::Dumper');
  use_ok('HTML::Template');
  use_ok('IBEX::Drs');
  use_ok('IBEX::AlgMed');
  use_ok('IBEX::DB');
  use_ok('IBEX::EMR');
  use_ok('JSON');
  use_ok('TestMethods');
  use_ok('Win32::ODBC');
  require_ok('lib34.ibx');
};

END{ cleanup(); }
$SIG{INT} = sub { exit; };
$SIG{BREAK} = sub { exit; };
$SIG{TERM} = sub { exit; };

use constant {
  FDB       => TestMethods::FDB_DRUG_DB_TYPE(),
  FREE_TEXT => IBEX::AlgMed::FREE_TEXT(),
  MULTUM    => TestMethods::MULTUM_DRUG_DB_TYPE(),
};

# Clear flag to skip interface tests, which can take a while to run.
my $run_interface_tests = 1;

# Set flag to run tests all the way through, instead of exiting at the first
# instance of a failed test that will cause other tests to fail.
my $debugging = 0;

my $DB = IBEX::DB->create();
ok($DB, "Got database");

our $SITE = 255;
our $PICKLIST_CS = 254;
my $IBEX        = '21000101010105';
my $IBEX_HST    = '20990101010105';
my $DATE        = substr($IBEX, 0, 12);
my $MEDREC      = '75937508';
my $ACCTNUM     = '0123948';
my $ACCTNUM_HST = '023984123';
my $PERSON      = '89123k9a';
my $PERSON_HST  = 'masd342';
my $MED_LOSECS  = 135;
my $ccd_confirmation = 'AOM';

my ($alg_med, %DRS);

my $EMR = IBEX::EMR->new($SITE, $IBEX);
#our $chart_file = IBEX::CHART::get_chart_file($SITE, $IBEX);
our $chart_file = $EMR->{'emr_file'};
open my $c, '<', $chart_file;
our @chart_lines = <$c>;
close $c;
open my $c, '>', $chart_file;
close $c;

my $EMR_HST = IBEX::EMR->new($SITE, $IBEX_HST);
#our $hst_chart_file = IBEX::CHART::get_chart_file($SITE, $IBEX_HST);
our $hst_chart_file = $EMR_HST->{'emr_file'};
open my $c, '<', $hst_chart_file;
our @hst_chart_lines = <$c>;
close $c;

my %ORG = %{$DB->select_row("SELECT * FROM org WHERE site=?", $SITE)};
my @additional_fields = qw(medunitcs medroutecs tidcs rxalert);
delete $ORG{$_} foreach(@additional_fields);

# Disable auto-confirm
substr($ORG{'opts'}, IBEX::OrgOptions::AUTO_CONFIRM_EXT_CM(), 1, IBEX::OrgOptions::AUTO_CONFIRM());

# Enable accepting of coded allergies
substr($ORG{'opts'}, IBEX::OrgOptions::ACCEPT_CODED_ALG(), 1, IBEX::OrgOptions::YES());

# Set allergy component entry mode to single drug
# TODO: Test both single- and multi-component entry modes
substr($ORG{'opts'}, IBEX::OrgOptions::ALG_COMPONENT_ENTRY(), 1, IBEX::OrgOptions::ENTERED_DRUG());

# TODO: Test with CCD on and off.
set_field('org', "site=$SITE", 'opts',   $ORG{'opts'});
set_field('org', "site=$SITE", 'gothie', 'Y');
set_field('idx', "site=$SITE", 'site',   '0');

# Create the test patient
# The first patient from any site will do - just get all the item names
my %PAT = %{$DB->select_row("SELECT * FROM pat WHERE site=1")};
$PAT{'ibex'} = $IBEX;
$PAT{'medrec'} = $MEDREC;
$PAT{'acctnum'} = $ACCTNUM;
$PAT{'person'} = $PERSON;
$PAT{'site'} = $SITE;
$PAT{'lname'} = 'Test';
$PAT{'fname'} = 'Alg_med';
$PAT{'mname'} = '';
$PAT{'ccd_confirmation'} = $ccd_confirmation;
$DB->execute("INSERT INTO pat (".join(",",keys %PAT).") VALUES ('".join("','",values %PAT)."')");

my %HST = %{$DB->select_row("SELECT * FROM hst WHERE site=1")};
$HST{'ibex'} = $IBEX_HST;
$HST{'medrec'} = $MEDREC;
$HST{'acctnum'} = $ACCTNUM_HST;
$HST{'person'} = $PERSON_HST;
$HST{'site'} = $SITE;
$HST{'lname'} = 'Test';
$HST{'fname'} = 'Alg_med';
$HST{'mname'} = '';
$HST{'ccd_confirmation'} = $ccd_confirmation;
$DB->execute("INSERT INTO hst (".join(",",keys %HST).") VALUES ('".join("','",values %HST)."')");

our (%defaults, %inserts, %checklist) = ();
our $drug_db_type = drug_db_info();

set_insert_data();
setup_test_data();

my $tmpl = HTML::Template->new(
  filename => "$ORG{'root'}\\root\\ibex1s.tmpl",
  die_on_bad_params => 0,
  loop_context_vars => 1
);

foreach ( 'ibex', 'org', 'drs', 'site' ) {
  my %parms = (
    'template' => $tmpl,
    'ibex'     => $IBEX,
    'org'      => \%ORG,
    'drs'      => \%DRS,
    'site'     => $SITE
  );
  delete $parms{$_};
  eval { $alg_med = IBEX::AlgMed->new(\%parms); };
  ok( ( $@ =~ /$_/ ), "Check for missing '$_' - OK" );
}

eval {$alg_med = IBEX::AlgMed->new(
  'template'      => $tmpl,
  'ibex'          => $IBEX,
  'org'           => \%ORG,
  'drs'           => \%DRS,
  'site'          => $SITE,
  'rx_hold_check' => 1,
  'medrec'        => $MEDREC,
  'target'        => IBEX::AlgMed::ALLERGIES(),
); };
ok ( $alg_med, 'All required parms OK' );
ok ( $@ !~ /\S/, "Check for no fatal - OK" );

my %parms = (
  'template' => $tmpl,
  'ibex'     => $IBEX,
  'org'      => \%ORG,
  'drs'      => \%DRS,
  'site'     => $SITE,
  'target'   => IBEX::AlgMed::ALLERGIES_MEDICATIONS(),
);

foreach(@additional_fields) {
  delete $ORG{$_};
  eval { $alg_med = IBEX::AlgMed->new(%parms); };
  ok ( !$@, "lives on missing necessary '$_'");
  $ORG{$_} = $SITE unless ($_ eq 'rxalert');
}
delete $parms{'target'};

my $best_match = IBEX::AlgMed::_best_match ( 'MATCH', ['AAA','BBB','CCC'] );
ok ( ! $best_match, 'Nothing returned from _best_match - OK' );
my $best_match = IBEX::AlgMed::_best_match ( 'MATCH CHECK', ['AAA','MATCH OTHER', 'MATCH CHECK','CCC'] );
is ( $best_match, 'MATCH CHECK', "_best_match found 'MATCH CHECK' - OK" );
my $best_match = IBEX::AlgMed::_best_match ( 'MATCH CHECK', ['AAA','MATCH OTHER', 'MATCH CHECK LONGER','CCC'] );
is ( $best_match, 'MATCH CHECK LONGER', "_best_match found 'MATCH CHECK LONGER' - OK" );
my $best_match = IBEX::AlgMed::_best_match ( 'MATCH CHECK', ['AAA','MATCH OTHER', 'MATCH CHECK LONGER','MARCH CHECK LONGER WITH MORE', 'CCC'] );
is ( $best_match, 'MATCH CHECK LONGER', "_best_match found 'MATCH CHECK LONGER' - OK" );
my $best_match = IBEX::AlgMed::_best_match ( 'MATCH BAD', ['AAA','MATCH OTHER', 'MATCH CHECK LONGER','MARCH CHECK LONGER WITH MORE', 'CCC'] );
is ( $best_match, 'MATCH OTHER', "_best_match found 'MATCH OTHER' - OK" );
my $class_1_name = ($drug_db_type eq MULTUM ? 'PENICILLINS AND RELATED DRUGS CLASSIFICATION' : 'Beta Lactam Antibiotic');
my $cat_1_name   = ($drug_db_type eq MULTUM ? 'Carbapenems' : 'Ubidecarenone Analogues');
$DB->execute('INSERT INTO ibex..alg_picklist (site,class,cat,alg_name,alg_drug_id,alt_name) VALUES (?,?,?,?,?,?)',
             $PICKLIST_CS, 0, 1, $cat_1_name, '', 'cat_1' );
my @class_cat_check_tests = (
  { 'step' => 'class / no name',
    'info' => { 'db' => $DB, 'pl_site' => $SITE, 'class' => 1 },
    'exp'  => { 'name' => $class_1_name, 'entered_name' => '', 'obs_wname' => '' },
  },
  { 'step' => 'class / valid name',
    'info' => { 'db' => $DB, 'pl_site' => $SITE, 'class' => 1, 'name' => $class_1_name },
    'exp'  => { 'name' => $class_1_name, 'entered_name' => '', 'obs_wname' => '' },
  },
  { 'step' => 'class / bad name',
    'info' => { 'db' => $DB, 'pl_site' => $SITE, 'class' => 1, 'name' => 'bad class' },
    'exp'  => { 'name' => $class_1_name, 'entered_name' => 'bad class', 'obs_wname' => 'bad class' },
  },
  { 'step' => 'cat / no name',
    'info' => { 'db' => $DB, 'pl_site' => $SITE, 'cat' => 1 },
    'exp'  => { 'name' => $cat_1_name, 'entered_name' => '', 'obs_wname' => '' },
  },
  { 'step' => 'cat / valid name',
    'info' => { 'db' => $DB, 'pl_site' => $SITE, 'cat' => 1, 'name' => $cat_1_name },
    'exp'  => { 'name' => $cat_1_name, 'entered_name' => '', 'obs_wname' => '' },
  },
  { 'step' => 'cat / bad name',
    'info' => { 'db' => $DB, 'pl_site' => $SITE, 'cat' => 1, 'name' => 'bad cat' },
    'exp'  => { 'name' => $cat_1_name, 'entered_name' => 'bad cat', 'obs_wname' => 'bad cat' },
  },
  { 'step' => 'cat / alt name / no code share / no alt_name',
    'info' => { 'db' => $DB, 'pl_site' => $SITE, 'cat' => 1, 'name' => 'cat_1', 'org' => { 'algpicklistcs' => 255 } },
    'exp'  => { 'name' => $cat_1_name, 'entered_name' => 'cat_1', 'obs_wname' => 'cat_1', 'alt_name' => '' },
  },
  { 'step' => 'cat / alt name / with code share / alt_name',
    'info' => { 'db' => $DB, 'pl_site' => $PICKLIST_CS, 'cat' => 1, 'name' => 'cat_1', 'org' => { 'algpicklistcs' => 254 } },
    'exp'  => { 'name' => $cat_1_name, 'entered_name' => 'cat_1', 'obs_wname' => '', 'alt_name' => 'cat_1'  },
  },
);
for ( @class_cat_check_tests ) {
  my $info = $_->{'info'};
  my $exp  = $_->{'exp'};
  IBEX::AlgMed::_class_cat_check( $info );
  is ( $info->{'name'},               $exp->{'name'},            "_class_cat_check: $_->{'step'} - 'name' OK" );
  is ( $info->{'entered_name'} || '', $exp->{'entered_name'},    "_class_cat_check: $_->{'step'} - 'entered_name' OK" );
  is ( $info->{'obs_wname'} || '',    $exp->{'obs_wname'},       "_class_cat_check: $_->{'step'} - 'obs_wname' OK" );
  is ( $info->{'alt_wname'} || '',    $exp->{'alt_wname'} || '', "_class_cat_check: $_->{'step'} - 'alt_wname' OK" );
}

my $ndc_1      = $drug_db_type eq MULTUM ? '01981020661' : '19810079803';
my $alg_drug_1 = $drug_db_type eq MULTUM ? 'd05583'      : 'L000386';
my $name_1_med = $drug_db_type eq MULTUM ? 'Comtrex Cold & Cough' : 'Comtrex tablet';
my $name_1_alg = $drug_db_type eq MULTUM ? 'Comtrex Cold & Cough' : 'Comtrex tablet';
my $base_name  = $drug_db_type eq MULTUM ? 'APAP/dextromethorphan/phenylephrine' : 'dextromethorphan Hbr/pseudoephedrine HCl/acetaminophen/chlorpheniramine';
$DB->execute('DELETE FROM ibex..alg_picklist WHERE site IN (?,?)', $SITE, $PICKLIST_CS);
$DB->execute('INSERT INTO ibex..alg_picklist (site,class,cat,alg_name,alg_drug_id,alt_name) VALUES (?,?,?,?,?,?)',
             $PICKLIST_CS, 0, 0, $name_1_alg, $alg_drug_1, 'alg_1' );
$DB->execute('DELETE FROM ibex..med_picklist WHERE site IN (?,?)', $SITE, $PICKLIST_CS);
$DB->execute('INSERT INTO ibex..med_picklist (site,brand,ndc,alt_name) VALUES (?,?,?,?)',
             $PICKLIST_CS, $name_1_med, $ndc_1, 'med_1' );            
my @name_brand_check_tests = (
  { 'step'  => 'Current_meds / brand / no code share',
    'info'  => { 'db' => $DB, 'type' => 'M', 'ndc' => $ndc_1, 'name' => $name_1_med, 'org' => { 'currentmedspicklistcs' => 255 } },
    'parms' => { 'name_field' => 'name', 'id_field' => 'drug', 'entered_field' => 'entered_name' },
    'exp'   => { 'name' => $name_1_med, 'entered_name' => '', 'obs_wname' => '', 'alt_name' => '' },
  },
  { 'step'  => 'Current_meds / brand / code share',
    'info'  => { 'db' => $DB, 'type' => 'M', 'ndc' => $ndc_1, 'name' => $name_1_med, 'org' => { 'currentmedspicklistcs' => 254 } },
    'parms' => { 'name_field' => 'name', 'id_field' => 'drug', 'entered_field' => 'entered_name' },
    'exp'   => { 'name' => $name_1_med, 'entered_name' => '', 'obs_wname' => '', 'alt_name' => '' },
  },
  { 'step'  => 'Current_meds / alt_name (no match) / no code share',
    'info'  => { 'db' => $DB, 'type' => 'M', 'ndc' => $ndc_1, 'name' => 'med_1', 'org' => { 'currentmedspicklistcs' => 255 } },
    'parms' => { 'name_field' => 'name', 'id_field' => 'drug', 'entered_field' => 'entered_name' },
    'exp'   => { 'name' => $name_1_med, 'entered_name' => 'med_1', 'obs_wname' => 'med_1', 'alt_name' => '' },
  },
  { 'step'  => 'Current_meds / alt_name (exists) / code share',
    'info'  => { 'db' => $DB, 'type' => 'M', 'ndc' => $ndc_1, 'name' => 'med_1', 'org' => { 'currentmedspicklistcs' => 254 } },
    'parms' => { 'name_field' => 'name', 'id_field' => 'drug', 'entered_field' => 'entered_name' },
    'exp'   => { 'name' => $name_1_med, 'entered_name' => 'med_1', 'obs_wname' => '', 'alt_name' => 'med_1' },
  },
  { 'step'  => 'Current_meds / bad name / no code share',
    'info'  => { 'db' => $DB, 'type' => 'M', 'ndc' => $ndc_1, 'name' => 'bad_1', 'org' => { 'currentmedspicklistcs' => 255 } },
    'parms' => { 'name_field' => 'name', 'id_field' => 'drug', 'entered_field' => 'entered_name' },
    'exp'   => { 'name' => $name_1_med, 'entered_name' => 'bad_1', 'obs_wname' => 'bad_1', 'alt_name' => '' },
  },
  { 'step'  => 'Current_meds / bad name / code share',
    'info'  => { 'db' => $DB, 'type' => 'M', 'ndc' => $ndc_1, 'name' => 'bad_1', 'org' => { 'currentmedspicklistcs' => 254 } },
    'parms' => { 'name_field' => 'name', 'id_field' => 'drug', 'entered_field' => 'entered_name' },
    'exp'   => { 'name' => $name_1_med, 'entered_name' => 'bad_1', 'obs_wname' => 'bad_1', 'alt_name' => '' },
  },
  { 'step'  => 'Allergies / ndc / alg_name / no code share',
    'info'  => { 'db' => $DB, 'type' => 'A', 'ndc' => $ndc_1, 'name' => $name_1_alg, 'org' => { 'currentmedspicklistcs' => 255 } },
    'parms' => { 'name_field' => 'name', 'id_field' => 'alg_drug_id', 'entered_field' => 'entered_name' },
    'exp'   => { 'name' => $name_1_med, 'entered_name' => '', 'obs_wname' => '', 'alt_name' => '' },
  },
  { 'step'  => 'Allergies / ndc / alg_name / code share',
    'info'  => { 'db' => $DB, 'type' => 'A', 'ndc' => $ndc_1, 'name' => $name_1_alg, 'org' => { 'currentmedspicklistcs' => 254 } },
    'parms' => { 'name_field' => 'name', 'id_field' => 'alg_drug_id', 'entered_field' => 'entered_name' },
    'exp'   => { 'name' => $name_1_alg, 'entered_name' => '', 'obs_wname' => '', 'alt_name' => '' },
  },
  { 'step'  => 'Allergies / ndc / alt_name (no match) / no code share',
    'info'  => { 'db' => $DB, 'type' => 'A', 'ndc' => $ndc_1, 'name' => 'alg_1', 'org' => { 'algpicklistcs' => 255 } },
    'parms' => { 'name_field' => 'name', 'id_field' => 'alg_drug_id', 'entered_field' => 'entered_name' },
    'exp'   => { 'name' => $name_1_med, 'entered_name' => 'alg_1', 'obs_wname' => 'alg_1', 'alt_name' => '' },
  },
  { 'step'  => 'Allergies / ndc / alt_name (exists) / code share',
    'info'  => { 'db' => $DB, 'type' => 'A', 'ndc' => $ndc_1, 'name' => 'alg_1', 'org' => { 'algpicklistcs' => 254 } },
    'parms' => { 'name_field' => 'name', 'id_field' => 'alg_drug_id', 'entered_field' => 'entered_name' },
    'exp'   => { 'name' => $name_1_alg, 'entered_name' => 'alg_1', 'obs_wname' => '', 'alt_name' => 'alg_1' },
  },
  { 'step'  => 'Allergies / ndc / alt_name (no match) / no code share',
    'info'  => { 'db' => $DB, 'type' => 'A', 'ndc' => $ndc_1, 'name' => 'alg_1', 'org' => { 'algpicklistcs' => 255 } },
    'parms' => { 'name_field' => 'name', 'id_field' => 'alg_drug_id', 'entered_field' => 'entered_name' },
    'exp'   => { 'name' => $name_1_med, 'entered_name' => 'alg_1', 'obs_wname' => 'alg_1', 'alt_name' => '' },
  },
  { 'step'  => 'Allergies / ndc / alt_name (exists) / code share',
    'info'  => { 'db' => $DB, 'type' => 'A', 'ndc' => $ndc_1, 'name' => 'alg_1', 'org' => { 'algpicklistcs' => 254 } },
    'parms' => { 'name_field' => 'name', 'id_field' => 'alg_drug_id', 'entered_field' => 'entered_name' },
    'exp'   => { 'name' => $name_1_alg, 'entered_name' => 'alg_1', 'obs_wname' => '', 'alt_name' => 'alg_1' },
  },
  { 'step'  => 'Allergies / ndc / bad name / no code share',
    'info'  => { 'db' => $DB, 'type' => 'A', 'ndc' => $ndc_1, 'name' => 'bad_1', 'org' => { 'algpicklistcs' => 255 } },
    'parms' => { 'name_field' => 'name', 'id_field' => 'alg_drug_id', 'entered_field' => 'entered_name' },
    'exp'   => { 'name' => $name_1_med, 'entered_name' => 'bad_1', 'obs_wname' => 'bad_1', 'alt_name' => '' },
  },
  { 'step'  => 'Allergies / ndc / bad name / code share',
    'info'  => { 'db' => $DB, 'type' => 'A', 'ndc' => $ndc_1, 'name' => 'bad_1', 'org' => { 'algpicklistcs' => 254 } },
    'parms' => { 'name_field' => 'name', 'id_field' => 'alg_drug_id', 'entered_field' => 'entered_name' },
    'exp'   => { 'name' => $name_1_alg, 'entered_name' => 'bad_1', 'obs_wname' => 'bad_1', 'alt_name' => '' },
  },
  { 'step'  => 'Allergies / alg_drug_id / alg_name / no code share',
    'info'  => { 'db' => $DB, 'type' => 'A', 'alg_drug_id' => $alg_drug_1, 'name' => $name_1_alg, 'org' => { 'algpicklistcs' => 255 } },
    'parms' => { 'name_field' => 'name', 'id_field' => 'alg_drug_id', 'entered_field' => 'entered_name' },
    'exp'   => { 'name' => $name_1_med, 'entered_name' => '', 'obs_wname' => '', 'alt_name' => '' },
  },
  { 'step'  => 'Allergies / alg_drug_id / alg_name / code share',
    'info'  => { 'db' => $DB, 'type' => 'A', 'alg_drug_id' => $alg_drug_1, 'name' => $name_1_alg, 'org' => { 'algpicklistcs' => 254 } },
    'parms' => { 'name_field' => 'name', 'id_field' => 'alg_drug_id', 'entered_field' => 'entered_name' },
    'exp'   => { 'name' => $name_1_alg, 'entered_name' => '', 'obs_wname' => '', 'alt_name' => '' },
  },
  { 'step'  => 'Allergies / alg_drug_id / alt_name  (no match) / no code share',
    'info'  => { 'db' => $DB, 'type' => 'A', 'alg_drug_id' => $alg_drug_1, 'name' => 'alg_1', 'org' => { 'algpicklistcs' => 255 } },
    'parms' => { 'name_field' => 'name', 'id_field' => 'alg_drug_id', 'entered_field' => 'entered_name' },
    'exp'   => { 'name' => $base_name, 'entered_name' => 'alg_1', 'obs_wname' => 'alg_1', 'alt_name' => '' },
  },
  { 'step'  => 'Allergies / alg_drug_id / alt_name (exists) / code share',
    'info'  => { 'db' => $DB, 'type' => 'A', 'alg_drug_id' => $alg_drug_1, 'name' => 'alg_1', 'org' => { 'algpicklistcs' => 254 } },
    'parms' => { 'name_field' => 'name', 'id_field' => 'alg_drug_id', 'entered_field' => 'entered_name' },
    'exp'   => { 'name' => $name_1_alg, 'entered_name' => 'alg_1', 'obs_wname' => '', 'alt_name' => 'alg_1' },
  },
  { 'step'  => 'Allergies / alg_drug_id / bad name (use alt_name) with parent / no code share',
    'info'  => { 'db' => $DB, 'type' => 'A', 'alg_drug_id' => $alg_drug_1, 'name' => 'alg_1', 'parent_name' => 'fake', 'org' => { 'algpicklistcs' => 255 } },
    'parms' => { 'name_field' => 'name', 'id_field' => 'alg_drug_id', 'entered_field' => 'entered_name' },
    'exp'   => { 'name' => $base_name, 'entered_name' => 'alg_1', 'obs_wname' => 'alg_1', 'alt_name' => '' },
  },
  { 'step'  => 'Allergies / alg_drug_id / bad name (use alt_name) with parent / code share',
    'info'  => { 'db' => $DB, 'type' => 'A', 'alg_drug_id' => $alg_drug_1, 'name' => 'alg_1', 'parent_name' => 'fake', 'org' => { 'algpicklistcs' => 254 } },
    'parms' => { 'name_field' => 'name', 'id_field' => 'alg_drug_id', 'entered_field' => 'entered_name' },
    'exp'   => { 'name' => $base_name, 'entered_name' => 'alg_1', 'obs_wname' => 'alg_1', 'alt_name' => '' },
  },
  { 'step'  => 'Allergies / ndc / parent_name / no code share',
    'info'  => { 'db' => $DB, 'type' => 'A', 'ndc' => $ndc_1, 'parent_name' => $name_1_alg, 'org' => { 'currentmedspicklistcs' => 255 } },
    'parms' => { 'name_field' => 'parent_name', 'id_field' => 'parent_id', 'entered_field' => 'entered_parent_name' },
    'exp'   => { 'parent_name' => $name_1_med, 'entered_parent_name' => '', 'obs_wname' => '', 'alt_name' => '' },
  },
  { 'step'  => 'Allergies / ndc / parent_name / code share',
    'info'  => { 'db' => $DB, 'type' => 'A', 'ndc' => $ndc_1, 'parent_name' => $name_1_alg, 'org' => { 'currentmedspicklistcs' => 254 } },
    'parms' => { 'name_field' => 'parent_name', 'id_field' => 'parent_id', 'entered_field' => 'entered_parent_name' },
    'exp'   => { 'parent_name' => $name_1_alg, 'entered_parent_name' => '', 'obs_wname' => '', 'alt_name' => '' },
  },
  { 'step'  => 'Allergies / ndc / parent alt_name (no match) / no code share',
    'info'  => { 'db' => $DB, 'type' => 'A', 'ndc' => $ndc_1, 'parent_name' => 'alg_1', 'org' => { 'algpicklistcs' => 255 } },
    'parms' => { 'name_field' => 'parent_name', 'id_field' => 'parent_id', 'entered_field' => 'entered_parent_name' },
    'exp'   => { 'parent_name' => $name_1_med, 'entered_parent_name' => 'alg_1', 'obs_wname' => 'alg_1', 'alt_name' => '' },
  },
  { 'step'  => 'Allergies / ndc / parent alt_name (exists) / code share',
    'info'  => { 'db' => $DB, 'type' => 'A', 'ndc' => $ndc_1, 'parent_name' => 'alg_1', 'org' => { 'algpicklistcs' => 254 } },
    'parms' => { 'name_field' => 'parent_name', 'id_field' => 'parent_id', 'entered_field' => 'entered_parent_name' },
    'exp'   => { 'parent_name' => $name_1_alg, 'entered_parent_name' => 'alg_1', 'obs_wname' => '', 'alt_name' => 'alg_1' },
  },
);
for ( @name_brand_check_tests ) {
  my $info  = $_->{'info'};
  my $parms = $_->{'parms'};
  my $exp   = $_->{'exp'};
  IBEX::AlgMed::_name_brand_check( $info, $parms->{'name_field'}, $parms->{'id_field'}, $parms->{'entered_field'} );
  for my $key ( keys %{$exp} ) {
    is ( lc $info->{$key} || '', lc $exp->{$key}, "_name_brand_check: $_->{'step'} - '$key' OK" );
  }
}


my $convert_name = ($drug_db_type eq MULTUM ? 'Comtrex Allergy Sinus' : 'Comtrex tablet');
my @convert_tests = (
  { 'step'  => 'Med rxcui',
    'in'    => { 'type' => 'M',
                 'rxcui' => ($drug_db_type eq MULTUM ? 1251930 : 237277), 'name' => $convert_name,
                 'site'  => $SITE, 'org' => \%ORG, 'db' => $DB, 'from_adt' => 1 },
    'check' => { 'rxcui' => ($drug_db_type eq MULTUM ? 1251930 : 237277),
                 'name' => $convert_name, 'ndc' => ($drug_db_type eq MULTUM ?  '19810077420' : '19810079803' ) }
  },
  { 'step'  => 'Med ndc',
    'in'    => { 'type' => 'M',
                 'ndc' => ($drug_db_type eq MULTUM ? '19810077420' : '19810079803'), 'name' => $convert_name,
                 'site'  => $SITE, 'org' => \%ORG, 'db' => $DB, 'from_adt' => 1 },
    'check' => { 'rxcui' => ($drug_db_type eq MULTUM ? 1251930 : 237277),
                 'name' => $convert_name, 'entered_name' => '', 'form_id' => ($drug_db_type eq MULTUM ? 4656 : 904) }
  },
  { 'step'  => 'Med ndc (bad name)',
    'in'    => { 'type' => 'M',
                 'ndc' => ($drug_db_type eq MULTUM ? '19810077420' : '19810079803'), 'name' => 'Comtrex Bad',
                 'site'  => $SITE, 'org' => \%ORG, 'db' => $DB, 'from_adt' => 1 },
    'check' => { 'rxcui' => ($drug_db_type eq MULTUM ? 1251930 : 237277),
                 'name' => $convert_name, 'entered_name' => 'Comtrex Bad', 'form_id' => ($drug_db_type eq MULTUM ? 4656 : 904) }
  },
  { 'step'  => 'Med ndc (bad code)',
    'in'    => { 'type' => 'M',
                 'ndc' => 'ABCDEFGHIJK', 'name' => $convert_name,
                 'site'  => $SITE, 'org' => \%ORG, 'db' => $DB, 'from_adt' => 1 },
    'check' => { 'ndc' => '', 'drug' => 'ft' }
  },
  { 'step'  => 'Med form_id',
    'in'    => { 'type' => 'M',
                 'form_id' => ($drug_db_type eq MULTUM ? 4656 : 904), 'name' => $convert_name,
                 'site'  => $SITE, 'org' => \%ORG, 'db' => $DB, 'from_adt' => 1 },
    'check' => { 'rxcui' => ($drug_db_type eq MULTUM ? 1251930 : 237277),
                 'name' => $convert_name, 'entered_name' => '',
                 'form_id' => ($drug_db_type eq MULTUM ? 4656 : 904), 'drug' => ($drug_db_type eq MULTUM ? 'd03320' : 'R01048962') }
  },
  { 'step'  => 'Med form_id (bad name)',
    'in'    => { 'type' => 'M',
                 'form_id' => ($drug_db_type eq MULTUM ? 4656 : 904), 'name' => 'Comtrex Bad',
                 'site'  => $SITE, 'org' => \%ORG, 'db' => $DB, 'from_adt' => 1 },
    'check' => { 'rxcui' => ($drug_db_type eq MULTUM ? 1251930 : 237277),
                 'name' => ($drug_db_type eq MULTUM ? 'Comtrex Allergy Sinus' : $convert_name), 'entered_name' => 'Comtrex Bad',
                 'form_id' => ($drug_db_type eq MULTUM ? 4656 : 904), 'drug' => ($drug_db_type eq MULTUM ? 'd03320' : 'R01048962') }
  },
  { 'step'  => 'Med form_id (horrible name)',
    'in'    => { 'type' => 'M',
                 'form_id' => ($drug_db_type eq MULTUM ? 4656 : 904), 'name' => 'Horribly Bad',
                 'site'  => $SITE, 'org' => \%ORG, 'db' => $DB, 'from_adt' => 1 },
    'check' => { 'rxcui' => ($drug_db_type eq MULTUM ? 1251930 : 237277),
                 'name' => ($drug_db_type eq MULTUM ? 'acetaminophen/chlorpheniramine maleate/pseudoephedrine hydrochloride' : 'dextromethorphan hbr/pseudoephedrine hcl/acetaminophen/chlorpheniramine'),
                 'entered_name' => 'Horribly Bad',
                 'form_id' => ($drug_db_type eq MULTUM ? 4656 : 904), 'drug' => ($drug_db_type eq MULTUM ? 'd03320' : 'R01048962') }
  },
  { 'step'  => 'Med drug',
    'in'    => { 'type' => 'M',
                 'drug' => ($drug_db_type eq MULTUM ? 'd03320' : 'R01048962'), 'name' => $convert_name,
                 'site'  => $SITE, 'org' => \%ORG, 'db' => $DB, 'from_adt' => 1 },
    'check' => { 'rxcui' => ($drug_db_type eq MULTUM ? 689765 : 689580), 'name' => $convert_name,
                 'form_id' => 0,  'drug' => ($drug_db_type eq MULTUM ? 'd03320' : 'R01048962'), 'alg_drug_id' => ($drug_db_type eq MULTUM ? 'd03320' : 'L000386') }
  },
  
  { 'step'  => 'Alg rxcui',
    'in'    => { 'type' => 'A',
                 'rxcui' => ($drug_db_type eq MULTUM ? 1251930 : 237277), 'name' => $convert_name,
                 'site'  => $SITE, 'org' => \%ORG, 'db' => $DB, 'from_adt' => 1 },
    'check' => { 'name' => $convert_name, 'ndc' => ($drug_db_type eq MULTUM ? '19810077420' : '19810079803') }
  },
  { 'step'  => 'Alg bad rxcui',
    'in'    => { 'type' => 'A',
                 'rxcui' => ($drug_db_type eq MULTUM ? -1 : -1), 'name' => $convert_name,
                 'site'  => $SITE, 'org' => \%ORG, 'db' => $DB, 'from_adt' => 1 },
    'check' => { 'rxcui' => ($drug_db_type eq MULTUM ? 0 : 0), 'name' => $convert_name, 'drug' => 'ft' }
  },
  { 'step'  => 'Alg parent rxcui w/o component',
    'in'    => { 'type' => 'A',
                 'parent_rxcui' => ($drug_db_type eq MULTUM ? 1251930 : 237277), 'parent_name' => $convert_name,
                 'site'  => $SITE, 'org' => \%ORG, 'db' => $DB, 'from_adt' => 1 },
    'check' => { 'parent_rxcui' => 0, 'rxcui' => 0,
                 'parent_name' => $convert_name, 'ndc' => '', 'form_id' => 0, 'parent_id' => '', 'drug' => 'ft', }
  },
  { 'step'  => 'Alg component rxcui',
    'in'    => { 'type' => 'A',
                 'rxcui' =>  161, 'name' => ($drug_db_type eq MULTUM ? 'acetaminophen' : 'Acetaminophen'),
                 'site'  => $SITE, 'org' => \%ORG, 'db' => $DB, 'from_adt' => 1 },
    'check' => { 'rxcui' => ($drug_db_type eq MULTUM ? 161 : 161),
                 'name' => ($drug_db_type eq MULTUM ? 'acetaminophen' : 'Acetaminophen'), 'alg_drug_id' => ($drug_db_type eq MULTUM ? 'd00049' : '001605') }
  },
  { 'step'  => 'Alg component alg_drug_id',
    'in'    => { 'type' => 'A',
                 'alg_drug_id' => ($drug_db_type eq MULTUM ? 'd00049' : 'L001866'), 'name' => ($drug_db_type eq MULTUM ? 'acetaminophen' : 'Acetaminophen'),
                 'site'  => $SITE, 'org' => \%ORG, 'db' => $DB, 'from_adt' => 1 },
    'check' => { 'rxcui' => ($drug_db_type eq MULTUM ? 161 : 161),
                 'name' => ($drug_db_type eq MULTUM ? 'acetaminophen' : 'Acetaminophen'), 'alg_drug_id' => ($drug_db_type eq MULTUM ? 'd00049' : 'L001866') }
  },
  { 'step'  => 'Alg ndc',
    'in'    => { 'type' => 'A',
                 'ndc' => ($drug_db_type eq MULTUM ? '19810077420' : '19810079803'), 'name' => $convert_name,
                 'site'  => $SITE, 'org' => \%ORG, 'db' => $DB, 'from_adt' => 1 },
    'check' => { 'rxcui' => ($drug_db_type eq MULTUM ? 1251930 : 237277),
                 'name' => $convert_name, 'form_id' => ($drug_db_type eq MULTUM ? 4656 : 904) }
  },
  { 'step'  => 'Parent/Alg rxcui',
    'in'    => { 'type' => 'A',
                 'rxcui' => 161, 'name' => ($drug_db_type eq MULTUM ? 'acetaminophen' : 'Acetaminophen'),
                 'parent_rxcui' => ($drug_db_type eq MULTUM ? 1251930 : 237277), 'parent_name' => $convert_name,
                 'site'  => $SITE, 'org' => \%ORG, 'db' => $DB, 'from_adt' => 1 
                },
    'check' => { 'rxcui' => ($drug_db_type eq MULTUM ? 161 : 161),
                 'name' => ($drug_db_type eq MULTUM ? 'acetaminophen' : 'Acetaminophen'), 'alg_drug_id' => ($drug_db_type eq MULTUM ? 'd00049' : '001605'),
                 'ndc' => ($drug_db_type eq MULTUM ? '19810077420' : '19810079803'),  'entered_parent_name' => undef, 'parent_name' => $convert_name,
                 'med_name' => ($drug_db_type eq MULTUM ? 'Comtrex Allergy Sinus' : 'Comtrex'), 'med_drug_id' =>  ($drug_db_type eq MULTUM ? 'd03320' : 'G00048021'),
                 'form_id' => ($drug_db_type eq MULTUM ? 4656 : 904), 'parent_id' => ($drug_db_type eq MULTUM ? 'd03320' : 'L000386') },
  },
  { 'step'  => 'Alg component (bad name) alg_drug_id',
    'in'    => { 'type' => 'A',
                 'name' => ($drug_db_type eq MULTUM ? 'acetaminophen bad' : 'Acetaminophen bad'), 'alg_drug_id' => ($drug_db_type eq MULTUM ? 'd00049' : 'L001866'),
                 'site'  => $SITE, 'org' => \%ORG, 'db' => $DB, 'from_adt' => 1
               },
    'check' => { 'rxcui' => ($drug_db_type eq MULTUM ? 161 : 161),
                 'name' => ($drug_db_type eq MULTUM ? 'Acetaminophen' : 'acetaminophen'), 'alg_drug_id' => ($drug_db_type eq MULTUM ? 'd00049' : 'L001866'),
                 'entered_name' => ($drug_db_type eq MULTUM ? 'acetaminophen bad' : 'Acetaminophen bad') },
  },
  
  { 'step'  => 'Alg Parent/component alg_drug_id(bad name) - 1',
    'in'    => { 'type' => 'A',
                 'ndc' => ($drug_db_type eq MULTUM ? '19810077420' : '19810079803'), 'parent_name' => $convert_name,
                 'name' => ($drug_db_type eq MULTUM ? 'Acetaminophen bad' : 'Acetaminophen bad'), 'alg_drug_id' => ($drug_db_type eq MULTUM ? 'd00049' : 'L001866'),
                 'site'  => $SITE, 'org' => \%ORG, 'db' => $DB, 'from_adt' => 1
               },
    'check' => { 'parent_rxcui' => ($drug_db_type eq MULTUM ? 1251930 : 237277 ), 'rxcui' => 161,
                 'name' => ($drug_db_type eq MULTUM ? 'Acetaminophen' : 'acetaminophen'), 'alg_drug_id' => ($drug_db_type eq MULTUM ? 'd00049' : 'L001866'),
                 'ndc' => ($drug_db_type eq MULTUM ? '19810077420' : '19810079803'),
                 'parent_name' => ($drug_db_type eq MULTUM ? 'Comtrex Allergy Sinus' : 'Comtrex tablet'),
                 'name' => 'Acetaminophen', 'entered_name' => 'Acetaminophen bad'
               },
  },
  { 'step'  => 'Alg Parent/component alg_drug_id(bad name) - 2',
    'in'    => { 'type' => 'A',
                 'ndc' => ($drug_db_type eq MULTUM ? '19810077420' : '19810079803'), 'parent_name' => $convert_name,
                 'name' => ($drug_db_type eq MULTUM ? 'Pseudoephedrine bad' : 'guaifenesin bad'), 'alg_drug_id' => ($drug_db_type eq MULTUM ? 'd00769' : '001653'),
                 'site'  => $SITE, 'org' => \%ORG, 'db' => $DB, 'from_adt' => 1
               },
    'check' => { 'parent_rxcui' => ($drug_db_type eq MULTUM ? 1251930 : 237277), 'rxcui' => ($drug_db_type eq MULTUM ? 8896 : 102490),
                 'name' => ($drug_db_type eq MULTUM ? 'Pseudoephedrine' : 'dextromethorphan Hbr'), 'alg_drug_id' => ($drug_db_type eq MULTUM ? 'd00769' : '001653'),
                 'ndc' => ($drug_db_type eq MULTUM ? '19810077420' : '19810079803'), 'drug' => ($drug_db_type eq MULTUM ? 'd03320' : 'R01048962'),
                 'parent_name' => ($drug_db_type eq MULTUM ? 'Comtrex Allergy Sinus' : 'Comtrex tablet'), 'parent_id' => ($drug_db_type eq MULTUM ? 'd03320' : 'L000386'),
                 'entered_name' => ($drug_db_type eq MULTUM ? 'Pseudoephedrine bad' : 'guaifenesin bad' ),
               },
  },
  
  { 'step'  => 'Alg Parent(bad name)/component alg_drug_id - 1',
    'in'    => { 'type' => 'A',
                 'ndc' => ($drug_db_type eq MULTUM ? '19810077420' : '19810079803'), 'parent_name' => 'Comtrex bad',
                 'name' => ($drug_db_type eq MULTUM ? 'Acetaminophen' : 'Acetaminophen'), 'alg_drug_id' => ($drug_db_type eq MULTUM ? 'd00049' : 'L001866'),
                 'site'  => $SITE, 'org' => \%ORG, 'db' => $DB, 'from_adt' => 1
               },
    'check' => { 'parent_rxcui' => ($drug_db_type eq MULTUM ? 1251930 : 237277), 'rxcui' => ($drug_db_type eq MULTUM ? 161 : 161),
                 'name' => ($drug_db_type eq MULTUM ? 'Acetaminophen' : 'Acetaminophen'), 'alg_drug_id' => ($drug_db_type eq MULTUM ? 'd00049' : 'L001866'),
                 'ndc' => ($drug_db_type eq MULTUM ? '19810077420' : '19810079803'),
                 'parent_name' => ($drug_db_type eq MULTUM ? 'Comtrex Allergy Sinus' : 'Comtrex tablet'),
                 'entered_parent_name' => 'Comtrex bad'
               },
  },
  { 'step'  => 'Alg Parent(bad name)/component alg_drug_id - 2',
    'in'    => { 'type' => 'A',
                 'ndc' => ($drug_db_type eq MULTUM ? '19810077420' : '19810079803'), 'parent_name' => 'Comtrex bad',
                 'name' => ($drug_db_type eq MULTUM ? 'Pseudoephedrine bad' : 'guaifenesin bad'), 'alg_drug_id' => ($drug_db_type eq MULTUM ? 'd00769' : 'L002091'),
                 'site'  => $SITE, 'org' => \%ORG, 'db' => $DB, 'from_adt' => 1
               },
    'check' => { 'parent_rxcui' => ($drug_db_type eq MULTUM ? 1251930 : 237277), 'rxcui' => ($drug_db_type eq MULTUM ? 8896 : 8896),
                 'name' => ($drug_db_type eq MULTUM ? 'Pseudoephedrine' : 'pseudoephedrine HCl'), 'alg_drug_id' => ($drug_db_type eq MULTUM ? 'd00769' : 'L002091'),
                 'ndc' => ($drug_db_type eq MULTUM ? '19810077420' : '19810079803'),
                 'parent_name' => ($drug_db_type eq MULTUM ? 'Comtrex Allergy Sinus' : 'Comtrex tablet' ),
                 'entered_parent_name' => 'Comtrex bad'
               },
  },
  { 'step'  => 'Alg Parent/component alg_drug_id(not a component) - ',
    'in'    => { 'type' => 'A',
                 'ndc' => ($drug_db_type eq MULTUM ? '19810077420' : '19810079803'), 'parent_name' => $convert_name,
                 'name' => ($drug_db_type eq MULTUM ? 'guaifenesin' : 'guaifenesin'), 'alg_drug_id' => ($drug_db_type eq MULTUM ? 'd00797' :  'L000271'),
                 'site'  => $SITE, 'org' => \%ORG, 'db' => $DB, 'from_adt' => 1
               },
    'check' => { 'parent_rxcui' => 0, 'rxcui' => ($drug_db_type eq MULTUM ? 5032 : 5032),
                 'name' => ($drug_db_type eq MULTUM ? 'guaifenesin' : 'guaifenesin'), 'alg_drug_id' => ($drug_db_type eq MULTUM ? 'd00797' : 'L000271'), 'entered_name' => '',
                 'ndc' => '', 'form_id' => '0', 'drug' => '', 'parent_name' => '', 'parent_id' => '',
               },
  },
 
  { 'step'  => "Clobberin' Time",
     'in'    => { 'type' => 'A',
                 'class' => 89, 'cat' => 130, 'drug' => ($drug_db_type eq MULTUM ? 'd01288' : 'R05246207'), 'name'     => "Clobberin' Time",
                 'site'  => $SITE, 'org' => \%ORG, 'db' => $DB, 'from_adt' => 1
               },
    'check' => { 'rxcui' => ($drug_db_type eq MULTUM ? 654128 : 2590),
                 'name' => ($drug_db_type eq MULTUM ? 'Clobetasol topical' : 'clobetasol propionate'), 'drug' => ($drug_db_type eq MULTUM ? 'd01288' : 'R05246207'),
                 'entered_name' => "Clobberin' Time", 'alg_drug_id' => ($drug_db_type eq MULTUM ? 'd01288' : 'L003327'),
               },               
  },
);
for my $test ( @convert_tests ) {
  my %args  = %{$test->{'in'}};
  my %check = %{$test->{'check'}};
  IBEX::AlgMed::convert_alg_info( \%args );
  for ( keys %check ) {
    is ( lc "$args{$_}", lc "$check{$_}", "convert_alg_info for '$test->{'step'}' return of '$_' - OK" );
  }
}

# Check Rx hold checks
my $hold_start = 'HOLD_START_DATE';
my $rxhold = $ORG{'root'} . '\\temp\\rxhold';
unlink($rxhold) if (-e $rxhold);
foreach my $check ('rx_hold_check', 'rx_hold_check_only') {
  foreach my $file_exists(1, 0) {
    if ($file_exists) {
      open my $hold, '>', $rxhold;
      print $hold $hold_start;
      close $hold;
    } else {
      unlink($rxhold) if (-e $rxhold);
    }
    foreach my $check_type(1, 2) {
      $parms{$check} = $check_type;
      foreach my $target(IBEX::AlgMed::ALLERGIES(), IBEX::AlgMed::ALLERGIES_MEDICATIONS_GIVEN()) {
        $parms{'target'} = $target;
        my $out = redirect_stdout();
        my $alg_med = IBEX::AlgMed->new(%parms);
        if ($file_exists && $target ne IBEX::AlgMed::ALLERGIES_MEDICATIONS_GIVEN()) {
          like(${$out}, qr/\Q$hold_start/, "Found expected Rx hold check message");
        }
      }
    }
  }
  delete $parms{'target'};
  delete $parms{$check};
}

$parms{'checklist'} = \%checklist;
eval { $alg_med = IBEX::AlgMed->new(%parms); };
ok ( $alg_med, "Check required 'code share' items in 'org' - OK".$@ );
ok ( $@ !~ /\S/, "Check for no fatal - OK" );
isa_ok($alg_med->{'db'}, 'IBEX::DB', 'ibex DB handle created when not provided and');

# Indirect drugd() testing
my @expected_interactions = grep { $_->{'algreact'} } (@{$inserts{'alg'}}, @{$inserts{'hie_alg'}});
my %reactions;
foreach my $drug (keys(%{$alg_med->{'algreact'}})) {
  foreach my $name (keys(%{$alg_med->{'algreact'}->{$drug}})) {
    push(@{$reactions{$name}}, $drug);
  }
}
foreach(@expected_interactions) {
  my %data = %{$_};
  set_db_specific_values(\%data);
  my $name = $data{'name'};
  ok($reactions{$name}, "Found expected reaction with '$name'");
}

# Direct algreact testing
my %category_drug = (
  'ibex'     => $IBEX,
  'class'    => '203',
  'cat'      => '30',
  'drug'     => '0',
  'usrchg'   => '0',
  'usr'      => '0',
  'dateadd'  => $DATE,
  'status'   => 'A',
  'site'     => $SITE,
  'name'     => 'Barbiturates',
  'type'     => IBEX::AlgMed::ALLERGIES(),
  'actionstatus' => IBEX::AlgMed::CONFIRMED(),
);
my %structured_drug = (
  'ibex'     => $IBEX,
  'class'    => '117',
  'cat'      => '162',
  'drug'     => 'd10101',
  'usrchg'   => '0',
  'usr'      => '0',
  'dateadd'  => $DATE,
  'status'   => 'A',
  'site'     => $SITE,
  'name'     => 'Drisdol',
  'type'     => IBEX::AlgMed::ALLERGIES(),
  'actionstatus' => IBEX::AlgMed::CONFIRMED(),
);

my @blanks = qw(cmt multi unit route sched dose taken recstat recnotes datechg);
@category_drug{@blanks} = (('') x @blanks);
@structured_drug{@blanks} = (('') x @blanks);
table_insert('alg', \%category_drug);
table_insert('alg', \%structured_drug);

my %algmed_params = (
  'template'      => $tmpl,
  'ibex'          => $IBEX,
  'org'           => \%ORG,
  'drs'           => \%DRS,
  'site'          => $SITE,
  'rx_hold_check' => 1,
  'medrec'        => $MEDREC,
  'target'        => 'E',
  'checklist'     => \%checklist,
);

$alg_med = IBEX::AlgMed->new(%algmed_params);
ok($alg_med->{'algreact'}->{$structured_drug{'drug'}}->{$structured_drug{'name'}}, "Got reaction with properly-formatted (0 drug value) category drug");
$DB->execute("UPDATE alg SET drug=' ' WHERE ibex=? AND site=? AND type=? AND name=?", $IBEX, $SITE, IBEX::AlgMed::ALLERGIES(), $category_drug{'name'});
$alg_med = IBEX::AlgMed->new(%algmed_params);
ok($alg_med->{'algreact'}->{$structured_drug{'drug'}}->{$structured_drug{'name'}}, "Got reaction with improperly-formatted (' ' drug value) category drug");

$DB->execute("UPDATE alg SET drug='' WHERE ibex=? AND site=? AND type=? AND name=?", $IBEX, $SITE, IBEX::AlgMed::ALLERGIES(), $category_drug{'name'});
$alg_med = IBEX::AlgMed->new(%algmed_params);
ok($alg_med->{'algreact'}->{$structured_drug{'drug'}}->{$structured_drug{'name'}}, "Got reaction with improperly-formatted ('' drug value) category drug");

$DB->execute("DELETE FROM alg WHERE type=? AND site=? and actionstatus=? AND name in(?,?)", IBEX::AlgMed::ALLERGIES(), $SITE, IBEX::AlgMed::CONFIRMED(), $category_drug{'name'}, $structured_drug{'name'});

# Testing display_interactions
my @ints;
while (my $res = $DB->select_rows("SELECT * FROM multum..int_interaction_description")) {
  push(@ints, $res);
}
foreach my $react (@expected_interactions) {
  my %data = %{$react};
  set_db_specific_values(\%data);
  my $name = $data{'name'};
  foreach my $dnum (@{$reactions{$name}}) {
    my $dnum_name = $DB->select_row("SELECT brand FROM multum..multum_denorm WHERE drug=?", $dnum)->{'brand'};
    next unless $dnum_name =~ /\S/;
    my $chosen_int = $ints[int(rand(@ints))];
    my $arg = $chosen_int->{'int_id'} . '|' . $name . '|' . $dnum_name;
    my $int_desc = $chosen_int->{'int_description'};
    my $display = IBEX::AlgMed::display_interactions($DB, $arg);
    like($display, qr/\Q$name\E\s+with\s+\Q$dnum_name/, "$name->$dnum_name displayed");
    like($display, qr/\Q$int_desc/, "Interaction description displayed");
    unlike($display, qr/\Q---\E/, "Severity not displayed");

    $display = IBEX::AlgMed::display_interactions($DB, $arg . '|SEVERE');
    like($display, qr/\Q---\E\s+SEVERE/, "Severity displayed");

    $display = IBEX::AlgMed::display_interactions($DB, $arg, $arg);
    my @matches = ($display =~ /\Q">$name/g);
    unless(ok(@matches == 1, "Duplicates not displayed")) {
      diag("Display: $display");
      diag("Found duplicates: " . join(',', @matches));
    }

    my $arg2 = $chosen_int->{'int_id'} . '|' . $dnum_name . '|' . $name;
    $display = IBEX::AlgMed::display_interactions($DB, $arg, $arg2, $arg);
    my @matches = ($display =~ /\Q">$name/g);
    unless(ok(@matches == 1, "Duplicates not displayed")) {
      diag("Display: $display");
      diag("Found duplicates: " . join(',', @matches));
    }
  }
}

my $DB2 = IBEX::DB->create();
$parms{'db'} = $DB2;
$alg_med = IBEX::AlgMed->new(%parms);
is($alg_med->{'db'}, $DB2, 'ibex DB handle provided was used by constructor');

# Test constructor with non-existent ibex number
eval {
  $alg_med = IBEX::AlgMed->new(
    'template'      => $tmpl,
    'ibex'          => '00000000000000',
    'org'           => \%ORG,
    'drs'           => \%DRS,
    'site'          => $SITE,
    'rx_hold_check' => 1,
    'target'        => 'E'
  ); };

  my %expected = (
    'allergy_info'      => {'count' => 0, 'ref' => []},
    'ft_allergy_info'   => {'count' => 0, 'ref' => []},
    'curr_meds_info'    => {'count' => 0, 'ref' => []},
    'ft_curr_meds_info' => {'count' => 0, 'ref' => []},
    'med_svc_info'      => {'count' => 0, 'ref' => []},
    'dnum2name'         => {'count' => 0, 'ref' => {}},
    'dname2num'         => {'count' => 0, 'ref' => {}},
    'rtrigger'          => {'count' => 0, 'ref' => {}},
  );
  check_attributes($alg_med, \%expected);

  # Test constructor success
  $ORG{'rxalert'} = 0;
  eval {$alg_med = IBEX::AlgMed->new(
    'template'      => $tmpl,
    'ibex'          => $IBEX,
    'org'           => \%ORG,
    'drs'           => \%DRS,
    'site'          => $SITE,
    'rx_hold_check' => 1,
    'target'        => 'E',
    'checklist'     => \%checklist,
  );
};

my %expected = (
  'allergy_info'      => {'count' => {MULTUM() => 3, FDB() => 3}, 'ref' => []},
  'ft_allergy_info'   => {'count' => 1, 'ref' => []},
  'curr_meds_info'    => {'count' => 1, 'ref' => []},
  'ft_curr_meds_info' => {'count' => 1, 'ref' => []},
  'med_svc_info'      => {'count' => 3, 'ref' => []},
  'dnum2name'         => {'count' => {MULTUM() => 5, FDB() => 5}, 'ref' => {}},
  'dname2num'         => {'count' => 5, 'ref' => {}},
  'rtrigger'          => {'count' => {MULTUM() => 6, FDB() => 0}, 'ref' => {}},
);

check_attributes($alg_med, \%expected);

my $alg_match = $drug_db_type eq MULTUM ? 'd00088' : 'L002812';
my $med_match = $drug_db_type eq MULTUM ? 'd04299' : 'R10488567';
my $warn_count = ($drug_db_type eq MULTUM) ? 6 : 4;
if ( isa_ok ( $alg_med->{'algreact'}, ref {}, "'algreact'" ) ) {
  ok ( keys %{$alg_med->{'algreact'}} > 0, "'algreact' list returned" );
  ok ( grep(/^$alg_match$/,keys %{$alg_med->{'algreact'}}) == 1, "'algreact' contains patients drug" );
}
if ( isa_ok ( $alg_med->{'warning'}, ref {}, "'warning'" ) ) {
  is ( keys %{$alg_med->{'warning'}}, $warn_count, "'warning' count == $warn_count" );
  if ($drug_db_type eq MULTUM) {
    ok ( exists $alg_med->{'warning'}->{$med_match}, "'warning' is for patients Current Medication" );
  }
}

eval { $alg_med = IBEX::AlgMed->new(%algmed_params); };
check_attributes($alg_med, \%expected);
if ( isa_ok ( $alg_med->{'algreact'}, ref {}, "'algreact'" ) ) {
  ok ( keys %{$alg_med->{'algreact'}} > 0, "'algreact' list returned" );
  ok ( grep(/^$alg_match$/,keys %{$alg_med->{'algreact'}}) == 1, "'algreact' contains patients drug" );
}
if ( isa_ok ( $alg_med->{'warning'}, ref {}, "'warning'" ) ) {
  is ( keys %{$alg_med->{'warning'}}, $warn_count, "'warning' count == $warn_count" );
  if ($drug_db_type eq MULTUM) {
    ok ( exists $alg_med->{'warning'}->{$med_match}, "'warning' is for patients Current Medication" );
  }
}

my %new_checklist;
if ($drug_db_type eq MULTUM) {
  %new_checklist = (
    'd03883' => 'Aspirin Buffered',
    'd00022' => 'Coumadin'
  );
} else {
  %new_checklist = (
    'R01060368' => 'aspirin, buffered',
    'R01051388' => 'Coumadin 2 mg Tab',
  );
}
my $new_alg_match = $drug_db_type eq MULTUM ? 'd00022' : 'R01051388';
eval {$alg_med = IBEX::AlgMed->new(
  'template'      => $tmpl,
  'ibex'          => $IBEX,
  'org'           => \%ORG,
  'drs'           => \%DRS,
  'site'          => $SITE,
  'rx_hold_check' => 1,
  'medrec'        => $MEDREC,
  'target'        => 'E',
  'checklist'     => \%new_checklist,
); };

my $rtrigger_count = ($drug_db_type eq MULTUM ? 11 : 2);
my $warning_count = ($drug_db_type eq MULTUM ? 5 : 6);
$expected{'rtrigger'}->{'count'} = $rtrigger_count;
check_attributes($alg_med, \%expected);

if ( isa_ok ( $alg_med->{'algreact'}, ref {}, "'algreact'" ) ) {
  ok ( keys %{$alg_med->{'algreact'}} > 0, "'algreact' list returned" );
  ok ( grep(/^$alg_match$/,keys %{$alg_med->{'algreact'}}) == 0, "'algreact' doesn't contains drug not in checklist" );
}
if ( isa_ok ( $alg_med->{'algreact'}, ref {}, "'algreact'" ) ) {
  ok ( keys %{$alg_med->{'algreact'}} > 0, "'algreact' list returned" );
  ok ( grep(/^$new_alg_match$/,keys %{$alg_med->{'algreact'}}) == 1, "'algreact' contains patients drug" );
}
if ( isa_ok ( $alg_med->{'warning'}, ref {}, "'warning'" ) ) {
  ok ( keys %{$alg_med->{'warning'}} == $warning_count, "'warning' exp=$warning_count" );
  ok ( exists $alg_med->{'warning'}->{$med_match}, "'warning' is for patients Current Medication" );
}

eval {$alg_med = IBEX::AlgMed->new(
  'template'      => $tmpl,
  'ibex'          => $IBEX,
  'org'           => \%ORG,
  'drs'           => \%DRS,
  'site'          => $SITE,
  'rx_hold_check' => 1,
  'medrec'        => $MEDREC,
  'target'        => 'P',
  'checklist'     => \%new_checklist,
); };
ok(!exists $alg_med->{'quicklist_entries'}, 'Alg/Meds/Rx type did not create quicklist entries attribute');
my $obs = IBEX::AlgMed::get_obsolete_drugs();
ok(!keys(%{$obs}), "Can get obsolete drugs, but they're empty");
ok(!exists $alg_med->{'ibex_hst'}, 'Alg/Meds/Rx type did not create previous visit attribute');

$rtrigger_count = ($drug_db_type eq MULTUM ? 12 : 2);
if ( isa_ok ( $alg_med->{'rtrigger'}, ref {}, "'rtrigger'" ) ) {
  ok ( keys %{$alg_med->{'rtrigger'}} == $rtrigger_count, "'rtrigger' exp=$rtrigger_count, act=".(scalar keys %{$alg_med->{'rtrigger'}}).' - '.join(',',keys %{$alg_med->{'rtrigger'}}) );
}

my $params = {
  'template'      => $tmpl,
  'ibex'          => $IBEX,
  'org'           => \%ORG,
  'drs'           => \%DRS,
  'site'          => $SITE,
  'rx_hold_check' => 1,
  'medrec'        => $MEDREC,
};
$params->{'target'} = IBEX::AlgMed::CURRENT_MEDICATIONS();
eval {$alg_med = IBEX::AlgMed->new($params);};
ok(!exists $alg_med->{'quicklist_entries'}, 'Current medications type did not create quicklist entries attribute');

$params->{'mode'} = IBEX::AlgMed::QUICK_LIST();
eval {$alg_med = IBEX::AlgMed->new($params);};
ok(exists $alg_med->{'quicklist_entries'}, 'Current medications type created quicklist entries attribute');
ok(IBEX::AlgMed::get_obsolete_drugs(), "Can get obsolete drugs");
ok(exists $alg_med->{'ibex_hst'}, 'Current medications type created previous visit attribute');

$params->{'target'} = IBEX::AlgMed::ALLERGIES();
delete $params->{'mode'};

eval {$alg_med = IBEX::AlgMed->new($params);};
ok(!exists $alg_med->{'quicklist_entries'}, 'Allergies type did not create quicklist entries attribute');
ok(!exists $alg_med->{'ibex_hst'}, 'Allergies type did not create previous visit attribute');

$params->{'mode'} = IBEX::AlgMed::QUICK_LIST();
eval {$alg_med = IBEX::AlgMed->new($params);};
ok(exists $alg_med->{'quicklist_entries'}, 'Allergies type created quicklist entries attribute');
ok(!exists $alg_med->{'ibex_hst'}, 'Allergies type did not create previous visit attribute');

# Testing patient identifier get* methods
$params->{'target'} = IBEX::AlgMed::CURRENT_MEDICATIONS();
eval {$alg_med = IBEX::AlgMed->new($params);};
is($alg_med->get_acctnum(), $ACCTNUM, 'Got expected account number for patient');
is($alg_med->get_ibex(), $IBEX, 'Got expected ibex number for patient');
is($alg_med->get_medrec(), $MEDREC, 'Got expected medrec for patient');
is($alg_med->get_person(), $PERSON, 'Got expected person id for patient');
isa_ok($alg_med->get_ibex_hst(), ref [], 'When history is present, history list');
my @history = @{$alg_med->get_ibex_hst()};
is($history[0], $IBEX_HST, 'Visit history has expected ibex number');

my $bad_alg_med = IBEX::AlgMed->new(
  'template'      => $tmpl,
  'ibex'          => '010010101010',
  'org'           => \%ORG,
  'drs'           => \%DRS,
  'site'          => $SITE,
  'rx_hold_check' => 1,
  'target'        => IBEX::AlgMed::ALLERGIES(),
);

is($bad_alg_med->get_acctnum(), undef, 'Got expected undef account number for patient');
is($bad_alg_med->get_medrec(), undef, 'Got expected undef medrec for patient');
is($bad_alg_med->get_person(), undef, 'Got expected undef person id for patient');
isa_ok($bad_alg_med->get_ibex_hst(), ref [], 'When history is not present, history list');

# Testing add_provider and get_providers
is($alg_med->get_providers(), undef, 'get_providers empty return is undef');
my @DRS_list;
my $SQL = "SELECT TOP 10 num FROM drs WHERE site=?";
while(my $res = $DB->select_rows($SQL, 1)) {
  push(@DRS_list, $res->{'num'});
  $alg_med->add_provider($res->{'num'}, $res->{'num'});
}
my @providers = $alg_med->get_providers();
is(@providers, @DRS_list, 'Duplicate provider entries were not stored');
foreach my $provider (@DRS_list) {
  ok((grep { $provider eq $_ } @providers), "Found stored provider '$provider'");
}

# Testing most_recent_visit
is(IBEX::AlgMed::most_recent_visit($DB, $SITE, ''), '', 'No most recent visit without a medrec');
is(IBEX::AlgMed::most_recent_visit($DB, $SITE, $MEDREC), $IBEX, 'Found correct most recent visit in pat');
is(IBEX::AlgMed::most_recent_visit(undef, $SITE, $MEDREC), $IBEX, 'Found correct most recent visit in pat w/o DB');
my $res = $DB->select_row("SELECT hst.medrec,hst.ibex from hst,pat WHERE hst.medrec NOT IN(SELECT medrec FROM pat WHERE site=1) AND hst.site=1 ORDER BY hst.ibex DESC");
is(IBEX::AlgMed::most_recent_visit($DB, 1, $res->{'medrec'}), $res->{'ibex'}, 'Found correct most recent visit in hst');
is(IBEX::AlgMed::most_recent_visit($DB, 1000, $MEDREC), '', 'Got empty return from most_recent_visit on invalid input');

# Testing list building methods
my @test_list = (
  {'name' => '0',         'id' => 'T0'},
  {'name' => 'T',         'id' => '0'},
  {'name' => '0',         'id' => '0'},
  {'name' => 'Test Name', 'id' => 'TID'},
);
foreach(0..255) {
  push(@test_list, {'name' => 'Test ' . chr($_), 'id' => 'T' . chr($_)});
}
my $list_oo = $alg_med->build_option_list(\@test_list);
my $list = IBEX::AlgMed::build_option_list(\@test_list);
is($list_oo, $list, 'Got the same JS list in OO and standard calls');

my $blank_list = IBEX::AlgMed::build_option_list(\@test_list, 1);
like($blank_list, qr/^\Q{"name":"","id":""},\E/, "Blank option included at start of list when requested");

my $first_item = {'name' => 'IBEX_AlgMed.t', 'id' => 'IAMt'};
my $first_item_list = IBEX::AlgMed::build_option_list(\@test_list, 0, $first_item);
like($first_item_list, qr/^\Q{"name":"$first_item->{'name'}","id":"$first_item->{'id'}"},\E/, "Custom item included at start of list when requested");

my $first_and_blank_list = IBEX::AlgMed::build_option_list(\@test_list, 1, $first_item);
like($first_and_blank_list, qr/^\Q{"name":"$first_item->{'name'}","id":"$first_item->{'id'}"},{"name":"","id":""},\E/, "Custom item, then blank option, included at start of list when requested");

my $json = new JSON;
my $list_result;
lives_ok(sub { $list_result = $json->decode('[' . $list . ']'); }, 'JSON for list seems valid - JS escaped properly');
my $i = 0;
foreach(@{$list_result}) {
  $test_list[$i]->{'id'} = IBEX::Escape::html_escape($test_list[$i]->{'id'});
  is_deeply($_, $test_list[$i], 'Name and ID retrieved');
  $i++;
}

@test_list = @test_list[0..3];
$alg_med->{'test_list'} = \@test_list;
my $list = $alg_med->build_list('test_list', $test_list[1]->{'name'}, $test_list[2]);
is(@{$list}, @test_list + 1, 'List appears to be correct size');
ok((grep { $_->{'selected'} && $_->{'name'} eq $test_list[1]->{'name'} } @{$list}), 'Found correct list item selected');

my $list_str = $alg_med->build_list_str('test_list', $test_list[1]->{'name'}, $test_list[2]);
my @results = ($list_str =~ /<option\s*(?:value)?.+>.+</gi);
is(@results, @test_list + 1, 'List string appears to contain correct number of elements');
$i = 0;
foreach(@results) {
  my ($id, $selected, $name) = ($_ =~ /<option value\s*=\s*['"]?([^'"]+)['"]?\s*(selected)?\s*>([^>]+)</i);
  my $test = {'id' => $id, 'name' => $name};
  my $expect = $test_list[($i == 0 ? 2 : ($i - 1))];
  is_deeply($test, $expect, 'Name and ID retrieved');
  $i++;
}
my $list = $alg_med->build_list('test_list', $test_list[2]->{'name'});
is(@{$list}, @test_list, 'List appears to be correct size without head item');
ok((grep { $_->{'selected'} && $_->{'name'} eq $test_list[2]->{'name'} } @{$list}), 'Found correct list item selected');

my $list_str = $alg_med->build_list_str('test_list', $test_list[2]->{'name'});
my @results = ($list_str =~ /<option\s*(?:value)?.+>.+</gi);
is(@results, @test_list, 'List string appears to contain correct number of elements');
$i = 0;
foreach(@results) {
  my ($id, $selected, $name) = ($_ =~ /<option value\s*=\s*['"]?([^'"]+)['"]?\s*(selected)?\s*>([^>]+)</i);
  my $test = {'id' => $id, 'name' => $name};
  my $expect = $test_list[$i];
  is_deeply($test, $expect, 'Name and ID retrieved');
  $i++;
}

my $list_str = $alg_med->build_list_str([{'id' => 1, 'name' => 'One'}, {'id' => 2, 'name' => 'Two'}]);
my @results = ($list_str =~ /<option\s*(?:value)?.+>.+</gi);
is(@results, 2, 'Got two list items back when list provided to build_list_str');

# Test get_status_description
is(IBEX::AlgMed::get_status_description(' '), '', 'get_status_description with blank returns empty string');
is(IBEX::AlgMed::get_status_description('0'), 'Unknown', "get_status_description with invalid status returns 'Unknown'");
foreach my $status (keys %{IBEX::AlgMed::STATUS_DESCRIPTIONS()}) {
  my $desc = IBEX::AlgMed::STATUS_DESCRIPTIONS()->{$status};
  is(IBEX::AlgMed::get_status_description($status), $desc, "Expected status description for '$status' - '$desc'"); 
}

# Test enter_hie_allergies
IBEX::AlgMed::clear_errors();
my $hie_person = 'IA' . $PERSON . 't';
my $hie_acctnum = 'IA' . $ACCTNUM . 't';
clear_hie('hie_alg', $hie_person, $hie_acctnum);
my $hie_alg = $DB->select_row('SELECT TOP 1 * FROM ibex..hie_alg');
delete $hie_alg->{'num'};
$hie_alg->{'person'} = $hie_person;
$hie_alg->{'acctnum'} = $hie_acctnum;

# First insert should work
if(ok(IBEX::AlgMed::enter_hie_allergies($DB, $hie_alg), 'Insert into hie_alg worked')) {
  my $res = $DB->select_row('SELECT * FROM ibex..hie_alg WHERE person=? AND acctnum=?', $hie_person, $hie_acctnum);
  delete $res->{'num'};
  is_deeply($res, $hie_alg, 'Insert into hie_alg worked');
} else {
  diag(Dumper(IBEX::AlgMed::get_last_error()));  
}
clear_hie('hie_alg', $hie_person, $hie_acctnum);

# Second insert with a bad column provided should fail
IBEX::AlgMed::clear_errors();
$hie_alg->{'foobar'} = 'whoops';
ok(!IBEX::AlgMed::enter_hie_allergies($DB, $hie_alg), 'Insert into hie_alg with bad data failed');
my $err = IBEX::AlgMed::get_last_error();
like($err->{'sql'}, qr/INSERT INTO/i, 'Insert SQL set in error');
ok(@{$err->{'params'}}, 'Insert parameters set in error');
clear_hie('hie_alg', $hie_person, $hie_acctnum);

# Test enter_hie_meds
IBEX::AlgMed::clear_errors();
clear_hie('hie_meds', $hie_person, $hie_acctnum);
my $hie_meds = $DB->select_row('SELECT TOP 1 * FROM ibex..hie_meds');
delete $hie_meds->{'num'};
$hie_meds->{'person'} = $hie_person;
$hie_meds->{'acctnum'} = $hie_acctnum;

# First insert should work. Don't care to redo second insert test since it
# runs through the same code as what was tested above.
if(ok(IBEX::AlgMed::enter_hie_meds($DB, $hie_meds), 'Insert into hie_meds worked')) {
  my $res = $DB->select_row('SELECT * FROM ibex..hie_meds WHERE person=? AND acctnum=?', $hie_person, $hie_acctnum);
  delete $res->{'num'};
  is_deeply($res, $hie_meds, 'Insert into hie_meds worked');
} else {
  diag(Dumper(IBEX::AlgMed::get_last_error()));  
}
clear_hie('hie_meds', $hie_person, $hie_acctnum);

# TODO: Insert data if necessary
my %ORG = %{$DB->select_row("SELECT * FROM org WHERE site=1")};
$alg_med = IBEX::AlgMed->new(
  'template'      => $tmpl,
  'ibex'          => $IBEX,
  'org'           => \%ORG,
  'drs'           => \%DRS,
  'site'          => 1,
  'rx_hold_check' => 1,
  'medrec'        => $MEDREC,
  'target'        => IBEX::AlgMed::ALLERGIES(),
);

# Quicklist testing
isa_ok($alg_med->get_quicklist_entries(), ref {}, 'Quicklist entries from valid target');
is(%{$alg_med->get_quicklist_entries()}, 0, 'No quicklist entries yet');

our $drs_num = 99999;
%DRS = (
  'num' => $drs_num,
);
my %quicklists = (
  IBEX::AlgMed::ALLERGIES() => [
    {'class' => 0, 'cat' => 0, 'dnum' => 'd07390', 'brand' => 'Penicillin G Procaine'},
    {'class' => 0, 'cat' => 0, 'dnum' => 'd07390', 'brand' => 'Penicillin G Sodium'},
    {'class' => 0, 'cat' => 0, 'dnum' => 'd07390', 'brand' => 'Penicillin V Potassium'},
    {'class' => 0, 'cat' => 0, 'dnum' => 'ft',     'brand' => 'Penicillin \/ Potassium'},
  ],
  IBEX::AlgMed::CURRENT_MEDICATIONS_RXL() => [
    {'class' => 0, 'cat' => 0, 'dnum' => 'd00142', 'brand' => 'Theophylline'},
    {'class' => 0, 'cat' => 0, 'dnum' => 'd03277', 'brand' => 'Theophylline KI'},
    {'class' => 0, 'cat' => 0, 'dnum' => 'd00142', 'brand' => 'Theophylline SR'},
    {'class' => 0, 'cat' => 0, 'dnum' => 'd04168', 'brand' => 'Tylenol Allergy Complete NightTime'},
    {'class' => 0, 'cat' => 0, 'dnum' => 'd00049', 'brand' => 'Tylenol'},
    {'class' => 0, 'cat' => 0, 'dnum' => 'd00049', 'brand' => 'Tylenol 8 Hour Geltab'},
    {'class' => 0, 'cat' => 0, 'dnum' => 'd03230', 'brand' => 'Enuclene'},
    {'class' => 0, 'cat' => 0, 'dnum' => 'd00049', 'brand' => 'Tylenol 8 Hour Caplet'},
    {'class' => 0, 'cat' => 0, 'dnum' => 'd05106', 'brand' => 'AccuHist PDX Syrup'},
    {'class' => 0, 'cat' => 0, 'dnum' => 'd03368', 'brand' => 'AccuHist PDX Drops'},
    {'class' => 0, 'cat' => 0, 'dnum' => 'd05427', 'brand' => 'Abraxane'},
    {'class' => 0, 'cat' => 0, 'dnum' => 'd00254', 'brand' => 'A-Hydrocort'},
    {'class' => 0, 'cat' => 0, 'dnum' => 'd03668', 'brand' => 'Absorbine Jr.'},
    {'class' => 0, 'cat' => 0, 'dnum' => 'ft',     'brand' => 'Abelcet'},
    {'class' => 2, 'cat' => 9, 'dnum' => 'd04825', 'brand' => 'Abilify'},
  ],
);

foreach my $type (keys %quicklists) {
  $DB->execute('DELETE FROM rxl WHERE type=? AND usr=?', $type, $drs_num);
  foreach(@{$quicklists{$type}}) {
    $_->{'type'} = $type;
    $_->{'site'} = $ORG{'site'};
    $_->{'usr'}  = $drs_num;
    $_->{'multum'} = substr($_->{'dnum'}, 1);
    $_->{'ndc'} = ($_->{'multum'} x 2);
    $_->{'dispense'} = 1;
    $_->{'qty'} = 1;
    $_->{'unit'} = 'A';
    $_->{'drugcat'} = $_->{'listcat'} = $_->{'cat'};
    table_insert('rxl', $_);
  }
}

my %params = (
  'template'      => $tmpl,
  'ibex'          => $IBEX,
  'org'           => \%ORG,
  'drs'           => \%DRS,
  'site'          => 1,
  'rx_hold_check' => 1,
  'medrec'        => $MEDREC,
  'target'        => IBEX::AlgMed::ALLERGIES_MEDICATIONS(),
);
$alg_med = IBEX::AlgMed->new(%params);
$alg_med->process_quicklist_entries();
isa_ok($alg_med->get_quicklist_entries(), ref {}, 'Quicklist entries from invalid target');
is(%{$alg_med->get_quicklist_entries()}, 0, 'No quicklist entries set with invalid target');

$params{'target'} = IBEX::AlgMed::ALLERGIES();
$alg_med = IBEX::AlgMed->new(%params);
$alg_med->process_quicklist_entries();
my %entries = %{$alg_med->get_quicklist_entries()};
foreach my $e (values(%entries)) {
  ok($e->{'type_' . IBEX::AlgMed::ALLERGIES()}, 'Quicklist entry type (' . IBEX::AlgMed::ALLERGIES()  . ') set correctly');
  ok((grep { $_->{'brand'} eq $_->{'brand'} } @{$quicklists{IBEX::AlgMed::ALLERGIES()}}), 'Found expected match');
  ok($e->{'is_link'}, 'Entry is a link');
}

$params{'target'} = IBEX::AlgMed::CURRENT_MEDICATIONS();
$alg_med = IBEX::AlgMed->new(%params);
$alg_med->process_quicklist_entries();
my %entries = %{$alg_med->get_quicklist_entries()};
foreach my $e (values(%entries)) {
  ok($e->{'type_' . IBEX::AlgMed::CURRENT_MEDICATIONS()}, 'Quicklist entry type (' . IBEX::AlgMed::CURRENT_MEDICATIONS()  . ') set correctly');
  ok(!$e->{'is_link'}, 'Non-allergy entry is not a link');
  if($e->{'dnum'} =~ /d\d{5}/) {
    is($e->{'class'}, 0, 'Valid drug entry given class 0');
    is($e->{'cat'}, 0, 'Valid drug entry given category 0');
    my $name = $e->{'name'};
    my $original = (grep { $_->{'brand'} eq $e->{'brand'} } @{$quicklists{IBEX::AlgMed::CURRENT_MEDICATIONS_RXL()}})[0];
    if ($original->{'class'} && $original->{'cat'}) {
      is($e->{'class'}, 0, "Class value on valid drug changed from $original->{'class'} to 0");
      is($e->{'cat'}, 0, "Category value on valid drug changed from $original->{'cat'} to 0");
    }
  }
}
$DB->execute('DELETE FROM rxl WHERE usr=?', $drs_num);

# Test obsolete drugs
isa_ok($alg_med->get_obsolete_drugs(), ref {}, 'Obsolete drug');
# TODO: More testing of obsolete drugs
#is(%{$alg_med->get_obsolete_drugs()}, 0, 'No obsolete drugs exist yet');

# Test free text options
$params{'site'} = $SITE;
$params{'target'} = IBEX::AlgMed::ALLERGIES();
$alg_med = IBEX::AlgMed->new(%params);
isa_ok($alg_med->get_free_text_options(), ref [], 'FT options');
my $ft_options = $alg_med->get_free_text_options();
my @ft_inserts = grep { $_->{'type'} eq IBEX::AlgMed::ALLERGIES() . 'O' } @{$inserts{'idx'}};
foreach my $insert (@ft_inserts) {
  my ($result) = (grep { $_->{'name'} eq $insert->{'name'} } @{$ft_options});
  if ($insert->{'status'} eq 'Y') {
    ok($result, "Found status 'Y' option $insert->{'name'} in Allergy FT options");
    if ($insert->{'misc'} eq 'Y') {
      ok($result->{'checked'}, 'idx.misc=Y set FT option to default checked');
    } else {
      ok(!$result->{'checked'}, 'idx.misc<>Y left FT option unchecked');
    }
  } else {
    ok(!$result, "Did not find invalid status option $insert->{'name'} in Allergy FT options");
  }
}

$params{'target'} = IBEX::AlgMed::CURRENT_MEDICATIONS();
$alg_med = IBEX::AlgMed->new(%params);
$ft_options = $alg_med->get_free_text_options();
@ft_inserts = grep { $_->{'type'} eq IBEX::AlgMed::CURRENT_MEDICATIONS() . 'O' } @{$inserts{'idx'}};
foreach my $insert (@ft_inserts) {
  my ($result) = (grep { $_->{'name'} eq $insert->{'name'} } @{$ft_options});
  if ($insert->{'status'} eq 'Y') {
    ok($result, "Found status 'Y' option $insert->{'name'} in Current Meds FT options");
    if ($insert->{'misc'} eq 'Y') {
      ok($result->{'checked'}, 'idx.misc=Y set FT option to default checked');
    } else {
      ok(!$result->{'checked'}, 'idx.misc<>Y left FT option unchecked');
    }
  } else {
    ok(!$result, "Did not find invalid status option $insert->{'name'} in Current Meds FT options");
  }
}

my @reaction_options = IBEX::AlgMed::get_allergy_reaction_options($SITE);
my @severity_options = IBEX::AlgMed::get_allergy_severity_options($SITE);
my @source_options = IBEX::AlgMed::get_allergy_source_options($SITE);
my @unit_options = IBEX::AlgMed::get_medication_unit_options($SITE);
my @route_options = IBEX::AlgMed::get_medication_route_options($SITE);
my @schedule_options = IBEX::AlgMed::get_medication_schedule_options($SITE);
my @rx_schedule_options = IBEX::AlgMed::get_prescription_schedule_options($SITE);
my @recon_options = IBEX::AlgMed::get_reconciliation_options($SITE);

my @types = (
  {'type' => IBEX::AlgMed::ALLERGY_REACTION_TYPE(),      'list' => \@reaction_options,    'name_methods' => [\&IBEX::AlgMed::get_allergy_reaction_name]},
  {'type' => IBEX::AlgMed::ALLERGY_SEVERITY_TYPE(),      'list' => \@severity_options,    'name_methods' => [\&IBEX::AlgMed::get_allergy_severity_name]},
  {'type' => IBEX::AlgMed::ALLERGY_SOURCE_TYPE(),        'list' => \@source_options,      'name_methods' => [\&IBEX::AlgMed::get_allergy_source_name]},
  {'type' => IBEX::AlgMed::MEDICATION_UNIT_TYPE(),       'list' => \@unit_options,        'name_methods' => [\&IBEX::AlgMed::get_medication_unit_print, \&IBEX::AlgMed::get_medication_unit_name]},
  {'type' => IBEX::AlgMed::MEDICATION_ROUTE_TYPE(),      'list' => \@route_options,       'name_methods' => [\&IBEX::AlgMed::get_medication_route_name]},
  {'type' => IBEX::AlgMed::MEDICATION_SCHEDULE_TYPE(),   'list' => \@schedule_options,    'name_methods' => [\&IBEX::AlgMed::get_medication_schedule_name]},
  {'type' => IBEX::AlgMed::PRESCRIPTION_SCHEDULE_TYPE(), 'list' => \@rx_schedule_options, 'name_methods' => [\&IBEX::AlgMed::get_prescription_schedule_name]},
  {'type' => IBEX::AlgMed::RECONCILIATION_STATUS_TYPE(), 'list' => \@recon_options,       'name_methods' => [\&IBEX::AlgMed::get_reconciliation_name]},
);

foreach my $t (@types) {
  foreach my $opt (@{$t->{'list'}}) {
    ok((grep { $opt->{'id'} eq $_->{'id'} && $_->{'status'} eq 'A' && $_->{'type'} eq $t->{'type'} } @{$inserts{'idx'}}), "Found expected option for '$opt->{'id'}'");

    if (exists $t->{'name_methods'} && ref $t->{'name_methods'} eq ref []) {
      my $invalid = 'FOO' . $opt->{'id'} . 'BAR';
      foreach my $method (@{$t->{'name_methods'}}) {
        is($method->($opt->{'id'}, $SITE), $opt->{'name'}, 'Name retrieval routine returned expected valid name');
        is($method->($invalid, $SITE), $invalid, 'Name retrieval routine returned code when name could not be resolved');
      }
    }
  }
}

# Test some enter/edit and enter/inactivate/reactivate scenarios from interfaces
my %ft_failover = (
  'class' => 0,
  'cat'   => 0,
  'drug'  => FREE_TEXT,
);

my $alg_usr_sql = 'UPDATE alg SET usr=?, usrchg=? WHERE num=?';
if ($run_interface_tests) {
  foreach my $auto_confirm ('Y', 'N') {
    foreach my $accept_coded_allergies ('Y', 'N') {
      my $ORG = $DB->select_row("SELECT * FROM org WHERE site=?", $SITE);
      $ORG->{'opts'} .= ('W' x (255 - length($ORG->{'opts'})));
      substr($ORG->{'opts'}, IBEX::OrgOptions::ACCEPT_CODED_ALG(), 1, $accept_coded_allergies);
      substr($ORG->{'opts'}, IBEX::OrgOptions::ADT_CONFIRMED_HX_ALG(), 1, $auto_confirm);
      substr($ORG->{'opts'}, IBEX::OrgOptions::AUTO_CONFIRM_EXT_CM(), 1, $auto_confirm);
      set_field('org', "site=$SITE", 'opts', $ORG->{'opts'});
      delete $IBEX::AlgMed::org_cache{$SITE};

      foreach my $type (IBEX::AlgMed::ALLERGIES(), IBEX::AlgMed::CURRENT_MEDICATIONS()) {
        my $valid = $DB->select_row("SELECT TOP 1 class, cat, drug, name FROM multum..multum_alrlookup WHERE class>0 AND cat>0");
        $valid->{'exp_class'} = 0;
        $valid->{'exp_cat'}   = $valid->{'cat'}   || 0;
        $valid->{'exp_drug'}  = $valid->{'drug'}  || '';
        $valid->{'exp_name'}  = $valid->{'name'};

        my $ct_drug = ($drug_db_type eq MULTUM ? 'd01288' : 'R05246207');
        my @interface_tests = get_interface_tests($valid, $ct_drug);

        my @inserts;
        foreach my $patient ($IBEX, $IBEX_HST) {
          foreach my $args (@interface_tests) {
            my %args = %{$args};
            my %compare = %args;
            my $store = {};
            my $bad_store = [];
            my $temp_string;
            my $patisalg = [];
            my $bad_patisalg = {};

            my $original_audit_lines = ($type eq IBEX::AlgMed::CURRENT_MEDICATIONS() ? get_audit_entries($patient) : get_audit_entries($IBEX));

            # Insert
            if ($auto_confirm eq 'Y') {
              $args{'store'} = $store;
              $args{'temp_string'} = \$temp_string;
              $args{'patisalg'} = $patisalg;
            } else {
              $args{'store'} = $bad_store;
              $args{'patisalg'} = $bad_patisalg;
            }

            my $last_line = last_chart_line($chart_file);
            my $insert;
            IBEX::AlgMed::clear_errors();
            is(IBEX::AlgMed::get_last_error(), undef, "IBEX::AlgMed errors cleared");
            
            # May need to revert extra identifying information changes. Do that here.
            my $update_pat = ($type eq IBEX::AlgMed::ALLERGIES() && $patient eq $IBEX_HST) ? $IBEX : $patient;
            my $exp_name = ($accept_coded_allergies ne 'Y' || $args{'drug'} eq FREE_TEXT) ? $args{'name'} : $args{'exp_name'};
            my $current = $DB->select_row('SELECT * FROM alg WHERE ibex=? AND type=? AND name=?', $update_pat, $type, $exp_name);              
            my %col_vals = (
              'reaction' => '',
              'severity' => '',
              'source'   => '',
              'dose'     => '',
              'unit'     => '',
              'route'    => '',
              'sched'    => '',
            );
            $col_vals{'cmt'} = ($args{'name'} eq $exp_name) ? '' : (split(/\Q -- /, $current->{'cmt'}))[0];
            my $sql = 'UPDATE alg SET ' . join(', ', map { "$_=?" } keys %col_vals) . ' WHERE ibex=? AND type=? AND name=?';
            $DB->execute($sql, values %col_vals, $update_pat, $type, $exp_name);            
            
            if ($auto_confirm eq 'N') {
              my ($site, $user);
              if ($accept_coded_allergies eq 'Y') {
                $site = $SITE;
                $user = 0;
              } else {
                if ($patient eq $IBEX) {
                  $IBEX::AUTH::USER_SITE = $SITE;
                  $IBEX::AUTH::USER = 0;
                } else {
                  $IBEX::AUTH::USER_SITE = undef;
                  $site = $SITE;
                }
              }
              $insert = IBEX::AlgMed::enter_alg($type, $patient, $site, undef, @args{'class','cat','drug','name'}, undef, 'N', $args{'temp_string'}, $args{'patisalg'}, '', $user, $ORG);
            } else {
              # This insert should fail
              IBEX::AlgMed::clear_errors();
              unless($type eq IBEX::AlgMed::ALLERGIES() && $patient eq $IBEX_HST) {
                $args{'severity'} = 'This severity is way too long to fit in the alg table, and if we try to put it in, things are going to break.  Oh no!';
                $args{'route'} = 'This route is way too long to fit in the alg table, and if we try to put it in, things are going to break.  Oh no!';
              }              
              IBEX::AlgMed::enter_alg_info($type, $patient, $SITE, 0, \%args, $ORG);
              if(ok(IBEX::AlgMed::get_errors(), "Errors stored")) {
                my @errors = IBEX::AlgMed::get_errors();
                if ($type eq IBEX::AlgMed::ALLERGIES() && $patient eq $IBEX_HST) {
                  is(IBEX::AlgMed::get_last_error()->{'type'}, IBEX::AlgMed::DUPLICATE_ALGMED_EXISTS(), 'Error type stored correctly');
                } else {
                  is(IBEX::AlgMed::get_last_error()->{'type'}, IBEX::AlgMed::DB_INSERT_FAILURE(), "Error type stored correctly");
                }
                IBEX::AlgMed::clear_errors();
                ok(!IBEX::AlgMed::get_errors(), "Errors cleared");
                delete @args{'severity','route'};
              } else {
                ok(0, "The previous insert for type '$type' should have failed, but did not."); 
                insert_dump($patient, $type, \%args); 
              }

              # This insert might work
              $DB->execute($sql, values %col_vals, $update_pat, $type, $exp_name);              
              $insert = IBEX::AlgMed::enter_alg_info($type, $patient, $SITE, 0, \%args, $ORG);
            }

            my $insert_time = IBEX::Time::timestamp_no_seconds();

            # Testing allergies
            if ($type eq IBEX::AlgMed::ALLERGIES()) {
              if ($patient eq $IBEX_HST) {
                if(ok(!$insert, "Did not insert alg $args{'name'} for $patient")) {
                  is(IBEX::AlgMed::get_last_error()->{'type'}, IBEX::AlgMed::DUPLICATE_ALGMED_EXISTS(), 'Error type set correctly');
                  next;
                } else {
                  ok(0, "The previous insert for type '$type' should have failed, but did not. Lots of upcoming tests will fail, so we'll stop here.");
                  insert_dump($patient, $type, \%args);
                  exit unless $debugging;
                }
              } else {
                ok($insert, "Inserted alg $args{'name'}");
                unless(ok(!IBEX::AlgMed::get_errors(), 'IBEX::AlgMed does not have errors')) {
                  diag("Last error recorded: " . IBEX::AlgMed::get_last_error()->{'error'});
                }
              }

              my $new_audit_lines = get_audit_entries($IBEX);
              if ($auto_confirm eq 'Y') {
                cmp_ok(@{$new_audit_lines}, ">", @{$original_audit_lines}, "Audit entry created by insert");
              } else {
                cmp_ok(@{$new_audit_lines}, "==", @{$original_audit_lines}, "Audit entry not created by insert");
                my $new_last_line = last_chart_line($chart_file);
                is($last_line, $new_last_line, "No chart entries written for unconfirmed allergies added by ADT");
              }

              # Allergies cannot be added to $IBEX_HST from enter_alg_info, and it gets added
              # to $IBEX (the most recent visit) - that's why this lookup uses $IBEX
              my $inserted_alg = $DB->select_row("SELECT TOP 1 * FROM alg WHERE type=? AND ibex=? AND site=? AND status=? ORDER BY num DESC", $type, $IBEX, $SITE, IBEX::AlgMed::ACTIVE());
              like($inserted_alg->{'dateadd'}, qr/\S/, 'alg.dateadd is present');
              unlike($inserted_alg->{'datechg'}, qr/\S/, 'alg.datechg is blank');
              is($inserted_alg->{'usr'}, '0', 'alg.usr is correct');
              push(@inserts, $inserted_alg->{'num'});

              if ($args{'store'} && ref $args{'store'} eq ref {}) {
                if(ok(exists($store->{$inserted_alg->{'num'}}), "enter_alg_info stored inserted allergy num")) {
                  like($temp_string, qr/This patient is allergic to .+$/, "Allergy information stored in temp string");
                  if(ok(@{$patisalg}, 'patisalg references list with content')) {
                    my $exp_name = ($accept_coded_allergies ne 'Y' || $args{'drug'} eq FREE_TEXT) ? $args{'name'} : $args{'exp_name'};                  
                    like($patisalg->[-1], qr/\Q$exp_name/, 'last value in patisalg list has allergy name');
                  }
                } else {
                  ok(0, "Allergy information should have been stored from previous insert for type '$type', but was not.");
                  insert_dump($patient, $type, \%args);
                }
              }

              if ($auto_confirm eq 'Y') {
                is($inserted_alg->{'actionstatus'}, IBEX::AlgMed::CONFIRMED(), 'Alg inserted as confirmed');
              } else {
                is($inserted_alg->{'actionstatus'}, IBEX::AlgMed::UNCONFIRMED(), 'Alg inserted as unconfirmed');
              }

              foreach('class', 'cat', 'drug', 'name') {
                if ($accept_coded_allergies eq 'Y') {
                  is($inserted_alg->{$_}, $compare{'exp_'.$_}, "alg.$_ value is correct for $args{'name'}");
                } elsif ($_ ne 'name') {
                  is($inserted_alg->{$_}, $ft_failover{$_}, "alg.$_ value failed over to FT value for $args{'name'}");
                }
              }

              # Do some edits
              delete $args{'no_num_lookup'};
              my @finds;
              my $audits = $new_audit_lines;
              my $line = last_chart_line($chart_file);
              foreach(qw(reaction severity source)) {
                $args{$_} = ucfirst($_);
                IBEX::AlgMed::edit_alg_med($type, $patient, $SITE, 0, \%args, $ORG, $DB);
                my $new_alg = get_alg($inserted_alg->{'num'});
                unless(is($new_alg->{$_}, $args{$_}, "Allergy $_ edited")) {
                  diag("Allergy information was not properly edited. Lots of upcoming tests will fail, so we'll stop here.");
                  diag(Dumper(IBEX::AlgMed::get_errors()));
                  diag(Dumper($new_alg));
                  exit unless $debugging;
                }
                isnt($new_alg->{'datechg'}, $inserted_alg->{'datechg'}, 'alg.datechg updated');
                is($new_alg->{'usrchg'}, '0', 'alg.usrchg updated');

                push(@finds, '^c' . $args{$_} . ':=' . $args{$_});
                my $cur_check = join('&', @finds);
                my $last_line = last_chart_line($chart_file);
                if ($auto_confirm eq 'Y') {
                  like($last_line, qr/\Q$cur_check/, 'Allergy information edits appear in chart');
                  like($last_line, qr/\Q=by Interface/, 'Interface user information written');
                } else {
                  is($last_line, $line, "Chart content unchanged by edit when auto-confirm is off");
                }

                my $new_audit_lines = get_audit_entries($IBEX);
                if ($inserted_alg->{'actionstatus'} ne IBEX::AlgMed::UNCONFIRMED() && $type eq IBEX::AlgMed::ALLERGIES()) {
                  cmp_ok(@{$new_audit_lines}, ">", @{$audits}, "Audit entry created by editing $_");
                } else {
                  cmp_ok(@{$new_audit_lines}, '==', @{$audits}, "No audit entry created by editing $_");
                }
                $audits = $new_audit_lines;
              }

              # Try to edit again, but this time the interface should not be able
              # to edit because the provided information is incorrect.
              my ($old_drug, $old_cat, $old_class, $old_name) = delete @args{'drug','cat','class','name'};
              $args{'drug'} = 'd3';
              $args{'cat'} = '1';
              $args{'class'} = '1';
              $args{'name'} = 'CT';

              IBEX::AlgMed::clear_errors();
              $args{'reaction'} = 'New Reaction';
              my $ret = IBEX::AlgMed::edit_alg_med($type, $patient, $SITE, 0, \%args, $ORG, $DB);
              ok(!$ret, "Got an error return back from edit_alg_med with invalid information");
              my $new_audit_lines = get_audit_entries($IBEX);
              cmp_ok(@{$new_audit_lines}, '==', @{$audits}, "Audit entry not created");
              my @errs = IBEX::AlgMed::get_errors();
              if(ok(@errs, 'IBEX::AlgMed has an error stored')) {
                like($errs[-1]->{'error'}, qr/Cannot.+allergy.+edit/i, 'Error message contains useful information');
              }

              # Try to edit again, but this time the interface should not be able
              # to edit because a user has added/changed the allergy.
              $inserted_alg = get_alg($inserted_alg->{'num'});
              @args{'drug','cat','class','name'} = ($old_drug, $old_cat, $old_class, $old_name);
              IBEX::AlgMed::clear_errors();
              $DB->execute('UPDATE alg SET usr=? WHERE num=?', 1, $inserted_alg->{'num'});
              $args{'reaction'} = 'New Reaction';
              IBEX::AlgMed::edit_alg_med($type, $patient, $SITE, 0, \%args, $ORG, $DB);
              my $new_alg = get_alg($inserted_alg->{'num'});
              isnt($new_alg->{'reaction'}, $args{'reaction'}, "Allergy reaction not edited when a user has added the allergy");
              is($new_alg->{'datechg'}, $inserted_alg->{'datechg'}, 'alg.datechg is still the same');
              my $last_line = last_chart_line($chart_file);
              unlike($last_line, qr/^cReaction:=$args{'reaction'}/, 'Allergy information was not edited in chart');
              my $new_audit_lines = get_audit_entries($IBEX);
              cmp_ok(@{$new_audit_lines}, '==', @{$audits}, "Audit entry not created");
              ok(IBEX::AlgMed::get_errors(), 'IBEX::AlgMed has an error stored');

              IBEX::AlgMed::clear_errors();
              $DB->execute($alg_usr_sql, 0, 1, $inserted_alg->{'num'});
              $args{'severity'} = 'New Severity';
              IBEX::AlgMed::edit_alg_med($type, $patient, $SITE, 0, \%args, $ORG, $DB);
              my $new_alg = get_alg($inserted_alg->{'num'});
              isnt($new_alg->{'severity'}, $args{'severity'}, "Allergy severity not edited when a user has edited the allergy");
              is($new_alg->{'datechg'}, $inserted_alg->{'datechg'}, 'alg.datechg is still the same');
              my $last_line = last_chart_line($chart_file);
              unlike($last_line, qr/^cSeverity:=$args{'severity'}/, 'Allergy information was not edited in chart');
              my $new_audit_lines = get_audit_entries($IBEX);
              cmp_ok(@{$new_audit_lines}, '==', @{$audits}, "Audit entry not created");
              ok(IBEX::AlgMed::get_errors(), 'IBEX::AlgMed has an error stored');

              # Try to edit again, but this time it should not be possible because the allergy is inactive.
              $args{'severity'} = 'Another severity';
              IBEX::AlgMed::clear_errors();
              ok(!IBEX::AlgMed::get_errors(), "Errors cleared");
              $DB->execute('UPDATE alg SET status=? WHERE num=?', IBEX::AlgMed::INACTIVE(), $inserted_alg->{'num'});
              IBEX::AlgMed::edit_alg_med($type, $patient, $SITE, 0, \%args, $ORG, $DB);
              my @errors = IBEX::AlgMed::get_errors();
              if(ok(@errors, "Errors stored from invalid data")) {
                is($errors[-1]->{'type'}, IBEX::AlgMed::ALGMED_NOT_FOUND(), "Correct error type stored");
                IBEX::AlgMed::clear_errors();
                ok(!IBEX::AlgMed::get_errors(), "Errors cleared");
              }
              
              # One more edit attempt, but this time we should see a database error because of bad data
              $DB->execute('UPDATE alg SET status=?, usrchg=? WHERE num=?', IBEX::AlgMed::ACTIVE(), 0, $inserted_alg->{'num'});
              $args{'severity'} = 'This severity is way too long to fit in the alg table, and if we try to put it in, things are going to break.  Oh no!';
              IBEX::AlgMed::edit_alg_med($type, $patient, $SITE, 0, \%args, $ORG, $DB);
              ok(IBEX::AlgMed::get_errors(), "Errors stored from invalid data");
              IBEX::AlgMed::clear_errors();

              $args{'reaction'} = 'Reaction';
              $args{'severity'} = 'Severity';
              $args{'cmt'} = 'This is my comment';
              $args{'source'} = '';
              my $line = last_chart_line($chart_file);

              # chart_alg_med failure test
              my $line = last_chart_line($chart_file);
              is(IBEX::AlgMed::chart_alg_med($DB, $patient, $SITE, $ORG, IBEX::Time::timestamp_no_seconds(), 0), undef, "Empty return from invalid call to chart_alg_med");
              my $last_line = last_chart_line($chart_file);
              is($last_line, $line, "Chart content unchanged by bad call to chart_alg_med");

              $finds[-1] = ($compare{'drug'} eq $ct_drug && $accept_coded_allergies eq 'Y') ? ('^c-=Entered brand: ' . $compare{'name'} . ' -- ' . $args{'cmt'}) : ('^c-=' . $args{'cmt'});
              IBEX::AlgMed::edit_alg_med($type, $patient, $SITE, 0, \%args, $ORG, $DB);
              my $cur_check = join('&', @finds);
              my $last_line  = last_chart_line($chart_file);
              if ($auto_confirm eq 'Y') {
                like($last_line, qr/\Q$cur_check/, 'Allergy information edits appear in chart');
                like($last_line, qr/\Q=by Interface/, 'Interface user information written');
              } else {
                is($last_line, $line, "Chart content unchanged by edit when auto-confirm is off");
              }
              my $new_audit_lines = get_audit_entries($IBEX);
              if ($inserted_alg->{'actionstatus'} ne IBEX::AlgMed::UNCONFIRMED() && $type eq IBEX::AlgMed::ALLERGIES()) {
                cmp_ok(@{$new_audit_lines}, ">", @{$audits}, "Audit entry created by editing cmt");
              } else {
                cmp_ok(@{$new_audit_lines}, '==', @{$audits}, "No audit entry created by editing cmt");
              }

              # Inactivate - invalid information
              $args{'db'} = $DB;
              $args{'ibex'} = $patient;
              $args{'site'} = $SITE;
              $args{'org'} = $ORG;
              $args{'type'} = $type;
              $args{'user'} = 0;
              IBEX::AlgMed::clear_errors();
              delete $args{'num'};
              my ($old_drug, $old_cat, $old_class, $old_name) = delete @args{'drug','cat','class','name'};
              $args{'drug'} = 'd3';
              $args{'cat'} = '1';
              $args{'class'} = '1';
              $args{'name'} = 'CT';
              $args{'new_status'} = IBEX::AlgMed::INACTIVE();
              my $ret = IBEX::AlgMed::activate_inactivate_alg_med(\%args);
              ok(!$ret, "Received error from activate_inactivate_alg_med with incorrect info");
              my @errs = IBEX::AlgMed::get_errors();
              if (@errs) {
                like($errs[-1]->{'error'}, qr/Cannot find.+allergy.+inactivate/i, 'Error message contains useful information');
                my $audits = get_audit_entries($IBEX);
                cmp_ok(@{$audits}, "==", @{$new_audit_lines}, "Audit entry not created by failed inactivation attempt");
                IBEX::AlgMed::clear_errors();
                ok(!IBEX::AlgMed::get_errors(), "Errors cleared");
              }
              
              # Inactivate - valid information
              IBEX::AlgMed::clear_errors();
              delete $args{'num'};
              @args{'drug','cat','class','name'} = ($old_drug, $old_cat, $old_class, $old_name);
              $DB->execute($alg_usr_sql, 0, 0, $inserted_alg->{'num'});
              my $current_alg = get_alg($inserted_alg->{'num'});
              is($current_alg->{'status'}, IBEX::AlgMed::ACTIVE(), 'Allergy is currently active');
              @args{'addchart', 'inactchart'} = {{}, {}};
              my $previous_last_line = last_chart_line($chart_file);
              IBEX::AlgMed::activate_inactivate_alg_med(\%args);
              my $inactive_alg = get_alg($inserted_alg->{'num'});
              is($inactive_alg->{'status'}, IBEX::AlgMed::INACTIVE(), 'Allergy inactivated by interface');
              if ($current_alg->{'actionstatus'} ne IBEX::AlgMed::UNCONFIRMED()) {              
                like(last_chart_line($chart_file), qr/\Q^c=Removed&^c=by Interface/, 'Inactivation entry written for interface');
              } else {
                is(last_chart_line($chart_file), $previous_last_line, 'Inactivating unconfirmed allergy did not change the chart');
              }
              my $audits = get_audit_entries($IBEX);              
              cmp_ok(@{$audits}, ">", @{$new_audit_lines}, "Audit entry created by inactivating");

              # Reactivate - invalid information
              IBEX::AlgMed::clear_errors();
              delete $args{'num'};
              $args{'drug'} = 'd3';
              $args{'cat'} = '1';
              $args{'class'} = '1';
              $args{'name'} = 'CT';
              $args{'new_status'} = IBEX::AlgMed::ACTIVE();
              my $ret = IBEX::AlgMed::activate_inactivate_alg_med(\%args);
              ok(!$ret, "Received error from activate_inactivate_alg_med with incorrect info");
              my @errs = IBEX::AlgMed::get_errors();
              if (@errs) {
                like($errs[-1]->{'error'}, qr/Cannot find.+allergy.+\sactivate/i, 'Error message contains useful information');
                my $new_audits = get_audit_entries($IBEX);
                cmp_ok(@{$new_audits}, "==", @{$audits}, "Audit entry not created by failed inactivation attempt");
                IBEX::AlgMed::clear_errors();
                ok(!IBEX::AlgMed::get_errors(), "Errors cleared");
              }
              
              # Reactivate - valid information
              IBEX::AlgMed::clear_errors();
              delete $args{'num'};
              @args{'drug','cat','class','name'} = ($old_drug, $old_cat, $old_class, $old_name);
              @args{'addchart', 'inactchart'} = ([], []);
              $args{'nct_file'} = IBEX::CHART::get_chart_file($SITE, $patient);
              my $previous_last_line = last_chart_line($chart_file);
              IBEX::AlgMed::activate_inactivate_alg_med(\%args);
              my $active_alg = get_alg($inserted_alg->{'num'});
              is($active_alg->{'status'}, IBEX::AlgMed::ACTIVE(), 'Allergy activated by interface');
              unshift(@finds, '^c=Restored');
              my $end = pop(@finds);
              push(@finds, '^c=by Interface', $end);
              my $cur_check = join('&', @finds);
              my $last_line = last_chart_line($chart_file);
              if ($current_alg->{'actionstatus'} ne IBEX::AlgMed::UNCONFIRMED()) {
                unless(like($last_line, qr/\Q$cur_check/, 'Allergy restoration information appears correct for interface')) {
                  exit unless $debugging; 
                }
                like($last_line, qr/\Q=by Interface/, 'Interface user information written');
              } else {
                is($last_line, $previous_last_line, 'Activating unconfirmed allergy did not change the chart');
              }
              my $new_audits = get_audit_entries($IBEX);
              cmp_ok(@{$new_audits}, ">", @{$audits}, "Audit entry created by activating");

              my @fields = qw(reaction severity source);
              @args{@fields} = ('') x @fields;
              IBEX::AlgMed::edit_alg_med($type, $patient, $SITE, 0, \%args, $ORG, $DB);
              my $new_alg = get_alg($inserted_alg->{'num'});
              my $last_line = last_chart_line($chart_file);
              foreach(@fields) {
                is($new_alg->{$_}, '', "Allergy $_ removed via edit");
                unlike($last_line, qr/\Q$_/, "Allergy $_ not present in chart entry");
              }

              @args{@fields} = (map { ucfirst($_) } @fields);
              my $line = last_chart_line($chart_file);
              IBEX::AlgMed::edit_alg_med($type, $patient, $SITE, 0, \%args, $ORG, $DB);
              my $new_alg = get_alg($inserted_alg->{'num'});
              my $last_line = last_chart_line($chart_file);
              if ($auto_confirm eq 'Y') {
                foreach(@fields) {
                  my $check = ucfirst($_);
                  is($new_alg->{$_}, $args{$_}, "Allergy $_ added via edit");
                  like($last_line, qr/\Q$check/, "Allergy $_ present in chart entry");
                }
              } else {
                is($last_line, $line, "Chart content unchanged by edit when auto-confirm is off");
              }

              delete @args{@fields, 'addchart', 'inactchart'};
              my $cmt = 'A comment';
              $args{'cmt'} = $cmt;
              my $line = last_chart_line($chart_file);
              IBEX::AlgMed::edit_alg_med($type, $patient, $SITE, 0, \%args, $ORG, $DB);
              my $new_alg = get_alg($inserted_alg->{'num'});
              my $last_line = last_chart_line($chart_file);
              if ($auto_confirm eq 'Y') {
                foreach(@fields) {
                  my $check = ucfirst($_);
                  is($new_alg->{$_}, $check, "Allergy $_ unchanged via edit when not provided");
                  like($last_line, qr/\Q$check/, "Allergy $_ still present in chart entry");
                  if ($compare{'drug'} eq $ct_drug && $accept_coded_allergies eq 'Y') {
                    is($new_alg->{'entered_name'}, $compare{'name'}, 'Entered name is present after edit');
                  }
                  is($new_alg->{'cmt'}, $cmt, "Allergy comment added via edit");
                  like($last_line, qr/\Q$cmt/, "Allergy comment present in chart entry");
                }
              } else {
                is($last_line, $line, "Chart content unchanged by edit when auto-confirm is off");
              }
              
              # Restore lack of comment
              $args{'cmt'} = '';
              IBEX::AlgMed::edit_alg_med($type, $patient, $SITE, 0, \%args, $ORG, $DB);
              my $new_alg = get_alg($inserted_alg->{'num'});
              my $last_line = last_chart_line($chart_file);              
              unlike($last_line, qr/\Q$cmt/, 'Allergy comment no longer present in chart entry');
              is($new_alg->{'cmt'}, $args{'cmt'}, 'Allergy comment no longer present in db entry');

            # Testing current medications
            } else {
              my $chart = ($patient eq $IBEX_HST ? $hst_chart_file : $chart_file);
              ok($insert, "Inserted current med $args{'name'}");
              unless(ok(!IBEX::AlgMed::get_errors(), 'IBEX::AlgMed does not have errors')) {
                diag("Last error recorded: " . IBEX::AlgMed::get_last_error()->{'error'});
              }

              my $inserted_med = $DB->select_row("SELECT TOP 1 * FROM alg WHERE type=? AND ibex=? AND site=? AND status=? ORDER BY num DESC", $type, $patient, $SITE, IBEX::AlgMed::ACTIVE());
              ok((($insert_time - $inserted_med->{'dateadd'}) <= 1), 'alg.dateadd is correct');
              unlike($inserted_med->{'datechg'}, qr/\S/, 'alg.datechg is blank');
              is($inserted_med->{'usr'}, '0', 'alg.usr is correct');
              push(@inserts, $inserted_med->{'num'});

              my $new_audit_lines = get_audit_entries($patient);
              cmp_ok(@{$new_audit_lines}, "==", @{$original_audit_lines}, "Audit entry not created by insert for current med");

              if ($compare{'should_change'} && ref $compare{'should_change'} eq ref []) {
                foreach(@{$compare{'should_change'}}) {
                  isnt($inserted_med->{$_}, $compare{$_}, "current med element '$_' was changed by insert of $args{'name'}");
                }
              }

              # Do some edits
              my $previous_last_line = last_chart_line($chart);
              delete $args{'no_num_lookup'};
              my @finds;
              foreach(qw(dose unit route sched taken)) {
                $args{$_} = ucfirst($_);
                IBEX::AlgMed::edit_alg_med($type, $patient, $SITE, 0, \%args, $ORG, $DB);
                my $new_med = get_alg($inserted_med->{'num'});
                is($new_med->{$_}, $args{$_}, "Current med $_ edited");
                isnt($new_med->{'datechg'}, $inserted_med->{'datechg'}, 'alg.datechg updated');
                is($new_med->{'usrchg'}, '0', 'alg.usrchg updated');

                my $find_text = ($_ eq 'taken' ? "Last Taken: $args{$_}" : $args{$_});
                $finds[-1] .= '.' if ($_ eq 'taken');
                push(@finds, $find_text);
                my $cur_check = join(' ', @finds);
                my $last_line = last_chart_line($chart);
                if ($auto_confirm eq 'Y') {
                  like($last_line, qr/\Q$cur_check/, 'Current med information edits appear in chart');
                  like($last_line, qr/\Q=by Interface/, 'Interface user information written');
                } else {
                  is($last_line, $previous_last_line, 'Unconfirmed current med edit did not write to chart');
                }
              }

              $args{'cmt'} = 'This is my comment';
              my $cmt = ($compare{'drug'} eq $ct_drug && $accept_coded_allergies eq 'Y') ? ('Entered brand: ' . $compare{'name'} . ' -- ' . $args{'cmt'}) : $args{'cmt'};
              $finds[-1] .= '.';
              push(@finds, $cmt);
              IBEX::AlgMed::edit_alg_med($type, $patient, $SITE, 0, \%args, $ORG, $DB);
              my $cur_check = join(' ', @finds);
              my $last_line  = last_chart_line($chart);
              if ($auto_confirm eq 'Y') {
                like($last_line, qr/\Q$cur_check/, 'Current med information edits appear in chart');
                like($last_line, qr/\Q=by Interface/, 'Interface user information written');
              } else {
                is($last_line, $previous_last_line, 'Unconfirmed current med edit did not write to chart');
              }

              my $new_audit_lines = get_audit_entries($patient);
              cmp_ok(@{$new_audit_lines}, "==", @{$original_audit_lines}, "Audit entries not created by edits for current med");

              # Try to edit again, but this time the interface should not be able
              # to edit because the provided information is incorrect.
              my ($old_drug, $old_cat, $old_class, $old_name) = delete @args{'drug','cat','class','name'};
              $args{'drug'} = 'd3';
              $args{'cat'} = '1';
              $args{'class'} = '1';
              $args{'name'} = 'CT';

              IBEX::AlgMed::clear_errors();
              $args{'reaction'} = 'New Reaction';
              my $ret = IBEX::AlgMed::edit_alg_med($type, $patient, $SITE, 0, \%args, $ORG, $DB);
              ok(!$ret, "Got an error return back from edit_alg_med with invalid information");
              my $new_audit_lines = get_audit_entries($patient);
              cmp_ok(@{$new_audit_lines}, "==", @{$original_audit_lines}, "Audit entries not created by failed edit for current med");
              my @errs = IBEX::AlgMed::get_errors();
              if(ok(@errs, 'IBEX::AlgMed has an error stored')) {
                like($errs[-1]->{'error'}, qr/Cannot.+current med.+edit/i, 'Error message contains useful information');
              }
              # One more edit attempt, but this time we should see a database error because of bad data
              IBEX::AlgMed::clear_errors();
              @args{'drug','cat','class','name'} = ($old_drug, $old_cat, $old_class, $old_name);
              ok(!IBEX::AlgMed::get_errors(), "Errors cleared");
              $args{'route'} = 'This route is way too long to fit in the alg table, and if we try to put it in, things are going to break.  Oh no!';
              IBEX::AlgMed::edit_alg_med($type, $patient, $SITE, 0, \%args, $ORG, $DB);
              ok(IBEX::AlgMed::get_errors(), "Errors stored from invalid data");
              IBEX::AlgMed::clear_errors();
              $args{'route'} = 'Route';

              # Inactivate
              delete $args{'num'};
              $args{'db'} = $DB;
              $args{'ibex'} = $patient;
              $args{'site'} = $SITE;
              $args{'org'} = $ORG;
              $args{'type'} = $type;
              $args{'new_status'} = IBEX::AlgMed::INACTIVE();
              $args{'user'} = 0;
              my $current_med = get_alg($inserted_med->{'num'});
              is($current_med->{'status'}, IBEX::AlgMed::ACTIVE(), 'Current med is currently active');
              IBEX::AlgMed::activate_inactivate_alg_med(\%args);
              my $inactive_med = get_alg($inserted_med->{'num'});
              is($inactive_med->{'status'}, IBEX::AlgMed::INACTIVE(), 'Current med inactivated by interface');
              like(last_chart_line($chart), qr/\Q:0|-1|||/, 'Inactivation entry written for interface');
              my $audits = get_audit_entries($patient);
              cmp_ok(@{$audits}, "==", @{$original_audit_lines}, "Audit entry not created by inactivating current med");
            }
          }
        }
        $DB->execute("DELETE FROM alg WHERE num IN(" . join(',', @inserts) . ")");
        $DB->execute("DELETE from alg_audit WHERE num IN(" . join(',', @inserts) . ")");
      }
    }
  }
}

# Enable accepting of coded allergies
substr($ORG{'opts'}, IBEX::OrgOptions::ACCEPT_CODED_ALG(), 1, IBEX::OrgOptions::YES());

# Test confirming of unconfirmed allergies/current meds
my @unconfirmed;
while(my $res = $DB->select_rows("SELECT * FROM alg WHERE ibex=? AND actionstatus=?", $IBEX, IBEX::AlgMed::UNCONFIRMED())) {
  $res->{'actionstatus'} = IBEX::AlgMed::CONFIRMED();
  push(@unconfirmed, $res);
}
my $sql = 'UPDATE alg SET type=? WHERE num=?';
my $med = $unconfirmed[0];
$DB->execute($sql, IBEX::AlgMed::CURRENT_MEDICATIONS(), $med->{'num'});
$med->{'type'} = IBEX::AlgMed::CURRENT_MEDICATIONS();
$med->{'dose'} = 100;
$med->{'unit'} = 'mgr';
$med->{'route'} = 'RTE';
$med->{'sched'} = 'daily';
$med->{'taken'} = 'breakfast';
$med->{'cmt'} = 'My med';

$DB->execute($sql, IBEX::AlgMed::ALLERGIES(), $unconfirmed[-1]->{'num'});
$unconfirmed[-1]->{'type'} = IBEX::AlgMed::ALLERGIES();

foreach(@unconfirmed) {
  IBEX::AlgMed::clear_errors();
  IBEX::AlgMed::enter_alg_info($_->{'type'}, $IBEX, $SITE, 1, $_);
  unless(ok(!IBEX::AlgMed::get_errors(), "No errors encountered when confirming unconfirmed $_->{'type'} entry '$_->{'name'}'")) {
    my $last_error = IBEX::AlgMed::get_last_error();
    diag("Last error type recorded: '" . $last_error->{'type'} . "'");
    diag("Last error message recorded: '" . $last_error->{'error'} . "'");
  }
  my $entry = get_alg($_->{'num'});
  is($entry->{'actionstatus'}, IBEX::AlgMed::CONFIRMED(), 'Unconfirmed entry is now confirmed');

  # Now this should fail because the data is bad
  $DB->execute('UPDATE alg SET actionstatus=? WHERE num=?', IBEX::AlgMed::UNCONFIRMED(), $_->{'num'});
  $_->{'severity'} = 'This severity is way too long to fit in the alg table, and if we try to put it in, things are going to break.  Oh no!';
  $_->{'route'} = 'This route is way too long to fit in the alg table, and if we try to put it in, things are going to break.  Oh no!';

  IBEX::AlgMed::clear_errors();
  IBEX::AlgMed::enter_alg_info($_->{'type'}, $IBEX, $SITE, 1, $_);
  my @errors = IBEX::AlgMed::get_errors();
  ok(@errors, "Errors encountered while confirming unconfirmed entries");
  is($errors[-1]->{'type'}, IBEX::AlgMed::DB_UPDATE_FAILURE(), 'Error type set correctly');
}
IBEX::AlgMed::clear_errors();

my $new_med = $DB->select_row('SELECT * FROM alg WHERE num=?', $med->{'num'});
foreach ('dose', 'unit', 'sched', 'taken', 'cmt') {
  is($new_med->{$_}, $med->{$_}, "$_ updated through enter_alg_info for med"); 
}
is($new_med->{'usrchg'}, 0, 'usrchg set to 0 through enter_alg_info for med');
is($new_med->{'datechg'}, '', 'datechg set to empty through enter_alg_info for med');

$new_med->{'on_patient'} = 1;
$new_med->{'actionstatus'} = IBEX::AlgMed::UNCONFIRMED();
$DB->execute('UPDATE alg SET actionstatus=? WHERE num=?', $new_med->{'actionstatus'}, $new_med->{'num'});

$new_med->{'store'} = {};
IBEX::AlgMed::enter_alg_info($new_med->{'type'}, $IBEX, $SITE, 1, $new_med);
my $new_med_2 = $DB->select_row('SELECT * FROM alg WHERE num=?', $new_med->{'num'});
like($new_med_2->{'datechg'}, qr/\S/, 'datechg set to value through enter_alg_info for med on patient');
is($new_med_2->{'usrchg'}, 1, 'usrchg set to provided user through enter_alg_info for med on patient');
ok(exists $new_med->{'store'}->{$new_med->{'num'}}, 'alg.num set in store through enter_alg_info for med on patient');

IBEX::AlgMed::clear_errors();

my $args = {
  'db' => $DB,
};

$args->{'ibex'} = $IBEX_HST;
IBEX::AlgMed::_set_interface_arguments($args);
is($args->{'ibex'}, $IBEX_HST, 'Ibex number unchanged without valid type');

$args->{'type'} = IBEX::AlgMed::CURRENT_MEDICATIONS();
IBEX::AlgMed::_set_interface_arguments($args);
is($args->{'ibex'}, $IBEX_HST, 'Ibex number unchanged without valid type');

$args->{'type'} = IBEX::AlgMed::ALLERGIES();
IBEX::AlgMed::_set_interface_arguments($args);
is($args->{'ibex'}, $IBEX_HST, 'Ibex number unchanged without valid site');

$args->{'site'} = $SITE;
IBEX::AlgMed::_set_interface_arguments($args);
is($args->{'ibex'}, $IBEX, 'Ibex number changed to most recent visit');

delete $args->{'ibex'};
$args->{'medrec'} = $MEDREC;
IBEX::AlgMed::_set_interface_arguments($args);
is($args->{'ibex'}, $IBEX, 'Ibex number retrieved from medrec');

$args->{'user'} = 1;
IBEX::AlgMed::_set_interface_arguments($args);
is($args->{'ibex'}, $IBEX, 'Ibex number remained when provided with medrec and valid user');

delete $args->{'user'};
IBEX::AlgMed::_set_interface_arguments($args);
is($args->{'ibex'}, $IBEX, 'Ibex number remained when provided with medrec and invalid user');

my $alg = $DB->select_row("SELECT top 1 * FROM alg WHERE ibex=? AND site=? AND type=? AND status=? AND drug>0 AND name>' '", $IBEX, $SITE, IBEX::AlgMed::ALLERGIES(), IBEX::AlgMed::ACTIVE());
$args->{'no_num_lookup'} = 1;
$args->{'num'} = 0;
IBEX::AlgMed::_set_interface_arguments($args);
is($args->{'num'}, 0, 'Alg lookup not performed with no_num_lookup provided');

delete $args->{'no_num_lookup'};
IBEX::AlgMed::_set_interface_arguments($args);
is($args->{'num'}, undef, 'Alg lookup not performed without valid drug/name provided');

$args->{'name'} = $alg->{'name'};
IBEX::AlgMed::_set_interface_arguments($args);
is($args->{'num'}, undef, 'Did not find correct alg.num when given name only - no dnum');
is($args->{'drug'}, FREE_TEXT, 'Drug converted to free text without dnum'); 

delete $args->{'num'};
delete $args->{'name'};
$args->{'drug'} = $alg->{'drug'};
IBEX::AlgMed::_set_interface_arguments($args);
is($args->{'num'}, $alg->{'num'}, 'Found correct alg.num when given dnum');

delete $args->{'num'};
$args->{'name'} = $alg->{'name'};
IBEX::AlgMed::_set_interface_arguments($args);
is($args->{'num'}, $alg->{'num'}, 'Found correct alg.num when given name and dnum');

$args->{'no_num_lookup'} = 1;
$args->{'num'} = 1;
IBEX::AlgMed::_set_interface_arguments($args);
is($args->{'num'}, 1, 'Kept provided alg.num when given num and told not to do lookup');

delete $args->{'no_num_lookup'};
$args->{'num'} = 1;
IBEX::AlgMed::_set_interface_arguments($args);
is($args->{'num'}, 1, 'Kept provided alg.num when given num and told to do lookup');


# Test resolve_codes
my @reactions  = grep { $_->{'type'} eq IBEX::AlgMed::ALLERGY_REACTION_TYPE()      } @{$inserts{'idx'}};
my @severities = grep { $_->{'type'} eq IBEX::AlgMed::ALLERGY_SEVERITY_TYPE()      } @{$inserts{'idx'}};
my @sources    = grep { $_->{'type'} eq IBEX::AlgMed::ALLERGY_SOURCE_TYPE()        } @{$inserts{'idx'}};
my @units      = grep { $_->{'type'} eq IBEX::AlgMed::MEDICATION_UNIT_TYPE()       } @{$inserts{'idx'}};
my @routes     = grep { $_->{'type'} eq IBEX::AlgMed::MEDICATION_ROUTE_TYPE()      } @{$inserts{'idx'}};
my @schedules  = grep { $_->{'type'} eq IBEX::AlgMed::PRESCRIPTION_SCHEDULE_TYPE() } @{$inserts{'idx'}};

my @items = (
  {'type' => IBEX::AlgMed::ALLERGIES()},
  {'type' => IBEX::AlgMed::ALLERGIES(), 'data_source' => IBEX::AlgMed::EXTERNAL_SOURCE(), 'reaction' => 'reaction'},
  {'type' => IBEX::AlgMed::ALLERGIES(), 'data_source' => IBEX::AlgMed::EXTERNAL_SOURCE(), 'reaction' => $reactions[0]->{'id'},},
  {'type' => IBEX::AlgMed::ALLERGIES(), 'data_source' => IBEX::AlgMed::EXTERNAL_SOURCE(), 'reaction' => 'reaction', 'sensitive' => 'sensitive'},
  {'type' => IBEX::AlgMed::ALLERGIES(), 'data_source' => IBEX::AlgMed::EXTERNAL_SOURCE(), 'reaction' => 'reaction', 'sensitive' => $reactions[0]->{'id'}},
  {'type' => IBEX::AlgMed::ALLERGIES(), 'data_source' => IBEX::AlgMed::EXTERNAL_SOURCE(), 'reaction' => 'reaction', 'sensitive' => 'sensitive',           'sensitive_desc' => ''},
  {'type' => IBEX::AlgMed::ALLERGIES(), 'data_source' => IBEX::AlgMed::EXTERNAL_SOURCE(), 'reaction' => 'reaction', 'sensitive' => $reactions[0]->{'id'}, 'sensitive_desc' => ''},
  {'type' => IBEX::AlgMed::ALLERGIES(), 'data_source' => IBEX::AlgMed::EXTERNAL_SOURCE(), 'reaction' => 'reaction', 'sensitive' => 'sensitive',           'sensitive_desc' => 'Sensitivity Description'},
  {'type' => IBEX::AlgMed::ALLERGIES(), 'data_source' => IBEX::AlgMed::EXTERNAL_SOURCE(), 'reaction' => 'reaction', 'sensitive' => $reactions[0]->{'id'}, 'sensitive_desc' => 'Sensitivity Description'},
  {'type' => IBEX::AlgMed::ALLERGIES(), 'data_source' => IBEX::AlgMed::EXTERNAL_SOURCE(), 'reaction' => 'reaction', 'sensitive' => 'sensitive',           'severity' => 'severity'},
  {'type' => IBEX::AlgMed::ALLERGIES(), 'data_source' => IBEX::AlgMed::EXTERNAL_SOURCE(), 'reaction' => 'reaction', 'sensitive' => $reactions[0]->{'id'}, 'sensitive_desc' => 'Sensitivity Description'},
  {'type' => IBEX::AlgMed::ALLERGIES(), 'data_source' => IBEX::AlgMed::EXTERNAL_SOURCE(), 'reaction' => 'reaction', 'sensitive' => 'reaction',            'sensitive_desc' => 'Sensitivity Description'},
  {'type' => IBEX::AlgMed::ALLERGIES(), 'data_source' => IBEX::AlgMed::EXTERNAL_SOURCE(), 'reaction' => 'reaction', 'sensitive' => 'reaction',            'severity' => 'severity'},
  {'type' => IBEX::AlgMed::ALLERGIES(), 'data_source' => IBEX::AlgMed::EXTERNAL_SOURCE(), 'reaction' => 'reaction', 'sensitive' => $reactions[0]->{'id'}, 'severity' => 'severity'},
  {'type' => IBEX::AlgMed::ALLERGIES(), 'data_source' => IBEX::AlgMed::EXTERNAL_SOURCE(), 'reaction' => 'reaction', 'sensitive' => $reactions[0]->{'id'}, 'severity' => ''},
  {'type' => IBEX::AlgMed::ALLERGIES(), 'data_source' => IBEX::AlgMed::EXTERNAL_SOURCE(), 'reaction' => 'reaction', 'sensitive' => $reactions[0]->{'id'}, 'severity' => $severities[0]->{'id'}},
  {'type' => IBEX::AlgMed::ALLERGIES(), 'data_source' => IBEX::AlgMed::EXTERNAL_SOURCE(), 'reaction' => 'reaction', 'sensitive' => 'sensitive',           'severity' => 'severity', 'severity_desc' => ''},
  {'type' => IBEX::AlgMed::ALLERGIES(), 'data_source' => IBEX::AlgMed::EXTERNAL_SOURCE(), 'reaction' => 'reaction', 'sensitive' => 'sensitive',           'severity' => $severities[0]->{'id'}, 'severity_desc' => ''},
  {'type' => IBEX::AlgMed::ALLERGIES(), 'data_source' => IBEX::AlgMed::EXTERNAL_SOURCE(), 'reaction' => 'reaction', 'sensitive' => $reactions[0]->{'id'}, 'severity' => 'severity', 'severity_desc' => ''},
  {'type' => IBEX::AlgMed::ALLERGIES(), 'data_source' => IBEX::AlgMed::EXTERNAL_SOURCE(), 'reaction' => 'reaction', 'sensitive' => $reactions[0]->{'id'}, 'severity' => $severities[0]->{'id'}, 'severity_desc' => ''},
  {'type' => '',                        'data_source' => IBEX::AlgMed::EXTERNAL_SOURCE(), 'reaction' => 'reaction', 'sensitive' => 'sensitive',           'severity' => '',         'severity_desc' => 'Severity Description'},
  {'type' => IBEX::AlgMed::ALLERGIES(), 'data_source' => IBEX::AlgMed::EXTERNAL_SOURCE(), 'reaction' => 'reaction', 'sensitive' => 'sensitive',           'severity' => 'severity', 'severity_desc' => 'Severity Description'},
  {'type' => IBEX::AlgMed::ALLERGIES(), 'data_source' => IBEX::AlgMed::EXTERNAL_SOURCE(), 'reaction' => 'reaction', 'sensitive' => $reactions[0]->{'id'}, 'severity' => $severities[0]->{'id'}, 'severity_desc' => 'Severity Description'},
  {'type' => IBEX::AlgMed::CURRENT_MEDICATIONS()},
  {'type' => IBEX::AlgMed::CURRENT_MEDICATIONS(), 'data_source' => IBEX::AlgMed::EXTERNAL_SOURCE()},
  {'type' => IBEX::AlgMed::CURRENT_MEDICATIONS(), 'unit' => '',                'route' => '',                 'sched' => ''},
  {'type' => IBEX::AlgMed::CURRENT_MEDICATIONS(), 'unit' => 'Unit',            'route' => '',                 'sched' => ''},
  {'type' => IBEX::AlgMed::CURRENT_MEDICATIONS(), 'unit' => $units[0]->{'id'}, 'route' => '',                 'sched' => ''},
  {'type' => IBEX::AlgMed::CURRENT_MEDICATIONS(), 'unit' => '',                'route' => 'Route',            'sched' => ''},
  {'type' => IBEX::AlgMed::CURRENT_MEDICATIONS(), 'unit' => '',                'route' => $routes[0]->{'id'}, 'sched' => ''},
  {'type' => IBEX::AlgMed::CURRENT_MEDICATIONS(), 'unit' => '',                'route' => '',                 'sched' => 'Schedule'},
  {'type' => IBEX::AlgMed::CURRENT_MEDICATIONS(), 'unit' => '',                'route' => '',                 'sched' => $schedules[0]->{'id'}},
);
foreach(@items) {
  my $severity = $_->{'severity'};
  IBEX::AlgMed::resolve_codes($_, $SITE);
  $alg_med->resolve_codes($_, $SITE);

  if ($_->{'type'} eq IBEX::AlgMed::ALLERGIES()) {
    if ($_->{'data_source'} eq IBEX::AlgMed::EXTERNAL_SOURCE()) {
      if ($_->{'reaction'} eq $_->{'sensitive'} && $_->{'reaction'} !~ /AlgMed/ && $_->{'sensitive_desc'} =~ /\S/) {
        is($_->{'reaction_text'}, $_->{'sensitive_desc'}, "External reaction failover worked with provided description");
      } elsif ($_->{'sensitive'} !~ /AlgMed/) {
        if ($_->{'sensitive_desc'} !~ /\S/) {
          is($_->{'reaction_text'}, "$_->{'sensitive'}", "External reaction set as code when not provided with description");
        } else {
          is($_->{'reaction_text'}, $_->{'sensitive_desc'}, "External reaction set as description when provided with description");
        }
      } else {
        is($_->{'reaction_text'}, $reactions[0]->{'misc2'}, "External reaction used PulseCheck description");
      }
      if ($severity eq $_->{'severity'} && $_->{'severity'} !~ /AlgMed/ && $_->{'severity_desc'} =~ /\S/) {
        is($_->{'severity_text'}, $_->{'severity_desc'}, "External severity failover worked with provided description");
      } elsif ($severity !~ /AlgMed/) {
        is($_->{'severity_text'}, "$severity", "External severity set as code when not provided with description");
      } else {
        is($_->{'severity_text'}, $severities[0]->{'misc2'}, "External severity used PulseCheck description");
      }
    }
  } else {
    if ($_->{'unit'} =~ /AlgMed/) {
      is($_->{'unit_text'}, $units[0]->{'name'}, "Unit text displayed as PulseCheck description");
    } else {
      is("$_->{'unit_text'}", "$_->{'unit'}", "Unit text displayed as provided (code)");
    }
    if ($_->{'route'} =~ /AlgMed/) {
      is($_->{'route_text'}, $routes[0]->{'name'}, "Route text displayed as PulseCheck description");
    } else {
      is("$_->{'route_text'}", "$_->{'route'}", "Route text displayed as provided (code)");
    }
    if ($_->{'sched'} =~ /AlgMed/) {
      is($_->{'sched_text'}, $schedules[0]->{'name'}, "Schedule text displayed as PulseCheck description");
    } else {
      is("$_->{'sched_text'}", "$_->{'sched'}", "Schedule text displayed as provided (code)");
    }
  }
}

# Test updating of CCD information
my %params = (
  'template'      => $tmpl,
  'ibex'          => $IBEX,
  'org'           => \%ORG,
  'drs'           => \%DRS,
  'site'          => $SITE,
  'rx_hold_check' => 1,
  'medrec'        => $MEDREC,
  'target'        => IBEX::AlgMed::ALLERGIES_MEDICATIONS(),
  'pat'           => \%PAT,
);
$alg_med = IBEX::AlgMed->new(%params);
$alg_med->update_ccd_info();

$params{'ibex'} = $IBEX_HST;
$params{'pat'} = \%HST;
$alg_med = IBEX::AlgMed->new(%params);
$alg_med->update_ccd_info();

$params{'ibex'} = $IBEX;
$params{'target'} = IBEX::AlgMed::ALLERGIES();
$params{'pat'} = \%PAT;
$alg_med = IBEX::AlgMed->new(%params);
$alg_med->update_ccd_info();

$params{'ibex'} = $IBEX_HST;
$params{'pat'} = \%HST;
$alg_med = IBEX::AlgMed->new(%params);
$alg_med->update_ccd_info();

my $hie_sql = 'UPDATE hie_meds SET actionstatus=?, status=? WHERE person=? AND acctnum=?';
$DB->execute($hie_sql, IBEX::AlgMed::UNCONFIRMED(), IBEX::AlgMed::ACTIVE(), $PERSON, $ACCTNUM);
$alg_med = IBEX::AlgMed->new(%params);
$alg_med->update_ccd_info();

$params{'ibex'} = $IBEX;
$params{'target'} = IBEX::AlgMed::CURRENT_MEDICATIONS();
$params{'pat'} = \%PAT;
$alg_med = IBEX::AlgMed->new(%params);
$alg_med->update_ccd_info();

$params{'ibex'} = $IBEX_HST;
$params{'pat'} = \%HST;
$alg_med = IBEX::AlgMed->new(%params);
$alg_med->update_ccd_info();

$DB->execute($hie_sql, IBEX::AlgMed::UNCONFIRMED(), IBEX::AlgMed::ACTIVE(), $PERSON_HST, $ACCTNUM_HST);
$alg_med = IBEX::AlgMed->new(%params);
$alg_med->update_ccd_info();

## Test activate_inactivate_alg_med
my $cm = $DB->select_row( "SELECT TOP 1 num,name FROM alg WHERE site=? AND type=? AND status=? AND ibex=?",
                              $SITE, IBEX::AlgMed::CURRENT_MEDICATIONS(),
                              IBEX::AlgMed::ACTIVE(), $IBEX );
my $alg = $DB->select_row( "SELECT TOP 1 num,name FROM alg WHERE site=? AND type=? AND status=? AND ibex=?",
                               $SITE, IBEX::AlgMed::ALLERGIES(), IBEX::AlgMed::ACTIVE(), $IBEX );

$params{'target'} = IBEX::AlgMed::ALLERGIES();
$alg_med = IBEX::AlgMed->new(%params);

## Inactivate allergy with no reason
my %params = (
  'num'        => $alg->{'num'},
  'db'         => $DB,
  'ibex'       => $IBEX,
  'site'       => $SITE,
  'org'        => \%ORG,
  'type'       => IBEX::AlgMed::ALLERGIES(),
  'new_status' => IBEX::AlgMed::INACTIVE(),
  'user'       => 1,
  'nct_file'   => IBEX::CHART::get_chart_file($SITE, $IBEX),
);
$alg_med->activate_inactivate_alg_med(%params);

## Check results
my $result = get_alg($alg->{'num'});
my $reason = $result->{'inactivation_reason'};
is($result->{'inactivation_reason'}, undef, 'reason is undef');
is($result->{'status'}, IBEX::AlgMed::INACTIVE(), 'status was set to inactive');
like(last_chart_line($chart_file), qr/Removed/i, 'Allergy removal entry written');

## Activate Allergy
$params{'new_status'} = IBEX::AlgMed::ACTIVE();
$params{'user'} = 0;
$alg_med->activate_inactivate_alg_med(%params);
$result = get_alg($alg->{'num'});
isnt($result->{'status'},  $params{'new_status'}, 'Interface could not activate allergy that was edited by a user');

$DB->execute($alg_usr_sql, 0, 0, $params{'num'});
$params{'user'} = 1;
$alg_med->activate_inactivate_alg_med(%params);

## Check results
$result = get_alg($alg->{'num'});
$reason = $result->{'inactivation_reason'};
is($result->{'inactivation_reason'}, undef, 'reason is undef');
is($result->{'status'}, IBEX::AlgMed::ACTIVE(), 'status was set to active');
like(last_chart_line($chart_file), qr/Restored/i, 'Allergy restore entry written');

## Inactivate allergy with reason
$params{'new_status'} = IBEX::AlgMed::INACTIVE();
$params{'reason'} = 'My reason';
$params{'user'} = 0;
$alg_med->activate_inactivate_alg_med(%params);

$result = get_alg($alg->{'num'});
isnt($result->{'inactivation_reason'}, $params{'reason'}, 'Interface could not inactivate allergy that was edited by a user');

$DB->execute($alg_usr_sql, 0, 0, $params{'num'});
$params{'user'} = 1;
$alg_med->activate_inactivate_alg_med(%params);

## Check results
$result = get_alg($alg->{'num'});
$reason = $result->{'inactivation_reason'};
is($result->{'inactivation_reason'}, 'My reason', 'reason is "My reason"');
is($result->{'status'}, IBEX::AlgMed::INACTIVE(), 'status was set to inactive');
my $last_line = last_chart_line($chart_file);
like($last_line, qr/Removed.+\Q$params{'reason'}/i, 'Allergy removal entry with reason written');

# Interface activation attempt on an entry added by a user
$params{'new_status'} = IBEX::AlgMed::ACTIVE();
delete $params{'user'};
$DB->execute($alg_usr_sql, 1, 0, $params{'num'});
ok(!$alg_med->activate_inactivate_alg_med(%params), 'Failure return from activate_inactivate_alg_med');
$result = get_alg($alg->{'num'});
is($result->{'status'}, IBEX::AlgMed::INACTIVE(), 'Database record not changed');
is(IBEX::AlgMed::get_last_error()->{'type'}, IBEX::AlgMed::CANNOT_EDIT_ALG(), "Got 'cannot edit allergy' error type back for interface activation of a user-entered allergy");
my $new_last_line = last_chart_line($chart_file);
is($new_last_line, $last_line, "Chart unchanged");

# Interface activation attempt on an entry changed by a user
$DB->execute($alg_usr_sql, 0, 1, $params{'num'});
ok(!$alg_med->activate_inactivate_alg_med(%params), 'Failure return from activate_inactivate_alg_med');
$result = get_alg($alg->{'num'});
is($result->{'status'}, IBEX::AlgMed::INACTIVE(), 'Database record not changed');
is(IBEX::AlgMed::get_last_error()->{'type'}, IBEX::AlgMed::CANNOT_EDIT_ALG(), "Got 'cannot edit allergy' error type back for interface activation of a user-changed allergy");
my $last_line = last_chart_line($chart_file);
is($new_last_line, $last_line, "Chart unchanged");

# User activation attempt on an entry changed by another user
$params{'user'} = 3;
$DB->execute($alg_usr_sql, 1, 2, $params{'num'});
ok($alg_med->activate_inactivate_alg_med(%params), 'Success return from activate_inactivate_alg_med for activation');
$result = get_alg($alg->{'num'});
is($result->{'status'}, IBEX::AlgMed::ACTIVE(), 'Database record changed');
my $new_last_line = last_chart_line($chart_file);
isnt($new_last_line, $last_line, "Chart changed");

# User inactivation attempt on an entry changed by another user
$params{'new_status'} = IBEX::AlgMed::INACTIVE();
$DB->execute($alg_usr_sql, 1, 2, $params{'num'});
ok($alg_med->activate_inactivate_alg_med(%params), 'Success return from activate_inactivate_alg_med for inactivation');
$result = get_alg($alg->{'num'});
is($result->{'status'}, IBEX::AlgMed::INACTIVE(), 'Database record changed');
my $last_line = last_chart_line($chart_file);
isnt($new_last_line, $last_line, "Chart changed");

# User activation attempt on an entry added by another user
$params{'new_status'} = IBEX::AlgMed::ACTIVE();
$DB->execute($alg_usr_sql, 2, 0, $params{'num'});
ok($alg_med->activate_inactivate_alg_med(%params), 'Success return from activate_inactivate_alg_med for activation');
$result = get_alg($alg->{'num'});
is($result->{'status'}, IBEX::AlgMed::ACTIVE(), 'Database record changed');
my $new_last_line = last_chart_line($chart_file);
isnt($new_last_line, $last_line, "Chart changed");

# Inactivate again
$params{'new_status'} = IBEX::AlgMed::INACTIVE();
$DB->execute($alg_usr_sql, 1, 2, $params{'num'});
ok($alg_med->activate_inactivate_alg_med(%params), 'Success return from activate_inactivate_alg_med for inactivation');
$result = get_alg($alg->{'num'});
is($result->{'status'}, IBEX::AlgMed::INACTIVE(), 'Database record changed');

$alg_med = IBEX::AlgMed->new(
                              'template'      => $tmpl,
                              'ibex'          => $IBEX_HST,
                              'org'           => \%ORG,
                              'drs'           => \%DRS,
                              'site'          => $SITE,
                              'rx_hold_check' => 1,
                              'medrec'        => $MEDREC,
                              'target'        => IBEX::AlgMed::CURRENT_MEDICATIONS(),
                              'pat'           => \%HST,
                            );

## Inactivate current meds with no reason
my %params = (
  'num'        => $cm->{'num'},
  'db'         => $DB,
  'ibex'       => $IBEX,
  'site'       => $SITE,
  'org'        => \%ORG,
  'type'       => IBEX::AlgMed::CURRENT_MEDICATIONS(),
  'new_status' => IBEX::AlgMed::INACTIVE(),
  'user'       => 0,
);
$alg_med->activate_inactivate_alg_med(%params);

## Check results
$result = get_alg($cm->{'num'});
$reason = $result->{'inactivation_reason'};
is($result->{'inactivation_reason'}, undef, 'reason is undef');
is($result->{'status'}, IBEX::AlgMed::INACTIVE(), 'status was set to inactive');

## Activate current meds
$params{'new_status'} = IBEX::AlgMed::ACTIVE();
$alg_med->activate_inactivate_alg_med(%params);

## Check results
$result = get_alg($cm->{'num'});
$reason = $result->{'inactivation_reason'};
is($result->{'inactivation_reason'}, undef, 'reason is undef');
is($result->{'status'}, IBEX::AlgMed::ACTIVE(), 'status was set to active');

# Test queue file updating
my $queue_file = join($IBEX::DIR, $ORG{'root'}, 'link', 'tri', '1t_' . $IBEX);
my $queue_file_2 = join($IBEX::DIR, $ORG{'root'}, 'link', 'tri', '1s_' . $IBEX);
foreach($queue_file, $queue_file_2) {
  unlink $_ if -e $_;
}

my %entries = (1 => 1, 3 => 1, ' ' => 1, '    ' => 1, 0 => 1);

IBEX::AlgMed::update_queue_file({}, $IBEX, \%entries);
ok(!-e $queue_file, "Queue file not created without \$ORG{'gottriadt'}");
ok(!-e $queue_file_2, "Queue file 2 not created without \$ORG{'gottriadt'}");

IBEX::AlgMed::update_queue_file({'gottriadt' => 'N'}, $IBEX, \%entries);
ok(!-e $queue_file, "Queue file not created without \$ORG{'gottriadt'} set to 'Y'");
ok(!-e $queue_file_2, "Queue file 2 not created without \$ORG{'gottriadt'} set to 'Y'");

# Check both types of queue files. 1t_$IBEX should contain only keys of these
# hashes, while 1s_$IBEX should contain the values of the hash.
foreach my $file ($queue_file, $queue_file_2) {
  my %entries = (1 => 'A|B|C', 3 => '28981|U|4983', ' ' => 1, '    ' => 1, 0 => 1);
  IBEX::AlgMed::update_queue_file({'gottriadt' => 'Y', 'root' => $ORG{'root'}}, $IBEX, \%entries);
  ok(-e $file, "Queue file ($file) created with valid parameters");

  open my $fh, '<', $file;
  my %found;
  my @check_data = ($file eq $queue_file) ? (keys %entries) : (values %entries);
  while(<$fh>) {
    unlike($_, qr/^\s+$/, "Non-whitespace not written to $file");
    chomp;
    ok((grep { $_ } @check_data), "Found provided data written to $file");
    $found{$_}++;
  }
  close $fh;
  
  foreach(@check_data) {
    if (/\S/) {
      ok($found{$_}, "Expected data ($_) in $file");
    } else {
      ok(!$found{$_}, "Unexpected data ($_) not found in $file");
    }
  }
  
  # Now make sure original queue file content is maintained when adding more
  # numbers
  my %entries = (5 => '39834|0', 1000 => '89798|kaskdfh||', ' ' => 1, '    ' => 1);
  IBEX::AlgMed::update_queue_file({'gottriadt' => 'Y', 'root' => $ORG{'root'}}, $IBEX, \%entries);
  ok(-e $file, "Queue file is still around");
  my @check_data = ($file eq $queue_file) ? (keys %entries) : (values %entries);
  open my $fh, '<', $file;
  while(<$fh>) {
    unlike($_, qr/^\s+$/, "Content not containing non-whitespace not written to $file");
    chomp;
    ok((grep { $_ } (@check_data, keys(%found))), "Found provided data written to $file");
    $found{$_}++;
  }
  close $fh;
  
  foreach(@check_data) {
    if (/\S/) {
      ok($found{$_}, "Expected data ($_) in $file");
    } else {
      ok(!$found{$_}, "Unexpected data ($_) not found in $file");
    }
  }
}

# Test _full_drug_name
my $base_name = 'Acetaminophen';
my $info = {};
is(IBEX::AlgMed::_full_drug_name($base_name, $info), $base_name, "Full name is 'base name' without alt name or parent name");

$info->{'alt_name'} = 'Tylenol';
is(IBEX::AlgMed::_full_drug_name($base_name, $info), "$base_name ($info->{'alt_name'})", "Full name is 'base name (alt name)' with alt name");

delete $info->{'alt_name'};
$info->{'parent_name'} = $base_name;
is(IBEX::AlgMed::_full_drug_name($base_name, $info), $base_name, "Full name is 'base name' when parent name is the same");

$info->{'parent_name'} = uc($base_name);
is(IBEX::AlgMed::_full_drug_name($base_name, $info), $base_name, "Full name is 'base name' when parent name is the same but uppercase");

$info->{'parent_name'} = 'Parent Drug';
is(IBEX::AlgMed::_full_drug_name($base_name, $info), "$base_name [From: $info->{'parent_name'}]", "Full name is 'base name (From: parent)' when parent name is present and differs");

$info->{'alt_name'} = 0;
is(IBEX::AlgMed::_full_drug_name($base_name, $info), "$base_name [From: $info->{'parent_name'} (0)]", "Full name is 'base name (alt name) (From: parent)' when alt name contains non-whitespace and parent name is present and differs");

# Test _build_chart_comment
my $info = {'cmt' => 'A comment', 'parent_name' => 'Tylenol'};
my $comment = IBEX::AlgMed::_build_chart_comment($info);
is($comment, $info->{'cmt'}, 'Got expected comment back from _build_chart_comment with just parent name');

$info->{'entered_parent_name'} = $info->{'parent_name'};
my $comment = IBEX::AlgMed::_build_chart_comment($info);
is($comment, $info->{'cmt'}, 'Got expected comment back from _build_chart_comment with parent name that matches entered parent name');

$info->{'entered_parent_name'} = uc($info->{'parent_name'});
my $comment = IBEX::AlgMed::_build_chart_comment($info);
is($comment, $info->{'cmt'}, 'Got expected comment back from _build_chart_comment with parent name that is lowercase entered parent name');

$info->{'parent_id'}           = 'Parent ID';
$info->{'parent_name'}         = 'Parent Name';
$info->{'entered_parent_name'} = 'Bad Parent Name';
$info->{'alg_drug_id'}         = 'Component ID';
$info->{'name'}                = 'Component Name';
$info->{'entered_name'}        = '';
my $comment = IBEX::AlgMed::_build_chart_comment($info);
is($comment, "Entered brand: $info->{'entered_parent_name'} -- $info->{'cmt'}", 'Got expected comment back from _build_chart_comment with parent name that differs from entered name');

$info->{'entered_name'}        = 'Bad Component Name';
my $comment = IBEX::AlgMed::_build_chart_comment($info);
is($comment, "Entered brand: $info->{'entered_parent_name'} -- Entered component: $info->{'entered_name'} -- $info->{'cmt'}", 'Got expected comment back from _build_chart_comment with parent/component names that differs from entered name');

$info->{'entered_parent_name'} = '';
$info->{'entered_name'}        = 'Bad Component Name';
my $comment = IBEX::AlgMed::_build_chart_comment($info);
is($comment, "Entered component: $info->{'entered_name'} -- $info->{'cmt'}", 'Got expected comment back from _build_chart_comment with component');

$info->{'parent_id'}           = '';
$info->{'parent_name'}         = '';
$info->{'entered_parent_name'} = '';
$info->{'entered_name'}        = 'Bad Brand Name';
my $comment = IBEX::AlgMed::_build_chart_comment($info);
is($comment, "Entered brand: $info->{'entered_name'} -- $info->{'cmt'}", 'Got expected comment back from _build_chart_comment with class');

$info->{'parent_id'}           = '';
$info->{'parent_name'}         = '';
$info->{'entered_parent_name'} = '';
$info->{'alg_drug_id'}         = '';
$info->{'class'}               = 100;
$info->{'name'}                = 'Class Name';
$info->{'entered_name'}        = 'Bad Class Name';
my $comment = IBEX::AlgMed::_build_chart_comment($info);
is($comment, "Entered class: $info->{'entered_name'} -- $info->{'cmt'}", 'Got expected comment back from _build_chart_comment with class');

$info->{'class'}               = 0;
$info->{'cat'}                 = 250;
$info->{'name'}                = 'Class Name';
$info->{'entered_name'}        = 'Bad Class Name';
my $comment = IBEX::AlgMed::_build_chart_comment($info);
is($comment, "Entered category: $info->{'entered_name'} -- $info->{'cmt'}", 'Got expected comment back from _build_chart_comment with category');

# Test the uncommon parts of _transaction_commit
my $args = {'db' => $DB};
is(IBEX::AlgMed::_transaction_commit($args), 1, 'Got success from _transaction_commit call without argument start of transaction');
$args->{'start_trans'} = 1;
IBEX::AlgMed::clear_errors();
is(IBEX::AlgMed::_transaction_commit($args), 0, 'Got failure from _transaction_commit call without actual start of transaction');
my @errors = IBEX::AlgMed::get_errors();
is($errors[-2]->{'type'}, IBEX::AlgMed::TRANSACTION_COMMIT_FAILURE(), 'Transaction commit failure error stored');

# Test the uncommon parts of _transaction_fail
my $original_user = $IBEX::AUTH::USER;
my $args = {'db' => $DB};
$IBEX::AUTH::USER = 1;
my $out = redirect_stdout();
IBEX::AlgMed::_transaction_fail($args, 0);
like(${$out}, qr/edit_check/i, 'Edit check output from _transaction_fail with a user and lack of no_editcheck flag');

my $out = redirect_stdout();
$args->{'error_message'} = 'Stuff is all screwed up!';
IBEX::AlgMed::_transaction_fail($args, 0);
like(${$out}, qr/\Q$args->{'error_message'}\E/, 'Edit check output from _transaction_fail contains provided error message');

my $out = redirect_stdout();
is(IBEX::AlgMed::_transaction_fail($args, 1), 0, 'Got failure from _transaction_fail with no_editcheck flag');
unlike("${$out}", qr/\S/, 'No content outputted from _transaction_fail with no_editcheck_flag');

{
  $args->{'start_trans'} = 1;
  local *IBEX::DB::error = sub {
    return IBEX::_smart_error->new(1, 'error!');
  };
  is(IBEX::AlgMed::_transaction_fail($args, 1), 0, 'Got failure from _transaction_fail when a DB error occurred');
  is(IBEX::AlgMed::get_last_error()->{'type'}, IBEX::AlgMed::TRANSACTION_ROLLBACK_FAILURE(), 'Expected error type stored');
};
$IBEX::AUTH::USER = $original_user;

# Test the uncommon parts of _transaction_start
my $args = {'db' => $DB, 'start_trans' => 1};
is(IBEX::AlgMed::_transaction_start($args), undef, 'Did not start a transaction when one was already in progress');

delete $args->{'start_trans'};
$args->{'site'} = '/';
$args->{'ibex'} = '/';
is(IBEX::AlgMed::_transaction_start($args), 0, 'Did not start a transaction when chart file cannot be opened for appending');
is(IBEX::AlgMed::get_last_error()->{'type'}, IBEX::AlgMed::CANNOT_ACCESS_CHART(), 'Cannot access chart error stored');

{
  $args->{'site'} = $SITE;
  $args->{'ibex'} = $IBEX;
  local *IBEX::DB::error = sub {
    return IBEX::_smart_error->new(1, 'error!');
  };
  is(IBEX::AlgMed::_transaction_start($args), 0, 'Did not start a transaction when a DB error occurred');
  is(IBEX::AlgMed::get_last_error()->{'type'}, IBEX::AlgMed::TRANSACTION_START_FAILURE(), 'Expected error type stored');
};
$args->{'start_trans'} = 1;
IBEX::AlgMed::_transaction_fail($args);
delete $args->{'start_trans'};

# Test _get_db
my $new_db = IBEX::AlgMed::_get_db($DB);
is_deeply($new_db, $DB, "Database remained the same when valid");
my $bad_db = new Win32::ODBC('ibex');
$new_db = IBEX::AlgMed::_get_db($bad_db);
isa_ok($new_db, 'IBEX::DB', "Invalid database handle was converted and");
my $new_db = IBEX::AlgMed::_get_db();
isa_ok($new_db, 'IBEX::DB', "Without provided argument, database handle created and");

# Test _get_org
my $org = IBEX::AlgMed::_get_org($SITE, $new_db);
isa_ok($org, ref {}, "Org information returned and");
ok($org->{'root'}, "Got org.root");
ok($org->{'opts'}, "Got org.opts");

delete $org->{'root'};
$org = IBEX::AlgMed::_get_org($SITE, $new_db, $org);
isa_ok($org, ref {}, "Org information maintained and");
ok($org->{'root'}, "org.root looked up when not provided");

delete $org->{'opts'};
$org = IBEX::AlgMed::_get_org($SITE, $new_db, $org);
isa_ok($org, ref {}, "Org information maintained and");
ok($org->{'root'}, "org.opts looked up when not provided");

# Test _get_db_and_org
my ($new_db, $org);
($new_db, $org) = IBEX::AlgMed::_get_db_and_org();
isa_ok($new_db, 'IBEX::DB', "Without provided argument, database handle created and");
isa_ok($org, ref {}, "Org information returned and");

# Test get_allergy_details
my $info = {};
my $args = {};
my @details = IBEX::AlgMed::get_allergy_details($info);
is(@details, 0, "No details returned from empty reference");

$info->{'cmt'} = 'Comment';
my @details = IBEX::AlgMed::get_allergy_details($info);
is($details[0], '- ' . $info->{'cmt'}, 'Comment entry appears correct');

$args->{'for_chart'} = 1;
my @details = IBEX::AlgMed::get_allergy_details($info, $args);
is($details[0], '^c-=' . $info->{'cmt'}, 'Comment entry appears correct for chart');

$info->{'reaction'} = 'Reaction';
$info->{'reaction_text'} = 'Reaction_Text';
my @details = IBEX::AlgMed::get_allergy_details($info, $args);
is($details[0], '^cReaction:=' . $info->{'reaction_text'}, 'Reaction entry appears correct for chart');
is($details[1], '^c-=' . $info->{'cmt'}, 'Comment entry appears correct for chart');

$args->{'comment_first'} = 1;
my @details = IBEX::AlgMed::get_allergy_details($info, $args);
is($details[0], '^c=' . $info->{'cmt'}, 'Comment entry appears correct for chart when positioned first');
is($details[1], '^cReaction:=' . $info->{'reaction_text'}, 'Reaction entry appears correct for chart');

delete $args->{'comment_first'};
delete $info->{'reaction_text'};
my @details = IBEX::AlgMed::get_allergy_details($info, $args);
is($details[0], '^cReaction:=' . $info->{'reaction'}, 'Reaction entry appears correct for chart');
is($details[1], '^c-=' . $info->{'cmt'}, 'Comment entry appears correct for chart');

delete $args->{'for_chart'};
my @details = IBEX::AlgMed::get_allergy_details($info, $args);
is($details[0], 'Reaction: ' . $info->{'reaction'}, 'Reaction entry appears correct when unresolved');
is($details[1], '- ' . $info->{'cmt'}, 'Comment entry appears correct when not for chart');

delete $info->{'cmt'};
$info->{'severity'} = 'Severity';
$info->{'severity_text'} = 'Severity_Text';
my @details = IBEX::AlgMed::get_allergy_details($info, $args);
is($details[0], 'Reaction: ' . $info->{'reaction'}, 'Reaction entry appears correct when unresolved');
is($details[1], 'Severity: ' . $info->{'severity_text'}, 'Severity entry appears correct and in proper location');

$info->{'source'} = 'Source';
$info->{'source_text'} = 'Source_Text';
my @details = IBEX::AlgMed::get_allergy_details($info, $args);
is($details[0], 'Reaction: ' . $info->{'reaction'}, 'Reaction entry appears correct when unresolved');
is($details[1], 'Severity: ' . $info->{'severity_text'}, 'Severity entry appears correct and in proper location');
is($details[2], 'Source: ' . $info->{'source_text'}, 'Source entry appears correct and in proper location');

delete $info->{'severity_text'};
my @details = IBEX::AlgMed::get_allergy_details($info, $args);
is($details[0], 'Reaction: ' . $info->{'reaction'}, 'Reaction entry appears correct when unresolved');
is($details[1], 'Severity: ' . $info->{'severity'}, 'Severity entry appears correct when unresolved');
is($details[2], 'Source: ' . $info->{'source_text'}, 'Source entry appears correct and in proper location');

delete $info->{'source_text'};
my @details = IBEX::AlgMed::get_allergy_details($info, $args);
is($details[0], 'Reaction: ' . $info->{'reaction'}, 'Reaction entry appears correct when unresolved');
is($details[1], 'Severity: ' . $info->{'severity'}, 'Severity entry appears correct when unresolved');
is($details[2], 'Source: ' . $info->{'source'}, 'Source entry appears correct when unresolved');

# Make sure a user cannot enter two instances of the same drug with different details, but an interface
# can (if not auto-confirmed ADT allergies.) If auto-confirmed, then the interface is also restricted to
# entering just one.
IBEX::AlgMed::clear_errors();
open my $f, '<', $chart_file;
my @lines = <$f>;
close $f;

# User testing first
my $cur_user = $IBEX::AUTH::USER;
$IBEX::AUTH::USER = 1;
my $new_entry = get_test_drug($SITE, $IBEX, IBEX::AlgMed::ALLERGIES());
$new_entry->{'store'} = {};
$DB->execute('DELETE FROM alg WHERE ibex=? AND site=? AND name IN(?,?)', $IBEX, $SITE, @{$new_entry}{'name','alt_name'});
my $res = IBEX::AlgMed::enter_alg_info(@{$new_entry}{'type','ibex','site'}, 1, $new_entry);
unless(ok($res, "Added an initial instance of '$new_entry->{'name'}'")) {
  diag("Errors encountered:");
  diag(Dumper(IBEX::AlgMed::get_errors())); 
}

IBEX::AlgMed::clear_errors();
$new_entry->{'reaction'} = 'Death';
my $res = IBEX::AlgMed::enter_alg_info(@{$new_entry}{'type','ibex','site'}, 1, $new_entry);
unless(ok(!$res, "User was unable to add an additional, but different, instance of '$new_entry->{'name'}'")) {
  diag("It seems there are now multiple instances of '$new_entry->{'name'}':");
  while(my $res = $DB->select_rows('SELECT * FROM alg WHERE type=? AND ibex=? AND site=? AND (name=? OR entered_name=?)', @{$new_entry}{'type','ibex','site','name','name'})) {
    diag(Dumper($res)); 
  } 
}

# Now interface testing
IBEX::AlgMed::clear_errors();
my $adt_confirmed = $ORG{'org_opts'}->get_option(IBEX::OrgOptions::ADT_CONFIRMED_HX_ALG());
delete $IBEX::AlgMed::org_cache{$SITE};
delete $new_entry->{'actionstatus'};
set_field('org', "site=$SITE", 'opts', IBEX::OrgOptions::NO(), IBEX::OrgOptions::ADT_CONFIRMED_HX_ALG());
$IBEX::AUTH::USER = 0;
my $res = IBEX::AlgMed::enter_alg_info(@{$new_entry}{'type','ibex','site'}, 0, $new_entry);
unless(ok($res, "Interface was able to add an additional, but different, instance of '$new_entry->{'name'}' when ADT allergies are not being autoconfirmed")) {
  diag("Errors encountered:");
  diag(Dumper(IBEX::AlgMed::get_errors()));   
}

IBEX::AlgMed::clear_errors();
$new_entry->{'severity'} = 'Mega';
my $res = IBEX::AlgMed::enter_alg_info(@{$new_entry}{'type','ibex','site'}, 0, $new_entry);
unless(ok($res, "Interface was able to add an additional, but different, instance of '$new_entry->{'name'}' when ADT allergies are not being autoconfirmed")) {
  diag("Errors encountered:");
  diag(Dumper(IBEX::AlgMed::get_errors()));   
}

IBEX::AlgMed::clear_errors();
my $res = IBEX::AlgMed::enter_alg_info(@{$new_entry}{'type','ibex','site'}, 0, $new_entry);
unless(ok(!$res, "Interface was unable to add an additional matching instance of '$new_entry->{'name'}' when ADT allergies are not being autoconfirmed")) {
  diag("It seems there are now multiple unconfirmed instances of '$new_entry->{'name'}':");
  while(my $res = $DB->select_rows('SELECT * FROM alg WHERE type=? AND ibex=? AND site=? AND (name=? OR entered_name=?) AND actionstatus=?', @{$new_entry}{'type','ibex','site','name','name'}, IBEX::AlgMed::UNCONFIRMED())) {
    diag(Dumper($res)); 
  } 
}

# Set entries to confirmed, change another detail, and make sure the interface
# can't add this new entry.
set_field('org', "site=$SITE", 'opts', IBEX::OrgOptions::YES(), IBEX::OrgOptions::ADT_CONFIRMED_HX_ALG());
$DB->execute('UPDATE alg SET actionstatus=? WHERE num IN(' . join(',', keys %{$new_entry->{'store'}}) . ')', IBEX::AlgMed::CONFIRMED());
delete $IBEX::AlgMed::org_cache{$SITE};
IBEX::AlgMed::clear_errors();
$new_entry->{'source'} = 'Sig. Oth.';
my $res = IBEX::AlgMed::enter_alg_info(@{$new_entry}{'type','ibex','site'}, 0, $new_entry);
unless(ok(!$res, "Interface was unable to add an additional, but different, instance of '$new_entry->{'name'}' when ADT allergies are being autoconfirmed")) {
  diag("It seems there are now multiple confirmed instances of '$new_entry->{'name'}':");
  while(my $res = $DB->select_rows('SELECT * FROM alg WHERE type=? AND ibex=? AND site=? AND (name=? OR entered_name=?) AND actionstatus=?', @{$new_entry}{'type','ibex','site','name','name'}, IBEX::AlgMed::CONFIRMED())) {
    diag(Dumper($res)); 
  } 
}

# Make sure the number store is updated by enter_alg_info when called with an existing
# entry
IBEX::AlgMed::clear_errors();
$new_entry->{'num'} = (keys %{$new_entry->{'store'}})[0];
$new_entry->{'store'} = {};
$DB->execute('UPDATE alg SET dateadd=?, usr=?, status=? WHERE num=?', ' ', 100, IBEX::AlgMed::INACTIVE());
my $res = IBEX::AlgMed::enter_alg_info(@{$new_entry}{'type','ibex','site'}, 0, $new_entry);
unless(ok($res, "Call to enter_alg_info with existing allergy num returned success")) {
  diag("Errors encountered:");
  diag(Dumper(IBEX::AlgMed::get_errors()));     
}
my $alg = get_alg($new_entry->{'num'});
is($alg->{'status'}, IBEX::AlgMed::ACTIVE(), 'Entry status updated to active by enter_alg_info');
is(substr($alg->{'dateadd'}, 0, 8), substr(IBEX::Time::timestamp(), 0, 8), 'Entry addition date set properly by enter_alg_info');
is($alg->{'usr'}, 0, 'Entry user set properly by enter_alg_info');
ok(exists $new_entry->{'store'}->{$new_entry->{'num'}}, 'alg.num value stored in number store');

delete $IBEX::AlgMed::org_cache{$SITE};
set_field('org', "site=$SITE", 'opts', $adt_confirmed, IBEX::OrgOptions::ADT_CONFIRMED_HX_ALG());
$IBEX::AUTH::USER = $cur_user;
my $sql = 'DELETE FROM alg WHERE num IN(' . join(',', keys %{$new_entry->{'store'}}) . ')';
$DB->execute($sql);
open my $f, '>', $chart_file;
print $f join("", @lines), "\n";
close $f;

# Test edit_alg_med
my $original_audit_lines = get_audit_entries($IBEX);
my $info = $DB->select_row("SELECT * FROM alg WHERE ibex=? AND type=? AND status=?", $IBEX, IBEX::AlgMed::ALLERGIES(), IBEX::AlgMed::INACTIVE());
my $last_chart_line = last_chart_line($chart_file);
IBEX::AlgMed::edit_alg_med(undef, $IBEX, $SITE, 1, $info, \%ORG, $DB);
is($last_chart_line, last_chart_line($chart_file), "Chart was unchanged when editing inactive allergy");

$DB->execute('UPDATE alg SET status=?,usr=0,usrchg=0 WHERE num=?', IBEX::AlgMed::ACTIVE(), $info->{'num'});
my $info = get_alg($info->{'num'});
$info->{'cmt'} = "This comment is longer than a comment that can fit into the database, which should break things.  But wait!  Perhaps someone has thought of this potential problem, and is cleverly substringing the comment to the maximum of a mere 255 characters.  Hopefully this is the case.  Let us see...";
$info->{'reaction'} = 'AlgReact';
$info->{'severity'} = 'AlgSev';
$info->{'source'} = 'AlgSource';
IBEX::AlgMed::edit_alg_med(IBEX::AlgMed::ALLERGIES(), $IBEX, $SITE, 0, $info, \%ORG, $DB);
my $new_info = get_alg($info->{'num'});
is($new_info->{'reaction'}, $info->{'reaction'}, 'Reaction stored');
is($new_info->{'severity'}, $info->{'severity'}, 'Severity stored');
is($new_info->{'source'}, $info->{'source'}, 'Source stored');
is($new_info->{'usrchg'}, 0, 'Change user stored');
my @matching_lines = grep { $_->{'part'} eq $info->{'name'} && $_->{'table_xref'} == $info->{'num'} } @{IBEX::CHART::read_active_chart_lines($chart_file)};
is(@matching_lines, 1, "Only one active chart entry for a given allergy");
my $new_audit_lines = get_audit_entries($IBEX);
cmp_ok(@{$new_audit_lines}, ">", @{$original_audit_lines}, "Audit entry created");
my $new_last_chart_line = last_chart_line($chart_file);
isnt($new_last_chart_line, $last_chart_line, "Last chart file line has changed.  Edit appears to write");
like($new_last_chart_line, qr/Reaction:=\Q$info->{'reaction'}/, 'Reaction written');
like($new_last_chart_line, qr/Severity:=\Q$info->{'severity'}/, 'Severity written');
like($new_last_chart_line, qr/Source:=\Q$info->{'source'}/, 'Source written');
my $cmt = substr($info->{'cmt'}, 0, 255);
like($new_last_chart_line, qr/\Q-=$cmt/, 'Substringed comment written');
is($new_info->{'cmt'}, $cmt, 'Substringed comment stored');
my $line = IBEX::CHART::chart_line($new_last_chart_line);
is($line->{'table_xref'}, $info->{'num'}, 'Correct table xref written');
is($line->{'user'}, 0, 'Correct user number written');
like($new_last_chart_line, qr/\Q=by Interface/, 'Interface user information written');

$info->{'reaction'} = $reaction_options[0]->{'id'};
$info->{'severity'} = $severity_options[0]->{'id'};
$info->{'source'} = $source_options[0]->{'id'};
IBEX::AlgMed::edit_alg_med(IBEX::AlgMed::ALLERGIES(), $IBEX, $SITE, 1, $info, \%ORG, $DB);
my $new_info = get_alg($info->{'num'});
is($new_info->{'reaction'}, $info->{'reaction'}, 'Reaction stored');
is($new_info->{'severity'}, $info->{'severity'}, 'Severity stored');
is($new_info->{'source'}, $info->{'source'}, 'Source stored');
is($new_info->{'usrchg'}, 1, 'Change user stored');
my @matching_lines = grep { $_->{'part'} eq $info->{'name'} && $_->{'table_xref'} == $info->{'num'} } @{IBEX::CHART::read_active_chart_lines($chart_file)};
is(@matching_lines, 1, "Only one active chart entry for a given allergy");
my $audit_lines = get_audit_entries($IBEX);
cmp_ok(@{$audit_lines}, ">", @{$new_audit_lines}, "Audit entry created");
my $last_chart_line = last_chart_line($chart_file);
isnt($last_chart_line, $new_last_chart_line, "Last chart file line has changed.  Edit appears to write");
like($last_chart_line, qr/Reaction:=\Q$reaction_options[0]->{'name'}/, 'Resolved reaction written');
like($last_chart_line, qr/Severity:=\Q$severity_options[0]->{'name'}/, 'Resolved severity written');
like($last_chart_line, qr/Source:=\Q$source_options[0]->{'name'}/, 'Resolved source written');
my $line = IBEX::CHART::chart_line($last_chart_line);
is($line->{'table_xref'}, $info->{'num'}, 'Correct table xref written');
is($line->{'user'}, 1, 'Correct user number written');
unlike($last_chart_line, qr/\Q=by Interface/, 'Interface user information not written');

my $info = $DB->select_row("SELECT * FROM alg WHERE ibex=? AND type=? AND status=?", $IBEX, IBEX::AlgMed::CURRENT_MEDICATIONS(), IBEX::AlgMed::ACTIVE());
my $last_chart_line = last_chart_line($chart_file);
$info->{'unit'} = 'CMUnit';
$info->{'route'} = 'CMRoute';
$info->{'sched'} = 'CMSched';
IBEX::AlgMed::edit_alg_med(IBEX::AlgMed::CURRENT_MEDICATIONS(), $IBEX, $SITE, 0, $info, \%ORG, $DB);
my $new_info = get_alg($info->{'num'});
is($new_info->{'unit'}, $info->{'unit'}, 'Unit stored');
is($new_info->{'route'}, $info->{'route'}, 'Route stored');
is($new_info->{'sched'}, $info->{'sched'}, 'Schedule stored');
my @matching_lines = grep { $_->{'part'} eq $info->{'name'} && $_->{'table_xref'} == $info->{'num'} } @{IBEX::CHART::read_active_chart_lines($chart_file)};
is(@matching_lines, 1, "Only one active chart entry for a given current medication");
my $new_audit_lines = get_audit_entries($IBEX);
cmp_ok(@{$audit_lines}, "==", @{$new_audit_lines}, "Audit entry not created for current med");
my $last_chart_line = last_chart_line($chart_file);
like($last_chart_line, qr/\Q$info->{'unit'}/, 'Unit written');
like($last_chart_line, qr/\Q$info->{'route'}/, 'Route written');
like($last_chart_line, qr/\Q$info->{'sched'}/, 'Schedule written');

$info->{'unit'} = $unit_options[0]->{'id'};
$info->{'route'} = $route_options[0]->{'id'};
$info->{'sched'} = $rx_schedule_options[0]->{'id'};
IBEX::AlgMed::edit_alg_med(IBEX::AlgMed::CURRENT_MEDICATIONS(), $IBEX, $SITE, 1, $info, \%ORG, $DB);
my $new_info = get_alg($info->{'num'});
is($new_info->{'unit'}, $info->{'unit'}, 'Unit stored');
is($new_info->{'route'}, $info->{'route'}, 'Route stored');
is($new_info->{'sched'}, $info->{'sched'}, 'Schedule stored');
my @matching_lines = grep { $_->{'part'} eq $info->{'name'} && $_->{'table_xref'} == $info->{'num'} } @{IBEX::CHART::read_active_chart_lines($chart_file)};
is(@matching_lines, 1, "Only one active chart entry for a given current medication");
my $last_chart_line = last_chart_line($chart_file);
like($last_chart_line, qr/\Q$unit_options[0]->{'name'}/, 'Resolved unit written');
like($last_chart_line, qr/\Q$route_options[0]->{'name'}/, 'Resolved route written');
like($last_chart_line, qr/\Q$rx_schedule_options[0]->{'name'}/, 'Resolved schedule written');

my $orig_info = get_alg($info->{'num'});
$DB->execute('UPDATE alg SET usr=?, usrchg=?, actionstatus=? WHERE num=?', 1, 0, IBEX::AlgMed::CONFIRMED(), $info->{'num'});
$info->{'unit'} = 'UN';
$info->{'route'} = 'RTE';
IBEX::AlgMed::edit_alg_med(IBEX::AlgMed::CURRENT_MEDICATIONS(), $IBEX, $SITE, 0, $info, \%ORG, $DB);
my $new_info = get_alg($info->{'num'});
is($orig_info->{'unit'}, $new_info->{'unit'}, 'Edit of unit by interface did not work when a user added the entry');
is($orig_info->{'route'}, $new_info->{'route'}, 'Edit of route by interface did not work when a user added the entry');

$DB->execute('UPDATE alg SET usr=?, usrchg=?, actionstatus=? WHERE num=?', 0, 1, IBEX::AlgMed::CONFIRMED(), $info->{'num'});
IBEX::AlgMed::edit_alg_med(IBEX::AlgMed::CURRENT_MEDICATIONS(), $IBEX, $SITE, 0, $info, \%ORG, $DB);
my $new_info = get_alg($info->{'num'});
is($orig_info->{'unit'}, $new_info->{'unit'}, 'Edit of unit by interface did not work when a user changed the entry');
is($orig_info->{'route'}, $new_info->{'route'}, 'Edit of route by interface did not work when a user changed the entry');

$DB->execute('UPDATE alg SET usr=?, usrchg=?, actionstatus=? WHERE num=?', 0, 1, IBEX::AlgMed::CONFIRMED(), $info->{'num'});
IBEX::AlgMed::edit_alg_med(IBEX::AlgMed::CURRENT_MEDICATIONS(), $IBEX, $SITE, 1, $info, \%ORG, $DB);
my $new_info = get_alg($info->{'num'});
is($info->{'unit'}, $new_info->{'unit'}, 'Edit of unit by user worked when an interface added the entry');
is($info->{'route'}, $new_info->{'route'}, 'Edit of route by user worked when an interface added the entry');

$DB->execute('UPDATE alg SET usr=?, usrchg=?, actionstatus=? WHERE num=?', 1, 0, IBEX::AlgMed::CONFIRMED(), $info->{'num'});
IBEX::AlgMed::edit_alg_med(IBEX::AlgMed::CURRENT_MEDICATIONS(), $IBEX, $SITE, 1, $info, \%ORG, $DB);
my $new_info = get_alg($info->{'num'});
is($info->{'unit'}, $new_info->{'unit'}, 'Edit of unit by user worked when an interface changed the entry');
is($info->{'route'}, $new_info->{'route'}, 'Edit of route by user worked when an interface changed the entry');

# Add a new med and allergy with a alternate name, parent name, and doseform, and make sure that the edit still works
# properly even when these items are not provided.
foreach my $type (IBEX::AlgMed::ALLERGIES(), IBEX::AlgMed::CURRENT_MEDICATIONS()) {
  my $last_chart_line = last_chart_line($chart_file);
  IBEX::AlgMed::clear_errors();
  my $info = get_test_drug($SITE, $IBEX, $type);
  my @likes = map { (split(/\s+/, $_))[0] . '%' } @{$info}{'name','alt_name'};
  my $sql = 'DELETE FROM alg WHERE ibex=? AND site=? AND (name IN(?,?) OR name LIKE ? OR name LIKE ?)';
  $DB->execute($sql, $IBEX, $SITE, @{$info}{'name','alt_name'}, @likes);
  my %insert = %{$info};
  $insert{'store'} = {};
  push(@{$inserts{'alg'}}, \%insert);
  
  my ($pl_table, %pl_entry);
  if ($type eq IBEX::AlgMed::ALLERGIES()) {
    $pl_table = 'alg_picklist';
    %pl_entry = (
      'site'        => $SITE,
      'class'       => 0,
      'cat'         => 0,
      'reaction'    => '',
      'severity'    => '',
      'source'      => '',
      'med_name'    => $insert{'name'},
      'med_drug_id' => $insert{'med_drug_id'},
      'alg_name'    => $insert{'name'},
      'alg_drug_id' => $insert{'alg_drug_id'},
      'alt_name'    => $insert{'alt_name'},
      'parent_name' => $insert{'parent_name'},
      'parent_id'   => $insert{'drug'},
    );
  } else {
    $pl_table = 'med_picklist';    
    %pl_entry = (
      'site'        => $SITE,
      'med_dose'    => '',
      'med_unit'    => '',
      'med_route'   => '',
      'med_sched'   => '',      
      'med_name'    => $insert{'name'},
      'med_drug_id' => $insert{'med_drug_id'},
      'brand'       => $insert{'name'},
      'ndc'         => $insert{'ndc'},
      'alt_name'    => $insert{'alt_name'},
    );
  }
  
  push(@{$inserts{$pl_table}}, \%pl_entry);
  table_insert($pl_table, \%pl_entry);
  %IBEX::AlgMed::drug_picklist = ();
  
  unless(IBEX::AlgMed::enter_alg_info($type, $IBEX, $SITE, 0, \%insert, \%ORG, $DB)) {
    my @errors = IBEX::AlgMed::get_errors();
    if (@errors) {
      diag("Errors: " . Dumper(\@errors));
    }
    diag("Current entries:");
    while(my $res = $DB->select_rows('SELECT * FROM alg WHERE ibex=? AND site=?', $IBEX, $SITE)) {
      diag(Dumper($res));
    }
    next;
  }
  my $num = (keys %{$insert{'store'}})[0];
  my $alg = get_alg($num);
  
  my $chart_line = last_chart_line($chart_file);
  isnt($chart_line, $last_chart_line, "Wrote a line for entry to chart");

  my %insert = %{$alg};
  foreach my $necessary_field ('alt_name', 'parent_name', 'doseform') {
    IBEX::AlgMed::clear_errors();
    my $last_chart_line = last_chart_line($chart_file);
    delete @insert{$necessary_field, 'converted', 'num'};
    my $field = ($type eq IBEX::AlgMed::ALLERGIES()) ? 'reaction' : 'unit';
    $insert{$field} .= 'X';
    
    IBEX::AlgMed::edit_alg_med($type, $IBEX, $SITE, 0, \%insert, \%ORG, $DB);
    my $chart_line = last_chart_line($chart_file);
    isnt($chart_line, $last_chart_line, "Wrote a line for edit when $necessary_field is missing");

    my @matching_lines = grep { $_->{'table_xref'} == $num } @{IBEX::CHART::read_active_chart_lines($chart_file)};
    unless(is(@matching_lines, 1, "Only one active chart entry for type $type - $insert{'name'}")) {
      diag("Only one active chart line should exist for alg.num=$num, but that is not the case:");
      diag(Dumper($_)) foreach @matching_lines; 
    }

    my $new_alg = get_alg($num);
    is($new_alg->{$field}, $insert{$field}, "Edit to $field stored in database");
    
    # Make sure inactivate/activate works too.
    my %edit = %{$new_alg};
    delete $edit{$necessary_field};
    $edit{'db'} = $DB;
    $edit{'new_status'} = IBEX::AlgMed::INACTIVE();
    $edit{'org'} = \%ORG;
    $edit{'user'} = 0;
    IBEX::AlgMed::activate_inactivate_alg_med(\%edit);
    
    my $inactive_alg = get_alg($num);
    is($inactive_alg->{'status'}, IBEX::AlgMed::INACTIVE(), 'Entry marked as inactive in database');
    my @matching_lines = grep { $_->{'table_xref'} == $num } @{IBEX::CHART::read_active_chart_lines($chart_file)};
    my $match_count = ($type eq IBEX::AlgMed::ALLERGIES()) ? 1 : 0;
    unless(is(@matching_lines, $match_count, "Expected number of active chart entries for type $type - $edit{'name'}")) {
      diag("Differing number of active chart lines exist for alg.num=$num:");
      diag(Dumper($_)) foreach @matching_lines; 
    }
    
    $edit{'new_status'} = IBEX::AlgMed::ACTIVE();
    IBEX::AlgMed::activate_inactivate_alg_med(\%edit);
    my $active_alg = get_alg($num);
    is($active_alg->{'status'}, IBEX::AlgMed::ACTIVE(), 'Entry marked as active in database');
    my @matching_lines = grep { $_->{'table_xref'} == $num } @{IBEX::CHART::read_active_chart_lines($chart_file)};
    unless(is(@matching_lines, 1, "Only one active chart entry for type $type - $edit{'name'}")) {
      diag("Only one active chart line should exist for alg.num=$num, but that is not the case:");
      diag(Dumper($_)) foreach @matching_lines; 
    }
  }
  
  # Now make sure that if identifying information is provided, but the name is
  # different from what is in the database, the edit works and the name remains
  # the same in the chart and the db
  IBEX::AlgMed::clear_errors();
  %insert = %{$info};
  $insert{'name'} .= ' - Broke';
  delete $insert{'num'};
  chomp(my $last_chart_line = last_chart_line($chart_file));
  my $field = 'reaction';
  my $match = '^cReaction:=%s';
  if ($type ne IBEX::AlgMed::ALLERGIES()) {
    $field = 'unit';
    $match = '^c=%s';
  }
  $insert{$field} .= 'New';
  my ($entered_info) = ($last_chart_line =~ /(Entered brand: [^&]+)/);
  
  IBEX::AlgMed::edit_alg_med($type, $IBEX, $SITE, 0, \%insert, \%ORG, $DB);
  chomp(my $chart_line = last_chart_line($chart_file));
  unless(isnt($chart_line, $last_chart_line, "Wrote a line for edit when name was changed")) {
    diag("Errors: " . Dumper(IBEX::AlgMed::get_errors())); 
  }
  my $match_text = sprintf($match, $insert{$field});
  like($chart_line, qr/\Q$entered_info&/, 'Entered brand was not changed in chart when name was changed for edit');
  like($chart_line, qr/\Q$match_text/, 'Edit information was written to the chart');

  my @matching_lines = grep { $_->{'table_xref'} == $num } @{IBEX::CHART::read_active_chart_lines($chart_file)};
  unless(is(@matching_lines, 1, "Only one active chart entry for type $type - $insert{'name'}")) {
    diag("Only one active chart line should exist for alg.num=$num, but there that is not the case:");
    diag(Dumper($_)) foreach @matching_lines; 
  }
  
  my $new_alg = get_alg($num);
  is($new_alg->{$field}, $insert{$field}, "Edit to $field stored in database");
}

# TODO: Test removal/keep of alt_name when entry does not or does exist in the site's PL.
# TODO: Test insert of entries with special characters in name that would be chart-escaped,
#         and make sure that subsequent edit/activate/inactivate works properly.

# Test confirm_NA_alg_med
my $hie_alg = $DB->select_row("SELECT * FROM hie_alg WHERE person=? AND acctnum=? AND site=? AND actionstatus<>?", $PERSON, $ACCTNUM, $SITE, IBEX::AlgMed::REJECTED());
my $hie_med = $DB->select_row("SELECT * FROM hie_meds WHERE person=? AND acctnum=? AND site=? AND actionstatus<>?", $PERSON, $ACCTNUM, $SITE, IBEX::AlgMed::REJECTED());
my $alg_allergy = $DB->select_row("SELECT * FROM alg WHERE type=? AND ibex=?", IBEX::AlgMed::ALLERGIES(), $IBEX);
my $alg_medication = $DB->select_row("SELECT * FROM alg WHERE type=? AND ibex=?", IBEX::AlgMed::CURRENT_MEDICATIONS(), $IBEX);

my $original_last_chart_line = last_chart_line($chart_file);
my $original_audit_lines = get_audit_entries($IBEX);

my $args = {
  'new_status'  => IBEX::AlgMed::REJECTED(),
  'data_source' => IBEX::AlgMed::EXTERNAL_SOURCE(),
  'hie_table'   => 'hie_alg',
  'patient'     => $PERSON,
  'db'          => $DB,
  'site'        => $SITE,
  'org'         => \%ORG,
  'user'        => 0,
  'ibex'        => $IBEX,
  'type'        => IBEX::AlgMed::ALLERGIES(),
};

# Reject HIE allergy - invalid information
$alg_med->clear_errors();
my $ret = $alg_med->confirm_NA_alg_med($args);
ok(!$ret, "Got error return from confirm_NA_alg_med with invalid info");
my @errs = $alg_med->get_errors();
if(ok(@errs, "Errors set from confirm_NA_alg_med with invalid info")) {
  like($errs[-1]->{'error'}, qr/Cannot find.+allergy.+reject/i, 'Error message contains useful information');
}
my $new_audit_lines = get_audit_entries($IBEX);
cmp_ok(@{$new_audit_lines}, "==", @{$original_audit_lines}, "Audit entry not created for failed reject");

# Reject HIE allergy - valid information
$args->{'hie_num'} = $hie_alg->{'num'};
$alg_med->clear_errors();
$alg_med->confirm_NA_alg_med($args);
is($alg_med->get_errors(), 0, 'No errors encountered in confirm_NA_alg_med');
is($alg_med->get_last_error(), undef, 'No last error stored');
my $new_hie_alg = $DB->select_row("SELECT * FROM hie_alg WHERE num=?", $hie_alg->{'num'});
is($new_hie_alg->{'actionstatus'}, IBEX::AlgMed::REJECTED(), 'HIE allergy marked as rejected');
my $last_chart_line = last_chart_line($chart_file);
isnt($last_chart_line, $original_last_chart_line, 'New entry written to chart');
my $line = IBEX::CHART::chart_line($last_chart_line);
is($line->{'user'}, 0, 'Rejected entry has correct user number');
is($line->{'status'}, 'I', 'Rejected entry is inactive');
like($line->{'data'}, qr/by Interface/, 'Rejected entry has interface user information');
like($line->{'data'}, qr/${\IBEX::AlgMed::REJECTED_TEXT()}/, 'Rejected entry has rejected text');
my $new_audit_lines = get_audit_entries($IBEX);
cmp_ok(@{$new_audit_lines}, ">", @{$original_audit_lines}, "Audit entry created for rejected allergy");

# Confirm HIE allergy - invalid information
$args->{'new_status'} = IBEX::AlgMed::CONFIRMED();
my $old_num = delete $args->{'hie_num'};
$alg_med->clear_errors();
my $ret = $alg_med->confirm_NA_alg_med($args);
ok(!$ret, "Got error return from confirm_NA_alg_med with invalid info");
my @errs = $alg_med->get_errors();
if(ok(@errs, "Errors set from confirm_NA_alg_med with invalid info")) {
  like($errs[-1]->{'error'}, qr/Cannot find.+allergy.+confirm/i, 'Error message contains useful information');
}
my $audit_lines = get_audit_entries($IBEX);
cmp_ok(@{$audit_lines}, "==", @{$new_audit_lines}, "Audit entry not created for failed confirm");

# Confirm HIE allergy - valid information
$args->{'hie_num'} = $old_num;
IBEX::AlgMed::confirm_NA_alg_med(%{$args});
my $second_hie_alg = $DB->select_row("SELECT * FROM hie_alg WHERE num=?", $hie_alg->{'num'});
is($second_hie_alg->{'actionstatus'}, IBEX::AlgMed::CONFIRMED(), 'HIE allergy marked as confirmed');
my $new_last_chart_line = last_chart_line($chart_file);
is($new_last_chart_line, $last_chart_line, 'New entry not written to chart for confirmation');
my $audit_lines = get_audit_entries($IBEX);
cmp_ok(@{$new_audit_lines}, "==", @{$audit_lines}, "Audit entry not created for confirmed allergy");

# Reject HIE med - invalid information
delete $args->{'hie_num'};
$args->{'hie_table'} = 'hie_meds';
$args->{'type'} = IBEX::AlgMed::CURRENT_MEDICATIONS();
$args->{'new_status'} = IBEX::AlgMed::REJECTED();
$alg_med->clear_errors();
my $ret = $alg_med->confirm_NA_alg_med($args);
ok(!$ret, "Got error return from confirm_NA_alg_med with invalid info");
my @errs = $alg_med->get_errors();
if(ok(@errs, "Errors set from confirm_NA_alg_med with invalid info")) {
  like($errs[-1]->{'error'}, qr/Cannot find.+med.+reject/i, 'Error message contains useful information');
}
my $new_audit_lines = get_audit_entries($IBEX);
cmp_ok(@{$new_audit_lines}, "==", @{$audit_lines}, "Audit entry not created for failed reject");

# Reject HIE med - valid information
$args->{'hie_num'} = $hie_med->{'num'};
$alg_med->confirm_NA_alg_med($args);
my $new_hie_med = $DB->select_row("SELECT * FROM hie_meds WHERE num=?", $hie_med->{'num'});
is($new_hie_med->{'actionstatus'}, IBEX::AlgMed::REJECTED(), 'HIE allergy marked as rejected');
my $last_chart_line = last_chart_line($chart_file);
isnt($last_chart_line, $original_last_chart_line, 'New entry written to chart');
my $line = IBEX::CHART::chart_line($last_chart_line);
is($line->{'user'}, 0, 'Rejected entry has correct user number');
is($line->{'status'}, 'I', 'Rejected entry is inactive');
like($line->{'data'}, qr/by Interface/, 'Rejected entry has interface user information');
like($line->{'data'}, qr/${\IBEX::AlgMed::REJECTED_TEXT()}/, 'Rejected entry has rejected text');
my $new_audit_lines = get_audit_entries($IBEX);
cmp_ok(@{$new_audit_lines}, "==", @{$audit_lines}, "Audit entry not created for rejected medication");

$args->{'user'} = 1;
$args->{'new_status'} = IBEX::AlgMed::CONFIRMED();
IBEX::AlgMed::confirm_NA_alg_med(%{$args});
my $second_hie_med = $DB->select_row("SELECT * FROM hie_meds WHERE num=?", $hie_med->{'num'});
is($second_hie_med->{'actionstatus'}, IBEX::AlgMed::CONFIRMED(), 'HIE med marked as confirmed');
my $new_last_chart_line = last_chart_line($chart_file);
is($new_last_chart_line, $last_chart_line, 'New entry not written to chart for confirmed HIE med');
my $audit_lines = get_audit_entries($IBEX);
cmp_ok(@{$new_audit_lines}, "==", @{$audit_lines}, "Audit entry not created for confirmed HIE med");

my $alg_allergy = $DB->select_row("SELECT * FROM alg WHERE type=? AND ibex=?", IBEX::AlgMed::ALLERGIES(), $IBEX);
my $alg_medication = $DB->select_row("SELECT * FROM alg WHERE type=? AND ibex=?", IBEX::AlgMed::CURRENT_MEDICATIONS(), $IBEX);

my $original_last_chart_line = last_chart_line($chart_file);
my $original_audit_lines = get_audit_entries($IBEX);

# Reject PulseCheck allergy - invalid information
delete @{$args}{'hie_num', 'data_source', 'hie_table', 'person'};
$args->{'type'} = IBEX::AlgMed::ALLERGIES();
$args->{'new_status'} = IBEX::AlgMed::REJECTED();
$alg_med->clear_errors();
my $ret = $alg_med->confirm_NA_alg_med($args);
ok(!$ret, "Got error return from confirm_NA_alg_med with invalid info");
my @errs = $alg_med->get_errors();
if(ok(@errs, "Errors set from confirm_NA_alg_med with invalid info")) {
  like($errs[-1]->{'error'}, qr/Cannot find.+allergy.+reject/i, 'Error message contains useful information');
}
my $new_audit_lines = get_audit_entries($IBEX);
cmp_ok(@{$new_audit_lines}, "==", @{$original_audit_lines}, "Audit entry not created for failed reject");

# Reject PulseCheck allergy - valid information
$args->{'num'} = $alg_allergy->{'num'};
$DB->execute('UPDATE alg SET datechg=?, usrchg=? WHERE num=?', '', 100, $args->{'num'});
my $alg = get_alg($args->{'num'});
unlike($alg->{'datechg'}, qr/\S/, 'alg.datechg value cleared');
{
  local *IBEX::DB::error = sub {
    return IBEX::_smart_error->new(1, 'error!');
  };
  is($alg_med->confirm_NA_alg_med($args), 0, 'Failure return from audit update when DB error encountered');
}
$args->{'start_trans'} = 1;
IBEX::AlgMed::_transaction_commit($args);
delete $args->{'start_trans'};
$alg_med->confirm_NA_alg_med($args);
my $new_alg = get_alg($alg_allergy->{'num'});
is($new_alg->{'actionstatus'}, IBEX::AlgMed::REJECTED(), 'Allergy marked as rejected');
is($new_alg->{'usrchg'}, $alg->{'usrchg'}, 'alg.usrchg value unchanged when allergy was rejected');
is($new_alg->{'datechg'},$alg->{'datechg'}, 'alg.datechg value unchanged when allergy was rejected');
my $last_chart_line = last_chart_line($chart_file);
isnt($last_chart_line, $new_last_chart_line, 'New entry written to chart');
my $line = IBEX::CHART::chart_line($last_chart_line);
is($line->{'user'}, 1, 'Rejected entry has correct user number');
is($line->{'table_xref'}, $alg_allergy->{'num'}, 'table_xref is correct');
is($line->{'status'}, 'I', 'Rejected entry is inactive');
unlike($line->{'data'}, qr/by Interface/, 'Rejected entry does not have interface user information');
like($line->{'data'}, qr/${\IBEX::AlgMed::REJECTED_TEXT()}/, 'Rejected entry has rejected text');
my $new_audit_lines = get_audit_entries($IBEX);
cmp_ok(@{$new_audit_lines}, ">", @{$audit_lines}, "Audit entry created for rejected allergy");

# Confirm PulseCheck allergy - invalid information
$alg_med->clear_errors();
$args->{'new_status'} = IBEX::AlgMed::CONFIRMED();
$args->{'screen'} = IBEX::AlgMed::PREVIOUS_VISIT();
delete $args->{'num'};
my $ret = $alg_med->confirm_NA_alg_med($args);
ok(!$ret, "Got error return from confirm_NA_alg_med with invalid info");
my @errs = $alg_med->get_errors();
if(ok(@errs, "Errors set from confirm_NA_alg_med with invalid info")) {
  like($errs[-1]->{'error'}, qr/Cannot find.+allergy.+confirm/i, 'Error message contains useful information');
}
my $audit_lines = get_audit_entries($IBEX);
cmp_ok(@{$audit_lines}, "==", @{$new_audit_lines}, "Audit entry not created for failed confirm");

# Confirm PulseCheck allergy - valid information
$alg_med->clear_errors();
$args->{'num'} = $alg_allergy->{'num'};
IBEX::AlgMed::confirm_NA_alg_med(%{$args});
my $second_alg = get_alg($alg_allergy->{'num'});
is($second_alg->{'actionstatus'}, IBEX::AlgMed::CONFIRMED(), 'Did not confirm an allergy');
my $new_last_chart_line = last_chart_line($chart_file);
is($new_last_chart_line, $last_chart_line, 'New entry not written to chart for confirmed allergy');
my $audit_lines = get_audit_entries($IBEX);
cmp_ok(@{$new_audit_lines}, "==", @{$audit_lines}, "Audit entry not created for confirmed allergy");

# Confirm previous visit PulseCheck allergy - valid information
my $new_audit_lines = get_audit_entries($IBEX);
$alg_med->clear_errors();
$args->{'num'} = $alg_allergy->{'num'};
my $prev = $DB->select_row('SELECT num FROM alg WHERE num<? AND type=?', $args->{'num'}, IBEX::AlgMed::ALLERGIES())->{'num'};
set_field('alg', "num=$args->{'num'}", {'previous_visit_num' => $prev, 'actionstatus' => IBEX::AlgMed::UNCONFIRMED()});
my $ret = $alg_med->confirm_NA_alg_med($args);
ok($ret, "Got success return from confirm_NA_alg_med with valid info for previous visit allergy");
my $new_last_chart_line = last_chart_line($chart_file);
isnt($new_last_chart_line, $last_chart_line, 'New entry written to chart for confirmed previous visit allergy');
my $audit_lines = get_audit_entries($IBEX);
if(is(@{$new_audit_lines}, scalar(@{$audit_lines}) - 1, "Single audit entry created for confirmed previous visit allergy")) {
  my ($res) = (grep { $_->{'num'} == $args->{'num'} && $_->{'actionstatus'} eq IBEX::AlgMed::CONFIRMED() } @{$audit_lines});
  ok(%{$res}, "Found audit entry for previous visit allergy on current visit");
  is($res->{'action_taken'}, 'Added', 'Found expected action');
  is($res->{'action_info'}, 'from Previous', 'Found expected "from Previous" action info');
}

# Reject PulseCheck current med - invalid information
$alg_med->clear_errors();
delete $args->{'num'};
$args->{'new_status'} = IBEX::AlgMed::REJECTED();
$args->{'type'} = IBEX::AlgMed::CURRENT_MEDICATIONS();
$args->{'screen'} = IBEX::AlgMed::PREVIOUS_VISIT();
my $ret = $alg_med->confirm_NA_alg_med($args);
ok(!$ret, "Got error return from confirm_NA_alg_med with invalid info");
my @errs = $alg_med->get_errors();
if(ok(@errs, "Errors set from confirm_NA_alg_med with invalid info")) {
  like($errs[-1]->{'error'}, qr/Cannot find.+med.+reject/i, 'Error message contains useful information');
}
my $new_audit_lines = get_audit_entries($IBEX);
cmp_ok(@{$new_audit_lines}, "==", @{$audit_lines}, "Audit entry not created for failed confirm");

# Reject PulseCheck current med - valid information
$alg_med->clear_errors();
$args->{'num'} = $alg_medication->{'num'};
$alg_med->confirm_NA_alg_med($args);
my $new_med = get_alg($alg_medication->{'num'});
is($new_med->{'actionstatus'}, IBEX::AlgMed::REJECTED(), 'Allergy marked as rejected');
my $last_chart_line = last_chart_line($chart_file);
isnt($last_chart_line, $new_last_chart_line, 'New entry written to chart');
my $line = IBEX::CHART::chart_line($last_chart_line);
is($line->{'user'}, 1, 'Rejected entry has correct user number');
is($line->{'table_xref'}, $alg_medication->{'num'}, 'table_xref is correct');
is($line->{'status'}, 'I', 'Rejected entry is inactive');
unlike($line->{'data'}, qr/by Interface/, 'Rejected entry does not have interface user information');
like($line->{'data'}, qr/${\IBEX::AlgMed::REJECTED_TEXT()}/, 'Rejected entry has rejected text');
my $new_audit_lines = get_audit_entries($IBEX);
cmp_ok(@{$new_audit_lines}, "==", @{$audit_lines}, "Audit entry not created for rejected medication");

delete $args->{'screen'};
$args->{'new_status'} = IBEX::AlgMed::CONFIRMED();
IBEX::AlgMed::confirm_NA_alg_med(%{$args});
my $second_new_med = get_alg($alg_medication->{'num'});
is($second_new_med->{'actionstatus'}, IBEX::AlgMed::REJECTED(), 'Could not confirm current medication from invalid screen');

$args->{'screen'} = IBEX::AlgMed::PREVIOUS_VISIT();
IBEX::AlgMed::confirm_NA_alg_med(%{$args});
my $second_new_med = get_alg($alg_medication->{'num'});
is($second_new_med->{'actionstatus'}, IBEX::AlgMed::CONFIRMED(), 'Confirmed current medication from previous visits');

# Make sure that when confirming multi-component entries, the inactive
# entries write inactive lines to the chart.
set_field('org', "site=$SITE", 'opts', IBEX::OrgOptions::ENTERED_COMPONENT(), IBEX::OrgOptions::ALG_COMPONENT_ENTRY());
set_field('org', "site=$SITE", 'opts', IBEX::OrgOptions::YES(), IBEX::OrgOptions::ADT_CONFIRMED_HX_ALG());
delete $IBEX::AlgMed::org_cache{$SITE};

# comp1 + comp2 = Tylenol with Codeine
my $parent = {
  'id'   => {MULTUM() => 'd03423',               FDB() => 'L001717'},
  'name' => {MULTUM() => 'Tylenol with Codeine', FDB() => 'Tylenol-Codeine #2'},
};
my $comp_1 = {
  'parent_id'   => $parent->{'id'},
  'parent_name' => $parent->{'name'},
  'drug'        => {MULTUM() => 'd03423',  FDB() => ''},
  'name'        => {MULTUM() => 'Codeine', FDB() => 'codeine phos'},
  'alg_drug_id' => {MULTUM() => 'd00012',  FDB() => '001551'},
};
my $comp_2 = {
  'parent_id'   => $parent->{'id'},
  'parent_name' => $parent->{'name'},
  'drug'        => {MULTUM() => 'd03423',        FDB() => ''},
  'name'        => {MULTUM() => 'Acetaminophen', FDB() => 'acetaminophen'},
  'alg_drug_id' => {MULTUM() => 'd00049',        FDB() => '001605'},
  'status'      => IBEX::AlgMed::INACTIVE(),
};

my $success;
my @components = ($comp_1, $comp_2);
foreach(@components) {
  $_->{'store'} = {};
  @{$_}{'parent_id','parent_name'} = @{$parent}{'id','name'};
  set_db_specific_values($_);
  IBEX::AlgMed::clear_errors();
  my $res = IBEX::AlgMed::enter_alg_info(IBEX::AlgMed::ALLERGIES(), $IBEX, $SITE, 0, $_);
  if(ok($res, "Inserted component '$_->{'name'}'")) {
    $success++;
  } else {
    diag("Component insert failed!");
    diag("Errors encountered:");
    diag(Dumper(IBEX::AlgMed::get_errors()));     
  }
}
if ($success == @components) {
  foreach my $c (@components) {
    my $num = (keys(%{$c->{'store'}}))[0];
    my ($line_match, $exp_status, $disp_status);
    if ($c->{'status'} ne IBEX::AlgMed::INACTIVE()) {
      $exp_status = '';
      $disp_status = 'Active';
      ($line_match) = grep { $_->{'table_xref'} == $num } @{IBEX::CHART::read_active_chart_lines($chart_file)};
    } else {
      $exp_status = 'I';
      $disp_status = 'Inactive';
      ($line_match) = grep { $_->{'table_xref'} == $num } @{IBEX::CHART::read_chart_lines($chart_file)};      
    }
    if (ok(%{$line_match}, "Found line for component '$c->{'name'}' in chart")) {
      unless(is($line_match->{'status'}, $exp_status, "Line was written with expected status ($disp_status)")) {
        diag("Line found: " . Dumper($line_match));
      }
    } else {
      my @all_lines = @{IBEX::CHART::read_chart_lines($chart_file)};
      my $limit = (@all_lines > 10 ? 10 : @all_lines ? @all_lines : 0);
      if ($limit) {
        diag("Last $limit lines in chart ($chart_file):");
        foreach(@lines[-$limit..-1]) {
          diag(Dumper($_));
        }
      } else {
        diag("Chart file ($chart_file) appears to be empty!");
      }
    }
  }
}

delete $IBEX::AlgMed::org_cache{$SITE};
set_field('org', "site=$SITE", 'opts', IBEX::OrgOptions::ENTERED_DRUG(), IBEX::OrgOptions::ALG_COMPONENT_ENTRY());

# Test auditing failures
my $audit_lines = get_audit_entries($IBEX);
is(IBEX::AlgMed::_update_alg_audit_table({'ibex' => $IBEX}), 1, 'Success return from empty audit call');
my $new_audit_lines = get_audit_entries($IBEX);
cmp_ok(@{$new_audit_lines}, "==", @{$audit_lines}, "Audit entry not created for invalid call to audit routine");
{
  local *IBEX::DB::error = sub {
    return IBEX::_smart_error->new(1, 'error!');
  };
  my $num = $DB->select_row('SELECT num FROM alg WHERE type=? AND ibex=? AND site=?', IBEX::AlgMed::ALLERGIES(), $IBEX, $SITE)->{'num'};
  is(IBEX::AlgMed::_update_alg_audit_table({'ibex' => $IBEX, 'num' => $num}), 0, 'Got failure from audit update when a DB error occurred');
  is(IBEX::AlgMed::get_last_error()->{'type'}, IBEX::AlgMed::DB_INSERT_FAILURE(), 'Expected error type stored');
};

# Test previous visit confirm action for current meds
$args->{'hst_pat'} = 'pat';
my $old_date = substr(IBEX::Time::subtract_days(365), 0, 12);
my $old_user = 100;
$DB->execute('UPDATE pat SET medrecon_needed=? WHERE ibex=? AND site=?', 'N', $IBEX, $SITE);
$DB->execute('UPDATE alg SET nonmed=?,actionstatus=?,dateadd=?,usr=?,usrchg=?,datechg=? WHERE num=?', 'N', IBEX::AlgMed::UNCONFIRMED(), $old_date, $old_user, 0, '', $alg_medication->{'num'});
IBEX::AlgMed::confirm_NA_alg_med($args);
my $new_med = get_alg($alg_medication->{'num'});
is($new_med->{'actionstatus'}, IBEX::AlgMed::CONFIRMED(), 'Previous visit med was confirmed');
is($new_med->{'usrchg'}, $IBEX::AUTH::USER, 'Previous visit med usrchg set');
like($new_med->{'datechg'}, qr/\S/, 'Previous visit non-med datechg set');
my $medrecon = $DB->select_row('SELECT medrecon_needed FROM pat WHERE ibex=? AND site=?', $IBEX, $SITE)->{'medrecon_needed'};
is($medrecon, 'Y', 'medrecon_needed flag set when confirming a previous visit current med');

# Test non-med current med
$DB->execute('UPDATE pat SET medrecon_needed=? WHERE ibex=? AND site=?', 'N', $IBEX, $SITE);
$DB->execute('UPDATE alg SET nonmed=?,actionstatus=?,dateadd=?,usr=?,usrchg=?,datechg=?,provider=? WHERE num=?', 'Y', IBEX::AlgMed::UNCONFIRMED(), $old_date, $old_user, 0, '', IBEX::AlgMed::PULSECHECK_SOURCE(), $alg_medication->{'num'});
$args->{'provider'} = IBEX::AlgMed::INTERFACE_SOURCE();
IBEX::AlgMed::confirm_NA_alg_med($args);
my $new_med = get_alg($alg_medication->{'num'});
is($new_med->{'actionstatus'}, IBEX::AlgMed::CONFIRMED(), 'Previous visit non-med was confirmed');
is($new_med->{'usrchg'}, $IBEX::AUTH::USER, 'Previous visit non-med usrchg set');
is($new_med->{'provider'}, IBEX::AlgMed::INTERFACE_SOURCE(), 'Previous visit non-med provider set');
like($new_med->{'datechg'}, qr/\S/, 'Previous visit non-med datechg set');
my $medrecon = $DB->select_row('SELECT medrecon_needed FROM pat WHERE ibex=? AND site=?', $IBEX, $SITE)->{'medrecon_needed'};
is($medrecon, 'N', 'medrecon_needed flag not set when confirming a previous visit non-med');

# Test allergy - should not change nonmed flag
$DB->execute('UPDATE alg SET nonmed=?,actionstatus=?,dateadd=?,usr=?,usrchg=?,datechg=?,provider=?,type=? WHERE num=?', 'N', IBEX::AlgMed::UNCONFIRMED(), $old_date, $old_user, 0, '', IBEX::AlgMed::PULSECHECK_SOURCE(), IBEX::AlgMed::ALLERGIES(), $alg_medication->{'num'});
$args->{'type'} = IBEX::AlgMed::ALLERGIES();
IBEX::AlgMed::confirm_NA_alg_med($args);
my $new_med = get_alg($alg_medication->{'num'});
is($new_med->{'actionstatus'}, IBEX::AlgMed::CONFIRMED(), 'Previous visit allergy was confirmed');
my $medrecon = $DB->select_row('SELECT medrecon_needed FROM pat WHERE ibex=? AND site=?', $IBEX, $SITE)->{'medrecon_needed'};
is($medrecon, 'N', 'medrecon_needed flag not set when confirming a previous visit allergy');

# Test confirming when dateadd and usr are the same as the current values.
# Should not set datechg/usrchg.
my $trxdate = IBEX::Time::timestamp_no_seconds();
my $user = $IBEX::AUTH::USER;
$DB->execute('UPDATE alg SET actionstatus=?,dateadd=?,usr=?,usrchg=?,datechg=? WHERE num=?', IBEX::AlgMed::UNCONFIRMED(), $trxdate, $user, 0, '', $alg_medication->{'num'});
IBEX::AlgMed::confirm_NA_alg_med($args);
my $new_med = get_alg($alg_medication->{'num'});
is($new_med->{'usrchg'}, 0, 'usrchg not set when confirming and user is the same as initial entry user');
is($new_med->{'datechg'}, '', 'datechg not set when confirming and timestamp is the same as initial entry time');

# Test algmed_file
# TODO: Test algmed_file editing existing entries when new entries cannot
# be added.
my $date = IBEX::Time::timestamp_no_seconds();
my $allergy_file_path = $ORG{'root'} . 'link' . $IBEX::DIR . 'alg' . $IBEX::DIR;
my $us_file           = $allergy_file_path . $SITE . '_' . $ACCTNUM . '.txt';
my $no_us_file        = $allergy_file_path . $SITE . $ACCTNUM . '.txt';

unlink($us_file) if -e $us_file;
unlink($no_us_file) if -e $no_us_file;

my $original_last_chart_line = last_chart_line($chart_file);
IBEX::AlgMed::algmed_file($DB, $date, $SITE, $ACCTNUM, $IBEX, \%ORG);
my $last_chart_line = last_chart_line($chart_file);
is($last_chart_line, $original_last_chart_line, 'No entries written without alg file');

my (%alg_file_entries, %alg_exp_values);
if ($drug_db_type eq MULTUM) {
  %alg_file_entries = (
    IBEX::AlgMed::ALLERGIES() => [
      [IBEX::AlgMed::ALLERGIES(), '18', '38', 'd00171', 'Aspirin 2',     'temp', 'alg1 comment',  'AlgMed9', 'AlgMed12', 'AlgMed16'],
      [IBEX::AlgMed::ALLERGIES(), '1',  '4',  '0',      'Penicillins 2', 'temp', 'alg2 comment', 'Alg9',    'Alg12',    'Alg16'],
      [IBEX::AlgMed::ALLERGIES(), '999',  '999',  '0',  'Penicillins 4', 'temp', 'alg4 comment', 'Alg9',    'Alg12',    'Alg16'],
      [IBEX::AlgMed::ALLERGIES(), 'A',  '999',  '0',    'Penicillins 5', 'temp', 'alg5 comment', 'Alg9',    'Alg12',    'Alg16'],
      [IBEX::AlgMed::ALLERGIES(), '999',  'B',  '0',    'Penicillins 6', 'temp', 'alg6 comment', 'Alg9',    'Alg12',    'Alg16'],
      [IBEX::AlgMed::ALLERGIES(), 'A',  'B',  '0',      'Penicillins 7', 'temp', 'alg7 comment', 'Alg9',    'Alg12',    'Alg16'],
      [IBEX::AlgMed::ALLERGIES(), 'A',  'B',  '0',      'Penicillins 8', 'temp', 'alg8 comment', 'Alg9',    'Alg12',    'Alg16', '', '', IBEX::AlgMed::ACTIVE()],
      [IBEX::AlgMed::ALLERGIES(), 'A',  'B',  '0',      'Penicillins 9', 'temp', 'alg9 comment', 'Alg9',    'Alg12',    'Alg16', '', '', IBEX::AlgMed::INACTIVE()],
    ],
    IBEX::AlgMed::CURRENT_MEDICATIONS() => [
      [IBEX::AlgMed::CURRENT_MEDICATIONS(), '18', '38', 'd00171', 'Aspirin 3',     'temp', 'med3 comment', '2', 'AlgMed19', 'AlgMed21', 'AlgMed24', 'Noon'],
      [IBEX::AlgMed::CURRENT_MEDICATIONS(), '1',  '4',  '0',      'Penicillins 10', 'temp', 'med4 comment', '2', 'Alg19',    'Alg21',    'Alg24',    'Breakfast'],
    ],
  );
  %alg_exp_values = (
    'alg1 comment' => { 'class' => 0, 'cat' => 0, 'drug' => 'd00171',  'name' => 'Amobarbital' },
    'alg2 comment' => { 'class' => 0, 'cat' => 4, 'drug' => '',        'name' => 'Sulfonamides' },
    'alg4 comment' => { 'class' => 0, 'cat' => 0, 'drug' => FREE_TEXT, 'name' => 'Penicillins 4' },
    'alg5 comment' => { 'class' => 0, 'cat' => 0, 'drug' => FREE_TEXT, 'name' => 'Penicillins 5' },
    'alg6 comment' => { 'class' => 0, 'cat' => 0, 'drug' => FREE_TEXT, 'name' => 'Penicillins 6' },
    'alg7 comment' => { 'class' => 0, 'cat' => 0, 'drug' => FREE_TEXT, 'name' => 'Penicillins 7' },
    'alg8 comment' => { 'class' => 0, 'cat' => 0, 'drug' => FREE_TEXT, 'name' => 'Penicillins 8' },
    'alg9 comment' => { 'class' => 0, 'cat' => 0, 'drug' => FREE_TEXT, 'name' => 'Penicillins 9' },
  );
} else {
  %alg_file_entries = (
    IBEX::AlgMed::ALLERGIES() => [
      [IBEX::AlgMed::ALLERGIES(), '18', '38', 'R01048847', 'Aspirin 2',     'temp', 'alg1 comment',  'AlgMed9', 'AlgMed12', 'AlgMed16'],
      [IBEX::AlgMed::ALLERGIES(), '263',  '900237',  '0',      'Penicillins 2', 'temp', 'alg2 comment', 'Alg9',    'Alg12',    'Alg16'],
      [IBEX::AlgMed::ALLERGIES(), '999',  '9999',  '0',  'Penicillins 4', 'temp', 'alg4 comment', 'Alg9',    'Alg12',    'Alg16'],
      [IBEX::AlgMed::ALLERGIES(), 'A',  '999',  '0',    'Penicillins 5', 'temp', 'alg5 comment', 'Alg9',    'Alg12',    'Alg16'],
      [IBEX::AlgMed::ALLERGIES(), '999',  'B',  '0',    'Penicillins 6', 'temp', 'alg6 comment', 'Alg9',    'Alg12',    'Alg16'],
      [IBEX::AlgMed::ALLERGIES(), 'A',  'B',  '0',      'Penicillins 7', 'temp', 'alg7 comment', 'Alg9',    'Alg12',    'Alg16'],
      [IBEX::AlgMed::ALLERGIES(), 'A',  'B',  '0',      'Penicillins 8', 'temp', 'alg8 comment', 'Alg9',    'Alg12',    'Alg16', '', '', IBEX::AlgMed::ACTIVE()],
      [IBEX::AlgMed::ALLERGIES(), 'A',  'B',  '0',      'Penicillins 9', 'temp', 'alg9 comment', 'Alg9',    'Alg12',    'Alg16', '', '', IBEX::AlgMed::INACTIVE()],
    ],
    IBEX::AlgMed::CURRENT_MEDICATIONS() => [
      [IBEX::AlgMed::CURRENT_MEDICATIONS(), '18', '38', 'd00171', 'Aspirin 3',     'temp', 'med3 comment', '2', 'AlgMed19', 'AlgMed21', 'AlgMed24', 'Noon'],
      [IBEX::AlgMed::CURRENT_MEDICATIONS(), '1',  '4',  '0',      'Penicillins 10', 'temp', 'med4 comment', '2', 'Alg19',    'Alg21',    'Alg24',    'Breakfast'],
    ],
  );
  %alg_exp_values = (
    'alg1 comment' => { 'class' =>   0, 'cat' =>  0,      'drug' => 'R01048847', 'name' => 'guaifenesin' },
    'alg2 comment' => { 'class' =>   0, 'cat' =>  900237, 'drug' => '',          'name' => 'Sulfone' },
    'alg4 comment' => { 'class' =>   0, 'cat' =>  0,      'drug' => FREE_TEXT,   'name' => 'Penicillins 4' },
    'alg5 comment' => { 'class' =>   0, 'cat' =>  0,      'drug' => FREE_TEXT,   'name' => 'Penicillins 5' },
    'alg6 comment' => { 'class' =>   0, 'cat' =>  0,      'drug' => FREE_TEXT,   'name' => 'Penicillins 6' },
    'alg7 comment' => { 'class' =>   0, 'cat' =>  0,      'drug' => FREE_TEXT,   'name' => 'Penicillins 7' },
    'alg8 comment' => { 'class' =>   0, 'cat' =>  0,      'drug' => FREE_TEXT,   'name' => 'Penicillins 8' },
    'alg9 comment' => { 'class' =>   0, 'cat' =>  0,      'drug' => FREE_TEXT,   'name' => 'Penicillins 9' },
  );
}

# TODO: Test current meds functionality here
foreach my $auto_confirm ('Y', 'N') {
  foreach my $accept_coded_allergies ('Y', 'N') {
    my $ORG = $DB->select_row("SELECT * FROM org WHERE site=?", $SITE);
    substr($ORG->{'opts'}, IBEX::OrgOptions::ACCEPT_CODED_ALG(), 1, $accept_coded_allergies);
    substr($ORG->{'opts'}, IBEX::OrgOptions::ADT_CONFIRMED_HX_ALG(), 1, $auto_confirm);
    set_field('org', "site=$SITE", 'opts', $ORG->{'opts'});    
    delete $IBEX::AlgMed::org_cache{$SITE};

    ok(!-e $us_file, "No allergy file");
    open my $f, '>', $us_file;
    foreach(@{$alg_file_entries{IBEX::AlgMed::ALLERGIES()}}) {
      print $f join('|', @{$_}) . "\n";
    }
    close $f;

    ok(-e $us_file, "Allergy file created");
    my $audit = get_audit_entries($IBEX);

    IBEX::AlgMed::algmed_file($DB, $date, $SITE, $ACCTNUM, $IBEX, $ORG);
    ok(!-e $us_file, 'Allergy file removed after processing');

    my $i = 0;
    foreach my $e (@{$alg_file_entries{IBEX::AlgMed::ALLERGIES()}}) {
      my %info;
      @info{'type','class','cat','drug','name','temp','cmt','reaction','severity','source','taken','received_id','status'} = @{$e};
      my $res = $DB->select_row("SELECT * FROM alg WHERE type=? AND cmt LIKE '\%$info{'cmt'}'", $info{'type'});
      if(ok($res->{'num'}, "Found entry from alg file in database for comment '$info{'cmt'}'")) {
        is($res->{'reaction'}, $info{'reaction'}, 'Reaction stored');
        is($res->{'severity'}, $info{'severity'}, 'Severity stored');
        is($res->{'source'}, $info{'source'}, 'Source stored');
        if ($info{'status'} eq IBEX::AlgMed::ACTIVE() || $info{'status'} eq IBEX::AlgMed::INACTIVE()) {
          is($res->{'status'}, $info{'status'}, 'Status stored');
        } elsif ($info{'status'} !~ /\S/) {
          is($res->{'status'}, IBEX::AlgMed::ACTIVE(), 'Status failed over to active when not provided');
        }

        if ($accept_coded_allergies eq 'N') {
          is($res->{'class'}, 0, "Structured allergy, class entered as free text");
          is($res->{'cat'},   0, "Structured allergy, cat entered as free text");
          is($res->{'drug'},  FREE_TEXT, "Structured allergy, drug entered as free text");
        } else {
          foreach('class', 'cat', 'drug', 'name') {
          	my $exp_value = $alg_exp_values{$info{'cmt'}}->{$_};
            is($res->{$_}, $exp_value, "alg $_ value is correct for $info{'name'}");
          }
        }
      }

      my @matching_lines = grep { $_->{'table_xref'} == $res->{'num'} } @{$res->{'status'} eq IBEX::AlgMed::ACTIVE() ? IBEX::CHART::read_active_chart_lines($chart_file) : IBEX::CHART::read_chart_lines($chart_file)};

      my $new_audit = get_audit_entries($IBEX);
      if ($auto_confirm eq 'Y') {
        if(is(@matching_lines, 1, "Found one line for entered allergy with comment '$info{'cmt'}' from alg file")) {

          my ($reaction, $severity, $source) = @info{'reaction','severity','source'};
          if ($i == 0) {
            $reaction = (grep { $_->{'id'} eq $reaction } @{$inserts{'idx'}})[0]->{'misc2'};
            $severity = (grep { $_->{'id'} eq $severity } @{$inserts{'idx'}})[0]->{'misc2'};
            $source =   (grep { $_->{'id'} eq $source } @{$inserts{'idx'}})[0]->{'misc2'};
          }

          my $line = $matching_lines[0];
          like($line->{'data'}, qr/Reaction:=\Q$reaction&/, 'Found correct reaction in chart line');
          like($line->{'data'}, qr/Severity:=\Q$severity&/, 'Found correct severity in chart line');
          like($line->{'data'}, qr/Source:=\Q$source&/, 'Found correct source in chart line');
          is($line->{'part'}, $res->{'name'}, 'Found correct part name in chart');

          # User number 0 is always used by algmed_file
          is($line->{'user'}, 0, 'Found correct user number in chart');
          if ($res->{'status'} eq IBEX::AlgMed::INACTIVE()) {
            is($line->{'status'}, IBEX::AlgMed::INACTIVE(), 'Inactive entry written to chart for inactive alg/med');
          }
          like($line->{'data'}, qr/by Interface/, 'Found interface user information in chart');
          cmp_ok(@{$new_audit}, ">", @{$audit}, "Audit entries written");
        }
        $i++;
      } else {
        is(@matching_lines, 0, "No lines written to chart when auto-confirm is off");
        cmp_ok(@{$new_audit}, "==", @{$audit}, "No audit entries written");
      }

      $DB->execute("DELETE FROM alg WHERE num=?", $res->{'num'});
    }
  }
}

foreach my $auto_confirm ('Y', 'N') {
  my $ORG = $DB->select_row("SELECT * FROM org WHERE site=?", $SITE);
  substr($ORG->{'opts'}, IBEX::OrgOptions::AUTO_CONFIRM_EXT_CM(), 1, $auto_confirm);
  set_field('org', "site=$SITE", 'opts', $ORG->{'opts'});    
  delete $IBEX::AlgMed::org_cache{$SITE};

  open my $f, '>', $no_us_file;
  foreach(@{$alg_file_entries{IBEX::AlgMed::CURRENT_MEDICATIONS()}}) {
    print $f join('|', @{$_}) . "\n";
  }
  close $f;
  
  my $original_last_chart_line = last_chart_line($chart_file);
  ok(-e $no_us_file, "Allergy file created");
  IBEX::AlgMed::algmed_file($DB, $date, $SITE, $ACCTNUM, $IBEX, $ORG);
  ok(!-e $no_us_file, 'Allergy file removed after processing');
  my $last_chart_line = last_chart_line($chart_file);
  if ($auto_confirm eq 'Y') {
    isnt($last_chart_line, $original_last_chart_line, 'Chart entries created for current medications');
  } else {
    is($last_chart_line, $original_last_chart_line, 'Chart entries not created for unconfirmed current medications');
  }
  
  foreach my $e (@{$alg_file_entries{IBEX::AlgMed::CURRENT_MEDICATIONS()}}) {
    my %info;
    @info{'type','class','cat','drug','name','temp','cmt','dose','unit','route','sched','taken'} = @{$e};
    my $res = $DB->select_row("SELECT * FROM alg WHERE type=? AND cmt LIKE '\%$info{'cmt'}'", $info{'type'});
    if(ok($res->{'num'}, "Found entry from alg file in database for comment '$info{'cmt'}'")) {
      is($res->{'dose'}, $info{'dose'}, 'Dose stored');
      is($res->{'unit'}, $info{'unit'}, 'Unit stored');
      is($res->{'route'}, $info{'route'}, 'Route stored');
      is($res->{'sched'}, $info{'sched'}, 'Schedule stored');
      is($res->{'taken'}, $info{'taken'}, 'Last Taken stored');

      my @matching_lines = grep { $_->{'table_xref'} == $res->{'num'} } @{IBEX::CHART::read_active_chart_lines($chart_file)};
      if ($auto_confirm eq 'Y') {
        is(@matching_lines, 1, "Found one line for entered medication from alg file");
      } else {
        is(@matching_lines, 0, "Found no chart line for entered medication from alg file");
      }
    }
  }
  
  $DB->execute('DELETE FROM alg WHERE type=? AND ibex=?', IBEX::AlgMed::CURRENT_MEDICATIONS(), $IBEX);  
}

# Test alg_lookup
$IBEX::AUTH::USER = 0;
my $new_db = IBEX::DB->create();
my $args = {'converted' => 1, 'db' => $new_db, 'site' => $SITE, 'ibex' => $IBEX};
is(IBEX::AlgMed::alg_lookup($args), undef, 'Nothing done by alg_lookup without drug or name');
$args->{'drug'} = 'd00022';
is(IBEX::AlgMed::alg_lookup($args), undef, 'Nothing done by alg_lookup without name');
delete $args->{'drug'};
$args->{'name'} = 'Coumadin';
is(IBEX::AlgMed::alg_lookup($args), undef, 'Nothing done by alg_lookup without drug');

$args->{'type'} = '';
$args->{'drug'} = 'd00022';
$args->{'status'} = IBEX::AlgMed::REJECTED();

my $data = {
  'ibex'    => $IBEX,
  'site'    => $SITE,
  'name'    => $args->{'name'},
  'form_id' => 0,
  'usr'     => 0,
  'usrchg'  => 0,
  'type'    => '',
  'class'   => 0,
  'cat'     => 0,
  'dateadd' => $DATE,
  'datechg' => '',
  'drug'    => '',
  'status'  => '',
};
table_insert('alg', $data);
push(@{$inserts{'alg'}}, $data);
my $res = IBEX::AlgMed::alg_lookup($args);
ok(keys(%{$res}), 'Got result back');
my @results = IBEX::AlgMed::alg_lookup($args);
is(@results, 1, 'Got only one result back');

# Set a status. Make sure we only get this status back.
$args->{'status'} = IBEX::AlgMed::ACTIVE();
my %new_data = %{$data};
$new_data{'status'} = $args->{'status'};
table_insert('alg', \%new_data);
push(@{$inserts{'alg'}}, \%new_data);
my $res = IBEX::AlgMed::alg_lookup($args);
ok(keys(%{$res}), 'Got result back when status is active');
my @results = IBEX::AlgMed::alg_lookup($args);
is(@results, 1, 'Got only one result back when status is active and matching rejected entry exists');

# Change status. Make sure we still only get this status back.
$args->{'status'} = IBEX::AlgMed::INACTIVE();
my %new_data = %{$data};
$new_data{'status'} = $args->{'status'};
table_insert('alg', \%new_data);
push(@{$inserts{'alg'}}, \%new_data);
my $res = IBEX::AlgMed::alg_lookup($args);
ok(keys(%{$res}), 'Got result back when status is inactive');
my @results = IBEX::AlgMed::alg_lookup($args);
is(@results, 1, 'Got only one result back when status is inactive and matching active and rejected entries exist');

# Specify type, make sure that even though there are multiple matching entries
# (with different types), we only get the one with the specified type.
$args->{'type'} = IBEX::AlgMed::ALLERGIES();
my %new_data = %{$data};
$new_data{'status'} = $args->{'status'};
$new_data{'type'} = $args->{'type'};
$new_data{'alg_drug_id'} = 0;
table_insert('alg', \%new_data);
push(@{$inserts{'alg'}}, \%new_data);
my $res = IBEX::AlgMed::alg_lookup($args);
ok(keys(%{$res}), 'Got result back when type is specified');
my @results = IBEX::AlgMed::alg_lookup($args);
is(@results, 1, 'Got only one result back when type is specified and matching non-typed entries exist');

# Add in parent id, make sure SQL includes it.
$args->{'parent_id'} = 'd00023';
my %data = %new_data;
$data{'parent_id'} = $args->{'parent_id'};
table_insert('alg', \%data);
push(@{$inserts{'alg'}}, \%data);
my $res = IBEX::AlgMed::alg_lookup($args);
ok(keys(%{$res}), 'Got result back when parent id is specified');
my @results = IBEX::AlgMed::alg_lookup($args);
is(@results, 1, 'Got only one result back when parent id is specified');

# Add in parent_rxcui, make sure SQL includes it.
$args->{'parent_rxcui'} = '5093';
my %new_data = %data;
$new_data{'parent_rxcui'} = $args->{'parent_rxcui'};
table_insert('alg', \%new_data);
push(@{$inserts{'alg'}}, \%new_data);
my $res = IBEX::AlgMed::alg_lookup($args);
ok(keys(%{$res}), 'Got result back when parent id and parent rxcui are specified');
my @results = IBEX::AlgMed::alg_lookup($args);
is(@results, 1, 'Got only one result back when parent id and parent rxcui is specified');

# Set logged in user, should now be able to retrieve multiple results because we
# do not restrict the search to usr=0 AND usrchg=0.
$IBEX::AUTH::USER = 1;
my %data = %new_data;
$data{'usr'} = 1;
$data{'usrchg'} = 2;
table_insert('alg', \%new_data);
push(@{$inserts{'alg'}}, \%new_data);
my $res = IBEX::AlgMed::alg_lookup($args);
ok(keys(%{$res}), 'Got result back when not restricting to entries that the interface can change');
my @results = IBEX::AlgMed::alg_lookup($args);
is(@results, 4, 'Got multiple results back when not restricting to entries that the interface can change');

# Some additional chart_alg_med tests
my $date = IBEX::Time::timestamp();
my ($args, $add, $inact);
my $user = 743;

my @params = ($DB, $IBEX, $SITE, \%ORG, $date, $user, IBEX::AlgMed::ALLERGIES(), undef, $add, $inact, $args);
my $last_line = last_chart_line($chart_file);
IBEX::AlgMed::chart_alg_med(@params);
my $new_line = last_chart_line($chart_file);
is($last_line, $new_line, "Chart file unchanged without correct parameters for chart_alg_med()");

my $new_num = 'foo';
my $new_name = 'bar';
my $new_cmt = 'additional comment';
$add = [$new_num];
my @params = ($DB, $IBEX, $SITE, \%ORG, $date, $user, IBEX::AlgMed::ALLERGIES(), undef, $add, $inact, $args);
my $last_line = last_chart_line($chart_file);
IBEX::AlgMed::chart_alg_med(@params);
my $new_line = last_chart_line($chart_file);
isnt($last_line, $new_line, "Chart file changed for add with scalars from chart_alg_med()");
my $line_data = IBEX::CHART::chart_line($new_line);
is($line_data->{'table_xref'}, $new_num, 'Wrote expected table_xref value given num');
is($line_data->{'section'}, 'ALLERGY', 'Wrote expected section name given num');
is($line_data->{'sys_time'}, $date, 'Wrote expected system time given num');
is($line_data->{'user'}, $user, 'Wrote expected user number given num');
is($line_data->{'nct'}, IBEX::EMR::NCT_ALLERGY(), 'Wrote expected nct number given num');

$add = ["$new_num|$new_name"];
my @params = ($DB, $IBEX, $SITE, \%ORG, $date, $user, IBEX::AlgMed::ALLERGIES(), undef, $add, $inact, $args);
my $last_line = last_chart_line($chart_file);
IBEX::AlgMed::chart_alg_med(@params);
my $new_line = last_chart_line($chart_file);
my $line_data = IBEX::CHART::chart_line($new_line);
is($line_data->{'table_xref'}, $new_num, 'Wrote expected table_xref value given num and name');
is($line_data->{'section'}, 'ALLERGY', 'Wrote expected section name given num and name');
is($line_data->{'sys_time'}, $date, 'Wrote expected system time given num and name');
is($line_data->{'user'}, $user, 'Wrote expected user number given num and name');
is($line_data->{'nct'}, IBEX::EMR::NCT_ALLERGY(), 'Wrote expected nct number given num and name');
is($line_data->{'part'}, $new_name, 'Wrote expected part name given num and name');

$add = ["$new_num|$new_name|$new_cmt"];
my @params = ($DB, $IBEX, $SITE, \%ORG, $date, $user, IBEX::AlgMed::ALLERGIES(), undef, $add, $inact, $args);
my $last_line = last_chart_line($chart_file);
IBEX::AlgMed::chart_alg_med(@params);
my $new_line = last_chart_line($chart_file);
my $line_data = IBEX::CHART::chart_line($new_line);
is($line_data->{'table_xref'}, $new_num, 'Wrote expected table_xref value given num, name, and comment');
is($line_data->{'section'}, 'ALLERGY', 'Wrote expected section name given num, name, and comment');
is($line_data->{'sys_time'}, $date, 'Wrote expected system time given num, name, and comment');
is($line_data->{'user'}, $user, 'Wrote expected user number given num, name, and comment');
is($line_data->{'nct'}, IBEX::EMR::NCT_ALLERGY(), 'Wrote expected nct number given num, name, and comment');
is($line_data->{'part'}, $new_name, 'Wrote expected part name given num, name, and comment');
is($line_data->{'data'}, "^c-=$new_cmt\n", 'Wrote expected comment given num, name, and comment');

$inact = [$new_num];
my @params = ($DB, $IBEX, $SITE, \%ORG, $date, $user, IBEX::AlgMed::ALLERGIES(), undef, $add, $inact, $args);
my $last_line = last_chart_line($chart_file);
IBEX::AlgMed::chart_alg_med(@params);
my $new_line = last_chart_line($chart_file);
is($last_line, $new_line, "Chart file unchanged for inactivation without correct parameters for chart_alg_med()");

$inact = ["$new_num|$new_name"];
my @params = ($DB, $IBEX, $SITE, \%ORG, $date, $user, IBEX::AlgMed::ALLERGIES(), undef, $add, $inact, $args);
my $last_line = last_chart_line($chart_file);
IBEX::AlgMed::chart_alg_med(@params);
my $new_line = last_chart_line($chart_file);
is($last_line, $new_line, "Chart file unchanged for inactivation without correct parameters for chart_alg_med()");

my $reaction = 'new reaction';
$add = ["$new_num|$new_name|$new_cmt|$reaction"];
$inact = $add;
my @params = ($DB, $IBEX, $SITE, \%ORG, $date, $user, IBEX::AlgMed::ALLERGIES(), undef, $add, $inact, $args);
my $last_line = last_chart_line($chart_file);
IBEX::AlgMed::chart_alg_med(@params);
my $new_line = last_chart_line($chart_file);
isnt($last_line, $new_line, "Chart file changed for inactivation/edit with correct parameters for chart_alg_med()");
my $line_data = IBEX::CHART::chart_line($new_line);
is($line_data->{'table_xref'}, $new_num, 'Wrote expected table_xref value for edit');
is($line_data->{'section'}, 'ALLERGY', 'Wrote expected section name for edit');
is($line_data->{'sys_time'}, $date, 'Wrote expected system time for edit');
is($line_data->{'user'}, $user, 'Wrote expected user number for edit');
is($line_data->{'nct'}, IBEX::EMR::NCT_ALLERGY(), 'Wrote expected nct number for edit');
is($line_data->{'part'}, $new_name, 'Wrote expected part name for edit');
is($line_data->{'data'}, "^cReaction:=$reaction&^c-=$new_cmt\n", 'Wrote expected comment for edit');
my @matching_lines = grep { $_->{'table_xref'} == $new_num } @{IBEX::CHART::read_active_chart_lines($chart_file)};
is(@matching_lines, 1, 'Only one active line for entry after edit');

# Now try this with entries that contain special characters in the name. Make sure they can be edited
# and inactivated.
foreach my $type (IBEX::AlgMed::ALLERGIES(), IBEX::AlgMed::CURRENT_MEDICATIONS()) {
  my $nct = ($type eq IBEX::AlgMed::ALLERGIES() ? IBEX::EMR::NCT_ALLERGY() : IBEX::EMR::NCT_MEDICATIONS());
  my $section = ($type eq IBEX::AlgMed::ALLERGIES() ? 'ALLERGY' : 'CURRENT MEDICATIONS');
  
  my $new_name = 'A&BC^D';
  my $new_num = int(rand(10000));
  my $add = ["$new_num|$new_name"];
  my @params = ($DB, $IBEX, $SITE, \%ORG, $date, $user, $type, undef, $add, $inact, $args);
  my $last_line = last_chart_line($chart_file);
  IBEX::AlgMed::chart_alg_med(@params);
  my $new_line = last_chart_line($chart_file);
  my $line_data = IBEX::CHART::chart_line($new_line);
  is($line_data->{'table_xref'}, $new_num, "Wrote expected table_xref value for $type add w/ special characters");
  is($line_data->{'section'}, $section, "Wrote expected section name for $type add w/ special characters");
  is($line_data->{'sys_time'}, $date, "Wrote expected system time for $type add w/ special characters");
  is($line_data->{'user'}, $user, "Wrote expected user number for $type add w/ special characters");
  is($line_data->{'nct'}, $nct, "Wrote expected nct number for $type add w/ special characters");
  is($line_data->{'part'}, IBEX::Escape::chart_escape($new_name), "Wrote expected part name for $type add w/ special characters");
  
  $add = ["$new_num|$new_name|$new_cmt|$reaction"];
  $inact = $add;
  my @params = ($DB, $IBEX, $SITE, \%ORG, $date, $user, $type, undef, $add, $inact, $args);
  my $last_line = last_chart_line($chart_file);
  IBEX::AlgMed::chart_alg_med(@params);
  my $new_line = last_chart_line($chart_file);
  isnt($last_line, $new_line, "Chart file changed for inactivation/edit of $type with special characters in name for chart_alg_med()");
  my $line_data = IBEX::CHART::chart_line($new_line);
  is($line_data->{'table_xref'}, $new_num, "Wrote expected table_xref value for $type edit w/ special characters");
  is($line_data->{'section'}, $section, "Wrote expected section name for $type edit w/ special characters");
  is($line_data->{'sys_time'}, $date, "Wrote expected system time for $type edit w/ special characters");
  is($line_data->{'user'}, $user, "Wrote expected user number for $type edit w/ special characters");
  is($line_data->{'nct'}, $nct, "Wrote expected nct number for $type edit w/ special characters");
  is($line_data->{'part'}, IBEX::Escape::chart_escape($new_name), "Wrote expected part name for $type edit w/ special characters");
  my $match = ($type eq IBEX::AlgMed::ALLERGIES() ? "^cReaction:=$reaction&^c-=$new_cmt\n" : "^c=$reaction. $new_cmt\n");
  is($line_data->{'data'}, $match, "Wrote expected comment for $type edit w/ special characters");
  my @matching_lines = grep { $_->{'table_xref'} == $new_num } @{IBEX::CHART::read_active_chart_lines($chart_file)};
  is(@matching_lines, 1, "Only one active line for $type entry with special characters");
  
  my $inact = ["$new_num|$new_name|$new_cmt|$reaction"]; 
  $add = undef;
  my @params = ($DB, $IBEX, $SITE, \%ORG, $date, $user, $type, undef, undef, $inact, $args);
  my $last_line = last_chart_line($chart_file);
  IBEX::AlgMed::chart_alg_med(@params);
  my $new_line = last_chart_line($chart_file);
  isnt($last_line, $new_line, "Chart file changed for $type inactivation with special characters in name for chart_alg_med()");
  my @matching_lines = grep { $_->{'table_xref'} == $new_num } @{IBEX::CHART::read_active_chart_lines($chart_file)};
  is(@matching_lines, 0, "No active line for $type entry with special characters");
  
  # Make sure that if an inactivation is being performed but the input data cannot
  # be matched in the chart (for allergies), nothing happens.
  if ($type eq IBEX::AlgMed::ALLERGIES()) {
    my $add = ["bar|$new_name"];
    my $inact = $add;
    my $line = last_chart_line($chart_file);
    my @params = ($DB, $IBEX, $SITE, \%ORG, $date, $user, $type, undef, $add, $inact, $args);
    my $start_size = -s $chart_file;
    IBEX::AlgMed::chart_alg_med(@params);
    my $end_size = -s $chart_file;
    is($start_size, $end_size, "Chart file unchanged for $type edit/inactivate without matching active data in chart");
    is(last_chart_line($chart_file), $line, 'Last chart line is still the same');
  }
}

# Additional process_obsolete_drugs tests
my @drugs = {'brand' => 'foo', 'name' => 'foo', 'drug' => '1784000'};
my $sql = 'SELECT TOP 10 brand,drug FROM multum..multum_dname';
while(my $res = $DB->select_rows($sql)) {
  $res->{'name'} = $res->{'brand'};
  push(@drugs, $res);
}
my %obs;
foreach(@drugs) {
  next if $_ eq $drugs[0];
  my $sql = "SELECT drug,brand FROM multum..multum_denorm WHERE drug=? AND brand=?";
  my $res = $DB->select_row($sql, $_->{'drug'}, $_->{'name'});
  unless($res->{'drug'} || $res->{'brand'}) {
    push(@{$obs{$_->{'drug'}}}, $_->{'name'});
  }
}

my $ret = $alg_med->process_obsolete_drugs(\@drugs);
is_deeply(\%obs, $ret, 'Got expected obsolete drug structure return');
my $store = {};
my $ret = $alg_med->process_obsolete_drugs(\@drugs, $store);
is_deeply(\%obs, $store, 'Got expected obsolete drug structure set in store');

sub cleanup {
  if ($DB) {
    $DB->execute('DELETE FROM ibex..hst WHERE ibex=?', $IBEX_HST);
    $DB->execute('DELETE FROM ibex..pat WHERE ibex=?', $IBEX);
    $DB->execute('DELETE FROM ibex..alg_audit WHERE ibex IN(?,?)', $IBEX, $IBEX_HST);
    
    clear_hie('hie_alg', $PERSON, $ACCTNUM);
    clear_hie('hie_alg', $hie_person, $hie_acctnum) if $hie_person;
    clear_hie('hie_meds', $PERSON, $ACCTNUM);
    clear_hie('hie_meds', $hie_person, $hie_acctnum) if $hie_acctnum;        

    foreach my $table (keys(%inserts)) {
      foreach(@{$inserts{$table}}) {
        my $id_col = ($_->{'ibex'} =~ /\S/ ? 'ibex' : $_->{'id'} =~ /\S/ ? 'id' : 'person');
        if ($table =~ /picklist/) {
          $id_col = 'med_name';
        }
        if ($table eq 'alg') {
          my @del;
          my $SQL = "SELECT num FROM alg WHERE $id_col=?";
          while(my $res = $DB->select_rows($SQL, $_->{$id_col})) {
            push(@del, $res->{'num'});
          }
          if (@del) {
            $DB->execute("DELETE FROM ibex..alg_audit WHERE num IN('" . join("','", @del) . "')");
          }
        }
        $DB->execute("DELETE FROM $table WHERE $id_col=?", $_->{$id_col});
      }
    }
  }
  unlink $rxhold if (-e $rxhold);

  if ($chart_file && @chart_lines) {
    open my $c, '>', $chart_file;
    print $c @chart_lines;
    close $c;
  }
  if ($hst_chart_file && @hst_chart_lines) {
    open my $c, '>', $hst_chart_file;
    print $c @hst_chart_lines;
    close $c;
  }

  return;
}

sub clear_hie {
  my ($tbl, $person, $acctnum) = @_;
  
  $DB->execute('DELETE FROM ibex..' . $tbl . ' WHERE person=? AND acctnum=?', $person, $acctnum);
}

sub check_attributes {
  my ($alg_med, $expected) = @_;

  my @call = caller();
  my $from = "  from " . $call[1] . ' line ' . $call[2] . '.';

  foreach my $attr (keys(%{$expected})) {
    if(isa_ok($alg_med->{$attr}, ref $expected->{$attr}->{'ref'}, "'$attr'")) {
      my @results = (ref $expected->{$attr}->{'ref'} eq ref []) ?
                    @{$alg_med->{$attr}} : keys(%{$alg_med->{$attr}});
      my $match_count = ref $expected->{$attr}->{'count'} eq ref {} ? $expected->{$attr}->{'count'}->{$drug_db_type} : $expected->{$attr}->{'count'};
      unless(is(@results, $match_count,  "'$attr' count == " . $match_count)) {
        diag("$from\n" . Dumper(\@results));
      }
    } else {
      diag($from);
    }
  }

  return;
}

sub get_alg {
  my $num = shift;

  return $DB->select_row("SELECT * FROM alg WHERE num=?", $num);
}

sub get_audit_entries {
  my $IBEX = shift;

  my @lines;
  while(my $res = $DB->select_rows("SELECT * FROM alg_audit WHERE ibex=? ORDER BY date", $IBEX)) {
    push(@lines, $res);
  }

  return \@lines;
}

sub get_interface_tests {
  my $valid = shift;
  my $ct_drug = shift;

  # Multum test data
  if ($drug_db_type eq MULTUM) {
    return (
      # Invalid cat
      {'class'     => 0, 'cat'     => 958302, 'drug'     => 0,         'name'     => 'Ciproflaxin 250mg',
       'exp_class' => 0, 'exp_cat' => 0,      'exp_drug' => FREE_TEXT, 'exp_name' => 'Ciproflaxin 250mg' },

      # Invalid name associated with valid class, cat, drug
      {'class'     => 89, 'cat'     => 130, 'drug'     => $ct_drug, 'name'     => "Clobberin' Time",
       'exp_class' => 0,  'exp_cat' => 0,   'exp_drug' => $ct_drug, 'exp_name' => "Clobetasol topical" },

      # Invalid class
      {'class'     => 0, 'cat'     => 2, 'drug'     => 'd00056', 'name'     => 'Kefurox',
       'exp_class' => 0, 'exp_cat' => 0, 'exp_drug' => 'd00056', 'exp_name' => 'Kefurox' },

      # Invalid cat and class
      {'class'     => 0,  'cat'     => 0,   'drug'     => 'd00861', 'name'     => 'Triptone',
       'exp_class' => 0,  'exp_cat' => 0,   'exp_drug' => 'd00861', 'exp_name' => 'Triptone' },

      # Invalid cat, class, and drug
      {'class'     => 0, 'cat'     => 0, 'drug'     => 'd00000',  'name'     => 'Dycill',
       'exp_class' => 0, 'exp_cat' => 0, 'exp_drug' => FREE_TEXT, 'exp_name' => 'Dycill' },

      # Invalid everything
      {'class'    =>  0, 'cat'     => 0, 'drug'     => 'AVC',     'name'     => 'WTF',
     	 'exp_class' => 0, 'exp_cat' => 0, 'exp_drug' => FREE_TEXT, 'exp_name' => 'WTF' },

      # Valid everything
      $valid,

      # An FT entry
      {'class'     => 0, 'cat'     => 0, 'drug'     => FREE_TEXT, 'name'     => 'NKDA',
    	 'exp_class' => 0, 'exp_cat' => 0, 'exp_drug' => FREE_TEXT, 'exp_name' => 'NKDA' },

      # An FT entry, 0 drug
      {'class'     => 0, 'cat'     => 0, 'drug'     =>  0,        'name'     => 'NKDA 2',
    	 'exp_class' => 0, 'exp_cat' => 0, 'exp_drug' => FREE_TEXT, 'exp_name' => 'NKDA 2' },

      # An FT entry, empty drug
      {'class'     => 0, 'cat'     => 0, 'drug'     => '',        'name'     => 'NKDA 3',
    	 'exp_class' => 0, 'exp_cat' => 0, 'exp_drug' => FREE_TEXT, 'exp_name' => 'NKDA 3' },

      # Non-numeric class
      {'class'     => 'A', 'cat'     => 0, 'drug'     => '',        'name'     => 'None',
    	 'exp_class' => 0,   'exp_cat' => 0, 'exp_drug' => FREE_TEXT, 'exp_name' => 'None' },

      # Non-numeric cat
      {'class'     => 0, 'cat'     => 'B', 'drug'     => '',        'name'     => 'No Known DA',
    	 'exp_class' => 0, 'exp_cat' => 0,   'exp_drug' => FREE_TEXT, 'exp_name' => 'No Known DA' },

      # Non-numeric class and cat
      {'class'     => 'C', 'cat'     => 'D', 'drug'     =>  '',       'name'     => 'No Known Drug A',
    	 'exp_class' => 0,   'exp_cat' => 0,   'exp_drug' => FREE_TEXT, 'exp_name' => 'No Known Drug A' },

      # Empty class and cat
      {                                  'drug'     =>  '',       'name'     => 'No Known Allergies',
    	 'exp_class' => 0, 'exp_cat' => 0, 'exp_drug' => FREE_TEXT, 'exp_name' => 'No Known Allergies' },

      # Non-numeric cat, 0 drug
      {'class'     => 0, 'cat'     => 'C', 'drug'     => '0',       'name'     => 'No Known DA 2',
    	 'exp_class' => 0, 'exp_cat' => 0,   'exp_drug' => FREE_TEXT, 'exp_name' => 'No Known DA 2' },

      # Non-numeric class and cat, 0 drug
      {'class'     => 'C','cat'     => 'D', 'drug'     => '0',       'name'     => 'Alpha Cat/Class',
       'exp_class' => 0,  'exp_cat' => 0,   'exp_drug' => FREE_TEXT, 'exp_name' => 'Alpha Cat/Class' },

      # Empty class and cat, 0 drug
      {                                  'drug'     => '0',       'name'     => 'No Cat/Class supplied',
    	 'exp_class' => 0, 'exp_cat' => 0, 'exp_drug' => FREE_TEXT, 'exp_name' => 'No Cat/Class supplied' },

      # Combo drug, no class/cat
      {                                  'drug'     => 'd05856', 'name'     => 'Duetact',
    	 'exp_class' => 0, 'exp_cat' => 0, 'exp_drug' => 'd05856', 'exp_name' => 'Duetact' },

      # Combo drug, class/cat empty 0 (correct)
      {'class'     => '0', 'cat'     => '0', 'drug'     => 'd01246', 'name'     => 'Benzoyl Peroxide',
    	 'exp_class' => 0,   'exp_cat' => 0,   'exp_drug' => 'd01246', 'exp_name' => 'Benzoyl Peroxide' },
    );

    
  # FDB test data
  } else {
    return (
      # Invalid cat
      {'class'     => 0, 'cat'     => 958302, 'drug'     => 0,         'name'     => 'Ciproflaxin 250mg',
       'exp_class' => 0, 'exp_cat' => 0,      'exp_drug' => FREE_TEXT, 'exp_name' => 'Ciproflaxin 250mg' },

      # Invalid name associated with valid class, cat, drug
      {'class'     => 2, 'cat'     => 360, 'drug'     => $ct_drug, 'name'     => "Clobberin' Time",
       'exp_class' => 0, 'exp_cat' => 0,   'exp_drug' => $ct_drug, 'exp_name' => "clobetasol propionate" },

      # Invalid class
      {'class'     => 0, 'cat'     => 477, 'drug'     => 'R10489752', 'name'     => 'Kefurox IV',
       'exp_class' => 0, 'exp_cat' => 0,   'exp_drug' => 'R10489752', 'exp_name' => 'Kefurox IV' },

      # Invalid cat and class
      {'class'     => 0, 'cat'     => 0, 'drug'     => 'R01053179', 'name'     => 'Triptone',
       'exp_class' => 0, 'exp_cat' => 0, 'exp_drug' => 'R01053179', 'exp_name' => 'Triptone' },

      # Invalid cat, class, and drug
      {'class'     => 0, 'cat'     => 0, 'drug'     => 'd00000',  'name'     => 'Dycill',
       'exp_class' => 0, 'exp_cat' => 0, 'exp_drug' => FREE_TEXT, 'exp_name' => 'Dycill' },

      # Invalid everything
      {'class'    =>  0, 'cat'     => 0, 'drug'     => 'AVC',     'name'     => 'WTF',
     	 'exp_class' => 0, 'exp_cat' => 0, 'exp_drug' => FREE_TEXT, 'exp_name' => 'WTF' },

      # Valid everything
      $valid,

      # An FT entry
      {'class'     => 0, 'cat'     => 0, 'drug'     => FREE_TEXT, 'name'     => 'NKDA',
    	 'exp_class' => 0, 'exp_cat' => 0, 'exp_drug' => FREE_TEXT, 'exp_name' => 'NKDA' },

      # An FT entry, 0 drug
      {'class'     => 0, 'cat'     => 0, 'drug'     =>  0,        'name'     => 'NKDA 2',
    	 'exp_class' => 0, 'exp_cat' => 0, 'exp_drug' => FREE_TEXT, 'exp_name' => 'NKDA 2' },

      # An FT entry, empty drug
      {'class'     => 0, 'cat'     => 0, 'drug'     => '',        'name'     => 'NKDA 3',
    	 'exp_class' => 0, 'exp_cat' => 0, 'exp_drug' => FREE_TEXT, 'exp_name' => 'NKDA 3' },

      # Non-numeric class
      {'class'     => 'A', 'cat'     => 0, 'drug'     => '',        'name'     => 'None',
    	 'exp_class' => 0,   'exp_cat' => 0, 'exp_drug' => FREE_TEXT, 'exp_name' => 'None' },

      # Non-numeric cat
      {'class'     => 0, 'cat'     => 'B', 'drug'     => '',         'name'     => 'No Known DA',
    	 'exp_class' => 0, 'exp_cat' => 0,   'exp_drug' => FREE_TEXT, 'exp_name' => 'No Known DA' },

      # Non-numeric class and cat
      {'class'     => 'C', 'cat'     => 'D', 'drug'     =>  '',       'name'     => 'No Known Drug A',
    	 'exp_class' => 0,   'exp_cat' => 0,   'exp_drug' => FREE_TEXT, 'exp_name' => 'No Known Drug A' },

      # Empty class and cat
      {                                  'drug'     =>  '',       'name'     => 'No Known Allergies',
    	 'exp_class' => 0, 'exp_cat' => 0, 'exp_drug' => FREE_TEXT, 'exp_name' => 'No Known Allergies' },

      # Non-numeric cat, 0 drug
      {'class'     => 0, 'cat'     => 'C', 'drug'     => '0',       'name'     => 'No Known DA 2',
    	 'exp_class' => 0, 'exp_cat' => 0,   'exp_drug' => FREE_TEXT, 'exp_name' => 'No Known DA 2' },

      # Non-numeric class and cat, 0 drug
      {'class'     => 'C','cat'     => 'D', 'drug'     => '0',       'name'     => 'Alpha Cat/Class',
       'exp_class' => 0,  'exp_cat' => 0,   'exp_drug' => FREE_TEXT, 'exp_name' => 'Alpha Cat/Class' },

      # Empty class and cat, 0 drug
      {                                  'drug'     => '0',       'name'     => 'No Cat/Class supplied',
    	 'exp_class' => 0, 'exp_cat' => 0, 'exp_drug' => FREE_TEXT, 'exp_name' => 'No Cat/Class supplied' },

      # Combo drug, no class/cat
      {                                  'drug'     => 'R01082567', 'name'     => 'DUETACT',
    	 'exp_class' => 0, 'exp_cat' => 0, 'exp_drug' => 'R01082567', 'exp_name' => 'DUETACT' },

      # Combo drug, class/cat empty 0 (correct)
      {'class'     => '0', 'cat'     => '0', 'drug'     => 'R05268725', 'name'     => 'benzoyl peroxide 4.5 %-10 % Topical Cleanser',
    	 'exp_class' => 0,   'exp_cat' => 0,   'exp_drug' => 'R05268725', 'exp_name' => 'benzoyl peroxide 4.5 %-10 % Topical Cleanser' },
    ); 
  }
}

sub get_test_drug {
  my ($SITE, $IBEX, $type) = @_;

  my $info = {
    'site'           => $SITE,
    'ibex'           => $IBEX,
    'type'           => $type,
    'name'           => 'Anticoagulant Drug',
    'drug'           => ($type eq IBEX::AlgMed::CURRENT_MEDICATIONS() ? {MULTUM() => 'd00022',                   FDB() => 'R01051388'} : undef),
    'doseform'       => ($type eq IBEX::AlgMed::CURRENT_MEDICATIONS() ? {MULTUM() => ' : Tablet : 10 Mg : Oral', FDB() => ' : TABLET : 1 mg : ORAL'} : undef),
    'ndc'            => ($type eq IBEX::AlgMed::CURRENT_MEDICATIONS() ? {MULTUM() => '38779047410',              FDB() => '68382005201'} : undef),
    'alg_drug_id'    => ($type eq IBEX::AlgMed::ALLERGIES() ?           {MULTUM() => 'd00022',                   FDB() => 'L002812'} : undef),
    'alt_name'       => 'Warfarin',
    'status'         => IBEX::AlgMed::ACTIVE(),
    'actionstatus'   => IBEX::AlgMed::CONFIRMED(),
    'write_to_chart' => 'Y',
  };
  
  set_db_specific_values($info);
  
  return $info;
}

sub insert_dump {
  my ($patient, $type, $args) = @_;
  
  my $ibex = ($type eq IBEX::AlgMed::ALLERGIES() && $patient == $IBEX_HST) ? $IBEX : $patient;
  
  my @entries;
  my $sql = 'SELECT ibex,site,class,cat,drug,name,type,status,reaction,severity,source,dose,unit,route,sched,cmt,previous_visit_num FROM alg WHERE ibex=?';
  while(my $res = $DB->select_rows($sql, $ibex)) {
    push(@entries, $res); 
  }
  diag("This is what was inserted for $ibex: " . Dumper($args));
  diag("The patient currently has: " . Dumper(\@entries));
}

sub last_chart_line {
  my $chart_file = shift;

  open my $c, '<', $chart_file;
  my @lines = grep { /\S/ } <$c>;
  close $c;

  return @lines ? $lines[-1] : undef;
}

sub set_db_specific_values {
  foreach my $drug (@_) {
    next unless ref $drug eq ref {};
    
    foreach my $k (keys %{$drug}) {
      if (ref $drug->{$k} eq ref {} && exists $drug->{$k}->{MULTUM()} && exists $drug->{$k}->{FDB()}) {
        $drug->{$k} = $drug->{$k}->{$drug_db_type};
      } 
    }
  }
}

sub set_insert_data {
  %defaults = (
    'alg' => {
      'datechg' => '',  'cmt'      => '',    'multi'   => '',  'unit'  => '', 
      'route'   => '',  'sched'    => '',    'dose'    => '',  'taken' => '',
      'recstat' => '',  'recnotes' => '',    'usrchg'  => '0', 'usr'   => '0',
      'status'  => 'A', 'site'     => $SITE, 'dateadd' => $DATE,
      'actionstatus' => IBEX::AlgMed::UNCONFIRMED(),
    },
    'idx' => {
      'site' => $SITE, 'misc2' => '', 'misc3' => '', 'status' => 'A',
    },
    'med' => {
      'ack_date'             => '', 'hold_date'         => '', 'hold_sysdate'        => '',
      'unhold_date'          => '', 'unhold_sysdate'    => '', 'delete_date'         => '',
      'give_date'            => '', 'give_sysdate'      => '', 'order_for_usr'       => '',
      'order_usr'            => '', 'ack_usr '          => '', 'hold_usr'            => '',
      'unhold_usr'           => '', 'give_usr'          => '', 'stop_usr'            => '',
      'stop_date'            => '', 'stop_sysdate'      => '', 'iv_site'             => '',
      'iv_location'          => '', 'exclude_usr'       => '', 'cpt_losecslink'      => '',
      'dose'                 => '', 'med_time'          => '', 'cancel_date'         => '',
      'cancel_sysdate'       => '', 'cancel_usr'        => '', 'delete_usr'          => '',
	  'discontinue_date'     => '', 'discontinued_date' => '', 'discontinue_sysdate' => '',
	  'discontinued_sysdate' => '', 'discontinue_usr'   => '', 'discontinued_usr'    => '',
      'med_barcode'          => '',
    },
    'med_details' => {
      'entered_dose' => '', 'ibex' => $IBEX, 'site' => $SITE,
      'entered_unit' => '',
    },  
  );
  
  %inserts = (
    'alg' => [
      {
        'ibex'        => $IBEX,
        'class'       => {MULTUM() => '133',      FDB() => '1131'},
        'cat'         => {MULTUM() => '183',      FDB() => '338'},
        'alg_drug_id' => {MULTUM() => 'd00022',   FDB() => 'L002812'},
        'name'        => {MULTUM() => 'Coumadin', FDB() => 'Coumadin'},
        'drug'        => {MULTUM() => 'd00022',   FDB() => 'L002812'},
        'type'        => IBEX::AlgMed::ALLERGIES(),
        'algreact'    => 1,
      },
      {
        'ibex'         => $IBEX,
        'class'        => {MULTUM() => '1',      FDB() => '1'},
        'cat'          => {MULTUM() => '3',      FDB() => '476'},
        'algreact'     => {MULTUM() => 'd00088', FDB() => 'L003963'},
        'alg_drug_id'  => {MULTUM() => 'd00088', FDB() => 'L003963'},
        'drug'         => {MULTUM() => 'd00088', FDB() => 'L003963'},
        'name'         => 'amoxicillin',
        'type'         => IBEX::AlgMed::ALLERGIES(),
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
      },
      {
        'ibex'        => $IBEX,
        'class'       => {MULTUM() => '134', FDB() => '1132'},
        'cat'         => {MULTUM() => '184', FDB() => '339'},
        'alg_drug_id' => '',
        'drug'        => FREE_TEXT,
        'name'        => 'Coumadin!',
        'type'        => IBEX::AlgMed::ALLERGIES(),
      },
      {
        'ibex'         => $IBEX,
        'class'        => {MULTUM() => '48',     FDB() => '0'},
        'cat'          => {MULTUM() => '62',     FDB() => '0'},
        'alg_drug_id'  => {MULTUM() => 'd00252', FDB() => 'R10488567'},
        'drug'         => {MULTUM() => 'd00252', FDB() => 'R10488567'},
        'name'         => 'Heparin Sodium',
        'type'         => IBEX::AlgMed::CURRENT_MEDICATIONS(),
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
      },
      {
        'ibex'         => $IBEX,
        'class'        => {MULTUM() => '161', FDB() => '583'},
        'cat'          => {MULTUM() => '221', FDB() => '900103'},
        'alg_drug_id'  => '',
        'drug'         => FREE_TEXT,
        'name'         => 'Viagra!',
        'type'         => IBEX::AlgMed::CURRENT_MEDICATIONS(),
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
      },
      {
        'ibex'        => $IBEX_HST,
        'class'       => {MULTUM() => '133',      FDB() => '1131'},
        'cat'         => {MULTUM() => '183',      FDB() => '338'},
        'alg_drug_id' => {MULTUM() => 'd00022',   FDB() => 'L002812'},
        'name'        => {MULTUM() => 'Coumadin', FDB() => 'Coumadin'},
        'drug'        => {MULTUM() => 'd00022',   FDB() => 'L002812'},
        'type'        => IBEX::AlgMed::ALLERGIES(),
        'algreact'    => 1,
      },
      {
        'ibex'        => $IBEX_HST,
        'class'       => {MULTUM() => '134', FDB() => '1132'},
        'cat'         => {MULTUM() => '184', FDB() => '339'},
        'alg_drug_id' => '',
        'drug'        => FREE_TEXT,
        'name'        => 'Coumadin!',
        'type'        => IBEX::AlgMed::ALLERGIES(),
      },
      {
        'ibex'         => $IBEX_HST,
        'class'        => {MULTUM() => '0',      FDB() => '0'},
        'cat'          => {MULTUM() => '0',      FDB() => '0'},
        'alg_drug_id'  => {MULTUM() => 'd00252', FDB() => 'R10488567'},
        'drug'         => {MULTUM() => 'd00252', FDB() => 'R10488567'},
        'name'         => 'Heparin Sodium',
        'type'         => IBEX::AlgMed::CURRENT_MEDICATIONS(),
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
      },
      {
        'ibex'         => $IBEX_HST,
        'class'        => {MULTUM() => '0', FDB() => '0'},
        'cat'          => {MULTUM() => '0', FDB() => '0'},
        'alg_drug_id'  => '',
        'drug'         => FREE_TEXT,
        'name'         => 'Viagra!',
        'type'         => IBEX::AlgMed::CURRENT_MEDICATIONS(),
        'actionstatus' => IBEX::AlgMed::CONFIRMED(),
      },
    ],
    'hie_alg' => [
      {
        'person'         => $PERSON,
        'site'           => $SITE,
        'status'         => 'A',
        'class'          => '0',
        'cat'            => '0',
        'drug'           => 'd10101',
        'name'           => 'HIEAlg1',
        'algtype'        => '',
        'comment'        => '',
        'severity'       => '',
        'sensitive'      => '',
        'source'         => '',
        'statusdt'       => '',
        'actionstatus'   => IBEX::AlgMed::UNCONFIRMED(),
        'acctnum'        => $ACCTNUM,
        'severity_desc'  => '',
        'sensitive_desc' => '',
        'algreact'       => 1,
      },
    ],
    'hie_meds' => [
      {
        'person'       => $PERSON,
        'site'         => $SITE,
        'status'       => 'A',
        'class'        => '',
        'cat'          => '',
        'drug'         => {MULTUM() => 'd00101', FDB() => 'R01052656'},
        'name'         => 'HIEMed1',
        'dose'         => '',
        'unit'         => '',
        'route'        => '',
        'sched'        => '',
        'strength'     => '',
        'comment'      => '',
        'source'       => '',
        'statusdt'     => '',
        'actionstatus' => IBEX::AlgMed::UNCONFIRMED(),
        'acctnum'      => $ACCTNUM,
      },
    ],
    'idx' => [
      {
        'type' => IBEX::AlgMed::ALLERGIES() . 'O',
        'id'   => 'AlgMed1',
        'name' => 'AlgMed1',
        'misc' => 'Y',
      },
      {
        'type'   => IBEX::AlgMed::ALLERGIES() . 'O',
        'id'     => 'AlgMed2',
        'status' => 'Y',
        'name'   => 'AlgMed2',
        'misc'   => 'Y',
      },
      {
        'type'   => IBEX::AlgMed::ALLERGIES() . 'O',
        'id'     => 'AlgMed3',
        'status' => 'I',
        'name'   => 'AlgMed3',
        'misc'   => 'A',
      },
      {
        'type'   => IBEX::AlgMed::ALLERGIES() . 'O',
        'id'     => 'AlgMed4',
        'status' => 'Y',
        'name'   => 'AlgMed4',
        'misc'   => 'A',
      },
      {
        'type'  => IBEX::AlgMed::ALLERGY_REACTION_TYPE(),
        'id'    => 'AlgMed9',
        'name'  => 'AlgMed9',
        'misc2' => 'AlgMed9 Description',
      },
      {
        'type'  => IBEX::AlgMed::ALLERGY_REACTION_TYPE(),
        'id'    => 'AlgMed10',
        'name'  => 'AlgMed10',
        'misc2' => 'AlgMed10 Description',
      },
      {
        'type'   => IBEX::AlgMed::ALLERGY_REACTION_TYPE(),
        'id'     => 'AlgMed11',
        'status' => 'I',
        'name'   => 'AlgMed11',
        'misc2'  => 'AlgMed11 Description',
      },
      {
        'type'  => IBEX::AlgMed::ALLERGY_SEVERITY_TYPE(),
        'id'    => 'AlgMed12',
        'name'  => 'AlgMed12',
        'misc2' => 'AlgMed12 Description',
      },
      {
        'type'  => IBEX::AlgMed::ALLERGY_SEVERITY_TYPE(),
        'id'    => 'AlgMed13',
        'name'  => 'AlgMed13',
        'misc2' => 'AlgMed13 Description',
      },
      {
        'type'   => IBEX::AlgMed::ALLERGY_SEVERITY_TYPE(),
        'id'     => 'AlgMed14',
        'status' => 'I',
        'name'   => 'AlgMed14',
        'misc2'  => 'AlgMed14 Description',
      },
      {
        'type'  => IBEX::AlgMed::ALLERGY_SOURCE_TYPE(),
        'id'    => 'AlgMed15',
        'name'  => 'AlgMed15',
        'misc2' => 'AlgMed15 Description',
      },
      {
        'type'   => IBEX::AlgMed::ALLERGY_SOURCE_TYPE(),
        'id'     => 'AlgMed16',
        'name'   => 'AlgMed16',
        'misc2'  => 'AlgMed16 Description',
      },
      {
        'type'   => IBEX::AlgMed::ALLERGY_SOURCE_TYPE(),
        'id'     => 'AlgMed17',
        'status' => 'I',
        'name'   => 'AlgMed17',
        'misc2'  => 'AlgMed17 Description',
      },
      {
        'type'   => IBEX::AlgMed::CURRENT_MEDICATIONS() . 'O',
        'id'     => 'AlgMed5',
        'name'   => 'AlgMed5',
        'misc'   => 'Y',
      },
      {
        'type'   => IBEX::AlgMed::CURRENT_MEDICATIONS() . 'O',
        'id'     => 'AlgMed6',
        'status' => 'Y',
        'name'   => 'AlgMed6',
        'misc'   => 'Y',
      },
      {
        'type'   => IBEX::AlgMed::CURRENT_MEDICATIONS() . 'O',
        'id'     => 'AlgMed7',
        'status' => 'I',
        'name'   => 'AlgMed7',
        'misc'   => 'A',
      },
      {
        'type'   => IBEX::AlgMed::CURRENT_MEDICATIONS() . 'O',
        'id'     => 'AlgMed8',
        'status' => 'Y',
        'name'   => 'AlgMed8',
        'misc'   => 'A',
      },
      {
        'type'   => IBEX::AlgMed::MEDICATION_UNIT_TYPE(),
        'id'     => 'AlgMed18',
        'name'   => 'AlgMed18',
        'misc2'  => 'AlgMed18 Description',
      },
      {
        'type'   => IBEX::AlgMed::MEDICATION_UNIT_TYPE(),
        'id'     => 'AlgMed19',
        'name'   => 'AlgMed19',
        'misc2'  => 'AlgMed19 Description',
      },
      {
        'type'   => IBEX::AlgMed::MEDICATION_UNIT_TYPE(),
        'id'     => 'AlgMed20',
        'status' => 'I',
        'name'   => 'AlgMed20',
        'misc2'  => 'AlgMed20 Description',
      },
      {
        'type'   => IBEX::AlgMed::MEDICATION_ROUTE_TYPE(),
        'id'     => 'AlgMed21',
        'name'   => 'AlgMed21',
        'misc2'  => 'AlgMed21 Description',
      },
      {
        'type'   => IBEX::AlgMed::MEDICATION_ROUTE_TYPE(),
        'id'     => 'AlgMed22',
        'name'   => 'AlgMed22',
        'misc2'  => 'AlgMed22 Description',
      },
      {
        'type'   => IBEX::AlgMed::MEDICATION_ROUTE_TYPE(),
        'id'     => 'AlgMed23',
        'status' => 'I',
        'name'   => 'AlgMed23',
        'misc2'  => 'AlgMed23 Description',
      },
      {
        'type'   => IBEX::AlgMed::MEDICATION_SCHEDULE_TYPE(),
        'id'     => 'AlgMed24',
        'name'   => 'AlgMed24',
        'misc2'  => 'AlgMed24 Description',
      },
      {
        'type'   => IBEX::AlgMed::MEDICATION_SCHEDULE_TYPE(),
        'id'     => 'AlgMed25',
        'name'   => 'AlgMed25',
        'misc2'  => 'AlgMed25 Description',
      },
      {
        'type'   => IBEX::AlgMed::MEDICATION_SCHEDULE_TYPE(),
        'id'     => 'AlgMed25',
        'status' => 'I',
        'name'   => 'AlgMed25',
        'misc2'  => 'AlgMed25 Description',
      },
      {
        'type'   => IBEX::AlgMed::PRESCRIPTION_SCHEDULE_TYPE(),
        'id'     => 'AlgMed26',
        'name'   => 'AlgMed26',
        'misc2'  => 'AlgMed26 Description',
      },
      {
        'type'   => IBEX::AlgMed::PRESCRIPTION_SCHEDULE_TYPE(),
        'id'     => 'AlgMed27',
        'name'   => 'AlgMed27',
        'misc2'  => 'AlgMed27 Description',
      },
      {
        'type'   => IBEX::AlgMed::PRESCRIPTION_SCHEDULE_TYPE(),
        'id'     => 'AlgMed28',
        'status' => 'I',
        'name'   => 'AlgMed28',
        'misc2'  => 'AlgMed28 Description',
      },
      {
        'type'   => IBEX::AlgMed::RECONCILIATION_STATUS_TYPE(),
        'id'     => 'AlgMed29',
        'name'   => 'AlgMed29',
        'misc2'  => 'AlgMed29 Description',
      },
      {
        'type'   => IBEX::AlgMed::RECONCILIATION_STATUS_TYPE(),
        'id'     => 'AlgMed30',
        'name'   => 'AlgMed30',
        'misc2'  => 'AlgMed30 Description',
      },
      {
        'type'   => IBEX::AlgMed::RECONCILIATION_STATUS_TYPE(),
        'id'     => 'AlgMed31',
        'status' => 'I',
        'name'   => 'AlgMed31',
        'misc2'  => 'AlgMed31 Description',
      },
    ],
    'med' => [
      {
        'ibex'       => $IBEX,
        'site'       => $SITE,
        'losecs'     => $MED_LOSECS,
        'status'     => 'A',
        'type'       => IBEX::AlgMed::CURRENT_MEDICATIONS(),
        'name'       => 'Colonels Mustard',
        'route'      => 'ORAL',
        'unit'       => 'MG',
        'schedule'   => '10',
        'med_repeat' => '1',
        'med_notes'  => 'Notes',
        'order_date' => $IBEX,
      },
      {
        'ibex'        => $IBEX,
        'site'        => $SITE,
        'losecs'      => '122334',
        'status'      => 'I',
        'type'        => IBEX::AlgMed::CURRENT_MEDICATIONS(),
        'name'        => 'Colonels Mustard',
        'route'       => 'ORAL',
        'unit'        => 'MG',
        'schedule'    => '10',
        'med_repeat'  => '1',
        'med_notes'   => 'Notes',
        'order_date'  => $IBEX,
        'delete_date' => '200901011256',
        'delete_usr'  => '1',
      },
      {
        'ibex'           => $IBEX,
        'site'           => $SITE,
        'losecs'         => '1234',
        'status'         => 'I',
        'type'           => IBEX::AlgMed::CURRENT_MEDICATIONS(),
        'name'           => 'Colonels Mustard',
        'route'          => 'ORAL',
        'unit'           => 'MG',
        'schedule'       => '10',
        'med_repeat'     => '1',
        'med_notes'      => 'Notes',
        'order_date'     => $IBEX,
        'cancel_date'    => '200901011256',
        'cancel_sysdate' => '20090101125656',
        'cancel_usr'     => '1',
      },
      {
        'ibex'       => $IBEX,
        'site'       => $SITE,
        'losecs'     => '94',
        'status'     => 'A',
        'type'       => IBEX::AlgMed::CURRENT_MEDICATIONS(),
        'name'       => 'Aspirin',
        'route'      => 'ORAL',
        'unit'       => 'MG',
        'schedule'   => '10',
        'med_repeat' => '1',
        'med_notes'  => 'Notes',
        'order_date' => $IBEX,
      },
      {
        'ibex'       => $IBEX,
        'site'       => $SITE,
        'losecs'     => '95',
        'status'     => 'A',
        'type'       => IBEX::AlgMed::CURRENT_MEDICATIONS(),
        'name'       => 'Aspirin',
        'route'      => 'ORAL',
        'unit'       => 'MG',
        'schedule'   => '10',
        'med_repeat' => '1',
        'med_notes'  => 'Notes',
        'order_date' => $IBEX,
      },
    ],
    'med_details' => [
      {
        'losecs'           => $MED_LOSECS,
        'brand_name'       => 'Lopressor HCT',
        'active_name'      => 'Hydrochlorothiazide',
        'drug_route'       => 'Oral',
        'drug_form'        => 'Tablet',
        'drug_strength'    => '50 Mg-100 Mg',
        'drug_db_type'     => $drug_db_type,
        'active_id'        => {MULTUM() => 'd03264',      FDB() => 'R01048719'},
        'drug_id'          => {MULTUM() => '2955',        FDB() => '414'},
        'packaging_id'     => {MULTUM() => '00028007301', FDB() => '00078046205'},
        'drug_category_id' => {MULTUM() => '55',          FDB() => '2730'},
      },
      {
        'losecs'           => $MED_LOSECS,
        'brand_name'       => 'OxyContin',
        'active_name'      => 'Hydrochlorothiazide',
        'drug_route'       => 'Oral',
        'drug_form'        => 'Tablet, Extended Release',
        'drug_strength'    => '10 Mg',
        'drug_db_type'     => $drug_db_type,
        'active_id'        => {MULTUM() => 'd00329',      FDB() => 'R01050318'},
        'drug_id'          => {MULTUM() => '5317',        FDB() => '24504'},
        'packaging_id'     => {MULTUM() => '54868381301', FDB() => '59011010025'},
        'drug_category_id' => {MULTUM() => '60',          FDB() => '583'},
      },
      {
        'losecs'           => $MED_LOSECS,
        'brand_name'       => 'Viagra',
        'active_name'      => 'Sildenafil Citrate',
        'drug_route'       => 'Oral',
        'drug_form'        => 'Tablet',
        'drug_strength'    => '25 Mg',
        'entered_dose'     => '25',
        'entered_unit'     => 'MG',
        'drug_db_type'     => $drug_db_type,
        'active_id'        => {MULTUM() => 'd04299',      FDB() => 'R01066660'},
        'drug_id'          => {MULTUM() => '6600',        FDB() => '39191'},
        'packaging_id'     => {MULTUM() => '68115088030', FDB() => '00069422030'},
        'drug_category_id' => {MULTUM() => '303',         FDB() => '281'},
      },
      {
        'losecs'           => '94',
        'brand_name'       => 'Viagra',
        'active_name'      => 'Sildenafil Citrate',
        'drug_route'       => 'Oral',
        'drug_form'        => 'Tablet',
        'drug_strength'    => '25 Mg',
        'entered_dose'     => '25',
        'entered_unit'     => 'MG',
        'drug_db_type'     => $drug_db_type,
        'active_id'        => {MULTUM() => 'd04299',      FDB() => 'R01066660'},
        'drug_id'          => {MULTUM() => '6600',        FDB() => '39191'},
        'packaging_id'     => {MULTUM() => '68115088030', FDB() => '00069422030'},
        'drug_category_id' => {MULTUM() => '303',         FDB() => '281'},
      },
    ],
    'rx' => [
      {
        'ibex'     => $IBEX,
        'site'     => $SITE,
        'usr'      => '15',
        'losecs'   => $MEDREC,
        'sysdate'  => $DATE . '00',  
        'name'     => 'Coumadin : Powder For Injection : 5 mg : Intravenous',
        'drug_cat' => 262,
        #'service'  => '3625',
        'status'   => 'A',
        'schedule' => '1X7',
        'unit'     => 1,
        'ndc'      => '00059032435',
        'drug_id'  => 'd00022',
        'form_id'  => 0,
        'dispense' => '5',
        'dose'     => '1',
      },
    ],
  );
  
  return;
}

sub setup_test_data() {
  foreach my $table (keys(%inserts)) {
    foreach my $record (@{$inserts{$table}}) {
      my %insert = %{$record};
      set_db_specific_values(\%insert);
      
      if ($table eq 'med_details') {
        $checklist{$insert{'active_id'}}++;
      } elsif ($insert{'algreact'}) {
        $checklist{$insert{'drug'} || $insert{'algreact'}}++;
      }
      if (exists $defaults{$table}) {
        foreach my $key (keys %{$defaults{$table}}) {
          next if exists $insert{$key};
          $insert{$key} = $defaults{$table}->{$key};
          $record->{$key} = $insert{$key};
        } 
      }
      
      delete $insert{'algreact'};
      my $sql = "INSERT INTO $table (" . join(',', keys(%insert)) . ') VALUES (' . join(',', map { "'$_'" } values(%insert)) . ')';
      $DB->execute($sql);
      my $err = $DB->error();
      if ($err) {
        diag("Error inserting test data: $err. Tests may fail");
        exit unless $err =~ /Cannot insert duplicate/i;
      }
    }
  }

  foreach my $code_share ('medunitcs',     'medschdcs',     'medroutecs',   'tidcs', 'currentmedspicklistcs',
                          'algreactioncs', 'algseveritycs', 'algsourcecs',           'algpicklistcs', ) {
    set_field('org', "site=$SITE", $code_share, $SITE);
  }
  
  return;
}
