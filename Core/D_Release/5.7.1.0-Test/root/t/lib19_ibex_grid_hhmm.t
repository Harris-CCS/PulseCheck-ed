#Test for allowing '0' to be a value for an HHMM type column in IBEX::GRID

use Test::More tests => 3;

use TestMethods;

require_ok('lib19.ibx');

my $grid = IBEX::GRID->new();

$grid->set_header('hour_min');
$grid->add_row('2:30');
$grid->add_row(':30');

is($grid->get_column_type(0),$IBEX::GRID::HHMM, "HHMM columns look like HHMM columns");

$grid->add_row(0);

is($grid->get_column_type(0),$IBEX::GRID::HHMM, "HHMM columns still look like HHMM column after addition of literal zero");