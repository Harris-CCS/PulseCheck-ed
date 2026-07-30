#############################################################################
## PACKAGE HL7::DataType::II
##
## This class based on HL7::DataType::ANY (with extension)
## 
## An identifier that uniquely identifies a thing or object. Examples are 
## object identifier for HL7 RIM objects, medical record number, order id, 
## service catalog item id, Vehicle Identification Number (VIN), etc. Instance 
## identifiers are defined based on ISO object identifiers.  A root component 
## is required or else the II value is NULL.  
#############################################################################
package HL7::DataType::II;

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
		'_properties' => [
			['HL7::Vocabulary::NullFlavor', 'nullFlavor', 0, undef, undef, undef, 0],
			['HL7::DataType::UID', 'root', 0, undef, undef, undef, 0],
			['HL7::DataType::ST', 'extension', 0, undef, undef, undef, 0],
			['HL7::DataType::ST', 'assigningAuthorityName', 0, undef, undef, undef, 0],
			['HL7::DataType::BL', 'displayable', 0, undef, undef, undef, 0],
		],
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
