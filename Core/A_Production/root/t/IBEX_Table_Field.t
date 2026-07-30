use strict;

use Test::More qw/no_plan/;
use Test::Exception;
use TestMethods;
use IBEX::DB;

my $db = IBEX::DB->create();
my $site = get_test_site();

use_ok('IBEX::Table::Field');

my $table = test_object('IBEX::Table::Field');
