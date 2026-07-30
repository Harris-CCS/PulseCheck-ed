#ModPerl::Registry can NOT use 'sysread' to read from STDIN (like in POST requests)
#I believe this is because STDIN is a tied filehandle
#Instead, you must use 'read'. There is no impact on the application for changein one to the other.

use Test::More no_plan;
use_ok('TestMethods');
my $ROOT = get_root();

my @MPEX;
if (@ARGV) {
	@MPEX = @ARGV;
} else {
	@MPEX = get_file_list($ROOT);
}
@MPEX = grep { /\.mpex$/ } @MPEX;

my $count=0;
foreach my $acode (@MPEX){
	if(open(F,$acode)){
		$count++;
		local $/  = undef;
		my $code = <F>;
		close(F);
		$code =~ s/\s+//g;
		if ($code =~ /sysread\s*\(\s*STDIN/) {
		  fail("mod_perl program $acode" . vss_last_modified($acode, 1) . " does NOT use sysread to read from STDIN");
		}
	}
}
