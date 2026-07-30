use Test::More tests => 7;
use TestMethods;

require_ok('lib19.ibx');

$GRID = IBEX::GRID->new();
$GRID->set_header([' space1 ', ' space2','space3 ']);
is($GRID->column_name_to_number('space1'), 0, "leading and trailing spaces in column header - no spaces in param");
is($GRID->column_name_to_number('space2'), 1, "leading space in column header - no spaces in param");
is($GRID->column_name_to_number('space3'), 2, "trailing space in column header - no spaces in param");

is($GRID->column_name_to_number(' space1 '), 0, "leading and trailing spaces in column header - spaces in param");
is($GRID->column_name_to_number(' space2'), 1, "leading space in column header - spaces in param");
is($GRID->column_name_to_number('space3 '), 2, "trailing space in column header - spaces in param");
