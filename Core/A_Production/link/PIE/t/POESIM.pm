## Used only with testing
## this will simulate most of PIE
## POE process so that a core module 
## can be tested fully
##
## PIE POE process simulator
##
package POESIM;


#$SIG{INT}   = sub { exit; };
#$SIG{TERM}  = sub { exit; };
#$SIG{BREAK} = sub { exit; };
#END { cleanup(); }

## IBEX test value
##
my $ibexnumber = POESIM::timestamp();
sub PATIBEX { $ibexnumber };

## kernel array passed in
##
my @POEARGS;

## Current Heap
##
my $CURRHEAP = {};
my $XML_CONFIG;
my $STDERR_VIEW;

BEGIN {
	use Win32::TieRegistry( Delimiter=>"/", ArrayValues=>0 );
	my ($root,$ibexroot,$modroot,$pieroot);
	my $regkey = $Registry->{"LMachine/System/CurrentControlSet/Services"};

	for my $key (keys %$regkey) {
		if ($key =~ /ibex pie/i) {
			$regkey->{$key}->{Parameters}->{AppParameters} =~ /(^.*)?(\\|\/)link/i;
			$root = $1;
			
			$ibexroot = $root."\\root";
			$modroot  = $root."\\link\\pie\\modules";
			$pieroot  = $root."\\link\\pie";	
			$testroot  = $root."\\root\\t";							
			last;
		}
	}
				
	unless ( -d "$ibexroot" || -d "$modroot" || -d "$pieroot" || -d "$testroot") {
		die __PACKAGE__." - Unable to add to \@INC directory path missing for:\nIbex: $ibexroot\nModules:$modroot\nPIE:$pieroot\nTest: $testroot\r\n";
	}

	$ENV{'IBEX_ROOT'} = $root;

	push @INC,$root,$ibexroot,$modroot,$pieroot,$testroot;
}

use Cwd;
use strict;
use Parser;
use Logger;
use TPED::DB;
use File::Path;
use Test::More;
use XML::Simple;
use Data::Dumper;

## Need to pass in type and path
## type - (inbound | outbound)
## path - (adt | mfu | ecd ... );
##
sub new {
	my $class  = shift;
	my $type   = shift;
	my $path   = shift;
	my $stderr = shift;
	my $self  = {};
	bless($self,$class);

	$self->_init($type,$path,$stderr);
}

sub _init {
	my $self   = shift;
	my $type   = shift;
	my $path   = shift;
	my $stderr = shift;

	$self->_set_paths();
	$self->set_stderr_view() if $stderr;
	$self->_set_stderr($path);
	$self->_set_alias($type,$path);

	$self->{'dbh'} = TPED::DB->new();

	return $self;
}

sub _set_alias {
	$_[0]->{'parent_alias'} = $_[1].'_'.$_[2].'_1'; 
}

## POE Functions
##
sub ID {'50000'};
sub call {};
sub post {};
sub yield {};
sub delay {};
sub code {500}; ## http test response code
sub content {'http content'}; ## http test response content
sub get_heap { $CURRHEAP };
sub delay_set {};
sub alarm_set {};
sub alarm_remove {};
sub alias_set {};
sub alias_remove {};
sub alias_resolve { $_[0] };
sub alias_list {return $_[0]->{'parent_alias'};};

## Package vars/hashes
##
my $ADDINFO = '';
my $UPDINFO = '';

## Logger functions
##
sub add_hl7    {'25000'};
sub add_info   {$ADDINFO = $_[3];}
sub update_hl7 {$UPDINFO = $_[3];}

sub get_add_info   {return $ADDINFO;};
sub get_update_hl7 {return $UPDINFO;};

sub check_xml {
	my $self = shift;
	my $xml  = shift;

	my $parser  = new XML::Simple(
		'KeyAttr'	=> '',
		'KeepRoot'      => 1,
		'ForceArray'    => 1,
		'SuppressEmpty' => 1
	);

	eval {
		my $config = $parser->XMLin($xml);
	};

	return ( $@ ? 0 : 1 ); 
}

sub load_config {
	my $self = shift;
	my $file = shift;
	my $path = shift;
	my $type = shift || 'inbound';

	my $config;

	my $xml_parser  = new XML::Simple(
		'KeyAttr'	=> '',
		'KeepRoot'      => 1,
		'ForceArray'    => ['rule','destination'],
		'SuppressEmpty' => 1
	);

	eval {
		$config = $xml_parser->XMLin($file)->{'instance'};
	};

	if ($@) {
		die "Config file $file failed to load $@";
	}

	## Global interface directory path formatting
	##
	if (exists $config->{global}->{paths}->{$type}->{rootqueue}) {
		my $pathname = $config->{global}->{paths}->{$type}->{rootqueue}->{name};
		$config->{global}->{paths}->{$type}->{rootqueue}->{name} = $self->check_path($pathname);
	}

	if (exists $config->{global}->{paths}->{$type}->{sourcequeue}) {
		my $pathname = $config->{global}->{paths}->{$type}->{sourcequeue}->{name};
		$config->{global}->{paths}->{$type}->{sourcequeue}->{name} = $self->check_path($pathname);
	}

	if (exists $config->{global}->{paths}->{$type}->{'pchiequeueroot'}) {
		my $pathname = $config->{global}->{paths}->{$type}->{'pchiequeueroot'}->{name};
		$config->{global}->{paths}->{$type}->{'pchiequeueroot'}->{'name'} = $self->check_path($pathname);
	}

	if (exists $config->{paths}->{$path}->{module}->{options}->{mapdrive}) {
		my $pathname = $config->{paths}->{$path}->{module}->{options}->{mapdrive}->{val};
		$config->{paths}->{$path}->{module}->{options}->{mapdrive}->{val} = $self->check_path($pathname);
	}


	$self->{'config'} = $config;
}

sub load_rules {
	my $self = shift;
	my $path = shift;
	my $heap = shift;
	my $type = shift;

	if ($type =~ /inbound/i) {
		my $inbound_ack_rules       = {};
		my $inbound_map_rules       = {};
		my $inbound_relay_rules     = {};
		my $inbound_segalias_rules  = {};
		my $inbound_validate_rules  = {};
		my $inbound_transform_rules = {};

		foreach my $rule (@{$self->{'config'}->{paths}->{$path}->{'rule'}}) {
			if($rule->{'type'} eq 'ack') {
				push @{$inbound_ack_rules->{$path}->{$rule->{'from'}->{'segment'}}}, $rule;
			}
			if($rule->{'type'} eq 'map') {
				push @{$inbound_map_rules->{$path}->{$rule->{'from'}->{'segment'}}}, $rule;
			}
			if($rule->{'type'} eq 'relay') {
				push @{$inbound_relay_rules->{$path}->{$rule->{'from'}->{'segment'}}}, $rule;
			}
			if($rule->{'type'} eq 'segalias') {
				push @{$inbound_segalias_rules->{$path}->{$rule->{'from'}->{'segment'}}}, $rule;
			}
			if($rule->{'type'} eq 'validate'){
				push @{$inbound_validate_rules->{$path}->{$rule->{'field'}->{'name'}}}, $rule;
			}
			if($rule->{'type'} eq 'transform'){
				push @{$inbound_transform_rules->{$path}->{$rule->{'field'}->{'name'}}}, $rule;
			}
		}

		$heap->{'ack rules'}       = $inbound_ack_rules;
		$heap->{'map rules'}       = $inbound_map_rules;
		$heap->{'alias rules'}     = $inbound_segalias_rules;
		$heap->{'relay rules'}     = $inbound_relay_rules;
		$heap->{'validate rules'}  = $inbound_validate_rules;
		$heap->{'transform rules'} = $inbound_transform_rules;
	} else {
		## Assign rule references
		##
		my $outbound_map_rules       = {} ;
		my $outbound_xpath_rules     = {};
		my $outbound_schema_rules    = {};
		my $outbound_noderep_rules   = {};
		my $outbound_validate_rules  = {};
		my $outbound_transform_rules = {};

		foreach my $rule (@{$self->{'config'}->{'outbound'}->{paths}->{$path}->{'rule'}}) {
			if($rule->{'type'} eq 'map') {
				push @{$outbound_map_rules->{$path}->{$rule->{'from'}->{'segment'}}}, $rule;
			}

			if($rule->{'type'} eq 'xpath'){
				push @{$outbound_xpath_rules->{$path}->{$rule->{'type'}}}, $rule;
			}

			if($rule->{'type'} eq 'schema'){
				push @{$outbound_schema_rules->{$path}->{$rule->{'type'}}}, $rule;
			}

			if($rule->{'type'} eq 'noderep'){
				push @{$outbound_noderep_rules->{$path}->{$rule->{'type'}}}, $rule;
			}

			if($rule->{'type'} eq 'transform'){
				push @{$outbound_transform_rules->{$path}->{$rule->{'field'}->{'name'}}}, $rule;
			}
	
			if($rule->{'type'} eq 'validate'){
				push @{$outbound_validate_rules->{$path}->{$rule->{'field'}->{'name'}}}, $rule;
			}
		}

		$heap->{'map rules'}       = $outbound_map_rules;
		$heap->{'xpath rules'}     = $outbound_xpath_rules;
		$heap->{'schema rules'}    = $outbound_schema_rules;
		$heap->{'noderep rules'}   = $outbound_noderep_rules;
		$heap->{'validate rules'}  = $outbound_validate_rules;
		$heap->{'transform rules'} = $outbound_transform_rules;
	  }
}

sub _set_paths {
	my $self = shift;
	my ($root,$ibexroot,$modroot,$pieroot);
	my $root = $ENV{'IBEX_ROOT'}."\\" || "e:\\ibex\\root\\";
	my $ibexroot = $root."\\root\\";
	my $modroot  = $root."\\link\\pie\\modules\\";
	my $pieroot  = $root."\\link\\pie\\";			

	my %paths = (
		'root'      => $root,
		'local_root' => $root,
		'ibexroot'  => $ibexroot,
		'pieroot'   => $pieroot,
		'link'      => "${root}link${IBEX::DIR}",
		'hl7'       => "${root}link${IBEX::DIR}pie${IBEX::DIR}logs${IBEX::DIR}hl7${IBEX::DIR}",
		'logs'      => "${root}link${IBEX::DIR}pie${IBEX::DIR}logs${IBEX::DIR}",
		'config'    => "${root}link${IBEX::DIR}pie${IBEX::DIR}config${IBEX::DIR}",
		'output'    => "${root}link${IBEX::DIR}pie${IBEX::DIR}output${IBEX::DIR}",
		'modules'   => "${root}link${IBEX::DIR}pie${IBEX::DIR}modules${IBEX::DIR}",
		'cmdqueue'  => "${root}link${IBEX::DIR}pie${IBEX::DIR}cmdqueue${IBEX::DIR}",
		'outbound'  => "${root}link${IBEX::DIR}pie${IBEX::DIR}modules${IBEX::DIR}Outbound${IBEX::DIR}",
		'validate'  => "${root}link${IBEX::DIR}pie${IBEX::DIR}validate${IBEX::DIR}",
		'atnacache' => "${root}link${IBEX::DIR}atnacache",
		'transform' => "${root}link${IBEX::DIR}pie${IBEX::DIR}transform${IBEX::DIR}",
		'tempfiles' => "${root}link${IBEX::DIR}pie${IBEX::DIR}link${IBEX::DIR}tempfiles${IBEX::DIR}",
		'hiequeue'  => "${root}link${IBEX::DIR}pie${IBEX::DIR}link${IBEX::DIR}hiequeue${IBEX::DIR}"
	);

	$self->{'paths'} = \%paths;

	return;
}

sub create_heap {
	my $kernel   = shift;
	my $rawmsg   = shift;
	my $path     = shift;

	my $site     = shift || "1";
	my $instance = shift || "1";
	my $type     = shift || 'inbound';
	my $maprules = shift;

	my $dir = getcwd();
	$dir =~ s/\//\\/g;

	my $heap         = {};
	my $parser       = Parser->new();
	my $pieroot      = $kernel->{'paths'}->{'pieroot'};
	my $test_path    = ( -e "$dir\\$instance".'T.xml' ?  "$dir\\" : "$pieroot\\t\\" ).$instance.'T.xml';
	$test_path       = ( -e $XML_CONFIG ? $XML_CONFIG : $test_path);
	my $config       = $kernel->load_config($test_path,$path,$type);
	my $local_config = ( $type =~ /outbound/i ? $config->{'outbound'} : $config );

	$kernel->load_rules($path,$heap,$type);

	if (exists $kernel->{'dbh'}) {
		$heap->{'dbh'}   = $kernel->{'dbh'};
	} else {
		$kernel->{'dbh'} = $heap->{'dbh'} = TPED::DB->new();
	  }

	$heap->{'code'}          = $config->{paths}->{$path}->{code};
	$heap->{'path'}          = $path;
	$heap->{'paths'}         = $kernel->{'paths'};
	$heap->{'logger'}        = $kernel;
	$heap->{'config'}        = $local_config;
	$heap->{'options'}       = $local_config->{'paths'}->{$path}->{'module'}->{'options'};
	$heap->{'globalpath'}    = $config->{global};
	$heap->{'session_id'}    = $instance;
	$heap->{'message id'}    = 0;
	$heap->{'instance_id'}   = $instance;
	$heap->{'session_type'}  = $path;
	$heap->{'config_global'} = $config->{global}->{paths}->{$type};

	## Keep trace off
	##
	$heap->{'msgtrace'} = {};
	$heap->{'msgtrace'}->{'trace_on'} = 0;

	if ($type =~ /inbound/i && $rawmsg =~ /^msh/i) {
		if ( ref $maprules eq 'HASH' ) {
			## change the map rules
			##
			$heap->{'map rules'} = $maprules;
		} 
		my $tmppath = $heap->{path};
		 
		## Parse raw data and map it
		##

		my $alias = $kernel->{'parent_alias'}.'_child';
		$heap->{'message'}->{'raw'} = $rawmsg;
		$parser->parse_message($heap,$alias);
		$heap->{path} = $tmppath unless($heap->{'path'} =~ /\S/);		 
		$parser->map_message($heap,$alias);
	}
	
	$heap->{'msh_site'} = $site;
	
	$CURRHEAP = $heap;

	return $heap;
}

sub check_path {
	my $self = shift;
	my $path = shift;
	my $root = $self->{'paths'}->{'root'};

	## substitute $$root$$
	##
	if ($path =~ /^\$+root/i) {
		$path =~ s/^\$+root\$+/$root/i;
	}

	return $self->format_path($path);
}

sub format_path {
	my $path = $_[1];

	$path =~ s/\/+/\\/g;
	$path =~ s/\\+/\\/g;
	$path =~ s/\\/\\\\/g;

	if ($path =~ /^\\+/) { # unc
		$path =~ s/^\\+//;
		$path = '\\\\'.$path;
	}

	return $path; 
}

sub _set_stderr {
	my $self = shift;
	my $type = shift;
	my ($ss,$mn,$hh,$dd,$mm,$yy,undef,undef,undef) = localtime();
	my $now = sprintf("%04d%02d%02d%02d%02d%02d",$yy+1900,$mm+1,$dd,$hh,$mn,$ss);

	my $stderrtxt = $self->{'paths'}->{'ibexroot'}."interface_stderr_log.txt";
	open( STDERR, "> $stderrtxt" ) unless ($STDERR_VIEW); 
	print STDERR "[$now] Interface ".uc($type)." test stderr log opened pid $$\r\n";
}


## Creates raw HL7 messages
##
## 4 params
##
## 1. heap hash ref
## 2. type i.e. a04, a08 ...
## 3. path i.e. adt, mfu, ...
## 4. event type EVN segment field 1 i.e. A60 ...
##
sub get_raw_msg {
	my $self = shift;
	my $heap = shift;
	my $type = uc(shift);
	my $path = shift;
	my $evn  = uc(shift) || $type;

	my $msg;
	my $test_file = "$heap->{'root'}\\link\\pie\\t\\$path".'_'.$type.'_cpy.log';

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

	if ( $path =~ /adt/i && $type =~ /a04/i ) {
		$msg .= 'MSH|^~\&|ADT|1|Ibex|1|20100101010101||ADT^A04|1|D|2.3'."\x0D";
		$msg .= 'EVN|A04|20100101010101'."\x0D";
		$msg .= 'PID||PID1|MRN0101^^^^MR~corid1234||ADT0101^NUM0101^""||19580501|F||1|0101 OVERLOOK RD^^WEST ORANGE^NJ^07052||123-444-0101||E|||AN0101^^^B|111220101'."\x0D";
		return $msg;
	}

	my ($sql,$results);

	if ($type =~ /a23/i) {
		$sql = "select top 1 * from adt where medrec = 'MRN0101'";
	} else {
		$sql = "select top 1 * from pat where acctnum <> '' AND medrec <> '' AND ibex <> '' AND site = '1'";
	  }

	eval {$results = $heap->{dbh}->exec_sql("$sql");};

	if ($@) {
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

## 
sub get_raw_segment {
		return 'PID|||Just test data||||1|F||1|0101 OVERLOOK RD^^WEST ORANGE^NJ^07052||||||||';
}

sub set_logger_handle {
	my $self = shift;
	my $heap = shift;
	$heap->{'tpeddb'} = TPED::DB->new();

	## If heap defined use heap dbh
	## otherwise use global dbh
	##	
	$heap->{'logger'} = Logger->new({'instance_id'	    => 1,
			  	     'instance_description' => 'Interface Test Program',
			  	     'dbh' 		    => $heap->{'tpeddb'}
	});

	$heap->{'logger'}->{'msgtrace'}->{'trace_on'} = 0;
	$heap->{'logger'}->{'instance_id'} = 1;

	return;
}

## sets address entry mainly
## used with ADT testing
##
sub set_address {
	my $self = shift;
	my $dbh  = $self->{'dbh'};

	my $data = {
		'w_phone' => "'773-123-4576'",
		'medrec'   => "'MEDRECTPED99'",
		'datechg' => "''",
		'state' => "'IL'",
		'addr2' => "'Suite 1100'",
		'city' => "'Rosemont'",
		'zip' => "'60000'",
		'site' => "'1'",
		'h_phone' => "'000-000-0000'",
		'addr1' => "'123 nowhere street'",
		'county' => "'cook'"
	};

	return $self->_insert_check('adr', $data);
}

## Creates test patient
## returns
## 0 - failure 
## 1 - success
##
sub set_pat {
	my $self = shift;
	my $dbh  = $self->{'dbh'};

	unless ( ref $dbh eq 'TPED::DB' ) {
		diag(__PACKAGE__."::set_pat() failed to set ibex db handle");
		return 0;
	}

	unless ( ! $dbh->exec_sql("select ibex from pat where ibex = '".PATIBEX."'")->[0]->{'ibex'} ) {
		diag(__PACKAGE__."::set_pat() Ibex:".PATIBEX."exists in pat table");
		return 0;
	}

	my $pats = {
		'table'   => 'pat',
		'values' => {
			'ibex'     => PATIBEX,
			'site'     => '1',
			'lname'    => "'TPEDTEStLast'",
			'fname'    => "'TPEDTEStFirst'",
			'gender'   => "'M'",
			'dob'      => '19900505',
			'age'      => '20',
			'ageunits' => "'Y'",
			'acctnum'  => "'ACCTTPED99'",
			'medrec'   => "'MEDRECTPED99'",
			'person'   => "'PERSONTPED99'"
		},
	};

	## Select data from an existing patient to 
	## populate remaining fields for insert
	##
	my $data = {};
	my @cols = keys(%{$dbh->exec_sql("SELECT TOP 1 * FROM $pats->{'table'}")->[0]});

	foreach ( @cols ) {
		if ($_ eq 'pat_id') {
			$pats->{'values'}->{$_} = '';
			next;
		}
		$data->{$_} = ($pats->{'values'}->{$_} || '0');
	}

	return 0 unless ( $self->_insert_check($pats->{'table'}, $data) );

	## Creat patient chart file
	##
	my $FIRST   = 'TPEDTEStFirst';
	my $LAST    = 'TPEDTEStLast';
	my $MEDREC  = 'MEDRECTPED99';
	my $ACCTNUM = 'ACCTTPED99';

	my $DRS;
	eval{$DRS = $dbh->exec_sql("select TOP 1 num from drs where num > 1 and site = '1'")->[0]->{'num'};};
	if ( $@ || $DRS !~ /\S/ ) {
		diag(__PACKAGE__."::set_pat() failed to extract num value from drs table for patient chart");
		return 0;
	}

	## Create a basic chart file for patient
	##
	my $chart  = PATIBEX.":$DRS:|1|TRIAGE|ADMISSION|^sTRANSPORT:^TRIAGEHEADER5=Walked&^sDEPT:^TRIAGEHEADER10=Emergency&^sBED:^TRIAGEHEADER11=FT 13\n";
	   $chart .= PATIBEX.":$DRS:|1|TRIAGE|PATIENT|^sNAME:=$LAST, $FIRST&^sTIME OF GREET:=&^sTIME OF CALL IN:=&^sLANGUAGE:=English&^sMEDICAL RECORD NUMBER:=$MEDREC&^sACCOUNT NUMBER:=$ACCTNUM\n";
	   $chart .= PATIBEX.":$DRS:::I|1|TRIAGE|PATIENT|^sIBEX NUMBER:=".PATIBEX."\n";
	   $chart .= PATIBEX.":$DRS|10|FLOWSHEET|VITAL SIGNS|BP^PULSE^RESP^TEMP^PAIN^O2 SAT^TIME\n";

	## Chart path
	##
	my $year  = substr(PATIBEX,0,4);
	my $month = substr(PATIBEX,4,2);
	my $path = $self->_check_path($self->{paths}->{root}."inc\\1\\nct\\$year");
	$path = $self->_check_path($self->{paths}->{root}."inc\\1\\nct\\$year\\$month");

	if ( -d "$path" ) {
		open(FO,">$path\\".PATIBEX.'.txt');
		print FO $chart;
		close FO;
	} else {
		return 0;
	  }

	return 1;
}

## Create test patient 
##   - Insert test data and check to make sure the insert worked
## 
sub _insert_check {
	my $self  = shift;
	my $table = shift;
	my $data  = shift;

	my $dbh  = $self->{'dbh'};

	unless ( ref $dbh eq 'TPED::DB' ) {
		diag(__PACKAGE__."::_insert_check() failed to set ibex db handle");
		return 0;
	}

	my $sql = "INSERT INTO $table (" . join(',', keys(%{$data})) . ") VALUES (" . join(",", values(%{$data})) . ")";
	eval {$dbh->exec_sql($sql);};

	unless (! $@ ) {
		diag(__PACKAGE__."::_insert_check() failed $table insert $@");
		return 0;
	}
	
	my $res;
	#eval{$res = $dbh->exec_sql("SELECT * FROM $table WHERE ibex = '".PATIBEX."'");};
	#unless (! $@ ) {
	#	diag(__PACKAGE__ ."::_insert_check() failed table $table insert check $@");
	#	return 0;
	#}

	return 1;
}

sub _check_path {
	my $self = shift;
	my $path = shift;

	eval {
		unless( -d "$path" ) {
			mkpath("$path");
		}
	};

	return $path;
}

sub cleanup {
	my $self = shift;
	my $dbh = $self->{'dbh'} || TPED::DB->new();

	eval{
		$dbh->exec_sql("DELETE FROM pat WHERE ibex = '".PATIBEX."'");
		$dbh->exec_sql("DELETE FROM pat WHERE fname = 'TPEDTEStFirst' AND lname = 'TPEDTEStLast'");
		$dbh->exec_sql("DELETE FROM adr WHERE medrec = 'MEDRECTPED99'");
		$dbh->exec_sql("DELETE FROM adt WHERE medrec = 'MEDRECTPED99'");
		$dbh->exec_sql("DELETE FROM alg WHERE ibex = '".PATIBEX."'");
	};

	unless (! $@ ) {
		diag(__PACKAGE__."::cleanup() failed to delete PATIBEX $@");
	}

	eval {
		my $acctnum = 'ACCTTPED99';
		## Delete Chart file 
		##
		my $year  = substr(PATIBEX,0,4);
		my $month = substr(PATIBEX,4,2);
		my $path = $self->_check_path($self->{paths}->{root}."inc\\1\\nct\\$year");
		$path = $self->_check_path($self->{paths}->{root}."inc\\1\\nct\\$year\\$month");

		if ( -d "$path" ) {
			unlink("$path\\".PATIBEX.'.txt');
		}

		## Delete results file
		##
		if (-e "$self->{'paths'}->{'root'}\\link\\ord\\1".$acctnum .'.txt') {
			unlink("$self->{'paths'}->{'root'}\\link\\ord\\1".$acctnum.'.txt');
		} elsif (-e "$self->{'paths'}->{'root'}\\link\\ord\\1-".$acctnum .'.txt') {
			unlink("$self->{'paths'}->{'root'}\\link\\ord\\1-".$acctnum.'.txt' );
		}
	};

	unless (! $@ ) {
		diag(__PACKAGE__."::cleanup() failed to delete test files $@");
	}

	## cleanup HL7 directory
	##
	opendir(DIR,$self->{'paths'}->{'hl7'});
	for my $file (grep{!/^\./i}readdir(DIR)) {
		unlink("$self->{'paths'}->{'hl7'}\\$file");
	}
	closedir DIR;
}

sub timestamp {
	my $self = shift;
	my ($ss,$mn,$hh,$dd,$mm,$yy,undef,undef,undef) = localtime(time() + 10);
	return sprintf("%04d%02d%02d%02d%02d%02d",$yy+1900,$mm+1,$dd,$hh,$mn,$ss);
}

## returns an array with kernel,heap and session
## in the correct index locations
##
sub get_poe_args {
	my $self = shift;

	$POEARGS[1] = $POEARGS[2] = $self;
	$POEARGS[3] = $self->get_heap();

	for (4..9) {
		$POEARGS[$_] = '';
	}

	## Adds ARGn values to array
	## i.e. ARG[0], ARG[1] ...
	##
	my $ctr = 10;

	for ( @_ ) {
		$POEARGS[$ctr] = $_;
		$ctr++;
	}

	return @POEARGS;
}

## Set the n.xml config to be used
## this will over ride the dynamic 
## build of the n.xml used in create_heap() method
##
sub set_xml_config {
	$XML_CONFIG = $_[0] if -e "$_[0]";
}

sub set_stderr_view {
	$STDERR_VIEW = 1;
}

1;
