#############################################################################
## PACKAGE CDA::DataType::EntryRelationship
#############################################################################
package CDA::DataType::EntryRelationship;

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
			['HL7::Vocabulary::ActRelationshipType::x_ActRelationshipEntryRelationship', 'typeCode', 1, undef, undef, undef, 0],
			['HL7::DataType::BL', 'inversionInd', 0, undef, undef, undef, 0],
			['HL7::DataType::BL', 'contextConductionInd', 0, undef, 'true', undef, 0],
			['HL7::DataType::BL', 'negationInd', 0, undef, undef, undef, 0],
		],
		'_children' => [
			['HL7::DataType::CS', 'realmCode', 0, -1],
			['CDA::DataType::InfrastructureRootTypeId', 'typeId', 0, 1],
			['HL7::DataType::II', 'templateId', 0, -1],
			['HL7::DataType::INT', 'sequenceNumber', 0, 1],
			['HL7::DataType::BL', 'seperatableInd', 0, 1],
			['_choice', '_selectAct', 1, 1],
		],
		_choices => {
			'_selectAct' => [
				['CDA::DataType::Act', 'act', , 0],
				['CDA::DataType::Encounter', 'encounter', , 0],
				['CDA::DataType::Observation', 'observation', , 0],
				['CDA::DataType::ObservationMedia', 'observationMedia', , 0],
				['CDA::DataType::Organizer', 'organizer', , 0],
				['CDA::DataType::Procedure', 'procedure', , 0],
				['CDA::DataType::RegionOfInterest', 'regionOfInterest', , 0],
				['CDA::DataType::SubstanceAdministration', 'substanceAdministration', , 0],
				['CDA::DataType::Supply', 'supply', , 0],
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
