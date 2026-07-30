###########################################################################
## FILE HL7::Vocabulary::AddressPartType
###########################################################################
use HL7::Vocabulary::Domain;

## ************************************************************************
## CLASS HL7::Vocabulary::AddressPartType::BuildingNumber
## OID: 2.16.840.1.113883.11.10649
## specDomain: V10649 (C-0-D10642-V14822-V10649-cpt) 
## ************************************************************************
package HL7::Vocabulary::AddressPartType::BuildingNumber;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'BNR' => 'Building Number',
			'BNN' => 'Building Number Numeric',
			'BNS' => '',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::AddressPartType::StreetName
## OID: 2.16.840.1.113883.11.10648
## specDomain: V10648 (C-0-D10642-V14822-V10648-cpt) 
## ************************************************************************
package HL7::Vocabulary::AddressPartType::StreetName;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'STR'   => 'Street Name',
			'STB'   => 'Street Name Base',
			'STTYP' => 'Street Type',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::AddressPartType::AdditionalLocator
## OID: 2.16.840.1.113883.11.10651
## specDomain: V10651 (C-0-D10642-V10651-cpt) 
## ************************************************************************
package HL7::Vocabulary::AddressPartType::AdditionalLocator;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'ADL'  => 'Additional Locator',
			'UNID' => 'Unit Identifier',
			'UNIT' => 'Unit Designator',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::AddressPartType::DeliveryAddressLine
## OID: 2.16.840.1.113883.11.17887
## specDomain: V17887 (C-0-D10642-V17887-cpt) 
## ************************************************************************
package HL7::Vocabulary::AddressPartType::DeliveryAddressLine;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'DAL'    => 'Delivery Address Line',
			'DINST'  => 'Delivery Installation Type',
			'DINSTA' => 'Delivery Installation Area',
			'DINSTQ' => 'Delivery Installation Qualifier',
			'DMOD'   => 'Delivery Mode',
			'DMODID' => '',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::AddressPartType::StreetAddressLine
## OID: 2.16.840.1.113883.11.14822
## specDomain: V14822 (C-0-D10642-V14822-cpt) 
## ************************************************************************
package HL7::Vocabulary::AddressPartType::StreetAddressLine;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::AddressPartType::BuildingNumber',
			'HL7::Vocabulary::AddressPartType::StreetName',
		],
		_concepts => {	
			'SAL' => 'Street Address Line',
			'DIR' => 'Direction',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::AddressPartType
## OID: 2.16.840.1.113883.11.10642
## vocSet: D10642 (C-0-D10642-cpt) 
## ************************************************************************
package HL7::Vocabulary::AddressPartType;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::AddressPartType::AdditionalLocator',
			'HL7::Vocabulary::AddressPartType::DeliveryAddressLine',
			'HL7::Vocabulary::AddressPartType::StreetAddressLine',
		],
		_concepts => {	
			'CAR' => 'Care Of',
			'CEN' => 'Census Tract',
			'CNT' => 'Country',
			'CPA' => 'County Or Parish',
			'CTY' => 'Municipality',
			'DEL' => 'Delimiter',
			'POB' => '',
			'PRE' => 'Precinct',
			'STA' => 'State Or Province',
			'ZIP' => 'Postal Code',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
__END__
