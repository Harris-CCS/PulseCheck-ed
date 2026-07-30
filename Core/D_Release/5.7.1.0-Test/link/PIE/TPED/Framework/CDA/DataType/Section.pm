#############################################################################
## PACKAGE CDA::DataType::Section
#############################################################################
package CDA::DataType::Section;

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
			['HL7::Vocabulary::ActClass', 'classCode', 0, 'DOCSECT', undef, undef, 0],
			['HL7::Vocabulary::ActMood', 'moodCode', 0, 'EVN', undef, undef, 0],
		],
		'_children' => [
			['HL7::DataType::CS', 'realmCode', 0, -1],
			['CDA::DataType::InfrastructureRootTypeId', 'typeId', 0, 1],
			['HL7::DataType::II', 'templateId', 0, -1],
			['HL7::DataType::II', 'id', 0, 1],
			['HL7::DataType::CE', 'code', 0, 1],
			['HL7::DataType::ST', 'title', 0, 1],
			['CDA::DataType::StrucDoc::Text', 'text', 0, 1],
			['HL7::DataType::CE', 'confidentialityCode', 0, 1],
			['HL7::DataType::CS', 'languageCode', 0, 1],
			['CDA::DataType::Subject', 'subject', 0, 1],
			['CDA::DataType::Author', 'author', 0, -1],
			['CDA::DataType::Informant12', 'informant', 0, -1],
			['CDA::DataType::Entry', 'entry', 0, -1],
			['CDA::DataType::Component5', 'component', 0, -1],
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
