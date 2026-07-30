# tests the IBEX::Drug package.
# performs all it's work on the test site 255

END{ cleanup(); }
$SIG{INT} = sub { exit; };
$SIG{BREAK} = sub { exit; };
$SIG{TERM} = sub { exit; };

use strict;
use Test::More 'no_plan';
use TestMethods;

use_ok('IBEX::Drug');
use_ok('IBEX::DB');
use_ok('IBEX::EMR');
require_ok('lib34.ibx');

my $DB = IBEX::DB->create();
ok($DB, 'got database');

our $SITE = 255;
my $IBEX     = '21000101010105';
my $IBEX_HST = '20990101010105';
my $DATE = substr($IBEX, 0, 12);
my $MEDREC = '75937508';
my %inserts;

my $alg = {
  'ibex'         => $IBEX,
  'type'         => 'A',
  'actionstatus' => 'U',
};

my $drug_1 = {
  'class' => 18,
  'cat'   => 38,
  'drug'  => 'd00170',
  'name'  => 'Aspirin',
};
@{$alg}{keys %{$drug_1}} = values %{$drug_1};

my $drug_2 = {
  'class' => 160,
  'cat'   => 220,
  'drug'  => 'd04299',
  'name'  => 'Viagra',
};

my $confirmed_cm = {};

# Create the test patient if one does not exist
my %PAT = %{get_test_patient({
  'site'   => $SITE,
  'ibex'   => $IBEX,
  'medrec' => $MEDREC,
  'lname'  => 'Test',
  'fname'  => 'Alg_med',
})->get_all_fields()};
push(@{$inserts{'pat'}}, \%PAT);

# Create a 'Known Allergy'
add_alg($alg);

# Create an unconfirmed 'Current Medication'. We should never see this in a list.
@{$alg}{keys %{$drug_2}} = values %{$drug_2};
$alg->{'type'} = 'M';
add_alg($alg);

# Create a confirmed 'Current Medication';
$alg->{'name'} = 'Viagra - Confirmed';
$alg->{'actionstatus'} = 'C';
my %cur = %{$alg};
$confirmed_cm = \%cur;
add_alg($alg);

# Create a 'Prescription'(this one will generate a Drug Interaction )
my $rx = {
  'ibex'       => $IBEX,
  'service'    => 3625,
  'type'       => 'P',
  'name'       => 'Coumadin : Powder For Injection : 5 mg : Intravenous',
  'resident'   => 0,
  'doctor'     => 0,
  'nurse'      => 0,
  'trxdate'    => $DATE,
  'thrudate'   => '',
  'bed'        => '',
  'mins'       => 0,
  'usr'        => 15,
  'site'       => $SITE,
  'trxday'     => 0,
  'qty'        => 1,
  'tid'        => '1X7',
  'alienkey'   => '00059032435d00022',
  'dispense'   => 5,
  'status'     => 'A',
  'usrchg'     => 0,
  'datechg'    => '',
  'amt'        => '.00',
  'face'       => 'P',
  'svctype'    => 262,
  'losecs'     => int(rand(10000)),
  'riskred'    => '',
  'riskgreen'  => '',
  'apc'        => 1,
  'lvlpts'     => 0,
  'dept'       => 'ED',
  'ward'       => 'TREAT',
  'cr'         => 'N',
  'cpt'        => '',
  'lmrp'       => 'N',
  'extender'   => 0,
  'drextender' => 0,
  'losecslink' => 0,
  'rvu'        => '.00',
};
push(@{$inserts{'trx'}}, $rx);
table_insert('trx', $rx);

my %HST = %{get_test_patient({
  'site'   => $SITE,
  'ibex'   => $IBEX_HST,
  'medrec' => $MEDREC,
  'lname'  => 'Test',
  'fname'  => 'Alg_med',
}, 1)->get_all_fields()};
push(@{$inserts{'hst'}}, \%HST);

# Create a 'Known Allergy'
$alg->{'actionstatus'} = 'U';
$alg->{'ibex'} = $IBEX_HST;
@{$alg}{keys %{$drug_1}} = values %{$drug_1};
$alg->{'type'} = 'A';
add_alg($alg);

# Create a 'Current Medication'
@{$alg}{keys %{$drug_2}} = values %{$drug_2};
$alg->{'type'} = 'M';
add_alg($alg);

foreach (qw(medunitcs medroutecs tidcs)) {
  set_field('org', "site=$SITE", $_, $SITE);
}

$DB->execute("DELETE FROM idx WHERE type IN('BE','AC','S','RS') AND site=?", $SITE);
foreach('BE', 'AC', 'S', 'RS') {
  my $idx = {
    'type'   => $_,
    'site'   => $SITE,
    'id'     => $_,
    'status' => 'A',
    'name'   => "Name-$_",
    'misc'   => "Misc-$_",
    'misc2'  => '',
    'misc3'  => '',
  };
  push(@{$inserts{'idx'}}, $idx);
  table_insert('idx', $idx);
}

my $EMR = IBEX::EMR::new($SITE, $IBEX_HST);
our $hst_chart_file = $EMR->{'emr_file'};
open my $c, '<', $hst_chart_file;
our @hst_chart_lines = <$c>;
close $c;

my $drug_db_type = drug_db_info();

my $info = IBEX::Drug::patient_drug_string($IBEX, $MEDREC, 'A', $SITE);
is($info, $drug_1->{'name'}, 'patient_drug_string (allergies) w/ medrec');

$info = IBEX::Drug::patient_drug_string($IBEX, undef, 'A', $SITE);
is($info, $drug_1->{'name'}, 'patient_drug_string (allergies) w/o medrec');

$info = IBEX::Drug::patient_drug_string($IBEX, $MEDREC, 'M', $SITE);
is($info, $confirmed_cm->{'name'}, 'patient_drug_string (meds) w/ medrec');

$info = IBEX::Drug::patient_drug_string($IBEX, undef, 'M', $SITE);
is($info, $confirmed_cm->{'name'}, 'patient_drug_string (meds) w/o medrec');

$DB->execute("UPDATE alg SET multi='Y' WHERE ibex='$IBEX' AND type='A'");
%IBEX::Drug::alg_cache = ();
my $info = IBEX::Drug::patient_drug_string($IBEX, undef, 'A', $SITE);
my @info = IBEX::Drug::patient_drug_string($IBEX, undef, 'A', $SITE);
ok(scalar(@info) == 0, 'patient_drug_string array is empty');
is($info, '', 'patient_drug_string (allergies) w/ medrec');

$DB->execute("UPDATE alg SET multi='' WHERE ibex='$IBEX' AND type='A'");

my($drugs, $algcat, $algclass ) = IBEX::Drug::patient_drug_ids($IBEX, $MEDREC, 'A', $SITE);
is(join(',', keys %{$drugs}),      $drug_1->{'drug'},  'patient_drug_ids (allergies/drugs)');
is(join(',', values %{$drugs}),    $drug_1->{'name'},  'patient_drug_ids (allergies/drug names)');
is(join(',', keys %{$algcat}),     $drug_1->{'cat'},   'patient_drug_ids (allergies/algcat)');
is(join(',', values %{$algcat}),   $drug_1->{'name'},  'patient_drug_ids (allergies/algcat names)');
is(join(',', keys %{$algclass}),   $drug_1->{'class'}, 'patient_drug_ids (allergies/algclass)');
is(join(',', values %{$algclass}), $drug_1->{'name'},  'patient_drug_ids (allergies/algclass names)');

( $drugs, $algcat, $algclass ) = IBEX::Drug::patient_drug_ids($IBEX, $MEDREC, undef, $SITE, $DB);
is(join(',', keys %{$drugs}),      $drug_1->{'drug'},  'patient_drug_ids (allergies/drugs)');
is(join(',', values %{$drugs}),    $drug_1->{'name'},  'patient_drug_ids (allergies/drug names)');
is(join(',', keys %{$algcat}),     $drug_1->{'cat'},   'patient_drug_ids (allergies/algcat)');
is(join(',', values %{$algcat}),   $drug_1->{'name'},  'patient_drug_ids (allergies/algcat names)');
is(join(',', keys %{$algclass}),   $drug_1->{'class'}, 'patient_drug_ids (allergies/algclass)');
is(join(',', values %{$algclass}), $drug_1->{'name'},  'patient_drug_ids (allergies/algclass names)');

( $drugs, $algcat, $algclass ) = IBEX::Drug::patient_drug_ids($IBEX, $MEDREC, 'M', $SITE);
is(join(',', keys %{$drugs}),      $drug_2->{'drug'},       'patient_drug_ids (meds/drugs)');
is(join(',', values %{$drugs}),    $confirmed_cm->{'name'}, 'patient_drug_ids (meds/drug names)');
is(join(',', keys %{$algcat}),     '',                      'patient_drug_ids (meds/algcat)');
is(join(',', values %{$algcat}),   '',                      'patient_drug_ids (meds/algcat names)');
is(join(',', keys %{$algclass}),   '',                      'patient_drug_ids (meds/algclass)');
is(join(',', values %{$algclass}), '',                      'patient_drug_ids (meds/algclass names)');

# Check no site failover
$IBEX::AUTH::USER_SITE = $SITE;
$SITE = undef;
( $drugs, $algcat, $algclass ) = IBEX::Drug::patient_drug_ids($IBEX, $MEDREC, 'M');
is(join(',', keys %{$drugs}),      $drug_2->{'drug'},       'patient_drug_ids (meds/drugs)');
is(join(',', values %{$drugs}),    $confirmed_cm->{'name'}, 'patient_drug_ids (meds/drug names)');
is(join(',', keys %{$algcat}),     '',                      'patient_drug_ids (meds/algcat)');
is(join(',', values %{$algcat}),   '',                      'patient_drug_ids (meds/algcat names)');
is(join(',', keys %{$algclass}),   '',                      'patient_drug_ids (meds/algclass)');
is(join(',', values %{$algclass}), '',                      'patient_drug_ids (meds/algclass names)');

$SITE = $IBEX::AUTH::USER_SITE;
$IBEX::AUTH::USER_SITE = undef;
( $drugs, $algcat, $algclass ) = IBEX::Drug::patient_drug_ids($IBEX, $MEDREC, 'M');
is(join(',', keys %{$drugs}),      $drug_2->{'drug'},       'patient_drug_ids (meds/drugs)');
is(join(',', values %{$drugs}),    $confirmed_cm->{'name'}, 'patient_drug_ids (meds/drug names)');
is(join(',', keys %{$algcat}),     '',                      'patient_drug_ids (meds/algcat)');
is(join(',', values %{$algcat}),   '',                      'patient_drug_ids (meds/algcat names)');
is(join(',', keys %{$algclass}),   '',                      'patient_drug_ids (meds/algclass)');
is(join(',', values %{$algclass}), '',                      'patient_drug_ids (meds/algclass names)');

my $info = IBEX::Drug::patient_freetext_entries($IBEX, $MEDREC, 'M', $SITE);
is($info, '', "$IBEX has no freetext entries");

$DB->execute("UPDATE alg SET drug='ft' WHERE ibex='$IBEX' AND type='M'");
%IBEX::Drug::alg_cache = ();
my $info = IBEX::Drug::patient_freetext_entries($IBEX, $MEDREC, 'M', $SITE);
my @info = IBEX::Drug::patient_freetext_entries($IBEX, $MEDREC, 'M', $SITE);
my $match_name = ucfirst(lc($confirmed_cm->{'name'}));
is($info, $match_name, "Got correct freetext entry for $IBEX");
ok(scalar(@info) == 1, 'Freetext entries array is correct size');
is($info[0], $match_name, "Got correct freetext entry for $IBEX from array");

$DB->execute("UPDATE alg SET drug='ftm' WHERE ibex='$IBEX_HST' AND type='A'");
my $info = IBEX::Drug::patient_freetext_entries($IBEX_HST, '', 'A', $SITE);
is($info, $drug_1->{'name'}, "Got correct freetext entry for $IBEX_HST");

$SITE = undef;
$IBEX::AUTH::USER_SITE = undef;
( $drugs, $algcat, $algclass ) = IBEX::Drug::patient_drug_ids($IBEX, $MEDREC, 'M');
is(join(',', keys %{$drugs}),      '', 'patient_drug_ids (meds/drugs)');
is(join(',', values %{$drugs}),    '', 'patient_drug_ids (meds/drug names)');
is(join(',', keys %{$algcat}),     '', 'patient_drug_ids (meds/algcat)');
is(join(',', values %{$algcat}),   '', 'patient_drug_ids (meds/algcat names)');
is(join(',', keys %{$algclass}),   '', 'patient_drug_ids (meds/algclass)');
is(join(',', values %{$algclass}), '', 'patient_drug_ids (meds/algclass names)');

sub add_alg {
  my $info = shift;
  
  my %default = (
    'usrchg'   => 0,
    'usr'      => 0,
    'dateadd'  => $DATE,
    'datechg'  => '',
    'status'   => 'A',
    'site'     => $SITE,
    'cmt'      => '',
    'multi'    => '',
    'unit'     => '',
    'route'    => '',
    'sched'    => '',
    'dose'     => '',
    'taken'    => '',
    'recstat'  => '',
    'recnotes' => '',
  );
  
  foreach my $def_col (keys %default) {
    $info->{$def_col} = $default{$def_col} unless exists $info->{$def_col};
  }
  push(@{$inserts{'alg'}}, $info);
  
  return table_insert('alg', $info);
}


sub cleanup {
  if ($DB) {
    foreach my $tbl (keys %inserts) {
      foreach my $entry(@{$inserts{$tbl}}) {
        if ($tbl eq 'idx') {
          $DB->execute("DELETE FROM $tbl WHERE type=? AND site=? AND id=?", @{$entry}{'type','site','id'});
        } else {
          $DB->execute("DELETE FROM $tbl WHERE ibex=? AND site=?", @{$entry}{'ibex','site'});
        }
      }
    }
    $DB->execute("DELETE FROM hst WHERE ibex='$IBEX_HST'");
    $DB->execute("DELETE FROM pat WHERE ibex='$IBEX'");
    $DB->execute("DELETE FROM alg WHERE ibex IN('$IBEX_HST', '$IBEX')");
  }
  
  if ($hst_chart_file && @hst_chart_lines) {
    open my $c, '>', $hst_chart_file;
    print $c @hst_chart_lines;
    close $c;
  }
}
