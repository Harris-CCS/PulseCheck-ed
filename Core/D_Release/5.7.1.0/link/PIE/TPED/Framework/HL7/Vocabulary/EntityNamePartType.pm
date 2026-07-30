###########################################################################
## FILE HL7::Vocabulary::EntityNamePartType
###########################################################################
use HL7::Vocabulary::Domain;

## ************************************************************************
## CLASS HL7::Vocabulary::EntityNamePartType::x_OrganizationNamePartType
## OID: 2.16.840.1.113883.11.15881
## abstDomain: V15881 (C-0-D15880-V15881-cpt) 
## ************************************************************************
package HL7::Vocabulary::EntityNamePartType::x_OrganizationNamePartType;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'DEL' => 'Delimiter',
			'PFX' => 'Prefix',
			'SFX' => 'Suffix',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::EntityNamePartType::x_PersonNamePartType
## OID: 2.16.840.1.113883.11.10653
## abstDomain: V10653 (C-0-D15880-V10653-cpt) 
## ************************************************************************
package HL7::Vocabulary::EntityNamePartType::x_PersonNamePartType;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'DEL' => 'Delimiter',
			'FAM' => 'Family',
			'GIV' => 'Given',
			'PFX' => 'Prefix',
			'SFX' => 'Suffix',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::EntityNamePartType
## OID: 2.16.840.1.113883.11.15880
## vocSet: D15880 (C-0-D15880-cpt) 
## ************************************************************************
package HL7::Vocabulary::EntityNamePartType;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::EntityNamePartType::x_OrganizationNamePartType',
			'HL7::Vocabulary::EntityNamePartType::x_PersonNamePartType',
		],
		_concepts => {	
			'DEL' => 'Delimiter',
			'FAM' => 'Family',
			'GIV' => 'Given',
			'PFX' => 'Prefix',
			'SFX' => 'Suffix',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
__END__
