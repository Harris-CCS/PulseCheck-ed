###########################################################################
## FILE HL7::Vocabulary::EntityNameUse
###########################################################################
use HL7::Vocabulary::Domain;

## ************************************************************************
## CLASS HL7::Vocabulary::EntityNameUse::OrganizationNameUse
## OID: 2.16.840.1.113883.11.15914
## abstDomain: V15914 (C-0-D15913-V15914-cpt) 
## ************************************************************************
package HL7::Vocabulary::EntityNameUse::OrganizationNameUse;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::EntityNameSearchUse',
			'HL7::Vocabulary::EntityNameUse::NameRepresentationUse',
		],
		_concepts => {	
			'C' => 'License',
			'L' => 'Legal',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::EntityNameUse::PersonNameUse
## OID: 2.16.840.1.113883.11.200
## abstDomain: V200 (C-0-D15913-V200-cpt) 
## ************************************************************************
package HL7::Vocabulary::EntityNameUse::PersonNameUse;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::EntityNameSearchUse',
			'HL7::Vocabulary::NamePseudonymUse',
			'HL7::Vocabulary::EntityNameUse::NameRepresentationUse',
		],
		_concepts => {	
			'A'    => 'Artist/Stage',
			'ASGN' => '',
			'C'    => 'License',
			'I'    => 'Indigenous/Tribal',
			'L'    => 'Legal',
			'R'    => 'Religious',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::EntityNameUse::NameRepresentationUse
## OID: 2.16.840.1.113883.11.17860
## abstDomain: V17860 (C-0-D10637-V17860-cpt) 
## ************************************************************************
package HL7::Vocabulary::EntityNameUse::NameRepresentationUse;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'ABC' => 'Alphabetic',
			'IDE' => 'Ideographic',
			'SYL' => 'Syllabic',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::EntityNameUse
## OID: 2.16.840.1.113883.11.15913
## vocSet: D15913 (C-0-D15913-cpt) 
## ************************************************************************
package HL7::Vocabulary::EntityNameUse;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::EntityNameSearchUse',
			'HL7::Vocabulary::EntityNameUse::NameRepresentationUse',
			'HL7::Vocabulary::EntityNameUse::OrganizationNameUse',
			'HL7::Vocabulary::EntityNameUse::PersonNameUse',
		],
		_concepts => {	
			'C' => 'License',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
__END__
