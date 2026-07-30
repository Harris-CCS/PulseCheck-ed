#############################################################################
## PACKAGE HL7::DataType::BN
##
## This class based on HL7::DataType::ANYNonNull (with extension)
## 
## The BooleanNonNull type is used where a Boolean cannot have a null value. A 
## Boolean value can be either true or false.  
#############################################################################
package HL7::DataType::BN;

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
			['HL7::Vocabulary::NullFlavor', 'nullFlavor', 0, undef, undef, undef, 1],
			['HL7::DataType::BL', 'value', 0, undef, undef, undef, 0],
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
