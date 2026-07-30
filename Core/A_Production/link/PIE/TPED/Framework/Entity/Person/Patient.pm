############################################################################
## CLASS Entity::Person::Patient
############################################################################
package Entity::Person::Patient;

use strict;

use EntityCollection;
use Entity::Address;
use Entity::CodedValue;
use Entity::Person;

##**************************************************************************
## GLOBAL VARIABLES
##**************************************************************************
our @ISA = ('Entity::Person');

##**************************************************************************
## CONSTRUCTOR
##**************************************************************************
sub new {
    my ($class, $values) = @_;
    
    my $self = $class->SUPER::new();
    $self->{'_properties'}->{'account'} = undef;
    $self->{'_properties'}->{'ethnicity'} = Entity::CodedValue->new();
    $self->{'_properties'}->{'family_history'} = EntityCollection->new();
    $self->{'_properties'}->{'medical_record_number'} = undef;
    $self->{'_properties'}->{'race'} = Entity::CodedValue->new();
    $self->{'_properties'}->{'social_history'} = EntityCollection->new();
    $self->{'_properties'}->{'ssn'} = undef;
    
    if (defined($values)) {
        $self->init($values);    
    }
        
    return bless($self => $class);
}

##**************************************************************************
## PUBLIC METHODS
##**************************************************************************
##--------------------------------------------------------------------------
## METHOD not_null
##--------------------------------------------------------------------------
sub not_null {
    my ($self) = @_;
    if (defined($self->get('id')) ||
        defined($self->first_name()) ||
        defined($self->last_name()) ||
        defined($self->get('medical_record_number'))) {        
        return 1;
    }
    return 0;
}

1;