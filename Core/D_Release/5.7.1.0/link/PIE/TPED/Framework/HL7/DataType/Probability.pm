#############################################################################
## PACKAGE HL7::DataType::Probability
##
## This class based on http://www.w3.org/2001/XMLSchema::Double (with 
## restriction)
## 
## The probability assigned to the value, a decimal number between 0 (very 
## uncertain) and 1 (certain).  
#############################################################################
package HL7::DataType::Probability;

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
