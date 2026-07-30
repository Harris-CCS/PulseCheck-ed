##
## This is a PIE component module that will provide
## methods to the Validate.pm module.  All methods 
## in this module are defined by the "rule type=validate"
## <action> tag.  
##
## The action tag name=method, examples:
##
## <rule type="validate">
## 	<action name="maxlength">
##
## <rule type="validate">
## 	<action name="required">
##
##

package Validate_Actions;

sub new {
	my $class = shift;
	my $self = {};
	bless($self, $class);
	return $self;
}

sub maxlength{
	my $self      = shift;
	my $data      = shift;
	my $rule      = shift;
	my $immutable = shift;
	my $heap      = shift;

	my $traceobj  = $self->{msgtrace} if ($self->{msgtrace}->{trace_on});

	my $length    = $rule->{'action'}{'length'};

	if(length($data) > $length){
		return {'status' => 'fail', 'error' => 'PE_88' };
	} else {
		return {'status' => 'pass'};
	  }
}

##
## Special subroutine to delete $field keys with no values
## This was caught by a MFU test that was reporting errors
## since certain fields had a hash ref with keys but no values
##
## Further fixing of this would require additional logic in the 
## transform.pm and validate.pm modules
##
##

sub validate_mapping {
	my $self = shift;
	my $heap = shift;

	for (keys %{$heap->{message}{mapped}}) {
		if (ref($heap->{message}{mapped}->{$_}) eq 'HASH') {
			my $value;
			for my $key (keys %{$heap->{message}{mapped}->{$_}} ) {
				$value = 1 if ( $heap->{message}{mapped}->{$_}->{$key});
			}
			delete $heap->{message}{mapped}->{$_} if (! $value);
		} else {
			my $ctr = 0;
			for my $subkey (@{$heap->{message}{mapped}->{$_}}) {
				my $value;
				if (ref($subkey) eq 'HASH') {
					for my $key (keys %{$subkey} ) {
						$value = 1 if ( $subkey->{$key});
					}
					delete $heap->{message}{mapped}->{$_}->[$ctr] if (! $value);
				}
				$ctr++;
		  	}
		  }
	}
}

1;

