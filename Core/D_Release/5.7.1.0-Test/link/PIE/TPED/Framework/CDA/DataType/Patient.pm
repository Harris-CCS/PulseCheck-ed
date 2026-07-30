#############################################################################
## PACKAGE CDA::DataType::Patient
#############################################################################
package CDA::DataType::Patient;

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
			['HL7::Vocabulary::EntityClass', 'classCode', 0, 'PSN', undef, undef, 0],
			['HL7::Vocabulary::EntityDeterminer', 'determinerCode', 0, 'INSTANCE', undef, undef, 0],
		],
		'_children' => [
			['HL7::DataType::CS', 'realmCode', 0, -1],
			['CDA::DataType::InfrastructureRootTypeId', 'typeId', 0, 1],
			['HL7::DataType::II', 'templateId', 0, -1],
			['HL7::DataType::II', 'id', 0, 1],
			['HL7::DataType::PN', 'name', 0, -1],
			['HL7::DataType::CE', 'administrativeGenderCode', 0, 1],
			['HL7::DataType::TS', 'birthTime', 0, 1],
			['HL7::DataType::CE', 'maritalStatusCode', 0, 1],
			['HL7::DataType::CE', 'religiousAffiliationCode', 0, 1],
			['HL7::DataType::CE', 'raceCode', 0, 1],
			['HL7::DataType::CE', 'ethnicGroupCode', 0, 1],
			['CDA::DataType::Guardian', 'guardian', 0, -1],
			['CDA::DataType::Birthplace', 'birthplace', 0, 1],
			['CDA::DataType::LanguageCommunication', 'languageCommunication', 0, -1],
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
