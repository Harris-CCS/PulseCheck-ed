#############################################################################
## PACKAGE HL7::DataType::RTO
##
## This class based on HL7::DataType::RTO_QTY_QTY (with extension)
## 
## A quantity constructed as the quotient of a numerator quantity divided by a 
## denominator quantity. Common factors in the numerator and denominator are 
## not automatically cancelled out. RTO supports titers (e.g., "1:128") and 
## other quantities produced by laboratories that truly represent ratios. 
## Ratios are not simply "structured numerics", particularly blood pressure 
## measurements (e.g. "120/60") are not ratios. In many cases REAL should be 
## used instead of RTO.  
#############################################################################
package HL7::DataType::RTO;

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
		'_children' => [
			['HL7::DataType::QTY', 'numerator', 1, 1],
			['HL7::DataType::QTY', 'denominator', 1, 1],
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
