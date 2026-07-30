#############################################################################
## PACKAGE CDA::DataType::EncompassingEncounter
#############################################################################
package CDA::DataType::EncompassingEncounter;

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
			['HL7::Vocabulary::ActClass', 'classCode', 0, 'ENC', undef, undef, 0],
			['HL7::Vocabulary::ActMood', 'moodCode', 0, 'EVN', undef, undef, 0],
		],
		'_children' => [
			['HL7::DataType::CS', 'realmCode', 0, -1],
			['CDA::DataType::InfrastructureRootTypeId', 'typeId', 0, 1],
			['HL7::DataType::II', 'templateId', 0, -1],
			['HL7::DataType::II', 'id', 0, -1],
			['HL7::DataType::CE', 'code', 0, 1],
			['HL7::DataType::IVL_TS', 'effectiveTime', 1, 1],
			['HL7::DataType::CE', 'dischargeDispositionCode', 0, 1],
			['CDA::DataType::ResponsibleParty', 'responsibleParty', 0, 1],
			['CDA::DataType::EncounterParticipant', 'encounterParticipant', 0, -1],
			['CDA::DataType::Location', 'location', 0, 1],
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
