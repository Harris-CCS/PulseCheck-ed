#############################################################################
## PACKAGE HL7::DataType::IVL_INT
##
## This class based on HL7::DataType::SXCM_INT (with extension)
#############################################################################
package HL7::DataType::IVL_INT;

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
			['HL7::Vocabulary::SetOperator', 'operator', 0, undef, 'I', undef, 0],
		],
		'_children' => [
			['_choice', '_selectLow', 0, 1],
		],
		_choices => {
			'_selectLow' => [
				['HL7::DataType::IVXB_INT', 'low', , 0],
				['_choice', '_selectWidth', , 0],
				['HL7::DataType::IVXB_INT', 'high', , 0],
				['HL7::DataType::INT', 'width', , 0],
				['HL7::DataType::IVXB_INT', 'high', , 0],
				['HL7::DataType::INT', 'center', , 0],
				['HL7::DataType::INT', 'width', , 0],
			],
			'_selectWidth' => [
				['HL7::DataType::INT', 'width', , 0],
				['HL7::DataType::IVXB_INT', 'high', , 0],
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
