# Simple tests for lib56. It is a backwards-compatibility module
# that just calls new routines in IBEX::Results, so real testing
# is done by that test script.

use Test::More 'no_plan';
use Test::Exception;
use TestMethods;
use_ok('lib56');

lives_ok(sub {IBEX::RESULTS::results_file()}, 'results_file() can be called');
lives_ok(sub {IBEX::RESULTS::pchart()}, 'pchart() can be called');