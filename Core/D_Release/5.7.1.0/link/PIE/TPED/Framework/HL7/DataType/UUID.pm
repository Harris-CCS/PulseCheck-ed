#############################################################################
## PACKAGE HL7::DataType::UUID
##
## This class based on http://www.w3.org/2001/XMLSchema::String (with 
## restriction)
## 
## A DCE Universal Unique Identifier is a globally unique string consisting of 
## 5 groups of upper- or lower-case hexadecimal digits having 8, 4, 4, 4, and 
## 12 places respectively. UUIDs are assigned using Ethernet MAC addresses, 
## the point in time of creation and some random components. This mix is 
## believed to generate sufficiently unique identifiers without any 
## organizational policy for identifier assignment (in fact this piggy-backs 
## on the organization of MAC address assignment.)  
#############################################################################
package HL7::DataType::UUID;

use strict;

use HL7::DataType;

##***************************************************************************
## GLOBAL VARIABLES
##***************************************************************************
our @ISA = ('HL7::DataType');

##---------------------------------------------------------------------------
## CONSTRUCTOR
##---------------------------------------------------------------------------
sub new {
	my ($class, $name, $data, $serializer) = @_;

	my $self = {
		'_name' => $name,
		'_properties' => [],
		'_children' => [],
		_choices => {},
	};
	$self = bless ($self => $class);
	$self->set_serializer($serializer);
	$self->set_binding($data);

	return $self;
}


1;

__END__
