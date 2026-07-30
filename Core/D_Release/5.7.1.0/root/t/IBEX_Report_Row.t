# Automated tests for IBEX::Report::Row
#
# R. Rarey 03/31/09

use strict qw(vars subs);
use Test::More 'no_plan';
use_ok('IBEX::Report');
use_ok('IBEX::Report::Row');
use_ok('IBEX::Report::Cell');
use_ok('IBEX::DB');
use_ok('IBEX::HTML::TEMPLATE::Utils');
use_ok('Data::Dumper');

my $header_row = IBEX::Report::Row->new({'cell_values' => ['Column 1', 'Column 2', 'Column 3', 'Column 4', 'Column 5', 'Column 6', 'Column', 'Column'], 'cell_types' => undef, 'hidden_cells' => undef, 'is_footer' => 0, 'final_rows' => undef, 'header_row' => undef});
my $row = IBEX::Report::Row->new({'cell_values' => [1,2,3,4,5,6,7,8], 'cell_types' => undef, 'hidden_cells' => undef, 'is_footer' => 0, 'final_rows' => undef, 'header_row' => $header_row});
my $empty_row = IBEX::Report::Row->new({'cell_values' => [], 'cell_types' => undef, 'hidden_cells' => undef, 'is_footer' => 0, 'final_rows' => undef, 'header_row' => undef});

my $i = 1;
foreach($row->get_cells()) {
  $_->{'name'} = 'Column ' . $i++;
  $_->{'name'} = 'Column' if ($i > 7);
}

my $ret = $row->get_cell(100);
isa_ok($ret, 'IBEX::Report::Cell', 'Got new cell back when it did not exist');
$ret = $row->get_cell(1);
isa_ok($ret, 'IBEX::Report::Cell', 'Got cell back when it did exist');
is($ret->{'name'}, ($row->get_cells())[1]->{'name'}, 'Cell name appears correct');

# Test count
is($row->count(), 8, 'Correct column count retrieved');
is($empty_row->count(), 0, 'Correct column count retrieved');

# Test reset_calculated
$row->{'calculated_values'} = [1,2,3];
$row->reset_calculated();
is($row->{'calculated_values'}, undef, 'Calculated values reset correctly');

# Test display rows
my $drow_title = "This is a display row";
$row->add_display_row($drow_title);
isa_ok($row->{'display_rows'}, ref [], 'Display rows structure is correct');
ok(@{$row->{'display_rows'}} == 1, 'One display row is present');
is($row->{'display_rows'}->[0], $drow_title, 'Display row value is correct');
my @drows = $row->get_display_rows();
ok(@drows == 1, 'One display row retrieved');
is($drows[0], $drow_title, 'Display row value is correct');

# Test row class
my $class = 'GRID';
$row->set_class($class);
is($row->{'class'}, $class, 'Row class was set properly');
is($row->get_class(), $row->{'class'}, 'Row class was retrieved properly');
is($row->get_class(), $class, 'Row class was retrieved properly');

# Test row weight
is($row->{'weight'}, 1, 'Default weight of 1 was set on row');
$row->{'weight'} = undef;
$row->set_weight(-10);
is($row->{'weight'}, undef, 'Row weight was not set when invalid weight provided');
$row->set_weight(0);
is($row->{'weight'}, undef, 'Row weight was not set when invalid weight provided');
$row->set_weight(1.2);
is($row->{'weight'}, undef, 'Row weight was not set when invalid weight provided');
$row->set_weight(2);
is($row->{'weight'}, 2, 'Row weight was set when valid weight provided');

# Test adding calculation cells
foreach my $calc (0, ' ', undef, keys(%{IBEX::Report::VALID_CALCS()})) {
  foreach my $type (0, ' ', undef, keys(%{IBEX::Report::VALID_TYPES()})) {
    my $good = 1;
    if (IBEX::Report::valid_calc($calc) && IBEX::Report::valid_type($type)) {
      $good = ($type eq IBEX::Report::CHAR() && $calc ne IBEX::Report::COUNT()) ? 0 : 1;
    } else {
      $good = 0;
    }
    my $pre_calcs = [@{$row->{'calc'}}];
    my $ret = $row->add_calculation_cell($calc, $type);
    my $post_calcs = [@{$row->{'calc'}}];
    if ($good) {
      my $res = @{$post_calcs}[-1];
      is($res->{'calc_type'}, $calc, 'Calculation type added properly');
      is($res->{'col_type'}, $type, 'Column type added properly');
      ok($ret, 'Got true return value');
    } else {
      is_deeply($pre_calcs, $post_calcs, 'Calc attribute did not change when adding invalid calc cell');
      ok(!$ret, 'Got false return value');
    }
  }
}

my @visible_cells = $row->get_cells();
$row->reset_calculated();
$row->{'is_hidden'} = 1;
my @hidden_cells = $row->get_cells();
$row->{'is_hidden'} = 0;
is_deeply(\@visible_cells, \@hidden_cells, 'Got same cell results when row is hidden');

# Test getting cells by name
foreach ( $row->get_cells() ) {
  next if ($_->get_name() eq 'Column');
  is($row->get_cell_by_name($_->get_name()), $_, 'Got correct cell from get_cell_by_name');
  my @list = $row->get_cell_by_name($_->get_name());
  is($list[0]->get_name(), $_->get_name(), 'Got correctly named cell in list');
}
is($row->get_cell_by_name('This name does not exist'), undef, 'Got undef cell when cell name does not exist');
my @list = $row->get_cell_by_name('Column');
ok(@list==2, 'Got multiple cells back when requesting a list and multiple columns with the same name');
is($list[0]->get_name(), 'Column', 'Got correct column name in multi-column request');
is($list[1]->get_name(), 'Column', 'Got correct column name in multi-column request');

# Test series_calc
ok(!IBEX::Report::Row::series_calc('A'), 'False return when values not provided');
ok(!IBEX::Report::Row::series_calc('BFS', 1), 'False return when invalid calculation type provided');
is(IBEX::Report::Row::series_calc(IBEX::Report::COUNT(), 1), 1, 'Got scalar value return when doing value count');

foreach my $args (
  [1, 2, 3, 4, 5],
  [1, 1, 1, 1],
  [0],
  [1, 2, 2, 2, 5, 5, 10],
  [103, 1234901324, 12348123, 12384123, 41267, 13, 391, 9, 0, 0, 1],
  [-123, -324, -65, -1283, -1],
  [0, 0, 0, 0],
  [1],
  [5, 9, 0, 1],
  [4, 10, 894],
  [rand(100), rand(100), rand(100)],
  [10, 0, 100],
  [''],
) {
  my @vals = @{$args};
  my ($sum, $avg_count, $max, $min) = (0, 0, undef, undef);
  my %vals;
  foreach(@vals) {
    if (length($_) > 0) {
      $sum += $_;
      $avg_count++;
    }
    $vals{$_}++;
    $max = $_ if ($_ >= $max || !defined $max);
    $min = $_ if ($_ <= $min || !defined $min);
  }
  my $val_list = join(',',@vals);

  is(IBEX::Report::Row::series_calc(IBEX::Report::SUM(), @vals), $sum, 'Correct sum from ' . $val_list);
  is(IBEX::Report::Row::series_calc(IBEX::Report::MAX(), @vals), $max, 'Correct maximum from ' . $val_list);
  is(IBEX::Report::Row::series_calc(IBEX::Report::MIN(), @vals), $min, 'Correct minimum from ' . $val_list);

  if ($avg_count) {
    my $average = sprintf(IBEX::Report::FLOAT_FORMAT(), ($sum / $avg_count));
    is(IBEX::Report::Row::series_calc(IBEX::Report::AVERAGE(), @vals), $average, 'Correct, formatted average from ' . $val_list);

    my $median;
    my @sorted_vals = sort { $a <=> $b } @vals;
    my $sorted_val_list = join(',', @sorted_vals);
    my $middle = IBEX::HTML::TEMPLATE::Utils::ceil((scalar @sorted_vals - 1) / 2);
    # Median check - odd number of values
    if (@sorted_vals % 2) {
      $middle = 0 if ($avg_count == 1);
      is(IBEX::Report::Row::series_calc(IBEX::Report::MEDIAN(), @vals), $sorted_vals[$middle], 'Correct median from ' . $sorted_val_list);

    # Median check - even number of values
    } else {
      my $average = ($sorted_vals[$middle - 1] + $sorted_vals[$middle]) / 2;
      is(IBEX::Report::Row::series_calc(IBEX::Report::MEDIAN(), @vals), $average, 'Correct median from ' . $sorted_val_list);
    }
  }

  my @sorted_vals = sort { $vals{$b} <=> $vals{$a} } keys (%vals);
  my @mode_list = ($sorted_vals[0]);
  if (@sorted_vals > 1) {
    my $pos = 1;
    while($vals{$sorted_vals[$pos]} == $vals{$mode_list[0]}) {
      push(@mode_list, $sorted_vals[$pos]);
      $pos++;
    }
  }
  my $mode = join(';', sort { $a <=> $b } @mode_list);
  my $got_mode = join(';', sort { $a <=> $b } split(';', IBEX::Report::Row::series_calc(IBEX::Report::MODE(), @vals)));
  is($got_mode, $mode, 'Correct mode from ' . $val_list);
}
is(IBEX::Report::Row::series_calc(IBEX::Report::AVERAGE(), ''), 0, 'Got unformatted 0 average when expected');

$row->reset_calculated();
my $type = IBEX::Report::NUMERIC();
foreach(@{$row->{'values'}}) {
  $_->{'type'} = \$type;
  $_->set_calculation(IBEX::Report::COUNT());
}
my $pos = 0;
my @expected = ('1', '2', '3', '4', '5', '6', '7', '8', '36', '8', '4.500', '4.5', '8', '6;3;7;2;8;4;1;5', '1');
foreach($row->get_cells()) {
  is($_->get_value(), $expected[$pos], "Set new cell at $pos correctly");
  $pos++;
}

# Now including hidden cells
$row->reset_calculated();
my $pos = 0;
$row->{'hidden_cells'}->[0] = $row->{'values'}->[0];
$row->{'values'}->[0]->{'hide'} = \1;
my @expected = ('1', '2', '3', '4', '5', '6', '7', '8', '35', '8', '5.000', '5', '7', '6;3;7;2;8;4;5', '2');
foreach($row->get_cells(1)) {
  is($_->get_value(), $expected[$pos], "Set new cell at $pos correctly");
  $pos++;
}

# Test _set_cells
my @new_vals = (10,20,30,40,50,60,70,80,90,100,110);
$pos = 0;
$row = IBEX::Report::Row->new({'cell_values' => [1,2,3,4,5,6,7,8], 'cell_types' => undef, 'hidden_cells' => undef, 'is_footer' => 0, 'final_rows' => undef, 'header' => $header_row});
$row->_set_cells(\@new_vals);
foreach($row->get_cells()) {
  is($_->get_value(), $new_vals[$pos], 'Set new cell correctly');
  $pos++;
}
$row->reset_calculated();
is($row->count(), scalar @new_vals, 'Cell count is correct');