############################################################################
## CLASS Entity::Visit
############################################################################
package Entity::Visit;

use strict;
use Entity;
use EntityCollection;
use Entity::CodedValue;
use Entity::Organization;
use Entity::Person::Provider;
use Entity::Person::Patient;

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
        'advance_directives'  => EntityCollection->new(),
        'id'                  => Entity::Identifier->new(),
        'reason_for_visit'    => Entity::CodedValue->new(),
        'reason_for_referral' => Entity::CodedValue->new(),
        'medications'         => EntityCollection->new(),
        'mode_of_arrival'     => Entity::CodedValue->new(),
        'orders'              => EntityCollection->new(),
        'organization'        => Entity::Organization->new(),
        'patient'             => Entity::Person::Patient->new(),
        'physical_exams'      => EntityCollection->new(),
        'attending_doctor'    => Entity::Person::Provider->new(),
        'resident_doctor'     => Entity::Person::Provider->new(),
        'extender_doctor'     => Entity::Person::Provider->new(),
        'charge_nurse'        => Entity::Person::Provider->new(),         
        'primary_nurse'       => Entity::Person::Provider->new(),         
        'triage'              => Entity->new({
                'time'        => undef,
                'nurse'       => Entity::Person::Provider->new(),
            }),
        'vital_signs'         => EntityCollection->new(),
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
    if ($self->get('id')->not_null() &&
        $self->get('organization')->not_null()) {
        return 0;
    }
    return 1;
}

1;