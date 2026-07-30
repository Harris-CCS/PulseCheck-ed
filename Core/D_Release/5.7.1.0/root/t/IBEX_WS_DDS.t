# Automated tests for the routines in IBEX::WS::DDS
#
# R. Rarey 08/10/10
use strict;
use Test::More 'no_plan';
use Test::Exception;
use TestMethods;

use_ok('IBEX::DB');
use_ok('IBEX::OrgOptions');
use_ok('IBEX::Permission');
use_ok('IBEX::WS::DDS');
use_ok('JSON');

my $DB = IBEX::DB->create();
my $SITE = 255;
my $dob = '19820301';

# Test calculate_BSA
my @BSAs = (
  {'height' => '',    'weight' => '',    'result' => undef},
  {'height' => undef, 'weight' => '',    'result' => undef},
  {'height' => '',    'weight' => undef, 'result' => undef},
  {'height' => undef, 'weight' => undef, 'result' => undef},
  {'height' => 0,     'weight' => '',    'result' => undef},
  {'height' => '',    'weight' => 0,     'result' => undef},
  {'height' => 0,     'weight' => 0,     'result' => undef},
  {'height' => 1,     'weight' => 1,     'result' => 0.0922},
  {'height' => 10,    'weight' => 10,    'result' => 0.4496},
  {'height' => 20,    'weight' => 20,    'result' => 0.7105},
  {'height' => 31,    'weight' => 30,    'result' => 0.3676},
  {'height' => 40,    'weight' => 40,    'result' => 0.4997},
  {'height' => 10,    'weight' =>  0,    'result' => undef},
  {'height' => 10,    'weight' => '',    'result' => undef},
  {'height' => 10,    'weight' => undef, 'result' => undef},
  {'height' =>  0,    'weight' => 40,    'result' => '0.0000'},
);

foreach(@BSAs) {
  is(IBEX::WS::DDS::calculate_BSA($_->{'height'}, $_->{'weight'}), $_->{'result'}, "Got expected BSA for '$_->{'height'}', '$_->{'weight'}'");
  if ($_->{'weight'}) {
    is(IBEX::WS::DDS::calculate_BSA($_->{'height'}, -$_->{'weight'}), $_->{'result'}, "Got expected BSA for '$_->{'height'}, '-$_->{'weight'}'");
  }
}

# Test calculate_AgeInDays
my @ages = (
  {'dob' => '19111115', 'triage' => '20101116010101', 'result' => 36161},
  {'dob' => '20080228', 'triage' => '20080301010101', 'result' => 2},
  {'dob' => '20090228', 'triage' => '20090301010101', 'result' => 1},
  {'dob' => '19600228', 'triage' => '20090301010101', 'result' => 17899},
  {'dob' => '00000000', 'triage' => '20101117080800', 'result' => 0},
  {'dob' => undef,      'triage' => '20101117080800', 'result' => 0},
  {'dob' => ' ',        'triage' => '20101117080800', 'result' => 0},
  {'dob' => '18000101', 'triage' => '20101117080800', 'result' => 77021},
  {'dob' => '19700101', 'triage' => '20101117080800', 'result' => 14930},
  {'dob' => '20101117', 'triage' => '20101117080800', 'result' => 1},
  {'dob' => '20101116', 'triage' => '20101117080800', 'result' => 1},
  {'dob' => '20101115', 'triage' => '20101117080800', 'result' => 2},
);

foreach(@ages) {
  is(IBEX::WS::DDS::calculate_AgeInDays($_->{'dob'}, $_->{'triage'}), $_->{'result'}, "Got expected AgeInDays for $_->{'dob'}, $_->{'triage'}");
}

# Test _required_lookup
my $current_data = {'site' => $SITE};
IBEX::WS::DDS::_required_lookup($DB, 'org', ['name','status'], $current_data, ['site']);
ok($current_data->{'name'}, "_required_lookup got a name");
ok($current_data->{'status'}, "_required_lookup got status");

my $correct_name = $current_data->{'name'};
$current_data->{'name'} = "This is wrong";
IBEX::WS::DDS::_required_lookup($DB, 'org', ['name','status'], $current_data, ['site']);
isnt($current_data->{'name'}, $correct_name, "_required_lookup did not look up name again");

IBEX::WS::DDS::_required_lookup($DB, 'org', ['badcol','dateadd'], $current_data, ['badcol']);
is($current_data->{'dateadd'}, undef, "_required_lookup did not set values from bad SQL");

# Test dds_parameters
my $pat = $DB->select_row("SELECT TOP 1 * FROM hst WHERE site=? ORDER BY ibex DESC", 1);
$pat->{'dob'} = $dob;
my $org = $DB->select_row("SELECT * FROM org WHERE site=?", $SITE);
my $drs = $DB->select_row("SELECT TOP 1 * FROM drs WHERE site=?", $SITE);
substr($org->{'opts'}, IBEX::OrgOptions::DOSING_DECISION_SUPPORT(), 1, IBEX::OrgOptions::NO());

my $args = {
  'pat' => $pat,
  'org' => $org,
  'drs' => $drs,
  'DoseAmount' => 'dAmt',
  'DoseUnit'   => 'dUnit',
  'RouteID'    => 'rID',
  'TermID'     => '281957591',
};

my $output = _params($args);
unlike($output, qr/\Q<script src="\/javascript\/override.js"><\/script>/, 'Got return without override.js when DDS is not turned on');
substr($org->{'opts'}, IBEX::OrgOptions::DOSING_DECISION_SUPPORT(), 1, IBEX::OrgOptions::YES());

set_field('org', "site=$SITE", 'opts', IBEX::OrgOptions::MULTUM(), IBEX::OrgOptions::DRUG_DB_VENDOR());
substr $org->{'opts'}, IBEX::OrgOptions::DRUG_DB_VENDOR(), 1, IBEX::OrgOptions::MULTUM();

# Test AgeInDays magic for Multum.
check_days_old(IBEX::WS::DDS::MULTUM_TERMTYPE());

$args->{'db'} = $DB;
my %routes;
$org->{'medroutecs'} = 1;
my $output = _params($args);
my $sql = "SELECT * FROM idx WHERE type=? AND site=? AND status=?";
while(my $res = $DB->select_rows($sql, IBEX::WS::DDS::MEDICATION_ROUTE_TYPE(), $org->{'medroutecs'}, IBEX::WS::DDS::ACTIVE_STATUS_FLAG())) {
  $routes{lc $res->{'name'}}++;
}
$sql = "SELECT vantagerx..drc_nomenclature.nomenclature_id as route_code, nomenclature_description as route_description
        FROM vantagerx..drc_nomenclature
        INNER JOIN vantagerx..drc_case_map ON drc_nomenclature.nomenclature_id = drc_case_map.nomenclature_id
        WHERE drc_case_map.concept_id = 8
        UNION
        SELECT route_code, route_description
        FROM vantagerx..multum_product_route
        WHERE multum_product_route.route_description <> 'injectable'";
while(my $res = $DB->select_rows($sql)) {
  $routes{lc $res->{'route_description'}}++;
}
is(keys(%routes), keys(%{$output->{'routes'}}), "Got expected number of medication routes");

my $opat = $DB->select_row("SELECT TOP 1 * FROM pat WHERE site=? ORDER BY ibex DESC", 1);
$opat->{'dob'} = $dob;  
$args->{'pat'} = $opat;
my $output = _params($args);
is($output->{'TermTypeID'}, 8, 'Got multum TermTypeID');
$args->{'pat'} = $pat;

foreach my $perm (IBEX::Permission::EXCLUDE_PERM(), 'B', IBEX::Permission::READ_PERM(), IBEX::Permission::WRITE_PERM()) {
  substr($drs->{'grid'}, IBEX::Permission::DOSING_OVERRIDE(), 1, $perm);
  my $output = _params($args);
  if ($perm eq IBEX::Permission::WRITE_PERM()) {
    is($output->{'overridePerm'}, IBEX::Permission::WRITE_PERM(), "overridePerm is set to write when perm is $perm");
  } else {
    is($output->{'overridePerm'}, IBEX::Permission::EXCLUDE_PERM(), "overridePerm is set to exclude when perm is $perm");
  }
}

is($output->{'TermTypeID'}, 8, 'Got multum TermTypeID');

foreach my $gl ('ibex73', 'ibex4x', 'ibex07', 'ibex4w') {
  $IBEX::AUTH::GLPAGE = $gl;
  my $position = $gl =~ /7/ ? IBEX::OrgOptions::RX_DDS_DOSE_RANGE_CHECK() : IBEX::OrgOptions::MED_SVC_DDS_DOSE_RANGE_CHECK();
  my $other_position = ($position == IBEX::OrgOptions::RX_DDS_DOSE_RANGE_CHECK()) ? IBEX::OrgOptions::MED_SVC_DDS_DOSE_RANGE_CHECK() : IBEX::OrgOptions::RX_DDS_DOSE_RANGE_CHECK();
  foreach my $check_type (IBEX::OrgOptions::CHECK_OFF(), IBEX::OrgOptions::CHECK_ALL(), IBEX::OrgOptions::CHECK_PEDIATRIC(), IBEX::OrgOptions::CHECK_MANUALLY()) {
    substr($org->{'opts'}, $position, 1, $check_type);
    substr($org->{'opts'}, $other_position, IBEX::OrgOptions::CHECK_OFF());

    if ($check_type eq IBEX::OrgOptions::CHECK_PEDIATRIC()) {
      $org->{'ddstimeout'} = 5;
      $org->{'pedage'} = 1;
      $pat->{'dob'} = IBEX::Time::subtract_days(365, $pat->{'ibex'});
      my $output = _params($args);
      is($output->{'autoCheck'}, 'true', 'autoCheck is true for patient within peds range');
      is($output->{'tout'}, '5000', 'Timeout set correctly based on org settting');

      $pat->{'dob'} = IBEX::Time::subtract_days(731, $pat->{'ibex'});
      my $output = _params($args);
      is($output->{'autoCheck'}, 'false', 'autoCheck is false for patient out of peds range');

      $pat->{'age'} = 0;
      my $output = _params($args);
      is($output->{'autoCheck'}, 'false', 'autoCheck is false for patient without a DOB');

    } elsif ($check_type eq IBEX::OrgOptions::CHECK_ALL()) {
      $org->{'ddstimeout'} = 0;
      my $output = _params($args);
      is($output->{'autoCheck'}, 'true', 'autoCheck is true when checking all');

      $pat->{'dob'} = substr(IBEX::Time::subtract_days(365 * 3, $pat->{'ibex'}), 0, 8);
      $org->{'pedage'} = 1;
      my $output = _params($args);
      is($output->{'tout'}, IBEX::WS::DDS::DEFAULT_TIMEOUT_MS(), "Default timeout used when org.ddstimeout is 0");
      is($output->{'autoCheck'}, 'true', 'autoCheck is true when checking all and patient out of peds range');

    } elsif ($check_type eq IBEX::OrgOptions::CHECK_MANUALLY()) {
      delete $pat->{'dob'};
      my $output = _params($args);
      is($output->{'autoCheck'}, 'false', 'autoCheck is false when checking manually');

    } else {
      my $output = _params($args);
      $output = {} unless ref $output;
      ok(!keys(%{$output}), "Got basic DDS return when DDS checking is turned off");
    }
  }
}

$args->{'basic'} = 1;
my $output = _params($args);
$output = {} unless ref $output;
ok(!keys(%{$output}), "Got basic DDS return when basic argument provided");
delete $args->{'basic'};

foreach my $data_item ('X', 'A', 'P', 'R') {
  substr($org->{'data_items'}, IBEX::DataItems::ITEMS()->{IBEX::DataItems::MEDICATION_SERVICES()}->{'dds_override'}, 1, $data_item);
  my $output = _params($args);
  if ($data_item =~ /[PAR]/) {
    is($output->{'overrideItem'}, $data_item, "overrideItem is set to $data_item");
  } else {
    is($output->{'overrideItem'}, 'A', "overrideItem failed over to absent");
  }
}

substr $org->{'opts'}, IBEX::OrgOptions::DRUG_DB_VENDOR(), 1, IBEX::OrgOptions::FDB();
# Back on FDB, make sure the patient's age remains the actual value
check_days_old(IBEX::WS::DDS::FDB_TERMTYPE());

# Check with an unknown termtype, make sure nothing blows up
check_days_old(10);

my $weight = 180;
$pat->{'weight'} =  $weight;
my $output = _params($args);
is($output->{'WeightInKG'}, $weight, 'Got expected WeightInKG parameter value');
is($output->{'TermTypeID'}, 9, 'Got FDB TermTypeID');

$pat->{'weight'} = -$weight;
my $output = _params($args);
$output->{'WeightInKG'} =~ s/\.0$//;
is($output->{'WeightInKG'}, $weight, 'Got expected WeightInKG parameter value');
is($pat->{'weight'}, -$weight, 'Patient weight remained unchanged');

$pat->{'height'} = 30;
my $output = _params($args);
is($output->{'BSA'}, IBEX::WS::DDS::calculate_BSA($pat->{'height'}, $weight), "BSA parameter set and correct");

is($output->{'delay'}, IBEX::WS::DDS::DEFAULT_WS_DELAY_MS(), 'WS call delay set to default (' . IBEX::WS::DDS::DEFAULT_WS_DELAY_MS() . ') when delay not provided');
$args->{'delay'} = 1000;
my $output = _params($args);
is($output->{'delay'}, $args->{'delay'}, 'WS call delay set to provided delay');

$pat->{'dob'} = IBEX::Time::subtract_days(100, $pat->{'ibex'});
my $output = _params($args);
is($output->{'AgeInDays'}, '100', 'AgeInDays parameter set and correct');

# Test drc_msg_output
my @msgs = (
  {'status' => '',                                 'message' => '',               'result' => 'Dose Range Not Checked'},
  {'status' => '',                                 'message' => 'WTF',            'result' => 'Dose Range Not Checked'},
  {'status' => IBEX::WS::DDS::DRC_PASSED(),        'message' => '',               'result' => 'Single Dose Range Checking Passed'},
  {'status' => IBEX::WS::DDS::DRC_PASSED(),        'message' => 'Renal',          'result' => 'Single Dose Range Checking Passed'},
  {'status' => IBEX::WS::DDS::DRC_PASSED(),        'message' => 'Hepatic',        'result' => 'Single Dose Range Checking Passed'},
  {'status' => IBEX::WS::DDS::DRC_PASSED(),        'message' => 'Renal/Hepatic',  'result' => 'Single Dose Range Checking Passed'},
  {'status' => IBEX::WS::DDS::DRC_PASSED(),        'message' => 'Hepatic&Renal',  'result' => 'Single Dose Range Checking Passed'},
  {'status' => IBEX::WS::DDS::DRC_FAILED(),        'message' => 'You gonna die!', 'result' => 'You gonna die!'},
  {'status' => IBEX::WS::DDS::DRC_FAILED(),        'message' => 'You gonna die!', 'override_description' => 'Whatevs.', 'result' => 'You gonna die! - Whatevs.'},
  {'status' => IBEX::WS::DDS::DRC_UNABLETOCHECK(), 'message' => '',               'result' => 'Unable to Check'},
  {'status' => IBEX::WS::DDS::DRC_UNABLETOCHECK(), 'message' => 'Need input!',    'result' => 'Unable to Check - Need input!'},
  {'status' => IBEX::WS::DDS::DRC_TIMEDOUT(),      'message' => '',               'result' => 'Unable to Check - Dose Range Checking service timed out'},
  {'status' => IBEX::WS::DDS::DRC_TIMEDOUT(),      'message' => 'Why is this?',   'result' => 'Unable to Check - Dose Range Checking service timed out'},
  {'status' => 'WTFStatus',                        'message' => '',               'result' => undef},
  {'status' => 'WTFStatus',                        'message' => 'A message',      'result' => undef},
);

foreach(@msgs) {
  is(IBEX::WS::DDS::drc_msg_output($_), $_->{'result'}, "Got expected message output from $_->{'status'}, $_->{'message'}");
}

# Test age in days conversion magic
sub check_days_old {
  my $term_type = shift;

  # DB display type (just for output)
  my $db_type = ($term_type == IBEX::WS::DDS::MULTUM_TERMTYPE() ? 'Multum' : $term_type == IBEX::WS::DDS::FDB_TERMTYPE() ? 'FDB' : 'Unknown');

  # Get day conversions from DDS package
  my %conversion_hash = exists IBEX::WS::DDS::AGE_OVERRIDES()->{$term_type} ? %{IBEX::WS::DDS::AGE_OVERRIDES()->{$term_type}} : ();

  # If non exist for this term type, use Multum (so we test something) but set
  # all of the expected days to the actual days
  unless(keys(%conversion_hash)) {
    %conversion_hash = %{IBEX::WS::DDS::AGE_OVERRIDES()->{IBEX::WS::DDS::MULTUM_TERMTYPE()}};
    foreach(keys(%conversion_hash)) {
      $conversion_hash{$_} = $_;
    }
  }

  # Go through day conversions, adding them to the test list along with days
  # that are outside of the ranges specified in the conversions.  Days outside
  # of the ranges should remain unchanged, while days within the ranges should
  # change.
  my @checks;
  my @conversion_days = sort { $a <=> $b } keys(%conversion_hash);
  foreach my $days (@conversion_days) {
    unless(exists $conversion_hash{$days-1}) {
      push(@checks, {'actual_days' => $days-1, 'expected_days' => $days-1});
    }
    push(@checks, {'actual_days' => $days, 'expected_days' => $conversion_hash{$days}});
    unless(exists $conversion_hash{$days+1}) {
      push(@checks, {'actual_days' => $days+1, 'expected_days' => $days+1});
    }
  }
  my $last_day = $conversion_hash{$conversion_days[-1]};
  unless(exists $conversion_hash{$last_day+1}) {
    push(@checks, {'actual_days' => $last_day+1, 'expected_days' => $last_day+1});
  }

  # After building the list of tests, check them all.
  foreach my $test(@checks) {
    $pat->{'dob'} = IBEX::Time::subtract_days($test->{'actual_days'}, $pat->{'ibex'});
    my $output = _params($args);
    is($output->{'AgeInDays'}, $test->{'expected_days'}, "In $db_type, patient is $test->{'expected_days'} days old when they're really $test->{'actual_days'} days old");
  }
}

my $c = 0;
sub _params {
  my $args = shift;

  my $output = IBEX::WS::DDS::dds_parameters($args);
  return $output unless $output =~ qr/\Q<script src="\/javascript\/override.js"><\/script>/;

  like($output, qr/\Q<script src="\/javascript\/override.js"><\/script>/, "Found override.js script block in params");
  like($output, qr/\Q<script src="\/javascript\/dds.js"><\/script>/, "Found dds.js script block in params");

  # Output from dds_parameters contains <script> blocks and JSON for arguments.
  # Remove everything that isn't the JSON, and turn it back into a hash for
  # testing purposes
  $output =~ s/^[^{]+\{/{/s;
  $output =~ s/\};queueOnload.+$/\}/s;

  my $JSON = new JSON();
  $output = from_json($output);

  if (++$c % 3 == 0) {
    foreach my $req ('DoseAmount', 'DoseUnit', 'RouteID', 'TermID') {
      is($output->{$req}, $args->{$req}, "Found required parameter $req in params");
    }
  }

  return $output;
}
