## Results messages ORU - status result tests
## 
## This will send ORM messages to the status_core module
## and then verify the results. 
## 
## written by: brad harum
##
use strict;
use POESIM; 
use TPED::DB;
use libcore01;
use Digest::MD5;
use Test::More 'no_plan';

use Data::Dumper;

my ($site,$instance,$type,$path) = (1,1,'inbound','results');

my $dbh    = TPED::DB->new();
my $kernel = POESIM->new($type,$path);  
my $paths  = $kernel->{'paths'};

print "--- Test order for patient on Tracking Board ---\n";
my $ibex = POESIM::PATIBEX();
_add_order_insert();

eval{$kernel->set_pat();};

if ($@) {
	ok(0,"FAILED to set test patient for ibex: $ibex");
	_reset_insert();
	$kernel->cleanup();
	exit;
}

my $module = 'results_core';

use_ok($module);
my $mod = $module->new($paths);
isa_ok($mod,$module);

my $pinfo   = $dbh->exec_sql("select * from pat where ibex = '$ibex'")->[0];
my $acctnum = $pinfo->{'acctnum'};

my $results = $dbh->exec_sql("select top 1 code,name from svc where status = 'A' AND code <> ''")->[0];
my $svccode = $results->{'code'};
my $svcname = $results->{'name'};

my $msg  = _get_msg('new',$pinfo);
my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
$heap->{'options'}->{'autoprint'}->{'val'} = 'N';

eval{$mod->process_message($heap);};
my $firstmd5 = _md5_results_file();

eval{$results = $dbh->exec_sql("select ord1,ord27 from pat where ibex = '$ibex' AND site = '1'");};
ok($results->[0]->{'ord1'} =~ /\S/  ,"Results ORD1 indicator updated");
ok($results->[0]->{'ord27'} =~ /\S/ ,"Results ORD27 indicator updated");
ok(_check_results_file(),"results file created");

$kernel->cleanup();

print "--- Test autoprint--\n";
my $ibex = POESIM::PATIBEX();
eval{$kernel->set_pat();};
my $pinfo   = $dbh->exec_sql("select * from pat where ibex = '$ibex'")->[0];

my $msg  = _get_msg('new',$pinfo);
my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
$heap->{'options'}->{'autoprint'}->{'val'} = 'Y';
eval{$mod->process_message($heap);};
my $secondmd5 = _md5_results_file();
ok($firstmd5 ne $secondmd5,"Autoprint option set to Y - results added to patient chart");
ok(_check_results_file(),"results file created");

my $msg  = _get_msg('new',$pinfo);
my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
$heap->{'options'}->{'autoprint'}->{'val'} = 'N';
eval{$mod->process_message($heap);};
eval{$results = $dbh->exec_sql("select status from ord_details where ibex = '$ibex' AND site = 1");};
ok(! $@,"select status from ord_details: $@"); 
ok($results->[0]->{'status'} == 40,"Results order updated for ibex: $ibex");

_reset_insert();
$kernel->cleanup();

can_ok($mod, 'new');
can_ok($mod, 'process_message');
can_ok($mod, 'mail_results');  

sub _get_msg {
	my $medstat = shift;
	my $patinfo = shift;

	my $dob      = $patinfo->{'dob'};
	my $fname    = $patinfo->{'fname'};
	my $lname    = $patinfo->{'lname'};
	my $medrec   = $patinfo->{'medrec'};
	my $acctnum  = $patinfo->{'acctnum'};
	my $ordernum = $patinfo->{'order_number'};

	my $medstatus = {
		'unhold' => 'RL',
		'hold'   => 'HD',
		'new'    => 'NW',
		'give'   => 'GV',
		'del'    => 'DL',
		'cancel' => 'CA',
		'ack'    => 'ACK'

	};

	my $timestamp = $kernel->timestamp();

	my $mstat = $medstatus->{$medstat};

	my $msg  = "MSH|^~\&|LAB|IBEX|MS4OC|021|$timestamp||ORU^R01|123456789|P|2.2||||"."\x0D";
	$msg .= "PID|||$medrec^^^1||$lname^$fname^||$dob|M|^^|||||||||$acctnum||"."\x0D";
	$msg .= "PV1||ER|ER^||||3333^ED PRACTITIONER^^|^||||||||||ER||||||||||||||||||||||||||$timestamp||"."\x0D";
	$msg .= "ORC|RE|TPEDTESTORDER||||||||||3095^RAK^^TIMOTHY A|ER|||^|"."\x0D";
	$msg .= "OBR||TPEDTESTORDER||279299^URINE DRUG SCREEN-ER ONLY|||$timestamp|||||||$timestamp|^|3095^RAK^^TIMOTHY A||||W63831||||CH|F||^^^^^S|^~^~^|||||||"."\x0D";
	$msg .= "OBX|1|CE|PCP^PHENCYCLIDINE-URINE-SCREEN|1|Negative||NEG||||F|||$timestamp|R^ROUTINE LAB|20752^MULLER^JOHANNA|"."\x0D";
	$msg .= "OBX|2|CE|UBEN^BENZODIAZEPINE SCREEN-URINE|1|Negative||NEG||||F|||$timestamp|R^ROUTINE LAB|20752^MULLER^JOHANNA|"."\x0D";
	$msg .= "OBX|3|CE|COC^COCAINE SCREEN-URINE|1|Negative||NEG||||F|||$timestamp|R^ROUTINE LAB|20752^MULLER^JOHANNA|"."\x0D";
	$msg .= "OBX|4|CE|AMP^AMPHETAMINE SCREEN-URINE|1|Negative||NEG||||F|||$timestamp|R^ROUTINE LAB|20752^MULLER^JOHANNA|"."\x0D";
	$msg .= "OBX|5|CE|CAN^CANNABINOID SCREEN-URINE|1|Negative||NEG||||F|||$timestamp|R^ROUTINE LAB|20752^MULLER^JOHANNA|"."\x0D";
	$msg .= "OBX|6|CE|OPIA^OPIATE ASSAY|1|POSITIVE.CONFIRMATION WILL BE PERFORMED UPON REQUEST OF PHYSICIAN.||NEG||||F|||$timestamp|R^ROUTINE LAB|20752^MULLER^JOHANNA|"."\x0D";
	$msg .= "OBX|7|CE|UBAR^BARBITURATE SCREEN-URINE|1|Negative||NEG||||F|||$timestamp|R^ROUTINE LAB|20752^MULLER^JOHANNA|"."\x0D";
	$msg .= "OBX|8|CE|USAL^SALICYLATES-URINE-SCREEN|1|Negative||NEG||||F|||$timestamp|R^ROUTINE LAB|20752^MULLER^JOHANNA|"."\x0D";
	$msg .= "OBX|9|CE|LIM3^CUT-OFF CONCENTRATIONS D|1|THRESHOLD LIMITS FOR URINE DRUG SCREENS||||||F|||$timestamp|ER^E.R.||"."\x0D";
	$msg .= "OBX|9|CE|LIM3^CUT-OFF CONCENTRATIONS D|2|-------------------------------------|||||||||$timestamp|ER^E.R.||"."\x0D";
	$msg .= "OBX|9|CE|LIM3^CUT-OFF CONCENTRATIONS D|3|AMPHETAMINES (amphetamine) = 1.0 ug/ml|||||||||$timestamp|ER^E.R.||"."\x0D";
	$msg .= "OBX|9|CE|LIM3^CUT-OFF CONCENTRATIONS D|4|BARBITURATES (secobarb)    = 0.2 ug/ml|||||||||$timestamp|ER^E.R.||"."\x0D";
	$msg .= "OBX|9|CE|LIM3^CUT-OFF CONCENTRATIONS D|5|BENZODIAZEPINES (oxazapam) = 0.2 ug/mL|||||||||$timestamp|ER^E.R.||"."\x0D";
	$msg .= "OBX|9|CE|LIM3^CUT-OFF CONCENTRATIONS D|6|OPIATES (morphine)         = 0.3 ug/mL|||||||||$timestamp|ER^E.R.||"."\x0D";
	$msg .= "OBX|9|CE|LIM3^CUT-OFF CONCENTRATIONS D|7|COCAINE (benzylecgonine)   = 0.3 ug/ml|||||||||$timestamp|ER^E.R.||"."\x0D";
	$msg .= "OBX|9|CE|LIM3^CUT-OFF CONCENTRATIONS D|8|PCP                        = 25 ng/mL|||||||||$timestamp|ER^E.R.||"."\x0D";
	$msg .= "OBX|9|CE|LIM3^CUT-OFF CONCENTRATIONS D|9|CANNABINOID|||||||||$timestamp|ER^E.R.||"."\x0D";
	$msg .= "OBX|9|CE|LIM3^CUT-OFF CONCENTRATIONS D|10| (11-NOR-DELTA 9-THC-9)    =  50 ng/ml|||||||||$timestamp|ER^E.R.||"."\x0D";
	$msg .= "OBX|9|CE|LIM3^CUT-OFF CONCENTRATIONS D|11|SALICYLATES                =  19 mg/dl|||||||||$timestamp|ER^E.R.||"."\x0D";

	return $msg;
}

sub _check_results_file {
	return (-e "$paths->{'root'}\\link\\ord\\1".$acctnum.'.txt' || -e "$paths->{'root'}\\link\\ord\\1-".$acctnum .'.txt'? 1 : 0);
}

sub _md5_results_file {
	my $year  = substr($ibex,0,4);
	my $month = substr($ibex,4,2);
	open(FI, "$paths->{'root'}\\inc\\1\\nct\\$year\\$month\\".$ibex.'.txt');
	my @tmp = <FI>;
	close FI;

	return Digest::MD5->new()->add(@tmp)->hexdigest;
}

sub _add_order_insert {
	## Select data from an existing patient to 
	## populate remaining fields for insert
	##
	my $data = {};
	my $cols = '';
	my $vals = '';
	my $ibex = POESIM::PATIBEX();
	my $orddte = substr($kernel->timestamp(),0,12);
	my $hash   = $dbh->exec_sql("SELECT TOP 1 * FROM ord_details where site > 0")->[0];

	foreach ( keys %{$hash} ) {
		next if ( $_ eq 'order_number' );
		if ($_ eq 'ibex') {
			$hash->{'ibex'} = $ibex;
		}
		if ($_ eq 'unit') {
			$hash->{'unit'} = 'TPEDTESTORDER';
		}
		if ($_ eq 'dteorder') {
			$hash->{'dteorder'} = $orddte;
		}
		if ($_ eq 'status') {
			$hash->{'status'} = 11;
		}
		$cols .= $_.',';
		$vals .= "'".$hash->{$_}."',";
	}
	$cols =~ s/\,$//;
	$vals =~ s/\,$//;

	my $insert = 'insert into ord_details ('.$cols.') values ('.$vals.')';
	eval{$dbh->exec_sql($insert);};
}

sub _reset_insert {

	for my $table (qw(med medord_details med_details ord_queries ord_info trx)) {
	  eval {			
			$dbh->exec_sql("delete from $table where ibex = '$ibex'");
		};
	  ok(! $@," $table table cleared for test ibex: $ibex $@");		
	};

	if (-e "$paths->{'root'}\\link\\ord\\1".$acctnum .'.txt') {
		unlink("$paths->{'root'}\\link\\ord\\1".$acctnum.'.txt');
	} elsif (-e "$paths->{'root'}\\link\\ord\\1-".$acctnum .'.txt') {
		unlink("$paths->{'root'}\\link\\ord\\1-".$acctnum.'.txt' );
	}
}
