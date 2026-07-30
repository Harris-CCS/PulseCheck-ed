use strict;
use Test::More 'no_plan';
use TestMethods;

my $lconv = test_object('IBEX::localeconv');
ok ($lconv, 'Conversion Object Created');

unless (is($lconv->{'int_curr_symbol'}, 'USD', 'System set for United States currency')) {
	exit;
}

my $symbol = '$';
my $decimal = '.';
my $float_val = 25.3;
my $orig_float_val = 25.344;

is($lconv->{'currency_symbol'}, $symbol, "currency_symbol is $symbol");
is($lconv->currency_symbol(), $symbol, "OO currency_symbol() returns $symbol");
is(IBEX::localeconv::currency_symbol(), $symbol, "non-OO currency_symbol() returns $symbol");

is($lconv->{'decimal_point'}, $decimal, "decimal_point is $decimal");
is($lconv->decimal_point(), $decimal, "OO decimal_point() returns $decimal");
is(IBEX::localeconv::decimal_point(), $decimal, "non-OO decimal_point() returns $decimal");

is($lconv->float_value($orig_float_val), $float_val, 'OO float_value() returns value to the tenth');
is(IBEX::localeconv::float_value($orig_float_val), $float_val, 'OO float_value() returns value to the tenth');

my @tests = (
  {'input' => '0', 'result' => '$0.00'},
  {'input' => '1', 'result' => '$1.00'},
  {'input' => '.0', 'result' => '$0.00'},
  {'input' => '.1', 'result' => '$0.10'},
  {'input' => '.01', 'result' => '$0.01'},
  {'input' => '.001', 'result' => '$0.00'},
  {'input' => '0.0', 'result' => '$0.00'},
  {'input' => '1.00', 'result' => '$1.00'},
  {'input' => '2.000', 'result' => '$2.00'},
  {'input' => '1.11', 'result' => '$1.11'},
  {'input' => '1.111', 'result' => '$1.11'},
  {'input' => '123456.789', 'result' => '$123456.78'},
  {'input' => '-1.11', 'result' => '-$1.11'},
);

foreach my $test_data (@tests) {
  is(IBEX::localeconv::currency_from_value($test_data->{'input'}), $test_data->{'result'}, "Check for convert from $test_data->{'input'} to $test_data->{'result'}");
  is($lconv->currency_from_value($test_data->{'input'}), $test_data->{'result'}, "Check for OO convert from $test_data->{'input'} to $test_data->{'result'}");
  is($lconv->_currency_from_value($test_data->{'input'}), $lconv->currency_from_value($test_data->{'input'}), 'Calling the should-be-removed _currency_from_value is the same as currency_from_value');
}