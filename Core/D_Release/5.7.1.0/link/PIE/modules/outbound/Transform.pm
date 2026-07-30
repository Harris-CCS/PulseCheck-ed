package OUT::Transform;

use strict;
use POE;

sub new {
	my $class = shift;
	my ($kernel,$heap,$alias) = (@_[KERNEL,HEAP],$_[KERNEL]->alias_list($_[SESSION]));
	my $paths = $heap->{paths};
	my $self  = {};
	bless($self, $class);

	eval {
		require "$paths->{transform}\\outbound_transform_actions.pm";
	};

	if ($@) {
		my $now = localtime();
		print STDERR "[$now] Oubound transform require failed for module outbound_transform_actions.pm $@\r\n";
		$self = undef;
		$kernel->post($alias,'schedule');
	}

	return $self;
}

sub transform_message {
	my $self = shift;
	my ($kernel,$heap,$alias) = (@_[KERNEL,HEAP],$_[KERNEL]->alias_list($_[SESSION]));
	$self->{trace} = $heap->{msgtrace};
	my $ibexkey = $heap->{data}->{temp}->{currentibex};

	## Is this a list process or Single?  This
	## means that a list would be a special or
	## custom process where a single would be
	## from an event loop
	##

	my $custom_type = $heap->{custom_type}; ## Example: 24hourlog

	## this works for a single file with multiple patient entries
	## do not confuse with the event loop method
	##
	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->("Transform layer start");
	}

	if ($custom_type && exists $heap->{custom_process}->{$custom_type} &&
	    $heap->{custom_process}->{$custom_type} && 
	    ! $heap->{standard_process} ) { ## multiple
		for my $ibex (keys %{$heap->{data}->{temp}->{uniqueibex}}) {
			my $result = $self->process_transform($heap,$ibex);
		}
	} else { ## single process
		my $result = $self->process_transform($heap,$ibexkey);
	  }

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{write}->((caller(0))[1..3]);
	}

	$kernel->post($alias,'validate outbound');
}

sub process_transform {
	my $self = shift;
	my $heap = shift;
	my $ibex = shift;
	my $transform_rules = $heap->{'transform rules'};
	my $transform_object = OUTBOUND::TRANSFORM::ACTIONS->new();

	my $now = localtime();
	my $result;
	foreach my $field_name (keys %{$transform_rules->{$heap->{'path'}}}) {
		my ($type, $field) = split /\./, $field_name;
		foreach my $rule (@{$transform_rules->{$heap->{'path'}}->{$field_name}}) {
			my $subroutine  = $rule->{'action'}->{'type'};
			if ($self->{trace}->{trace_on}) {
				$self->{trace}->{add}->("\tTransform rule type: $subroutine");
			}
			if ($subroutine =~ /script/i) {
				my $piemessage;
				my $scriptmsg  = $transform_object->$subroutine($heap, $rule->{script}->{name},$ibex);
				if ($scriptmsg =~ /error/ig) {
					$piemessage = 'PE_55';
					print STDERR "[$now] Error $scriptmsg\r\n";
				} elsif ($scriptmsg =~ /success/ig) {
					$piemessage = 'PM_29';
				} else {
					$piemessage = 'PE_55';
					print STDERR "[$now] Error $scriptmsg\r\n";
				  }
			} else {
				$result = $transform_object->$subroutine($heap,$rule,$ibex);
		  	  }
   		}
   	}

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->('EVENT YIELD: validate message');
		$self->{trace}->{write}->((caller(0))[1..3]);
	}

	return;
}

1;
