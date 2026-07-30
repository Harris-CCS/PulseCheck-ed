#############################################################################
## PACKAGE HL7::DataType::RTO_QTY_QTY
##
## This class based on HL7::DataType::QTY (with extension)
#############################################################################
package HL7::DataType::RTO_QTY_QTY;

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
