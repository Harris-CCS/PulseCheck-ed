package OUTBOUND::TRANSFORM::ACTIONS;

## This is a PIE component module that will provide
## methods to the Transform.pm module.  All methods 
## in this module are defined by the "rule type=transform"
## <action> tag.  The action tag name=method, example:
##
## <rule type="transform">
## 	<action name="script">
## 	<script name="custom_script"/>
##

use strict;

sub new {
	my $class = shift;
	my $self = {};
	bless($self, $class);
	$self;
}

sub script{
	my $self      = shift;
	my $heap      = shift;
	my $script    = shift;
	my $ibex      = shift;
	my $traceobj  = $self->{msgtrace} if ($self->{msgtrace}->{trace_on});

	eval{	
		require $heap->{paths}->{transform}.'scripts\\'.$script.'.ibx';
	};

	return ($@ ?  'Error - '.$@ : custom_code($heap));
}

1;
