#############################################################################
## PACKAGE CDA::DataType::RelatedEntity
#############################################################################
package CDA::DataType::RelatedEntity;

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
			['HL7::Vocabulary::RoleClass::RoleClassMutualRelationship', 'classCode', 1, undef, undef, undef, 0],
		],
		'_children' => [
			['HL7::DataType::CS', 'realmCode', 0, -1],
			['CDA::DataType::InfrastructureRootTypeId', 'typeId', 0, 1],
			['HL7::DataType::II', 'templateId', 0, -1],
			['HL7::DataType::CE', 'code', 0, 1],
			['HL7::DataType::AD', 'addr', 0, -1],
			['HL7::DataType::TEL', 'telecom', 0, -1],
			['HL7::DataType::IVL_TS', 'effectiveTime', 0, 1],
			['CDA::DataType::Person', 'relatedPerson', 0, 1],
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
