###########################################################################
## FILE HL7::Vocabulary::PostalAddressUse
###########################################################################
use HL7::Vocabulary::Domain;

## ************************************************************************
## CLASS HL7::Vocabulary::PostalAddressUse
## OID: 2.16.840.1.113883.11.10637
## vocSet: D10637 (C-0-D10637-cpt) 
## ************************************************************************
package HL7::Vocabulary::PostalAddressUse;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::TelecommunicationAddressUse::AddressUse',
			'HL7::Vocabulary::EntityNameUse::NameRepresentationUse',
		],
		_concepts => {	
			'PHYS' => 'Physical Visit Address',
			'PST'  => 'Postal Address',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
__END__
