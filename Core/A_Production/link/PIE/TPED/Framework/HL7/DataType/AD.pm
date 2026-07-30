#############################################################################
## PACKAGE HL7::DataType::AD
##
## This class based on HL7::DataType::ANY (with extension)
## 
## Mailing and home or office addresses. A sequence of address parts, such as 
## street or post office Box, city, postal code, country, etc.  
#############################################################################
package HL7::DataType::AD;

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
			['HL7::Vocabulary::PostalAddressUse', 'use', 0, undef, undef, undef, 0],
			['HL7::DataType::BL', 'isNotOrdered', 0, undef, undef, undef, 0],
		],
		'_children' => [
			['_choice', '_selectDelimiter', 0, -1],
			['HL7::DataType::SXCM_TS', 'useablePeriod', 0, -1],
		],
		_choices => {
			'_selectDelimiter' => [
				['HL7::DataType::ADXP::Delimiter', 'delimiter', , 0],
				['HL7::DataType::ADXP::Country', 'country', , 0],
				['HL7::DataType::ADXP::State', 'state', , 0],
				['HL7::DataType::ADXP::County', 'county', , 0],
				['HL7::DataType::ADXP::City', 'city', , 0],
				['HL7::DataType::ADXP::PostalCode', 'postalCode', , 0],
				['HL7::DataType::ADXP::StreetAddressLine', 'streetAddressLine', , 0],
				['HL7::DataType::ADXP::HouseNumber', 'houseNumber', , 0],
				['HL7::DataType::ADXP::HouseNumberNumeric', 'houseNumberNumeric', , 0],
				['HL7::DataType::ADXP::Direction', 'direction', , 0],
				['HL7::DataType::ADXP::StreetName', 'streetName', , 0],
				['HL7::DataType::ADXP::StreetNameBase', 'streetNameBase', , 0],
				['HL7::DataType::ADXP::StreetNameType', 'streetNameType', , 0],
				['HL7::DataType::ADXP::AdditionalLocator', 'additionalLocator', , 0],
				['HL7::DataType::ADXP::UnitID', 'unitID', , 0],
				['HL7::DataType::ADXP::UnitType', 'unitType', , 0],
				['HL7::DataType::ADXP::CareOf', 'careOf', , 0],
				['HL7::DataType::ADXP::CensusTract', 'censusTract', , 0],
				['HL7::DataType::ADXP::DeliveryAddressLine', 'deliveryAddressLine', , 0],
				['HL7::DataType::ADXP::DeliveryInstallationType', 'deliveryInstallationType', , 0],
				['HL7::DataType::ADXP::DeliveryInstallationArea', 'deliveryInstallationArea', , 0],
				['HL7::DataType::ADXP::DeliveryInstallationQualifier', 'deliveryInstallationQualifier', , 0],
				['HL7::DataType::ADXP::DeliveryMode', 'deliveryMode', , 0],
				['HL7::DataType::ADXP::DeliveryModeIdentifier', 'deliveryModeIdentifier', , 0],
				['HL7::DataType::ADXP::BuildingNumberSuffix', 'buildingNumberSuffix', , 0],
				['HL7::DataType::ADXP::PostBox', 'postBox', , 0],
				['HL7::DataType::ADXP::Precinct', 'precinct', , 0],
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
