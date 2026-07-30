## Builds ack messages from ACK rules
##

package ack;

sub new {
	my $class = shift;
	my $self = {};
	bless($self,$class);

	ref $self ? $self : undef;
}

sub process_message {
	my $self  = shift;
	my $heap  = shift;
	my $rules = $heap->{'ack rules'};

	return '' unless(scalar(@{$rules->{$heap->{path}}->{'MSH'}}));
	$self->{path} = $heap->{path};

	my (@msa_fields,@msh_fields);
	my @segments      = split(/\x0D\s*/, $heap->{'message'}->{'raw'});
	$self->{fieldsep} = substr($heap->{'message'}->{'raw'}, 3, 1);
	my ($mshflag,$msaflag);
	for my $seg (@segments) {
		if ($seg =~ /^MSH/i) {
			@msh_fields = split(/\Q$self->{fieldsep}/,$seg);
			$mshflag = 1;
		}
		if ($seg =~ /^MSA/i) {
			@msa_fields = split(/\Q$self->{fieldsep}/,$seg);
			$msaflag = 1;
		}
		last if ($mshflag && $msaflag);
	}

	## adjust array to match mapping 
	##
	unshift(@msh_fields,'');
	($self->{component},$self->{repetition},$self->{escape},$self->{subcomponent}) = split //, $msh_fields[2];

	$self->{MSH}        = [];
	$self->{MSA}        = [];
	$self->{MSA}->[0]   = 'MSA';
	$self->{MSH}->[0]   = 'MSH';
	$self->{MSH}->[1]   = $msh_fields[2];
	$self->{msa_fields} = \@msa_fields;
	$self->{msh_fields} = \@msh_fields;
	$self->{msachanged} = {};
	
	return $self->_map_message($rules);
}

sub _map_message {
	my $self    = shift;
	my $rules   = shift;

	my ($traceobj,$ackmessage);
	if ($traceobj->{trace_on}) {
		$traceobj->{add}->('ACK MESSAGE: _map_message start');
	}
	foreach my $rule (@{$rules->{$self->{path}}->{'MSH'}}) {
		next unless($rule->{'from'}->{'field'} > 2);
		my $from_data;
		my $seg = 'MSH';
		my $tmpdata = $self->{msh_fields}->[$rule->{'from'}->{'field'}];
		if ($rule->{'from'}->{'component'} =~ /^\d+/ && $rule->{'from'}->{'component'} > -1) {
			if ($rule->{'from'}->{'component'} > 0) {
				my @data = ('',(split/\Q$self->{component}/,$tmpdata));
				$from_data = $data[$rule->{'from'}->{'component'}];
			} else {
				$from_data = $tmpdata;
			  }
		}

		if ($rule->{'from'}->{'subcomponent'} =~ /^\d+/ && $rule->{'from'}->{'subcomponent'} > -1) {
			if ($rule->{'from'}->{'subcomponent'} > 0) {
				my @subcomponents = split(/\Q$self->{'subcomponent'}\E/, $from_data);
				$from_data = $subcomponents[$rule->{'from'}->{'subcomponent'}];
			}
		}

		my ($type,$field) = split /\./, $rule->{'to'}->{'field'};
		if (exists $rule->{'default'}->{'val'} && $rule->{'default'}->{'val'}) {
			$from_data = $rule->{'default'}->{'val'};
		}

		## special field separator otherwise | dynamically
		##
	 	if ($type eq 'message' && $field eq 'fieldseparator' && $rule->{'default'}->{'val'}) {
			$self->{fieldsep} = $rule->{'default'}->{'val'};
		}

		my $destfield1 = $rule->{'from'}->{'field'};
		my $subcomp1   = $rule->{'from'}->{'subcomponent'};
		my $component1 = $rule->{'from'}->{'component'};

		## Does this type and field exist in MSA mapping
		## MSA mapping is populated from MSH values unless
		## there is a default override
		##
		my $seg2;
		my $mfrom_data;
		foreach my $mrule (@{$rules->{$self->{path}}->{'MSA'}}) {
			my $tmpdata = $self->{msa_fields}->[$mrule->{'from'}->{'field'}];
			if ($mrule->{'from'}->{'component'} =~ /^\d+/ && $mrule->{'from'}->{'subcomponent'} > -1) {
				my @data = split/\Q$self->{component}/,$tmpdata;	
				$mfrom_data = $data[$mrule->{'from'}->{'component'}];
			}
			my ($mtype, $mfield) = split /\./, $mrule->{'to'}->{'field'};
			if ($mrule->{'from'}->{'subcomponent'} =~ /^\d+/ && $mrule->{'from'}->{'subcomponent'} > -1) {
				my @subcomponents = split(/\Q$self->{'subcomponent'}\E/, $mfrom_data);
				$mfrom_data = $subcomponents[$mrule->{'from'}->{'subcomponent'}];
		  	}

			## If the MSH value is equated to a MSA key/value pair
			## then the MSA field gets the value not the MSH
			##
			if ($type eq $mtype && $field eq $mfield) {
				## MSA mapping
				##
				next if (exists $self->{msachanged}->{$mtype}->{$mfield});
				$self->{msachanged}->{$mtype}->{$mfield} = '';

				$seg2 = 'MSA';
				$mfrom_data = $from_data if (! $mfrom_data);

				$destfield2 = $mrule->{'from'}->{'field'};
				$subcomp2   = $mrule->{'from'}->{'subcomponent'};
				$component2 = $mrule->{'from'}->{'component'};

				if (exists $mrule->{'default'}->{'val'} && $mrule->{'default'}->{'val'}) {
					$mfrom_data = $mrule->{'default'}->{'val'};
				}

				last;
			}
		}
		
		$self->_build_field($seg2,$mfrom_data,$destfield2) if $seg2;
		$self->_build_field($seg,$from_data,($destfield1 - 1));
	}

	## Need to process MSA fields that are not mapped to MSH fields
	##
	foreach my $rule (@{$rules->{$self->{path}}->{'MSA'}}) {
		my $from_data;
		my $tmpdata = $self->{msa_fields}->[$rule->{'from'}->{'field'}];
		if ($rule->{'from'}->{'component'} =~ /^\d+/ && $rule->{'from'}->{'component'} > -1) {
			my @data = split/\Q$self->{component}/,$tmpdata;	
			$from_data = $data[$mrule->{'from'}->{'component'}];
		}

		my ($type, $field) = split /\./, $rule->{'to'}->{'field'};
		next if (exists $self->{msachanged}->{$type}->{$field});
		if($rule->{'from'}->{'subcomponent'} =~ /^\d+/ && $rule->{'from'}->{'subcomponent'} > -1) {
			my @subcomponents = split(/\Q$self->{'subcomponent'}\E/, $from_data);
			$from_data = $subcomponents[$rule->{'from'}->{'subcomponent'}];
		}

		$destfield = $rule->{'from'}->{'field'};
		$subcomp   = $rule->{'from'}->{'subcomponent'};
		$component = $rule->{'from'}->{'component'};

		if (exists $rule->{'default'}->{'val'} && $rule->{'default'}->{'val'}) {
			$from_data = $rule->{'default'}->{'val'};
		}

		$self->_build_field('MSA',$from_data,$destfield);
	}
		
	## Build Ack
	##
	for my $msh (@{$self->{MSH}}) {
		$ackmessage .= $msh.$self->{fieldsep};
	}

	$ackmessage .= "\x0D";

	for my $msa (@{$self->{MSA}}) {
		$ackmessage .= $msa.$self->{fieldsep};
	}

	if ($traceobj->{trace_on}) {
		$traceobj->{add}->("ACK MESSAGE: _map_message ACK: $ackmessage");
		$traceobj->{write}->((caller(0))[1..3]);
	}

	return $ackmessage;
}

sub _build_field {
	my $self      = shift;
	my $destseg   = shift;
	my $fromdata  = shift;
	my $field     = shift;

	$self->{$destseg}->[$field] = $fromdata;

	if ($traceobj->{trace_on}) {
		$traceobj->{add}->("Build Segment: $destseg data: $fromdata field: $field");
		$traceobj->{write}->((caller(0))[1..3]);
	}
}

1;
