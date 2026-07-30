#############################################################################
## PACKAGE HL7::DataType::SXCM_PPD_TS
##
## This class based on HL7::DataType::PPD_TS (with extension)
#############################################################################
package HL7::DataType::SXCM_PPD_TS;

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
			['HL7::DataType::TS', 'value', 0, undef, undef, undef, 0],
			['HL7::Vocabulary::ProbabilityDistributionType', 'distributionType', 0, undef, undef, undef, 0],
			['HL7::Vocabulary::SetOperator', 'operator', 0, undef, 'I', undef, 0],
		],
		'_children' => [
			['HL7::DataType::PQ', 'standardDeviation', 0, 1],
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
