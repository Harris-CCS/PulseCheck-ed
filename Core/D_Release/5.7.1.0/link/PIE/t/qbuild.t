use strict; 
use POESIM;
use TPED::DB;
use Test::More 'no_plan';

my ($site,$instance,$type,$path) = (1,8,'outbound','ccd');

my $dbh    = TPED::DB->new();
my $alias  = 'outbound_ccd';
my $kernel = POESIM->new($type,$path);  
my $paths  = $kernel->{'paths'};

my $ibex = POESIM::PATIBEX();

eval{$kernel->set_pat();};
eval{$kernel->set_address();};

if ($@) {
	ok(0,"FAILED to set test patient for ibex: $ibex");
	$kernel->cleanup();
	exit;
}

my $heap = $kernel->create_heap('',$path,$site,$instance,$type);

$heap->{'siteconfall'} = _get_siteconf();
$heap->{'siteconfall'}->{'1'}->{'gothie'} = 'Y';
$heap->{'code'} = 'HIE';
$heap->{'patient_update_time'} = time();
$heap->{'config_global'}->{'rootqueue'}->{'name'}   = $paths->{'link'};
$heap->{'config_global'}->{'sourcequeue'}->{'name'} = $paths->{'link'}."\\pie\\link";
$heap->{'message_id'} = 50000;

my @args = $kernel->get_poe_args();
my $module = 'Qbuild';

use_ok('outbound::'.$module);
my $obj = $module->new(@args);
isa_ok($obj,$module);

$obj->build_queue_list(@args);
ok( scalar( @{ $heap->{queuefiles} } ), "build_queue_list()" );

open( FO,">$heap->{'paths'}->{'link'}\\hie\\1\\$ibex") || die "here1";
print FO ' ';
close FO;

my $ret = $obj->_get_hiequeue_list( { 
			'site' => 1, 
			'heap' => $heap, 
			'path' => $heap->{'paths'}->{'link'}.'\\hie\\1' } );

ok( ref $ret eq 'ARRAY', "_get_hiequeue_list()" );
unlink("$heap->{'paths'}->{'link'}\\hie\\1\\$ibex");
$obj->{'paths'}->{'root'} = 'ibexroot';

ok( $obj->_check_path('$$root$$') eq 'ibexroot', "_check_path()" ); 

$kernel->cleanup();

sub _get_siteconf {
	my $results;
	my $siteinfo = {};

	## loads all site information for the columns
	## from the org table for all sites
	##
	my $site_columns = join(',',qw( site mailroot smtpserver smtpport gotecode gotchg gotbil gothie gottxt name status ));			

	eval { $results = $dbh->exec_sql("SELECT DISTINCT $site_columns FROM org"); };

	if ($@) {
		print STDERR (caller(0))[3]."$@\r\n";
	}
	for my $info (@{$results}) {
		next if exists $siteinfo->{$info->{'site'}};
		$siteinfo->{$info->{'site'}} = $info; 
	}

	return $siteinfo;
}

