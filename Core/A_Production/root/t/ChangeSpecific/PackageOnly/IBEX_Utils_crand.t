use Test::More tests => 1027;
push(@INC, '..');
use_ok('IBEX::Utils');

my $i;
for($i=2;$i<1026;$i+=2){		#only return even numbered strings
	my $rand = IBEX::Utils::crand($i);
	is(length($rand),$i,"random string length $i");
	ok($rand !~ /[^0-9a-f]/, "string length $i is 7-bit clean");
}

is(length(IBEX::Utils::crand(1)),0, " random length of one should return zero length");
is(length(IBEX::Utils::crand()),8,"default random is length of 8")