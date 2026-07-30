#############################################################################
## PACKAGE CDA::DataType::AssignedAuthor
#############################################################################
package CDA::DataType::AssignedAuthor;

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
			['HL7::Vocabulary::RoleClass::RoleClassAssignedEntity', 'classCode', 0, 'ASSIGNED', undef, undef, 0],
		],
		'_children' => [
			['HL7::DataType::CS', 'realmCode', 0, -1],
			['CDA::DataType::InfrastructureRootTypeId', 'typeId', 0, 1],
			['HL7::DataType::II', 'templateId', 0, -1],
			['HL7::DataType::II', 'id', 1, -1],
			['HL7::DataType::CE', 'code', 0, 1],
			['HL7::DataType::AD', 'addr', 0, -1],
			['HL7::DataType::TEL', 'telecom', 0, -1],
			['_choice', '_selectAssignedPerson', 1, 1],
			['CDA::DataType::Organization', 'representedOrganization', 0, 1],
		],
		_choices => {
			'_selectAssignedPerson' => [
				['CDA::DataType::Person', 'assignedPerson', , 0],
				['CDA::DataType::AuthoringDevice', 'assignedAuthoringDevice', , 0],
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
