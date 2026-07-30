package Parser;

use strict;
use corelib;
use Time::HiRes qw(gettimeofday);

sub new {
	my $class = shift;
	my $self = {};
	bless($self, $class);
	ref $self ? $self : undef;
}

sub parse_message {
	my ($self,$heap,$alias) = @_;

	my ($type,$parent_alias)  = (split/\_/,$alias)[0..1];

	## Creates all parsing
	## 
	$self->create_parsing($heap,'');

	delete $self->{'options'};

	if ($heap->{msgtrace}->{trace_on}) {
		$heap->{msgtrace}->{add}->('EVENT YIELD: direct message');
		$heap->{msgtrace}->{write}->((caller(0))[1..3]);
	}

	## create_parsing() must create heap path or stop
	## processing, if it failed it would be cached for re-processing
	##
	return ( $heap->{'path'} =~ /\S/ ? 1 : 0 );
}

## Checks alias options to compare segment header
## ie 'MSH' against option value for processing
##
sub check_alias {
	my $self    = shift;
	my $seg     = shift;
	my $type    = shift;
	my $alias   = shift;
	my $options = shift;

	my $key = '';

	if (lc($seg) ne lc($type)) {
		for my $segkey (split /\|/,$options->{$alias}->{val}) {
			if (lc($seg) eq lc($segkey)) {
				$key = uc($segkey);
				last;
			}
		}
	} elsif (lc($seg) eq lc($type)) {
		$key = uc($type);
	  }	

	return $key;
}

## this will build a mapped hierarchy for OBR and OBX
## segments for more efficient processing at the core
## level
sub map_custom {
	my $self           = shift;
	my $heap           = shift;
	my $segment_type   = shift;
	my $parsed_segment = shift;

	## currently applies to only ADT and ORU
	##

	my $ctr      =  0;
	my $fields   = {};
	my $traceobj = $heap->{msgtrace};
	my $fieldflag = 0;

	if ($traceobj->{trace_on}) {
		$traceobj->{add}->("VAR SEGMENT_TYPE: $segment_type");
	}

	if (exists $heap->{'map rules'}->{$heap->{'path'}}->{$segment_type}) {
		$fieldflag = 1;
		for my $rule (@{$heap->{'map rules'}->{$heap->{'path'}}->{$segment_type}} ) {
			my $from_data = $parsed_segment->[$rule->{'from'}{'field'}]->[$rule->{'from'}->{'component'}];
			if($rule->{'from'}->{'subcomponent'} =~ /^\d+/ && $rule->{'from'}->{'subcomponent'} > -1){
				my @subcomponents = split(/\Q$heap->{'message'}->{'delimiters'}->{'subcomponent'}\E/, $from_data);
				$from_data = $subcomponents[$rule->{'from'}->{'subcomponent'}];
			}

			if (substr($rule->{'to'}{'field'}, 0, 1) eq '@') {
				my ($type, $field) = split(/\./, $rule->{'to'}->{'field'});
				$type = substr($type, 1);
				$fields->{$type}->[$ctr]->{$field} = $from_data;
				$ctr++;
			} else {
				my ($type, $field) = split /\./, $rule->{'to'}->{'field'};
				$fields->{$type}->{$field} = $from_data;
			  }
		}
	}

	if ($traceobj->{trace_on}) {
		$traceobj->{add}->('MAP OBR OBX FOR: '.$segment_type);
		$traceobj->{write}->((caller(0))[1..3]);
	}

	return ($fieldflag ? $fields : undef);
}

sub parse_segment {
	my $self       = shift;
	my $segment    = shift;
	my $delimiters = shift;
	my $traceobj   = $self->{msgtrace} if ($self->{msgtrace}->{trace_on});
	my @parsed_segment;

	foreach my $field (split(/\Q$delimiters->{'field'}\E/, $segment)) {
		my @components = split(/\Q$delimiters->{'component'}\E/, $field);
		unshift(@components, $field);
		push(@parsed_segment, \@components);
	}

	if ($parsed_segment[0][0] eq 'MSH') {
		splice(@parsed_segment, 1, 0, [$delimiters->{'field'}, $delimiters->{'field'}]);
	}

	if ($traceobj->{trace_on}) {
		$traceobj->{add}->("VAR SEGMENT: $segment",
				"VAR DELIMITERS FIELD: $delimiters->{field}",
				"VAR DELIMITERS COMPONENT: $delimiters->{component}"
		);

		$traceobj->{write}->((caller(0))[1..3]);
	}

	return \@parsed_segment;
}

sub map_message {
	my $self = shift;
	my ($heap,$alias) = @_;

	my ($type,$parent_alias) = (split/\_/,$alias)[0..1];
	my $traceobj = $heap->{'msgtrace'} if ($heap->{msgtrace}->{trace_on});

	foreach my $segment_type (keys %{$heap->{'message'}->{'parsed'}}) {
		$traceobj->{add}->("VAR SEGMENT_TYPE: $segment_type") if ($traceobj->{trace_on});
		my $ctr = 0;

		foreach my $segment (@{$heap->{'message'}{'parsed'}{$segment_type}}) {
			foreach my $rule (@{$heap->{'map rules'}->{$heap->{'path'}}->{$segment_type}}) {
				my $from_data = $segment->[$rule->{'from'}{'field'}][$rule->{'from'}{'component'}];
				if($rule->{'from'}->{'subcomponent'} =~ /^\d+/ && $rule->{'from'}->{'subcomponent'} > -1){
					my @subcomponents = split(/\Q$heap->{'message'}->{'delimiters'}->{'subcomponent'}\E/, $from_data);
					$from_data = $subcomponents[$rule->{'from'}->{'subcomponent'}];
				}
				
				my ($type,$field);
				if (substr($rule->{'to'}{'field'}, 0, 1) eq '@') {
					($type, $field) = split(/\./, $rule->{'to'}->{'field'});
					$type = substr($type, 1);
					$heap->{'message'}->{'mapped'}->{$type}->[$ctr]->{$field} = $from_data;
				} else {
					($type, $field) = split /\./, $rule->{'to'}->{'field'};
					$heap->{'message'}->{'mapped'}->{$type}->{$field} = $from_data;
				  }
			}

			$ctr++;
		}
	}

	if ($traceobj->{trace_on}) {
		$traceobj->{add}->('EVENT YIELD: transform message');
		$traceobj->{write}->((caller(0))[1..3]);
	}

	$heap->{msh_site} = 1; ## default site # ##
	my $options = $heap->{options};
	my $fields  = $heap->{'message'}->{'mapped'};
	my $pathkey = ($parent_alias =~ /(stats|results)/i ? 'result' : 'message');
	for my $opt ( keys %{$options} ) {
		next if (ref($options->{$opt}) ne 'HASH'); ## skip options sort ##
		if ($opt =~ /^s\d+$/ && $options->{$opt}->{'val'} eq $fields->{$pathkey}->{'facility'} ) {
			$heap->{msh_site} = $opt;
			$heap->{msh_site} =~ s/s//g;
		}
	}

	$heap->{logger}->update_hl7($heap->{'message id'}, $heap->{'path'}, {'site' => $heap->{msh_site}} );
	return 1;
}

## this routine will use field 9 and field 3 to determine
## the correct interface for processing the inbound message
##
sub _set_interface {
	my $self    = shift;
	my $heap    = shift;
	my $config  = shift;
	my $ackflag = shift;

	my $bad_paths;
	my $director3_match = 0;
	my @field_9_matches;

	## Note: if there are more than 2 interfaces with same name then
	##	 director3 option MUST be enabled to differencicate
	##
	for my $path ( keys %{$config->{paths}} ) {
		next unless($config->{paths}->{$path}->{module}->{active}->{val} eq 'YES');
		for my $rule (@{$config->{paths}->{$path}->{rule}}) {
			next unless ($rule->{'type'} eq 'direct');
			my $director9_value = $rule->{value};  ## MSH 9 FROM <direct> XML TAG
			my $msh_field9      = $heap->{'message'}->{'parsed'}->{$rule->{'segment'}}->[0]->[$rule->{'field'}]->[$rule->{'component'}];

			if ( lc($msh_field9) eq lc($director9_value) ) {
				push @field_9_matches,$path;
			}
		}
	}

	if ( scalar(@field_9_matches) > 1 ) {
		## Multiple versions of same interface type found and active
		## 
		my $director3_list = [];

		for my $path ( @field_9_matches ) {
			my $path_options = $config->{paths}->{$path}->{module}->{options};
			if ( $path_options->{director3active}->{val} =~ /n/i ) {
				## only cache the file from parsing, not the ack
				## don't do anything for session calling ack event
				##
				$heap->{'path'} = '';
				last if ( $ackflag );

				## Log errors to stderr and log viewer
				##
				print STDERR "[".corelib::errortime()."] ".__PACKAGE__." _set_interface() Interface $path director3active option should be set to YES and configured\r\n";
				$heap->{logger}->add_info($heap->{'message id'}, 'PE_111', "Interface $path director3active option not set message not processed caching for recovery");

				last;
			}
				
			## Director3 is enabled 
			##
			my $match_check = 0;
			my $director3_field     = $path_options->{director3}->{field};     ## FIELD VALUE in MSH ##
			my $director3_segment   = $path_options->{director3}->{segment};   ## SEGMENT VALUE in MSH ##
			my $director3_component = $path_options->{director3}->{component}; ## COMPONENT VALUE in MSH ##
			my $msh_field3 = $heap->{'message'}->{'parsed'}->{$director3_segment}->[0]->[$director3_field]->[$director3_component];
			for my $val (split/\|/,$path_options->{director3}->{val}) {
				if (lc($val) eq lc($msh_field3)) {
					$heap->{'path'}  = $path;
					$match_check     = 1;
					$director3_match = 1;
				}
			}

			push @{$director3_list},$path if ( $match_check );
			$bad_paths .= $path.', ' unless( $match_check );

			if ( scalar(@{$director3_list}) > 1 ) {
				## this would mean that multiple interfaces
				## have a field 9 and field 3 match should fail
				##
				$heap->{'path'}  = '';
				$director3_match = 0;
				last;
			}
		}
 
		if (! $director3_match && ! $ackflag ) {
			## Log errors to stderr and log viewer
			## field 9 matched but no director3 is matching
			##
			my $error_msg;
			$bad_paths =~ s/\,\s$//;
			if ( $bad_paths =~ /\S/ ) {
				print STDERR "[".corelib::errortime()."] ".__PACKAGE__."::_set_interface() Interfaces ($bad_paths) director3 option value did not match\r\n";
				$heap->{logger}->add_info($heap->{'message id'}, 'PE_111', "Interfaces ($bad_paths) director3 option value did not match caching for recovery");
			}
			if ( scalar(@{$director3_list}) > 1 ) {
				my $list = join(',',@{$director3_list});
				print STDERR "[".corelib::errortime()."] ".__PACKAGE__."::_set_interface() Multiple interfaces match both director3 option value and MSH field 9 ($list)\r\n";
				$heap->{logger}->add_info($heap->{'message id'}, 'PE_111', "Multiple interfaces match both director3 option value and MSH field 9 ($list)");
			}
			$self->_add_site($heap,$config);
			$self->_write_file($heap);
		}

	} elsif ( scalar(@field_9_matches) == 1 ) {
		## single interface match
		##
		$heap->{'path'} = $field_9_matches[0];
	} else {
		## No field 9 matches from (direct rule)
		##
		$heap->{'path'} = '';
		if ( ! $ackflag ) {
			$self->_add_site($heap,$config);
			my $error = sprintf 'Message Type match failed or is disabled for message id: %s', $heap->{'message id'};
			printf STDERR "[%s] %s::_set_interface() %s\r\n", corelib::errortime(), __PACKAGE__, $error;
			$heap->{logger}->add_info($heap->{'message id'}, 'PE_111', $error );
	  	}
	  }
}

## create_parsing()
##	- this array is created off the hash ref passed in, should be POE heap
##
## parameters - 3
##	1. object
##	2. hash ref (POE heap)
##	3. interface config hash ref
##
## results 
##	creates an array off the hash ref with keys {message}->{parsed}
##
sub create_parsing {
	my $self    = shift;
	my $heap    = shift;
	my $ackflag = shift;
	my $config  = $heap->{'config'};

	my $traceobj = $heap->{'msgtrace'} if ($heap->{msgtrace}->{trace_on});

	$heap->{'message'}->{'delimiters'}->{'field'} = substr($heap->{'message'}->{'raw'}, 3, 1);
	my @segments   = split(/\x0D\s*/, $heap->{'message'}->{'raw'});
	my @msh_fields = split(/\Q$heap->{'message'}->{'delimiters'}->{'field'}\E/, $segments[0]);
	splice(@msh_fields, 1, 0, $heap->{'message'}->{'delimiters'}->{'field'});

	($heap->{'message'}->{'delimiters'}->{'component'},
	 $heap->{'message'}->{'delimiters'}->{'repetition'},
	 $heap->{'message'}->{'delimiters'}->{'escape'},
	 $heap->{'message'}->{'delimiters'}->{'subcomponent'}) = split //, $msh_fields[2];

	## First create the parsed segments
	##
	my $tmp_parse_seg = [];

	foreach my $segment (@segments) {
		my @temp = split(/\Q$heap->{message}->{delimiters}->{'field'}/, $segment);
		my $parsed_segment = $self->parse_segment($segment, $heap->{'message'}{'delimiters'});
		push(@{$tmp_parse_seg},$parsed_segment);
		push(@{$heap->{'message'}->{'parsed'}->{$parsed_segment->[0][0]}}, $parsed_segment);
	}
	
	## set interface path, creates the $heap->{'path'} setting
	##
	$self->_set_interface($heap,$config,$ackflag);

	## Skip processing if the ACK session is caller or
	## if the inteface was not set i.e. $heap->{'path'} 
	##
	unless ( $ackflag || ! defined $heap->{'path'} ) {
		my $options = $self->{'options'} = $heap->{config}->{paths}->{$heap->{'path'}}->{module}->{options};

		## Flags and counters special for results
		##
		my $obrctr    = sprintf("%05d",0);
		my $parse_ctr = 0;
		my ($obxctr,$ntectr,$key1,$key2,$key3,$obrflag,$obxflag);

		foreach my $segment (@segments) {
			my @temp = split(/\Q$heap->{message}->{delimiters}->{'field'}/, $segment);
			my $parsed_segment = $tmp_parse_seg->[$parse_ctr];
	
			## must receive message on the results 
			## or stats listener for special obr/obx
			## mapping correct options and path are needed
			##
			if ($segments[0] =~ /^msh/i && $segments[0] =~ /(\|orm.*\||\|oru.*\||\|osu.*\|)/i) {
				if (lc($parsed_segment->[0][0]) ne 'obr') {
					$key1 = $self->check_alias($parsed_segment->[0][0],'OBR','obralias',$options) || $key1;
				} elsif (lc($parsed_segment->[0][0]) eq 'obr') {
					$key1 = 'OBR';
				}
			
				if (lc($parsed_segment->[0][0]) ne 'obx') {
					$key2 = $self->check_alias($parsed_segment->[0][0],'OBX','obxalias',$options) || $key2;
				} elsif (lc($parsed_segment->[0][0]) eq 'obx') {
					$key2 = 'OBX';
				}
			
				if (lc($parsed_segment->[0][0]) ne 'nte') {
					$key3 = $self->check_alias($parsed_segment->[0][0],'NTE','ntealias',$options) || $key3;
				} elsif (lc($parsed_segment->[0][0]) eq 'nte') {
					$key3 = 'NTE';
				}
			
				if ($key1 && $segment =~ /^$key1/i) { ## special array for obr's
					++$obrctr;
					$obxctr = sprintf("%05d",0);
					## this is ..{obr}->{1..}->{segment} = array from obr
					##
					$heap->{configresults}->{$key1}->{$obrctr}->{segment} = \@temp;
					$heap->{configresults}->{$key1}->{$obrctr}->{fields}  = $self->map_custom($heap,'OBR',$parsed_segment);
					$obrflag = 1;
					$obxflag = 0;
				}
		
				if ($key2 && $segment =~ /^$key2/i) { ## special array for obx's 
					++$obxctr;
					$ntectr = sprintf("%05d",0);
					## this is ..{obr}->{1..}->{obx}->{1..} = array from obx
					##
					$heap->{configresults}->{$key1}->{$obrctr}->{$key2}->{$obxctr}->{segment} = \@temp;
					$heap->{configresults}->{$key1}->{$obrctr}->{$key2}->{$obxctr}->{fields}  = $self->map_custom($heap,'OBX',$parsed_segment);
					if ($obrflag) {
						$obrflag = 0;
						$obxflag = 1;
					}
				}		
		
				if ($key3 && $segment =~ /^$key3/i) { ## special array for nte's 
					## this is ..{obr}->{1..}->{obx}->{1..}->{nte}->{1..} = array from nte
					##
					if (! $obxflag && $obrflag) { ## special obr/nte no obx
						++$obxctr;
						$ntectr = sprintf("%05d",0);
						$key2 = 'OBX' unless $key2;
						$heap->{configresults}->{$key1}->{$obrctr}->{$key2}->{$obxctr}->{segment} = [];
						$heap->{configresults}->{$key1}->{$obrctr}->{$key2}->{$obxctr}->{fields}  = {};
						$obrflag = 0;
						$obxflag = 0;
					}
					++$ntectr;
					$heap->{configresults}->{$key1}->{$obrctr}->{$key2}->{$obxctr}->{$key3}->{$ntectr}->{segment} = \@temp;
					$heap->{configresults}->{$key1}->{$obrctr}->{$key2}->{$obxctr}->{$key3}->{$ntectr}->{fields}  = $self->map_custom($heap,'NTE',$parsed_segment);
				}
			}

			$parse_ctr++;
		}
	}

	delete $self->{'options'};

	return;
}

## _write_file()
## 	- this is in the event that a duplicate interface is not correctly setup
##	  the file will be cached so that it can be recovered the next time a file 
##	  is received by the interface.
##
##
sub _write_file {
	my ($self,$heap) = @_;

	## Setup a recovery file in \ibex\link\pie\logs\hl7 directory
	## this logic was pulled from the MLLP module
	##
	my ($seconds, $microseconds) = gettimeofday();
	my ($ss, $mn, $hh, $dd, $mm, $yy) = localtime($seconds);
	my $date     = sprintf("%04d%02d%02d", $yy + 1900, $mm + 1, $dd);
	my $datetime = sprintf("%04d%02d%02d%02d%02d%02d", $yy + 1900, $mm + 1, $dd, $hh, $mn, $ss);		
	my $path     = $heap->{'paths'}->{'hl7'}.'hl7_'.$heap->{'instance_id'}.'_'.$date.'.txt';

	my $records = [$datetime.'::'.$microseconds.'::'.$heap->{'message'}->{'raw'}];
	
	if (-f $path && open (my $fh, "<", $path)) {
		my @exist_records = <$fh>;
		close $fh;
		foreach my $record (reverse @exist_records) {
			unshift @$records, $record;
		}		
	}

	if (open (my $fh, ">", $path)) {
		foreach my $record (@$records) {
			chomp($record);
			my ($datestamp, $microseconds, $raw_message ) = split (/::/, $record);
			if(length($raw_message)) {
				printf $fh "%s::%s::%s\n", $datestamp, $microseconds, $raw_message;
			}
		}
		close $fh;
	}	
}

## find site for failed message and update pie_hl7_log
## this method is called when a match failure occurs
##
sub _add_site {
	my ( $self, $heap, $config ) = @_;

	my $found = 0;

	for my $path ( keys %{$config->{paths}} ) {
		next unless($config->{paths}->{$path}->{module}->{active}->{val} eq 'YES');
		for my $rule (@{$config->{paths}->{$path}->{rule}}) {
			next unless ($rule->{'type'} eq 'map');
			if ( $rule->{'to'}->{'field'} =~ /(result|message)\.facility/i ) {
				my $facility_name = $heap->{'message'}->{'parsed'}->{$rule->{'from'}->{'segment'}}->[0]->[$rule->{'from'}->{'field'}]->[$rule->{'from'}->{'component'}];
	
				## what MSH field is the facility which links to site (s1,s2,..)
				##
				my $options = $config->{paths}->{$path}->{module}->{options};
				for my $opt ( keys %{$options} ) {
					next if (ref($options->{$opt}) ne 'HASH'); ## skip options sort ##
					if ( $opt =~ /^s(\d+)$/ &&
					     $options->{$opt}->{'val'} eq $facility_name ) {
						$heap->{logger}->update_hl7($heap->{'message id'}, '', {'site' => $1} );
						$found = 1;
						last;
					}
				}
			}
			last if $found;
		}
		last if $found;
	}

	## update with default site 1 if no match for site option is found
	##
	$heap->{logger}->update_hl7($heap->{'message id'}, '', {'site' => 1} ) unless $found;
}

1;
