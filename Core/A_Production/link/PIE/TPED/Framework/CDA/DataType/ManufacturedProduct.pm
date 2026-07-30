#############################################################################
## PACKAGE CDA::DataType::ManufacturedProduct
#############################################################################
package CDA::DataType::ManufacturedProduct;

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
			['HL7::Vocabulary::RoleClass::RoleClassManufacturedProduct', 'classCode', 0, 'MANU', undef, undef, 0],
		],
		'_children' => [
			['HL7::DataType::CS', 'realmCode', 0, -1],
			['CDA::DataType::InfrastructureRootTypeId', 'typeId', 0, 1],
			['HL7::DataType::II', 'templateId', 0, -1],
			['HL7::DataType::II', 'id', 0, -1],
			['_choice', '_selectManufacturedLabeledDrug', 1, 1],
			['CDA::DataType::Organization', 'manufacturerOrganization', 0, 1],
		],
		_choices => {
			'_selectManufacturedLabeledDrug' => [
				['CDA::DataType::LabeledDrug', 'manufacturedLabeledDrug', , 0],
				['CDA::DataType::Material', 'manufacturedMaterial', , 0],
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
