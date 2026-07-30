############################################################################
## CLASS TPED::Framework::AbstractDocumentFactory
############################################################################
package TPED::Framework::AbstractDocumentFactory;

############################################################################
## IMPORTS
############################################################################
use strict;
use TPED::Framework::AbstractTerminologyServices;
use TPED::Utilities::ClassLoader;

############################################################################
## GLOBAL VARIABLES
############################################################################
our $VERSION = '1.0';

############################################################################
## LOCAL VARIABLES
############################################################################
my $instance;

############################################################################
## CONSTRUCTOR
############################################################################
sub get_instance {
    my ($class, %args) = @_;
    
    if (not defined($instance)) {
        my $configuration = $args{'configuration'};
        init ($configuration);
    }
    
    return $instance;
}

############################################################################
## METHODS
############################################################################
##--------------------------------------------------------------------------
## METHOD create_clinical_document
##--------------------------------------------------------------------------
sub create_clinical_document;

##--------------------------------------------------------------------------
## METHOD init
##--------------------------------------------------------------------------
sub init {
    my ($configuration) = @_;

    my $concrete = $configuration->get('documentFactoryClass');
    unless (defined($instance) && $instance->isa($concrete)) {
        load_class($concrete);
        $instance = $concrete->new(
            'cts' => TPED::Framework::AbstractTerminologyServices->get_instance(
                    'configuration' => $configuration));
    }
    $instance->init();
}

1;

__END__

=item 1. create_clinical_document

=item 2. init