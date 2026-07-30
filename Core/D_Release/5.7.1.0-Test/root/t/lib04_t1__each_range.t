# test of lib04.ibx 'sub _each_range'

use strict;
use Test::More tests => 49;
require_ok('lib04.ibx');

# The routine returns fixed array of information for each of a number of inputs

# verify the expected responses

while ( <DATA> ) {
	chomp;
	my ( $parm, @exp_val ) = split /\,/;
	my @resp_val = IBEX::VITALS::_each_range ( $parm );
	for ( 0 .. 5 ) {
		ok ( $exp_val[$_] eq $resp_val[$_], "$parm value is '$resp_val[$_]', expected '$exp_val[$_]'" );
	}
}

__DATA__
vssys,,Normal low,Panic low,Normal high,Panic high
vsdia,,Normal low,Panic low,Normal high,Panic high
vspulse,,Normal low,Panic low,Normal high,Panic high
vsresp,,Normal low,Panic low,Normal high,Panic high
vstemp,,Normal low,Panic low,Normal high,Panic high
vspain,,,,Normal high,Panic high
vso21,,Normal low,Panic low,,
vs_bad,-1,,,,