package Validate; #current

use strict;

sub new {
	my $class       = shift;
	my $module_path = shift;
	my $self        = {};

	bless($self, $class);

	require "$module_path".'validate_actions.pm';

	return $self;
}

sub validate_message {
	my $self = shift;
	my ($heap,$alias) = @_;

	my $traceobj = $heap->{msgtrace} if ($heap->{msgtrace}->{trace_on});
	my $validate_rules = $heap->{'validate rules'};

	my @mapfields;
	push(@mapfields,$heap->{'message'}->{'mapped'});

	$self->{validate_object} = Validate_Actions->new();
	$self->{validate_object}->{msgtrace} = $traceobj if ($traceobj->{trace_on});

	foreach my $fields (@mapfields) {
		foreach my $field_name (keys %{$validate_rules->{$heap->{'path'}}}) {
			my ($type, $field) = split /\./, $field_name;
			foreach my $rule (@{$validate_rules->{$heap->{'path'}}{$field_name}}) {
				my $subroutine = $rule->{'action'}{'type'};
				my $required   = $rule->{'required'}{'type'} =~ /true/i;
				if (ref($fields->{$type}) eq 'ARRAY') { ## multiple segments ##
					for my $hash (@{$fields->{$type}}) {
						if (! $self->check_result($hash,$subroutine,$type,$field,$required,$rule,$heap)) {
							if ($traceobj->{trace_on}) {
								$traceobj->{add}->('ERROR SUBROUTINE: '.$subroutine);
								$traceobj->{write}->((caller(0))[1..3]);
							}
	
							return 0;
						}
					}
				} elsif (ref($fields->{$type}) eq 'HASH') {
					my $hash = $fields->{$type};
					if (! $self->check_result($hash,$subroutine,$type,$field,$required,$rule,$heap)) {
						if ($traceobj->{trace_on}) {
							$traceobj->{add}->('ERROR SUBROUTINE: '.$subroutine);
							$traceobj->{write}->((caller(0))[1..3]);
						}
	
						return 0;
					}
				} else { ## if required true and no fields key it fails
					if ($required) {
						$heap->{'logger'}->add_info($heap->{'message id'},'PE_59',
									    'Field type: '.$type.'.'.$field
						);
	
						$traceobj->{add}->('PIE_ERROR_VALIDATION_REQUIRED_FIELD_MISSING',
								   "\t".'VAR Field type: '.$type.'.'.$field
						) if ($traceobj->{trace_on});
				  	}
	
					next;
				  }
			}
		}
	}

	$self->{validate_object}->validate_mapping($heap);
	$traceobj->{write}->((caller(0))[1..3]) if ($traceobj->{trace_on});
	return 1;
}

sub check_result {
	my $self       = shift;
	my $hash       = shift;
	my $subroutine = shift;
	my $type       = shift;
	my $field      = shift;
	my $required   = shift;
	my $rule       = shift;
	my $heap       = shift;

	my $traceobj     = $heap->{msgtrace} if ($heap->{msgtrace}->{trace_on});

	$traceobj->{add}->('VAR SUBROUTINE: '.$subroutine,
			   "\t".'VAR $fields->{'.$type.'}{'.$field.'}: '.$heap->{'message'}{'mapped'}->{$type}->{$field},
			   "\t".'VAR $rule->{action}{length}: '.$rule->{action}{length}
	) if ($traceobj->{trace_on} && $heap->{'message'}{'mapped'}->{$type}->{$field});

	my $result = $self->{validate_object}->$subroutine($hash->{$field}, $rule, $required, $heap);
	if ($result->{'status'} eq 'warn') {
		$heap->{'logger'}->add_info($heap->{'message id'}, $result->{'warning'}, $result->{'additional'});
	} elsif($result->{'status'} eq 'fail'){
		$self->{result}->{error} = $result->{error};
		if ($traceobj->{trace_on}) {
			$traceobj->{add}->("\t".'PE_57',
					   "\t".'VAR $result->{status}: '.$result->{status},
			);
		}

		$heap->{'logger'}->add_info($heap->{'message id'}, $result->{'error'}, $result->{'additional'});

		if ($required) {
			$heap->{'logger'}->add_info($heap->{'message id'},'PE_58',
						    'Field type: '.$type.'.'.$field
			);

			$traceobj->{add}->('PIE_ERROR_VALIDATION_REQUIRED_FIELD_EMPTY',
					   "\t".'VAR Field type: '.$type.'.'.$field
			) if ($traceobj->{trace_on});
		}

		if ($traceobj->{trace_on}) {
			$traceobj->{add}->('EVENT YIELD: ack message silent fail should be AE');
			$traceobj->{write}->((caller(0))[1..3]);
		}

		$hash->{$field} = '';

	 }

	$result->{'status'} eq 'fail' ? 0 : 1;
}

1;

