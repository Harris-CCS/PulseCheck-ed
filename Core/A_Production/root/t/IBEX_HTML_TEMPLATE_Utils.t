# Automated tests for IBEX::HTML::TEMPLATE::Utils
#
# R. Rarey 03/25/2009

use strict;
use Test::More 'no_plan';
use POSIX qw(ceil);

use_ok('IBEX::HTML::TEMPLATE::Utils');

ok(IBEX::HTML::TEMPLATE::Utils::array_to_columns(()),"Success IBEX::HTML::TEMPLATE::Utils::array_to_columns");

# More testing of IBEX::HTML::TEMPLATE::Utils
for(my $c=-5; $c<5; $c+=.01) {
  my $expected = ceil($c);
  $expected = abs($expected) if ($expected == -0);
  is(IBEX::HTML::TEMPLATE::Utils::ceil($c), $expected, "ceil($c) returned expected value");
}

# Invalid type test
my $grid_0 = IBEX::HTML::TEMPLATE::Utils::array_to_columns('A','B');
my $tmpl_grid_0 = IBEX::HTML::TEMPLATE::Utils::array_to_ibex48tmpl('A','B');
ok(ref $grid_0 eq ref [] && @{$grid_0} == 0, "Did not create columns array with invalid parameters");
ok(ref $tmpl_grid_0 eq ref {}, "Got correct return type from array_to_ibex48tmpl");
is_deeply($tmpl_grid_0, {'SUBSECTION_CELLS' => $grid_0}, "array_to_ibex48tmpl structure is correct");

# Valid type, no number of columns specified (should default to 4)
my $grid_1 = IBEX::HTML::TEMPLATE::Utils::array_to_columns(['A'..'Z']);
my $tmpl_grid_1 = IBEX::HTML::TEMPLATE::Utils::array_to_ibex48tmpl(['A'..'Z']);
my $results_1 = [
  ['A','H','O','V'], ['B','I','P','W'],   ['C','J','Q','X'],  ['D','K','R','Y'],
  ['E','L','S','Z'], ['F','M','T',undef], ['G','N','U',undef]
];
is_deeply($grid_1, $results_1, "Got expected structure from array_to_columns without number of columns specified");
is_deeply($tmpl_grid_1, _tmpl_return($results_1), "array_to_ibex48tmpl structure is correct");

# Valid type, even number of columns
my $grid_2 = IBEX::HTML::TEMPLATE::Utils::array_to_columns(['A'..'Z'], 6);
my $tmpl_grid_2 = IBEX::HTML::TEMPLATE::Utils::array_to_ibex48tmpl(['A'..'Z'], 6);
my $results_2 = [
  ['A','F','K','P','U','Z'],   ['B','G','L','Q','V',undef],
  ['C','H','M','R','W',undef], ['D','I','N','S','X',undef],
  ['E','J','O','T','Y',undef]
];
is_deeply($grid_2, $results_2, "Got expected structure from array_to_columns with even number of columns specified");
is_deeply($tmpl_grid_2, _tmpl_return($results_2), "array_to_ibex48tmpl structure is correct");

# Valid type, odd number of columns
my $grid_3 = IBEX::HTML::TEMPLATE::Utils::array_to_columns(['A'..'Z'], 3);
my $tmpl_grid_3 = IBEX::HTML::TEMPLATE::Utils::array_to_ibex48tmpl(['A'..'Z'], 3);
my $results_3 = [
  ['A','J','S'], ['B','K','T'], ['C','L','U'], ['D','M','V'],
  ['E','N','W'], ['F','O','X'], ['G','P','Y'], ['H','Q','Z'],
  ['I','R',undef]
];
is_deeply($grid_3, $results_3, "Got expected structure from array_to_columns with odd number of columns specified");
is_deeply($tmpl_grid_3, _tmpl_return($results_3), "array_to_ibex48tmpl structure is correct");

# Valid type, 1 column
my $grid_4 = IBEX::HTML::TEMPLATE::Utils::array_to_columns(['A'..'Z'], 1);
my $tmpl_grid_4 = IBEX::HTML::TEMPLATE::Utils::array_to_ibex48tmpl(['A'..'Z'], 1);
my $results_4 = [
  ['A'], ['B'], ['C'], ['D'], ['E'], ['F'], ['G'], ['H'], ['I'], ['J'],
  ['K'], ['L'], ['M'], ['N'], ['O'], ['P'], ['Q'], ['R'], ['S'], ['T'],
  ['U'], ['V'], ['W'], ['X'], ['Y'], ['Z']
];
is_deeply($grid_4, $results_4, "Got expected structure from array_to_columns with 1 column specified");
is_deeply($tmpl_grid_4, _tmpl_return($results_4), "array_to_ibex48tmpl structure is correct");

# Valid type, 0 failover to 4
my $grid_5 = IBEX::HTML::TEMPLATE::Utils::array_to_columns(['A'..'Z'], 0);
my $tmpl_grid_5 = IBEX::HTML::TEMPLATE::Utils::array_to_ibex48tmpl(['A'..'Z'], 0);
is_deeply($grid_5, $results_1, "Got expected structure from array_to_columns with 0 columns specified");
is_deeply($tmpl_grid_5, _tmpl_return($results_1), "array_to_ibex48tmpl structure is correct");

sub _tmpl_return {
  return {SUBSECTION_CELLS => [map { {SUBSECTION_ROW => $_} } @{$_[0]}]};
}