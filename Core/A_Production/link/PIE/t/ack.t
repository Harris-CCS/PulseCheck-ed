## ACK.pm
## Used for customizing ACK HL7 message responses
## ACK responses are determined from n.xml config
##
## written by: brad harum
##
use strict; 
use POESIM;
use TPED::DB;
use Test::More 'no_plan';
use Data::Dumper;

my ($site,$instance,$type,$path) = (1,1,'inbound','adt');

my $dbh    = TPED::DB->new();
my $kernel = POESIM->new($type,$path);  
my $paths  = $kernel->{'paths'};

my $ibex = POESIM::PATIBEX();

if ($@) {
	ok(0,"FAILED to set test patient for ibex: $ibex");
	$kernel->cleanup();
	exit;
}

my $heap = $kernel->create_heap('',$path,$site,$instance,$type);

my $msg .= 'MSH|^~\&|ADT|1|Ibex|1|20100101010101||ADT^A04|1|D|2.3'."\x0D";
$msg .= 'EVN|A04|20100101010101'."\x0D";
$msg .= 'PID||PID1|MEDRECTPED99^^^^MR~corid1234||ADT0101^NUM0101^""||19580501|F||1|0101 OVERLOOK RD^^WEST ORANGE^NJ^07052||123-444-0101||E|||ACCTTPED99^^^B|111220101'."\x0D";
$heap->{'message'}->{'raw'} = $msg;

my $module = 'ack';

use_ok($module);
my $obj = $module->new();
isa_ok($obj,$module);

can_ok($obj,'process_message');
my $ackmsg = $obj->process_message($heap,'inbound_adt_1');
my ($msh,$msa) = split/\x0d/,$ackmsg;
ok($msh =~ /^msh/i,"process_message() MSH retrieved from split message delimited by \\x0d");
ok($msa =~ /^msa/i,"process_message() MSA retrieved from split message delimited by \\x0d");
ok($msh =~ /^MSH/i,"process_message() MSH segment");
ok($msa =~ /MSA\|/i,"process_message() MSA segment");
ok($msh =~ /^MSH/i && $ackmsg =~ /picis_default/i,"process_message() MSH segment field 3 default map value");
ok($msh =~ /^MSH/i && $ackmsg =~ /picis_facility/i,"process_message() MSH segment field 4 default map value");
ok($msa =~ /MSA/i && $ackmsg =~ /test_ack_code/i,"process_message() MSA segment field 1 default map value");
ok($msa =~ /MSA/i && $ackmsg =~ /test_control_id/i,"process_message() MSA segment field 2 default map value");

can_ok($obj,'_map_message');
$ackmsg = $obj->_map_message($heap,$heap->{'ack rules'});
ok($ackmsg =~ /^MSH/i,"_map_message() MSH segment");
ok($ackmsg =~ /MSA\|/i,"_map_message() MSA segment");

can_ok($obj,'_build_field');
for my $index ( 0 .. 10 ) {
	$obj->_build_field('TEST',"TESTDATA".$index,$index);
	ok($obj->{'TEST'}->[$index] eq "TESTDATA".$index,"_build_field() index $index");
}

