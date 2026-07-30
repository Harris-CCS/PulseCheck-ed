# testing for bug 1-19677471 where inactive entries crossed on the text interface

use Test::More tests => 17;

use TestMethods;
use IBEX::DB;
use IBEX::EMR;
use Config;

require_ok('lib34.ibx');
require_ok('lib39.ibx');

use constant NCT_NUM => 1;
use constant NCT_SUBSECTION => 'BUG 1-19677471';
use constant UNIQUE_PATTERN => 'I, ibex4h_1-19677471, am testing that inactive chart entries do not cross the text interface';
use constant NCT_DATA => 'added by ibex4h_1-19677471.t test<LF>' . UNIQUE_PATTERN;
use constant NCT_USER => 1;
use constant TEMP_FILE => 'ibex4h_1-19677471.tmp';

my $root_root = get_root_root();

my $IDB = IBEX::DB->create();
my $pat;
my $sql = 'SELECT * FROM pat WHERE site=1 ORDER BY ibex DESC';
my $emr_opts = {
	'idb'            => $IDB,
	'keep_raw_lines' => 1,
};
while (my $res = $IDB->select_rows($sql)) {
	my $emr = IBEX::EMR->new($res->{'site'}, $res->{'ibex'}, $emr_opts);
	if (defined $emr) {
		$pat = $res;
		$IDB->{'sth'}->finish if $IDB->{'sth'};
		last;
	}
}
$IDB->execute("UPDATE nct SET iseq=1, i2seq=1 WHERE site=1 AND num=1 AND (iseq=0 OR i2seq=0)");	#make sure the chart view is turned on for Triage for the interfaces

ok($pat->{'ibex'}, "got new patient $pat->{ibex}");
ok(ibex_stub::post_to_chart($pat->{'ibex'}, NCT_NUM, NCT_SUBSECTION, NCT_DATA, 1, NCT_USER), "success adding chart entry");

my $emr = IBEX::EMR->new(1, $pat->{'ibex'}, $emr_opts);
my $emr_lines = $emr->get_raw_lines();
ok(scalar(@$emr_lines), "read pre-delete chart file");

my @test_lines;
my $unique_pattern = UNIQUE_PATTERN;
for (my $ix; $ix < @$emr_lines; $ix++) {
	my @flds = split(/\|/, @$emr_lines[$ix]);
	my @subs = split(/\:/, $flds[0]);
	next if $subs[4] eq 'I';
	push(@test_lines, $ix) if $flds[3] eq NCT_SUBSECTION;
}
is(scalar(@test_lines), 1, "found exactly one test line");

my $diag;
if (! ok(do_print_output(\$diag), "found my chart line when I was supposed to")) {
	diag($diag);
}
#ok(IBEX::CHART::chart_inactive($chart_file,@test_lines), "success inactivate chart test line");
ok($emr->inactive(@test_lines), "success inactivate chart test line");
if (! ok(! do_print_output(\$diag), "did not find my chart line because it has been deleted")) {
	diag($diag);
}


sub do_print_output {
	my $inout = shift;
	my $prog = $Config{'perlpath'} . ' -I' . $root_root . ' ../ibex4h.ibx "w=B&line_length=200&p=' . $pat->{'ibex'} . '" ' . $root_root . ' 1 ' . TEMP_FILE;
	system($prog);
	ok(-e TEMP_FILE, "temp file exists " . TEMP_FILE);
	if (! ok(-s TEMP_FILE, "temp_file has stuff in it " . TEMP_FILE)) {
		diag("file was empty. executed command line: " . $prog);
	}
	ok(open(F, TEMP_FILE), "opened temp file " . TEMP_FILE);

	my ($data);
	my $search = UNIQUE_PATTERN;
	$search =~ s/\s//g;
	{
		local $/ = undef;
		$data = <F>;
		$data =~ s/\n//g;
		$data =~ s/\s//g;
	}
	close(F);
	ok(unlink(TEMP_FILE), "delete " . TEMP_FILE);
	$$inout = $data if ref($inout);
	$data =~ /$search/;
}
