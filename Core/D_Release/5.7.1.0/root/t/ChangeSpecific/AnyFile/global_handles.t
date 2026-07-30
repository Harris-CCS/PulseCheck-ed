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
@test_files = grep /\.mpex$|^lib.*\.ibx|^lib.*\.pm/, @test_files;

my @errors;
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
				$_ =~ s/\(/ /g; 						# adjust to check for things like 'open ( FILE'
				$_ =~ s/\s+my\s/ /g;        # adjust to check for things like 'open my FILE'
				push @lines, $_ . ' - ' . $line++;
	} <FILE>;
	close FILE;
	# check for what appear to be global filehandle definitions
  foreach ( grep ( /[;!\( \t](open|sysopen|opendir|socket|close)\s+\w/, @lines ) ) {
		$_ =~ / - (\d+)$/;
		push @errors, "$file" . vss_last_modified($file, 1) . " ($1): ".$orig_lines[$1-1];
  }
  # make sure that local variable handles are actually local (my/our);
  my %handles;
  foreach ( @lines ) {
	  if ( $_ =~ /[;!\( \t](open|sysopen|opendir|socket)\s+(\$\w*)/ ) {
			$handles{$2} = 1;
		}
  }
  LINE: foreach my $key ( keys %handles ) {
	  foreach my $def ( 'my', 'our' ) {
			next LINE if ( grep /[\(\s]+$def\s+\Q$key\E\s*[,;]/, @orig_lines );
			foreach ( grep /[\(\s]+$def\s*\(/, @orig_lines ) {
				if ( $_ =~ /\s+$def\s*\(([^\)]*)\)/ ) {
					next LINE if ( $1 =~ /\Q$key\E/ );
				}
			}
		}
		push @errors, "$file" . vss_last_modified($file, 1) . " - handle $key does not appear to have a local definition (my/our)\n";
  }
}
if ( !ok ( ! @errors, 'No global filehandles in *.mpex, lib*.pm and lib*.ibx' ) ) {
  foreach ( @errors ) {
		diag ( $_ );
  }
}
