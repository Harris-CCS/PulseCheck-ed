## Verify message process for ORR HL7 type using order_num_core.pm module
##
## This is a test of options being changed for the message being
## passed in.  And then having the updated values verified.
##
## this will act also as a unit test for the process_message() method
##
## written by: brad harum
##
use strict; 
use POESIM;
use TPED::DB;
use Test::More 'no_plan';

my ($site,$instance,$type,$path) = (1,1,'inbound','order');

my $dbh = TPED::DB->new();

my $msg    = '';
my $kernel = POESIM->new($type,$path);
my $paths = $kernel->{'paths'};

my $ibex    = POESIM::PATIBEX();
my $acctnum = 'ACCTTPED99';

eval{_add_order_insert($ibex);};
if ($@) {
  ok(0,"FAILED Test order inserted for ibex: $ibex $!");
}else{
  ok(1,"Success Test order inserted for ibex: $ibex");
}

eval{$kernel->set_pat();};

if ($@) {
	ok(0,"FAILED to set test patient for ibex: $ibex");
	_reset_insert();
	$kernel->cleanup();
	exit;
}else{
  ok(1,"Success added patient ibex: $ibex");
}

my $module  = 'order_num_core';

use_ok($module);
my $mod = $module->new($paths);
isa_ok($mod,$module);

my $results = $dbh->exec_sql("SELECT site,losecs,order_number,unit FROM ord_details WHERE ibex = '$ibex'");

my $losecs  = $results->[0]->{'losecs'};
my $ordnum  = $results->[0]->{'order_number'};

eval{$dbh->exec_sql("delete from hst where ibex = '$ibex");};
my $patinfo = shift(@{$dbh->exec_sql("select acctnum,medrec,fname,lname from pat where ibex = '$ibex'")});
$patinfo->{'order_number'} = 'IBEX000'.$ordnum;

my $msg; 
eval {$msg = _get_msg($patinfo);};
if ($@) {
  ok(0,"FAILED _get_msg $!");
}else{
  ok(1,"Success _get_msg");
}

my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
my $new_unit_msg = 'HIS123456789';

$heap->{'options'}->{'meditecherror'}->{'val'} = 'N';
$heap->{'options'}->{'ordernumber'}->{'val'}   = 'order_number';

eval{$mod->process_message($heap);};
ok(! $@,"process message for option ordernumber value order_number");
my $results = shift(@{$dbh->exec_sql("select unit,order_number from ord_details where ibex = '$ibex' AND losecs = '$losecs'")});
ok($results->{'unit'} eq $new_unit_msg,"Order 1 updated for Ibex: $ibex OrderNumber: $ordnum");

eval {$dbh->exec_sql("update ord_details set unit = '' where ibex = '$ibex' AND losecs = '$losecs'")};
$heap->{'options'}->{'ordernumber'}->{'val'} = 'ibexlosecs';
$patinfo->{'order_number'} = $ordnum;
$msg  = _get_msg($patinfo);
my $heap  = $kernel->create_heap($msg,$path,$site,$instance,$type);
eval{$mod->process_message($heap);};
ok(! $@,"process message for option ordernumber value ibexlosecs");
my $results = shift(@{$dbh->exec_sql("select unit,order_number from ord_details where ibex = '$ibex' AND losecs = '$losecs'")});
ok($results->{'unit'} eq $new_unit_msg,"Order 2 updated for Ibex: $ibex OrderNumber: $ordnum");

$heap->{'options'}->{'meditecherror'}->{'val'} = 'Y';
eval{$mod->process_message($heap);};
ok(! $@,"process message for option updateblue");
my $results = shift(@{$dbh->exec_sql("select unit,error from ord_details where ibex = '$ibex' AND losecs = '$losecs'")});
ok($results->{'error'} eq 'Test ORR update',"Option meditecherror test value 'Test ORR update'");

my $results = shift(@{$dbh->exec_sql("select face from ord_details where ibex = '$ibex' AND losecs = '$losecs'")});
my $dept = {
		'L' => '1',
		'X' => '0',
		'C' => '20',
		'R' => '2',
		'Q' => '4',
		'D' => '25',
		'H' => '26',
		'E' => '3',
		'N' => '22',
		'Z' => '46'
};
my $results = shift(@{$dbh->exec_sql("select face from ord_details where ibex = '$ibex' AND losecs = '$losecs'")});
my $ordcol = 'ORD'.$dept->{$results->{'face'}};
eval{$dbh->exec_sql("update pat set $ordcol = '' where ibex = '$ibex'");};
$heap->{'options'}->{'meditecherror'}->{'val'} = 'N';
$heap->{'options'}->{'updateblue'}->{'val'} = 'Y';
eval{$mod->process_message($heap);};
ok(! $@,"process message for option updateblue value Y");
my $results = shift(@{$dbh->exec_sql("select $ordcol from pat where ibex = '$ibex'")});
ok($results->{$ordcol} =~ /\S/,"Blue flag indicator test ibex: $ibex");

_reset_data();
$kernel->cleanup();

can_ok($mod, 'new');
can_ok($mod, 'process_message');
can_ok($mod, 'pat_lookup');

sub _reset_data {
	my $ibex = POESIM::PATIBEX();

	eval {
		for my $tab (qw(med medord_details med_details ord_info ord_queries)) {
			$dbh->exec_sql("delete from $tab where ibex = '$ibex'");
		}

		if (-e "e:\\ibex\\link\\ord\\1".$acctnum .'.txt') {
			unlink("e:\\ibex\\link\\ord\\1".$acctnum.'.txt');
		} elsif (-e "e:\\ibex\\link\\ord\\1-".$acctnum .'.txt') {
			unlink("e:\\ibex\\link\\ord\\1-".$acctnum.'.txt' );
		}
	};

	ok(! $@,"med tables reset for ibex: $ibex");
}

sub _get_msg {
	my $patinfo = shift;

	my $fname   = $patinfo->{'fname'};
	my $lname   = $patinfo->{'lname'};
	my $medrec  = $patinfo->{'medrec'};
	my $acctnum = $patinfo->{'acctnum'};
	my $ordernum = $patinfo->{'order_number'};

	my $msg = "MSH|^~\@|ORR|ORR|SMS||200701180821||ORR^R01|RMS|P|2.3"."\x0D";
	$msg   .= "PID|0001||$medrec|000002946904|$lname^$fname^|||||||||||||$acctnum"."\x0D";
	$msg   .= "ORC||HIS123456789|$ordernum||||"."\x0D";
	$msg   .= "MSA|||Test ORR update|||||F"."\x0D";

	return $msg;
}

sub _add_order_insert {
	## Select data from an existing patient to 
	## populate remaining fields for insert
	##
	my $data = {};
	my $cols = '';
	my $vals = '';
	my $ibex = shift;
	my $orddte = substr($kernel->timestamp(),0,12);
	my $hash   = $dbh->exec_sql("SELECT TOP 1 * FROM ord_details where site > 0")->[0];

	foreach ( keys %{$hash} ) {
		next if ( $_ eq 'order_number' );

		if ($_ eq 'ibex') {
			$hash->{'ibex'} = $ibex;
		}

		if ($_ eq 'unit') {
			$hash->{'unit'} = '';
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
	
	if ($@) {
	  ok(0,"FAILED _add_order_insert $insert $!");
	}else{
	    ok(1,"Success _add_order_insert ");
	}

	return ( $@ || $dbh->Error() ? 0 : 1 );
}
