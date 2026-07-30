## Unit tests for MFU interfaces using mfu_core.pm module
##
## Current MFU types supported
## 	1. MFU 'Master file update ** Service **'
## 		Services are orders that can be placed in your emergency department. Services also have 
##		queries attached to them which are conditions that must be asked prior to assigning a 
##		service order to a patient. These queries have codes associated that this will also test
##		for adding and updates.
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

my $module = 'mfu_core';

use_ok($module);
my $mod = $module->new($paths);
isa_ok($mod,$module);

_reset_tables();

my $msg = _get_msg('svc_add');
my $heap  = $kernel->create_heap($msg,$path,$site,$instance,$type);
$heap->{options}->{meditech}->{val} = 'N';
$heap->{options}->{'depts-L'}->{val} = '';
eval{$mod->process_message($heap);};
ok(! $@,"process message MAD meditech-opt:N and no Department defined");
eval{$results = $dbh->exec_sql("select svc from svc where name = 'TPED TEST'");};
ok($results->[0]->{'svc'} !~ /\S/,"service name TPED TEST NOT Added");

_reset_tables();

my $msg = _get_msg('svc_add');
my $heap  = $kernel->create_heap($msg,$path,$site,$instance,$type);
$heap->{options}->{meditech}->{val} = 'Y';
$heap->{options}->{'depts-L'}->{val} = '';
eval{$mod->process_message($heap);};
ok(! $@,"process message MAD meditech-opt:Y and no Department defined");
eval{$results = $dbh->exec_sql("select svc from svc where name = 'TPED TEST'");};
ok($results->[0]->{'svc'} !~ /\S/,"service name TPED TEST NOT Added");

_reset_tables();

my $msg = _get_msg('svc_add');
my $heap  = $kernel->create_heap($msg,$path,$site,$instance,$type);
$heap->{options}->{meditech}->{val} = 'N';
$heap->{options}->{'depts-L'}->{val} = 'TPED Test';
eval{$mod->process_message($heap);};
ok(! $@,"process message MAD meditech-opt:N and Department defined");
eval{$results = $dbh->exec_sql("select svc from svc where name = 'TPED TEST'");};
ok($results->[0]->{'svc'} =~ /\S/,"service name TPED TEST Added");

_reset_tables();

my $msg = _get_msg('svc_add');
my $heap  = $kernel->create_heap($msg,$path,$site,$instance,$type);
$heap->{options}->{meditech}->{val} = 'Y';
$heap->{options}->{'depts-L'}->{val} = 'TPED Test';
$heap->{options}->{'mtcodedash'}->{val} = '-';
eval{$mod->process_message($heap);};
ok(! $@,"process message MAD mtcodedash meditech-opt:Y and Department defined");
eval{$results = $dbh->exec_sql("select svc from svc where code = 'TPED Test-TPEDSVC'");};
ok($results->[0]->{'svc'} =~ /\S/,"service name mtcodedash Dept name and Code joined and service added");

_reset_tables();

my $msg = _get_msg('svc_add');
my $heap  = $kernel->create_heap($msg,$path,$site,$instance,$type);
$heap->{options}->{meditech}->{val} = 'N';
$heap->{options}->{'depts-L'}->{val} = 'TPED Test';
eval{$mod->process_message($heap);};
ok(! $@,"process message MAD meditech-opt:N and Department defined");
eval{$results = $dbh->exec_sql("select svc from svc where name = 'TPED TEST'");};
ok($results->[0]->{'svc'} =~ /\S/,"service name TPED TEST Added");

my $msg = _get_msg('svc_inactivate');
my $heap  = $kernel->create_heap($msg,$path,$site,$instance,$type);
eval{$mod->process_message($heap);};
ok(! $@,"process message for MDC in-activate TPEDTEST service");
eval{$results = $dbh->exec_sql("select status from svc where name = 'TPED TEST'");};
ok($results->[0]->{'status'} eq 'I',"service name TPED TEST Inactivate");

my $msg = _get_msg('svc_reactivate');
my $heap  = $kernel->create_heap($msg,$path,$site,$instance,$type);
eval{$mod->process_message($heap);};
ok(! $@,"process message for MDC de-activate TPEDTEST service");
eval{$results = $dbh->exec_sql("select status from svc where name = 'TPED TEST'");};
ok($results->[0]->{'status'} eq 'A',"service name TPED TEST re-activated");

my $msg  = _get_msg('svc_update');
my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
eval{$mod->process_message($heap);};
ok(! $@,"process message for MUP update service name");
eval{$results = $dbh->exec_sql("select name from svc where name = 'TPED TEST2'");};
ok($results->[0]->{'name'} eq 'TPED TEST2',"MUP service name update verified");

_reset_tables();

my $msg  = _get_msg('svc_add_multi_query');
my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
eval{$mod->process_message($heap);};
ok(! $@,"process message for multiple query adds");
eval{$results = $dbh->exec_sql("select * from query_defaults where svccode = 'TPEDSVC'");};
ok(scalar(@{$results}) >= 2,"Multiple queries added");

my $msg  = _get_msg('svc_update_query_codes');
my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
$heap->{'options'}->{'orddefaults'}->{'val'} = 'Y';
eval{$mod->process_message($heap);};
ok(! $@,"process message for multiple query adds");
eval{$results = $dbh->exec_sql("select mnemonic from query_defaults where svccode = 'TPEDSVC' and mnemonic = 'TPED3'");};
ok($results->[0]->{'mnemonic'} eq 'TPED3' ,"Queries code updated TPED3");
eval{$results = $dbh->exec_sql("select mnemonic from query_defaults where svccode = 'TPEDSVC' and mnemonic = 'TPED4'");};
ok($results->[0]->{'mnemonic'} eq 'TPED4' ,"Queries code updated TPED4");

_reset_tables();

sub _get_msg {
	my $msg_type = shift;	

	my $msg = ''; 
	my @mfu = ();

	if ( $msg_type eq 'svc_add' ) {
		@mfu = (
			'MSH|^~\&|OE|site_one|IBEX|PULSECHECK|||MFN^M01|3276|P|2.3|',
			'MFI|SM||UPD|',
			'MFE|MAD|||',
			'CDM||TPEDSVC|TPED Test|TPED TEST|TPED Test||A',
			'ZCF|TPED|TPED^TPED QUERY TEST|Y|text|75|TEST FROM TPED'
		);
	}

	if ( $msg_type eq 'svc_inactivate' ) {
		@mfu = (
			'MSH|^~\&|OE|site_one|IBEX|PULSECHECK|||MFN^M01|3276|P|2.3|',
			'MFI|SM||UPD|',
			'MFE|MDC|||',
			'CDM||TPEDSVC|TPED Test|TPED TEST|TPED Test||I'
		);
	}

	if ( $msg_type eq 'svc_reactivate' ) {
		@mfu = (
			'MSH|^~\&|OE|site_one|IBEX|PULSECHECK|||MFN^M01|3276|P|2.3|',
			'MFI|SM||UPD|',
			'MFE|MAC|||',
			'CDM||TPEDSVC|TPED Test|TPED TEST|TPED Test||I'
		);
	}

	if ( $msg_type eq 'svc_add_multi_query' ) {
		@mfu = (
			'MSH|^~\&|OE|site_one|IBEX|PULSECHECK|||MFN^M01|3276|P|2.3|',
			'MFI|SM||UPD|',
			'MFE|MAD|||',
			'CDM||TPEDSVC|TPED Test|TPED TEST|TPED Test||A',
			'ZCF|TPED|TPED^TPED QUERY TEST|Y|text|75|TEST FROM TPED',
			'ZCF|TPED2|TPED2^TPED QUERY TEST2|N|text|75|TEST2 FROM TPED'
		);
	}

	if ( $msg_type eq 'svc_update' ) {
		@mfu = (
			'MSH|^~\&|OE|site_one|IBEX|PULSECHECK|||MFN^M01|3276|P|2.3|',
			'MFI|SM||UPD|',
			'MFE|MUP|||',
			'CDM||TPEDSVC|TPED Test|TPED TEST2|TPED Test||A',
			'ZCF|TPED|TPED^TPED QUERY TEST2|Y|text|75|TEST FROM TPED'
		);
	}

	if ( $msg_type eq 'svc_update_query_codes' ) {
		@mfu = (
			'MSH|^~\&|OE|site_one|IBEX|PULSECHECK|||MFN^M01|3276|P|2.3|',
			'MFI|SM||UPD|',
			'MFE|MUP|||',
			'CDM||TPEDSVC|TPED Test|TPED TEST|TPED Test||A',
			'ZCF|TPED3|TPED3^TPED QUERY TEST|Y|text|75|TEST3 FROM TPED',
			'ZCF|TPED4|TPED4^TPED QUERY TEST2|N|text|75|TEST4 FROM TPED'
		);
	}

	map{$msg .= $_."\x0D";} @mfu;
	return $msg;
}

sub _reset_tables {
	eval{
		$dbh->exec_sql("delete from svc where name like 'TPED%'");
		$dbh->exec_sql("delete from idx where name like 'TPED%'");
		$dbh->exec_sql("delete from cde where name like 'TPED%'");
		$dbh->exec_sql("delete from query_defaults where svccode like 'TPED%'");
	};
	ok(! $@,"MFU test service, departments and queries removed");
}



