# Make sure only "allowed" screens/libraries are using HTML::Template->new.
# The rest should be using IBEX::HTML::TEMPLATE::create().
use Test::More tests => 5;
use_ok('strict');
use_ok('TestMethods');

my $db = IBEX::DB->allocate();

my $ignore_files = join('|', qw(ibex00 lib14 teditor apache TEMPLATE));
my $ignore_files_regex = qr/(?:$ignore_files)/;

my $ROOT = get_root();;
ok($ROOT,'$ROOT has value');
ok(-e $ROOT, '$ROOT exists');

my (@files, @list);
if (@ARGV) {
	@files = @ARGV;
} else {
	@files = get_file_list($ROOT);
}
@files = grep { /\.(?:ibx|pm|mpex)$/ } @files;

foreach (@files) {
  if ($_ !~ $ignore_files_regex) {
    chomp;
    open(F, $_);
 		push(@list, $_) if (grep { /HTML::Template\s*\->\s*new/ } (<F>));
    close(F);
  }
}

if (!(ok((@list==0),"No screens found using HTML::Template->new()"))) {
  diag("  Files using HTML::Template->new():");
  foreach(@list) {
  	diag("    $_" . vss_last_modified($_, 1));
  }
}
