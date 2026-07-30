############################################################################
## CLASS HL7::DataBinding
############################################################################
package HL7::DataBinding;

use strict;

##**************************************************************************
## CONSTRUCTOR
##**************************************************************************
sub new {
	my ($class, $arg) = @_;
    
	return bless ((ref $arg? $arg : \$arg) => $class);
}

##**************************************************************************
## PUBLIC METHODS
##**************************************************************************
##--------------------------------------------------------------------------
## METHOD count
##--------------------------------------------------------------------------
sub count {
    my ($self) = @_;
    
    if($self->isa('ARRAY')) {
		my $count = 0;
		foreach my $data (@{$self}) {
			$count++ if ref $data;
		}
		return $count;
	}
	return 1;
}

##--------------------------------------------------------------------------
## METHOD enum
##--------------------------------------------------------------------------
sub enum {
    my ($self) = @_;
    
    my @array;
    if($self->isa('ARRAY')) {
        foreach my $data (@{$self}) {
            ## avoid changing the behaviors of blessed objects
            push @array, UNIVERSAL::can($data, 'isa')?
                $data : new HL7::DataBinding($data);
        }
    }
    else {
        push @array, $self;
    }
    return \@array;
}

##--------------------------------------------------------------------------
## METHOD get
##--------------------------------------------------------------------------
sub get {
    my ($self, $name) = @_;
       
    if ($self->isa('HASH') && defined($self->{$name})) {
        ## avoid changing the behaviors of blessed objects        
        return UNIVERSAL::can($self->{$name}, 'isa')?
            $self->{$name} :
            new HL7::DataBinding($self->{$name});
    }
    return undef;
}

##--------------------------------------------------------------------------
## METHOD set
##--------------------------------------------------------------------------
sub set {
    my ($self, $name, $value) = @_;
    
    $self->{$name} = $value;
}

##--------------------------------------------------------------------------
## METHOD text
##--------------------------------------------------------------------------
sub text {
    my ($self) = @_;
    
    return $self->isa('SCALAR')? $$self : undef;
}

1;

__END__

=head1 NAME

=head2 DESCRIPTION

DataBinding may contain any type of variable, typically it is bound data to a
hash:

	'name' => {
		'given' => [ 
			{ 'qualifier' => 'BR', 'given' => 'Henry' },
			{ 'qualifier' => 'CL', 'given' => 'C' },
		],
		'family' => { 'family' => 'Adam' },
	}
	
in this example, 'given' is bound to an array of hashes.
