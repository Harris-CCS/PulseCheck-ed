# test of lib04.ibx 'sub _zero_results'

use strict;
use Test::More tests => 24;

require_ok('lib04.ibx');

# The routine a hash of the values assigned to the value of 0

my %results = IBEX::VITALS::_zero_results();

foreach ( 'vssys', 'vsdia', 'vspulse', 'vsresp', 'vstemp', 'vspain', 'vso21', 'vsbp', 'vsO2', 'vsmap', 'vsendtidal' ) {
	ok ( exists $results{$_}, "existance of parameter '$_'" );
	ok ( $results{$_} eq 0, "parameter '$_' set to 0" );
	delete $results{$_};
}
my $EXTRAS = join /', '/, keys %results;
$EXTRAS = "'$EXTRAS'" if $EXTRAS =~ /\S/;
if ( ! ok ( scalar keys %results eq 0, "no unexpected values" ) ) {
	diag ( "Extra values for - '" . join ( /', '/, keys %results ) . "'" );
}
