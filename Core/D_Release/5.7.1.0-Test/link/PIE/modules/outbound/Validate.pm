package OUT::Validate;

use strict;
use POE;

sub new {
	my $class = shift;
	my ($kernel,$heap,$alias) = (@_[KERNEL,HEAP],$_[KERNEL]->alias_list($_[SESSION]));
	my $paths = $heap->{paths};
	my $self  = {};

	bless($self, $class);

	eval{
		require "$paths->{validate}\\outbound_validate_actions.pm";
	};

	if ($@) {
		my $now = localtime();
		print STDERR "[$now] Outbound require failed for module outbound_validate_actions.pm $@\r\n";
		$self = undef;
		$kernel->post($alias,'schedule');
	}

	return $self;
}

sub validate_message {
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

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->("Validate layer start");
	}

	## this works for a single file with multiple patient entries
	## do not confuse with the event loop method
	##
	if ($custom_type && exists $heap->{custom_process}->{$custom_type} &&
	    $heap->{custom_process}->{$custom_type} &&
	    ! $heap->{standard_process} ) { ## multiple
		for my $ibex (keys %{$heap->{data}->{temp}->{uniqueibex}}) {
			my $result = $self->process_validate($heap,$ibex);
		}
	} else { ## single process
		my $result = $self->process_validate($heap,$ibexkey);
	  }

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{write}->((caller(0))[1..3]);
	}

	$kernel->post($alias,'format outbound');
}

sub process_validate {
	my $self = shift;
	my $heap = shift;
	my $ibex = shift;
	my $traceobj = $heap->{msgtrace} if ($heap->{msgtrace}->{trace_on});

	my $validate_rules  = $heap->{'validate rules'};
	my $validate_object = OUTBOUND::VALIDATE::ACTIONS->new();

	$validate_object->{msgtrace} = $traceobj if ($traceobj->{trace_on});

	foreach my $field_name (keys %{$validate_rules->{$heap->{'path'}}}) {
		my ($type, $field) = split /\./, $field_name;
		foreach my $rule (@{$validate_rules->{$heap->{'path'}}->{$field_name}}) {
			my $subroutine = $rule->{'action'}->{'type'};
			my $result = $validate_object->$subroutine($heap,$rule,$ibex);

			if ($result =~ /^error/i) {
				my $now = localtime();
				print STDERR "[$now] $result\r\n";
			}
		}
	}

	$traceobj->{write}->((caller(0))[1..3]) if ($traceobj->{trace_on});

	return;
}

1;
