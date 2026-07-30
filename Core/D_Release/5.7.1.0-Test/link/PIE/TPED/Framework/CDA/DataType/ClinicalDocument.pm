#############################################################################
## PACKAGE CDA::DataType::ClinicalDocument
#############################################################################
package CDA::DataType::ClinicalDocument;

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
			['HL7::Vocabulary::NullFlavor', 'nullFlavor', 0, undef, undef, undef, 1],
			['HL7::Vocabulary::ActClass::ActClinicalDocument', 'classCode', 0, 'DOCCLIN', undef, undef, 0],
			['HL7::Vocabulary::ActMood', 'moodCode', 0, 'EVN', undef, undef, 0],
		],
		'_children' => [
			['HL7::DataType::CS', 'realmCode', 0, -1],
			['CDA::DataType::InfrastructureRootTypeId', 'typeId', 1, 1],
			['HL7::DataType::II', 'templateId', 0, -1],
			['HL7::DataType::II', 'id', 1, 1],
			['HL7::DataType::CE', 'code', 1, 1],
			['HL7::DataType::ST', 'title', 0, 1],
			['HL7::DataType::TS', 'effectiveTime', 1, 1],
			['HL7::DataType::CE', 'confidentialityCode', 1, 1],
			['HL7::DataType::CS', 'languageCode', 0, 1],
			['HL7::DataType::II', 'setId', 0, 1],
			['HL7::DataType::INT', 'versionNumber', 0, 1],
			['HL7::DataType::TS', 'copyTime', 0, 1],
			['CDA::DataType::RecordTarget', 'recordTarget', 1, -1],
			['CDA::DataType::Author', 'author', 1, -1],
			['CDA::DataType::DataEnterer', 'dataEnterer', 0, 1],
			['CDA::DataType::Informant12', 'informant', 0, -1],
			['CDA::DataType::Custodian', 'custodian', 1, 1],
			['CDA::DataType::InformationRecipient', 'informationRecipient', 0, -1],
			['CDA::DataType::LegalAuthenticator', 'legalAuthenticator', 0, 1],
			['CDA::DataType::Authenticator', 'authenticator', 0, -1],
			['CDA::DataType::Participant1', 'participant', 0, -1],
			['CDA::DataType::InFulfillmentOf', 'inFulfillmentOf', 0, -1],
			['CDA::DataType::DocumentationOf', 'documentationOf', 0, -1],
			['CDA::DataType::RelatedDocument', 'relatedDocument', 0, -1],
			['CDA::DataType::Authorization', 'authorization', 0, -1],
			['CDA::DataType::Component1', 'componentOf', 0, 1],
			['CDA::DataType::Component2', 'component', 1, 1],
		],
		_choices => {},
	};
	$self = bless ($self => $class);
	$self->set_serializer($serializer);
	$self->set_binding($data);

	return $self;
}

sub serialize {
	my ($self) = @_;
    if (not defined($self->{'_serializer'})) {
        die __PACKAGE__."::render: serializer not defined";
    }
    return $self->{'_serializer'}->serialize($self, 'urn:hl7-org:v3');
}

1;

__END__
