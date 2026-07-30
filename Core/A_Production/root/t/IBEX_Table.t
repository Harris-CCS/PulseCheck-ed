use strict;

use Test::More qw/no_plan/;
use Test::Exception;
use TestMethods;
use IBEX::DB;
use IBEX::Drs;
use IBEX::Time;

chdir('..');
my $db = IBEX::DB->create();
my $site = get_test_site();
my $today = IBEX::Time::datestamp();
my $year = substr($today,0,4);

use_ok('IBEX::RenderObject::Element');
use_ok('IBEX::Table');
use_ok('IBEX::Table::Column');
use_ok('IBEX::Table::Row');

use_ok('IBEX::Table::Column::Date');
use_ok('IBEX::Table::Column::TextArea');
use_ok('IBEX::Table::Format');
use_ok('IBEX::Table::Format::Date');
use_ok('IBEX::Table::Format::Join');

my $table = test_object('IBEX::Table');
ok(!$table->is_filtered(), 'A newly created table is not marked as being filtered');
foreach my $param (@{IBEX::Table::PARAMS()}) {  
  my $test_param = $param . '_test';
  my $test_params_table = test_object('IBEX::Table', {$param => $test_param});
  
  my $test_new_message = "Can set $param on a new object and retrieve with \$obj->$param()";
  my $test_set_empty_message = "Cannot set $param to an empty or zero value on an existing object after it has been set and retrieve with \$obj->$param()";
  my $test_set_message = "Can set $param on an existing object and retrieve with \$obj->$param()";
  
  ## editable is a boolean, so we won't check string matching
  if ($param eq 'editable') {
    ok($test_params_table->$param(), $test_new_message);
    $test_params_table->$param(0);
    ok($test_params_table->$param(), $test_set_empty_message);
    $test_params_table->$param(1);
    ok($test_params_table->$param(), $test_set_message);
  }
  # fill this in later please
  elsif ($param eq 'indicator') {
  }
  else {
    is($test_params_table->$param(), $test_param, $test_new_message);
    
    ## create an empty value and a new value with something in it and verify it works
    my $empty_value = '';
    my $something_value = $param . '_something';
    $test_params_table->$param($empty_value);
    isnt($test_params_table->$param(), $empty_value, $test_set_empty_message);
    $test_params_table->$param($something_value);
    is($test_params_table->$param(), $something_value, $test_set_message);
  }
}

my $table_id = 'test_table_id';
is($table->table_id($table_id), $table_id, 'Setting the id returned the id');

is(scalar(@{$table->get_buttons->get_children()}), 1, 'Before adding buttons, one exists');

## The first button is the Enter button, so start at 1
for my $count (1 .. 4) {
  my $id = 'button_' . $count . '_id';
  my $name = 'button_' . $count . '_name';
  my $text = 'button_' . $count . '_text';
  my $button = IBEX::RenderObject::Element->new('button', {
    'id'        => $id,
    'name'      => $name,
    'innerHTML' => $text,
  });
  
  ## alternate adding the button as an array
  if ($count % 2) {
    lives_ok { $table->add_buttons($button) } 'add_buttons($button) lives';
  }
  else {
    lives_ok { $table->add_buttons([$button]) } 'add_buttons([$button]) lives'; 
  }
  
  my @buttons = @{$table->get_buttons()->get_children()};
  is(scalar(@buttons), $count + 1, 'Correct number of buttons exist');
  is_deeply($table->get_buttons()->get_element_by_id($id), $button, "Properly added button $count");
  
  is_deeply($table->get_table_footer()->get_element_by_id($id), $button, "Button $count appears in the footer");
}

#######################################################################################################################
# IBEX::Table::Field tests
diag( 'IBEX::Table::Field start' );
use_ok('IBEX::Table::Field');

# start with no parameters
my $test_field = test_object('IBEX::Table::Field');

# add parameters
is( $test_field->name(), '', 'name() is empty' );
is( $test_field->method(), '', 'method() is emtpy' );
is( $test_field->name('test_name'), 'test_name', 'name(test_name) is set' );
is( $test_field->method(), 'test_name', 'method() returns test_name' );
is( $test_field->method('test_method'), 'test_method', 'method(test_method) is set' );

# create IBEX::Table::Field objects
my $field_id    = test_object('IBEX::Table::Field','name'=>'id');
my $field_value = test_object('IBEX::Table::Field','name'=>'value');
my $field_empty = test_object('IBEX::Table::Field','name'=>'empty');
my $field_date = test_object('IBEX::Table::Field','name'=>'date');
my $field_year = test_object('IBEX::Table::Field','name'=>'year');
my $field_user = test_object('IBEX::Table::Field','name'=>'user');

$table = IBEX::Table->new({'columns' => [{'fields' => $field_user}]});
my @sorts = {$field_user->name() => IBEX::Table::Constants::SORT_DESC()};
ok(!@{$table->sorts()}, 'sorts is empty when it has not been set');
$table->sorts(@sorts);
is_deeply($table->sorts(), \@sorts, 'Single sort was properly set');
is($table->sort_order($field_user->name()), IBEX::Table::Constants::SORT_DESC(), 'Sort is marked as descending');

$table->add_columns([{'fields' => $field_year}]);
push @sorts, {$field_year->name() => IBEX::Table::Constants::SORT_ASC()};
$table->sorts(@sorts);
is_deeply($table->sorts(), \@sorts, 'Multiple sorts were properly set');
is($table->sort_order($field_year->name()), IBEX::Table::Constants::SORT_ASC(), 'Additional sort is marked as ascending');

$table->sorts(\@sorts);
is_deeply($table->sorts(), \@sorts, 'Sending an array ref to sorts() works the same as sending an array');

diag('IBEX::Table::Field end');

#######################################################################################################################

#######################################################################################################################
# IBEX::Table::Format tests
diag( 'IBEX::Table::Format start' );

my @format_types = qw(
  Condition
  Date
  First
  Function
  Image
  Join
  Remap
  User
);

my $test_row = IBEX::Table::Row->new(
  'fields' => {
    'id'    => 12345,
    'value' => 'test value',
    'empty' => '',
    'date'  => $today,
    'year'  => $year,
    'user'  => 0,
  }
);

use_ok('IBEX::Table::Format');

# generic testing
my $test_format = test_object('IBEX::Table::Format');
ok( !$test_format->format_text($test_row), 'format_text() returns nothing after new with no params' );
$test_format = test_object('IBEX::Table::Format',{'data'=>$field_id});
is( $test_format->format_text($test_row), 12345, 'format_text() returns properly after new with hashref' );
$test_format = test_object('IBEX::Table::Format','data'=>$field_value);
is( $test_format->format_text($test_row), 'test value', 'format_text() returns properly after new with hash' );
$test_format = test_object('IBEX::Table::Format','text<>');
is( $test_format->format_text($test_row), 'text<>', 'format_text() returns properly after new with text' );
is( $test_format->format_text($test_row,1), 'text&lt;&gt;', 'format_text() returns properly for html safe' );

# type specific testing
# Condition
use_ok('IBEX::Table::Format::Condition');
my $test_format_condition = test_object('IBEX::Table::Format::Condition');
ok( $test_format_condition->condition(1), 'condition() is set' );
ok( $test_format_condition->data('true'), 'data() is set' );
is( $test_format_condition->format_text($test_row), 'true', 'format_text() returns true' );
ok( $test_format_condition->condition(0), 'condition() is set' );
ok( !$test_format_condition->format_text($test_row), 'format_text() returns nothing' );
ok( $test_format_condition->data('true','false'), 'data() is set' );
is( $test_format_condition->format_text($test_row), 'false', 'format_text() returns false' );
# Date
use_ok('IBEX::Table::Format::Date');
my $test_format_date = test_object('IBEX::Table::Format::Date');
ok( $test_format_date->data($field_date), 'data() is set' );
is( $test_format_date->format_text($test_row), IBEX::Time::date2str($today,1), 'format_text() returns formatted date' );
is( $test_format_date->format_text($test_row,1), IBEX::Time::date2str($today,1), 'format_text() returns html safe formatted date' );
ok( $test_format_date->data($field_year), 'data() is set' );
is( $test_format_date->format_text($test_row), $year, 'format_text() returns year' );
ok( $test_format_date->data($field_empty), 'data() is set' );
ok( !$test_format_date->format_text($test_row), 'format_text() returns nothing' );
ok( $test_format_date->data($field_value), 'data() is set' );
is( $test_format_date->format_text($test_row), 'test value', 'format_text() returns string' );
# First
use_ok('IBEX::Table::Format::First');
my $test_format_first = test_object('IBEX::Table::Format::First');
ok( $test_format_first->data($field_empty,$field_id), 'data() is set' );
is( $test_format_first->format_text($test_row), 12345, 'format_text() returns data' );
# Function
use_ok('IBEX::Table::Format::Function');
my $test_format_function = test_object('IBEX::Table::Format::Function');
ok( $test_format_function->function( sub {return shift} ), 'function() is set' );
ok( $test_format_function->data($field_id), 'data() is set' );
is( $test_format_function->format_text($test_row), 12345, 'format_text() returns data' );
is( $test_format_function->format_text($test_row,1), 12345, 'format_text() returns html safe data' );
# Image
use_ok('IBEX::Table::Format::Image');
my $test_format_image = test_object('IBEX::Table::Format::Image');
ok( $test_format_image->image('test.jpg'), 'image() is set' );
ok( $test_format_image->title($field_value), 'title() is set' );
check_html( $test_format_image->format_text($test_row), 'format_text() without link returns valid html' );
ok( $test_format_image->link('somewhere.html'), 'link() is set' );
check_html( $test_format_image->format_text($test_row), 'format_text() with link returns valid html' );
# Join
use_ok('IBEX::Table::Format::Join');
my $test_format_join = test_object('IBEX::Table::Format::Join');
ok( $test_format_join->data('one',$field_id,$test_format_image), 'data() is set' );
ok( $test_format_join->format_text($test_row), 'format_text() returns data' );
# Remap
use_ok('IBEX::Table::Format::Remap');
my $test_format_remap = test_object('IBEX::Table::Format::Remap');
ok( $test_format_remap->data($field_id), 'data() is set' );
ok( $test_format_remap->remap({'12345'=>'<test>'}), 'remap() is set' );
is( $test_format_remap->format_text($test_row), '<test>', 'format_text() returns data' );
is( $test_format_remap->format_text($test_row,1), '&lt;test&gt;', 'format_text() returns html safe data' );
# User
use_ok('IBEX::Table::Format::User');
my $test_format_user = test_object('IBEX::Table::Format::User');
ok( $test_format_user->data($field_user), 'data() is set' );
foreach my $role ('A','D','N','S') {
  my $user = get_test_user($site,$role);
  my $drs = IBEX::Drs->new($user);
  # hate to do this
  $test_row->{'fields'}->{'user'} = $user;
  ok( !$test_format_user->initials(0), 'initials() is unset' );
  is( $test_format_user->format_text($test_row), $drs->get_name(), 'format_text() returns name' );
  ok( $test_format_user->initials(1), 'initials() is set' );
  is( $test_format_user->format_text($test_row,1), $drs->get_name(1), 'format_text() returns initials' );
}

diag( 'IBEX::Table::Format end' );
#######################################################################################################################

#######################################################################################################################
# IBEX::Table::Column tests
diag( 'IBEX::Table::Column start' );
use_ok('IBEX::Table::Column');

my @column_types = qw(
  Checkbox
  Confirm
  Date
  DropDown
  Notes
  Radio
  SuperSearch
  TextArea
  TextField
);

my $columns = {};
# Generic testing
ok( $test_row->id_field($test_field), 'test_row->id_field() is set' );
foreach my $type (@column_types) {
  my $package = 'IBEX::Table::Column::'.$type;
  use_ok($package);
  my $test_column = test_object($package);
  ok( $test_column->fields($test_field), 'fields() is set' );
  ok( $test_column->display($test_field), 'display() is set' );

  my $table = IBEX::Table->new({'columns' => [$test_column]});
  is($table->column_span, 1, "Added one column of type $type");

  foreach my $table_editable (0,1) {
    $table->editable($table_editable);
    foreach my $row_editable (0,1) {
      $test_row->editable($row_editable);
      foreach my $column_editable (0,1) {
        $test_column->editable($column_editable);

        # check title cell
        isa_ok( my $title = $test_column->get_title_display($table), 'IBEX::RenderObject::Element', 'get_title_display() return' );
        check_html( $title->get_html(), $package.'->get_title_display() returns valid html' );

        # check filter cell
        isa_ok( my $filter = $test_column->get_filter_display($table), 'IBEX::RenderObject::Element', 'get_filter_display() return' );
        check_html( $filter->get_html(), $package.'->get_filter_display() returns valid html' );

        # check field cell
        isa_ok( my $field = $test_column->get_field_display($test_row), 'IBEX::RenderObject::Element', 'get_field_display() return' );
        check_html( $field->get_html(), $package.'->get_field_display() returns valid html' );
      }
    }
  }
  $columns->{$type} = $test_column;
}

# Checkbox
ok($columns->{'Checkbox'}->selectable(1), 'Checkbox set selectable');
isa_ok($columns->{'Checkbox'}->get_input_element($test_row), 'IBEX::RenderObject::Element', 'Checkbox get_input_element()');

# Date
ok($columns->{'Date'}->future(1), 'Date set future');
is($columns->{'Date'}->required_fields('yy'), 'yy', 'Date set required_fields');
my $decade_ago = $year-10 . substr($today, 4);
is($columns->{'Date'}->start_date($decade_ago), $decade_ago, 'Date set start_date('.$decade_ago.')');
ok($columns->{'Date'}->time(1), 'Date set time');
isa_ok($columns->{'Date'}->get_input_element($test_row), 'IBEX::RenderObject::Element', 'Date get_input_element()');

# DropDown
ok($columns->{'DropDown'}->fields({'value'=>$field_id,'text'=>$field_value}), 'DropDown set fields(value,text)');
ok($columns->{'DropDown'}->options(
    {'value' => '12345', 'text' => 'test value'},
    {'value' => 'v1',    'text' => 't1'},
    {'value' => 'v2',    'text' => 't2'},
    {'value' => 'v3',    'text' => 't3'},
  ), 'DropDown set options');
isa_ok($columns->{'DropDown'}->get_input_element($test_row), 'IBEX::RenderObject::Element', 'DropDown get_input_element()');

diag( 'IBEX::Table::Column end' );
#######################################################################################################################

#######################################################################################################################
# IBEX::Table::Row tests
diag( 'IBEX::Table::Row start' );
use_ok('IBEX::Table::Row');

diag( 'IBEX::Table::Row end' );

diag('testing groups');
## create some rows that will be used for group testing
my $now = IBEX::Time::timestamp();
my $input_val_1 = 'this is a text input';
my $input_val_2 = 'this is a different text input';
my $area_val_1 = 'this is an area';
my $area_val_2 = 'this is a different area';
my $area_val_3 = 'this is a third area';

my $group_date       = IBEX::Table::Field->new('name' => 'group_date');
my $group_text_area  = IBEX::Table::Field->new('name' => 'group_text_area');
my $group_text_field = IBEX::Table::Field->new('name' => 'group_text_field');

my $group_date_fmt       = IBEX::Table::Format->new('type' => 'Date', 'data' => $group_date);
my $group_text_area_fmt  = IBEX::Table::Format->new('type' => 'Join', 'data' => $group_text_area);
my $group_text_field_fmt_data = {'type' => 'Join', 'data' => $group_text_field};
my $group_text_field_fmt = IBEX::Table::Format->new($group_text_field_fmt_data);

my $group_date_col       = IBEX::Table::Column->new('type' => 'Date', 'fields' => $group_date);
my $group_text_area_col  = IBEX::Table::Column->new('type' => 'TextArea', 'fields' => $group_text_area);
my $group_text_field_col = IBEX::Table::Column->new('type' => 'TextField', 'fields' => $group_text_field);

my @rows = (
  {$group_date->name() => $now, $group_text_area->name() => $area_val_1, $group_text_field->name() => $input_val_1},
  {$group_date->name() => $now, $group_text_area->name() => $area_val_2, $group_text_field->name() => $input_val_1},
  {$group_date->name() => $now, $group_text_area->name() => $area_val_3, $group_text_field->name() => $input_val_2},
);

my $group_test_table = test_object('IBEX::Table', {'rows' => \@rows});
$group_test_table->add_columns($group_date_col, $group_text_area_col, $group_text_field_col);
is($group_test_table->find_column($group_date->name()), $group_date_col, 'find_column returned the correct column'); 
isa_ok($group_test_table->get_table_title_row(), 'IBEX::RenderObject::Element', 'Title row');
is_deeply($group_test_table->filters(), {}, 'no filters set for the test table');
is(scalar(@{$group_test_table->filtered_values($group_date->name())}), 0, 'no filtered_values without a filter');

ok($group_test_table->group_by($group_date_fmt), 'Can set the group by format to a date');
is($group_test_table->group_by(), $group_date_fmt, 'group_by was set to the correct date format');

ok(!$group_test_table->group_switch(0), 'Turned off the group switch');
is(scalar(@{$group_test_table->get_groups()}), 1, 'One group was returned when the switch is off');
ok($group_test_table->group_switch(1), 'Turned on the group switch');

my $junk_filter = {'junk' => []};
is($group_test_table->filters($junk_filter), $junk_filter, 'Properly set a filter');
is(scalar(@{ $group_test_table->filtered_values('junk') }), 0, 'Column that does not exist has no filtered values');

## make sure we have the right number of groups, not counting the ungrouped ones
$group_test_table->{'groups'} = []; # reset groups
is(scalar(@{$group_test_table->get_groups()}), 2, 'All rows were grouped together when they had the same date (three with the same date, plus ungrouped');
#$group_test_table->filters({$group_date->name() => [$now]});
#is(scalar(@{ $group_test_table->filtered_values($group_date->name()) }), 3, 'Date column has all values when filter applied and all meet filter criteria');

$group_test_table->{'groups'} = []; # reset groups
is($group_test_table->group_by($group_text_field_fmt), $group_text_field_fmt, 'Set the grouping to use the text area');
is(scalar(@{$group_test_table->get_groups()}), 3, 'Got correct number of groups (two with the same text, one different, plus ungrouped)');

$group_test_table->{'groups'} = []; # reset groups
$group_test_table->group('by' => $group_text_field_fmt_data);
is_deeply($group_test_table->group_by(), $group_text_field_fmt, 'Set the grouping to use the text area when doing group(by => ...)');
is(scalar(@{$group_test_table->get_groups()}), 3, 'Got correct number of groups (two with the same text, one different, plus ungrouped)');

$group_test_table->{'groups'} = []; # reset groups
is($group_test_table->group_by($group_text_area_fmt), $group_text_area_fmt, 'Set the grouping to use the text area');
is(scalar(@{$group_test_table->get_groups()}), 4, 'Got correct number of groups (three different, plus ungrouped)');

my $title = 'testing table title';
$group_test_table->table_title($title);
is($group_test_table->table_title(), $title, 'title was properly set');

diag('end testing groups');
#######################################################################################################################

