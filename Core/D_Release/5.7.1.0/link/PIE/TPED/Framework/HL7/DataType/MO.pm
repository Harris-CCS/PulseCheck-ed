#############################################################################
## PACKAGE HL7::DataType::MO
##
## This class based on HL7::DataType::QTY (with extension)
## 
## A monetary amount is a quantity expressing the amount of money in some 
## currency. Currencies are the units in which monetary amounts are 
## denominated in different economic regions. While the monetary amount is a 
## single kind of quantity (money) the exchange rates between the different 
## units are variable. This is the principle difference between physical 
## quantity and monetary amounts, and the reason why currency units are not 
## physical units.  
#############################################################################
package HL7::DataType::MO;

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
			['HL7::DataType::REAL', 'value', 0, undef, undef, undef, 0],
			['HL7::DataType::CS', 'currency', 0, undef, undef, undef, 0],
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
