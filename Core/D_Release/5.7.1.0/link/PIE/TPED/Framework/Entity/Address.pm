############################################################################
## CLASS Entity::Address
############################################################################
package Entity::Address;

use strict;
use Entity;

##**************************************************************************
## GLOBAL VARIABLES
##**************************************************************************
our @ISA = ('Entity');

##**************************************************************************
## CONSTRUCTOR
##**************************************************************************
sub new {
    my ($class, $values) = @_;
    
    my $self = $class->SUPER::new({
        'street_address' => [],
        'city'      => undef,
        'state'     => undef,
        'zip'       => undef,
        'country'   => undef,
    });
    
    if (defined($values)) {
        $self->init($values);    
    }
        
    return bless($self => $class);
}

sub add {
    my ($self, $name, $value) = @_;
    my $array_ref = $self->get($name);
    if (ref $array_ref ne 'ARRAY') {
        die __PACKAGE__."::add: $name is not an array";
    }
    push @{$array_ref}, $value;
}

##--------------------------------------------------------------------------
## METHOD not_null
##--------------------------------------------------------------------------
sub not_null {
    my ($self) = @_;
    
    if (@{$self->get('street_address')} ||
        $self->get('city') ||
        $self->get('state') ||
        $self->get('zip') ||
        $self->get('country')) {        
        return 1;
    }
    return 0;
}

1;