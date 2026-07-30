## Unit tests for MFU interfaces using mfu_core.pm module
##
## Current MFU types supported
## 	1. MFU 'Master file update ** Formulary **'
##		Sites can designate their medications to a specific Formulary 
##		(Inpatient, Outpatient, or Automated Dispensing Machine)
##
##	This will test entering and deleting a formulary.
##
##
##	written by: brad harum
##
##
use strict;
use POESIM;
use TPED::DB; 
use Test::More 'no_plan';

use Data::Dumper;

my ($site,$instance,$type,$path,$msg) = (1,1,'inbound','mfu','');

my $dbh    = TPED::DB->new();
my $kernel = POESIM->new($type,$path);
my $paths  = $kernel->{'paths'};
my $results;

use_ok('mfu_core');
my $mod = mfu_core->new($paths);
isa_ok($mod,'mfu_core');

eval{$dbh->exec_sql("delete from svc where code = 'TPEDTEST'");};
ok(! $@,"MFU test service removed TPEDTEST");
eval{$dbh->exec_sql("delete from frm where aliencode = 'TPEDTEST'");};
ok(! $@,"MFU Formulary TPEDTEST removed");

my $msg  = _get_msg('svc_add');
my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
#eval{$mod->process_message($heap);};
#ok(! $@,"process message for MAD added TPEDTEST service");
#eval{$results = $dbh->exec_sql("select name from svc where code = 'TPEDTEST'");};
#ok($results->[0]->{'name'} eq 'TPED TEST',"Service TPED TEST added for alienkey match");


my ($site,$instance,$type,$path,$msg) = (1,1,'inbound','mfu4','');

my $msg  = _get_msg('frm_add');
my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
eval{$mod->process_message($heap);};
ok(! $@,"process message for MAD formulary added TPEDTEST");
eval{$results = $dbh->exec_sql("select aliencode from frm where aliencode = 'TPEDTEST'");};
ok($results->[0]->{'aliencode'} eq 'TPEDTEST',"Formulary verified TPEDTEST");

my $msg  = _get_msg('frm_remove');
my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
eval{$mod->process_message($heap);};
ok(! $@,"process message for MDC delete formulary TPEDTEST");
eval{$results = $dbh->exec_sql("select aliencode from frm where aliencode = 'TPEDTEST'");};
ok(! $results->[0]->{'aliencode'} ,"Formulary MDC remove verified TPEDTEST");

eval{$dbh->exec_sql("delete from svc where code = 'TPEDTEST'");};
ok(! $@,"MFU test service removed TPEDTEST");
eval{$dbh->exec_sql("delete from idx where name = 'TPED Test'");};
ok(! $@,"MFU department removed for TPED Test");

sub _get_msg {
	my $msg_type = shift;	

	my $msg = ''; 
	my @mfu = ();

	if ( $msg_type eq 'svc_add' ) {
		@mfu = (
			'MSH|^~\&|OE|site_one|IBEX|PULSECHECK|||MFN^M01|3276|P|2.3|',
			'MFI|SM||UPD|',
			'MFE|MAD|||',
			'CDM||TPEDTEST|TPED Test|TPED TEST|TPED Test||A',
			'ZCF|TPED|TPED^TPED QUERY TEST|Y|text|75|TEST FROM TPED'
		);
	}

	if ( $msg_type eq 'frm_add' ) {
		@mfu = (
			'MSH|^~\&|PHA|CVMC|IBEX|PULSECHECK|200610161344||MFN^M01|4-ACET120S9|P|2.3|4',
			'MFI|SM||UPD|200610161344',
			'MFE|MAD|||ACET120S9||',
			'ZFM|50580050130|TPEDTEST|TYLENOL (ACETAMINOPHEN)||3819'
		);
	}

	if ( $msg_type eq 'frm_remove' ) {
		@mfu = (
			'MSH|^~\&|PHA|CVMC|IBEX|PULSECHECK|200610161344||MFN^M01|4-ACET120S9|P|2.3|4',
			'MFI|SM||UPD|200610161344',
			'MFE|MDC|||ACET120S9||',
			'ZFM|50580050130|TPEDTEST|TYLENOL (ACETAMINOPHEN)||3819'
		);
	}

	return join("\x0D",@mfu);
}





