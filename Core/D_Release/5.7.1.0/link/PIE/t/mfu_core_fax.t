## Unit tests for MFU interfaces using mfu_core.pm module
##
## Current MFU types supported
## 	1. MFU 'Master file update ** FAX ** '
##		updates doctors information.
##
##	written by: brad harum
##
##
use strict;
use POESIM;
use TPED::DB; 
use Test::More 'no_plan';

use Data::Dumper;

my ($site,$instance,$type,$path,$msg) = (1,1,'inbound','mfu3','');

my $dbh    = TPED::DB->new();
my $kernel = POESIM->new($type,$path);
my $paths  = $kernel->{'paths'};
my $results;

use_ok('mfu_core');
my $mod = mfu_core->new($paths);
isa_ok($mod,'mfu_core');

my $msg  = _get_msg('fax_add');
my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
eval{$mod->process_message($heap);};
ok(! $@,"process message for MAD fax entry");

eval{$results = $dbh->exec_sql("select num from fax where hospid = '10000' and first = 'LORI' and last = 'MCCARTHY'");};
ok(! $@ && $results->[0]->{'num'},"process message for MAD fax entry verified");
my $num = $results->[0]->{'num'};

my $msg  = _get_msg('fax_upd');
my $heap = $kernel->create_heap($msg,$path,$site,$instance,$type);
eval{$mod->process_message($heap);};
ok(! $@,"process message for MUP fax update");
eval{$results = $dbh->exec_sql("select phone,fax,apager from fax where num = '$num'");};
ok(! $@ ,"process message for MUP fax update");
ok(! $results->[0]->{'phone'},"phone value updated by MUP");
ok(! $results->[0]->{'fax'},"fax value updated by MUP");
ok(! $results->[0]->{'apager'},"apager value updated by MUP");

eval{
	$dbh->exec_sql("delete from fax where num = '$num'");
	$results = $dbh->exec_sql("select * from fax where num = '$num'");
};
ok(! $@ && ! scalar(@{$results}),"Test entry removed from FAX table");

sub _get_msg {
	my $msg_type = shift;	

	my $msg = ''; 
	my @mfu = ();

	if ( $msg_type eq 'fax_add' ) {
		@mfu = (
			'MSH|^~\&|MIS|CVMC|IBEX|PULSECHECK|200610200705||MFN^M02|4380|P|2.3|4380',
			'MFI|SM||UPD|200610200705',
			'MFE|MAD|||MCCLO^McCarthy,Lori',
			'STF|MCCLO|10000|MCCARTHY^LORI^|ANE|||A|||802-371-4434^802-371-4100^802-479-3848^|12 Fisher Road^PO BOX 547^BARRE^VT^05641'
		);
	}

	if ( $msg_type eq 'fax_upd' ) {
		@mfu = (
			'MSH|^~\&|MIS|CVMC|IBEX|PULSECHECK|200610200705||MFN^M02|4380|P|2.3|4380',
			'MFI|SM||UPD|200610200705',
			'MFE|MUP|||MCCLO^McCarthy,Lori',
			'STF|MCCLO|10000|MCCARTHY^LORI^|ANE|||A|||0^0^0^|12 Fisher Road^PO BOX 547^BARRE^VT^05641'
		);
	}

	return join("\x0D",@mfu);
}





