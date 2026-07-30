#############################################################################
## PACKAGE HL7::DataType::OID
##
## This class based on http://www.w3.org/2001/XMLSchema::String (with 
## restriction)
## 
## A globally unique string representing an ISO Object Identifier (OID) in a 
## form that consists only of non-negative numbers with no leading zeros and 
## dots (e.g., "2.16.840.1.113883.3.1"). According to ISO, OIDs are paths in a 
## tree structure, with the left-most number representing the root and the 
## right-most number representing a leaf.  
#############################################################################
package HL7::DataType::OID;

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
