############################################################################
## CLASS Entity::CodedValue
############################################################################
package Entity::CodedValue;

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
        'authority'         => undef,
        'code'              => undef,
        'code_system'       => 'local', ## default code system
        'code_system_name'  => 'local', ## default code system name
        'display_name'      => undef,
        'version'           => undef,
    });
    
    if (defined($values)) {
        $self->init($values);    
    }
        
    return bless($self => $class);
}

##--------------------------------------------------------------------------
## METHOD not_null
##--------------------------------------------------------------------------
sub not_null {
    my ($self) = @_;
    
    if ($self->get('code') &&
        $self->get('code_system')) {        
        return 1;
    }
    return 0;
}

1;