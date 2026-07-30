###########################################################################
## FILE HL7::Vocabulary::EntityNamePartQualifier
###########################################################################
use HL7::Vocabulary::Domain;

## ************************************************************************
## CLASS HL7::Vocabulary::EntityNamePartQualifier::PersonNamePartAffixTypes
## OID: 2.16.840.1.113883.11.10666
## abstDomain: V10666 (C-0-D15888-V10659-V10666-cpt) 
## ************************************************************************
package HL7::Vocabulary::EntityNamePartQualifier::PersonNamePartAffixTypes;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'AC' => 'Academic',
			'NB' => 'Nobility',
			'PR' => 'Professional',
			'VV' => 'Voorvoegsel',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::EntityNamePartQualifier::PersonNamePartChangeQualifier
## OID: 2.16.840.1.113883.11.10660
## abstDomain: V10660 (C-0-D15888-V10659-V10660-cpt) 
## ************************************************************************
package HL7::Vocabulary::EntityNamePartQualifier::PersonNamePartChangeQualifier;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'AD' => '',
			'BR' => 'Birth',
			'SP' => 'Spouse',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::EntityNamePartQualifier::PersonNamePartMiscQualifier
## OID: 2.16.840.1.113883.11.10671
## abstDomain: V10671 (C-0-D15888-V10659-V10671-cpt) 
## ************************************************************************
package HL7::Vocabulary::EntityNamePartQualifier::PersonNamePartMiscQualifier;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'CL' => 'Callme',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::EntityNamePartQualifier::OrganizationNamePartQualifier
## OID: 2.16.840.1.113883.11.15889
## abstDomain: V15889 (C-0-D15888-V15889-cpt) 
## ************************************************************************
package HL7::Vocabulary::EntityNamePartQualifier::OrganizationNamePartQualifier;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'LS' => 'Legal Status',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::EntityNamePartQualifier::PersonNamePartQualifier
## OID: 2.16.840.1.113883.11.10659
## abstDomain: V10659 (C-0-D15888-V10659-cpt) 
## ************************************************************************
package HL7::Vocabulary::EntityNamePartQualifier::PersonNamePartQualifier;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::EntityNamePartQualifier::PersonNamePartAffixTypes',
			'HL7::Vocabulary::EntityNamePartQualifier::PersonNamePartChangeQualifier',
			'HL7::Vocabulary::EntityNamePartQualifier::PersonNamePartMiscQualifier',
		],
		_concepts => {	
			'IN'    => 'Initial',
			'TITLE' => '',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::EntityNamePartQualifier
## OID: 2.16.840.1.113883.11.15888
## vocSet: D15888 (C-0-D15888-cpt) 
## ************************************************************************
package HL7::Vocabulary::EntityNamePartQualifier;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::EntityNamePartQualifier::OrganizationNamePartQualifier',
			'HL7::Vocabulary::EntityNamePartQualifier::PersonNamePartQualifier',
		],
		_concepts => {		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
__END__
