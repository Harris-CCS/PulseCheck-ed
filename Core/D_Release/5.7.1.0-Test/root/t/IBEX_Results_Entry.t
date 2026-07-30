# Automated tests for IBEX::Results::Entry
use strict;

use Test::More 'no_plan';
use_ok('IBEX::AUTH');
use_ok('IBEX::Results::Entry');
use_ok('IBEX::Time');

$IBEX::AUTH::USER = 1;
$IBEX::AUTH::USER_SITE = 1;

# Basic constructor and specific method tests
my $entry = IBEX::Results::Entry->new();
is($entry->get_notes(), '', 'No notes on blank entry, but get_notes() works');

my @notes = ('A', 'B', 'C');
$entry = IBEX::Results::Entry->new({'notes' => \@notes});
is($entry->get_notes(), join("\n", @notes), 'get_notes() returned expected value');

$entry->add_notes('D');
push(@notes, 'D');
is($entry->get_notes(), join("\n", @notes), 'get_notes() returned expected value when adding notes');

ok(!$entry->is_component(), 'New entry without component constructor flag is not a component');
is(@{$entry->get_components()}, 0, 'No components on a non-component entry');

$entry->make_component();
ok($entry->is_component(), 'New entry is a component after calling make_component()');
my $component_entry = $entry;

my $entry = IBEX::Results::Entry->new({}, {'component' => 1});
ok($entry->is_component(), 'New entry with component constructor flag is a component');
isa_ok($entry->get_components(), ref [], 'get_components() for a component entry without components');
my $non_component = $entry;

my $input_data = {
  'A' => 1,
  'B' => [2, 3],
  'C' => {4 => 5, 6 => 7},
  'D' => undef,
  'notes' => [],
};
my $entry = IBEX::Results::Entry->new($input_data);
is_deeply($entry->get_all_fields(), $input_data, 'get_all_fields() returned expected structure');
isa_ok($entry->get_components(), ref [], 'Can call get_components() on an entry without components');

my $other_entry = IBEX::Results::Entry->new({'units' => 'ml'});
my @test_list = ($non_component, $other_entry);
cmp_ok((grep { $_->is_component() } @test_list), '<', @test_list, 'Test list contains non-component entries');
$entry->set_components(\@test_list);
cmp_ok((grep { $_->is_component() } @test_list), '=', @test_list, 'All test list entries are components after calling set_components()');
is(@{$entry->get_components()}, @test_list, 'Expected number of components returned');

is(@{$component_entry->get_components()}, 0, 'No components from a component entry');
$component_entry->set_components(\@test_list);
is(@{$component_entry->get_components()}, 0, 'Cannot set components on a component entry');

# Tests for generic routines that just return input data directly
# Link input data field name to name of subroutine that returns the data
my %tests = (
  'alternate_code'             => 'get_alternate_code',
  'alternate_code_system_name' => 'get_alternate_code_system_name',
  'alternate_description'      => 'get_alternate_description',
  'alternate_text'             => 'get_alternate_text',
  'code'                       => 'get_code',
  'code_system_name'           => 'get_code_system_name',
  'date'                       => 'get_test_date',
  'department'                 => 'get_department',
  'flag'                       => 'get_flag',
  'link'                       => 'get_link',
  'name'                       => 'get_name',
  'observation_date'           => 'get_observation_date',
  'order_number'               => 'get_order_number',
  'ordering_provider_fname'    => 'get_ordering_provider_first_name',
  'ordering_provider_lname'    => 'get_ordering_provider_last_name',
  'organization_city'          => 'get_organization_city',
  'organization_name'          => 'get_organization_name',
  'organization_state'         => 'get_organization_state',
  'organization_zip'           => 'get_organization_zip',
  'result'                     => 'get_result',
  'source'                     => 'get_source',
  'specimen_date'              => 'get_specimen_date',
  'status'                     => 'get_status',
  'status_description'         => 'get_status_description',
  'units'                      => 'get_units',
);
my $input_data = {};

foreach my $test (sort { lc $a cmp lc $b } keys %tests) {
  my $test_value = $test . '_value';
  my $do_date_test;
  if ($test =~ /_date$/) {
    $test_value = IBEX::Time::timestamp();
    $do_date_test = 1;
  }
  $input_data->{$test} = $test_value;
  my $entry = IBEX::Results::Entry->new($input_data);
  foreach my $input (sort { lc $a cmp lc $b } keys %{$input_data}) {
    my $sub = $tests{$input};
    is($entry->$sub(), $input_data->{$input}, "Result for $sub");

    $do_date_test = ($input =~ /_date$/ ? 1 : 0);
    # Date field retrieval allows the option of returning the value in a human-readable
    # form. Test that here if necessary.
    if ($do_date_test) {
      is($entry->$sub(1), IBEX::Time::date2str($input_data->{$input}), "Result for date field $sub");
    }
  }

  is($entry->get_field($test), $test_value, "Result for get_field('$test')");
}

my $entry = IBEX::Results::Entry->new($input_data);
my $ordering_provider_full_name = join(', ', @{$input_data}{'ordering_provider_lname', 'ordering_provider_fname'});
is($entry->get_ordering_provider(), $ordering_provider_full_name, 'Result for get_ordering_provider()');

$input_data->{'organization_street2'} = 'Street 2';
my $entry = IBEX::Results::Entry->new($input_data);
is(($entry->get_organization_street())[0], undef, 'Got empty street 1 with only street 2 provided');
is(($entry->get_organization_street())[1], $input_data->{'organization_street2'}, 'Got expected street 2 value in correct position');

$input_data->{'organization_street1'} = 'Street 1';
my $entry = IBEX::Results::Entry->new($input_data);
is(($entry->get_organization_street())[0], $input_data->{'organization_street1'}, 'Got expected street 1 value in correct position');
is(($entry->get_organization_street())[1], $input_data->{'organization_street2'}, 'Got expected street 2 value in correct position');

my $entry = IBEX::Results::Entry->new($input_data);
my $ordering_provider_full_name = join(', ', @{$input_data}{'ordering_provider_lname', 'ordering_provider_fname'});
is($entry->get_ordering_provider(), $ordering_provider_full_name, 'Result for get_ordering_provider()');

delete $input_data->{'ordering_provider_lname'};
my $entry = IBEX::Results::Entry->new($input_data);
is($entry->get_ordering_provider(), ', '. $entry->get_ordering_provider_first_name(), 'Result for get_ordering_provider()');

delete $input_data->{'ordering_provider_fname'};
my $entry = IBEX::Results::Entry->new($input_data);
is($entry->get_ordering_provider(), '', 'Result for get_ordering_provider()');

# Now test component retrieval. Should pull a 'tests_XXXX' field value when
# only providing the 'XXXX' portion of the field name, if that the object is
# a component and the 'XXXX' field does not exist for the object.
my $input_data = {};
foreach my $test (sort { lc $a cmp lc $b } keys %tests) {
  my $test_value = $test . '_value';
  my $do_date_test;
  if ($test =~ /_date$/) {
    $test_value = IBEX::Time::timestamp();
    $do_date_test = 1;
  }

  # Test when the 'XXXX' field does not exist - should return 'tests_XXXX' value
  $input_data->{'tests_' . $test} = $test_value;
  my $entry = IBEX::Results::Entry->new($input_data, {'component' => 1});
  my $sub = $tests{$test};
  is($entry->$sub(), $input_data->{'tests_' . $test}, "Result for component $sub");

  # Date field retrieval test if necessary
  if ($do_date_test) {
    is($entry->$sub(1), IBEX::Time::date2str($input_data->{'tests_' . $test}), "Result for date field component $sub");
  }

  # Test when the 'XXXX' field DOES exist - should return that value instead of
  # 'tests_XXXX'.
  $input_data->{$test} = $do_date_test ? IBEX::Time::add_minutes($test_value, 10) : ($test_value . '_new_value');
  my $entry = IBEX::Results::Entry->new($input_data, {'component' => 1});
  is($entry->$sub(), $input_data->{$test}, "Result for non-test component $sub");

  # Date field retrieval again
  if ($do_date_test) {
    is($entry->$sub(1), IBEX::Time::date2str($input_data->{$test}), "Result for non-test component date field $sub");
  }
}

# TODO: is_result_in_range is not yet implemented
is($entry->is_result_in_range(), undef, 'is_result_in_range() call worked');

# Test get_range
my @tests = (
  ['1', '2'],
  ['1 ', '3'],
  ['<1'],
  ['>1', '<4'],
);

foreach my $test (@tests) {
  my $range = join('-', @{$test});
  my $input_data = {'range' => $range};
  my $entry = IBEX::Results::Entry->new($input_data);

  is($entry->get_range(), $range, 'Expected range value from get_range()');
}

# Test get_text - it behaves differently based on source
my @text = ('A~', 'B~', 'C~', 'D~');
my $entry = IBEX::Results::Entry->new({'text' => join('', @text)});
is($entry->get_text(), join('', @text), 'Expected text for non-radiology result');

my $entry = IBEX::Results::Entry->new({'source' => IBEX::Results::RADIOLOGY_SOURCE_ID()});
is($entry->get_text(), '', 'Expected value for empty get_text()');
is($entry->get_text("\n"), '', 'Expected value for empty get_text()');

my $entry = IBEX::Results::Entry->new({'source' => IBEX::Results::RADIOLOGY_SOURCE_ID(), 'text' => \@text, 'line_feed' => '~'});
my $result = $entry->get_text();
my $expected = join("", @text);
is($result, $expected, 'Expected text for radiology result');

my $result = $entry->get_text("\n");
foreach(@text) { $_ =~ s/~/\n/g; };
my $expected = join("", @text);
is($result, $expected, 'Expected text for radiology result');


# Test get_line_range - it behaves differently based on component/non-component
my $component_lines = {'line_num' => 9};
my $component = IBEX::Results::Entry->new($component_lines, {'component' => 1});
my $lines = {'first_line_num' => 1, 'last_line_num' => 10, 'line_num' => 8, 'components' => [$component]};
my $entry = IBEX::Results::Entry->new($lines);
my @range = ($lines->{'first_line_num'}, $lines->{'components'}->[0]->{'line_num'});
is_deeply([$entry->get_line_range()], \@range, 'Expected range for standard entry');

$entry->make_component();
my @range = @{$lines}{'first_line_num','last_line_num'};
is_deeply([$entry->get_line_range()], \@range, 'Expected range for component entry');

# Test get_loinc_count
my @tests = (
  undef,
  0,
  '2500-1',
  ' ',
);

my @mappings = (
  {'cs_name_field' => 'alternate_code_system_name',       'cs_value_field' => 'alternate_code'},
  {'cs_name_field' => 'tests_alternate_code_system_name', 'cs_value_field' => 'tests_alternate_code'},
  {'cs_name_field' => 'tests_code_system_name',           'cs_value_field' => 'tests_code'},
);

foreach my $loinc (@tests) {
  foreach my $mapping (@mappings, {'cs_name_field' => 'foo', 'cs_value_field' => 'foo_code'}) {
    foreach my $value ('LN', 'LOINC', 'CPT') {
      my $input_data = {
        $mapping->{'cs_name_field'}  => $value,
        $mapping->{'cs_value_field'} => $loinc,
      };
      my $entry = IBEX::Results::Entry->new($input_data);
      my $loinc_count = $entry->get_loinc_count();
      my $valid_loinc = ((grep { $_->{'cs_name_field'} eq $mapping->{'cs_name_field'} } @mappings) &&
                         ($value eq 'LN' || $value eq 'LOINC'));
      my $expected = ($loinc =~ /\S/ && $valid_loinc) ? 1 : 0;
      is($loinc_count, $expected, "LOINC count=$expected for main entry without components");

      # Main entry has no loinc, and neither does component
      if (!$expected) {
        my $component_entry = IBEX::Results::Entry->new($input_data);
        $entry->set_components([$component_entry]);
        my $count = $entry->get_loinc_count();
        is($count, $expected, "LOINC count=$expected when neither main entry nor component has a LOINC code");
      }

      $input_data->{$mapping->{'cs_value_field'}} .= '1';
      my $component_entry = IBEX::Results::Entry->new($input_data);
      $entry->set_components([$component_entry]);

      # Main entry has no loinc, but component does
      if (!$expected) {
        $expected = $valid_loinc ? 1 : 0;
        my $count = $entry->get_loinc_count();
        my $message = $expected ? 'has a' : 'is missing a';
        is($count, $expected, "LOINC count=$expected when no main LOINC and component " . $message . ' LOINC code');

      # Main entry has a loinc, and so does component - still expect 1
      } else {
        my $count = $entry->get_loinc_count();
        is($count, $expected, "LOINC count=$expected when main entry and component both have LOINC codes");
      }
    }
  }
}
