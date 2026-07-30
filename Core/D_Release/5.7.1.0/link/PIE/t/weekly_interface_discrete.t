## interface_discrete.t 
##
## This program will run the ibex5l.ibx program
## against multiple ibex#'s.  It will then use the
## xpaths from the cli table in ibex db to check for 
## value from the xpath query.  If NO value is present
## in all patients then failure is triggered
##
## Written by: Brad Harum
##

use strict;
use Test::More qw(no_plan);
use lib '..';

use Config;
use_ok('Win32::ODBC');
use XML::Simple;
use XML::XPath;

my $cmd = 'ibex5l.ibx p=';
my $perlexe = $Config{'perlpath'};
$perlexe =~ s/\\+/\\/;
$perlexe =~ s/\\/\\\\/;

my @files = qw(20080207103051 20080205160733 20080221104238 20080221110001 20080320113334 20080320113717);

my $dbh = new Win32::ODBC('ibex');
my $sql = 'SELECT root FROM org WHERE site = 1';
$dbh->Sql($sql);
$dbh->FetchRow();
my $root = $dbh->Data('root').'root';

my (%xmlpathdesc,%ibexhash,@xmladdress);

$dbh->Sql("select xmladdress,description from cli where xmladdress > ' '");

while($dbh->FetchRow()) {
	my $xmladd  = $dbh->Data('xmladdress');
	my $xmldesc = $dbh->Data('description');
	$xmladd  =~ s/\s+$//;
	$xmldesc =~ s/\s+$//;
	push @xmladdress,$xmladd;
	$xmlpathdesc{$xmladd} = $xmldesc;
}

for my $ibex (sort @files) {
	my $cmd = '-I'.$root." $root".'\\ibex5l.ibx  p='.$ibex.' 1';

	open(FO,">$ibex.xml");
	open(FI,"$perlexe $cmd |") || exit 0;
my $a;
	while(<FI>) {
$a .= $_;

		next if /\?xml version/ig;
		print FO $_;
	}

	close FI;
	close FO;
#print $a;exit;
	$ibexhash{$ibex} = "$ibex.xml";
}

for my $ibexnum (keys %ibexhash) {
	my $xp = XML::XPath->new(filename => $ibexhash{$ibexnum});
	my $result;
	my %tmp;
	for my $path (@xmladdress) {
		eval {
			$result = $xp->findnodes($path,undef);
		};


		if ($@) {
			ok(! $@,"Acct# $ibexnum - XPATH Query Failed: $@");
			print "XPATH: $path\n";
			next;
		}

		unless($result) {
			$tmp{$path} = '';
		}
	}

	$ibexhash{$ibexnum} = \%tmp;
}

for my $key (keys %ibexhash) {
	next if (ref $ibexhash{$key} eq 'HASH');
	unless(unlink("$ibexhash{$key}")) {
		ok(0,"Failed to delete $ibexhash{$key}");
	}
}
