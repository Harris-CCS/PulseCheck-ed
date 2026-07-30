############################################################################
## CLASS Entity::Device
############################################################################
package Entity::Device;

use strict;

use Entity;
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
        'id'            => Entity::Identifier->new(),
        'product'       => undef,
        'manufacturer'  => undef,
        'software'      => undef,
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
    return $self->get('id')->not_null() ||
        $self->get('product') ||
        $self->get('manufacturer') ||
        $self->get('software');
}

1;