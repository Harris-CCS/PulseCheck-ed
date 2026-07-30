#############################################################################
## PACKAGE CDA::DataType::Observation
#############################################################################
package CDA::DataType::Observation;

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
			['HL7::Vocabulary::ActClass::ActClassObservation', 'classCode', 1, undef, undef, undef, 0],
			['HL7::Vocabulary::ActMood::x_ActMoodDocumentObservation', 'moodCode', 1, undef, undef, undef, 0],
			['HL7::DataType::BL', 'negationInd', 0, undef, undef, undef, 0],
		],
		'_children' => [
			['HL7::DataType::CS', 'realmCode', 0, -1],
			['CDA::DataType::InfrastructureRootTypeId', 'typeId', 0, 1],
			['HL7::DataType::II', 'templateId', 0, -1],
			['HL7::DataType::II', 'id', 0, -1],
			['HL7::DataType::CD', 'code', 1, 1],
			['HL7::DataType::ST', 'derivationExpr', 0, 1],
			['HL7::DataType::ED', 'text', 0, 1],
			['HL7::DataType::CS', 'statusCode', 0, 1],
			['HL7::DataType::IVL_TS', 'effectiveTime', 0, 1],
			['HL7::DataType::CE', 'priorityCode', 0, 1],
			['HL7::DataType::IVL_INT', 'repeatNumber', 0, 1],
			['HL7::DataType::CS', 'languageCode', 0, 1],
			['HL7::DataType::ANY', 'value', 0, -1],
			['HL7::DataType::CE', 'interpretationCode', 0, -1],
			['HL7::DataType::CE', 'methodCode', 0, -1],
			['HL7::DataType::CD', 'targetSiteCode', 0, -1],
			['CDA::DataType::Subject', 'subject', 0, 1],
			['CDA::DataType::Specimen', 'specimen', 0, -1],
			['CDA::DataType::Performer2', 'performer', 0, -1],
			['CDA::DataType::Author', 'author', 0, -1],
			['CDA::DataType::Informant12', 'informant', 0, -1],
			['CDA::DataType::Participant2', 'participant', 0, -1],
			['CDA::DataType::EntryRelationship', 'entryRelationship', 0, -1],
			['CDA::DataType::Reference', 'reference', 0, -1],
			['CDA::DataType::Precondition', 'precondition', 0, -1],
			['CDA::DataType::ReferenceRange', 'referenceRange', 0, -1],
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
