use strict;

use Test::More qw(no_plan);
use TestMethods;

use_ok('IBEX::Report');
use_ok('IBEX::Report::Cell');
use_ok('IBEX::Report::Row');

require_ok('lib20.ibx');

is(IBEX::Report::Cell::age_convert('2 Y'), IBEX::Age::daysold(2, 'Y'), 'Age properly converted with valid arguments');
is(IBEX::Report::Cell::age_convert('2'), IBEX::Age::daysold(2), 'Age properly converted with no age units');
is(IBEX::Report::Cell::age_convert('J Y'), IBEX::Age::daysold('J'), 'Age not converted with invalid values');

my $value  = 'Test Value String';
my $column = 0;
my $type = [IBEX::Report::CHAR()];
my $hide = [0];
my $is_footer = 1;
my $name = 'String name';
my $weight = 4;
my $join_str = ', ';
my $description = 'test cell';
my $html_prefix = '<input name="ibex" type="radio" value="19830331223300">';
my $class = 'ugly';
my $href = 'http://www.picis.com';
my $suffix = '<SPAN CLASS="bookmark">&#223;</SPAN>';

my $cell = IBEX::Report::Cell->new($value, $column, $type, $hide, $is_footer, undef, $name, $weight, $join_str);
isa_ok($cell, 'IBEX::Report::Cell');

is($cell->get_column(), $column, 'Column position is correct');
is($cell->get_name(), $name, 'Name is properly set');
is($cell->get_value(), $value, 'Value properly set');

$value .= ' new';
ok($cell->set_value($value), 'Set new value');
is($cell->get_value(), $value, 'Value properly updated');
is($cell->get_value(1), $value, 'Extracted value is correct');

ok(!$cell->set_value({'value' => 1}), 'Could not set value to hash reference');

is($cell->is_hidden(), $hide->[$column], 'hidden attribute set properly');
$hide->[$column] = 1;
is($cell->is_hidden(), $hide->[$column], 'hidden attribute updated properly');

$cell->set_description($description);
is($cell->get_description(), $description, 'Description properly set');

is($cell->get_weight(), 1, 'Cell weight is 1 when a non-ref is used');

$cell = IBEX::Report::Cell->new($value, $column, $type, $hide, $is_footer, undef, $name, \$weight, $join_str );

is($cell->get_weight(), $weight, 'Weight properly set');
$weight = 2;
is($cell->get_weight(), $weight, 'Weight properly updated');
$weight = '';
is($cell->get_weight(), 1, 'Cell weight is 1 when no value is set');
$weight = 2.5;
is($cell->get_weight(), 1, 'Cell weight is 1 when no non-integer is used');
$weight = -2;
is($cell->get_weight(), 1, 'Cell weight is 1 when negative number is used');
my @rows = (
	IBEX::Report::Row->new({'cell_values' => [0,1,2,3,4], 'cell_types' => undef, 'hidden_cells' => undef, 'is_footer' => 0, 'final_rows' => undef, 'header' => undef}),
	IBEX::Report::Row->new({'cell_values' => [1,2,3,4,5], 'cell_types' => undef, 'hidden_cells' => undef, 'is_footer' => 0, 'final_rows' => undef, 'header' => undef}),
);
$cell->{'final_rows'} = \@rows;
my @expected = ('2', '1', '1.000', '0.5', '1', '0', '1;0');
foreach (IBEX::Report::CHAR(), IBEX::Report::AGE(), IBEX::Report::DATE()) {
  $type->[0] = $_;

  $cell->set_calculation('junk');
  is($cell->get_calculation, undef, "Footer has no (invalid) calculation with type: ${$cell->{'type'}}");

  ##Regardless of column type, COUNT is a valid footer calculation
  $cell->set_calculation(IBEX::Report::COUNT());
  is($cell->get_calculation, IBEX::Report::COUNT(), "Footer has no (valid) calculation with type: ${$cell->{'type'}}");
  undef $cell->{'calc'};##The calc field needs to be reset, and Cell.pm doesn't do it (it has no reason to)

  foreach (IBEX::Report::SUM(), IBEX::Report::AVERAGE(), IBEX::Report::MEDIAN(), IBEX::Report::MAX(), IBEX::Report::MIN(), IBEX::Report::MODE()) {
    $cell->set_calculation($_);
    isnt($cell->get_calculation, $_, "Footer has no (valid) calculation with type: ${$cell->{'type'}}");
    is($cell->get_value(), $value, 'Calculated value is correct');
    undef $cell->{'calc'};##The calc field needs to be reset, and Cell.pm doesn't do it (it has no reason to)
  }
}

foreach (IBEX::Report::NUMERIC(), IBEX::Report::CURRENCY(), IBEX::Report::HHMM()) {
  $type->[0] = $_;
	my $pos = 0;
  foreach (IBEX::Report::COUNT(), IBEX::Report::SUM(), IBEX::Report::AVERAGE(), IBEX::Report::MEDIAN(), IBEX::Report::MAX(), IBEX::Report::MIN(), IBEX::Report::MODE()) {
    $cell->set_calculation($_);
    is($cell->get_calculation, $_, "Footer has (valid) calculation with type: ${$cell->{'type'}}");
   	is($cell->get_value(), $expected[$pos], 'Calculated value is correct');
    undef $cell->{'calc'};##The calc field needs to be reset, and Cell.pm doesn't do it (it has no reason to)
  	$pos++;
  }
}
$cell->set_field('is_footer', 0);
$cell->set_calculation('junk');
is($cell->get_calculation, undef, 'Non-footer has no (invalid) calculation');
$cell->set_calculation(IBEX::Report::COUNT());
is($cell->get_calculation, undef, 'Non-footer has no (valid) calculation');

is($cell->get_html_prefix(), undef, 'HTML prefix properly empty');
$cell->set_html_prefix($html_prefix);
is($cell->get_html_prefix(), $html_prefix, 'HTML prefix properly set and returned');
is(IBEX::Report::Cell::strip_html($html_prefix), 'ibex', 'HTML properly stripped');

$html_prefix = '<input name="" type="radio" value="19830331223300">';
$cell->set_html_prefix($html_prefix);
is($cell->get_html_prefix(), $html_prefix, 'HTML prefix properly set and returned');
is(IBEX::Report::Cell::strip_html($html_prefix), '', 'HTML properly stripped with blank name');

$html_prefix = '<input name=ibex type="radio" value="19830331223300">';
$cell->set_html_prefix($html_prefix);
is($cell->get_html_prefix(), $html_prefix, 'HTML prefix properly set and returned');
is(IBEX::Report::Cell::strip_html($html_prefix), 'ibex', 'HTML properly stripped with non-quoted name');

$html_prefix = '<input name="ibex" type="radio" value="19830331223300">';
$cell->set_html_prefix($html_prefix);
is($cell->get_html_prefix(), $html_prefix, 'HTML prefix properly set and returned');
is(IBEX::Report::Cell::strip_html($html_prefix), 'ibex', 'HTML properly stripped with non-quoted name');

$cell->set_html_prefix($html_prefix);
is($cell->get_html_prefix(), $html_prefix, 'HTML prefix properly set and returned');
is(IBEX::Report::Cell::strip_html({'value' => $html_prefix}), 'ibex', 'HTML properly stripped with non-quoted name');

$html_prefix = '<input name="ibex>';
$cell->set_html_prefix($html_prefix);
is($cell->get_html_prefix(), $html_prefix, 'HTML prefix properly set and returned');
is(IBEX::Report::Cell::strip_html($html_prefix), $html_prefix, 'HTML properly stripped with non-quoted name');

$html_prefix = '<input name=ibex';
$cell->set_html_prefix($html_prefix);
is($cell->get_html_prefix(), $html_prefix, 'HTML prefix properly set and returned');
is(IBEX::Report::Cell::strip_html($html_prefix), $html_prefix, 'HTML properly stripped with non-quoted name');

$html_prefix = '<input name= ibex type="radio" value="19830331223300">';
$cell->set_html_prefix($html_prefix);
is($cell->get_html_prefix(), $html_prefix, 'HTML prefix properly set and returned');
is(IBEX::Report::Cell::strip_html($html_prefix), 'ibex', 'HTML properly stripped with non-quoted name');

$html_prefix = '<input id="ibex" type="radio" value="19830331223300">';
$cell->set_html_prefix($html_prefix);
is($cell->get_html_prefix(), $html_prefix, 'HTML prefix properly set and returned');
is(IBEX::Report::Cell::strip_html($html_prefix), $html_prefix, 'HTML properly stripped with no name');

is($cell->get_html_class(), undef, 'HTML class properly empty');
$cell->set_html_class($class);
is($cell->get_html_class(), $class, 'HTML class properly set and stored');

is($cell->get_html_href(), undef, 'HTML href properly empty');
$cell->set_html_href($href);
is($cell->get_html_href(), $href, 'HTML href properly set and stored');

is($cell->get_suffix(), undef, 'HTML suffix properly empty');
$cell->set_suffix($suffix);
is($cell->get_suffix(), $suffix, 'HTML suffix properly set');

foreach (IBEX::Report::NUMERIC(), IBEX::Report::CURRENCY(), IBEX::Report::HHMM(), IBEX::Report::CHAR(), IBEX::Report::AGE(), IBEX::Report::DATE(), IBEX::Report::SUB_TOTAL(), IBEX::Report::CHECKBOX(), IBEX::Report::AND_OR_SELECT()) {
  $cell->set_type($_);
  is($cell->get_type(), $_, "Cell type $_ set");
  $type->[0] = $_;

  if ($_ eq IBEX::Report::CHECKBOX()) {
    like($cell->get_display_value, qr/<input.+type\s*=\s*['"]?checkbox['"].+checked/i, "$_ display represents a checked checkbox");
    is($cell->get_display_value(1), 'Yes', "$_ display represents checked");
  } else {
    is($cell->get_display_value(), $value . $suffix, "$_ display matches set string value + suffix");
    is($cell->get_display_value(1), $value, "$_ display suppresses suffix");
  }
  unless ($_ eq IBEX::Report::SUB_TOTAL() || $_ eq IBEX::Report::CHECKBOX()) {
    $cell->set_value('');
    is($cell->get_display_value(1), '', 'Empty value properly displayed');
  }

  if ($_ eq IBEX::Report::DATE()) {
    is($cell->get_eval_value(), '', 'Blank date properly returned for eval');

    my $date = '20090204135845';
    $cell->set_value($date);
    is($cell->get_display_value(1), IBEX::Time::date2str($date, undef, 1), 'Date/time string with seconds properly displays');
    is($cell->get_eval_value(), $date, 'Date/time string with seconds properly returns for eval');

    $date = '200902041358';
    $cell->set_value($date);
    is($cell->get_display_value(1), IBEX::Time::date2str($date), 'Date/time string without seconds properly displays');
    is($cell->get_eval_value(), $date . '00', 'Date/time string without seconds properly converts for eval');


    $date = '20090204';
    $cell->set_value($date);
    is($cell->get_display_value(1), IBEX::Time::date2str($date, undef, 1), 'Date/time string with only yyyymmdd properly displays');
    is($cell->get_eval_value(), $date . '000000', 'Date/time string with only yyyymmdd properly converts for eval');
    is($cell->get_eval_value(1), $date, 'Date/time string with only yyyymmdd properly converts for eval with no trailing zeroes');
  }
  elsif ($_ eq IBEX::Report::CURRENCY()) {
    my $cash = 15;
    $cell->set_value($cash);
    is($cell->get_display_value(1), IBEX::localeconv::currency_from_value($cash), 'Integer currency value displays');

    $cash = -15;
    $cell->set_value($cash);
    is($cell->get_display_value(1), IBEX::localeconv::currency_from_value($cash), 'Negative integer currency value displays');

    $cash = 15.2;
    $cell->set_value($cash);
    is($cell->get_display_value(1), IBEX::localeconv::currency_from_value($cash), 'Decimal currency value displays');

    $cash = 15.2567765467;
    $cell->set_value($cash);
    is($cell->get_display_value(1), IBEX::localeconv::currency_from_value($cash), 'Floating currency value displays');
  }
  elsif ($_ eq IBEX::Report::NUMERIC()) {
    my $num = 5;
    $cell->set_value($num);
    is($cell->get_display_value(1), $num, 'Integer numeric value displays');

    my $num = 'five.one';
    $cell->set_value($num);
    is($cell->get_display_value(1), $num, 'String numeric value displays');

    $num = 5.1;
    $cell->set_value($num);
    is($cell->get_display_value(1), sprintf(IBEX::Report::FLOAT_FORMAT(), $num), 'Decminal numeric value displays');
  }
  elsif ($_ eq IBEX::Report::AGE()){
    my $age = '2Y';
    $cell->set_value($age);
    is($cell->get_display_value(1), $age, 'Age is properly displayed');
    is($cell->get_eval_value(), IBEX::Report::Cell::age_convert($age), 'Age properly converted for eval');
  }
  elsif ($_ eq IBEX::Report::HHMM()) {
    my $time = '4:15';
    $cell->set_value($time);
    is($cell->get_display_value(1), $time, 'Time is properly displayed');
    is($cell->get_eval_value(), '255', 'Age properly converted for eval');
  }
  elsif ($_ eq IBEX::Report::SUB_TOTAL()) {
    is($cell->get_sub_total(), undef, 'sub_total is properly empty');
    $cell->set_sub_total(IBEX::Report::SUB_TOTAL());
    ok($cell->get_sub_total() == IBEX::Report::SUB_TOTAL(), 'sub_total properly set and returned');
    is($cell->get_eval_value(), IBEX::Report::SUB_TOTAL(), 'Sub total returns IBEX::Report::SUB_TOTAL for eval with blank value');

    my $notblank = 'something other than blank or IBEX::Report::SUB_TOTAL()';
    $cell->set_value($notblank);
    is($cell->get_eval_value(), IBEX::Report::SUB_TOTAL(), 'Sub total returns IBEX::Report::SUB_TOTAL for eval with value set');

    $cell->set_sub_total(0);
    is($cell->get_sub_total(), 0, 'sub_total properly updated and returned');
  }
  elsif ($_ eq IBEX::Report::CHECKBOX()) {
    my $cbx_val = 'FOO';
    my $cbx_lbl = 'BAR';
    $cell->set_value($cbx_val);
    is($cell->get_display_value(1), 'Yes', 'Checked state represented');
    is($cell->get_display_value(1, 1), 'Yes', 'Checked state represented');
    is($cell->get_eval_value(), $cbx_val, 'Expected eval value returned');
    $cell->set_value('');
    is($cell->get_display_value(1), 'No', 'Checked state represented');
    {
      local *IBEX::Report::Cell::get_value = sub {
        return {'value' => $cbx_val, 'checked' => ''};
      };
      is($cell->get_display_value(1), 'No', 'Checked state represented');    
    };
    {
      local *IBEX::Report::Cell::get_value = sub {
        return {'value' => $cbx_val, 'checked' => 1, 'label' => $cbx_lbl};
      };
      is($cell->get_display_value(1), 'BAR', 'Checked state represented with label');    
    };
    is($cell->get_eval_value(), '', 'Eval value is empty');
  }
  elsif ($_ eq IBEX::Report::AND_OR_SELECT()) {
    my @vals = ('A', 'B', 'C');
    my $display = join(', ', @vals);
    $cell->set_value(\@vals);
    is($cell->get_display_value(1), $display, 'Array ref values displayed correctly');
  }
  else {
    my $junk = 'some junk value';
    $cell->set_value($junk);
    is($cell->get_eval_value(), $junk, 'Value properly returned for eval');
  }

  $cell->set_value($value);
}
