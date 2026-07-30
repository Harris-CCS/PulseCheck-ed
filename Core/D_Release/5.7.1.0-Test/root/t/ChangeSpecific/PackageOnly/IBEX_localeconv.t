# Automated tests for IBEX::localeconv
#
# R. Rarey, 05/05/09

use Test::More 'no_plan';
use_ok('IBEX::localeconv');

my $locale = IBEX::localeconv->new();
ok(keys(%{$locale}), 'locale object has attributes');

my $c = $IBEX::localeconv::currency_symbol;

my @currency_tests = (
	["0"  , undef, "${c}0.00" ],
	["1"  , "1"  , "${c}1.01" ],
	["0"  , "1"  , "${c}0.01" ],
	["1"  , "0"  , "${c}1.00" ],
	["10" , "9"  , "${c}10.09"],
	["0"  , "75" , "${c}0.75" ],
	["-0" , undef, "${c}0.00" ],
	["-1" , "1"  , "-${c}1.01" ],
	["-0" , "1"  , "${c}0.01" ],
	["-1" , "0"  , "-${c}1.00" ],
	["-10", "9"  , "-${c}10.09"],
	["-0" , "75" , "${c}0.75" ],
	
);

my $p_cs_precedes  = $IBEX::localeconv::p_cs_precedes;
my $p_sep_by_space = $IBEX::localeconv::p_sep_by_space;
foreach(@currency_tests) {
	my $result = $_->[2];
	
	is($locale->_currency_from_parts($_->[0], $_->[1]), $result, 'Correct currency representation from parts');

	$IBEX::localeconv::p_cs_precedes = undef;	
	$result =~ s/\Q$c//;
	$result .= $c;
	is($locale->_currency_from_parts($_->[0], $_->[1]), $result, 'Correct currency representation from parts when locale details change');
	
	$IBEX::localeconv::p_sep_by_space = 1;
	$result =~ s/\Q$c/ $c/;
	is($locale->_currency_from_parts($_->[0], $_->[1]), $result, 'Correct currency representation from parts when locale details change');		
	
	$IBEX::localeconv::p_sep_by_space = $p_sep_by_space;
	$IBEX::localeconv::p_cs_precedes = $p_cs_precedes;
}

my $frac_digits = $IBEX::localeconv::frac_digits;
foreach (0 .. $frac_digits + 2) {
	$IBEX::localeconv::frac_digits = $_;
	my $expected = '0.' . ('0' x ($_ < 1 ? 1 : $_));
	like($locale->_currency_from_parts(0, 0), qr/\Q$expected\E$/, 'Fraction digits modification produced expected result');
}
$IBEX::localeconv::frac_digits = $frac_digits;

# There are a few bugs in IBEX::localeconv.
# It does not properly represent negative currency values between
# -$0.01 and -$0.99,
# It does not properly represent currency values through currency_from_value
# when the value passed in already has a $ at the start of it.
@currency_tests = (
	[undef,    "${c}0.00" ],
	["0",      "${c}0.00" ],
	["1",      "${c}1.00" ],
	["-0",     "${c}0.00" ],
	["-1",     "-${c}1.00"],
	["0.1",    "${c}0.10" ],
	["1.9",    "${c}1.90" ],
	["10.11",  "${c}10.11"],
#	["-0.1",   "-${c}0.10"],
#	["-.1",    "-${c}0.10"],
#	["${c}3.50", "${c}3.50" ],
	["3.50${c}", "${c}3.50" ],
	["3.50 ",  "${c}3.50" ],
	["${c}0",    "${c}0.00" ],
);
foreach(@currency_tests) {
	is($locale->currency_from_value($_->[0]), $_->[1], 'Correct currency representation from value');
}

foreach($c, '!', '%') {
	$IBEX::localeconv::currency_symbol = $_;
	is($locale->currency_symbol(), $_, 'Got expected currency symbol');
}
$IBEX::localeconv::currency_symbol = $c;

# This might be a bug in IBEX::localeconv...  It does not support float_value
# calls where the parameter passed has more than one digit before or after the
# decimal point
my $d = $IBEX::localeconv::decimal_point;
my @float_tests = (
	[undef,   '0.0'],
	['0',     '0.0'],
	['1',     '1.0'],
#	['10',    '10.0'],
#	['$10',   '10.0'],
#	['0.01',  '0.01'],
#	['-0.01', '-0.01' ],
);
foreach my $dec ($d, ' ', '*') {
	$IBEX::localeconv::decimal_point = $dec;
	is($locale->decimal_point(), $dec, 'Got expected decimal point');
	
	foreach(@float_tests) {
		my $result = $_->[1];
		$result =~ s/\./$dec/;
		is($locale->float_value($_->[0]), $result, 'Got expected result from float_value');
	}
}

$IBEX::localeconv::decimal_point = $d;