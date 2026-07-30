# Occasionally when screens are templated for the first time, hard-coded
# ibex numbers are put into the template file.  This script finds all
# tmpl files, then searches them for 14-digit strings and reports any
# that are found.
use Test::More tests => 3;
use strict;
use lib '..';

use_ok('IBEX::DB');
use_ok('TestMethods');

my $db = IBEX::DB->allocate();

my $ROOT = $db->select_row("SELECT root FROM org WHERE site=1")->{'root'};

my @tmpls;
if (@ARGV) {
	@tmpls = @ARGV;
} else {
	@tmpls = get_file_list($ROOT);
}
@tmpls = grep { /\.(?:ibx|pm|pl|mpex|tmpl)$/ } @tmpls;

my %files;
foreach my $tmpl (@tmpls){
	open(TMPL,$tmpl);
	my $line=1;
	while(<TMPL>) {
		if(/(\d{14})/ && ! /^\s*#/) {
			my $ibex = $1;
			if (IBEX::Time::is_sane_date($ibex) && $ibex > 19800101000000) {
				push(@{$files{$tmpl}}, "Line $line: $ibex");
			}
		}
		$line++;
	}
	close(TMPL);
}

unless (ok((! %files),"No hard-coded ibex numbers found in files")) {
	foreach my $key (sort {$a cmp $b} keys %files) {
		my @ary = @{$files{$key}};
		diag("$key" . vss_last_modified($key, 1) . ":");
		foreach my $line (@ary) {
			diag("\t$line");
		}
	}
}