use strict;

use Test::More qw/no_plan/;

use_ok('IBEX::CodeSystem::Searcher');
use_ok('IBEX::Problem');
use_ok('IBEX::Problem::Episode');
use_ok('TestMethods');
use_ok('Test::Exception');

use constant {
  PROBLEM_NAME => 'fake problem name',
  PROBLEM_DISPLAY => 'fake problem name display',
  PROBLEM_CODE => '123.4',
  PROBLEM_CODE_SYSTEM => 1,
};

my %default_problem_info = ('problem_name' => PROBLEM_NAME, 
                            'problem_code' => PROBLEM_CODE, 
                            'problem_display' => PROBLEM_DISPLAY,
                            'problem_code_system' => PROBLEM_CODE_SYSTEM,);

my $problem = test_object('IBEX::Problem', \%default_problem_info);

is($problem->get_code(), PROBLEM_CODE, 'problem code was properly set');
is($problem->get_display(), PROBLEM_DISPLAY, 'problem display was properly set');
is($problem->get_name(), PROBLEM_NAME, 'problem name was properly set');
is($problem->get_code_system(), PROBLEM_CODE_SYSTEM, 'problem code system was properly set');
is(scalar($problem->get_episodes()), 0, 'Empty problem has no episodes');

dies_ok(sub { IBEX::Problem->new() }, 'Creating a new problem without a name dies');

my $episode = IBEX::Problem::Episode->new(\%default_problem_info);

is($episode, $problem->add_episode($episode), 'adding an episode returns the episode');
my @episodes = $problem->get_episodes();
is(@episodes, 1, 'only one episode was added' );
is($episode, $episodes[0], 'episode added is in get_episodes');

ok($episode = $problem->add_episode(\%default_problem_info), 'Can add an episode with a hash ref');
is(ref $episode, 'IBEX::Problem::Episode', 'adding a hash ref episode returns an IBEX::Problem::Episode object');
@episodes = $problem->get_episodes();
is(2, @episodes, 'problem has two episodes' );
is($episode, $episodes[1], 'hash ref episode added is in get_episodes');

## cheat a little and access the properties directly
delete $problem->{'problem_code_system'};
ok(!$problem->get_code_system_oid(), 'Cannot get code_system_oid when the problem_code_system is missing');
$problem->{'problem_code_system'} = PROBLEM_CODE_SYSTEM;
my $oid = IBEX::CodeSystem::Searcher::find_by_id(PROBLEM_CODE_SYSTEM)->get_oid();
is($problem->get_code_system_oid(), $oid, 'code_system_oid is properly retrieved when it had not been set');
delete $problem->{'problem_code_system'};
is($problem->get_code_system_oid(), $oid, 'code_system_oid is properly retrieved when it had been set (even if problem_code_system went missing)');

lives_ok(sub { IBEX::Problem->new({'problem_name' => PROBLEM_NAME, 'problem_code' => PROBLEM_CODE, 'problem_code_system' => PROBLEM_CODE_SYSTEM}); }, 'Creating a new problem without a display lives');