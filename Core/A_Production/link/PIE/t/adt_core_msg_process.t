## verify access to the program and all modules for adt_core.pm
## this test program is specific to the process_message method.  It
## generates HL7 ADT messages and calls process_message() passing in
## the heap just like POE does.
##
##
use strict;
use POESIM;
use TPED::DB; 
use Data::Dumper;
use Test::More qw(no_plan);

my $DBH = TPED::DB->new();
my ($site,$instance,$type,$path) = (1,1,'inbound','adt');

my $msg    = '';
my $kernel = POESIM->new($type,$path);  
my $paths  = $kernel->{'paths'};
my $ibex   = POESIM::PATIBEX();

$kernel->cleanup();

my $module = 'adt_core';

use_ok($module);
my $mod = $module->new($paths);
isa_ok($mod,$module);

can_ok($mod, 'process_message');

my $results  = [];
my $pieroot  = $paths->{'pieroot'};
my $ibexroot = $paths->{'ibexroot'};

my $msg  = _get_raw_msg('pix','adt');
my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);

my $site    = 1;
my $pidid   = $heap->{'message'}->{'mapped'}->{'patient'}->{'person'}; 
my $fname   = $heap->{'message'}->{'mapped'}->{'patient'}->{'fname'}; 
my $lname   = $heap->{'message'}->{'mapped'}->{'patient'}->{'lname'};
my $medrec  = $heap->{'message'}->{'mapped'}->{'patient'}->{'medrec'};
my $acctnum = $heap->{'message'}->{'mapped'}->{'patient'}->{'acctnum'};

my $hiefile = $site.'___'.$acctnum.'___'.$medrec.'___'.$fname.'___'.$lname.'___'.$pidid;
my $hiepath = "$paths->{'root'}\\link\\pie\\link\\hiequeue\\outbound\\ccd\\hieadt\\$hiefile";

eval {$mod->process_message($heap)};
ok(-e "$hiepath","HIE trigger test file created");
unlink("$hiepath");
eval{$results = $DBH->exec_sql("delete from adt where acctnum = '$acctnum'");};
ok(! $@,"test patient removed from triage table adt acctnum $acctnum");
print " -------- A04 MSG TEST --------- \n";
my $msg  = _get_raw_msg('a04',$path);
my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
eval {$mod->process_message($heap)};
if ($@ && $@ =~ /(errcode|errormsg)/im) {
  ok(0,'DB Error failure msg'.$@) 
} else {
  ok(! $@,'process_message() ADT Triage A04');
}
eval {
	$results = $DBH->exec_sql("select first,last from adt where first = '$fname' and last = '$lname'");
};
ok(scalar(@{$results}),'ADT Triage A04 processed '."$fname $lname");
_delete_hie_trigger($paths,$site,$fname,$lname,$acctnum,$medrec);

print " -------- DO DELETE MSG TEST A03/A23 --------- \n";

$msg = _get_raw_msg('a23',$path);
my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
eval { $mod->process_message($heap) };
if ($@ && $@ =~ /(errcode|errormsg)/im){
  ok(0,'DB Error failure'.$@) if ($@ && $@ =~ /(errcode|errormsg)/im);
} else {
  ok(! $@,'process_message() ADT delete A23');
}
my $sql = "select * from adt where medrec = '$medrec'";
eval {$results = $DBH->exec_sql("$sql");};
ok(! scalar(@{$results}),'ADT delete message processed');
ok(0,'DB Error failure'.$@) if ($@ && $@ =~ /(errcode|errormsg)/im);

print " -------- DO TRANSFER MSG TEST A01 --------- \n";

eval{$kernel->set_pat();};
my $sql = "select * from pat where ibex = '$ibex' AND site = '1'";
eval {$results = $DBH->exec_sql("$sql");};
ok(0,'DB Error failure'.$@) if ($@ && $@ =~ /(errcode|errormsg)/im);
my $ibex = $results->[0]->{'ibex'};
my $admitarea = $results->[0]->{'admitarea'};
my $admitroom = $results->[0]->{'admitroom'};
$msg = _get_raw_msg('A01',$path);
my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
eval { $mod->process_message($heap) };
ok(! $@,'transfer_message() ADT Transfer A01');
my $sql = "select ibex from pat where admitarea = 'SURG' AND admitroom = '11111' AND ibex = '$ibex' AND site = '1'";
eval { $results = $DBH->exec_sql("$sql")};
ok($results->[0]->{'ibex'} == $ibex,'ADT process_transfer verified');
my $sql = "update pat set admitarea = '$admitarea', admitroom = '$admitroom' where ibex = '$ibex'";
eval {$results = $DBH->exec_sql("$sql");};
ok(0,'DB Error failure'.$@) if ($@ && $@ =~ /(errcode|errormsg)/im);
ok(! $@,'transfer_message() Pat data values reset');

eval{$results = $DBH->exec_sql("delete from adr where medrec = 'MEDRECTPED99'");};
ok(! $@,"test patient removed from adr table medrec MEDRECTPED99");
eval{$kernel->set_address();};

print " -------- DO UPDATE TEST A08  --------- \n";

eval {$results = $DBH->exec_sql("select medrec from pat where ibex = '$ibex' AND site = '1'");};
my $medrec = $results->[0]->{'medrec'};
eval {$results = $DBH->exec_sql("select * from adr where medrec = '$medrec'");};
my $addr1 = $results->[0]->{'addr1'};

my $addr1_update;
my $msg  = _get_raw_msg('a08',$path);
my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
eval {$mod->process_message($heap)};
eval {$addr1_update = $DBH->exec_sql("select addr1 from adr where medrec = '$medrec'")->[0]->{'addr1'};};
ok($addr1 ne $addr1_update,'A08 address info updated'.$@);
eval {$results = $DBH->exec_sql("delete from adr where medrec = '$medrec'");};
ok(! $@ ,'A08 test address info removed from adr table'.$@);

print " -------- DO MERGE ACCT NUM TEST A44 --------- \n";

my $msg  = _get_raw_msg('a44',$path);
my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
eval {$mod->process_message($heap)};
ok(! $@ && ! $DBH->Error(),'A44 merge account');

print " -------- DO MERGE MESSAGE TEST A18 --------- \n";

my $msg  = _get_raw_msg('a18',$path);
my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
eval {$mod->process_message($heap)};
ok(! $@,'A18 merge message, process_message eval'.$@);
ok(! $DBH->Error(),'A18 merge message database entry'.$@);

print " -------- DO ALLERGY UPDATE TEST A60 --------- \n";

my $msg  = _get_raw_msg('a08',$path,'a60');
my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
eval {$mod->process_message($heap)};
ok(! $@ && ! $DBH->Error(),'A60 allergy update message'.$@);
ok($DBH->exec_sql("select ibex from alg where cmt = 'testing A60'")->[0]->{'ibex'} == $ibex, "A60 allergy update verified");

print " -------- END PROCESS TESTS --------- \n";

$kernel->cleanup();

sub _get_raw_msg {
	my $type = uc(shift);
	my $path = shift;
	my $evn  = uc(shift) || $type;

	my $msg;
	my $test_file = "$pieroot\\t\\$path".'_'.$type.'_cpy.log';

	if (-e "$test_file") {
		open(FI,"$test_file");
		while (<FI>) {
			$_ =~ s/\x0A+$//g;
			unless ($_ =~ /\x0D$/) {
				$_ .= "\x0D";
			}
			$msg .= $_;
		}
		close FI;
		$msg =~ s/^.*\x0B//;
		$msg =~ s/(\x0D)?\x1C\x0D$//;
		return $msg;
	}

	if ( $path =~ /adt/i && $type =~ /pix/i ) {
		$msg .= 'MSH|^~\&|ADT|1|Ibex|1|20100101010101||ADT^A04|1|D|2.3'."\x0D";
		$msg .= 'EVN|A04|20100101010101'."\x0D";
		$msg .= 'PID||PID1|MEDRECTPED99^^^^MR~corid1234|PID123456789|ADT0101^NUM0101^""||19580501|F||1|0101 OVERLOOK RD^^WEST ORANGE^NJ^07052||123-444-0101||E|||ACCTTPED99^^^B|111220101'."\x0D";

		return $msg;
	}

	if ( $path =~ /adt/i && $type =~ /a04/i ) {
		$msg .= 'MSH|^~\&|ADT|1|Ibex|1|20100101010101||ADT^A04|1|D|2.3'."\x0D";
		$msg .= 'EVN|A04|20100101010101'."\x0D";
		$msg .= 'PID||PID1|MEDRECTPED99^^^^MR~corid1234||ADT0101^NUM0101^""||19580501|F||1|0101 OVERLOOK RD^^WEST ORANGE^NJ^07052||123-444-0101||E|||ACCTTPED99^^^B|111220101'."\x0D";

		return $msg;
	}

	my ($sql,$results);
	my $ibex = POESIM::PATIBEX();

	if ($type =~ /a23/i) {
		$sql = "select * from adt where medrec = 'MEDRECTPED99'";
	} else {
		$sql = "select * from pat where ibex = '$ibex' AND site = '1'";
	  }

	eval {$results = $DBH->exec_sql("$sql");};

	if ( $@ || ! scalar(@{$results}) ) {
		ok(0,"Problem with pat data query for $path - $type - $@");
		exit;
	}

	my $dob     = $results->[0]->{'dob'};
	my $ibex    = $results->[0]->{'ibex'};
	my $fname   = $results->[0]->{'fname'};
	my $lname   = $results->[0]->{'lname'};
	my $gender  = $results->[0]->{'gender'};
	my $medrec  = $results->[0]->{'medrec'};
	my $acctnum = $results->[0]->{'acctnum'};

	$msg .= 'MSH|^~\&|ADT|1|Ibex|1|'.$ibex.'||ADT^'.$type.'|1|D|2.3'."\x0D";
	$msg .= 'EVN|'.$evn.'|'.$ibex."\x0d";

	if ( $path =~ /adt/i && $type =~ /a08/i  && $evn =~ /a08/i ) {
		$msg .= 'PID||PID1|'.$medrec.'||'.$lname.'^'.$fname.'^""||'.$dob.'|'.$gender.'||1|0001 UPDATE TEST A08 RD^^ADT A08^IL^00000|||||||'.$acctnum.'^^^B|111220101'."\x0d";
	} elsif ( $path =~ /adt/i && $type =~ /a08/i  && $evn =~ /a60/i ) {
		$msg .= 'PID||PID1|'.$medrec.'||'.$lname.'^'.$fname.'^""||'.$dob.'|'.$gender.'||1|0001 UPDATE TEST A08 RD^^ADT A08^IL^00000|||||||'.$acctnum.'^^^B|111220101'."\x0d";
		$msg .= 'PV1|||||||||||||||||||||'."\x0d";
		$msg .= 'IAM||DA|1605^Acetaminophen^99ING|||U||testing A60||Shortness of Breath|||||||I|SDahal^Dahal, Sushma^^^^^^^SOARIAN||200906231556|||||||1605^Acetaminophen^99ING'."\x0d";
		$msg .= 'IAR|^Shortness of Breath|MO||'."\x0d";
	} elsif ( $path =~ /adt/i && $type =~ /a01/i  && $evn =~ /a01/i ) {
		$msg .= 'PID||PID1|'.$medrec.'||'.$lname.'^'.$fname.'^""||'.$dob.'|'.$gender.'||1|0001 UPDATE TEST A08 RD^^ADT A08^IL^00000|||||||'.$acctnum.'^^^B|111220101'."\x0d";
		$msg .= 'PV1|||SURG^11111||||||||||||||||'."\x0d";
	} elsif ( $path =~ /adt/i && $type =~ /a23/i  && $evn =~ /a23/i ) {
		$msg .= 'PID||PID1|'.$medrec.'||'.$lname.'^'.$fname.'^""||'.$dob.'|'.$gender.'||||||||||'.$acctnum.'|111220101'."\x0d";
	} elsif ( $path =~ /adt/i && $type =~ /a44/i  && $evn =~ /a44/i ) {
		$msg .= 'PID||PID1|'.$medrec.'||'.$lname.'^'.$fname.'^""||'.$dob.'|'.$gender.'||1|0001 UPDATE TEST A08 RD^^ADT A08^IL^00000|||||||'.$acctnum.'^^^B|111220101'."\x0d";
		$msg .= 'MRG|||'.$acctnum.'|||||||||||||||'."\x0d";
	}

	return $msg;
}

sub _delete_hie_trigger {
	my ($paths,$site,$fname,$lname,$acct,$medrec) = @_;
	my $hiequeue = $paths->{'hiequeue'}."outbound\\\\ccd\\hieadt\\";
	opendir(DIR,"$hiequeue");
	while(my $file = readdir(DIR) ) {
		next if ($file =~ /^\./);
		if ( ($file =~ /$acct/ || $file =~ /$medrec/) ) {
			ok(1,"HIE ADT trigger file created");
			ok(1,"Deleted HIE ADT trigger file");
			unlink("$hiequeue\\$file");
			last;
		}
	}
	closedir DIR;
}
