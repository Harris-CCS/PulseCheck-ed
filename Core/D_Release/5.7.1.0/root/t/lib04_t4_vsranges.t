# test of lib04.ibx 'sub vsranges'

use strict;
use Test::More tests => 8;
require_ok('lib04.ibx');

# The routine is passed an address of an array containing vital sign information
# The routine returns hash of the information pairing up the values of ranges for display purposes.

my @vals = (0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28);

my %results = IBEX::VITALS::_vsranges(\@vals);

while ( <DATA> ) {
	chomp;
	my ( $parm, $exp_val ) = split /\,/;
	ok ( $exp_val eq $results{$parm}, "$parm value is '$results{$parm}', expected '$exp_val'" );
}

__DATA__
vssys,3-4
vsdia,7-8
vspulse,11-12
vsresp,15-16
vstemp,19-20
vspain,23-24
vso21,27-28
