use strict;
use warnings;

use Test::More qw/no_plan/;
use Test::Exception;
use TestMethods;

use_ok('IBEX::Timers');
use_ok('IBEX::DB');

my $db = IBEX::DB->create();
my $patient;
my $site = 255;
my $ibex = '19841206182403';

$patient = $db->select_row('select top 1 * from hst');

unless (ok($patient->{'ibex'}, 'got a patient')) {
  diag("Cannot continue without a patient");
  exit;
}

$patient->{'ibex'} = $ibex;
$patient->{'site'} = $site;
$db->execute("delete from trx where ibex = '$ibex'");

my $user = 1;
my $good_params = {'db' => $db, 'user' => $user, 'patient' => $patient};
my $obj;

dies_ok { $obj = IBEX::Timers->new() } 'new fails with no parameters';

## Make a copy of the good parameters and remove the
## required fields from the copy
foreach (qw(db user patient)) {
  my %temp_params = %{$good_params};
  delete $temp_params{$_};
  dies_ok { $obj = IBEX::Timers->new(\%temp_params) } "new fails when missing $_";
}

## Make a copy of the good parameters patient info and remove the
## required fields from the copy's patient info
foreach (qw(site ibex)) {
  my %temp_params = %{$good_params};
  my %patient = %{$good_params->{'patient'}};
  $temp_params{'patient'} = \%patient;
  delete $temp_params{'patient'}->{$_};
  dies_ok { $obj = IBEX::Timers->new(\%temp_params) } "new fails when missing patient's $_";
}

lives_ok { $obj = IBEX::Timers->new($good_params) } 'can create object IBEX::Timers';

$good_params->{'user'} = [$user];
lives_ok { $obj = IBEX::Timers->new($good_params) } 'can create object IBEX::Timers';

$good_params->{'user'} = {'num' => $user};
lives_ok { $obj = IBEX::Timers->new($good_params) } 'can create object IBEX::Timers with user hash ref';

$obj = test_object('IBEX::Timers', $good_params);

dies_ok { $obj->create_auto_timer() } "Failed to create an auto timer without a timer passed.";

foreach my $auto_timer (@{IBEX::Timers::AUTO_TIMER_LIST()}) {
  my $losecs;
  eval { $losecs = $obj->create_auto_timer({'timer' => $auto_timer}) };
  if (exists $auto_timer->{'before_triage'}) {
    if (ok($@, "$auto_timer->{'desc'} failed without trxdate")) {
      eval { $losecs = $obj->create_auto_timer({'timer' => $auto_timer, 'trxdate' => $patient->{'ibex'}}) };
      ok($losecs && !$@, "$auto_timer->{'desc'} created with trxdate. $@");
    }
  }
  else {
    ok($losecs && !$@, "$auto_timer->{'desc'} was created. $@");
  }

  ## Test multiple inserts of the same timer
  ## If we can have multiple, make sure we get a losecs, otherwise we should fail
  $losecs = 0;
  my $timer_info = {'timer' => $auto_timer};
  $timer_info->{'trxdate'} = $patient->{'ibex'} if exists $auto_timer->{'before_triage'};
  eval { $losecs = $obj->create_auto_timer($timer_info)};
  ok ((!$@ && (($losecs && $auto_timer->{'can_have_many'}) || (!$losecs && !$auto_timer->{'can_have_many'}))),
      "Multiple timer creations properly dealt with for $auto_timer->{'desc'} $@");
}

## Make sure the timers were added
$obj->load_all_auto_timers();
foreach my $auto_timer (@{IBEX::Timers::AUTO_TIMER_LIST()}) {
  ok($obj->_check_timer_existence(IBEX::Timers::AUTO_TIMER_TYPE(), $auto_timer->{'service'}), "$auto_timer->{'desc'} properly loaded");
}

$db->execute("delete from trx where ibex = '$patient->{'ibex'}' and type = '" . IBEX::Timers::AUTO_TIMER_TYPE() . "'");
$obj->load_all_auto_timers();
ok(!%{$obj->{'timers'}->{IBEX::Timers::AUTO_TIMER_TYPE()}}, 'Auto timers properly cleared');

dies_ok { IBEX::Timers::create_auto_timer() } "Failed to create an auto timer without a timer passed.";

foreach my $auto_timer (@{IBEX::Timers::AUTO_TIMER_LIST()}) {
  my $losecs;
  my $timer_info = {'timer'   => $auto_timer,
                    'db'      => $db,
                    'user'    => $user,
                    'patient' => $patient};
  eval { $losecs = IBEX::Timers::create_auto_timer($timer_info) };
  if (exists $auto_timer->{'before_triage'}) {
    if (ok($@, "$auto_timer->{'desc'} failed without trxdate")) {
      $timer_info->{'trxdate'} = $patient->{'ibex'};
      eval { $losecs = IBEX::Timers::create_auto_timer($timer_info) };
      ok($losecs && !$@, "$auto_timer->{'desc'} created with trxdate. $@");
    }
  }
  else {
    ok($losecs && !$@, "$auto_timer->{'desc'} was created. $@");
  }

  ## Test multiple inserts of the same timer
  ## If we can have multiple, make sure we get a losecs, otherwise we should fail
  $losecs = 0;
  eval { $losecs = IBEX::Timers::create_auto_timer($timer_info)};
  ok ((!$@ && (($losecs && $auto_timer->{'can_have_many'}) || (!$losecs && !$auto_timer->{'can_have_many'}))),
      "Multiple timer creations properly dealt with for $auto_timer->{'desc'}");
}

## Load the timers into the object to check the non-OO method calls
$obj->load_all_auto_timers();
foreach my $auto_timer (@{IBEX::Timers::AUTO_TIMER_LIST()}) {
  ok($obj->_check_timer_existence(IBEX::Timers::AUTO_TIMER_TYPE(), $auto_timer->{'service'}), "$auto_timer->{'desc'} properly loaded");
}

## TODO: Make sure to properly check manual timers once IBEX::Timers does more with them
my $manual_timer = $db->select_row( 'SELECT TOP 1 * FROM trx WHERE ibex=? AND type=?)', $ibex, 'T');
unless ( $manual_timer->{'ibex'} ) {
  ## Create a Manual Timer
  $manual_timer = $db->select_row( 'SELECT TOP 1 * FROM trx WHERE type=?', 'T' );
  $manual_timer->{'ibex'} = $ibex;
  $manual_timer->{'site'} = $site;
  delete $manual_timer->{'trx_id'};
  my $sql = 'INSERT INTO trx (' . join ( ',', keys %{$manual_timer} ) . ') VALUES ( ' . join ( ',', ('?') x  values %{$manual_timer} ) . ')';
  $db->execute( $sql, values %{$manual_timer} );
}
$obj->{'timers'}->{IBEX::Timers::MANUAL_TIMER_TYPE()} = {};
delete $obj->{'loaded_timers'}->{IBEX::Timers::MANUAL_TIMER_TYPE()};
ok($obj->_check_timer_existence(IBEX::Timers::MANUAL_TIMER_TYPE(), $manual_timer->{'service'}), '_check_timer_existence checked properly');
ok(exists $obj->{'timers'}->{IBEX::Timers::MANUAL_TIMER_TYPE()}->{$manual_timer->{'service'}}, '_check_timer_existence cached properly');
$obj->load_all_manual_timers();
ok(exists $obj->{'timers'}->{IBEX::Timers::MANUAL_TIMER_TYPE()}->{$manual_timer->{'service'}}, 'load_all_manual_timers cached properly');
$db->execute( 'DELETE FROM  trx WHERE ibex=? AND type=?)', $ibex, 'T' );
ok($obj->_check_timer_existence(IBEX::Timers::MANUAL_TIMER_TYPE(), $manual_timer->{'service'}), '_check_timer_existence used cache properly');

my $root = $db->select_row('select root from org where site = 1')->{'root'};
ok($root, 'Got $root: ' . $root);

my ($meds1, $meds2);
ok($meds1 = $obj->medication_timers($root), 'can call $obj->medication_timers()' );
ok($meds2 = IBEX::Timers::medication_timers($root), 'IBEX::Timers::medication_timers()' );
is_deeply($meds1, $meds2, 'medication_timers returns the same value for OO and non-OO');

ok($meds1 = $obj->medication_timers(), 'can call $obj->medication_timers() without root');
ok(!%{$meds1}, 'medication_timers() returns a blank hash without root');

$db->execute("delete from trx where ibex = '$patient->{'ibex'}'");