#Due to the closure problem running under mod_perl (See Chapter 6 Practical mod_perl), many variables need to be our'd
#But, if they are our'd, yet not actually assigned to, then the value will be left over from the previous execution under mod_perl.
#This test looks for mod_perl files and makes sure the our variables actually have been assigned (as oppossed to just declared).

use Test::More no_plan;
use_ok('TestMethods');

my @MPS;
if (@ARGV) {
	@MPS = @ARGV;
} else {
	@MPS = get_file_list( get_root() );
}
@MPS = grep { /\.mpex$/ } @MPS;

foreach my $amp (@MPS){
	next unless -e $amp;
	my $file;
	ok(open($file,$amp),"opened $amp");
	local $/ = undef;
	my $code = <$file>;
	close($file);
	ok($code,"there is Perl code in the Perl script $amp");
	my @no_assign;
	$code =~ s/\n//g;
	while($code =~ /\bour([^;]+);/gm){
		my $text = $1;
		if($text !~ /\=/){ push(@no_assign,'Near: ' . $text); }
	}
	unless(ok(@no_assign == 0, "no our'd variables declared without being set")) {
		diag("You have our'd variables in $amp" . vss_last_modified($amp, 1) . " that are declared but not set. This is bad under mod_perl.\n" . join("\n",@no_assign));
	}
}
