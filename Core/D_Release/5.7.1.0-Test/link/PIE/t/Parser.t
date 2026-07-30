# verify access to the program and all modules for Parser.pm
#
# Unit testing
#
#
use strict;
use POESIM; 
use Data::Dumper;
use Test::More qw(no_plan);

my ($site,$instance,$type,$path) = (1,1,'inbound','adt');

my @args     = ();
my $kernel   = POESIM->new($type,$path); 
my $session  = $kernel; 
my $paths    = $kernel->{'paths'};
my $pieroot  = $paths->{'pieroot'};
my $ibexroot = $paths->{'ibexroot'};
my $heap     = $kernel->create_heap('',$path,$site,$instance,$type);

$heap->{'logger'} = $kernel;

my $msg = _get_raw_msg('a04',$path);

my $config = $kernel->{'config'};

$heap->{message}->{raw} = $msg;
$heap->{options}->{iamalias}->{val} = 'AL1';

$args[0]  = $heap;
$args[1] = 'inbound_adt_child';

use_ok('Parser');
                     
my $mod = Parser->new();
isa_ok($mod,'Parser');
can_ok($mod, 'new');
can_ok($mod, 'parse_message');  
can_ok($mod, 'check_alias');
can_ok($mod, 'parse_segment');
can_ok($mod, 'map_message');
can_ok($mod, 'map_custom');

eval{$mod->parse_message(@args);};
ok(! $@,"Parse ADT message parse_message()");

my $delims = {
	field        => '|',
	escape       => "\\",
	component    => '^',
	repetition   => '~',
	subcomponent => '&'
};

for my $delim (keys %{$delims}) {
	ok("$heap->{'message'}->{'delimiters'}->{$delim}" eq "$delims->{$delim}","Delimiter parsed $delim");
}

my $segs = {
	'PID' => 'PID',
	'MSH' => 'MSH',
	'EVN' => 'EVN'
};

for my $segment ( keys %{$heap->{'message'}->{'parsed'}} ) {
	ok( exists $segs->{$segment},"Segment $segment parsed check 1");
}

for my $segment ( keys %{$heap->{'message'}->{'parsed'}} ) {
	for my $lev1 ( @{$heap->{'message'}->{'parsed'}->{$segment}} ) {
		ok(exists $segs->{$lev1->[0][0]},"Segment $segment parsed check 2");
	}
}

my $ret_alias;
eval{$ret_alias = $mod->check_alias('AL1','OBR','iamalias',$heap->{options});};
ok(! $@,"Check alias call");
ok($ret_alias eq 'AL1',"check_alias() returned correct value $ret_alias");
ok($mod->parse_segment(_get_msh_segment(),$heap->{'message'}->{'delimiters'})->[0][0] eq 'MSH',"parse_segment() parsed MSH segment");

$args[1]  = $session;
$args[2]  = $kernel;
$args[3]  = $heap;

eval{$mod->map_message(@args);};
ok(! $@,"map_message() called");
ok($heap->{message}->{mapped}->{patient}->{medrec} eq 'MRN0101',"medrec mapped");
ok($heap->{message}->{mapped}->{patient}->{acctnum} eq 'AN0101',"patient acctnum mapped");
ok($heap->{message}->{mapped}->{event}->{type} eq 'A04',"event type mapped");
ok($heap->{message}->{mapped}->{message}->{source} eq 'ADT',"message source mapped");

my $parse_seg = $mod->parse_segment(_get_msh_segment(),$heap->{'message'}->{'delimiters'});
my $cust_map  = $mod->map_custom($heap,'MSH',$parse_seg);
ok($cust_map->{message}->{event}  eq 'A04',"custom map event type mapped");
ok($cust_map->{message}->{source} eq 'ADT',"custom map message source mapped");

my ($site,$instance,$type,$path) = (1,1,'inbound','results');
my $heap = $kernel->create_heap('',$path,$site,$instance,$type);

my $msg = _get_raw_msg('r01',$path);

$heap->{message}->{raw} = $msg;
$heap->{'path'} = 'results';
$args[0] = $heap;

eval{$mod->parse_message(@args);};
ok(! $@,"Parse ORU message parse_message()");

ok(scalar(keys %{$heap->{'configresults'}}),"configresults hash created");
	
sub _get_msh_segment {
	return 'MSH|^~\&|ADT|1|Ibex|1|20100101010101||ADT^A04|1|D|2.3';
}

sub _get_raw_msg {
	my $type = uc(shift);
	my $path = shift;

	my $msg;

	if ( $path =~ /adt/i && $type =~ /a04/i ) {
		$msg .= 'MSH|^~\&|ADT|1|Ibex|1|20100101010101||ADT^A04|1|D|2.3'."\x0D";
		$msg .= 'EVN|A04|20100101010101'."\x0D";
		$msg .= 'PID||PID1|MRN0101^^^^MR~corid1234||ADT0101^NUM0101^""||19580501|F||1|0101 OVERLOOK RD^^WEST ORANGE^NJ^07052||123-444-0101||E|||AN0101^^^B|111220101'."\x0D";
	}

	if ( $path =~ /results/i && $type =~ /r01/i) {
		$msg  = 'MSH|^~\&|BBK|MLP|||201006241559||ORU^R01|801.1|D|2.3'."\x0D";
		$msg .= 'PID|1|PID1|MRN0101^^^^MR~corid1234||ADT0101^NUM0101^""||19580501|F||1|0101 OVERLOOK RD^^WEST ORANGE^NJ^07052||123-444-0101||E|||AN0101^^^B|111220101'."\x0D";
		$msg .= 'PV1|0001|||||||||||||||||ER'."\x0D";
		$msg .= 'OBR|1||IBEX001106639|TYSC^TYPE AND SCREEN^B|R||201006241106|||||||201006241106||RUCNA^RUCH^NATHANAEL^G^^^MD||||0624:BB00001S||201006241106|||F'."\x0D";
		$msg .= 'OBX|2|TX|||BLOOD TYPE: O POS|O POS||D'."\x0D";
		$msg .= 'OBX|3|TX|||ANTIBODY SCREEN: NEGATIVE|NEGATIVE||D'."\x0D";
		$msg .= 'OBR|4||IBEX001106639|TYSC^TYPE AND SCREEN^B|R||201006241106|||||||201006241106||RUCNA^RUCH^NATHANAEL^G^^^MD||||0624:BB00001S||201006241106|||F'."\x0D";
		$msg .= 'OBX|5|TX|||BLOOD TYPE: O POS|O POS||D'."\x0D";
		$msg .= 'OBX|6|TX|||ANTIBODY SCREEN: NEGATIVE|NEGATIVE||D'."\x0D";
	}

	return $msg;
}

exit;