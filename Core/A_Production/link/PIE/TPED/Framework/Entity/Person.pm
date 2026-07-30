############################################################################
## CLASS Entity::Person
############################################################################
package Entity::Person;

use strict;

use Entity;
use Entity::Address;
use Entity::CodedValue;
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
        'id'        => Entity::Identifier->new(),
        'name'      => Entity->new ({
            'prefix'    => undef,
            'first'     => undef,
            'middle'    => undef,
            'last'      => undef,
            'suffix'    => undef,
        }),
        'gender'        => Entity::CodedValue->new(),
        'date_of_birth' => undef,
        'address'       => Entity::Address->new(),
        'home_phone'    => undef,
        'work_phone'    => undef,
        'fax'           => undef,
        'email'         => undef,
    });
    
    if (defined($values)) {
        $self->init($values);
    }
    
    return bless($self => $class);
}

##**************************************************************************
## PUBLIC METHODS
##**************************************************************************
## convenient accessors
sub first_name { $_[0]->get('name')->get('first') }

sub middle_name { $_[0]->get('name')->get('middle') }

sub last_name { $_[0]->get('name')->get('last') }

sub prefix { $_[0]->get('name')->get('prefix') }

sub suffix { $_[0]->get('name')->get('suffix') }

##--------------------------------------------------------------------------
## METHOD not_null
##--------------------------------------------------------------------------
sub not_null {
    my ($self) = @_;
    if (defined($self->get('id')) ||
        defined($self->first_name()) ||
        defined($self->last_name())) {        
        return 1;
    }
    return 0;
}

1;