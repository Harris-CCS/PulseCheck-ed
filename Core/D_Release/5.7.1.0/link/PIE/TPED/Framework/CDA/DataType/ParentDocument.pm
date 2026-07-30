#############################################################################
## PACKAGE CDA::DataType::ParentDocument
#############################################################################
package CDA::DataType::ParentDocument;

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
			['HL7::Vocabulary::ActClass::ActClinicalDocument', 'classCode', 0, 'DOCCLIN', undef, undef, 0],
			['HL7::Vocabulary::ActMood', 'moodCode', 0, 'EVN', undef, undef, 0],
		],
		'_children' => [
			['HL7::DataType::CS', 'realmCode', 0, -1],
			['CDA::DataType::InfrastructureRootTypeId', 'typeId', 0, 1],
			['HL7::DataType::II', 'templateId', 0, -1],
			['HL7::DataType::II', 'id', 1, -1],
			['HL7::DataType::CD', 'code', 0, 1],
			['HL7::DataType::ED', 'text', 0, 1],
			['HL7::DataType::II', 'setId', 0, 1],
			['HL7::DataType::INT', 'versionNumber', 0, 1],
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
