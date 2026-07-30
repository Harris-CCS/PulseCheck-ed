#############################################################################
## PACKAGE CDA::DataType::Component2
#############################################################################
package CDA::DataType::Component2;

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
			['HL7::Vocabulary::ActRelationshipType::ActRelationshipHasComponent', 'typeCode', 0, 'COMP', undef, undef, 0],
			['HL7::DataType::BL', 'contextConductionInd', 0, 'true', undef, undef, 0],
		],
		'_children' => [
			['HL7::DataType::CS', 'realmCode', 0, -1],
			['CDA::DataType::InfrastructureRootTypeId', 'typeId', 0, 1],
			['HL7::DataType::II', 'templateId', 0, -1],
			['_choice', '_selectNonXMLBody', 1, 1],
		],
		_choices => {
			'_selectNonXMLBody' => [
				['CDA::DataType::NonXMLBody', 'nonXMLBody', , 0],
				['CDA::DataType::StructuredBody', 'structuredBody', , 0],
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
