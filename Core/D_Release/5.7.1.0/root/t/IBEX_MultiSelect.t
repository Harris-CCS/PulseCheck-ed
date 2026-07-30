use strict;

use Test::More qw/no_plan/;
use TestMethods;

use_ok('IBEX::MultiSelect');

my $test_object = test_object('IBEX::MultiSelect');

foreach my $param (keys %{IBEX::MultiSelect::PARAMS()}) {
  is_deeply($test_object->$param(), IBEX::MultiSelect::PARAMS()->{$param}, "$param was set to the default");
}

my $id = 'test_id';
my $blur = 'onblurFunction';
my $focus = 'onfocusFunction';
my $change = 'onchangeFunction';
my %opt1 = ('value' => 1, 'text' => 'A');
my %opt2 = ('value' => 2, 'text' => 'B');
my %opt3 = ('value' => 3, 'text' => 'C');
my @options = (\%opt1, \%opt2, \%opt3);
my $select_all = IBEX::MultiSelect::NONE();
my @selected = ($opt2{'value'});

my $test_object_1 = IBEX::MultiSelect->new({
  'id'         => $id,
  'on_blur'    => $blur,
  'on_focus'   => $focus,
  'on_change'  => $change,
  'options'    => \@options,
  'select_all' => $select_all,
  'selected'   => \@selected,
});

is($test_object_1->id(), $id, 'id was properly set in new()');
is($test_object_1->on_blur(), $blur, 'on_blur was properly set in new()');
is($test_object_1->on_focus(), $focus, 'focus was properly set in new()');
is($test_object_1->on_change(), $change, 'change was properly set in new()');
is_deeply($test_object_1->options(), \@options, 'options was properly set in new()');
is($test_object_1->select_all(), $select_all, 'select_all was properly set in new()');
is_deeply($test_object_1->selected(), {map { $_ => 1 } @selected}, 'selected was properly set in new()');

my $test_object_2 = IBEX::MultiSelect->new();
is($test_object_2->id($id), $id, 'id was properly set');
is($test_object_2->on_blur($blur), $blur, 'on_blur was properly set');
is($test_object_2->on_focus($focus), $focus, 'on_focus was properly set');
is($test_object_2->on_change($change), $change, 'on_change was properly set');
is_deeply($test_object_2->options(\@options), \@options, 'options was properly set');
is($test_object_2->select_all($select_all), $select_all, 'select_all was properly set');
is_deeply($test_object_2->selected(\@selected), {map { $_ => 1 } @selected}, 'selected was properly set'); 

is_deeply($test_object_2, $test_object_1, 'setting the parameters after new() gets the same object as setting them in new()');

my $test_display = $test_object_2->get_display();
ok($test_display, 'get_display returns something');
is($test_display->get_element_by_id($id . '_label')->get_jsonable()->{'attribs'}->{'innerHTML'}, $opt2{'text'}, 'With one element selected, the text of the element is used');

my $test_object_3 = IBEX::MultiSelect->new({'id' => $id});
is_deeply($test_object_3->options(@options), \@options, 'options was properly set with an array instead of an array ref');
is_deeply($test_object_3->selected($opt1{'value'}, $opt2{'value'}), {map { $_ => 1 } ($opt1{'value'}, $opt2{'value'})}, 'selected was properly set with an array instead of an array ref');

$test_display = $test_object_3->get_display();
ok($test_display, 'get_display returns something');
is($test_display->get_element_by_id($id . '_label')->get_jsonable()->{'attribs'}->{'innerHTML'}, 'Filtered', 'With more than one element selected, "Filtered" is the label');