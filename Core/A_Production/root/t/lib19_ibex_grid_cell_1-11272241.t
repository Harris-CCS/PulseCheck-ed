#Tests a specific issue with lib19 IBEX::GRID
#This was in response to a bug ticket
#
#column data that looks like decimals, yet the column is categorized as not number,
#was causing numbers in the cells of that column to be formatted as decmials with sprintf.
#This was a bug in the get_display_value() routine of the IBEX::GRID::CELL object.
#
#Information from the original ticket:
#1-11272241
#force charge report code column to be treated like text. Also, IBEX::GRID was being too optimistic when using sprintf on things that look like numbers... was causing ICD9 codes to go to two digits after the decimal point even if the column was NOT numeric. This could add a zero. Leave it to HealthCare to screw up the meaning of numbers... 192.2 is NOT the same as 192.20... ICD9 codes should really be structred like version numbers 192.2.0. Stupid world health organization.

use Test::More tests => 15;
use TestMethods;

require_ok('lib19.ibx');

$G = IBEX::GRID->new();
#data that looks like numbers (decimals) except one
@DATA = qw(34.67 V345 18.1 67 12.2 13.3);

foreach(@DATA){
	$G->add_row($_);
}

is($G->get_column_type(),$IBEX::GRID::CHAR, "column should be character because one value contains a non-number");

while($G->fetch_row()){
	my $cell = $G->get_row()->get_cell(0)->get_display_value();
	#in the bug, the values that had a decimal would have had a zero appended to the end (sprintf(%.2d) to be formatted like decimal numbers)
	ok($cell !~ /0/, "cell display value does not contain zero $cell");
}

$G = IBEX::GRID->new();
#all number data
@DATA = qw(18.1 12.2 13.3);

foreach(@DATA){
	$G->add_row($_);
}
is($G->get_column_type(),$IBEX::GRID::NUMERIC, "should be numeric type");
while($G->fetch_row()){
	my $cell = $G->get_row()->get_cell(0)->get_display_value();
	ok($cell =~ /0/, "cell display value should contain zero $cell");
}

$G = IBEX::GRID->new();
#all number data
@DATA = qw(18.1 12.2 13.3);

foreach(@DATA){
	$G->add_row($_);
}
$G->set_column_type(0,$IBEX::GRID::CHAR);
while($G->fetch_row()){
	my $cell = $G->get_row()->get_cell(0)->get_display_value();
	ok($cell !~ /0/, "cell display value does not contain zero $cell");
}
