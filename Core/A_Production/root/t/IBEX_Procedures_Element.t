# Automated tests for IBEX::Procedures::Element

use strict;
use Test::More 'no_plan';

use_ok('IBEX::Procedures::Element');


my $element = IBEX::Procedures::Element->new({});
isa_ok($element, 'IBEX::Procedures::Element', 'Return object');

# Tests for generic routines that just return input data directly
# Link input data field name to name of subroutine that returns the data
my %tests = (
  'oid'          => 'get_code_system',
  'system_name'  => 'get_code_system_name',
  'display_name' => 'get_display_name',
  'qualifiers'   => 'get_qualifiers',
);
my $input_data = {};

foreach my $test (sort { lc $a cmp lc $b } keys %tests) {
  my $test_value = $test . '_value';
  $input_data->{$test} = $test_value;
  my $element = IBEX::Procedures::Element->new($input_data);
  foreach my $input (sort { lc $a cmp lc $b } keys %{$input_data}) {
    my $sub = $tests{$input};
    is($element->$sub(), $input_data->{$input}, "Expected result for $sub");
  }
}
