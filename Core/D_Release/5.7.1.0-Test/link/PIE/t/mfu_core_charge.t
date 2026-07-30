## process tests for MFU interfaces using mfu_core.pm module
##
## Current MFU types supported
## 	1. MFU 'Master file update ** Service charge**'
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

my ($site,$instance,$type,$path,$msg) = (1,1,'inbound','mfu2','');

my $dbh    = TPED::DB->new();
my $kernel = POESIM->new($type,$path);
my $paths  = $kernel->{'paths'};
my $results;

my $module = 'mfu_core';

use_ok($module);
my $mod = $module->new($paths);
isa_ok($mod,$module);

_reset_tables();

my $maps = change_map_rules($path);

for my $num (qw(0 2 3 4)) {
	my $msg  = _get_msg('cpt_code_add',$num);
	my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type,$maps);
	eval{$mod->process_message($heap);};
	ok(! $@,"process message for MAD added TPED TEST$num service");
	my $name = 'TPED TEST'.$num;
	eval{$results = $dbh->exec_sql("select cpt,amt from svc where name = '$name'");};
	my $cpt = '0010'.$num;
	my $amt = '100'.$num.'.00';
	ok($results->[0]->{'cpt'} == $cpt,"CPT Code $cpt updated");
	ok($results->[0]->{'amt'} == $amt,"Price updated");

	_reset_tables();

	$msg  = _get_msg('cpt_code_add',$num);
	$heap = $kernel->create_heap($msg,$path,$site,$instance,$type,$maps);
	$heap->{'options'}->{'depts-S'}->{'val'} = '';
	eval{$mod->process_message($heap);};
	ok(! $@,"process message for MAD no dept defined");
	eval{$results = $dbh->exec_sql("select code from svc where name like 'TPED%'");};
	ok($results->[0]->{'code'} !~ /\S/,"service name TPEDSVC NOT Added");

	_reset_tables();
}

_reset_tables();

sub _get_msg {
	my $msg_type = shift;	
	my $num      = shift;	

	my $msg = ''; 
	my @mfu = ();

	my $amt = (1000 + $num);

	if ( $msg_type eq 'cpt_code_add' ) {
		@mfu = (
			'MSH|^~\&|BAR|CMH|PICIS|PULSECHECK|200903261939|MFN^M01|20090326.CHARGE.3|T|2.3|20090326.CHARGE.3|||ER|NE',
			'MFI|SM||UPD|',
			"MFE|MAD|$amt||TPEDDEPT^TPED DEPT NAME^TPEDSVC^TPED TEST".$num."||0010".$num."|A|"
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

sub _reset_tables {
	eval{
		$dbh->exec_sql("delete from svc where name like 'TPED%'");
		$dbh->exec_sql("delete from idx where name like 'TPED%'");
		$dbh->exec_sql("delete from cde where name like 'TPED%'");
		$dbh->exec_sql("delete from query_defaults where svccode like 'TPED%'");
	};
	ok(! $@,"MFU test service, departments and queries removed");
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

