#===============================================================================
#
#         FILE:  IBEX_AlgMed_Allergies.t
#
#  DESCRIPTION:  This tests the methods found in IBEX::AlgMed::Allergies.pm. It
#                creates and removes it's own data that is used for the test.
#
#===============================================================================
use strict;

use Test::More qw/no_plan/;
use Test::Exception;
use TestMethods;

use_ok('IBEX::AlgMed::Allergies');
use_ok('IBEX::AUTH');
use_ok('IBEX::Time');
use_ok('IBEX::DB');
use_ok('IBEX::EMR');
use_ok('IBEX::OrgOptions');
use_ok('Data::Dumper');
use_ok('XML::Simple');

END{ cleanup(); }

$SIG{INT}   = sub { exit; };
$SIG{BREAK} = sub { exit; };
$SIG{TERM}  = sub { exit; };

use constant {
  FDB       => IBEX::OrgOptions::FDB,
  FDB_CA    => IBEX::OrgOptions::CAN_FDB,
  MULTUM    => IBEX::OrgOptions::MULTUM,
};

my $site = 255;
my $DB  = IBEX::DB->create();
my $org  = $DB->select_row('SELECT * FROM org WHERE site=?', $site);
my $drs  = $DB->select_row('SELECT * FROM drs WHERE num=?', 1);

my $drug_db_type = IBEX::Org->new($site)->get_org_option(IBEX::OrgOptions::DRUG_DB_VENDOR());

my $user = $IBEX::AUTH::USER = $drs->{'num'};

set_field('org', "site=$site", 'gottriadt', 'N');

## insert data into the database to test
my $ibex = IBEX::Time::timestamp();
my $ibex_no_medrec     = IBEX::Time::add_minutes(2);
my $ibex_hst           = $ibex - 10000000000;
my $ibex_no_medrec_hst = $ibex_no_medrec - 10000000000;
my $medrec             = substr($ibex, 5);
my $acctnum            = substr($ibex, 0, 5);
my $acctnum_hst        = substr($ibex_hst, 0, 5);
my $person             = substr($ibex, 4, 10);

my $pat = get_test_patient({
  'ibex'    => $ibex,
  'medrec'  => $medrec,
  'person'  => $person,
  'site'    => $site,
  'acctnum' => $acctnum,
});

my $hst = get_test_patient({
  'ibex'    => $ibex_hst,
  'medrec'  => $medrec,
  'person'  => $person,
  'site'    => $site,
  'acctnum' => $acctnum_hst,
}, 1);

my $pat_no_medrec = get_test_patient({
  'ibex'    => $ibex_no_medrec,
  'site'    => $site,
  'acctnum' => $acctnum,
});

my $hst_no_medrec_pat = get_test_patient({
  'ibex'    => $ibex_no_medrec_hst,
  'site'    => $site,
  'acctnum' => $acctnum_hst,
}, 1);

my $delete_pat     = "DELETE FROM pat WHERE ibex=? AND site=?";
my $delete_hst     = "DELETE FROM hst WHERE ibex=? AND site=?";
my $delete_alg     = "DELETE FROM alg WHERE ibex=? AND site=?";
my $delete_hie_alg = "DELETE FROM hie_alg WHERE person=? AND site=?";

my %info = (
  'Ketoconazole' => {
    MULTUM() => { 'name' => 'Ketoconazole',      'alg_drug_id' => 'd00103', },
    FDB()    => { 'name' => 'ketoconazole Oral', 'alg_drug_id' => 'R01052708', },
  },
  'Aspirin' => {
    MULTUM() => { 'name' => 'Aspirin',        'alg_drug_id' => 'd00170', },
    FDB()    => { 'name' => 'Aspirin Enseal', 'alg_drug_id' => 'R01050396', },  
  },
  'Penicillin' => {
    MULTUM() => { 'name' => 'Penicillin',             'alg_drug_id' => 'd00116', },
    FDB()    => { 'name' => 'penicillin V potassium', 'alg_drug_id' => 'R01052518', },  
  },  
  'Sulindac' => {
    MULTUM() => { 'name' => 'Sulindac',        'alg_drug_id' => 'd00033', },
    FDB()    => { 'name' => 'sulindac Powder', 'alg_drug_id' => 'R23072401', },  
  },
);

foreach my $alg (keys %info) {
  $info{$alg} = $info{$alg}->{$drug_db_type};
}

# TODO: Make these use table_insert
my @alg_values = (
    "INSERT INTO alg(ibex, class, cat, usrchg, usr, dateadd, datechg, status, site, drug, alg_drug_id, name, type, actionstatus)
 VALUES ( '$ibex', '20', '41', 1, 1, ' ', ' ', 'A', '$site', '', '$info{'Ketoconazole'}->{'alg_drug_id'}', '$info{'Ketoconazole'}->{'name'}', 'A', 'U' )",
    "INSERT INTO alg(ibex, class, cat, usrchg, usr, dateadd, datechg, status, site, drug, alg_drug_id, name, type, actionstatus)
 VALUES ( '$ibex', '18', '38', 1, 1, ' ', ' ', 'I', '$site', '', '$info{'Aspirin'}->{'alg_drug_id'}', '$info{'Aspirin'}->{'name'}', 'A', 'U' )",
    "INSERT INTO alg(ibex, class, cat, usrchg, usr, dateadd, datechg, status, site, drug, alg_drug_id, name, type, actionstatus)
 VALUES ( '$ibex',  '1',  '3', 1, 1, ' ', ' ', 'A', '$site', '', '$info{'Penicillin'}->{'alg_drug_id'}', '$info{'Penicillin'}->{'name'}', 'A', 'U' )"
);

my @alg_no_medrec_values = (
    "INSERT INTO alg(ibex, class, cat, usrchg, usr, dateadd, datechg, status, site, drug, alg_drug_id, name, type, actionstatus)
 VALUES ( '$ibex_no_medrec', '20', '41', 1, 1, ' ', ' ', 'A', '$site', '', '$info{'Ketoconazole'}->{'alg_drug_id'}', '$info{'Ketoconazole'}->{'name'}', 'A', 'U' )",
    "INSERT INTO alg(ibex, class, cat, usrchg, usr, dateadd, datechg, status, site, drug, alg_drug_id, name, type, actionstatus)
 VALUES ( '$ibex_no_medrec', '18', '38', 1, 1, ' ', ' ', 'I', '$site', '', '$info{'Aspirin'}->{'alg_drug_id'}', '$info{'Aspirin'}->{'name'}', 'A', 'U' )",
    "INSERT INTO alg(ibex, class, cat, usrchg, usr, dateadd, datechg, status, site, drug, alg_drug_id, name, type, actionstatus)
 VALUES ( '$ibex_no_medrec',  '1',  '3', 1, 1, ' ', ' ', 'A', '$site', '', '$info{'Penicillin'}->{'alg_drug_id'}', '$info{'Penicillin'}->{'name'}', 'A', 'U' )"
);

my $alg_hst_values = "INSERT INTO alg(ibex, class, cat, usrchg, usr, dateadd, datechg, status, site, drug, alg_drug_id, name, type, actionstatus)
                      VALUES ( '$ibex_hst', '18', '39', 1, 1, ' ', ' ', 'A', '$site', '', '$info{'Sulindac'}->{'alg_drug_id'}', '$info{'Sulindac'}->{'name'}', 'A', 'U' )";

my $alg_hst_no_medrec_values = "INSERT INTO alg(ibex, class, cat, usrchg, usr, dateadd, datechg, status, site, drug, alg_drug_id, name, type, actionstatus)
                                VALUES ( '$ibex_no_medrec_hst', '18', '39', 1, 1, ' ', ' ', 'A', '$site', '', '$info{'Sulindac'}->{'alg_drug_id'}', '$info{'Sulindac'}->{'name'}', 'A', 'U' )";

my @statusdt;
my $time = IBEX::Time::timestamp_no_seconds() - 10000000000;
push(@statusdt, $time);
foreach (0 .. 9) {
  $time = IBEX::Time::add_minutes(1, $time);
  push(@statusdt, $time);
}

my @hie_alg_values = (
  "INSERT INTO hie_alg(person, site, status, class, cat, drug, alg_drug_id, actionstatus, acctnum, statusdt, name)
                      VALUES ( '$person', '$site', 'A', '0', '0', '', 'd03359', 'U', '$acctnum', '$statusdt[0]', 'Cough & Cold' )",
  "INSERT INTO hie_alg(person, site, status, class, cat, drug, alg_drug_id, actionstatus, acctnum, statusdt, name)
                      VALUES ( '$person', '$site', 'B', '1', '3', '', 'd00116', 'U', '$acctnum', '$statusdt[1]', 'Penicillin G Potassium' )",
  "INSERT INTO hie_alg(person, site, status, class, cat, drug, alg_drug_id, actionstatus, acctnum, statusdt, name)
                      VALUES ( '$person', '$site', 'C', '0', '0', 'ft', '', 'U', '$acctnum', '$statusdt[2]', 'Latex' )",
  "INSERT INTO hie_alg(person, site, status, class, cat, drug, alg_drug_id, actionstatus, acctnum, statusdt, name)
                      VALUES ( '$person', '$site', 'D', '0', '0', '', 'd03359', 'U', '$acctnum', '$statusdt[3]', 'Cough & Cold' )",
  "INSERT INTO hie_alg(person, site, status, class, cat, drug, alg_drug_id, actionstatus, acctnum, statusdt, name)
                      VALUES ( '$person', '$site', 'I', '1', '3', '', 'd00116', 'U', '$acctnum', '$statusdt[4]', 'Penicillin G Potassium' )",
  "INSERT INTO hie_alg(person, site, status, class, cat, drug, alg_drug_id, actionstatus, acctnum, statusdt, name)
                      VALUES ( '$person', '$site', 'S', '0', '0', 'ft', '', 'U', '$acctnum', '$statusdt[5]', 'Latex' )",
  "INSERT INTO hie_alg(person, site, status, class, cat, drug, alg_drug_id, actionstatus, acctnum, statusdt, name)
                      VALUES ( '$person', '$site', 'A', '0', '0', '', 'd03680', 'U', '$acctnum', '$statusdt[6]', 'Alka-Seltzer Extra Strength' )",
  "INSERT INTO hie_alg(person, site, status, class, cat, drug, alg_drug_id, actionstatus, acctnum, statusdt, name)
                      VALUES ( '$person', '$site', 'N', '0', '0', '', 'd03359', 'U', '$acctnum', '$statusdt[7]', 'Cough & Cold' )",
  "INSERT INTO hie_alg(person, site, status, class, cat, drug, alg_drug_id, actionstatus, acctnum, statusdt, name)
                      VALUES ( '$person', '$site', 'N', '0', '0', 'ft', '', 'U', '$acctnum', '$statusdt[8]', 'Shellfish' )",
  "INSERT INTO hie_alg(person, site, status, class, cat, drug, alg_drug_id, actionstatus, acctnum, statusdt, name)
                      VALUES ( '$person', '$site', 'H', '0', '0', '', 'd03656', 'U', '$acctnum', '$statusdt[9]', 'Ethyl Chloride' )",
  "INSERT INTO hie_alg(person, site, status, class, cat, drug, alg_drug_id, actionstatus, acctnum, statusdt, name)
                      VALUES ( '$person', '$site', ' ', '0', '0', '', 'd00134', 'U', '$acctnum', '$statusdt[10]', 'Lopressor' )"
);

## clean up the data should any insert fail and exit test
foreach my $insert_alg (@alg_values, $alg_hst_values, @hie_alg_values, @alg_no_medrec_values, $alg_hst_no_medrec_values) {
  unless ($DB->execute($insert_alg)) {
    diag("Failed SQL: $insert_alg");
    exit;
  }
}

## test without optional options
my $obj = IBEX::AlgMed::Allergies->new();
ok(!$obj, 'is not a IBEX::AlgMed::Allergies object');
my $args = {'ibex' => $ibex_no_medrec, 'site' => $site, 'org' => $org, 'drs' => $drs};
my $obj_no_optional_no_medrec = test_object('IBEX::AlgMed::Allergies', $args);

$args->{'ibex'} = $ibex;
my $obj_no_optional = test_object('IBEX::AlgMed::Allergies', $args);

## test with optional options
$args->{'order_by_alg'} = 'name ASC';
my $obj_with_alg_option = test_object('IBEX::AlgMed::Allergies', $args);

delete $args->{'order_by_alg'};
$args->{'order_by_hie_alg'} = 'statusdt ASC';
my $obj_with_hie_option = test_object('IBEX::AlgMed::Allergies', $args);

# Test combinations of person ID and account number being present
foreach my $combo ({'person' => ''}, {'person' => $person, 'acctnum' => ''}, {'acctnum' => $acctnum}) {
  set_field('pat', "ibex='$ibex'", $combo);
  $obj_with_hie_option = test_object('IBEX::AlgMed::Allergies', $args);
}

$args->{'order_by_alg'} = 'name ASC';
my $obj_with_optional = test_object('IBEX::AlgMed::Allergies', $args);

# Create some variables with which to test the IBEX::AlgMed::Allergies objects' methods
# Note: give these some reasonable values.  Then try unreasonable values :)
my $arrange         = 'A';
my $hie_alg_arrange = 'A';

$obj_no_optional_no_medrec->get_patient_allergies($arrange);
like($obj_no_optional_no_medrec->get_last_error()->{'error'}, qr/Invalid arguments:/, 'can\'t call $obj->get_patient_allergies() with a non array ref');

$obj_no_optional_no_medrec->get_patient_hie_allergies($hie_alg_arrange);
like($obj_no_optional_no_medrec->get_last_error()->{'error'}, qr/Invalid arguments:/, 'can\'t call $obj->get_patient_hie_allergies() with a non array ref');

$arrange = [ ['A'], ['I'] ];
$hie_alg_arrange = [ [ 'A', 'N' ], ['B'], ['C'], ['D'], ['H'], ['I'], ['S'] ];

# And now to test the methods/subroutines.
my @return = @{ $obj_no_optional->get_patient_allergies($arrange) };
ok(@return, 'can call $obj_no_optional->get_patient_allergies() with params');
small_hie_check(\@return);

@return = @{ $obj_no_optional->get_patient_allergies() };
ok(@return, 'can call $obj_no_optional->get_patient_allergies() w/o params');
is(scalar @return, 3, 'there are 3 allergies');

@return = @{ $obj_no_optional->get_patient_hie_allergies($hie_alg_arrange) };
ok(@return, 'can call $obj_no_optional->get_patient_hie_allergies() with params');
full_hie_check(\@return);

@return = @{ $obj_no_optional->get_patient_hie_allergies() };
ok(@return, 'can call $obj_no_optional->get_patient_hie_allergies() w/o params');
is(scalar @return, 11, 'there are 11 hie allergies');

@return = @{ $obj_with_alg_option->get_patient_allergies($arrange) };
ok(@return, 'can call $obj_with_alg_option->get_patient_allergies() with params');
small_hie_check(\@return);

@return = @{ $obj_with_alg_option->get_patient_allergies() };
ok(@return, 'can call $obj_with_alg_option->get_patient_allergies() w/o params');
is(scalar @return, 3, 'there are 3 allergies');

@return = @{ $obj_with_alg_option->get_patient_hie_allergies($hie_alg_arrange) };
ok(@return, 'can call $obj_with_alg_option->get_patient_hie_allergies() with params');
full_hie_check(\@return);

@return = @{ $obj_with_alg_option->get_patient_hie_allergies() };
ok(@return, 'can call $obj_with_alg_option->get_patient_hie_allergies() w/o params');
is(scalar @return, 11, 'there are 11 hie allergies');

@return = @{ $obj_with_hie_option->get_patient_allergies($arrange) };
ok(@return, 'can call $obj_with_hie_option->get_patient_allergies() with params');
small_hie_check(\@return);

@return = @{ $obj_with_hie_option->get_patient_allergies() };
ok(@return, 'can call $obj_with_hie_option->get_patient_allergies() w/o params');
is(scalar @return, 3, 'there are 3 allergies');

@return = @{ $obj_with_hie_option->get_patient_hie_allergies($hie_alg_arrange) };
ok(@return, 'can call $obj_with_hie_option->get_patient_hie_allergies()');
full_hie_check(\@return);

@return = @{ $obj_with_hie_option->get_patient_hie_allergies() };
ok($obj_with_hie_option->get_patient_hie_allergies(), 'can call $obj_with_hie_option->get_patient_hie_allergies() w/o params');
is(scalar @return, 11, 'there are 11 hie allergies');

@return = @{ $obj_with_optional->get_patient_allergies($arrange) };
ok(@return, 'can call $obj_with_optional->get_patient_allergies() with params');
small_hie_check(\@return);

@return = @{ $obj_with_optional->get_patient_allergies() };
ok(@return, 'can call $obj_with_optional->get_patient_allergies() w/o params');
is(scalar @return, 3, 'there are 3 allergies');

@return = @{ $obj_with_optional->get_patient_hie_allergies($hie_alg_arrange) };
ok(@return, 'can call $obj_with_optional->get_patient_hie_allergies() with params');
full_hie_check(\@return);

@return = @{ $obj_with_optional->get_patient_hie_allergies() };
ok(@return, 'can call $obj_with_optional->get_patient_hie_allergies() w/o params');
is(scalar @return, 11, 'there are 11 hie allergies');

# Test medrec_update_allergies
my $IBEX = '21000101010105';
my $EMR = IBEX::EMR->new($site, $IBEX);
our $chart_file = $EMR->{'emr_file'};
open my $c, '<', $chart_file;
our @chart_lines = <$c>;
close $c;

my $old_medrec = $medrec . 'zzz';
$DB->execute("DELETE FROM alg WHERE ibex=?", $IBEX);
$DB->execute("DELETE FROM pat WHERE site=? AND medrec=?", $site, $medrec);
my $root = get_root();
my $tri_dir = $root . 'link\\tri\\';
my @queue_files = ('1s_', '1t_');
foreach(@queue_files) {
  my $path = $tri_dir . $_ . $IBEX;
  unlink $path;
}

my $args = {
  'user'      => 0,
  'ibex'      => $IBEX,
  'oldmedrec' => $old_medrec,
  'db'        => $DB,
};

my $opts = $DB->select_row("SELECT opts FROM org WHERE site=?", $site)->{'opts'} || TestMethods::DEFAULT_ORG_OPTS();
substr($opts, IBEX::OrgOptions::PC_CONFIRMED_HX_ALG(), 1, 'N');
substr($opts, IBEX::OrgOptions::ADT_CONFIRMED_HX_ALG(), 1, 'N');
set_field('org', "site=$site", 'opts' => $opts);

$pat = get_test_patient({'ibex' => $IBEX, 'site' => $site, 'medrec' => $medrec});
my $current_count = allergy_count($IBEX);
IBEX::AlgMed::Allergies::medrec_update_allergies($args);
is($current_count, allergy_count($IBEX), "Allergies unchanged without medrec and site");

$args->{'medrec'} = $medrec;
my $current_count = allergy_count($IBEX);
IBEX::AlgMed::Allergies::medrec_update_allergies($args);
is($current_count, allergy_count($IBEX), "Allergies unchanged without site");

substr($opts, IBEX::OrgOptions::ADT_CONFIRMED_HX_ALG(), 1, 'Y');
set_field('org', "site=$site", 'opts', $opts);
delete $args->{'medrec'};
$args->{'site'} = $site;
my $current_count = allergy_count($IBEX);
IBEX::AlgMed::Allergies::medrec_update_allergies($args);
is($current_count, allergy_count($IBEX), "Allergies unchanged without medrec");

substr($opts, IBEX::OrgOptions::ACCEPT_CODED_ALLERGIES(), 1, 'Y');
substr($opts, IBEX::OrgOptions::ADT_CONFIRMED_HX_ALG(), 1, 'N');
set_field('org', "site=$site", {'gottriadt' => 'Y', 'opts' => $opts});
$args->{'ibex'} = $IBEX;
$args->{'medrec'} = $medrec;
IBEX::AlgMed::Allergies::medrec_update_allergies($args);
cmp_ok(allergy_count($IBEX), '>', $current_count, "Patient now has previous visit allergies");

my @current_allergies;
while (my $res = $DB->select_rows("SELECT * FROM alg WHERE ibex=?", $IBEX)) {
  push(@current_allergies, $res);
}
my @previous_allergies;
while (my $res = $DB->select_rows("SELECT * FROM alg WHERE ibex=?", $ibex_hst)) {
  push(@previous_allergies, $res);
}
foreach my $ca (@current_allergies) {
  my ($alg) = (grep { $ca->{'previous_visit_num'} == $_->{'num'} } @previous_allergies);
  ok($alg, "Found current allergy linked to previous");
  unless(is($alg->{'alg_drug_id'}, $ca->{'alg_drug_id'}, 'Previous and current visit have the same drug')) {
    diag("Drug on previous visit:");
    diag(Dumper($alg));
    diag("Drug on current visit:");
    diag(Dumper($ca));
  }
}

# Repeat above test but not accepting coded allergies. Make sure we get the same result
# when a user is logged in.
%IBEX::AlgMed::org_cache = ();
delete $args->{'converted'};
substr($opts, IBEX::OrgOptions::ACCEPT_CODED_ALG(), 1, 'N');
set_field('org', "site=$site", {'gottriadt' => 'Y', 'opts' => $opts});
$DB->execute("DELETE FROM alg WHERE ibex=?", $IBEX);
IBEX::AlgMed::Allergies::medrec_update_allergies($args);
is(allergy_count($IBEX), @current_allergies, "Patient now has previous visit allergies");
my @current_allergies;
while (my $res = $DB->select_rows("SELECT * FROM alg WHERE ibex=?", $IBEX)) {
  push(@current_allergies, $res);
}
my @previous_allergies;
while (my $res = $DB->select_rows("SELECT * FROM alg WHERE ibex=?", $ibex_hst)) {
  push(@previous_allergies, $res);
}
foreach my $ca (@current_allergies) {
  my ($alg) = (grep { $ca->{'previous_visit_num'} == $_->{'num'} } @previous_allergies);
  ok($alg, "Found current allergy linked to previous");
  unless(is($alg->{'alg_drug_id'}, $ca->{'alg_drug_id'}, 'Previous and current visit have the same drug')) {
    diag("Drug on previous visit:");
    diag(Dumper($alg));
    diag("Drug on current visit:");
    diag(Dumper($ca));
  }
}

# Now repeat one more time, but this time as an interface when not accepting
# coded allergies. Make sure all of the entries are FT.
$IBEX::AUTH::USER = undef;
delete $args->{'converted'};
$DB->execute("DELETE FROM alg WHERE ibex=?", $IBEX);
IBEX::AlgMed::Allergies::medrec_update_allergies($args);
is(allergy_count($IBEX), @current_allergies, "Patient now has previous visit allergies");
my @current_allergies;
while (my $res = $DB->select_rows("SELECT * FROM alg WHERE ibex=?", $IBEX)) {
  push(@current_allergies, $res);
}
my @previous_allergies;
while (my $res = $DB->select_rows("SELECT * FROM alg WHERE ibex=?", $ibex_hst)) {
  push(@previous_allergies, $res);
}
foreach my $ca (@current_allergies) {
  my ($alg) = (grep { $ca->{'previous_visit_num'} == $_->{'num'} } @previous_allergies);
  ok($alg, "Found current allergy linked to previous");
  is($ca->{'alg_drug_id'}, $alg->{'alg_drug_id'}, 'Current visit alg_drug_id matches Previous Visit');
}

foreach(@queue_files) {
  my $path = $tri_dir . $_ . $IBEX;
  ok(!-e $path, 'Queue file not created by unconfirmed allergy copy');
}

$DB->execute("DELETE from alg WHERE ibex=?", $IBEX);
set_field('pat', "ibex='$ibex'", 'medrec', $medrec);
substr($opts, IBEX::OrgOptions::PC_CONFIRMED_HX_ALG(), 1, 'Y');
set_field('org', "site=$site", 'opts', $opts);
IBEX::AlgMed::Allergies::medrec_update_allergies($args);

my @current_allergies;
while (my $res = $DB->select_rows("SELECT * FROM alg WHERE ibex=?", $IBEX)) {
  push(@current_allergies, $res);
}

foreach my $ca (@current_allergies) {
  is($ca->{'actionstatus'}, IBEX::AlgMed::CONFIRMED(), 'Allergy entered as confirmed by system');
  is($ca->{'previous_visit_num'}, undef, 'Previous visit num not set for confirmed allergy');
}
like(last_chart_line($chart_file), qr/by Interface/, 'Interface addition message w/o user logged in');

# Make sure the queue files are created with the correct content
my $simple = XML::Simple->new();
foreach(@queue_files) {
  my $path = $tri_dir . $_ . $IBEX;
  next unless ok(-e $path, "Found queue file '$path'");
  open my $f, '<', $path;
  my @lines = grep { /\S/ } <$f>;
  close $f;
  is(@lines, scalar @current_allergies, "Found expected number of lines in queue file");
  my $trigger_type = $_;
  foreach(@lines) {
    chomp;
    my ($num) = (/^(\d+)/);
    my $res = $DB->select_rows('SELECT * FROM alg WHERE num=?', $num);
    my @expected = ( $num );
    my @fields = split(/\|/, $_);
    if ($trigger_type eq '1s_' ) {
      @expected = @{$res}{'num','type','actionstatus','usr','dateadd'};
      $fields[4] = substr($fields[4], 0, 12);
      lives_ok { my $xml= $simple->XMLin(pop @fields, KeepRoot => 1) } 'Verify line contains valid XML';
    }
    is_deeply( \@expected, \@fields, "Line written to queue file uses expected format" );
  }
  unlink $path;
}

$IBEX::AUTH::USER = 1;
$args->{'medrec'} = '';
$obj_with_alg_option->medrec_update_allergies(%{$args});
is(allergy_count($IBEX), 0, "Auto-confirmed allergies removed on medrec change");
like(last_chart_line($chart_file), qr/Removed.+by System/i, 'System removal message with user logged in');

$IBEX::AUTH::USER = undef;
$args->{'medrec'} = $medrec;
$args->{'ibex'} = $IBEX;
IBEX::AlgMed::Allergies::medrec_update_allergies($args);
ok(allergy_count($IBEX), "Allergies re-added to patient");

$args->{'medrec'} = 'not_real';
IBEX::AlgMed::Allergies::medrec_update_allergies($args);
ok(!allergy_count($IBEX), "Allergies removed from patient");

$DB->execute($alg_hst_values);
$args->{'medrec'} = $medrec;
IBEX::AlgMed::Allergies::medrec_update_allergies($args);
ok(allergy_count($IBEX), "Allergies re-added to patient");

$DB->execute("UPDATE alg SET actionstatus=?, usr=? WHERE ibex=?", IBEX::AlgMed::CONFIRMED(), 1, $IBEX);
IBEX::AlgMed::Allergies::medrec_update_allergies($args);

$args->{'medrec'} = $medrec;
$args->{'ibex'} = $ibex_hst;
IBEX::AlgMed::Allergies::medrec_update_allergies($args);
ok(!allergy_count($ibex_hst), "Allergies are gone from archive patient");

$DB->execute("UPDATE alg SET actionstatus=?, usr=?, usrchg=?, datechg='' WHERE ibex=?", IBEX::AlgMed::CONFIRMED(), 0, 0, $ibex_hst);
$args->{'medrec'} = 'not_real';
IBEX::AlgMed::Allergies::medrec_update_allergies($args);
ok(!allergy_count($ibex_hst), "Allergies are gone from archive patient");

$args->{'medrec'} = $medrec;
my $current_count = allergy_count($IBEX);
my $remove_count = $DB->select_row("SELECT count(*) AS cnt FROM alg WHERE ibex=? AND type=? AND usr=? AND usrchg=? AND actionstatus=?", $IBEX, IBEX::AlgMed::ALLERGIES(), 0, 0, IBEX::AlgMed::CONFIRMED())->{'cnt'};
$args->{'ibex'} = $IBEX;
$DB->execute($delete_hst, $ibex_hst, $site);
IBEX::AlgMed::Allergies::medrec_update_allergies($args);
is(allergy_count($IBEX), ($current_count - $remove_count), "Correct allergies removed when medrec was changed");

$args->{'ibex'} = '';
ok(IBEX::AlgMed::Allergies::medrec_update_allergies($args), "ibex number not provided, nothing happens");

## clean up for next test
sub cleanup {
  $DB->execute($delete_pat,     $ibex_no_medrec,     $site);
  $DB->execute($delete_pat,     $ibex,               $site);
  $DB->execute($delete_pat,     $IBEX,               $site);
  $DB->execute($delete_hst,     $ibex_no_medrec_hst, $site);
  $DB->execute($delete_hst,     $ibex_hst,           $site);
  $DB->execute($delete_alg,     $ibex,               $site);
  $DB->execute($delete_alg,     $ibex_hst,           $site);
  $DB->execute($delete_alg,     $IBEX,               $site);
  $DB->execute($delete_alg,     $ibex_no_medrec,     $site);
  $DB->execute($delete_alg,     $ibex_no_medrec_hst, $site);
  $DB->execute($delete_hie_alg, $person,             $site);
  $DB->execute("DELETE FROM alg_audit WHERE ibex IN(?,?,?,?,?)", $ibex_no_medrec, $ibex, $IBEX, $ibex_no_medrec_hst, $ibex_hst);
  $DB->close();

  if ($chart_file && @chart_lines) {
    open my $c, '>', $chart_file;
    print $c @chart_lines;
    close $c;
  }
}

sub allergy_count {
  my $ibex = shift;

  my $res = $DB->select_row("SELECT count(*) AS cnt FROM alg WHERE ibex=? AND type=? AND status=?", $ibex, IBEX::AlgMed::ALLERGIES(), IBEX::AlgMed::ACTIVE());

  return $res->{'cnt'} || 0;
}

sub full_hie_check {
  my @return = @{$_[0]};
  
  my $l = (caller())[2];
  is(scalar @{ $return[0] }, 4, "$l: There are 4 active/new hie allergies");
  is(scalar @{ $return[1] }, 1, "$l: There is 1 aborted hie allergy");
  is(scalar @{ $return[2] }, 1, "$l: There is 1 cancelled hie allergy");
  is(scalar @{ $return[3] }, 1, "$l: There is 1 completed hie allergy");
  is(scalar @{ $return[4] }, 1, "$l: There is 1 held hie allergy");
  is(scalar @{ $return[5] }, 1, "$l: There is 1 inactive hie allergy");
  is(scalar @{ $return[6] }, 1, "$l: There is 1 suspended hie allergy");
  is(scalar @{ $return[7] }, 1, "$l: There is 1 unknown hie allergy");
  
  return;
}

sub last_chart_line {
  my $chart_file = shift;

  open my $c, '<', $chart_file;
  my @lines = grep { /\S/ } <$c>;
  close $c;

  return $lines[-1];
}

sub small_hie_check {
  my @return = @{$_[0]};
  
  my $l = (caller())[2];
  is(scalar @{ $return[0] }, 2, "$l: There are 2 active allergy");
  is(scalar @{ $return[1] }, 1, "$l: There is 1 inactive allergy");
  
  return;
}