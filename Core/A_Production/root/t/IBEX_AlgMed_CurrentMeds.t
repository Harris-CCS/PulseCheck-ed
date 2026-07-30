# Automated tests for IBEX::AlgMed::CurrentMeds
#
# R. Rarey, 02/23/2010

use strict;
use Test::More 'no_plan';
use Test::Exception;
use TestMethods;
use Data::Dumper;

use_ok('IBEX::AlgMed');
use_ok('IBEX::AlgMed::CurrentMeds');
use_ok('IBEX::DB');
use_ok('IBEX::DrugDB');
use_ok('IBEX::EMR');
use_ok('IBEX::Org');
use_ok('IBEX::OrgOptions');
use_ok('IBEX::Time');
use Time::HiRes qw(tv_interval gettimeofday);

require_ok('lib34.ibx');

END{ cleanup(); }

$SIG{INT} = sub { exit; };
$SIG{BREAK} = sub { exit; };
$SIG{TERM} = sub { exit; };

my $DB = IBEX::DB->create();
my $SITE = 255;
my $USER = 1;

my $IBEX = '19820301110500';
my $MEDREC = 'IAC_Test2010';
my $PERSON = 'Test_IAC2010';
my $ACCTNUM = '201024';

my @required_fields = @{IBEX::AlgMed::REQUIRED_ARGUMENTS()};

my $ORG = $DB->select_row("SELECT * FROM org WHERE site=?", $SITE);
my $ROOT = $ORG->{'root'};
my $OPTS = $ORG->{'opts'};
substr($OPTS,54,1) = 'M';
set_field('org',
  "site=$SITE",
  {
    'opts' => $OPTS,
  }
);

my $DRS = $DB->select_row("SELECT * FROM drs WHERE site=? AND status=? AND ordonly<>?", $SITE, 'A', 'Y');

my $drugdb = IBEX::DrugDB->new ( $SITE );
my $database_name = $drugdb->database_name();
diag ( 'database name - ' . $database_name );
my $brand_key = $database_name eq 'vantagerx'  ? 'brand_description' : 'brand_name';
my $db_name   = $database_name eq 'vantagerx'  ? 'vantagerx..ndc_denorm' : "ibex..{$database_name}_brand_name";

# Set up some previous visit patients
my (%previous_visits, %chart_files);
my @chart_lines = (
  [
    {
      'sys_time' => IBEX::Time::timestamp(),
      'user'     => $USER,
      'nct'      => IBEX::EMR::NCT_PAST_MEDICAL_HISTORY(),
      'section'  => IBEX::EMR::SECT_PMH(),
      'part'     => 'MEDICATION',
      'data'     => '^C=A Medication',
    },
  ],
  [
    {
      'sys_time' => IBEX::Time::timestamp(),
      'user'     => $USER,
      'nct'      => IBEX::EMR::NCT_PAST_MEDICAL_HISTORY(),
      'section'  => IBEX::EMR::SECT_PMH(),
      'part'     => 'MEDICATION',
      'data'     => '^C=The first med',
    },
  ],
  [
    {
      'sys_time' => IBEX::Time::timestamp(),
      'user'     => $USER,
      'nct'      => IBEX::EMR::NCT_PAST_MEDICAL_HISTORY(),
      'section'  => IBEX::EMR::SECT_PMH(),
      'part'     => 'MEDICATION',
      'data'     => '^C=A Medication',
    },
    {
      'sys_time' => IBEX::Time::timestamp(),
      'user'     => $USER,
      'nct'      => IBEX::EMR::NCT_PHYSICAL_EXAM(),
      'section'  => IBEX::EMR::SECT_PMH(),
      'part'     => 'MEDICATION',
      'data'     => '^C=Another Medication',
    },
    {
      'sys_time' => IBEX::Time::timestamp(),
      'user'     => $USER,
      'nct'      => IBEX::EMR::NCT_PAST_MEDICAL_HISTORY(),
      'section'  => IBEX::EMR::SECT_PMH(),
      'part'     => 'MEDICATION',
      'data'     => '^C=A third medication',
    },
  ],
  [
    {
      'sys_time' => IBEX::Time::timestamp(),
      'user'     => $USER,
      'nct'      => IBEX::EMR::NCT_PAST_MEDICAL_HISTORY(),
      'section'  => IBEX::EMR::SECT_PMH(),
      'part'     => 'MEDICATION',
      'data'     => '^C=A Medication',
    },
    {
      'sys_time' => IBEX::Time::timestamp(),
      'user'     => $USER,
      'nct'      => IBEX::EMR::NCT_PHYSICAL_EXAM(),
      'section'  => IBEX::EMR::SECT_PMH(),
      'part'     => 'MEDICATION',
      'data'     => '^C=Another Medication',
    },
    {
      'sys_time' => IBEX::Time::timestamp(),
      'user'     => $USER,
      'nct'      => IBEX::EMR::NCT_PAST_MEDICAL_HISTORY(),
      'section'  => IBEX::EMR::SECT_PMH(),
      'part'     => 'ALLERGIES',
      'data'     => '^C=An allergy',
    },
    {
      'sys_time' => IBEX::Time::timestamp(),
      'user'     => -1,
      'data'     => '2',
    },
  ],
);

my %hst_columns = (
  'ibex' => '',                   'medrec' => $MEDREC,
  'unit' => '1',                  'age' => '10',
  'ageunits' => 'Y',              'gender' => 'M',
  'admitcode' => '1',             'exitcode' => '1',
  'exittype' => '1',              'exitdate' => IBEX::Time::timestamp_no_seconds(),
  'lname' => 'Test',              'fname' => 'CurrentMeds',
  'mname' => 'AlgMed',            'suffix' => 'Sr',
  'resident' => $USER,            'drextender' => $USER,
  'doctor' => $USER,              'dob' => substr($IBEX, 0, 8),
  'complaint' => 'Dying',         'primarynurse' => $USER,
  'triagenurse' => $USER,         'chargenurse' => $USER,
  'extender' => $USER,            'eun' => 'R',
  'acuity' => '9',                'site' => $SITE,
  'admitday' => '1',              'losmins' => '1',
  'exitday' => '1',               'paycode' => '1',
  'concode' => '1',               'zip' => '1',
  'language' => '1',              'race' => '1',
  'ssn' => '1',                   'acctnum' => $ACCTNUM,
  'admitarea' => '1',             'admitroom' => '1',
  'soundex' => 'R263',            'weight' => '1',
  'height' => '1',                'phone' => '1',
  'diagnosis' => 'Dead',          'admid' => $USER,
  'attid' => $USER,               'refid' => $USER,
  'flag' => 'A',                  'bill' => 'B',
  'ttranscode' => '1',            'dtranscode' => '2',
  'survey' => 'Y',                'person' => $PERSON,
  'withdraw' => 'N',              'anycode1' => '1',
  'anycode2' => '2',              'anycode3' => '3',
  'anycode4' => '4',              'anycode5' => '5',
  'anycode6' => '6',              'anycode7' => '7',
  'anycode8' => '8',              'bilstatus' => 'Y',
  'hstresult' => 'N',             'extranet' => 'N',
  'gtime' => '1',                 'follow' => 'Y',
  'admdoc' => $USER,              'attdoc' => $USER,
  'refdoc' => $USER,              'cms' => '1',
  'regperson' => $USER,           'firstdoctor' => $USER,
  'firstresident' => $USER,       'firstdrextender' => $USER,
  'bilstatus2' => 'N',            'dept' => 'ED',
  'ward' => 'ED',                 'etlflag' => 'N',
  'facilitycoder' => $USER,       'profeecoder' => $USER,
  'patnotes' => 'Y',              'cbreason' => 'N',
  'bilstatusnotes' => 'N',        'bilstatusnotes2' => 'N',
  'id_image' => 'N',              'feun' => 'ET',
  'present_prob_1' => '1',        'present_prob_2' => '2',
  'present_prob_3' => '3',        'present_prob_4' => '4',
  'present_prob_5' => '5',        'carebridge' => 'N',
  'carebridge_doc_change' => 'N', 'ccd_confirmation' => 'AOM',
);
my $sql = 'INSERT INTO hst(' . join(',', sort { $a cmp $b }keys(%hst_columns)) . ') VALUES (' . join(',', ('?') x keys(%hst_columns)) . ')';
foreach my $insert (0..3) {
  if ($insert == 0) {
    $hst_columns{'ibex'} = $IBEX;
  } else {
    my $new_ibex = IBEX::Time::subtract_days(($insert * $insert), $IBEX);
    substr($new_ibex, 12, 2, sprintf("%02d", int(rand(60))));
    $hst_columns{'ibex'} = $new_ibex;
  }

  $DB->execute($sql, map { $hst_columns{$_} } sort { $a cmp $b } keys(%hst_columns));
  my $err = $DB->error();
  if ($err) {
    diag("Error inserting record into hst: $err");
  } else {
    ok(1, "Created record in hst for $hst_columns{'ibex'}");
    $previous_visits{$hst_columns{'ibex'}} = {};

    # Make a chart file for this visit
    my $chart_file = IBEX::EMR->new($SITE, $hst_columns{'ibex'}, {'for_writing' => 1,});
    if ($chart_file) {
      $chart_file->write_lines(@{$chart_lines[$insert]});
      $chart_files{$hst_columns{'ibex'}} = {'file' => $chart_file, 'data' => $chart_lines[$insert]};

      ok(1, "Created chart file for $hst_columns{'ibex'}");
    }
  }
}

# Set up current meds on previous visit patients
my @alg_names;
$sql = "SELECT TOP 20 $brand_key AS name FROM $db_name ORDER BY NEWID()";
while (my $res = $DB->select_rows($sql)) {
  push(@alg_names, $res->{'name'});
}
diag ( 'Drug Names for testing (from $db_name)- ' . Dumper ( \@alg_names ) );

my $time_increment;
foreach my $ibex (keys (%previous_visits)) {
  foreach my $alg (1..5) {
    $time_increment++;
    my $status = (($alg % 2) == 0) ? IBEX::AlgMed::CurrentMeds::ACTIVE_STATUS() : IBEX::AlgMed::CurrentMeds::INACTIVE_STATUS();
    my $losecs = int(rand(1000)+1) . $time_increment;

    my %columns = (
      'alg' => {
        'ibex' => $ibex,
        'class' => '1',
        'cat' => '0',
        'drug' => '',
        'usrchg' => $USER,
        'usr' => $USER,
        'dateadd' => substr(IBEX::Time::subtract_minutes(($alg * $alg), $ibex), 0, 12),
        'datechg' => substr(IBEX::Time::add_minutes($time_increment), 0, 12),
        'status' => $status,
        'site' => $SITE,
        'name' => $alg_names[int(rand(@alg_names))],
        'type' => IBEX::AlgMed::CURRENT_MEDICATIONS(),
        'cmt' => '',
        'multi' => '',
        'unit' => '',
        'route' => '',
        'sched' => '',
        'dose' => '',
        'taken' => '',
        'recstat' => '',
        'recnotes' => '',
        'actionstatus' => 'C',
      },
      'hie_meds' => {
        'person' => $PERSON,
        'site' => $SITE,
        'status' => $status,
        'class' => '1',
        'cat' => '0',
        'drug' => '',
        'name' => $alg_names[int(rand(@alg_names))],
        'dose' => '',
        'unit' => '',
        'route' => '',
        'sched' => '',
        'strength' => '1',
        'comment' => '',
        'source' => 'PC',
        'statusdt' => substr(IBEX::Time::add_minutes($time_increment), 0, 12),
        'actionstatus' => '',
        'acctnum' => $ACCTNUM,
      },
      'rx' => {
        'ibex' => $ibex,
        'site' => $SITE,
        'usr' => $USER,
        'losecs' => $losecs,
        'sysdate' => substr(IBEX::Time::add_minutes($time_increment), 0, 12),
        'chgdate' => substr($ibex, 0, 12),
        'status' => $status,
        'ndc' => substr(IBEX::Time::timestamp_no_seconds(), 0, 11),
        'name' => substr($alg_names[int(rand(@alg_names))], 0, 15) . ' : form ' . $losecs . ' : base_unit ' . $losecs . ' : route ' . $losecs,
        'form_id' => 824,
		    'drug_id' =>  'd0' . int(rand(8000) + 1000),
        'drug_cat' => 0,
        'dose' => 1,
        'unit' => 1,
        'schedule' => 'BID',
        'dispense' => '5',
        'substitute' => 'N',
        'refills' => 0,
        'notes' => 'notes',
        'short_notes' => 'short_notes',
        'opt_notes' => 'opt_notes',
        'rcopia' => '',
        'erx_event' => 'event',
        'pharmacy' => 'pharmacy',
        'dispense_unit' => 'DU',
        'erx_status' => 'S',
        'ibex_dt' => '2013-07-08 16:03:09.000',
        'dea_schedule' => 1,
      },
    );

    foreach my $table(keys(%columns)) {
      my $sql = "INSERT INTO $table(" . join(',', keys(%{$columns{$table}})) . ') VALUES (' . join(',', ('?') x keys(%{$columns{$table}})) . ')';
      $DB->execute($sql, values(%{$columns{$table}}));
      my $err = $DB->error();
      if ($err) {
        diag("Error inserting record into $table: $err");
      } else {
        push @{$previous_visits{$ibex}->{$table}}, $columns{$table};
        ok(1, "Created record in $table for $ibex");
      }
    }
  }
}


# Start testing IBEX::AlgMed::CurrentMeds

# Test constructor
foreach(@required_fields) {
  throws_ok { IBEX::AlgMed::CurrentMeds->new() } qr/required.+$_/i, "Hashref - Died without required argument '$_'";
  throws_ok { IBEX::AlgMed::CurrentMeds->new({$_ => {}}) } qr/required.+(?!$_)/i, "Hashref - Still died when '$_' is provided but others are missing";
  throws_ok { IBEX::AlgMed::CurrentMeds->new($_, {}) } qr/required.+(?!$_)/i, "Hash - Still died when '$_' is provided but others are missing";
}

my %args = (
  'ibex' => $IBEX,
  'site' => $SITE,
  'drs'  => $DRS,
  'org'  => $ORG,
);

# The target attribute should default to Current Meds
my $AlgMedCurrentMeds = IBEX::AlgMed::CurrentMeds->new(%args);
is($AlgMedCurrentMeds->{'target'}, IBEX::AlgMed::CURRENT_MEDICATIONS(), 'Target attribute set correctly when not provided');

# The target attribute can be overridden (for Reconciliation)
$args{'target'} = IBEX::AlgMed::ALLERGIES_MEDICATIONS_GIVEN();
my $AlgMedCurrentMeds = IBEX::AlgMed::CurrentMeds->new(%args);
is($AlgMedCurrentMeds->{'target'}, $args{'target'}, 'Target attribute stored correctly when provided');

# Any arguments become attributes of the object
my $item = ['WTF, this is pointless!', 'This value has no significance'];
$args{$item->[0]} = $item->[1];
my $AlgMedCurrentMeds = IBEX::AlgMed::CurrentMeds->new(%args);
ok(exists $AlgMedCurrentMeds->{$item->[0]}, 'Provided argument became object attribute');
is($AlgMedCurrentMeds->{$item->[0]}, $item->[1], 'Object attribute value is correct');

# Now testing information retrieval
my @visits = sort { $b <=> $a } keys (%previous_visits);
$args{'target'} = IBEX::AlgMed::CURRENT_MEDICATIONS();
$args{'mode'} = 'e';

# 'e' mode - No previous visit information should be retrieved
my $AlgMedCurrentMeds = IBEX::AlgMed::CurrentMeds->new(%args);
my $RX = $AlgMedCurrentMeds->get_previous_visit_prescriptions();
ok(!%{$RX}, "No previous visit information returned in mode $args{'mode'}");
my $drug_xref = $AlgMedCurrentMeds->get_drug_xref();
ok(!%{$drug_xref}, "No drug xref information in mode $args{'mode'}");

my $expected_meds = get_expected_meds($visits[0]);
my $meds = $AlgMedCurrentMeds->get_patient_meds();
isa_ok($meds, ref [], "get_patient_meds result in mode '$args{mode}'");
is(@{$meds}, @{$expected_meds}, "Expected and actual med lists are the same size");
foreach my $med (@{$expected_meds}) {
  my @results = grep { $_->{'name'} eq $med->{'name'} &&
                       $_->{'datechg'} eq $med->{'datechg'} &&
                       $_->{'status'} eq $med->{'status'}
                     } @{$meds};
  ok(@results, "$med->{'name'} changed on $med->{'datechg'} -> $med->{'status'}");
}

# All visits mode - check entries on current visit and all previous visits
$args{'mode'} = IBEX::AlgMed::CurrentMeds::ALL_VISITS();
my $AlgMedCurrentMeds = IBEX::AlgMed::CurrentMeds->new(%args);

my $expected_drug_xrefs = get_drug_xrefs(grep { $_ ne $IBEX } @visits);
my $drug_xref = cache_test($AlgMedCurrentMeds, 'get_drug_xref');
# Compare expected and actual drug xref values
is_deeply($drug_xref, $expected_drug_xrefs, "Expected and actual drug xrefs match");

my $AlgMedCurrentMeds = IBEX::AlgMed::CurrentMeds->new(%args);
my $RX = cache_test($AlgMedCurrentMeds, 'get_previous_visit_prescriptions');

# Compare expected and actual previous visit prescriptions in All visits mode
foreach my $ibex (@visits) {
  next if $ibex eq $IBEX;
  isa_ok($RX->{$ibex}, ref [], "All visits mode $ibex prescriptions");
  my @expected_previous = (grep { $_->{'status'} eq IBEX::AlgMed::CurrentMeds::ACTIVE_STATUS() } @{$previous_visits{$ibex}->{'rx'}});
  is(@{$RX->{$ibex}}, @expected_previous, "Expected number of previous visit prescriptions");
}

my $expected_meds = get_expected_meds(@visits);
my $meds = $AlgMedCurrentMeds->get_patient_meds();
isa_ok($meds, ref [], "get_patient_meds result in mode '$args{mode}'");
is(@{$meds}, @{$expected_meds}, "Expected and actual med lists are the same size");
foreach my $med (@{$expected_meds}) {
  my @results = grep { $_->{'name'} eq $med->{'name'} &&
                       $_->{'datechg'} eq $med->{'datechg'} &&
                       $_->{'status'} eq $med->{'status'}
                     } @{$meds};
  ok(@results, "$med->{'name'} changed on $med->{'datechg'} -> $med->{'status'}");
}

my $expected_hie_meds = get_expected_hie_meds(@visits);
my $hie_meds = $AlgMedCurrentMeds->get_patient_hie_meds();
isa_ok($hie_meds, ref [], "get_patient_hie_meds result in mode '$args{mode}'");
is(@{$hie_meds}, @{$expected_hie_meds}, "Expected and actual hie med lists are the same size");
foreach my $med (@{$expected_hie_meds}) {
  my @results = grep { $_->{'name'} eq $med->{'name'} &&
                       $_->{'statusdt'} eq $med->{'statusdt'} &&
                       $_->{'status'} eq $med->{'status'}
                     } @{$hie_meds};
  ok(@results, "$med->{'name'} changed on $med->{'statusdt'} -> $med->{'status'}");
}

# Previous visit mode - check entries on current visit and previous visit,
# make sure no entries from before previous visit are included.
$args{'mode'} = IBEX::AlgMed::CurrentMeds::PREVIOUS_VISIT();
my $AlgMedCurrentMeds = IBEX::AlgMed::CurrentMeds->new(%args);

# Compare expected and actual previous visit prescriptions in previous visits mode
my $RX = $AlgMedCurrentMeds->get_previous_visit_prescriptions();
foreach my $ibex (@visits) {
  if ($IBEX > $ibex) {
    isa_ok($RX->{$ibex}, ref [], "Previous visit mode $ibex prescriptions");
    my @expected_previous = (grep { $_->{'status'} eq IBEX::AlgMed::CurrentMeds::ACTIVE_STATUS() } @{$previous_visits{$ibex}->{'rx'}});
    is(@{$RX->{$ibex}}, @expected_previous, "Expected number of previous visit prescriptions");
  } else {
    isnt(ref $RX->{$ibex}, ref [], "Previous visit mode $ibex prescriptions not found for patient $visits[1]");
  }
}
diag($AlgMedCurrentMeds->get_ibex());

# Previous visit chart entry -> active free text med testing
foreach my $visit_num (0 .. $#visits) {
  $args{'mode'} = 'E';
  $args{'ibex'} = $visits[$visit_num];
  my $AlgMedCurrentMeds = IBEX::AlgMed::CurrentMeds->new(%args);
  my $ft_meds = $AlgMedCurrentMeds->get_free_text_meds();
  isa_ok($ft_meds, ref [], "get_free_text_meds result in mode '$args{mode}'");
  is(@{$ft_meds}, 0, "No free text meds in mode '$args{mode}'");

  $args{'mode'} = IBEX::AlgMed::CurrentMeds::PREVIOUS_VISIT();
  my $AlgMedCurrentMeds = IBEX::AlgMed::CurrentMeds->new(%args);
  my $ft_meds = $AlgMedCurrentMeds->get_free_text_meds();
  isa_ok($ft_meds, ref [], "get_free_text_meds result in mode '$args{mode}'");

  # First visit won't have previous visit entries
  if ($visit_num == $#visits) {
    is(@{$ft_meds}, 0, "No free text meds from previous visit when viewing earliest visit");

  # Test other visits
  } else {
    my $previous_visit = $visits[$visit_num + 1];
    my $EMR = IBEX::EMR->new($SITE, $previous_visit);
    my @EMR_lines = grep { $_->{'part'} eq 'MEDICATION'} @{$EMR->get_active_emr_lines(IBEX::EMR::NCT_PAST_MEDICAL_HISTORY())};

    is(@{$ft_meds}, @EMR_lines, "Expected number of results from get_free_text_meds in mode '$args{mode}'");
    foreach my $line (@EMR_lines) {
      my (undef, $find_name) = split(/=/, $line->{'data'}, 2);
      my @results = grep { $_->{'name'} eq $find_name &&
                           $_->{'usr'} eq $USER &&
                           $_->{'status'} eq IBEX::AlgMed::CurrentMeds::ACTIVE_STATUS() &&
                           $_->{'ibex'} eq $previous_visit &&
                           $_->{'type'} eq IBEX::AlgMed::CURRENT_MEDICATIONS() &&
                           $_->{'date'} eq $line->{'sys_time'}
                         } @{$ft_meds};
      is(@results, 1, "Found chart line converted to expected free text medication");
    }
  }
}

$args{'mode'} = IBEX::AlgMed::CurrentMeds::ALL_VISITS();
my $AlgMedCurrentMeds = IBEX::AlgMed::CurrentMeds->new(%args);

cache_test($AlgMedCurrentMeds, 'get_patient_meds');
cache_test($AlgMedCurrentMeds, 'get_patient_hie_meds');

# Test some fringe cases
$args{'ibex'} = $IBEX;

# HIE meds lookup without person id fails
set_field('hst', "site=$SITE AND ibex='$IBEX'", 'person', '');
my $AlgMedCurrentMeds = IBEX::AlgMed::CurrentMeds->new(%args);
is(@{$AlgMedCurrentMeds->get_patient_hie_meds()}, 0, 'No HIE meds returned when missing person ID');

# HIE meds lookup without person id or account number fails
set_field('hst', "site=$SITE AND ibex='$IBEX'", 'acctnum', '');
my $AlgMedCurrentMeds = IBEX::AlgMed::CurrentMeds->new(%args);
is(@{$AlgMedCurrentMeds->get_patient_hie_meds()}, 0, 'No HIE meds returned when missing person ID and account number');

# HIE meds lookup without account number fails
set_field('hst', "site=$SITE AND ibex='$IBEX'", 'person', $PERSON);
my $AlgMedCurrentMeds = IBEX::AlgMed::CurrentMeds->new(%args);
is(@{$AlgMedCurrentMeds->get_patient_hie_meds()}, 0, 'No HIE meds returned when missing account number');

# Meds can be retrieved in a pre-sorted list based on specified field in the
# constructor arguments
foreach my $sort_field ('name', 'dateadd', 'datechg') {
  $args{'order_by_meds'} = $sort_field;
  my $AlgMedCurrentMeds = IBEX::AlgMed::CurrentMeds->new(%args);
  my @meds = @{$AlgMedCurrentMeds->get_patient_meds()};
  my @sorted_meds = sort { lc $a->{$sort_field} cmp lc $b->{$sort_field} } @meds;
  is_deeply(\@meds, \@sorted_meds, "Request for meds sorted by '$sort_field' from constructor sorted correctly");
}

# Meds can be retrieved in a pre-sorted list based on status in the call to the get method.
delete $args{'order_by_meds'};
my $AlgMedCurrentMeds = IBEX::AlgMed::CurrentMeds->new(%args);
my $meds = $AlgMedCurrentMeds->get_patient_meds([[IBEX::AlgMed::CurrentMeds::INACTIVE_STATUS(), IBEX::AlgMed::CurrentMeds::ACTIVE_STATUS()]]);
my $check_meds = $meds->[0];
my @sorted_meds = sort { lc $b->{'status'} cmp lc $a->{'status'} } @{$meds->[0]};
is_deeply($check_meds, \@sorted_meds, "Request for meds sorted by status from get method sorted correctly");

# Invalid arguments sent to get_patient_meds should set an object error
my $AlgMedCurrentMeds = IBEX::AlgMed::CurrentMeds->new(%args);
ok(!$AlgMedCurrentMeds->get_last_error(), "No errors stored on object");
my $meds = $AlgMedCurrentMeds->get_patient_meds(IBEX::AlgMed::CurrentMeds::INACTIVE_STATUS(), IBEX::AlgMed::CurrentMeds::ACTIVE_STATUS());
is(keys(%{$meds}), 0, "Got nothing back from invalid arguments passed to get_patient_meds");
like($AlgMedCurrentMeds->get_last_error()->{'error'}, qr/\S/, "Error stored on object");

# Empty hashref returned from invalid type provided to _get_patient_meds
my $AlgMedCurrentMeds = IBEX::AlgMed::CurrentMeds->new(%args);
my $ret = $AlgMedCurrentMeds->_get_patient_meds([], 'bad');
isa_ok($ret, ref {}, "_get_patient_meds with invalid type");
is(keys(%{$ret}), 0, "_get_patient_meds returned 0 entries");

# No previous visit prescription information - no drug xrefs
my $ibex_sql = join("','", @visits);
$DB->execute("DELETE FROM rx WHERE site=? AND ibex IN('$ibex_sql')", $SITE);
my $AlgMedCurrentMeds = IBEX::AlgMed::CurrentMeds->new(%args);
is(%{$AlgMedCurrentMeds->get_drug_xref}, 0, 'Got expected number of drug xrefs without previous visit prescriptions');

# No previous visits
my $ibex_sql = join("','", @visits[1..$#visits]);
$DB->execute("DELETE FROM hst WHERE site=? AND ibex IN('$ibex_sql')", $SITE);
my $AlgMedCurrentMeds = IBEX::AlgMed::CurrentMeds->new(%args);
is(@{$AlgMedCurrentMeds->get_patient_meds()}, @{get_expected_meds($IBEX)}, 'Got expected number of meds without previous visits');

# Test removal of unconfirmed meds and confirmed but user 0 meds when medrec
# is changed
my @nums;
$DB->execute('UPDATE alg SET actionstatus=?, usr=?, usrchg=? WHERE type=? AND ibex=? AND site=?', IBEX::AlgMed::UNCONFIRMED(), 0, 0, IBEX::AlgMed::CURRENT_MEDICATIONS(), $IBEX, $SITE);
while(my $res = $DB->select_rows('SELECT * FROM alg WHERE type=? AND ibex=? AND site=?', IBEX::AlgMed::CURRENT_MEDICATIONS(), $IBEX, $SITE)) {
  push(@nums, $res->{'num'});
}
$DB->execute('UPDATE alg SET actionstatus=?, usrchg=1 WHERE num=?', IBEX::AlgMed::CONFIRMED(), $nums[0]);
$DB->execute('UPDATE alg SET usr=1 WHERE num=?', $nums[1]);

substr($OPTS, IBEX::OrgOptions::AUTO_CONFIRM_EXT_CM(), 1, IBEX::OrgOptions::YES());
set_field('org', "site=$SITE", 'opts', $OPTS);
my $total_count = $DB->select_row('SELECT COUNT(*) AS cnt FROM alg WHERE type=? AND ibex=? AND site=?', IBEX::AlgMed::CURRENT_MEDICATIONS(), $IBEX, $SITE)->{'cnt'};
my @removals;
my $med_sql = 'SELECT num,name,actionstatus FROM alg WHERE type=? AND ibex=? AND site=? AND ((actionstatus=? AND usr=? AND usrchg=?) OR (actionstatus=?))';
while(my $res = $DB->select_rows($med_sql, , IBEX::AlgMed::CURRENT_MEDICATIONS(), $IBEX, $SITE, IBEX::AlgMed::CONFIRMED(), 0, 0, IBEX::AlgMed::UNCONFIRMED())) {
  push(@removals, $res);
}
my $confirmed = $removals[0];
$DB->execute('UPDATE alg SET actionstatus=?, usr=?, usrchg=? WHERE num=?', IBEX::AlgMed::CONFIRMED(), 0, 0, $confirmed->{'num'});
my $initial_count = scalar @removals;
{
  my $chart_file = IBEX::EMR->new($SITE, $IBEX, {'for_writing' => 1,});
  $chart_file->write_lines({
                            'sys_time'   => IBEX::Time::timestamp(),
                            'user'       => 0,
                            'table_xref' => $confirmed->{'num'},
                            'user_time'  => IBEX::Time::timestamp(),
                            'nct'        => IBEX::EMR::NCT_MEDICATIONS(),
                            'section'    => 'CURRENT MEDICATIONS',
                            'part'       => $confirmed->{'name'},
                           });
} # force $chart_file out of scope so write finishes before trying to read the same chart in the next statement

my $EMR = IBEX::EMR->new($SITE, $IBEX);
my @lines = (grep { $_->{'part'} =~ /\Q$confirmed->{'name'}\E/ } @{$EMR->get_active_emr_lines(IBEX::EMR::NCT_MEDICATIONS())});
is(scalar(@lines), 1, "Found one active entry for $confirmed->{'name'} in chart");

if(cmp_ok($initial_count, '>', 0, "Found $initial_count current medications that should be removed on medrec change")) {
  IBEX::AlgMed::CurrentMeds::medrec_update_meds({
      'user'      => 1,
      'site'      => $SITE,
      'ibex'      => $IBEX,
      'medrec'    => '34js' . $MEDREC. 'aks',
      'oldmedrec' => $MEDREC,
    });
  my $final_count = $DB->select_row('SELECT COUNT(*) AS cnt FROM alg WHERE type=? AND ibex=? AND site=?', IBEX::AlgMed::CURRENT_MEDICATIONS(), $IBEX, $SITE)->{'cnt'};
  is($final_count, ($total_count - $initial_count), 'All expected current medications removed');
}

my $EMR = IBEX::EMR->new($SITE, $IBEX);
my @lines = (grep { $_->{'part'} =~ /\Q$confirmed->{'name'}\E/ } @{$EMR->get_active_emr_lines(IBEX::EMR::NCT_MEDICATIONS())});
ok(!@lines, "Found no active entry for $confirmed->{'name'} in chart");
my $res = $DB->select_row('SELECT * FROM alg WHERE num=?', $confirmed->{'num'});
ok(!keys %{$res}, 'Current med was deleted from database');

ok($AlgMedCurrentMeds->medrec_update_meds(), 'Return from medrec_update_meds without site and ibex');
ok($AlgMedCurrentMeds->medrec_update_meds('site' => $SITE), 'Return from medrec_update_meds without ibex');
ok($AlgMedCurrentMeds->medrec_update_meds('ibex' => $IBEX), 'Return from medrec_update_meds without site');

# Make the site not autoconfirm current meds from the interface, and test to
# make sure that unconfirmed entries are still removed when the medrec changes
$DB->execute('UPDATE alg SET actionstatus=? WHERE ibex=? AND site=? AND type=?', IBEX::AlgMed::UNCONFIRMED(), $IBEX, $SITE, IBEX::AlgMed::CURRENT_MEDICATIONS());
substr($OPTS, IBEX::OrgOptions::AUTO_CONFIRM_EXT_CM(), 1, IBEX::OrgOptions::NO());
set_field('org', "site=$SITE", 'opts', $OPTS);
$AlgMedCurrentMeds->medrec_update_meds({
  'user'      => 1,
  'site'      => $SITE,
  'ibex'      => $IBEX,
  'medrec'    => '34js' . $MEDREC. 'aks',
  'oldmedrec' => $MEDREC,
});
my $cnt = $DB->select_row('SELECT count(*) AS cnt FROM alg WHERE ibex=? AND site=? AND type=?', $IBEX, $SITE, IBEX::AlgMed::CURRENT_MEDICATIONS())->{'cnt'};
is($cnt, 0, 'Remaining unconfirmed current medications were removed');

# Test repeated calls to a method that should cache results
sub cache_test {
  my $AlgMedCurrentMeds = shift;
  my $method = shift;
  my @arguments = @_;

  my $ret0 = $AlgMedCurrentMeds->$method(@arguments);
  my $ret1 = $AlgMedCurrentMeds->$method(@arguments);

  is_deeply($ret1, $ret0, "Cached $method returned same results");

  return $ret1;
}

# Cleanup
sub cleanup {
  return unless %previous_visits;

  # Remove database entries
  foreach my $ibex (keys(%previous_visits)) {
    $DB->execute("DELETE FROM hst WHERE site=? AND ( ibex=? OR medrec=? )", $SITE, $ibex, $MEDREC);
    my $err = $DB->error();
    if ($err) {
      diag("Error removing hst.site=$SITE, ibex=$ibex: $err");
    } else {
      foreach my $table (keys(%{$previous_visits{$ibex}})) {
        my ($id, $id_val);
        if ($table eq 'hie_meds') {
          ($id, $id_val) = ('person', $PERSON);
        } else {
          ($id, $id_val) = ('ibex', $ibex);
        }
        my $failures;
        foreach my $item (@{$previous_visits{$ibex}->{$table}}) {
          $DB->execute("DELETE FROM $table WHERE $id=? AND site=? AND name=?", $id_val, $SITE, $item->{'name'});
          my $err = $DB->error();
          if ($err) {
            diag("Error removing $table.$id='$id_val', name='$item->{'name'}': $err");
            $failures++;
          }
        }
        delete $previous_visits{$ibex}->{$table} unless $failures;
      }
      delete $previous_visits{$ibex} unless keys %{$previous_visits{$ibex}};
    }
  }

  # Remove chart files
  my $failures;
  foreach my $entry (values(%chart_files)) {
    if (-e $entry->{'file'}) {
      my $path = $entry->{'file'};
      $path =~ s/\Q$ROOT/\$ROOT/;
      unless(ok(unlink($entry->{'file'}), "Removed chart file $path")) {
        diag("Failed to remove chart file $path");
        $failures++;
      }
    }
  }

  is(%previous_visits, 0, "All database entries removed");
  is($failures, undef, "All chart files removed");

  return;
}

# Given a list of visits, get a reference to a hash of drug xref information
sub get_drug_xrefs {
  my @visits = @_;

  my (%expected_drug_xrefs);
  foreach my $ibex (@visits) {
    foreach my $rx (@{$previous_visits{$ibex}->{'rx'}}) {
      next if $rx->{'status'} eq IBEX::AlgMed::CurrentMeds::INACTIVE_STATUS();
      my ($dname) = split(/ : /, $rx->{'name'});
      my $drug_info = ( $drugdb->get_drug_ids_by_brand( $dname ) )[0];
      $expected_drug_xrefs{$dname} = $drug_info->{'drug'} || '';
    }
  }

  return \%expected_drug_xrefs;
}

# Given a list of ibex numbers, get a reference to a list of expected hie med
# information for the visits
sub get_expected_hie_meds {
  return _get_expected_meds('hie_meds', @_);
}

# Given a list of ibex numbers, get a reference to a list of expected med
# information for the visits
sub get_expected_meds {
  return _get_expected_meds('alg', @_);
}

# Given a list of ibex numbers, get a reference to a list of expected table
# information
sub _get_expected_meds {
  my $table = shift;
  my @visits = @_;

  my @expected;
  foreach(@visits) {
    push(@expected, @{$previous_visits{$_}->{$table}});
  }

  return \@expected;
}
