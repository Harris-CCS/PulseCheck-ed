#############################################################################
## PACKAGE HL7::DataType::QTY
##
## This class based on HL7::DataType::ANY (with extension)
## 
## The quantity data type is an abstract generalization for all data types (1) 
## whose value set has an order relation (less-or-equal) and (2) where 
## difference is defined in all of the data type's totally ordered value 
## subsets. The quantity type abstraction is needed in defining certain other 
## types, such as the interval and the probability distribution.  
#############################################################################
package HL7::DataType::QTY;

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
