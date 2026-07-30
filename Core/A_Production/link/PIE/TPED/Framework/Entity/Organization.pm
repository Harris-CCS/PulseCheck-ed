############################################################################
## CLASS Entity::Organization
############################################################################
package Entity::Organization;

use strict;

use Entity;
use Entity::Address;
use Entity::Identifier;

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
        'address'   => Entity::Address->new(),
        'fax'       => undef,
        'id'        => Entity::Identifier->new(),
        'name'      => undef,
        'phone'     => undef,
    });
    
    if (defined($values)) {
        $self->init($values);    
    }

    return bless($self => $class);
}

##--------------------------------------------------------------------------
## METHOD is_null
##--------------------------------------------------------------------------
sub not_null {
    my ($self) = @_;
    return $self->get('id')->not_null();
}

1;