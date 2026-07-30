# Automated tests for IBEX::Report
#
# R. Rarey 04/02/09

use strict qw(vars subs);
use Test::More 'no_plan';
use Test::Exception;
use TestMethods;

use_ok('IBEX::AUTH');
use_ok('IBEX::OrgOptions');
use_ok('IBEX::Permission');
use_ok('IBEX::Report');
use_ok('IBEX::Report::Row');
use_ok('IBEX::Report::Cell');
use_ok('IBEX::DB');
use_ok('IBEX::Time');
use_ok('Data::Dumper');
use_ok('XML::Simple');

my $USER = $IBEX::AUTH::USER = 1;
my $SITE = 1;
my $DB = IBEX::DB->create();
my $ROOT = $DB->select_row("SELECT root FROM org WHERE site=?", $SITE)->{'root'};

# Test object creation
my $report = IBEX::Report->new();
isa_ok($report->{'hide'}, ref [], 'hide attribute is present and correct type');
isa_ok($report->{'col_types'}, ref [], 'col_types attribute is present and correct type');
isa_ok($report->{'rows'}, ref [], 'rows attribute is present and correct type');
isa_ok($report->{'filters'}, ref [], 'filters attribute is present and correct type');
isa_ok($report->{'sorts'}, ref [], 'sorts attribute is present and correct type');
isa_ok($report->{'col_map'}, ref {}, 'col_map attribute is present and correct type');

## we want the test to pass with either undef or '', but want to see the value on a failure,
## so do unless(ok(...)){ diag(...));} to see what happened
unless(ok(!$report->{'file'}, 'file attribute is present and correct type')) {
  diag("file attribute: [$report->{'file'}]");
}
unless(ok(!$report->render_html_footers(), 'No HTML footer returned when report is empty')) {
  diag('html footers: [' . $report->render_html_footers() . ']');
}
unless(ok(!$report->render_comma_header(), 'No comma-delimited header returned when report is empty')) {
  diag('comma header: [' . $report->render_comma_header() . ']');
}
unless(ok(!$report->render_tab_header(), 'No tab-delimited header returned when report is empty')) {
  diag('tab header: [' . $report->render_tab_header() . ']');
}
is(lc $report->render_html_header(), 'no records', "'No records' message is only HTML header output when report is empty");


my $path = $ROOT . 'root\\\\t\\\\';
my $file = 'IBEX_Report.grid';
my $gridfile = $path . $file;
my $gridfile2 = $path . $file . '2';
$report = IBEX::Report->new($gridfile);
is($report->get_grid_file(), $gridfile, 'Got correct gridfile path back');
is($report->get_grid_file_name(), $file, 'Got correct gridfile name back');

my @headers = (
  ['Num',    'Let',    'Y',   'Y',      'Y', 'A',   'H',  , 'C', 'ibex'],
  ['Number', 'Letter', 'YMD', 'YMDHMS', 'Y', 'Age', 'HHMM', 'Currency', 'ibex'],
);

# Test set_header
is($report->set_header({}), undef, 'Did not set invalid header');
is($report->set_header($headers[0], {}), undef, 'Did not set invalid header');
$report->set_header($headers[0], []);
$report->set_header($headers[0]);
$report->set_header($headers[-1]);

my @rows = (
  [1,   'A', 20080608, 20080608235959, 2008, '36D',  '12:59', '$0.08', 20080608235959],
  [0,   'B', 20070608, 20070412115423, 2004, '54Y',  '01:01', '$1.99', 20070507225856],
  [' ', '',  0,        20070412115423, 0,    '100W', '22:00', '$9.31', 20060406215755],
  [2,   'C', 20050301, 20070412115423, 2005, '8M',   ':56',   '$0.00', 20070412115423],
);

my @footers = (
  ['Total', '"Blah"', "Some'thing", "Some,thing", undef],
  ['This', 'is',      'a',          'second',     'footer'],
);

# Test sql set/get
my $sql = 'SELECT * FROM hst WHERE ibex>?';
lives_ok(sub {$report->set_sql($sql)}, 'Was able to set SQL for report');
is($report->get_sql(), $sql, 'Was able to retrieve expected SQL for report');

# Testing rows
foreach my $r (@rows) {
  my $ret = $report->add_row(@{$r});
  isa_ok($ret, 'IBEX::Report::Row', 'Got IBEX::Report::Row back from adding a row');
  if ($r eq $rows[-1]) {
    $ret->add_display_row("<span name=This>");
  } elsif ($r eq $rows[-2]) {
    $ret->add_display_row("<span>That</span>");
  }
}

my $report2 = IBEX::Report->new();
foreach my $r (@rows) {
  my $ret = $report2->add_hidden_row(@{$r});
  isa_ok($ret, 'IBEX::Report::Row', 'Got IBEX::Report::Row back from adding a hidden row');
}
is($report2->column_count, 0, 'Column count = 0 for report with nothing but hidden rows');

# Test set_column_type (eventual success/set from this method is necessary here
# because there appears to be a bug in IBEX::Report with guessing currency columns
is($report->get_column_type('foo'), undef, 'Undef return for column type get on non-existent column');
is($report->set_column_type('foo'), undef, 'Undef return for column type set on non-existent column');
isnt($report->get_column_type(7), IBEX::Report::CURRENCY(), 'Currency column is not marked as a currecny column');
$report->set_column_type(7, undef);
isnt($report->get_column_type(7), IBEX::Report::CURRENCY(), 'Column type not set when type is undef');
$report->set_column_type(7,'JKH');
isnt($report->get_column_type(7), IBEX::Report::CURRENCY(), 'Column type not set when type is invalid');
$report->set_column_type(7, IBEX::Report::CURRENCY());
is($report->get_column_type(7), IBEX::Report::CURRENCY(), 'Currency column is marked as a currency column');

# Test row count
is($report->row_count(), (scalar @rows), 'Got correct row count');

# Test column_count, subtracting 1 for the hidden ibex column
is($report->column_count(),(scalar @{$headers[-1]} - 1), 'Column count is correct');

# Test column_number_to_name
$report->_temp_unhide_ibex();
foreach(0 .. $report->column_count() - 1) {
  my $name = $report->column_number_to_name($_);
  is($name, $headers[-1]->[$_], 'Column name is correct');
}

# Test fetch_row
foreach my $r (0 .. $#rows) {
  my $row = $report->fetch_row($r);
  isa_ok($row, 'IBEX::Report::Row', 'Got IBEX::Report::Row back from fetch_row');
  my $cell = 0;
  foreach my $c ($row->get_cells()) {
    my $val = $rows[$r]->[$cell];
    $val =~ s/^\s+//;
    $val =~ s/\s+$//;
    is($c->get_value(), $val, 'Got correct row/cell value');
    $cell++;
  }
}

# Test _sort_rows
my $i = 0;
my @expected = (0, 1, -1, -1, -1, -1, 1, 1, 1);
foreach my $r (0 .. $#rows) {
  $IBEX::Report::a = $report->fetch_row($r);
  ($IBEX::Report::b) = ();
  unless ($r == $#rows) {
    $IBEX::Report::b = $report->fetch_row($r+1);
  }
  if ($IBEX::Report::a && $IBEX::Report::b) {
    is($report->_sort_rows, $expected[$i], '_sort_rows returned expected value');
    $i++;
  }
  foreach my $sort_val (0 .. 1) {
    $report->add_sort($r, $sort_val);
    $IBEX::Report::a = $report->fetch_row($r);
    ($IBEX::Report::b) = ();
    unless ($r == $#rows) {
      $IBEX::Report::b = $report->fetch_row($r+1);
    }
    if ($IBEX::Report::a && $IBEX::Report::b) {
      is($report->_sort_rows, $expected[$i], '_sort_rows returned expected value');
      $i++;
    }
  }
}
$report->remove_all_sorts();

# Test _filter_row
$report->_temp_unhide_ibex(1);
my $i = 0;
my @expected = (1, 1, 1, 1, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 1, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 1, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1);
foreach my $h (0 .. scalar(@{$headers[-1]}) - 1) {
  foreach my $r (0 .. $#rows) {
    my $row = $report->fetch_row($r);
    is($report->_filter_row($row), $expected[$i], '_filter_row returned expected value');
    $i++;
    if ($report->get_column_type($h) eq IBEX::Report::AGE()) {
      $report->add_filter($h, '0', 'D', '1', 'W');
    } else {
      $report->add_filter($h, '0', '1');
    }
    is($report->_filter_row($row), $expected[$i], '_filter_row returned expected value');
    $i++;
    $report->remove_filter($h);
  }
}
$report->remove_filter('foo');
$report->remove_all_filters();

# Test has_filters (tested again later)
ok(!$report->has_filters(), 'Report does not have filters yet');

# Test has_sorts (tested again later)
ok(!$report->has_sorts(), 'Report does not have sorts yet');

# Test _apply_query_string
$report->{'show_filters'} = 0;
$report->_apply_query_string('ig_sf=1');
is($report->{'show_filters'}, 1, 'Filters are set to show after applying query string');
$report->_apply_query_string('ig_sf=0');
is($report->{'show_filters'}, 0, 'Filters are not set to show after applying query string');
$report->_apply_query_string('ig_sf=8');
is($report->{'show_filters'}, 0, 'Filters are not set to show after applying an incorrect query string');
$report->remove_all_sorts();
$report->_apply_query_string('ig_s=1');
is_deeply($report->{'sorts'}->[0], [1, 1], 'Sort applied and in correct order from query string');
$report->_apply_query_string('ig_s=1');
is_deeply($report->{'sorts'}->[0], [1, 2], 'Sort applied and in correct order from query string');
$report->remove_all_sorts();
$report->_apply_query_string('ig_h=1');
is($report->{'hide'}->[1], 1, 'Column hidden from query string');
$report->unhide_all();
$report->_apply_query_string('ig_f0=1');
ok($report->has_filters(), 'Filters were added from query string');
ok(@{$report->{'filters'}} == 1, 'Correct number of filters present');
$report->_apply_query_string('ig_f1=A');
ok($report->has_filters(), 'Filters are still present after another query string');
ok(@{$report->{'filters'}} == 2, 'Correct number of filters present');
$report->_apply_query_string('ig_s=2');
is_deeply($report->{'sorts'}->[0], [2, 1], 'Sort applied and in correct order from query string after applying filters');
ok(@{$report->{'filters'}} == 2, 'Correct number of filters still present');
$report->_apply_query_string('ig_sf=0');
is($report->{'show_filters'}, 0, 'Filters are not set to show after applying query string');
$report->remove_all_filters();
ok(!$report->has_filters(), 'Filters were removed');
$report->_apply_query_string('ig_s=2');
is_deeply($report->{'sorts'}->[0], [2, 1], 'Sort applied and in correct order from query string');
$report->_apply_query_string('ig_sf=0');
is($report->{'show_filters'}, 0, 'Filters are not set to show after applying query string');
$report->remove_all_sorts();
ok(!$report->has_sorts(), 'Sorts were removed');
$report->_apply_query_string('ig_sf=0&ig_s=1');
ok($report->has_sorts(), 'Clearing filters and applying a sort applied the sort');
$report->_apply_query_string('ig_sf=0&ig_h=1');
ok($report->{'hide'}, 'Clearing filters and hiding a column hid the column');
$report->_apply_query_string('ig_sf=0&ig_f0=1');
ok($report->has_filters(), 'Clearing filters and applying a filter applied the filter');
$report->remove_all_filters();

# Test get_filter_strings
is($report->get_filter_strings(), '', 'get_filters returning blank at start');
my @expected = (
  [': includes 1',],
  [': includes 1',],
  [':from 1 to 0 includes 1',],  # Possible bugs here - should have consistent whitespace
  [':from  to ',],
  [':from 1 to 0 includes 1',],
  [':from 1 weeks to 2 weeks',],
  [':from 1 minutes to 0 minutes',],
  [':from $1.00 to $0.00',],
);

my $i = 0;
foreach(@{$headers[-1]}) {
  next if lc $_ eq 'ibex';
  if ($report->get_column_type($i) eq IBEX::Report::AGE()) {
    $report->_apply_query_string('ig_f' . $i . '=1&ig_f' . $i . '=W&ig_f' . $i . '=2&ig_f' . $i . '=W');
  } else {
    $report->_apply_query_string('ig_f' . $i . '=1');
  }
  my $filter_string = $report->get_filter_strings();
  my @filter_list = $report->get_filter_strings();
  is($filter_string, $_ . $expected[$i]->[0], 'Got correct filter string for column ' . $i);
  is($filter_list[0], $filter_string, 'Filter list item 0 and filter string match for column ' . $i);

  $report->_apply_query_string('ig_h=' . $i);
  my $filter_string = $report->get_filter_strings();
  my @filter_list = $report->get_filter_strings();
  is($filter_string, '', 'Filter string was blanked out after hiding filtered column ' . $i);
  ok(@filter_list == 0, 'Filter list is empty after hiding filtered column ' . $i);

  $report->unhide_all();
  my $filter_string = $report->get_filter_strings();
  my @filter_list = $report->get_filter_strings();
  is($filter_string, $_ . $expected[$i]->[0], 'Got correct filter string after unhiding column ' . $i);
  is($filter_list[0], $filter_string, 'Filter list item 0 and filter string match after unhiding column ' . $i);

  $i++;
}

$report->remove_all_filters();
$report->remove_all_sorts();
$report->unhide_all();
$report->_apply_query_string('ig_f0=1&ig_f0_ao=a&ig_f0=2');
my $filter_string = $report->get_filter_strings();
like($filter_string, qr/\Qincludes all of the following: 1, 2/, 'Filter string appears correct for "all" select');

$report->_apply_query_string('ig_f0=1&ig_f0_ao=o&ig_f0=2');
my $filter_string = $report->get_filter_strings();
like($filter_string, qr/\Qincludes any of the following: 1, 2/, 'Filter string appears correct for "any" select');

my $expected = 'column 100: includes 1';
$report->_apply_query_string('ig_f100=1');
my $filter_string = $report->get_filter_strings();
my @filter_list = $report->get_filter_strings();
is($filter_string, $expected, 'Got correct filter string for column that does not exist');
is($filter_list[0], $filter_string, 'Filter list item 0 and filter string match for column that does not exist');

$report->_apply_query_string('ig_h=100');
my $filter_string = $report->get_filter_strings();
my @filter_list = $report->get_filter_strings();
is($filter_string, '', 'Filter string was blanked out after hiding filtered column that does not exist');
ok(@filter_list == 0, 'Filter list is empty after hiding filtered column that does not exist');

$report->unhide_all();
my $filter_string = $report->get_filter_strings();
my @filter_list = $report->get_filter_strings();
is($filter_string, $expected, 'Got correct filter string for column that does not exist after unhiding');
is($filter_list[0], $filter_string, 'Filter list item 0 and filter string match for column that does not exist after unhiding');

# Test add/remove filters
my $i = 0;
$report->remove_all_filters();
foreach(@{$headers[-1]}) {
  if ($report->get_column_type($i) eq IBEX::Report::AGE()) {
    $report->add_filter($i, '0', 'D', '1', 'W');
  } else {
    $report->add_filter($i, 'A');
  }
  ok($report->has_filters(), 'Report has filter');
  $report->remove_filter($i);
  ok(!$report->has_filters(), 'Report does not have filter');
  $i++;
}

# Test get_sort_strings
my $i = 0;
my $treport = IBEX::Report->new($gridfile);
$treport->set_header($headers[-1]);
$treport->unhide_all();
$treport->remove_all_sorts();
$treport->remove_all_filters();

foreach(@{$headers[-1]}) {
  $treport->add_sort($i, 0);
  my $sort_string = $treport->get_sort_strings();
  my @sort_list = $treport->get_sort_strings();
  is($sort_string, $_, 'Sort string is correct in column ' . $i);
  is($sort_string, $sort_list[0], 'Sort string is the same as item 0 in sort list');

  $treport->add_sort($i, 1);
  my $sort_string = $treport->get_sort_strings();
  my @sort_list = $treport->get_sort_strings();
  is($sort_string, $_ . ', descending', 'Sort string is correct for descending sort');
  is($sort_string, $sort_list[0], 'Sort string is the same as item 0 in sort list');

  $treport->add_sort($i, 0);
  my $sort_string = $treport->get_sort_strings();
  my @sort_list = $treport->get_sort_strings();
  is($sort_string, '', 'Sort string is blank');
  ok(@sort_list == 0, 'Sort list is empty');

  $i++;
}

$report->add_sort(100, 0);
my $sort_string = $report->get_sort_strings();
is($sort_string, 'column 100', 'Sort string is correct');

$report->add_sort(100, 1);
my $sort_string = $report->get_sort_strings();
is($sort_string, 'column 100, descending', 'Sort string is correct for descending sort');

$report->add_sort(100, 0);
my $sort_string = $report->get_sort_strings();
is($sort_string, '', 'Sort string is blank');

# Test add/remove sorts
my $i = 0;
$report->remove_all_sorts();
foreach(@{$headers[-1]}) {
  $report->add_sort($i, 1);
  ok($report->has_sorts(), 'Report has sort');
  $report->remove_sort($i);
  ok(!$report->has_sorts(), 'Report does not have sort');
  $i++;
}

$report->add_sort(100, 1);
ok($report->has_sorts(), 'Report has sort');
$report->remove_sort(100);
$report->remove_sort('foo');
ok(!$report->has_sorts(), 'Report does not have sort');

# Test suppress_controls
my $i = 0;
$report->remove_all_sorts();
$report->remove_all_filters();
foreach(@{$headers[-1]}) {
  ok($report->suppress_controls($i), 'Controls suppressed');
  is($report->{'suppress'}->[$i], 1, 'Supression flag set correctly');
  $i++;
}

ok($report->suppress_controls(100, 1), 'Controls suppressed for column that does not exist');
is($report->{'suppress'}->[100], 1, 'Supression flag set correctly for column that does not exist');

ok(!$report->suppress_controls('foo', 1), 'Failed to suppress controls on bad column name');

# Test hide/unhide
$report->unhide_all();
$report->hide_columns(1,2,3);
is($report->{'hide'}->[1], 1, 'Column hidden');
is($report->{'hide'}->[2], 1, 'Column hidden');
is($report->{'hide'}->[3], 1, 'Column hidden');

$report->unhide_columns(1);
is($report->{'hide'}->[1], undef, 'Column not hidden');
is($report->{'hide'}->[2], 1, 'Column still hidden');
is($report->{'hide'}->[3], 1, 'Column still hidden');

$report->unhide_columns(2,3);
is($report->{'hide'}->[1], undef, 'Column not hidden');
is($report->{'hide'}->[2], undef, 'Column not hidden');
is($report->{'hide'}->[3], undef, 'Column not hidden');

# Test valid_calc
foreach(keys(%{IBEX::Report::VALID_CALCS}), 'BLAH') {
  if (IBEX::Report::VALID_CALCS->{$_}) {
    ok(IBEX::Report::valid_calc($_), 'Calc type ' . $_ . ' is valid');
  } else {
    ok(!IBEX::Report::valid_calc($_), 'Calc type ' . $_ . ' is not valid');
  }
}

# Test column_name_to_number
my $i = 0;
foreach(@{$headers[-1]}) {
  is($report->column_name_to_number($_), $i, 'Got correct column number from name');
  $i++;
}

throws_ok( sub { $report->column_name_to_number('A'); }, qr/Can not find column specified by name 'A'/i, 'Error when attempting to resolve column number from name that does not exist');
is($report->column_name_to_number(100), 100, 'Returned input when requesting column name that is a number and does not exist');

# Test column_number_to_name
my $treport = IBEX::Report->new($gridfile);
$treport->set_header($headers[-1]);
$treport->_temp_unhide_ibex();
foreach my $i (0 .. @{$headers[-1]} - 1) {
  is($treport->column_number_to_name($i), $headers[-1]->[$i], 'Got correct column name from number');
}
is($treport->column_number_to_name(100), '', 'Received empty column name when using column number that does not exist');

# Test is_age
is($report->is_age(undef), IBEX::Report::AGE(), 'Undefined value is an age');
is($report->is_age('150Y'), 0, 'Age out of range in years is not an age');
is($report->is_age('1000Y'), 0, 'Age out of range in years is not an age');
is($report->is_age('YY'), 0, 'Age not in correct format is not an age');

# Test is_date
is($report->is_date(undef), IBEX::Report::DATE(), 'Undefined value is a date');
is($report->is_date(IBEX::Time::timestamp()), IBEX::Report::DATE(), 'Current time is a date');

# Test is_hhmm
is($report->is_hhmm(undef), undef, 'Undefined value is not an hhmm');
is($report->is_hhmm('0'), IBEX::Report::HHMM(), '0 is an hhmm');
is($report->is_hhmm('A:B'), undef, 'Incorrect format is not an hhmm');
is($report->is_hhmm('10000:52'), IBEX::Report::HHMM(), 'Ridiculous LOS is an hhmm');
is($report->is_hhmm('1000000:52'), undef, 'Out of range LOS is not an hhmm');
is($report->is_hhmm('10:52'), IBEX::Report::HHMM(), 'Correct format in range is an hhmm');

# Test is_numeric
is($report->is_numeric(undef), IBEX::Report::NUMERIC(), 'Undefined value is numeric');
is($report->is_numeric('01'), 0, 'Integer starting with 0 is not numeric');
is($report->is_numeric('1.2.3'), 0, 'Number with multiple decimal points is not numeric');
is($report->is_numeric('A'), 0, 'Non-numeric value is not numeric');
is($report->is_numeric('-1'), IBEX::Report::NUMERIC(), 'Negative integer is numeric');
is($report->is_numeric('-1.2.3'), 0, 'Negative number with multiple decimal points is not numeric');
is($report->is_numeric('-A'), 0, 'Negative non-numeric value is not numeric');
is($report->is_numeric('1.2'), IBEX::Report::NUMERIC(), 'Non-integer is numeric');
is($report->is_numeric('-1.2'), IBEX::Report::NUMERIC(), 'Negative non-integer is numeric');

# Test make_checkbox_name
my @cbxs = (
  ['A',     'a_cbx'],
  ['A B C', 'a_b_c_cbx'],
  ['1   2', '1___2_cbx'],
);
foreach(@cbxs) {
  is(IBEX::Report::make_checkbox_name($_->[0]), $_->[1], "Got expected checkbox name ($_->[1]) from standard call");
  is($report->make_checkbox_name($_->[0]), $_->[1], "Got expected checkbox name ($_->[1]) from OO call");  
}

# Test remove_all_filters
$report->{'filters'} = [['A','B'],['B','C'],['C','D']];
ok($report->has_filters(), 'Report has filters');
$report->remove_all_filters();
ok(@{$report->{'filters'}} == 0, 'Filters were removed');
ok(!$report->has_filters(), 'Report does not have filters');

# Test remove_all_sorts
$report->{'sorts'} = [['A','B'],['B','C'],['C','D']];
ok($report->has_sorts(), 'Report has sorts');
$report->remove_all_sorts();
ok(@{$report->{'sorts'}} == 0, 'Sorts were removed');
ok(!$report->has_sorts(), 'Report does not have sorts');

# Test base URL
my $base_url = 'http://localhost/t/';
$report->set_base_url($base_url);
is($report->{'baseurl'}, $base_url, 'Base URL set correctly');

# Test writing to a file
unlink $gridfile;
ok(!-e $gridfile, 'Storable file does not exist');
$report->write_to_file();
ok(-e $gridfile, 'Storable file exists after calling write_to_file()');
ok(-s $gridfile, 'Storable file has content');

# Test extraction
$report->extract();
isa_ok($report, 'IBEX::Report', 'Extracted properly');
$report->extract('ig_s=1');
is_deeply($report->{'sorts'}->[0], [1, 1], 'Sort applied and in correct order from query string when extracting');
$report->remove_all_sorts();
ok(@{$report->{'sorts'}} == 0, 'Sorts were removed');
ok(!$report->has_sorts(), 'Report does not have sorts');

# Continue testing writing to a file
unlink($gridfile);
ok(!-e $gridfile, 'Storable file was removed');
$report->write_to_file($gridfile2);
ok(-e $gridfile2, 'Storable file exists after calling write_to_file()');
ok(-s $gridfile2, 'Storable file has content');
unlink($gridfile2);
ok(!-e $gridfile2, 'Storable file was removed');

# Testing footers
my @footer_rows;


my $foot_row = 0;
foreach my $fr (@footers) {
  my $ret = $report->add_footer(@{$fr});

  isa_ok($ret, 'IBEX::Report::Row', 'Got IBEX::Report::Row back from adding a footer');

  if ($fr eq $footers[-1]) {
    $ret->set_class('not_grid');
  }

  push(@footer_rows, $ret);
  my @added_footers = $report->fetch_footer_rows();
  my $footer = $added_footers[$foot_row];
  my $i = 0;
  foreach($footer->get_cells()) {
    is($_->get_value(), $fr->[$i], 'Found correct footer cell value (' . $_->get_value() . ") in cell $i");
    $i++;
  }
  $foot_row++;
}

# Test add_submit
foreach(['name', 'rad'], ['', 'rad'], ['', '']) {
  my $ret = $report->add_submit(@{$_});
  is($ret, $report->{'submit'}, 'Submit was set and returned correctly');
  like($ret, qr/<INPUT TYPE="SUBMIT" NAME="drillb" VALUE="$_->[0]"/i, 'Found submit name');


  my $check_submit_regex = qr/onClick="return checkSubmit\('$_->[1]'\);/i;
  my $rad = $_->[1];
  #if we don't have a radio button, don't check for onClick="...
  if ($rad) {
    like($ret, $check_submit_regex, 'Found checkSubmit argument');
  }
  else {
    unlike($ret, $check_submit_regex, 'Found checkSubmit argument');
  }
}
# Testing simple internal routines
# Test _age_in_range
is(IBEX::Report::_age_in_range(0), 0, 'Age is not in range');
foreach(1..140) {
  is(IBEX::Report::_age_in_range($_), 1, 'Age is in range');
}
is(IBEX::Report::_age_in_range(141), 0, 'Age is not in range');

# Test _base_link
my $start = $0;
my $base = $start;
foreach my $param ('A'..'C') {
  $base = IBEX::Report::_base_link($base, $param);
  is(substr($base, 0, length($start)), $start, 'Base starts correctly');
  ok(index($base, '?') > 0, '? was added to start query string');
  like($base, qr/[?&]$param/, 'Base has param');

  # Test _get_url_param
  my $param_string = IBEX::Report::_get_url_param($base);
  is($start . '?' . $param_string, $base, 'Got correct value from _get_url_param as scalar');
  my @param_list   = IBEX::Report::_get_url_param($base);
  is($start . '?' . join('&', (map { $_->{'name'} } @param_list)), $base, 'Got correct list from _get_url_param');
}

# Test _blank_uniq
is(IBEX::Report::_blank_uniq(''), '... blank ...', 'Got blank back correctly');
is(IBEX::Report::_blank_uniq('', 1), '-1', 'Got correct return value from _blank_uniq');
foreach(keys(%{IBEX::Report::VALID_TYPES()}), IBEX::Report::SUB_TOTAL()) {
  is(IBEX::Report::_blank_uniq($_), $_, 'Got correct return value from _blank_uniq');
}

# Test _default_to_zero
foreach ('', 0, undef) {
  is(IBEX::Report::_default_to_zero($_), 0, '_default_to_zero set correct result');
}
is(IBEX::Report::_default_to_zero(1), 1, '_default_to_zero returned correct result');

# Test _txt
like(IBEX::Report::_txt('A', undef, undef, 'B'), qr/VALUE="B" NAME="A" >/, '_txt return is correct');
like(IBEX::Report::_txt('A', 0,     undef, 'B'), qr/VALUE="B" NAME="A" >/, '_txt return is correct');
like(IBEX::Report::_txt('A', 1,     undef, 'B'), qr/VALUE="B" NAME="A"  SIZE="1" >/, '_txt return is correct');
like(IBEX::Report::_txt('A', 1,     2,     'B'), qr/VALUE="B" NAME="A"  MAXLENGTH="2"  SIZE="1" >/, '_txt return is correct');

# Test _value_escape
foreach ("\t", "\n", "  ", "&nbsp;", "&NBSP;") {
  is(IBEX::Report::_value_escape($_), '', 'Removed value correctly');
}

# Test unique_values
$report->remove_all_filters();
$report->remove_all_sorts();
$report->unhide_all();
foreach my $col (0 .. @{$rows[0]} - 2) {
  foreach my $eval_value (0 .. 1) {
    my %uniq;
    foreach(@rows) {
      my $val = $_->[$col];
      $val =~ s/\s+$//;
      if ($eval_value) {
        if ($report->is_hhmm($val)) {
          my ( $h, $m ) = split /\:/, $val;
          $val = ( int( $m + ( $h * 60 ) ) );
        } elsif ($report->is_age($val) && !$report->is_numeric($val)) {
          $val = IBEX::Report::Cell::age_convert($val);
        }
      } else {
        if (length($val) == 14 && $val !~ /\D/) {
          $val = IBEX::Time::date2str($val, undef, 1);
        }
      }
      $uniq{$val}++;
    }
    my @got = sort { $a <=> $b } $report->unique_values($col, $eval_value);
    my @expected = sort { $a <=> $b } keys %uniq;
    is_deeply(\@got, \@expected, 'Received correct list of unique values for column ' . $col . ' with' . (!$eval_value ? 'out ' : ' ') . 'eval value');
  }
}
my $bad = $report->unique_values('foo', 1);
is($bad, '', 'Got empty string unique value return from bad column name');

# Test _clean_for_excel
my @got_rows = $report->_fetch_rows();
foreach my $row (0 .. $#rows) {
  my $col = 0;
  foreach my $cell_value (@{$rows[$row]}) {
    next if $col == 8;
    my $expected = $cell_value;
    if ($report->is_hhmm($cell_value) && !$report->is_numeric($cell_value)) {
      $expected =~ tr/ //d;
      unless ($expected =~ /^\d+:/) {
        $expected = '0' . $expected;
      }
    }
    $expected =~ s/\s+$//;

    my $cell = $got_rows[$row]->get_cell($col);
    my $got = IBEX::Report::_clean_for_excel($cell, $cell->get_value());
    is($got, $expected, 'Received expected value from _clean_for_excel');
    $col++;
  }
}

# Test _date_uniq
foreach my $row (0 .. $#rows) {
  my $col = 0;
  foreach my $cell_value (@{$rows[$row]}) {
    my $expected = $cell_value;
    if (length($cell_value)) {
      $expected = $cell_value =~ /^\d+$/ ? IBEX::Time::date2str($cell_value, undef, 1) : $cell_value;
    } elsif ($cell_value !~ /\S/) {
      $expected = '... blank ...';
    }

    is (IBEX::Report::_date_uniq($cell_value), $expected, 'Received expected value from _date_uniq');
    $col++;
  }
}

# Test _temp_unhide_ibex
$report->remove_all_filters();
$report->remove_all_sorts();
$report->unhide_all();
my $col = 0;
foreach (@{$headers[-1]}) {
  last if (lc $_->[$col] eq 'ibex');
  $col++;
}
if ($col) {
  $col--;
  ok(!$report->{'hide'}->[$col], 'ibex column (' . $col . ') is not hidden');
  $report->_temp_unhide_ibex(0);
  ok(!$report->{'hide'}->[$col], 'ibex column (' . $col . ') is still not hidden');
  $report->_temp_unhide_ibex(1);
  ok($report->{'hide'}->[$col], 'ibex column (' . $col . ') is hidden');
  $report->_temp_unhide_ibex(0);
  ok(!$report->{'hide'}->[$col], 'ibex column (' . $col . ') is not hidden');
}

# Test rendering

$report->hide_columns('ibex');
my $xmlfile = $ROOT.'temp\\\\temp.xml';
open XLSOUT, '>' . $xmlfile;
my $fh = *XLSOUT;

$report->render_excel(\$fh, 0);

ok(-e $xmlfile, 'XML file exists after the excel extraction with user friendly display');
ok(-s $xmlfile, 'XML file has content');

$report->render_excel(\$fh, 1);

ok(-e $xmlfile, 'XML file exists after the excel extraction without user friendly display');
ok(-s $xmlfile, 'XML file has content');

my $xsin = XMLin($xmlfile, KeepRoot => 1);
ok($xsin->{'Workbook'}, 'Workbook exists');
ok($xsin->{'Workbook'}->{'Worksheet'}, 'Worksheet exists');
unlink($xmlfile);

$report->unhide_columns('ibex');

# Test rendering of headers
chomp(my $comma_header = $report->render_comma_header());
chomp(my $tab_header = $report->render_tab_header());
chomp(my $html_header = $report->render_html_header());
my $expected_html_header;
my (@comma_row, @tab_row);
$report->_temp_unhide_ibex();
foreach($report->get_header()) {
  my $val = $_->get_display_value(1);
  push(@tab_row, $val);

  $val =~ tr/"//d;
  $val = '"' . $val . '"';
  push(@comma_row, $val);
}
my $expected_comma_header = join(',',@comma_row);
my $expected_tab_header = join("\t",@tab_row);

is($comma_header, $expected_comma_header, 'Got expected comma-delimited header output');
is($tab_header, $expected_tab_header, 'Got expected tab-delimited header output');

## Test that hiding the filter and sorts works
my $test_report_hide = IBEX::Report->new($gridfile);
$test_report_hide->set_header($headers[0]);
foreach my $r (@rows) {
  $test_report_hide->add_row(@{$r});
}

my $header_before_hiding_filter = $test_report_hide->render_html_header();
like($header_before_hiding_filter, qr/filter\.gif/, 'report has filter icon before hiding filter');
$test_report_hide->hide_filter();
my $header_after_hiding_filter = $test_report_hide->render_html_header();
unlike($header_after_hiding_filter, qr/filter\.gif/, 'report does not have filter icon after hiding filter');

## test sort hiding
like($header_before_hiding_filter, qr/ig_s=/, 'report has sort links before hiding sort or filter');
like($header_after_hiding_filter, qr/ig_s=/, 'report has sort links before hiding sort and after hiding filter');
$test_report_hide->hide_sort();
## clear the href, because it was already set
foreach my $header_cell ($test_report_hide->get_header()) {
  $header_cell->set_html_href();
}
unlike($test_report_hide->render_html_header(), qr/ig_s=/, 'report does not have sort links after hiding sort');

# Test defect found in QC-487...  Report filters should always include all
# possible options for the column, not just the values present in the column
# after applying a filter.
my $test_report = IBEX::Report->new($gridfile2);
$test_report->set_header([@{$headers[0]}[0,1]]);
foreach my $r (@rows) {
  my $ret = $test_report->add_row(@{$r}[0,1]);
}
$test_report->{'filters'} = [[],['A','C']];
my $html_header_with_filters = join('',$test_report->render_html_header('', 1));
$html_header_with_filters =~ s/[\r\n]+//g;
if ($html_header_with_filters =~ /(<SELECT (?:MULTIPLE )?SIZE=.?\d+.? NAME=.?ig_f1.?>.+<\/SELECT>)/i) {
  my $filter_vals = $1;
  my @list = ($filter_vals =~ /(<OPTION VALUE[^>]+>)/ig);
  my $selected = '^(?:' . join('|', @{$test_report->{'filters'}->[1]}) . ')$';
  foreach(@list) {
    if (/SELECTED/i) {
      /VALUE=(\W)?([^\1]+)\1/i;
      like($2, qr/$selected/, 'Value chosen for filter was selected');
    }
  }
  ok(@list == @rows, 'Number of filtering options is the same as the number of rows');
}

# When the user filters the report in such a way that no results are displayed,
# the filtering options should still appear.
$test_report->{'final_rows'} = undef;
$test_report->{'filters'} = [[0],['C']];
my $header = $test_report->render_html_header('', 1);
unlike($header, qr/No records/i, 'Filtering report to no results still displays filtering options');
like($header, qr/<OPTION VALUE/i, 'Filtering options appear to be present');

# Test rendering of rows
my (@tab_rows, @comma_rows, @html_rows, $mod);
foreach my $row ($report->_fetch_rows()) {
  my $out;
  if ($mod == 2) {
    $row->set_class('not_grid');
  }
  foreach my $use_eval (0 .. 1) {
    foreach my $extract (0 .. 1) {
      my $expected_comma = $report->render_comma_rows($use_eval, $extract);
      my $got_comma = '"' . join(
        '","',
        map {
          my $val = ($use_eval) ? $_->get_eval_value(1) : $_->get_display_value(1, $extract);
          $val =~ tr/"//d;
          $val;
        } $row->get_cells()
      ) . '"';
      like($expected_comma, qr/\Q$got_comma/, 'Comma-delimited row output appears correct');
      push(@comma_rows, {'eval' => $use_eval, 'extract' => $extract, 'line' => $got_comma});

      my $expected_tab = $report->render_tab_rows($use_eval, $extract);
      my $got_tab = join("\t", map { $use_eval ? $_->get_eval_value(1) : IBEX::Report::_clean_for_excel($_, $_->get_display_value(1, $extract)) } $row->get_cells());
      like($expected_tab, qr/\Q$got_tab/, 'Tab-delimited row output appears correct');
      push(@tab_rows, {'eval' => $use_eval, 'extract' => $extract, 'line' => $got_tab});

      if (!$use_eval && !$extract) {
        $row->reset_calculated();
        my $expected_html = $report->render_html_rows();
        my $got_html = $report->_html_row($row, $row->get_class() || (($mod % 2) ? 'data_row1' : 'data_row0'));
        $mod++;
        like($expected_html, qr/\Q$got_html/, 'HTML row output appears correct');
        push(@html_rows, {'eval' => $use_eval, 'extract' => $extract, 'line' => $got_html});
      }
    }
  }
}

# Test rendering of footers
my(@tab_footers, @comma_footers, @html_footers);
my $comma_footer = $report->render_comma_footers();
my $tab_footer = $report->render_tab_footers();
my $html_footer = $report->render_html_footers();

my ($expected_comma_footer, $expected_tab_footer, $expected_html_footer);
# TODO: Still need to test _html_row!!!
foreach my $footer ($report->fetch_footer_rows()) {
  my (@comma_row, @tab_row);
  foreach($footer->get_cells()) {
    my $val = $_->get_value();
    push(@tab_row, $val);

    $val =~ tr/"//d;
    $val = '"' . $val . '"';
    push(@comma_row, $val);
  }

  my $comma_line = join(',',@comma_row);
  push(@comma_footers, $comma_line);
  $expected_comma_footer .= $comma_line . "\n";

  my $tab_line = join("\t", @tab_row);
  push(@tab_footers, $tab_line);
  $expected_tab_footer .= $tab_line . "\n";

  $expected_html_footer .= join('', $report->_html_row($footer, ($footer->get_class() || 'grid_footer')));
}
is($comma_footer, $expected_comma_footer, 'Got expected comma-delimited footer output');
is($tab_footer, $expected_tab_footer, 'Got expected tab-delimited footer output');
like($html_footer, qr/\Q$expected_html_footer/, 'Got expected HTML footer output');

# Test overall rendering based on what we've already got for headers, rows,
# and footers
foreach(@comma_rows) {
  next unless (($_->{'eval'} && !$_->{'extract'}) || ($_->{'extract'} && !$_->{'eval'}));
  my $comma_output = $report->render_comma($_->{'eval'});
  my $line = $_->{'line'};
  foreach(@comma_footers) {
    $comma_output =~ s/\n//gm;
    like($comma_output, qr/\Q$comma_header\E.*\Q$line\E.*\Q$_/m, 'Complete comma-delimited output appears correct');
  }
}

foreach(@tab_rows) {
  next unless (($_->{'eval'} && !$_->{'extract'}) || ($_->{'extract'} && !$_->{'eval'}));
  my $tab_output = $report->render_tab($_->{'eval'});
  my $line = $_->{'line'};
  foreach(@tab_footers) {
    $tab_output =~ s/\n//gm;
    like($tab_output, qr/\Q$tab_header\E.*\Q$line\E.*\Q$_/m, 'Complete tab-delimited output appears correct');
  }
}

# Test _swap_char
my @chars = (['A','Z'], ['A','B'], ['X','Z'], ['', 'A'], [' ', 'A']);
foreach(@chars) {
  my @list = @{$_};
  foreach my $u1 (0,1) {
    foreach my $u2 (0,1) {
      $list[0] = lc $list[0];
      $list[1] = lc $list[1];

      if ($u1 && $u2) {
        $list[0] = uc $list[0];
        $list[1] = uc $list[1];
      } elsif ($u1) {
        $list[0] = uc $list[0];
      } elsif ($u2) {
        $list[1] = uc $list[1];
      }

      my @expected = @list;
      if ($list[0] gt $list[1])  {
        @expected = reverse(@expected);
      }
      my @got = IBEX::Report::_swap_char(@list);
      is_deeply(\@got, \@expected, '_swap_char (' . join(',',@list) . ') worked');
    }
  }
}

# Test _swap_num
my @list = (-5 .. 5);
my $i = 0;
foreach(@list) {
  foreach(0 .. 1) {
    my $num1 = $list[$i] || 0;
    my $num2 = $list[$#list - $i] || 0;
    my @list = ($num1, $num2);
    if ($_) {
      @list = reverse(@list);
      $i++;
    }
    my @expected = ($num1, $num2);
    if ($num1 > $num2) {
      @expected = reverse(@expected);
    }
    my @got = IBEX::Report::_swap_num(@list);
    is_deeply(\@got, \@expected, '_swap_num (' . join(',',@list) . ') worked');
  }
}

# Test results_from_current_site/has_results_from_current_site
$report->results_from_current_site(0);
is($report->has_results_from_current_site(), 0, "Report does not have results from the current site");

$report->results_from_current_site(1);
is($report->has_results_from_current_site(), 1, "Report has results from the current site");

# Test extract_form
my $non_human = $DB->select_row("SELECT num FROM drs WHERE substring(shw,33,1)<>'Y'")->{'num'};
my $human = $DB->select_row("SELECT num FROM drs WHERE substring(shw,33,1)='Y'")->{'num'};

my $out = redirect_stdout();
$IBEX::AUTH::USER = $non_human;
IBEX::Report::extract_form('ibex37', undef, 'C', 'rep75');
like(${$out}, qr/value="ibex37" NAME=ep>/i, "ep hidden input found");
like(${$out}, qr/value="rep75" NAME=gridfile>/i, "gridfile hidden input found");
like(${$out}, qr/name="t" value=csv CHECKED>/i, "CSV radio selected");
like(${$out}, qr/NAME="human" VALUE="Y">/i, "User-friendly display not selected");

my $out = redirect_stdout();
$IBEX::AUTH::USER = $human;
IBEX::Report::extract_form('ibex49', undef, 'T', 'rep79');
like(${$out}, qr/value="ibex49" NAME=ep>/i, "ep hidden input found");
like(${$out}, qr/value="rep79" NAME=gridfile>/i, "gridfile hidden input found");
like(${$out}, qr/name="t" value=txt CHECKED>/i, "Tab-delimited radio selected");
like(${$out}, qr/NAME="human" VALUE="Y" CHECKED>/i, "User-friendly display selected");

my $out = redirect_stdout();
IBEX::Report::extract_form('ibex50', undef, undef, 'rep80');
like(${$out}, qr/value="ibex50" NAME=ep>/i, "ep hidden input found");
like(${$out}, qr/value="rep80" NAME=gridfile>/i, "gridfile hidden input found");
like(${$out}, qr/name="t" value=xls CHECKED>/i, "Excel radio selected");
like(${$out}, qr/NAME="human" VALUE="Y" CHECKED>/i, "User-friendly display selected");

# Test enter_and_display_dropdowns
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns();
unlike(${$out}, qr/<SELECT/i, "No dropdowns found without necessary permissions");

my $grid = IBEX::Permission::EXCLUDE_PERM() x 120;
my $ORG = {
  'opts' => (IBEX::Permission::EXCLUDE_PERM() x 255),
};

my $out = redirect_stdout();
substr($grid, IBEX::Permission::TRIAGE(), 1, IBEX::Permission::READ_PERM());
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
ok(!%{$enter_opts}, "No Enter dropdown options displayed");
ok(!%{$display_opts}, "No Display dropdown options displayed");

my $out = redirect_stdout();
substr($ORG->{'opts'}, IBEX::OrgOptions::ADV_ADM_RN_CHART(), 1, IBEX::OrgOptions::YES());
substr($grid, IBEX::Permission::NURSE_CHART(), 1, IBEX::Permission::READ_PERM());
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
ok(!%{$enter_opts}, "No Enter dropdown options displayed");
my @display_options = ('nurse', 'vsum');
_check_opts($display_opts, @display_options);

my $out = redirect_stdout();
substr($grid, IBEX::Permission::NURSE_CHART(), 1, IBEX::Permission::WRITE_PERM());
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
my @enter_options = ('rn', 'nn');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($ORG->{'opts'}, IBEX::OrgOptions::ADV_ADM_MD_CHART(), 1, IBEX::OrgOptions::YES());
my $out = redirect_stdout();
substr($grid, IBEX::Permission::PHYSICIAN_CHART(), 1, IBEX::Permission::READ_PERM());
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts, @enter_options);
push(@display_options, 'files');
_check_opts($display_opts, @display_options);

my $out = redirect_stdout();
substr($grid, IBEX::Permission::PHYSICIAN_CHART(), 1, IBEX::Permission::WRITE_PERM());
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'chart', 'xray', 'lab', 'cor');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

my $out = redirect_stdout();
substr($grid, IBEX::Permission::PHYSICIAN_CHART(), 1, IBEX::Permission::EXCLUDE_PERM());
substr($grid, IBEX::Permission::NURSE_CHART(), 1, IBEX::Permission::EXCLUDE_PERM());
substr($grid, IBEX::Permission::VISIT_HISTORY(), 1, IBEX::Permission::READ_PERM());
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts);
_check_opts($display_opts, 'visits', 'visitl');

$IBEX::AUTH::GLPAGE = 'ibex76';
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts);
_check_opts($display_opts, 'visits', 'visitl');

$IBEX::AUTH::GLPAGE = undef;
my $out = redirect_stdout();
$ORG->{'gotrx'} = IBEX::OrgOptions::YES();
substr($grid, IBEX::Permission::PHYSICIAN_CHART(), 1, IBEX::Permission::WRITE_PERM());
substr($grid, IBEX::Permission::NURSE_CHART(), 1, IBEX::Permission::WRITE_PERM());
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@display_options, 'visits', 'visitl');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

my $out = redirect_stdout();
substr($grid, IBEX::Permission::ALLERGIES(), 1, IBEX::Permission::READ_PERM());
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'alg');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

my $out = redirect_stdout();
substr($grid, IBEX::Permission::PROBLEM_LIST(), 1, IBEX::Permission::READ_PERM());
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($ORG->{'opts'}, IBEX::OrgOptions::PROBLEM_LIST(), 1, IBEX::OrgOptions::YES());
my $out = redirect_stdout();
substr($grid, IBEX::Permission::PROBLEM_LIST(), 1, IBEX::Permission::WRITE_PERM());
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'problemlist');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

my $out = redirect_stdout();
substr($grid, IBEX::Permission::PRESCRIPTIONS(), 1, IBEX::Permission::READ_PERM());
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

my $out = redirect_stdout();
substr($grid, IBEX::Permission::PRESCRIPTIONS(), 1, IBEX::Permission::WRITE_PERM());
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'rx');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

$ORG->{'gotmeds'} = IBEX::OrgOptions::YES();
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

$ORG->{'gotrx'} = IBEX::OrgOptions::NO();
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
@enter_options = (grep { $_ ne 'rx' } @enter_options);
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

$ORG->{'gotrx'} = IBEX::OrgOptions::YES();
my $out = redirect_stdout();
substr($grid, IBEX::Permission::CHANGE_PATIENT(), 1, IBEX::Permission::WRITE_PERM());
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'curmeds', 'rx');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

my $out = redirect_stdout();
substr($grid, IBEX::Permission::MED_RECONCILIATION(), 1, IBEX::Permission::WRITE_PERM());
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'medrec');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

my $out = redirect_stdout();
substr($grid, IBEX::Permission::MEDICATION_SVC(), 1, IBEX::Permission::WRITE_PERM());
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'medord');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

$ORG->{'scanroot'} = 'E:\\';
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($grid, IBEX::Permission::IMAGING(), 1, IBEX::Permission::WRITE_PERM());
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'scan');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($ORG->{'opts'}, IBEX::OrgOptions::ADMISSION_REQ(), 1, IBEX::OrgOptions::CORE());
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($grid, IBEX::Permission::ADMISSION_REQUEST(), 1, IBEX::Permission::WRITE_PERM());
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'adm');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($ORG->{'opts'}, IBEX::OrgOptions::ADMISSION_REQ(), 1, IBEX::OrgOptions::CORE_INTERFACE());
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($ORG->{'opts'}, IBEX::OrgOptions::TWO_STEP_TRIAGE(), 1, IBEX::OrgOptions::YES());
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($grid, IBEX::Permission::TRIAGE(), 1, IBEX::Permission::WRITE_PERM());
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'readmit', '24hour', 'readmit2');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($ORG->{'opts'}, IBEX::OrgOptions::LOG_CHART_VIEWS(), 1, IBEX::OrgOptions::YES());
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($grid, IBEX::Permission::AUDIT_CHART_VIEWS(), 1, IBEX::Permission::WRITE_PERM());
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@display_options, 'vues');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($grid, IBEX::Permission::CHARGE_RPTS(), 1, IBEX::Permission::WRITE_PERM());
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'chrgs');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($grid, IBEX::Permission::CHART_CODING(), 1, IBEX::Permission::WRITE_PERM());
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'cpt');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($grid, IBEX::Permission::FINAL_DIAGNOSIS(), 1, IBEX::Permission::WRITE_PERM());
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'final');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($grid, IBEX::Permission::FORMS(), 1, IBEX::Permission::WRITE_PERM());
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'forms');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($grid, IBEX::Permission::INSTRUCTIONS(), 1, IBEX::Permission::WRITE_PERM());
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'inst');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($grid, IBEX::Permission::ORDERS(), 1, IBEX::Permission::WRITE_PERM());
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'ord', 'task');
push(@display_options, 'results');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($grid, IBEX::Permission::PATIENT_DOCUMENTS(), 1, IBEX::Permission::WRITE_PERM());
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'dsign');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($grid, IBEX::Permission::PATIENT_NOTES(), 1, IBEX::Permission::WRITE_PERM());
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'comments');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($ORG->{'opts'}, IBEX::OrgOptions::GREETER_PAGE_SORT(), 1, IBEX::OrgOptions::NO());
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($grid, IBEX::Permission::GREET(), 1, IBEX::Permission::WRITE_PERM());
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($ORG->{'opts'}, IBEX::OrgOptions::GREETER_PAGE_SORT(), 1, IBEX::OrgOptions::SORT_BY_DATE());
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'greet');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($ORG->{'opts'}, IBEX::OrgOptions::CALL_IN_SORT(), 1, IBEX::OrgOptions::NO());
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($grid, IBEX::Permission::CALL_IN(), 1, IBEX::Permission::WRITE_PERM());
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($ORG->{'opts'}, IBEX::OrgOptions::CALL_IN_SORT(), 1, IBEX::OrgOptions::DATE());
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
push(@enter_options, 'callin');
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($ORG->{'opts'}, IBEX::OrgOptions::ADV_ADM_RN_CHART(), 1, IBEX::OrgOptions::NO());
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
@display_options = grep { $_ !~ /^(nurse)$/ } @display_options;
@enter_options = grep { $_ !~ /^(rn|as|nn)$/ } @enter_options;
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($ORG->{'opts'}, IBEX::OrgOptions::PULSECHECK_LITE(), 1, IBEX::OrgOptions::YES());
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
@enter_options = grep { $_ !~ /^(chrgs|cpt|final|forms|greet|callin|inst|task|ord|dsign|comments)$/ } @enter_options;
@display_options = grep { $_ !~ /^(results)$/ } @display_options;
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

substr($ORG->{'opts'}, IBEX::OrgOptions::ADV_ADM_MD_CHART(), 1, IBEX::OrgOptions::NO());
my $out = redirect_stdout();
IBEX::Report::enter_and_display_dropdowns($grid, $ORG);
my ($enter_opts, $display_opts) = _get_opts(_get_ed($out));
@enter_options = grep { $_ !~ /^(chart|xray|lab|cor)$/ } @enter_options;
@display_options = grep { $_ !~ /^(files|vsum)$/ } @display_options;
_check_opts($enter_opts, @enter_options);
_check_opts($display_opts, @display_options);

# Test add_hidden_row
#my $gridfile = $gridfile . '.3';
#$report = IBEX::Report->new($gridfile);
#my $comma_output = $report->render_comma();
#my $count;
#foreach my $r (@rows) {
#  my $ret = $report->add_hidden_row(@{$r});
#  isa_ok($ret, 'IBEX::Report::Row', 'Got IBEX::Report::Row back from adding a hidden row');
#  $count++;
#  is($report->row_count(), $count, "Row count incremented after adding hidden row");
#  is($report->render_comma(), $comma_output, "CSV output unchanged after adding hidden row");
#}
#unlink $gridfile;

# TODO: Actually test render_html and html_render
my $out = redirect_stdout();
$report->html_render('rep75');

unlink($gridfile) if -e $gridfile;
unlink($gridfile2) if -e $gridfile2;

sub _check_opts {
  my $opts_hash = shift;
  my @opts_checks = @_;

  my $dd_type = $opts_hash->{'nurse'} ? 'Display' : 'Enter';
  is(keys(%{$opts_hash}), @opts_checks, "Expected number of options present in $dd_type dropdown from " . (caller())[2]);
  foreach(@opts_checks) {
    ok($opts_hash->{$_}, "$_ option present in $dd_type dropdown");
    delete $opts_hash->{$_};
  }

  unless(ok(!keys(%{$opts_hash}), "No options left over in $dd_type dropdown")) {
    diag("  Unexpected options left over in $dd_type dropdown: " . join(', ', map { "'$_'" } sort { lc $a cmp lc $b } keys (%{$opts_hash})));
  }
}


sub _get_ed {
  my $str_ref = shift;

  my @matches = (${$str_ref} =~ /(<SELECT.*?<\/SELECT>)/gsi);

  return @matches;
}

sub _get_opts {
  my @selects = @_;

  my @ret;

  foreach(@selects) {
    my %opts;
    my @lines = split(/\n+/, $_);
    foreach(@lines) {
      my ($value, $name) = ($_ =~ /<OPTION VALUE=([^"].*?[^"])>(.+)<\/OPTION>/i);
      next unless ($value =~ /\S/ && $name =~ /\S/);
      $opts{$value} = $name;
    }
    push(@ret, \%opts);
  }

  return @ret;
}