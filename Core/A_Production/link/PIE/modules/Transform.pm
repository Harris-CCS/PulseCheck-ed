package Transform; ## current

use strict;

sub new {
	my $class 	= shift;
	my $module_path = shift;
	my $self = {};
	bless($self, $class);
	require "$module_path".'transform_actions.pm';

	$self->{path} = $module_path;

	return $self;
}

sub transform_message {
	my $self = shift;
	my ($heap,$alias) = @_;

	my $traceobj = $heap->{msgtrace} if ($heap->{msgtrace}->{trace_on});
	$traceobj->{add}->('HASH VAR  $transform_rules = $heap->{transform rules}',
		      'HASH KEY: $heap->{path}: '.$heap->{path},
		      'HASH:     $transform_rules->{$heap->{path}}'
	) if ($traceobj->{trace_on});

	my $transform_rules = $heap->{'transform rules'};

	my @mapfields;
	push(@mapfields,$heap->{'message'}->{'mapped'});
	
	my $transform_object = Transform_Actions->new();
	$transform_object->{path} = $self->{path};

	for my $fields (@mapfields) {
		for my $field_name (keys %{$transform_rules->{$heap->{'path'}}}) {
			my ($type, $field) = split /\./, $field_name;
			foreach my $rule (@{$transform_rules->{$heap->{'path'}}->{$field_name}}) {
				my $subroutine = $rule->{'action'}->{'type'};
				my $required   =  ($rule->{'required'}->{'type'} =~ /true/i ?  1 : 0);
				if ($subroutine =~ /script/i) {
					my $scriptmsg = $transform_object->$subroutine($heap, $rule->{script}{name});
					my $piemessage;
					if ($scriptmsg =~ /error/ig) {
						$piemessage   = 'PE_55';
					} elsif ($scriptmsg =~ /success/ig) {
						$piemessage   = 'PM_29';
					} else {
						$piemessage   = 'PE_55';
					  }

					$heap->{'logger'}->add_info($heap->{'message id'},$piemessage,
								   'Script name: '.$rule->{script}{name}.
								   ' - Script response: '.$scriptmsg
					);

					$traceobj->{add}->("\t".'CUSTOM SCRIPT: '.$rule->{scriptname},
							   "\t\t".'RESULT: '.$scriptmsg
					) if ($traceobj->{trace_on});

				} else {
					if ( $traceobj->{trace_on} ) {
					  if ( exists $fields->{$type} ) {
					     my $message = "\t" . 'VAR $subroutine: ' . $subroutine . "\t" . 'VAR BEFORE: $fields->{'.$type.'}->{'.$field.'}: ';
					     $self->_add_trace_entry( $fields, $type, $field, $traceobj, $message );
					  }
					}
	
					if (! $transform_object->$subroutine($fields, $type, $field, $rule, $heap) ) {
						$heap->{'logger'}->add_info($heap->{'message id'}, 'PE_56',
									    'Subroutine: '.$subroutine.'Field type: '.$type.'.'.$field);
					}

					if ( $traceobj->{trace_on} ) {
					  if ( exists $fields->{$type} ) {
					     my $message = "\t" . 'VAR AFTER: $fields->{' . $type . '}->{'. $field . '}: ';
					     $self->_add_trace_entry( $fields, $type, $field, $traceobj, $message );
					  }
					}
			  	}
	   		}
		}
	}

	if ($traceobj->{trace_on}) {
		$traceobj->{add}->('EVENT YIELD: validate message');
		$traceobj->{write}->((caller(0))[1..3]);
	}

	return 1;
}

# _add_trace_entry() - add either array or hash ref key/value to trace entry
#
# parameters 5
#  1. instance - Transform class
#  2. map      =>  hash reference 
#  3. type     =>  string
#  4. field    =>  string 
#  5. traceobj =>  trace object 
#  6. message  =>  string
#
# no return
#
sub _add_trace_entry {
  my ( $self, $map, $type, $field, $traceobj, $message ) = @_;

  if ( ref( $map->{$type} ) eq 'ARRAY' ) {
    for ( my $index = 0; $index < scalar( @ { $map->{ $type } } ); $index++ ) {
      next unless exists $map->{ $type }->[ $index ]->{ $field };
      $traceobj->{add}->( $message . $map->{ $type }->[ $index ]->{ $field } );
    }
  } elsif ( ref( $map->{$type} ) eq 'HASH' && exists $map->{ $type }->{ $field } ) {
      $traceobj->{add}->( $message . $map->{ $type }->{ $field } );
  }
}

1;
