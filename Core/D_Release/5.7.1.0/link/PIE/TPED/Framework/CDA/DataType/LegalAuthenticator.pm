#############################################################################
## PACKAGE CDA::DataType::LegalAuthenticator
#############################################################################
package CDA::DataType::LegalAuthenticator;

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
			['HL7::Vocabulary::ParticipationType', 'typeCode', 0, 'LA', undef, undef, 0],
			['HL7::Vocabulary::ContextControl', 'contextControlCode', 0, 'OP', undef, undef, 0],
		],
		'_children' => [
			['HL7::DataType::CS', 'realmCode', 0, -1],
			['CDA::DataType::InfrastructureRootTypeId', 'typeId', 0, 1],
			['HL7::DataType::II', 'templateId', 0, -1],
			['HL7::DataType::TS', 'time', 1, 1],
			['HL7::DataType::CS', 'signatureCode', 1, 1],
			['CDA::DataType::AssignedEntity', 'assignedEntity', 1, 1],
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
