#############################################################################
## PACKAGE CDA::DataType::ObservationRange
#############################################################################
package CDA::DataType::ObservationRange;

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
			['HL7::Vocabulary::ActClass::ActClassObservation', 'classCode', 0, undef, 'OBS', undef, 0],
			['HL7::Vocabulary::ActMood', 'moodCode', 0, 'EVN.CRT', undef, undef, 0],
		],
		'_children' => [
			['HL7::DataType::CS', 'realmCode', 0, -1],
			['CDA::DataType::InfrastructureRootTypeId', 'typeId', 0, 1],
			['HL7::DataType::II', 'templateId', 0, -1],
			['HL7::DataType::CD', 'code', 0, 1],
			['HL7::DataType::ED', 'text', 0, 1],
			['HL7::DataType::ANY', 'value', 0, 1],
			['HL7::DataType::CE', 'interpretationCode', 0, 1],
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
