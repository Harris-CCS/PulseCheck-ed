###########################################################################
## FILE HL7::Vocabulary::EntityClass
###########################################################################
use HL7::Vocabulary::Domain;

## ************************************************************************
## CLASS HL7::Vocabulary::EntityClass::EntityClassContainer
## OID: 2.16.840.1.113883.11.11622
## specDomain: V11622 (C-0-D10882-V13922-V10883-V13934-V11622-cpt) 
## ************************************************************************
package HL7::Vocabulary::EntityClass::EntityClassContainer;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'CONT' => 'Container',
			'HOLD' => 'Holder',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::EntityClass::EntityClassDevice
## OID: 2.16.840.1.113883.11.11623
## specDomain: V11623 (C-0-D10882-V13922-V10883-V13934-V11623-cpt) 
## ************************************************************************
package HL7::Vocabulary::EntityClass::EntityClassDevice;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'DEV'   => 'Device',
			'CER'   => 'Certificate Representation',
			'MODDV' => 'Imaging Modality',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::EntityClass::EntityClassNonPersonLivingSubject
## OID: 2.16.840.1.113883.11.11621
## specDomain: V11621 (C-0-D10882-V13922-V10884-V11621-cpt) 
## ************************************************************************
package HL7::Vocabulary::EntityClass::EntityClassNonPersonLivingSubject;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'NLIV' => 'Non-Person Living Subject',
			'ANM'  => 'Animal',
			'MIC'  => 'Microorganism',
			'PLNT' => 'Plant',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::EntityClass::EntityClassManufacturedMaterial
## OID: 2.16.840.1.113883.11.13934
## specDomain: V13934 (C-0-D10882-V13922-V10883-V13934-cpt) 
## ************************************************************************
package HL7::Vocabulary::EntityClass::EntityClassManufacturedMaterial;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::EntityClass::EntityClassContainer',
			'HL7::Vocabulary::EntityClass::EntityClassDevice',
		],
		_concepts => {	
			'MMAT' => 'Manufactured Material',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::EntityClass::State
## OID: 2.16.840.1.113883.11.19455
## specDomain: V19455 (C-0-D10882-V19463-V10889-V19455-cpt) 
## ************************************************************************
package HL7::Vocabulary::EntityClass::State;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'STATE' => 'State',
			'NAT'   => 'Nation',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::EntityClass::EntityClassLivingSubject
## OID: 2.16.840.1.113883.11.10884
## specDomain: V10884 (C-0-D10882-V13922-V10884-cpt) 
## ************************************************************************
package HL7::Vocabulary::EntityClass::EntityClassLivingSubject;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::EntityClass::EntityClassNonPersonLivingSubject',
		],
		_concepts => {	
			'LIV' => 'Living Subject',
			'PSN' => 'Person',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::EntityClass::EntityClassMaterial
## OID: 2.16.840.1.113883.11.10883
## specDomain: V10883 (C-0-D10882-V13922-V10883-cpt) 
## ************************************************************************
package HL7::Vocabulary::EntityClass::EntityClassMaterial;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::EntityClass::EntityClassManufacturedMaterial',
		],
		_concepts => {	
			'MAT'  => 'Material',
			'CHEM' => 'Chemical Substance',
			'FOOD' => 'Food',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::EntityClass::EntityClassPlace
## OID: 2.16.840.1.113883.11.10892
## specDomain: V10892 (C-0-D10882-V13922-V10892-cpt) 
## ************************************************************************
package HL7::Vocabulary::EntityClass::EntityClassPlace;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'PLC'      => 'Place',
			'CITY'     => 'City Or Town',
			'COUNTRY'  => 'Country',
			'COUNTY'   => 'County Or Parish',
			'PROVINCE' => 'State Or Province',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::EntityClass::EntityClassOrganization
## OID: 2.16.840.1.113883.11.10889
## specDomain: V10889 (C-0-D10882-V19463-V10889-cpt) 
## ************************************************************************
package HL7::Vocabulary::EntityClass::EntityClassOrganization;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::EntityClass::State',
		],
		_concepts => {	
			'ORG' => 'Organization',
			'PUB' => 'Public Institution',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::EntityClass::EntityClassRoot
## OID: 2.16.840.1.113883.11.13922
## specDomain: V13922 (C-0-D10882-V13922-cpt) 
## ************************************************************************
package HL7::Vocabulary::EntityClass::EntityClassRoot;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::EntityClass::EntityClassLivingSubject',
			'HL7::Vocabulary::EntityClass::EntityClassMaterial',
			'HL7::Vocabulary::EntityClass::EntityClassOrganization',
			'HL7::Vocabulary::EntityClass::EntityClassPlace',
		],
		_concepts => {	
			'ENT'  => 'Entity',
			'HCE'  => 'Health Chart Entity',
			'RGRP' => 'Group',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::EntityClass::x_EntityClassDocumentReceiving
## OID: 2.16.840.1.113883.11.19462
## abstDomain: V19462 (C-0-D10882-V19462-cpt) 
## ************************************************************************
package HL7::Vocabulary::EntityClass::x_EntityClassDocumentReceiving;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::EntityClass::EntityClassOrganization',
		],
		_concepts => {	
			'HCE' => 'Health Chart Entity',
			'PSN' => 'Person',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::EntityClass::x_EntityClassPersonOrOrgReceiving
## OID: 2.16.840.1.113883.11.19463
## abstDomain: V19463 (C-0-D10882-V19463-cpt) 
## ************************************************************************
package HL7::Vocabulary::EntityClass::x_EntityClassPersonOrOrgReceiving;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::EntityClass::EntityClassOrganization',
		],
		_concepts => {	
			'PSN' => 'Person',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::EntityClass
## OID: 2.16.840.1.113883.11.10882
## vocSet: D10882 (C-0-D10882-cpt) 
## ************************************************************************
package HL7::Vocabulary::EntityClass;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::EntityClass::EntityClassRoot',
			'HL7::Vocabulary::EntityClass::x_EntityClassDocumentReceiving',
			'HL7::Vocabulary::EntityClass::x_EntityClassPersonOrOrgReceiving',
		],
		_concepts => {		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
__END__
