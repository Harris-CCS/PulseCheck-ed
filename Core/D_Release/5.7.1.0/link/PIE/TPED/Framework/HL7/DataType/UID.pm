#############################################################################
## PACKAGE HL7::DataType::UID
##
## A unique identifier string is a character string which identifies an object 
## in a globally unique and timeless manner. The allowable formats and values 
## and procedures of this data type are strictly controlled by HL7. At this 
## time, user-assigned identifiers may be certain character representations of 
## ISO Object Identifiers (OID) and DCE Universally Unique Identifiers (UUID). 
## HL7 also reserves the right to assign other forms of UIDs, such as mnemonic 
## identifiers for code systems.  
#############################################################################
package HL7::DataType::UID;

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
