############################################################################
## CLASS HL7::DataType
############################################################################
package HL7::DataType;

use strict;

##**************************************************************************
## GLOBAL VARIABLES
##**************************************************************************

##**************************************************************************
## OPERATORS
##**************************************************************************
use overload q("") => 'serialize';

##**************************************************************************
## PUBLIC METHODS
##**************************************************************************
##--------------------------------------------------------------------------
## METHOD mixed
##--------------------------------------------------------------------------
sub mixed {1}

##--------------------------------------------------------------------------
## METHOD get_children
##--------------------------------------------------------------------------
sub get_children {
    my ($self) = @_;
    return $self->{'_children'};
}

##--------------------------------------------------------------------------
## METHOD get_properties
##--------------------------------------------------------------------------
sub get_properties {
    my ($self) = @_;
    return $self->{'_properties'};
}

##--------------------------------------------------------------------------
## METHOD nullable
##--------------------------------------------------------------------------
sub nullable {
    my ($self) = @_;
    foreach my $definition (@{$self->{'_properties'}}) {
        my (undef, $name, undef, undef, undef, undef, $prohibited) = @$definition;
        if ($name eq 'nullFlavor') {
            return (not $prohibited) if ($name eq 'nullFlavor');
        }
    }
    return 1;
}

##--------------------------------------------------------------------------
## METHOD set_binding
##--------------------------------------------------------------------------
sub set_binding {
    my ($self, $binding) = @_;
    if (defined($binding) && (not $binding->isa('HL7::DataBinding'))) {
        die __PACKAGE__."::set_binding: not a HL7::DataBinding object";
    }
    $self->{'_binding'} = $binding;
}

##--------------------------------------------------------------------------
## METHOD set_serializer
##--------------------------------------------------------------------------
sub set_serializer {
    my ($self, $serializer) = @_;
    $self->{'_serializer'} = $serializer;
}

##--------------------------------------------------------------------------
## METHOD serialize
##--------------------------------------------------------------------------
sub serialize {
    my ($self) = @_;
    if (not defined($self->{'_serializer'})) {
        die __PACKAGE__."::render: serializer not defined";
    }
    return $self->{'_serializer'}->serialize($self);
}

1;

__END__

=head1 NAME

HL7::DataType

=head1 DESCRIPTION

DataType is the base class of all HL7 and CDA data types. As an abstract class,
DataType does not provide a constructor, which will be defined in its
subclasses.

The subclasses shall construct instance in the following structure:

sub new {
    my ($class, %args) = @_;
    
    my $self = {
        _name => args{'Name'},
        _properties => [
            ## next attribute conforms to CONF-1, the value is fixed to be 'FIXED_VALUE'
            [ $HL7::Vocabulary::Domain{DomainA}, 'attributeName1', 1, 'FIXED_VALUE', 'CONF-1'],
            [ $HL7::Vocabulary::Domain{DomainB}, 'attributeName2', 0],
            ...
        ],        
        _children => [
            [ 'HL7::DataType::TypeA', 'tag1', 0, -1 ],
            [ 'HL7::DataType::TypeB', 'tag2', 0, 1, undef, 1 ], ## prohibited
            [ 'HL7::DataType::TypeC', 'tag3', 1, 1, 'CONF-2' ], ## conform to CONF-2           
            [ '_choice', '_choice0', 0, 1 ],
            ...
        ],
        _choice => {
            '_choice0' => [
                ['HL7::DataType::TypeC', 'tag4', undef, 0],
                ['HL7::DataType::TypeD', 'tag5', 'CONF-3', 0], ## conform to CONF-3
            ],
            ...
        }
    };
    
    return bless ($self => $class);
}

DataType provides the capability of rendering the bound data content using the
serializer. CDA type uses CDA::Dataserializer instance to output XML content.

The subclasses may override the inherited methods like mixed() if needed.

=head1 OVERLOADED OPERATORS

=over

=item operator ""

The overloaded string operator allows a data type object to render output in the
context of a string without explicit invoking $object->render().

=back

=head1 PUBLIC METHODS

=over

=item $object->mixed

The method will return true value (1) if the data type allows mixed content of
plain text as child, e.g.,:

<tag>
    text content ...
    <childTag1/>
    <childTag2/>
    ...
</tag>

=item $object->nullable

The method will return true value (1) if the data type allows to set the
nullFlavor attribute.

=item $object->render

=item $object->set_binding ($binding_object)

=item $object->set_serializer ($serializer)

=back