use Test::More tests => 20;
use TestMethods;

require_ok('lib19.ibx');

my $grid = IBEX::GRID->new();

$grid->set_header([qw(real1 real2 calc1 calc2)]);
$grid->add_row(1,2);
$grid->add_calculation_column($IBEX::GRID::SUM, $IBEX::GRID::NUMERIC);
$grid->add_calculation_column($IBEX::GRID::COUNT, $IBEX::GRID::NUMERIC);

is($grid->column_count(),4, "number of columns is correct");
is(${ $grid->{'num_calc_cols'} }, 2, "number of calc columns is correct");


my $row = $grid->fetch_row();

is(${ $row->{'rnum_calc_cols'} },2,"number of calc columns referenced in row is correct");

is($row->get_cell(0)->get_value(),1, "value of cell from get_cell() is correct 0");
is($row->get_cell(0)->get_column(),0, "get_column() of cells from get_cell() matches position that is should be 0");
is($row->get_cell(1)->get_value(),2, "value of cell from get_cell() is correct 1");
is($row->get_cell(1)->get_column(),1, "get_column() of cells from get_cell() matches position that is should be 1");
is($row->get_cell(2)->get_value(),3, "value of cell from get_cell() is correct 2");
is($row->get_cell(2)->get_column(),2, "get_column() of cells from get_cell() matches position that is should be 2");
is($row->get_cell(3)->get_value(),2, "value of cell from get_cell() is correct 3");
is($row->get_cell(3)->get_column(),3, "get_column() of cells from get_cell() matches position that is should be 3");

my @cells = $row->get_cells();
is($cells[0]->get_value(),1, "value of cell from get_cells() is correct 0");
is($cells[0]->get_column(),0, "get_column() of cells from get_cells() matches position that is should be 0");
is($cells[1]->get_value(),2, "value of cell from get_cells() is correct 1");
is($cells[1]->get_column(),1, "get_column() of cells from get_cells() matches position that is should be 1");
is($cells[2]->get_value(),3, "value of cell from get_cells() is correct 2");
is($cells[2]->get_column(),2, "get_column() of cells from get_cells() matches position that is should be 2");
is($cells[3]->get_value(),2, "value of cell from get_cells() is correct 3");
is($cells[3]->get_column(),3, "get_column() of cells from get_cells() matches position that is should be 3");