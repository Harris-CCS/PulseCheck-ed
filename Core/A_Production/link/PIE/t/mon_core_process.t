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

my ($site,$instance,$type,$path) = (1,1,'inbound','monitors');

my $dbh    = TPED::DB->new();
my $kernel = POESIM->new($type,$path);  
my $paths  = $kernel->{'paths'};
my $ibex   = POESIM::PATIBEX();
#_reset_insert($paths);

eval{$kernel->set_pat();};

if ($@) {
	ok(0,"FAILED to set test patient for ibex: $ibex");
	_reset_insert();
	$kernel->cleanup();
	exit;
}

_reset_insert($paths);
my $module = 'mon_core';

use_ok($module);
my $mod = $module->new($paths);
isa_ok($mod,$module);

my $file = "$paths->{'modules'}$module".'.pm';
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

my $vendor  = 'CareFusion';
my $acctnum = $pinfo->{'acctnum'};
my $msg     = _get_msg('CF',$pinfo);
my $heap    = $kernel->create_heap($msg,$path,$site,$instance,$type);

$mod->{'logger'} = $heap->{'logger'};
$mod->{'db'}     = (defined $heap->{'dbh'} ? $heap->{'dbh'} : TPED::DB->new());
$mod->{'trace'}  = $heap->{'msgtrace'};
$mod->{'msh_site'} = $site;

my $ret;
print "--- VERIFY _match_account_number \n";
$mod->{'pid_acctnum'} = 'pidacctnum';
eval{$ret = $mod->_match_account_number();};
print $@ if ($@);
ok( $ret eq undef,'Ibex is not returned for account number');
ok( $mod->{'error'} == 1,'Error was set');
$mod->{'pid_acctnum'} = $pinfo->{'acctnum'};
eval{$ret = $mod->_match_account_number();};
print $@ if ($@);
ok( $ret == $pinfo->{'ibex'},'Ibex is returned for account number');

if ( _add_bed_insert() ) {
  print "--- VERIFY _match_bed_id \n";
  $mod->{'pv1_dept'} = 'dept';
  $mod->{'pv1_ward'} = 'ward';
  $mod->{'pv1_bed'} = 'bed';
  eval{$ret = $mod->_match_bed_id();};
  print $@ if ($@);
  ok( $ret eq undef,'Ibex is not returned for invalid bed id');
  ok( $mod->{'error'} == 1,'Error was set');
  $mod->{'pv1_dept'} = 'ICU';
  $mod->{'pv1_ward'} = 'ICU';
  $mod->{'pv1_bed'} = '9999';
  eval{$ret = $mod->_match_bed_id();};
  print $@ if ($@);
  ok( $ret == $pinfo->{'ibex'},'Ibex is returned for valid bed id');
  _reset_insert($paths)
} else {
	print "--- VERIFY _match_bed_id NOT COMPLETED\n";
}

print "--- VERIFY _match_medical_record \n";
$mod->{'pid_medrec'} = 'pidmedrec';
eval{$ret = $mod->_match_medical_record();};
print $@ if ($@);
ok( $ret eq undef,'Ibex is not returned for invalid medical record number');
ok( $mod->{'error'} == 1,'Error was set');
$mod->{'pid_medrec'} = $pinfo->{'medrec'};
eval{$ret = $mod->_match_medical_record();};
print $@ if ($@);
ok( $ret == $pinfo->{'ibex'},'Ibex is returned using medical record number');

if ( _add_bed_insert() ) {
	print "--- VERIFY _match_monitor_id \n";
  $mod->{'pv1_monitor'} = 'pv1monitor';
  eval{$ret = $mod->_match_monitor_id();};
  print $@ if ($@);
  ok( $ret eq undef,'Ibex is not returned for invalid monitor id');
  ok( $mod->{'error'} == 1,'Error was set');
  $mod->{'pv1_monitor'} = 'Monitor1';
  eval{$ret = $mod->_match_monitor_id();};
  print $@ if ($@);
  ok( $ret == $pinfo->{'ibex'},'Ibex is returned using monitor id');
  _reset_insert($paths)
} else {
	print "--- VERIFY _match_monitor_id using beds need to be updated NOT COMPLETED \n";
}

  
print "----- VERIFY MONITOR FILES CREATED FOR EACH MATCH VALUE\n";
$heap->{options}->{'vendor'}->{'val'} = $vendor;
$heap->{'options'}->{'vendor'}->{'drilldown'}->{$vendor}->{'match'}->{'val'} = 'AcctNum';
eval{$mod->process_message($heap);};
ok($mod->{pid_acctnum},'Account Number field is defined');
ok(_check_monitor_file($paths),"Monitor file created for AcctNum");
_reset_insert($paths);
ok(! _check_monitor_file($paths),"Monitor file deleted for AcctNum");

$heap->{'options'}->{'vendor'}->{'drilldown'}->{$vendor}->{'match'}->{'val'} = 'MedRec';
eval{$mod->process_message($heap);};
ok($mod->{pid_medrec},'Medical Record field is defined');
ok(_check_monitor_file($paths),"Monitor file created for MedRec");
_reset_insert($paths);
ok(! _check_monitor_file($paths),"Monitor file deleted for MedRec");

if ( _add_bed_insert() ) {
	ok(1,"*** Test insert for Bed 9999 ***");
	$heap->{'options'}->{'vendor'}->{'drilldown'}->{$vendor}->{'match'}->{'val'} = 'BedID';
	ok($mod->{pv1_dept},'Dept field is defined');
	ok($mod->{pv1_ward},'Ward field is defined');
	ok($mod->{pv1_bed},'Bed field is defined');	
	eval{$mod->process_message($heap);};
	ok(_check_monitor_file($paths),"Monitor file created for Bed");
	_reset_insert($paths);
	ok(! _check_monitor_file($paths),"Monitor file deleted for Bed");
}	

if ( _add_bed_insert() ) {
	ok(1,"*** Test insert for monitor1 ***");
	$heap->{'options'}->{'vendor'}->{'drilldown'}->{$vendor}->{'match'}->{'val'} = 'MonitorID';
	eval{$mod->process_message($heap);};
	print $@ if ($@);
	ok($mod->{pv1_monitor},'Monitor field is defined');
	ok($mod->{pv1_dept},'Dept field is defined');
	ok($mod->{pv1_ward},'Ward field is defined');
	ok($mod->{pv1_bed},'Bed field is defined');
	ok(_check_monitor_file($paths),"Monitor file created for MonitorID");
	_reset_insert($paths);
	ok(! _check_monitor_file($paths),"Monitor file deleted for Monitor");
} 

_reset_insert($paths);
$kernel->cleanup();

# _get_message 
#
# Input:  Vendor type
#         Patient data hash
#
# Output: HL7 message to post
#
sub _get_msg {
	my $type    = shift;
	my $patinfo = shift;

	my $dob       = $patinfo->{'dob'};
	my $ibex      = $patinfo->{'ibex'};
	my $fname     = $patinfo->{'fname'};
	my $lname     = $patinfo->{'lname'};
	my $medrec    = $patinfo->{'medrec'} || 'MRTEST';
	my $acctnum   = $patinfo->{'acctnum'} || 'ANTEST';
	my $ordernum  = $patinfo->{'order_number'};
	my $timestamp = $kernel->timestamp();

	my $msg;

	if ( $type eq 'CF' ) {
		$msg  = "MSH|^~\&|CareFusion|IBEX|HIS|IBEX|$timestamp||ORU^R01|$timestamp|P|2.5|||\x0D";
		$msg .= "PID|||$medrec||$lname^$fname^|||M||||||||||$acctnum|||\x0D";
		$msg .= "PV1||I|ICU^ICU^9999^P|Monitor1|||20089|||||||||||||\x0D";
		$msg .= "OBR|||1488263|VITALS|||$timestamp|||wmcleo01|||||\x0D";
		$msg .= "OBX|||V-TEMP||36.5|C|||||F|||$timestamp"."0000|||||\x0D";
		$msg .= "OBX|||TSRC||Tympanic||||||F|||$timestamp"."130000|||||\x0D";
	}

	my $update = "update pat set dept='ICU', ward = 'ICU', bed = '9999' where ibex = '$ibex'";
	eval{$dbh->exec_sql($update);};
  print $@ if ($@);
  print $dbh->Error() if ($dbh->Error());

	return $msg;
}

# _check_monitor_file 
#
# Input: paths hash
#
# Output: 1 ( monitor file exists)/ 0 (monitor files do not exist
#
sub _check_monitor_file {
	my $paths   = shift;

	my $monfile = $paths->{root} . 'link' . "\\" . 'mon' . "\\" . $ibex;
	my $tmpfile = $paths->{root} . 'link' . "\\" . 'mon' . "\\" . $ibex . '.tmp';

	return ( -e $monfile || -e $tmpfile ? 1 : 0 );
}

# _add_bed_insert - insert a bed to use for testing and assign a patient to the monitor
# 
# Input: none
#
# Output: 0 (error inserting bed) / 1 ( success inserting bed )
#
sub _add_bed_insert {
	## Select data from an existing patient to 
	## populate remaining fields for insert
	##
	return 0;
	my $data = {};
	my $columns = '';
	my $values = '';
	my $ibex = POESIM::PATIBEX();
	my $hash   = $dbh->exec_sql("SELECT TOP 1 * FROM bed where ibex <> ''")->[0];

	for my $field ( keys %{$hash} ) {
		if ($field eq 'ibex') {
			$hash->{'ibex'} = $ibex;
		}
		if ($field eq 'bed') {
			$hash->{'bed'} = 9999;
		}
		if ($field eq 'ward') {
			$hash->{'ward'} = 'ICU';
		}		
		if ($field eq 'dept') {
			$hash->{'dept'} = 'ICU';
		}
		if ($field eq 'site') {
			$hash->{'site'} = 1;
		}
		if ($field eq 'monitor') {
			$hash->{'monitor'} = 'Monitor1';
		}		
		$columns .= $field.',';
		$values .= "'".$hash->{$field}."',";
	}

	$columns =~ s/\,$//;
	$values =~ s/\,$//;
	my $insert = 'insert into bed ('.$columns.') values ('.$values.')';
	eval{$dbh->exec_sql($insert);};

	return ( $@ || $dbh->Error() ? 0 : 1);
}

#  _reset_insert - Clears the entry added to the bed table and unlinks test files
# 
# parms: paths hash
#
# returns: none
#  
sub _reset_insert {
	my $paths   = shift;
	my $monfile = $paths->{root} . 'link' . "\\" . 'mon' . "\\" . $ibex;
	my $tmpfile = $paths->{root} . 'link' . "\\" . 'mon' . "\\" . $ibex . '.tmp';

	my $file;
	eval {
		$dbh->exec_sql("delete from bed WHERE site = 1 AND dept = 'ICU' AND ward = 'ICU' AND bed = '9999'");

		if (-e "$monfile") {
			$file = $monfile;
			unlink( "$monfile" );
		}
		if (-e "$tmpfile") {
			$file = $tmpfile;
			unlink( "$tmpfile" );
		}
	};

	ok(! $@,"Tables cleared for test ibex: $ibex");
	ok(! $@,"Monitor file $file deleted for test ibex: $ibex");
}
