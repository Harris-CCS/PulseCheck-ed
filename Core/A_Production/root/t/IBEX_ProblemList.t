use strict;

use Test::More qw/no_plan/;
use Test::Exception;

use_ok('IBEX::DB');
use_ok('IBEX::Patient');
use_ok('TestMethods');
use_ok('IBEX::Problem::Episode');
use_ok('IBEX::Time');
use_ok('IBEX::EMR');
use_ok('IBEX::Drs');
use_ok('IBEX::Org');
use_ok('IBEX::OrgOptions');
use_ok('IBEX::Codes');

my $SITE = get_test_site(255);
my $ORG = IBEX::Org->new($SITE);
my $OPTS = $ORG->org_options();
my $DB = IBEX::DB->allocate();
my $CODES = IBEX::Codes::get_idx_codes( $DB, '', 'PL', $ORG->get_field('problemlistcs'));
if (!@{$CODES}) {
  $CODES = IBEX::Codes::get_idx_codes( $DB, '', 'PL', 1);
}
if (!ok(@{$CODES}, 'Found status codes')) {
  exit;
}

if ($OPTS->get_option( IBEX::OrgOptions::PROBLEM_LIST() ) ne IBEX::OrgOptions::YES()) {
  set_field( 'org', "site='$SITE'", 'opts', IBEX::OrgOptions::YES(), IBEX::OrgOptions::PROBLEM_LIST() );
}

dies_ok(sub { IBEX::ProblemList->new() }, 'Cannot create a ProblemList without a patient');
dies_ok(sub { IBEX::ProblemList->new({'patient' => 'this is not a real patient'}) }, 'Cannot create a ProblemList with an invalid patient object');

my $USER = get_test_user($SITE);
my $DRS = IBEX::Drs->new($USER);

my $ct = 0;
my $medrec = 'test_pl_';
while ($DB->select_row('SELECT ibex FROM pat WHERE medrec=?',$medrec.$ct)->{'ibex'}) {
  $ct++;
}
$medrec .= $ct;

my $patient = get_test_patient({'site'=>$SITE,'fname'=>'Test','lname'=>'ProblemList','medrec'=>$medrec});
my $ibex = $patient->ibex();

if (!ok($ibex, 'Testing on '.$patient->get_name().' with ibex:'.$ibex)) {
  diag('Problem creating a test patient');
  exit;
}

# check that ProblemList can take a hash with ibex
my $problem_list = test_object('IBEX::ProblemList', 'patient'=>$ibex);
# check that ProblemList can take a hashref with patient and db
$problem_list = test_object('IBEX::ProblemList', {'patient'=>$patient, 'db'=>$DB});

ok(!$problem_list->get_problems(), 'Problem List starts out empty');
add_random_episode($ibex);
lives_ok {$problem_list->reload_problems()} 'reload Problem List';
ok($problem_list->get_problems(), 'Problem List has an entry');

remove_all_episodes($ibex);

sub add_random_episode {
  my $ibex = shift;
  my $data = {};
  my $sql = 'SELECT dxs.name AS problem_display, dxs.code AS problem_code, code_systems.oid AS problem_code_system, icd.name AS problem_name FROM dxs, icd, code_systems WHERE dxs.code = icd.code AND icd.status = \'A\' AND icd.code_system = code_systems.id AND dxs.name LIKE ?';
  my $loops = 1000;
  while (!keys %{$data} && $loops--) {
    $data = $DB->select_row($sql, get_random_letter().'%'.get_random_letter().'%'.get_random_letter());
  }
  unless (keys(%{$data})) {
    diag('Can not find a random problem');
    exit;
  }
  $data->{'ibex'} = $ibex;
  $data->{'modify_user'} = $USER;
  $data->{'entered_by'} = $DRS->get_name();
  my $status = get_random_status();
  @{$data}{keys %{$status}} = values %{$status};
  my $episode = IBEX::Problem::Episode->new($data);
  $episode->save();
}

sub get_random_status {
  my $status = $CODES->[rand @{$CODES}];
  return {'status_code'=>$status->{'id'},'status_display'=>$status->{'name'}};
}

sub get_random_letter {
  return ('A'..'Z')[rand 26];
}

sub remove_all_episodes {
  my $ibex = shift;

  if (!ok($DB->execute('DELETE FROM problem_episode WHERE ibex=?',$ibex), 'Deleting fake episodes for ibex:'.$ibex)) {
    diag('Could not delete from problem_episode');
  }
  if (!ok($DB->execute('DELETE FROM problem_episode_history WHERE ibex=?',$ibex), 'Deleting fake episode history for ibex:'.$ibex)) {
    diag('Could not delete from problem_episode_history');
  }
  return;
}
