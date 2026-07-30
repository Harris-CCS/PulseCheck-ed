##
## This is a PIE component module that will provide
## methods to the Validate.pm module.  All methods 
## in this module are defined by the "rule type=validate"
## <action> tag.  
##
## The action tag name=method, examples:
## There are no defined functions until outbound
## mapping is updated to be supported like inbound
##
##
## <rule type="validate">
## 	<action name="maxlength">
##
## <rule type="validate">
## 	<action name="required">
##
##

package OUTBOUND::VALIDATE::ACTIONS;

use strict;

sub new {
	my $class = shift;
	my $self = {};
	bless($self, $class);
	return $self;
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
