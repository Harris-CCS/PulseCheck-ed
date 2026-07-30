#############################################################################
## PACKAGE CDA::DataType::AuthoringDevice
#############################################################################
package CDA::DataType::AuthoringDevice;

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
			['HL7::Vocabulary::EntityClass::EntityClassDevice', 'classCode', 0, 'DEV', undef, undef, 0],
			['HL7::Vocabulary::EntityDeterminer', 'determinerCode', 0, 'INSTANCE', undef, undef, 0],
		],
		'_children' => [
			['HL7::DataType::CS', 'realmCode', 0, -1],
			['CDA::DataType::InfrastructureRootTypeId', 'typeId', 0, 1],
			['HL7::DataType::II', 'templateId', 0, -1],
			['HL7::DataType::CE', 'code', 0, 1],
			['HL7::DataType::SC', 'manufacturerModelName', 0, 1],
			['HL7::DataType::SC', 'softwareName', 0, 1],
			['CDA::DataType::MaintainedEntity', 'asMaintainedEntity', 0, -1],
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
