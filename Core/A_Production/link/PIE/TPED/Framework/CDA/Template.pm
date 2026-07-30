############################################################################
## CLASS CDA::Template
############################################################################
package CDA::Template;

use PackageConfiguration;

##**************************************************************************
## GLOBAL VARIABLES
##**************************************************************************

##**************************************************************************
## STATIC VARIABLES
##**************************************************************************
my $_templates = {
    'C28 ED Nursing Notes' => {
        'ClinicalDocument' => [
            '1.3.6.1.4.1.19376.1.5.3.1.1.1',
            '1.3.6.1.4.1.19376.1.5.3.1.1.13.1.1',                
        ],
    },    
    'C28 ED Physician Notes' => {
        'ClinicalDocument' => [
            '1.3.6.1.4.1.19376.1.5.3.1.1.1',
            '1.3.6.1.4.1.19376.1.5.3.1.1.13.1.1',                
        ],
    },
    'C28 Triage Notes' => {
        'ClinicalDocument' => [
            '1.3.6.1.4.1.19376.1.5.3.1.1.1',
            '1.3.6.1.4.1.19376.1.5.3.1.1.13.1.1',                
        ],
    },
    'C32 CCD' => {
        'ClinicalDocument' => [
            '1.3.6.1.4.1.19376.1.5.3.1.1.1',
            '1.3.6.1.4.1.19376.1.5.3.1.1.13.1.1',                
        ],
    },        
};

my $_instance = {
    '1.3.6.1.4.1.19376.1.5.3.1.1.13.1.1' => {
        'authority' => 'IHE PCC',
        'conform'   => {
            'recordTarget' => {
                'patientRole' => {
                    'patient' => {
                        'languageCommunication' => {
                            'templateId' => [
                                '2.16.840.1.113883.3.88.11.83.2',
                                '1.3.6.1.4.1.19376.1.5.3.1.2.1',                
                            ],                        
                        }
                    }
                }
            },
            'component' => {
                'structuredBody' => {
                    'component' => {
                        'templateId' => {
                            'root' => [
                                ['HL7::DataType::UID', 'root', 1, '2.16.840.1.113883.10.20.1.13', undef, undef, 0],
                                ['HL7::DataType::UID', 'root', 1, '2.16.840.1.113883.10.20.1.9', undef, undef, 0],
                            ],
                        }                        
                    }
                }
            }
        }
    },
    '2.16.840.1.113883.10.20.1.13' => {
        'code' => {
            'code'              => ['HL7::DataType::UID', 'code', 1, '48768-6', undef, undef],
            'codeSystem'        => ['HL7::DataType::UID', 'codeSystem', 1, '2.16.840.1.113883.6.1', undef, undef],
            'codeSystemName'    => ['HL7::DataType::UID', 'codeSystemName', 0, 'LOINC', undef, undef],
            'displayName'       => ['HL7::DataType::UID', 'displayName', 0, 'Payment sources', undef, undef],
        }
    }
};

##**************************************************************************
## STATIC METHODS
##**************************************************************************
##--------------------------------------------------------------------------
## METHOD get_document_types
##--------------------------------------------------------------------------
sub get_document_types {
    if (not defined($_templates)) {
        init();
    }
    my @types = sort keys %{$_templates};
    return \@types;
}

##--------------------------------------------------------------------------
## METHOD get_templates
##--------------------------------------------------------------------------
sub get_templates {
    my ($class, $type) = @_;    
    return $_templates->{$type};
}

##--------------------------------------------------------------------------
## METHOD init
##--------------------------------------------------------------------------
sub init {   
    $_templates = {};
    my $configuration = PackageConfiguration->new(
        'file' => 'CDA_Template.xml');    
    my $package = $configuration->get('cda_template');
}

##**************************************************************************
## CONSTRUCTOR
##**************************************************************************
##--------------------------------------------------------------------------
## METHOD get_instance
##--------------------------------------------------------------------------
sub get_instance {
    my ($class, $type) = @_;
    if (not defined($_instance->{$type})) {
        $_instance->{$type} = bless(\$type => $class);
    }
    return $_instance->{$type};
}

##--------------------------------------------------------------------------
## METHOD conform
##--------------------------------------------------------------------------
sub conform {
    my ($self, $object) = @_;

    if ($object) {
        my @properties = @{$object->get_properties()};
        my @children = @{$object->get_children()};    
        
        for (my $i = 0; $i < @properties; $i++) {
            next if not defined($properties[$i]);
            
            my $name = $properties[$i]->[1];
            my $conform = $self->get_property($name);
            if ($conform) {
                $properties[$i] = $conform;
            }
        }
        for (my $i = 0; $i < @children; $i++) {
            next if not defined($children[$i]);
            
            my $name = $children[$i]->[1];
            my $conform = $self->get_child($name);
            if ($conform) {
                $children[$i] = $conform;
            }
        }
    }
}

##--------------------------------------------------------------------------
## METHOD get_type
##--------------------------------------------------------------------------
sub get_type {
    my ($self) = @_;
    return $$self;
}

##--------------------------------------------------------------------------
## METHOD get_property
##--------------------------------------------------------------------------
sub get_property {
    my ($self, $name) = @_;
    return $self->{'_properties'}->{$name};
}

##--------------------------------------------------------------------------
## METHOD get_child
##--------------------------------------------------------------------------
sub get_child {
    my ($self, $name) = @_;
    return $self->{'_children'}->{$name};
}

1;

__END__

=head1 ClinicalDocument Templates

=back

=item '2.16.840.1.113883.3.27.1776',    ## CDA R2

=item '2.16.840.1.113883.10.20.1',      ## CCD

=item '2.16.840.1.113883.10.20.3',      ## HL7 general headers

=item '2.16.840.1.113883.10.20.30',     ## HL7 CDA level 3

=item '2.16.840.1.113883.3.88.11.32.1', ## HITSP C32

=item '1.3.6.1.4.1.19376.1.5.3.1.1.1',  ## IHE PCC

=over