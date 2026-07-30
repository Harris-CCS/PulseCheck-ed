#############################################################################
## FILE HL7::DataType::INT
#############################################################################
##***************************************************************************
## PACKAGE HL7::DataType::INT
##
## This class based on http://www.w3.org/2001/XMLSchema::Integer (with 
## restriction)
## 
## Integer numbers (-1,0,1,2, 100, 3398129, etc.) are precise numbers that are 
## results of counting and enumerating. Integer numbers are discrete, the set 
## of integers is infinite but countable. No arbitrary limit is imposed on the 
## range of integer numbers. Two NULL flavors are defined for the positive and 
## negative infinity.  
##***************************************************************************
package HL7::DataType::INT;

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

##***************************************************************************
## PACKAGE HL7::DataType::INT
##
## This class based on HL7::DataType::QTY (with extension)
## 
## Integer numbers (-1,0,1,2, 100, 3398129, etc.) are precise numbers that are 
## results of counting and enumerating. Integer numbers are discrete, the set 
## of integers is infinite but countable. No arbitrary limit is imposed on the 
## range of integer numbers. Two NULL flavors are defined for the positive and 
## negative infinity.  
##***************************************************************************
package HL7::DataType::INT;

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
			['HL7::DataType::INT', 'value', 0, undef, undef, undef, 0],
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
