# Automated tests for IBEX::Procedures

use strict;
use Test::More 'no_plan';

END { cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT}     = sub { exit; };
$SIG{BREAK}   = sub { exit; };
$SIG{TERM}    = sub { exit; };

use_ok('IBEX::DB');
use_ok('IBEX::Procedures');
use_ok('IBEX::Time');
use_ok('TestMethods');

my $ibex = IBEX::Time::timestamp();
my $site = 255;
my $db = IBEX::DB->create();
my $original_org = $db->select_row("SELECT * FROM org WHERE site=?", $site);
my %org = %{$original_org};

# Tests for generic routines that just return input data directly
# Link input data field name to name of subroutine that returns the data
my %tests = (
  'code'         => 'get_code',
  'status_code'  => 'get_status_code',
);
my $input_data = {};

foreach my $test (sort { lc $a cmp lc $b } keys %tests) {
  my $test_value = $test . '_value';
  $input_data->{$test} = $test_value;
  my $proc = IBEX::Procedures->new($input_data);
  foreach my $input (sort { lc $a cmp lc $b } keys %{$input_data}) {
    my $sub = $tests{$input};
    is($proc->$sub(), $input_data->{$input}, "Expected result for $sub");
  }
}

my $proc = IBEX::Procedures->new($input_data);
is_deeply([$proc->get_effective_times()], [undef, undef], 'Expected result for get_effective_times');

my $low_effective_time = IBEX::Time::timestamp();
$input_data->{'low_effective_time'} = $low_effective_time;
my $proc = IBEX::Procedures->new($input_data);
is_deeply($proc->get_all_fields(), $input_data, 'Expected result for get_all_fields');
is_deeply([$proc->get_effective_times()], [$low_effective_time, undef], 'Expected result for get_effective_times');
isa_ok($proc->get_procedures(), ref [], 'Patient-less IBEX::Procedures get_procedures return');

my $high_effective_time = IBEX::Time::add_minutes(10);
$input_data->{'high_effective_time'} = $high_effective_time;
my $proc = IBEX::Procedures->new($input_data);
is_deeply($proc->get_all_fields(), $input_data, 'Expected result for get_all_fields');
is_deeply([$proc->get_effective_times()], [$low_effective_time, $high_effective_time], 'Expected result for get_effective_times');

delete $input_data->{'low_effective_time'};
my $proc = IBEX::Procedures->new($input_data);
is_deeply($proc->get_all_fields(), $input_data, 'Expected result for get_all_fields');
is_deeply([$proc->get_effective_times()], [undef, $high_effective_time], 'Expected result for get_effective_times');


my $proc = IBEX::Procedures->new({'ibex' => $ibex, 'site' => $site, 'db' => $db});

# Set up a trx entry for the test patient
my %trx = %{$db->select_row("SELECT TOP 1 * FROM trx WHERE site=1")};
my %cpt = (
  'ibex'     => $ibex,
  'site'     => $site,
  'status'   => IBEX::Procedures::ACTIVE_STATUS(),
  'type'     => IBEX::Procedures::TRX_CHARGE_TYPE(),
  'service'  => IBEX::Procedures::TRX_CPT_SERVICE(),
  'cpt'      => '',
  'alienkey' => '',
);
@trx{keys %cpt} = values %cpt;
delete $trx{'trx_id'} if $trx{'trx_id'};
table_insert('trx', \%trx);
my $entries = $db->select_row("SELECT count(*) AS cnt FROM trx WHERE ibex=? AND site=?", $ibex, $site)->{'cnt'};
is($entries, 1, 'Received expected number of trx entries');

# Patient has no trx entries with CPTs - should have no procedures
my $procedures = $proc->get_procedures();
is(@{$procedures}, 0, 'No procedures for patient');

my $original_cpt = $db->select_row("SELECT TOP 1 * FROM cpt");
my %cpt = %{$original_cpt};
$cpt{'name'} = substr($cpt{'name'}, 0, 80);

my $cpt_outbound_sql = "UPDATE cpt SET outbound_procedure=? WHERE code=?";
my $trx_alienkey_sql = "UPDATE trx SET name=?, alienkey=? WHERE ibex=? AND site=?";

$db->execute($cpt_outbound_sql, 'N', $cpt{'code'});
$db->execute($trx_alienkey_sql, $cpt{'name'}, $cpt{'code'}, $ibex, $site);

# Site number not provided to constructor - can't get data
my $proc = IBEX::Procedures->new({'ibex' => $ibex});
my $procedures = $proc->get_procedures();
is(@{$procedures}, 0, 'No procedures without site number');

# Patient has one trx entry with a CPT, but the CPT is not outbound.
my $proc = IBEX::Procedures->new({'ibex' => $ibex});
my $procedures = $proc->get_procedures();
is(@{$procedures}, 0, 'No procedures when procedure is not marked as outbound');

# Store code system information before the test because we're going to erase it.
my $code_system = $db->select_row('SELECT * FROM code_systems WHERE id=?', IBEX::Procedures::CPT());

# Patient has one trx entry with an outbound CPT, but no code system information
delete $IBEX::CodeSystem::Searcher::CACHE->{IBEX::Procedures::CPT()};
$db->execute($cpt_outbound_sql, 'Y', $cpt{'code'});
$db->execute('UPDATE code_systems SET oid=? WHERE id=?', '', IBEX::Procedures::CPT());
my $proc = IBEX::Procedures->new({'ibex' => $ibex, 'site' => $site});
my $procedures = $proc->get_procedures();
is(@{$procedures}, 0, 'No procedures when code system information is missing');

# Patient has one trx entry with an outbound CPT and code system information - should get a procedure
delete $IBEX::CodeSystem::Searcher::CACHE->{IBEX::Procedures::CPT()};
$db->execute('UPDATE code_systems SET oid=? WHERE id=?', $code_system->{'oid'}, IBEX::Procedures::CPT());
my $proc = IBEX::Procedures->new({'ibex' => $ibex, 'site' => $site});
my $procedures = $proc->get_procedures();
is(@{$procedures}, 1, 'One procedure for patient w/o DB handle');
is($procedures->[0]->get_code()->get_display_name(), $original_cpt->{'name'}, 'Got expected procedure display name');

# Repeated calls to get_procedures do not re-fetch the data
$db->execute($trx_alienkey_sql, '', '', $ibex, $site);
my $procedures = $proc->get_procedures();
is(@{$procedures}, 1, 'One procedure for patient when repeated get_procedures() calls are made');

# Make sure these procedures don't have qualifiers
foreach my $p (@{$procedures}) {
  isa_ok($p->get_code()->get_qualifiers(), ref [], 'get_qualifiers() return');
  is(@{$p->get_code()->get_qualifiers()}, 0, 'No qualifiers for procedure');
}

# Add qualifiers
$db->execute($trx_alienkey_sql, $cpt{'name'}, $cpt{'code'}, $ibex, $site);
my $cpt_update_sql = "UPDATE trx SET cpt=? WHERE ibex=? AND site=?";
$org{'hcpcscs'} = $site;
$db->execute("UPDATE org SET hcpcscs=? WHERE site=?", @org{'hcpcscs', 'site'});
my $idx = $db->select_row("SELECT TOP 1 * FROM idx WHERE site=1");
my @qualifiers = (
  {'id' => '1A',   'name' => 'Test Qualifier 1'},
  {'id' => '2B',   'name' => 'Test Qualifier 2'},
  {'id' => '1A2B', 'name' => 'Test Qualifier 3'},
  {'id' => 'A',    'name' => 'Test Qualifier 4'},
  {'id' => '',     'name' => 'Test Qualifier 5'},
);
my %qualifier = (
  'site'   => $site,
  'type'   => IBEX::Procedures::QUALIFIER_IDX_TYPE(),
  'status' => IBEX::Procedures::ACTIVE_STATUS(),
);
foreach my $q (@qualifiers) {
  %IBEX::Procedures::qualifier_cache = ();
  @qualifier{keys %{$q}} = values %{$q};
  table_insert('idx', \%qualifier);
  $db->execute($cpt_update_sql, $cpt{'code'} . $q->{'id'}, $ibex, $site);

  my $proc = IBEX::Procedures->new({'ibex' => $ibex, 'site' => $site, 'db' => $db});
  my $procedures = $proc->get_procedures();
  is(@{$procedures}, 1, 'One procedure for patient');
  foreach my $p (@{$procedures}) {
    my $qualifier_count = (length($q->{'id'}) > 2 ? 3 : $q->{'id'} =~ /\S/ ? 1 : 0);
    my $qualifiers = $p->get_code()->get_qualifiers();
    is(@{$qualifiers}, $qualifier_count, 'Expected number of qualifiers from get_qualifiers()');
    foreach my $q (@{$qualifiers}) {
      my ($match) = (grep { $_->{'id'} eq $q->get_code() } @qualifiers);
      if ($match) {
        is($q->get_display_name(), $match->{'name'}, 'Got expected qualifier display name');
      } else {
        diag("I'm not sure how the '" . $q->get_display_name() . "' qualifier got in here");
      }
    }
  }

  $db->execute($cpt_update_sql, $cpt{'code'} . 'FOO', $ibex, $site);
  my $proc = IBEX::Procedures->new({'ibex' => $ibex, 'site' => $site, 'db' => $db});
  my $procedures = $proc->get_procedures();
  is(@{$procedures}, 1, 'One procedure for patient');
  foreach my $p (@{$procedures}) {
    my $qualifiers = $p->get_code()->get_qualifiers();
    is(@{$qualifiers}, 0, 'No qualifiers for procedure');
  }
}

# Repeat above tests with the CPT coming from an SVC.
$db->execute("DELETE FROM trx WHERE ibex=? AND site=?", $ibex, $site);
my %cpt = (
  'ibex'     => $ibex,
  'site'     => $site,
  'status'   => IBEX::Procedures::ACTIVE_STATUS(),
  'type'     => IBEX::Procedures::TRX_CHARGE_TYPE(),
  'service'  => IBEX::Procedures::TRX_SVC_SERVICE(),
  'cpt'      => $original_cpt->{'code'},
  'alienkey' => '99999',
);
@trx{keys %cpt} = values %cpt;

table_insert('trx', \%trx);
my $entries = $db->select_row("SELECT count(*) AS cnt FROM trx WHERE ibex=? AND site=?", $ibex, $site)->{'cnt'};
is($entries, 1, 'Received expected number of trx entries for svc testing');

my $proc = IBEX::Procedures->new({'ibex' => $ibex, 'site' => $site});
my $procedures = $proc->get_procedures();
is(@{$procedures}, 1, 'One procedure for patient w/o DB handle');
is($procedures->[0]->get_code()->get_display_name(), $original_cpt->{'name'}, 'Got expected procedure display name from svc');

foreach my $q (@qualifiers) {
  %IBEX::Procedures::qualifier_cache = ();
  $db->execute($cpt_update_sql, $original_cpt->{'code'} . $q->{'id'}, $ibex, $site);

  my $proc = IBEX::Procedures->new({'ibex' => $ibex, 'site' => $site, 'db' => $db});
  my $procedures = $proc->get_procedures();
  is(@{$procedures}, 1, 'One procedure for patient from svc');
  foreach my $p (@{$procedures}) {
    my $qualifier_count = (length($q->{'id'}) > 2 ? 3 : $q->{'id'} =~ /\S/ ? 1 : 0);
    my $qualifiers = $p->get_code()->get_qualifiers();
    is(@{$qualifiers}, $qualifier_count, 'Expected number of qualifiers from get_qualifiers() for svc');
  }

  $db->execute($cpt_update_sql, $original_cpt->{'code'} . 'FOO', $ibex, $site);
  my $proc = IBEX::Procedures->new({'ibex' => $ibex, 'site' => $site, 'db' => $db});
  my $procedures = $proc->get_procedures();
  is(@{$procedures}, 1, 'One procedure for patient from svc');
  foreach my $p (@{$procedures}) {
    my $qualifiers = $p->get_code()->get_qualifiers();
    is(@{$qualifiers}, 0, 'No qualifiers for procedure from svc');
  }
}

sub cleanup {
  if ($db) {
    $db->execute("DELETE FROM trx WHERE ibex=? AND site=?", $ibex, $site);
    $db->execute("DELETE FROM idx WHERE type=? AND site=? AND id IN(" . join(',', (('?') x @qualifiers)) . ')', IBEX::Procedures::QUALIFIER_IDX_TYPE(), $site, (map { $_->{'id'} } @qualifiers));
    if ($original_org) {
      $db->execute("UPDATE org SET " . join(', ', map { "$_=?" } keys %{$original_org}) . " WHERE site=?", values %{$original_org}, $original_org->{'site'});
    }
    if ($original_cpt) {
      $db->execute("UPDATE cpt SET " . join(', ', map { "$_=?" } keys %{$original_cpt}) . " WHERE code=?", values %{$original_cpt}, $original_cpt->{'code'});
    }
  }
  my $entries = $db->select_row("SELECT count(*) AS cnt FROM trx WHERE ibex=? AND site=?", $ibex, $site)->{'cnt'};
  is($entries, 0, 'No trx entries remain');
}
