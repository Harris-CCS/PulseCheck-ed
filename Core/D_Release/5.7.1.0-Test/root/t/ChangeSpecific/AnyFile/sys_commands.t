# global_handles.t

use Test::More tests => 4;
use strict;

my @skips = (
	'lib11.ibx',		# Used by interface programs? Subroutine 'socket_listen' is not used in any 'core' program.
);

# Get the 'ROOT' information from the database
use_ok('TestMethods');
our $ROOT = get_root();
ok($ROOT,'$ROOT has value');
ok(-e $ROOT, '$ROOT exists');

my @test_files;
if (@ARGV) {
	@test_files = @ARGV;
} else {
	@test_files = get_file_list($ROOT);
}
@test_files = grep { /\.(?:mpex|ibx|pm)$/ } @test_files;

my @errors;
my $sel = 1;
foreach my $file  ( @test_files ) {
	chomp;
	next if ( grep { $_ eq $file } @skips );
	next if $file =~ /site\d+\.ibx/;
	open FILE, $file;
	my ( @orig_lines, @lines );
	my $line = 1;
	map { last if ( $_ =~ /^__END__/ );
				push @orig_lines, ' '.$_;
				$_ = ' '.$_;                # will make stripping comments easier
				$_ =~ s/[^\w]\s*#.*//g;     # strip out comments that might contain the key words.
				$_ =~ s/'[^']*'/'<text>'/g; # strip out text from quotes in case they contain the key words
				$_ =~ s/"[^"]*"/"<text>"/g; # strip out text from quotes in case they contain the key words
				push @lines, $_ . ' - ' . $line++;
	} <FILE>;
	close FILE;
	# check for what appear to be global filehandle definitions
	my $err = 0;
  foreach ( grep ( /[^\w](sysopen|syswrite|sysread|sysseek)[^\w]/, @lines ) ) {
		$_ =~ / - (\d+)$/;
		push @errors, "$sel - $file" . vss_last_modified($file, 1) . " ($1): ".$orig_lines[$1-1];
		$err = 1;
  }
  $sel += $err;
}
if ( !ok ( ! @errors, 'No sys<type> commands in *.mpex, *.pm and *.ibx' ) ) {
  foreach ( @errors ) {
		diag ( $_ );
  }
}
