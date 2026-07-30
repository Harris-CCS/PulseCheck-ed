## Status update messages ORM -
##   1) order status message tests
##   2) medication status message tests
##       a) NDC
##       b) FDB
##       c) FRM
##
## This will send ORM messages to the status_core_process module
## and then verify the results.
##
## written by: brad harum
##
use strict;
use POESIM;
use TPED::DB;
use libcore01;
use Test::More 'no_plan';

my ($site,$instance,$type,$path) = (1,1,'inbound','stats2');

my $dbh    = TPED::DB->new();
my $kernel = POESIM->new($type,$path);
my $paths  = $kernel->{'paths'};
my $root  = $kernel->{'paths'}->{'root'};

my $ibex = POESIM::PATIBEX();
eval{$kernel->set_pat();};
if ($@) {
	ok(0,"FAILED to set test patient for ibex: $ibex");
	_reset_insert();
	$kernel->cleanup();
	exit;
}

my $module = 'status_core.pm';
my $package = 'status_core'; 

use_ok($package);
my $mod = $package->new($paths);
isa_ok($mod,$package);

my $file = "$paths->{'modules'}$module";
print "----- FIND ALL SUBROUTINES IN FILE: $file\n";
open (FD, "$file");
my @prgm;
while (<FD>) {
	chomp;
	if ($_ =~ /^\s*sub\s+(\w+)/) {
	  push(@prgm,$1);
	} 
}

print "----- VERIFY ACCESS TO ALL MODULES\n";
foreach my $sub (@prgm) {
	can_ok($mod, "$sub");
}

my $pinfo   = $dbh->exec_sql("select * from pat where ibex = '$ibex'")->[0];
my $acctnum = $pinfo->{'acctnum'};
my $results = $dbh->exec_sql("select top 1 code,name from svc where face = 'L' and status = 'A' AND code <> ''")->[0];
my $svccode = $results->{'code'};
my $svcname = $results->{'name'};
print "---- Set prescription printer for doctor id TEST111\n";
eval{$dbh->exec_sql("update drs set medprn='177',rxprn='177' where hospid = 'TEST111' and site = 1");};
ok(!$@,"updated doctor med & rxprn");
my $codes = $dbh->exec_sql("SELECT TOP 1 * FROM frm WHERE site = 1 AND brand = 'ampicillin' AND aliencode <> ''")->[0];
#my $fdb = $dbh->exec_sql("SELECT TOP 1 fdb_gcn from fdb_ndcdnum where ndc = '$codes->{'ndc'}'","multum")->[0];
my $med_code = {
		'NDC' => $codes->{'ndc'},
#		'FDB' => $fdb->{'fdb_gcn'},
		'FRM' => $codes->{'aliencode'}
};

my %med_svcs_path = (
	'NDC' => 'stats2',
#	'FDB' => 'stats3',
	'FRM' => 'stats4'
);

foreach my $mednumber (keys %med_svcs_path) {
  my $path = $med_svcs_path{$mednumber};
	print "----- TEST MEDICATION ORDERS FOR $mednumber USING $path \n";

  my $kernel = POESIM->new($type,$path);
  my $paths  = $kernel->{'paths'};

  my $msg  = _get_msg('insert_med','new',$pinfo,$mednumber);
  my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
  
  eval{$mod->process_message($heap);};
  ok($@,"process message error $@") if ($@);
  
  my $resname = $heap->{message}->{mapped}->{'results'}->[0]->{'name'};
  
  print "HL7: $heap->{message}->{mapped}->{'results'}->[0]->{'name'} \n";
  if ($mod->{'siteconf'}->{'gotmedint'} eq 'Y') {
  	eval{$results = $dbh->exec_sql("select * from medord_details where ibex = '$ibex' AND site = '1'");};
  	ok($results->[0]->{'order_number'} =~ /\S/ && $resname =~ /$results->[0]->{'name'}/i,"Medication order Insert ibex: $ibex");
  print "order num: $results->[0]->{'order_number'}  name: $results->[0]->{'name'}\n";

    my $msg  = _get_msg('update_med','hold',$pinfo,$mednumber);
    my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
    eval{$mod->process_message($heap);};
    ok(! $@,"process message $@");
    eval{$results = $dbh->exec_sql("select hold_date from med where ibex = '$ibex' AND site = '1'");};
    ok($results->[0]->{'hold_date'} =~ /\S/,"Medication order held for ibex: $ibex");
    ok(! _check_results_file(),"results file not created for medication orders");

    my $msg  = _get_msg('update_med','unhold',$pinfo,$mednumber);
    my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
    eval{$mod->process_message($heap);};
    ok(! $@,"process message $@");
    eval{$results = $dbh->exec_sql("select unhold_date from med where ibex = '$ibex' AND site = '1'");};
    ok($results->[0]->{'unhold_date'} =~ /\S/,"Medication order hold released for ibex: $ibex");
    ok(! _check_results_file(),"results file not created for medication orders");

    my $msg  = _get_msg('update_med','cancel',$pinfo,$mednumber);
    my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
    eval{$mod->process_message($heap);};
    ok(! $@,"process message $@");
    eval{$results = $dbh->exec_sql("select cancel_date from med where ibex = '$ibex' AND site = '1'");};
    ok($results->[0]->{'cancel_date'} =~ /\S/,"Medication order cancelled for ibex: $ibex");
    ok(! _check_results_file(),"results file not created for medication orders");

    _reset_insert();

    my $msg  = _get_msg('insert_med','new',$pinfo,$mednumber);
    my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
    eval{$mod->process_message($heap);};
    eval{$results = $dbh->exec_sql("select * from medord_details where ibex = '$ibex' AND site = '1'");};
    ok($results->[0]->{'order_number'} =~ /\S/ && $resname =~ /$results->[0]->{'name'}/i,"Medication order NEW Insert ibex: $ibex");

    my $msg  = _get_msg('update_med','del',$pinfo,$mednumber);
    my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
    eval{$mod->process_message($heap);};
    eval{$results = $dbh->exec_sql("select delete_date from med where ibex = '$ibex' AND site = '1'");};
    ok($results->[0]->{'delete_date'} =~ /\S/,"Medication order update deleted for ibex: $ibex");

    _reset_insert();

    my $msg  = _get_msg('insert_med','new',$pinfo,$mednumber);
    my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
    eval{$mod->process_message($heap);};
    eval{$results = $dbh->exec_sql("select * from medord_details where ibex = '$ibex' AND site = '1'");};
    ok($results->[0]->{'order_number'} =~ /\S/ && $resname =~ /$results->[0]->{'name'}/i,"Medication order NEW Insert ibex: $ibex");
    ok(! _check_results_file(),"results file not created for medication orders");

    my $msg  = _get_msg('update_med','give',$pinfo,$mednumber);
    my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
    eval{$mod->process_message($heap);};
    eval{$results = $dbh->exec_sql("select give_date from med where ibex = '$ibex' AND site = '1'");};
    ok($results->[0]->{'give_date'} =~ /\S/,"Medication order update given for ibex: $ibex");
    ok(! _check_results_file(),"results file not created for medication orders");
    
    _reset_insert();

    # test sending an invalid order number 
    my $msg  = _get_msg('insert_invalid_medord','new',$pinfo,$mednumber);
    my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
    eval{$mod->process_message($heap);};
    eval{$results = $dbh->exec_sql("select * from medord_details where ibex = '$ibex' AND site = '1'");};
    ok(! $results->[0]->{'order_number'} =~ /\S/ ,"Invalid medication order NEW Insert ibex: $ibex");
#    ok(! _check_results_file(),"results file not created for medication orders");

    my $msg  = _get_msg('update_invalid_medord','give',$pinfo,$mednumber);
    my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
    eval{$mod->process_message($heap);};
    eval{$results = $dbh->exec_sql("select give_date from med where ibex = '$ibex' AND site = '1'");};
    ok(! $results->[0]->{'give_date'} =~ /\S/,"Invalid medication order update failed for ibex: $ibex");
#    ok(! _check_results_file(),"results file not created for medication orders");        
        
  } else {
  	diag('gotmed disabled in ORG for new order insert test');
  }
  _reset_insert();
}

print "----- TEST ANCILLARY ORDERS USING STATS\n";

my ($site,$instance,$type,$path) = (1,1,'inbound','stats',undef);
my $kernel = POESIM->new($type,$path);
my $paths  = $kernel->{'paths'};

my $msg  = _get_msg('insert_anc','new',$pinfo);
my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
my $los;

eval{$los = $mod->process_message($heap);};

foreach my $code ( 'N') {
  $mod->{'siteconf'}->{'inboundorders'} = $code;
  if ($mod->{'siteconf'}->{'inboundorders'} eq 'Y') {
    eval{$results = $dbh->exec_sql("select ibex from ord_details where ibex = '$ibex' AND site = '1'");};
    ok($results->[0]->{'ibex'} =~ /\S/,"Ancillary order insert ibex: $ibex");
    ok(_check_results_file(),"results file created");

    _reset_insert();

    my $msg  = _get_msg('insert_anc','new',$pinfo,undef);
    my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
    eval{$mod->process_message($heap);};
    eval{$results = $dbh->exec_sql("select ibex from ord_details where alienkey = '$svccode' AND ibex = '$ibex' AND site = '1'");};
    ok($results->[0]->{'ibex'} =~ /\S/,"Ancillary order insert ibex: $ibex");
    my $ordtable  = ( substr( $mod->{siteconf}->{'orderentry'}, 1, 1 ) eq 'Y' ? 'ord_details' : 'ord');
    eval{$results = $dbh->exec_sql("select status from $ordtable where ibex = '$ibex' AND site = '1'");};
    ok($results->[0]->{'status'} =~ /(30|40)/,"Ancillary order update status is ".$results->[0]->{'status'}." for type NW");
    eval{$results = $dbh->exec_sql("select ord47 from pat where ibex = '$ibex' AND site = '1'");};
    ok($results->[0]->{'ord47'} eq 'N',"Ancillary order update task indicator set to N");
    ok(_check_results_file(),"results file created");
  } else {
  	diag('gotmed disabled in ORG for new order insert test');
  }
}
_reset_insert();
$kernel->cleanup();

sub _get_msg {
	my $type    = shift;
	my $medstat = shift;
	my $patinfo = shift;
	my $medcode = shift;

	my $dob      = $patinfo->{'dob'};
	my $fname    = $patinfo->{'fname'};
	my $lname    = $patinfo->{'lname'};
	my $medrec   = $patinfo->{'medrec'};
	my $acctnum  = $patinfo->{'acctnum'};
	my $ordernum = $patinfo->{'order_number'};
	# 7 machine 
#	  my $hospid   = 'TEST111^DOCTOR^AUTOTEST';
#  my $doctor   = '13299';
	# local 
	  my $hospid   = 'DR123^SCOPE^SETH';
	  my $doctor   = '3614';
	
	my $msg;

	my $medstatus = {
		'unhold' => 'RL',
		'hold'   => 'HD',
		'new'    => 'NW',
		'give'   => 'GV',
		'del'    => 'DL',
		'cancel' => 'CA',
		'ack'    => 'ACK'
	};

	my $mstat = $medstatus->{$medstat};
	my $mcode = $med_code->{$medcode};

	if ( $type eq 'insert_med' ) {
		$msg  = "MSH|^~\&|MED|PMH|HL7RXOUT||20070110112327||ORM^O01|100000439111000101|D|2.3.1"."\x0D";
		$msg .= "PID|||$medrec||$lname^$fname||$dob|||||||||||$acctnum"."\x0D";
		$msg .= "PV1|||ETC4^412-ED||||||||||||||||0724289630"."\x0D";
		$msg .= "ORC|$mstat|001BCB706|||||^3TIM&^^20070110112314^20070419235900^STAT(ETC)^^^^|||$hospid||$hospid||||||||||||||||||"."\x0D";
		$msg .= "RXO|$mcode^ampicillin^PHARMACY^^^|650||MG||^ADMIN:  Do not exceed 4 gm daily ;|^Do not exceed 4 gm daily^^^|||||^^^^^|0||||||^^^^||||||||||"."\x0D";
		$msg .= "RXR|PO|^||"."\x0D";
	}

	if ( $type eq 'insert_anc' ) {
		$msg  = "MSH|^~\&|LAB|PMH|HL7RXOUT||20070110112327||ORM^O01|100000439111000101|D|2.3.1"."\x0D";
		$msg .= "PID|||$medrec||$lname^$fname||$dob|||||||||||$acctnum"."\x0D";
		$msg .= "PV1|||ETC4^412-ED||||||||||||||||0724289630"."\x0D";
		$msg .= "ORC|$mstat|001BCB230-112^SCM|||IP||^QSHIFT^^200701081127^^Routine^^^A~^QSHIFT^^20100701000001^^Routine||20070427000141|khasara^Hasara^Kathy^^^^IT||0109^Hasara^Kathy"."\x0D";
		$msg .= "OBR|1|001AORDNUM-001^SCM||$svccode^$svcname^TPEDTEST||||||||||||0109^Hasara^Kathy|||||||||||^QSHIFT^^20070108112700^^Routine|"."\x0D";
	}

	if ( $type eq 'update_med' ) {
		$msg  = "MSH|^~\&|MED|PMH|HL7RXOUT||20070110112327||ORM^O01|100000439111000101|D|2.3.1"."\x0D";
		$msg .= "PID|||$medrec||$lname^$fname||$dob|||||||||||$acctnum"."\x0D";
		$msg .= "PV1|||ETC4^412-ED||||||||||||||||0724289630"."\x0D";
		$msg .= "ORC|$mstat|001BCB706|||||^ONCE&^^20070110112314^20070419235900^STAT(ETC)^^^^|||$hospid||$hospid||||||||||||||||||"."\x0D";
		$msg .= "RXO|$mcode^Nitroglycerin_part2^PHARMACY^^^|650||MG||^ADMIN:  Do not exceed 4 gm daily ;|^Do not exceed 4 gm daily^^^|||||^^^^^|0||||||^^^^||||||||||"."\x0D";
		$msg .= "RXR|PO|^||"."\x0D";
	}

	if ( $type eq 'insert_invalid_medord' ) {
		$msg  = "MSH|^~\&|MED|PMH|HL7RXOUT||20070110112327||ORM^O01|100000439111000101|D|2.3.1"."\x0D";
		$msg .= "PID|||$medrec||$lname^$fname||$dob|||||||||||$acctnum"."\x0D";
		$msg .= "PV1|||ETC4^412-ED||||||||||||||||0724289630"."\x0D";
		$msg .= "ORC|$mstat|001BCB706001BCB706001BCB706|||||^ONCE&^^20070110112314^20070419235900^STAT(ETC)^^^^|||$hospid||$hospid||||||||||||||||||"."\x0D";
		$msg .= "RXO|$mcode^Nitroglycerin^PHARMACY^^^|650||MG||^ADMIN:  Do not exceed 4 gm daily ;|^Do not exceed 4 gm daily^^^|||||^^^^^|0||||||^^^^||||||||||"."\x0D";
		$msg .= "RXR|PO|^||"."\x0D";
	}
	
	if ( $type eq 'update_invalid_medord' ) {
		$msg  = "MSH|^~\&|MED|PMH|HL7RXOUT||20070110112327||ORM^O01|100000439111000101|D|2.3.1"."\x0D";
		$msg .= "PID|||$medrec||$lname^$fname||$dob|||||||||||$acctnum"."\x0D";
		$msg .= "PV1|||ETC4^412-ED||||||||||||||||0724289630"."\x0D";
		$msg .= "ORC|$mstat|001BCB706001BCB706001BCB706|||||^ONCE&^^20070110112314^20070419235900^STAT(ETC)^^^^|||$hospid||$hospid||||||||||||||||||"."\x0D";
		$msg .= "RXO|$mcode^Nitroglycerin_part2^PHARMACY^^^|650||MG||^ADMIN:  Do not exceed 4 gm daily ;|^Do not exceed 4 gm daily^^^|||||^^^^^|0||||||^^^^||||||||||"."\x0D";
		$msg .= "RXR|PO|^||"."\x0D";
	}	
	return $msg;
}

sub _check_results_file {
	return (-e $root."link\\ord\\1".$acctnum.'.txt' || -e $root."link\\ord\\1-".$acctnum .'.txt'? 1 : 0);
}

sub _reset_insert {
	for my $table (qw(med medord_details med_details ord_queries ord_info)) {
		eval {
			$dbh->exec_sql("delete from $table where ibex = '$ibex'");
		};
	  ok(! $@,"$table table reset for ibex: $ibex $@");			
	}

	if (-e $root."link\\ord\\1".$acctnum .'.txt') {
		unlink($root."link\\ord\\1".$acctnum.'.txt');
	} elsif (-e $root."link\\ord\\1-".$acctnum .'.txt') {
		unlink($root."\\ord\\1-".$acctnum.'.txt' );
	}
}
