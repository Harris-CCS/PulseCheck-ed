# test of lib04.ibx 'sub _vscheck'

use strict;
use Test::More tests => 550;
require_ok('lib04.ibx');

# The routine is passed an address of an array containing vital sign limits information
# The routine returns hash of the information pairing up the values of ranges for display purposes.
#  The result values are;
#   0 = normal
#   1 = below normal
#   2 = severely below
#   3  = above normal
#   4 = severely above
#   5 = out of the normal range low
#   6 = out of the normal range high

my @vs_info = (
	30,  30,            # age in months,
	60,  70,  80,  90,  # Diastolic BP
	80, 100, 150, 180,  # Systolic BP
	30,  40,  50,  60,  # pulse
	20,  30,  50,  60,  # Respiration rate
	97,  98, 102, 104,  # Temperature
	0,    0,   4,   6,  # Pain Scale
	90,  93,   0,   0   # O2
);

while ( <DATA> ) {
	chomp;
	if ( ! $_ =~ /\S/ ) { next; }
	if ( substr($_,0,1) eq '#' ) { next; }
	my ( $vs_input, $vs_rslt ) =  split / : /;

  my %vs_val = ();
	foreach ( split /\|/, $vs_input ) {
		my ( $sel, $val ) = split /\=/;
		$vs_val{$sel} = $val;
	}

  my %vs_exp = ();
	foreach ( split /\|/, $vs_rslt ) {
		my ( $sel, $val ) = split /\=/;
		$vs_exp{$sel} = $val;
	}

	my %vs_rslt = IBEX::VITALS::_vscheck ( \@vs_info, \%vs_val );

	foreach ( keys %vs_exp ) {
		ok ( exists $vs_rslt{$_}, "inputs = $vs_input - existance of result parameter '$_'" );
		ok ( $vs_exp{$_} eq $vs_rslt{$_}, "inputs = $vs_input - '$_' exp=$vs_exp{$_}, rslt=$vs_rslt{$_}" );
		delete $vs_exp{$_};
		delete $vs_rslt{$_};
	}
	my $EXTRAS = join /', '/, keys %vs_rslt;
	$EXTRAS = " - Extras = '$EXTRAS'" if $EXTRAS =~ /\S/;
	ok ( scalar keys %vs_rslt eq 0, "inputs = $vs_input - no unexpected values $EXTRAS" );
}

#   0 = normal
#   1 = below normal
#   2 = severely below
#   3  = above normal
#   4 = severely above
#   5 = out of the normal range low
#   6 = out of the normal range high

__DATA__
vssys=0 : vssys=2|vsbp=6
vssys=60 : vssys=2|vsbp=6
vssys=61 : vssys=1|vsbp=5
vssys=62 : vssys=1|vsbp=5
vssys=63 : vssys=1|vsbp=5
vssys=64 : vssys=1|vsbp=5
vssys=65 : vssys=1|vsbp=5
vssys=66 : vssys=1|vsbp=5
vssys=67 : vssys=1|vsbp=5
vssys=68 : vssys=1|vsbp=5
vssys=69 : vssys=1|vsbp=5
vssys=70 : vssys=0|vsbp=0
vssys=71 : vssys=0|vsbp=0
vssys=72 : vssys=0|vsbp=0
vssys=73 : vssys=0|vsbp=0
vssys=74 : vssys=0|vsbp=0
vssys=75 : vssys=0|vsbp=0
vssys=76 : vssys=0|vsbp=0
vssys=77 : vssys=0|vsbp=0
vssys=78 : vssys=0|vsbp=0
vssys=79 : vssys=0|vsbp=0
vssys=80 : vssys=0|vsbp=0
vssys=81 : vssys=3|vsbp=5
vssys=82 : vssys=3|vsbp=5
vssys=83 : vssys=3|vsbp=5
vssys=84 : vssys=3|vsbp=5
vssys=85 : vssys=3|vsbp=5
vssys=86 : vssys=3|vsbp=5
vssys=87 : vssys=3|vsbp=5
vssys=88 : vssys=3|vsbp=5
vssys=89 : vssys=3|vsbp=5
vssys=90 : vssys=4|vsbp=6
vssys=1000 : vssys=4|vsbp=6

vsdia=0 : vsdia=2|vsbp=6
vsdia=80 : vsdia=2|vsbp=6
vsdia=81 : vsdia=1|vsbp=5
vsdia=99 : vsdia=1|vsbp=5
vsdia=100 : vsdia=0|vsbp=0
vsdia=150 : vsdia=0|vsbp=0
vsdia=151 : vsdia=3|vsbp=5
vsdia=179 : vsdia=3|vsbp=5
vsdia=180 : vsdia=4|vsbp=6

vspulse=0 : vspulse=2
vspulse=30 : vspulse=2
vspulse=31 : vspulse=1
vspulse=39 : vspulse=1
vspulse=40 : vspulse=0
vspulse=50 : vspulse=0
vspulse=51 : vspulse=3
vspulse=59 : vspulse=3
vspulse=60 : vspulse=4

vsresp=0 : vsresp=2
vsresp=20 : vsresp=2
vsresp=21 : vsresp=1
vsresp=29 : vsresp=1
vsresp=30 : vsresp=0
vsresp=50 : vsresp=0
vsresp=51 : vsresp=3
vsresp=59 : vsresp=3
vsresp=60 : vsresp=4

vstemp=0 : vstemp=2
vstemp=97 : vstemp=2
vstemp=98 : vstemp=0
vstemp=99 : vstemp=0
vstemp=100 : vstemp=0
vstemp=101 : vstemp=0
vstemp=102 : vstemp=0
vstemp=103 : vstemp=3
vstemp=104 : vstemp=4
vstemp=105 : vstemp=4
vstemp=106 : vstemp=4

vspain=0 : vspain=0
vspain=1 : vspain=0
vspain=2 : vspain=0
vspain=3 : vspain=0
vspain=4 : vspain=0
vspain=5 : vspain=3
vspain=6 : vspain=4
vspain=7 : vspain=4
vspain=8 : vspain=4
vspain=9 : vspain=4
vspain=10 : vspain=4

vso21=80 : vso21=2
vso21=89 : vso21=2
vso21=90 : vso21=2
vso21=91 : vso21=1
vso21=92 : vso21=1
vso21=93 : vso21=0
vso21=94 : vso21=0
vso21=95 : vso21=0

vssys=0|vsdia=0 : vssys=2|vsdia=2|vsbp=6
vssys=0|vsdia=200 : vssys=2|vsdia=4|vsbp=6
vssys=110|vsdia=160 : vssys=4|vsdia=3|vsbp=6
vssys=110|vsdia=120 : vssys=4|vsdia=0|vsbp=6
vssys=85|vsdia=130 : vssys=3|vsdia=0|vsbp=5
vssys=80|vsdia=130 : vssys=0|vsdia=0|vsbp=0

vssys=0|vsdia=0|vspulse=0|vsresp=0|vstemp=0|vspain=8|vso21=0 : vssys=2|vsdia=2|vsbp=6|vspulse=2|vsresp=2|vstemp=2|vspain=4|vso21=2
vssys=80|vsdia=0|vspulse=0|vsresp=0|vstemp=0|vspain=8|vso21=0 : vssys=0|vsdia=2|vsbp=6|vspulse=2|vsresp=2|vstemp=2|vspain=4|vso21=2
vssys=0|vsdia=130|vspulse=0|vsresp=0|vstemp=0|vspain=8|vso21=0 : vssys=2|vsdia=0|vsbp=6|vspulse=2|vsresp=2|vstemp=2|vspain=4|vso21=2
vssys=80|vsdia=130|vspulse=0|vsresp=0|vstemp=0|vspain=8|vso21=0 : vssys=0|vsdia=0|vsbp=0|vspulse=2|vsresp=2|vstemp=2|vspain=4|vso21=2
vssys=65|vsdia=151|vspulse=0|vsresp=0|vstemp=0|vspain=8|vso21=0 : vssys=1|vsdia=3|vsbp=5|vspulse=2|vsresp=2|vstemp=2|vspain=4|vso21=2
vssys=0|vsdia=0|vspulse=0|vsresp=40|vstemp=0|vspain=8|vso21=0 : vssys=2|vsdia=2|vsbp=6|vspulse=2|vsresp=0|vstemp=2|vspain=4|vso21=2
vssys=0|vsdia=0|vspulse=0|vsresp=0|vstemp=99|vspain=8|vso21=0 : vssys=2|vsdia=2|vsbp=6|vspulse=2|vsresp=2|vstemp=0|vspain=4|vso21=2
vssys=0|vsdia=0|vspulse=0|vsresp=0|vstemp=0|vspain=4|vso21=0 : vssys=2|vsdia=2|vsbp=6|vspulse=2|vsresp=2|vstemp=2|vspain=0|vso21=2
vssys=0|vsdia=0|vspulse=0|vsresp=0|vstemp=0|vspain=8|vso21=94 : vssys=2|vsdia=2|vsbp=6|vspulse=2|vsresp=2|vstemp=2|vspain=4|vso21=0
