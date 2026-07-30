#############################################################################
## PACKAGE CDA::DataType::Guardian
#############################################################################
package CDA::DataType::Guardian;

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
			['HL7::Vocabulary::RoleClass', 'classCode', 0, 'GUARD', undef, undef, 0],
		],
		'_children' => [
			['HL7::DataType::CS', 'realmCode', 0, -1],
			['CDA::DataType::InfrastructureRootTypeId', 'typeId', 0, 1],
			['HL7::DataType::II', 'templateId', 0, -1],
			['HL7::DataType::II', 'id', 0, -1],
			['HL7::DataType::CE', 'code', 0, 1],
			['HL7::DataType::AD', 'addr', 0, -1],
			['HL7::DataType::TEL', 'telecom', 0, -1],
			['_choice', '_selectGuardianPerson', 1, 1],
		],
		_choices => {
			'_selectGuardianPerson' => [
				['CDA::DataType::Person', 'guardianPerson', , 0],
				['CDA::DataType::Organization', 'guardianOrganization', , 0],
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
