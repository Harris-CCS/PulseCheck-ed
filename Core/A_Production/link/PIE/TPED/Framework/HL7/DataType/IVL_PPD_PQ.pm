#############################################################################
## PACKAGE HL7::DataType::IVL_PPD_PQ
##
## This class based on HL7::DataType::SXCM_PPD_PQ (with extension)
#############################################################################
package HL7::DataType::IVL_PPD_PQ;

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
			['HL7::DataType::CS', 'unit', 0, undef, '1', undef, 0],
			['HL7::Vocabulary::ProbabilityDistributionType', 'distributionType', 0, undef, undef, undef, 0],
			['HL7::Vocabulary::SetOperator', 'operator', 0, undef, 'I', undef, 0],
		],
		'_children' => [
			['HL7::DataType::PQR', 'translation', 0, -1],
			['HL7::DataType::PQ', 'standardDeviation', 0, 1],
			['_choice', '_selectLow', 0, 1],
		],
		_choices => {
			'_selectLow' => [
				['HL7::DataType::IVXB_PPD_PQ', 'low', , 0],
				['_choice', '_selectWidth', , 0],
				['HL7::DataType::IVXB_PPD_PQ', 'high', , 0],
				['HL7::DataType::PPD_PQ', 'width', , 0],
				['HL7::DataType::IVXB_PPD_PQ', 'high', , 0],
				['HL7::DataType::PPD_PQ', 'center', , 0],
				['HL7::DataType::PPD_PQ', 'width', , 0],
			],
					'_selectWidth' => [
				['HL7::DataType::PPD_PQ', 'width', , 0],
				['HL7::DataType::IVXB_PPD_PQ', 'high', , 0],
			],
		},
	};
	$self = bless ($self => $class);
	$self->set_serializer($serializer);
	$self->set_binding($data);

	return $self;
}


1;

__END__
