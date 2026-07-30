## process tests for MFU interfaces using mfu_core.pm module
##
## Current MFU types supported
## 	1. MFU  Master file update ** order code updates **
## 		Services are orders that can be placed in your emergency department. Along with services are 
##		CPT codes used for billing and price information that can be added.
##
##		This test will add a service and CPT code and price.
##		It verifies the cpt code and price entry.
##
##	written by: brad harum
##
##
use strict;
use POESIM;
use TPED::DB; 
use XML::Simple;
use Test::More 'no_plan';

use Data::Dumper;

my ($site,$instance,$type,$path,$msg) = (1,1,'inbound','mfu','');

my $dbh    = TPED::DB->new();
my $kernel = POESIM->new($type,$path);
my $paths  = $kernel->{'paths'};

my $results;
my $num;
my $maps;

use_ok('mfu_core');
my $mod = mfu_core->new($paths);
isa_ok($mod,'mfu_core');

eval{$results = $dbh->exec_sql("select type from ord_code_set where name = 'TPEDTEST'");};
my $typeid = $results->[0]->{'type'};
eval{$dbh->exec_sql("delete from ord_codes where type = '$typeid'");};
eval{$dbh->exec_sql("delete from ord_code_set where name = 'TPEDTEST'");};

my $msg  = _get_msg('code_update','TPEDTEST');
my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type,$maps);
_set_heap($heap);
eval{$mod->process_message($heap);};
ok(! $@,"process message for adding new order code set");

eval{$results = $dbh->exec_sql("select typeid from ord_code_set where name = 'TPEDTEST'");};
ok(! $@ && $results->[0]->{'typeid'},"Ord code set typeid:$results->[0]->{'type'} for TPEDTEST");
my $typeid = $results->[0]->{'typeid'};
eval{$results = $dbh->exec_sql("select name from ord_codes where type = '$typeid' AND status = 'A'");};
for my $ref ( @{$results} ) {
	ok($ref->{'name'} =~ /(tped1|tped2)/i,"Ord codes verified for $1 TPEDTEST");
}

my $msg  = _get_msg('code_update2','TPEDTEST');
my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type,$maps);
_set_heap($heap);
eval{$mod->process_message($heap);};
ok(! $@,"process message for updating order codes");
eval{$results = $dbh->exec_sql("select name from ord_codes where type = '$typeid' AND status = 'A'");};
for my $ref ( @{$results} ) {
	ok($ref->{'name'} =~ /(tped3|tped4)/i,"Ord codes verified for $1 TPEDTEST");
}

eval{$dbh->exec_sql("delete from ord_codes where type = '$typeid'");};
eval{$dbh->exec_sql("delete from ord_code_set where name = 'TPEDTEST'");};
eval{$results = $dbh->exec_sql("select name from ord_codes where type = '$typeid' AND status = 'A'");};
ok(! $@ && ! scalar(@$results),"order codes settings cleared");

sub _set_heap {
	my $heap = shift;

	$heap->{'message'}->{'mapped'}->{'version'}->{'identifier'} = 'CM';
	$heap->{'options'}->{'meditech'}->{'val'} = 'Y';
	$heap->{'options'}->{'ordcodes'}->{'val'} = 'Y';
}

sub _get_msg {
	my $msg_type = shift;	
	my $name     = shift;	

	my $msg = ''; 
	my @mfu = ();

	if ( $msg_type eq 'code_update' ) {
		@mfu = (
			'MSH|^~\&|OE|EHC|IBEX|TEST|||MFN^M01|24720|P|2.3|24720',
			'MFI|CM||UPD|',
			'MFE|MAD|||'.$name,
			'NTE|1||TPED1^TPED1',
			'NTE|2||TPED2^TPED2'
		);
	}

	if ( $msg_type eq 'code_update2' ) {
		@mfu = (
			'MSH|^~\&|OE|EHC|IBEX|TEST|||MFN^M01|24720|P|2.3|24720',
			'MFI|CM||UPD|',
			'MFE|MAD|||'.$name,
			'NTE|1||TPED3^TPED3',
			'NTE|2||TPED4^TPED4'
		);
	}

	return join("\x0D",@mfu);
}

sub change_map_rules {
	my $path = shift;
	
	my $map_rules = {};
	my $config    = _get_rules()->{'instance'};

	foreach my $rule ( @{$config->{'rule'}} ) {
		if ( $rule->{'type'} eq 'map' ) {
			push @{$map_rules->{$path}->{$rule->{'from'}->{'segment'}}}, $rule;
		}
	}

	return $map_rules;
}

sub _get_rules {
	my $config;
	my $xml = XML::Simple->new();
	eval{$config = $xml->XMLin(\*DATA, KeyAttr => [],KeepRoot => 1,ForceArray => ['rule']);};
	return $config;
}


__DATA__
<instance>
<rule type="map">
<from component="0" field="3" segment="MSH" subcomponent="" />
<to field="message.source" />
</rule>
<rule type="map">
<from component="0" field="4" segment="MSH" subcomponent="" />
<to field="message.facility" />
</rule>
<rule type="map">
<from component="1" field="9" segment="MSH" subcomponent="" />
<to field="message.type" />
</rule>
<rule type="map">
<from component="2" field="9" segment="MSH" subcomponent="" />
<to field="message.event" />
</rule>
<rule type="map">
<from component="0" field="12" segment="MSH" subcomponent="" />
<to field="message.versionid" />
</rule>
<rule type="map">
<from component="0" field="10" segment="MSH" subcomponent="" />
<to field="message.controlid" />
</rule>
<rule type="map">
<from component="0" field="1" segment="MFI" subcomponent="" />
<to field="version.identifier" />
</rule>
<rule type="map">
<from component="0" field="1" segment="MFE" subcomponent="" />
<to field="masterfile.event" />
</rule>
<rule type="map">
<from component="0" field="4" segment="MFE" subcomponent="" />
<to field="entry.primaryid" />
</rule>
<rule type="map">
<default val="" />
<from component="3" field="4" segment="MFE" subcomponent="" />
<to field="svc.code" />
</rule>
<rule type="map">
<default val="" />
<from component="1" field="4" segment="MFE" subcomponent="" />
<to field="svc.department" />
</rule>
<rule type="map">
<default val="" />
<from component="2" field="4" segment="MFE" subcomponent="" />
<to field="svc.department_name" />
</rule>
<rule type="map">
<from component="0" field="8" segment="CDM" subcomponent="" />
<to field="svc.chgcode" />
</rule>
<rule type="map">
<default val="" />
<from component="4" field="4" segment="MFE" subcomponent="" />
<to field="svc.name" />
</rule>
<rule type="map">
<from component="0" field="6" segment="MFE" subcomponent="" />
<to field="svc.cpt" />
</rule>
<rule type="map">
<from component="0" field="7" segment="CDM" subcomponent="" />
<to field="svc.status" />
</rule>
<rule type="map">
<from component="0" field="2" segment="MFE" subcomponent="" />
<to field="svc.amt" />
</rule>
<rule type="map">
<from component="0" field="3" segment="MFE" subcomponent="" />
<to field="svc.maxqty" />
</rule>
</instance>

