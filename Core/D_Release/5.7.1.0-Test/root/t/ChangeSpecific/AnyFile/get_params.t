# global_handles.t

use Test::More tests => 6;
use lib '..';
use strict;

my @skips = (
	'lib11.ibx',		# Used by interface programs? Subroutine 'socket_listen' is not used in any 'core' program.
);

# Get the 'ROOT' information from the database
use_ok('Win32::ODBC');
use_ok('TestMethods');
my $DB = new Win32::ODBC('ibex');
ok($DB,"got database");
$DB->Sql("SELECT root from org WHERE site=1");
$DB->FetchRow();
our $ROOT = $DB->Data('root');
ok($ROOT,'$ROOT has value');
ok(-e $ROOT, '$ROOT exists');

my @test_files;
if (@ARGV) {
	@test_files = @ARGV;
} else {
	@test_files = get_file_list($ROOT);
}

@test_files = grep /ibex\d.\.mpex$|ibex\d\d\.ibx$/, @test_files;

my @errors;
my $sel = 1;
foreach my $file  ( @test_files ) {
	chomp;
	next if ( grep { $_ eq $file } @skips );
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
	# check for what appear to improper use of parse_parms
	my $err = 0;
	my @check_lines;
  foreach ( grep ( /[^\w](interface_params|get_params|parse_params)[^\w]/, @lines ) ) {
	  push @check_lines, $_;
  }
	if ( $check_lines[0]  =~ /parse_params/ ) {
		$_ =~ / - (\d+)$/;
		push @errors, "$sel - $file ($1) parse_params() occurs before get_params(): ".$orig_lines[$1-1];
		$err = 1;
  }
  foreach ( grep ( /get_params\(\s*$/, @check_lines ) ) {
		$_ =~ / - (\d+)$/;
		push @errors, "$sel - $file ($1)  get_params() contains a passed parameter: ".$orig_lines[$1-1];
		$err = 1;
  }
  foreach ( grep ( /get_params\(\s*[^)]/, @check_lines ) ) {
		$_ =~ / - (\d+)$/;
		push @errors, "$sel - $file ($1)  get_params() contains a passed parameter: ".$orig_lines[$1-1];
		$err = 1;
  }
  foreach ( grep ( /interface_params\(\s*\)/, @check_lines ) ) {
		$_ =~ / - (\d+)$/;
		push @errors, "$sel - $file ($1)  interface_params() requires a passed parameter: ".$orig_lines[$1-1];
		$err = 1;
  }
  foreach ( grep ( /parse_params\(\s*\)/, @check_lines ) ) {
		$_ =~ / - (\d+)$/;
		push @errors, "$sel - $file ($1)  parse_params() requires a passed parameter: ".$orig_lines[$1-1];
		$err = 1;
  }
  $sel += $err;
}
if ( !ok ( ! @errors, 'interface_params()/get_params()/parse_params() usage in ibex\d\d*.mpex and ibex\d\d*.ibx' ) ) {
  foreach ( @errors ) {
		diag ( $_ );
  }
}
