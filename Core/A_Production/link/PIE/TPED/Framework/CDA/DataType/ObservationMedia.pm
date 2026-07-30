#############################################################################
## PACKAGE CDA::DataType::ObservationMedia
#############################################################################
package CDA::DataType::ObservationMedia;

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
			['http://www.w3.org/2001/XMLSchema::ID', 'ID', 0, undef, undef, undef, 0],
			['HL7::Vocabulary::NullFlavor', 'nullFlavor', 0, undef, undef, undef, 0],
			['HL7::Vocabulary::ActClass::ActClassObservation', 'classCode', 1, undef, undef, undef, 0],
			['HL7::Vocabulary::ActMood', 'moodCode', 1, undef, undef, undef, 0],
		],
		'_children' => [
			['HL7::DataType::CS', 'realmCode', 0, -1],
			['CDA::DataType::InfrastructureRootTypeId', 'typeId', 0, 1],
			['HL7::DataType::II', 'templateId', 0, -1],
			['HL7::DataType::II', 'id', 0, -1],
			['HL7::DataType::CS', 'languageCode', 0, 1],
			['HL7::DataType::ED', 'value', 1, 1],
			['CDA::DataType::Subject', 'subject', 0, 1],
			['CDA::DataType::Specimen', 'specimen', 0, -1],
			['CDA::DataType::Performer2', 'performer', 0, -1],
			['CDA::DataType::Author', 'author', 0, -1],
			['CDA::DataType::Informant12', 'informant', 0, -1],
			['CDA::DataType::Participant2', 'participant', 0, -1],
			['CDA::DataType::EntryRelationship', 'entryRelationship', 0, -1],
			['CDA::DataType::Reference', 'reference', 0, -1],
			['CDA::DataType::Precondition', 'precondition', 0, -1],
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
