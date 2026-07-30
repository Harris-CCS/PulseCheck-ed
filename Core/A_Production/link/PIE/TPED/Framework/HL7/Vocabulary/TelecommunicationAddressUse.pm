###########################################################################
## FILE HL7::Vocabulary::TelecommunicationAddressUse
###########################################################################
use HL7::Vocabulary::Domain;

## ************************************************************************
## CLASS HL7::Vocabulary::TelecommunicationAddressUse::HomeAddressUse
## OID: 2.16.840.1.113883.11.10628
## specDomain: V10628 (C-0-D201-V190-V10628-cpt) 
## ************************************************************************
package HL7::Vocabulary::TelecommunicationAddressUse::HomeAddressUse;
{
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [],
		_concepts => {	
			'H'  => 'Home Address',
			'HP' => 'Primary Home',
			'HV' => 'Vacation Home',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}

## ************************************************************************
## CLASS HL7::Vocabulary::TelecommunicationAddressUse::WorkPlaceAddressUse
## OID: 2.16.840.1.113883.11.190
## abstDomain: V190 (C-0-D201-V190-cpt) 
## ************************************************************************
package HL7::Vocabulary::TelecommunicationAddressUse::WorkPlaceAddressUse;
{
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [],
		_concepts => {	
			'WP' => 'Primary Work',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}

## ************************************************************************
## CLASS HL7::Vocabulary::TelecommunicationAddressUse::AddressUse
## OID: 2.16.840.1.113883.11.190
## abstDomain: V190 (C-0-D201-V190-cpt) 
## ************************************************************************
package HL7::Vocabulary::TelecommunicationAddressUse::AddressUse;
{
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::TelecommunicationAddressUse::HomeAddressUse',
			'HL7::Vocabulary::TelecommunicationAddressUse::WorkPlaceAddressUse',
		],
		_concepts => {	
			'BAD' => '',
			'TMP' => 'Temporary Address',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::TelecommunicationAddressUse
## OID: 2.16.840.1.113883.11.201
## vocSet: D201 (C-0-D201-cpt) 
## ************************************************************************
package HL7::Vocabulary::TelecommunicationAddressUse;
{
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::TelecommunicationAddressUse::AddressUse',
		],
		_concepts => {	
			'AS' => 'Answering Service',
			'EC' => 'Emergency Contact',
			'MC' => 'Mobile Contact',
			'PG' => 'Pager',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
__END__
