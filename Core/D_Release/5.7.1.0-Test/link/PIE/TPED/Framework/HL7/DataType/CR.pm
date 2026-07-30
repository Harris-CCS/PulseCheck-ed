#############################################################################
## PACKAGE HL7::DataType::CR
##
## This class based on HL7::DataType::ANY (with extension)
## 
## A concept qualifier code with optionally named role. Both qualifier role 
## and value codes must be defined by the coding system. For example, if 
## SNOMED RT defines a concept "leg", a role relation "has-laterality", and 
## another concept "left", the concept role relation allows to add the 
## qualifier "has-laterality: left" to a primary code "leg" to construct the 
## meaning "left leg".  A value component is required or else the code role is 
## NULL.  
#############################################################################
package HL7::DataType::CR;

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
			['HL7::DataType::BN', 'inverted', 0, undef, 'false', undef, 0],
		],
		'_children' => [
			['HL7::DataType::CV', 'name', 0, 1],
			['HL7::DataType::CD', 'value', 0, 1],
		],
		_choices => {},
	};
	$self = bless ($self => $class);
	$self->set_serializer($serializer);
	$self->set_binding($data);

	return $self;
}


1;

__END__
