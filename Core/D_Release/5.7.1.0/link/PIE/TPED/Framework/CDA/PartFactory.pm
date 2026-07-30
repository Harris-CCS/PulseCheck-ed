############################################################################
## CLASS CDA::PartFactory
############################################################################
package CDA::PartFactory;

use strict;

use HL7::DataType;
use HL7::DataBinding;
use Utilities::ClassLoader;
use CDA::DataSerializer;
use CDA::DataType::ClinicalDocument;

##**************************************************************************
## GLOBAL VARIABLES
##**************************************************************************

##**************************************************************************
## LOCAL VARIABLES
##**************************************************************************
my $definitions;
my $verbose;
my $instance;

##**************************************************************************
## PUBLIC METHODS
##**************************************************************************
##--------------------------------------------------------------------------
## METHOD get_instance
##--------------------------------------------------------------------------
sub get_instance {
    my ($class) = @_;
    
    if (not defined($instance)) {
        $instance = bless ({
            '_serializer'   => new CDA::DataSerializer(),
        } => $class);
    }
    
    return $instance;
}

##--------------------------------------------------------------------------
## METHOD create
##--------------------------------------------------------------------------
sub create {
    my ($self, $type, $name, $data) = @_;
    if (my $class = Utilities::ClassLoader->not_loaded($type)) {
        Utilities::ClassLoader->load($class);
    }
    my $part = $type->new($name, $data, $self->{'_serializer'});
    return $part;
}

##--------------------------------------------------------------------------
## METHOD verbose
##--------------------------------------------------------------------------
sub verbose : lvalue { $verbose }

1;