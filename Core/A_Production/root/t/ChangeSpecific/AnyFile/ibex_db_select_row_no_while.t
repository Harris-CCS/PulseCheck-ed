#using a IBEX::DB::select_row inside a while() loop will cause an endless loop
#look for such things and forbid them
use strict;
use Test::More 'no_plan';
use_ok('TestMethods');

my $select_row_count=0;
my (@in_while, @files);

if (@ARGV) {
	@files = @ARGV;
} else {
  my $ROOT = get_root();
	@files = get_file_list($ROOT);
}
@files = grep { /\.(?:ibx|pm|pl|mpex)$/ } @files;

foreach my $acode (@files){
	my $f;
	if(open($f, $acode)) {
		my $line=0;
		while(<$f>) {
			$line++;
			if(/\-\>select_row/) {
				$select_row_count++;
				if(/while(?:\s)?\(.+\-\>select_row[^s]/) {
					push(@in_while, "select_row found in while at $acode line $line");
				}
			}
		}
		close($f);
	}
}

if(! ok(! @in_while, "a select_row is NOT found in a while()")){
	diag(join("\n", @in_while));
}