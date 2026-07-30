###########################################################################
## FILE HL7::Vocabulary::RoleClass
###########################################################################
use HL7::Vocabulary::Domain;

## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::RoleClassContact
## OID: 2.16.840.1.113883.11.12205
## specDomain: V12205 
## (C-0-D11555-V13940-V19313-V19316-V10416-V14006-V11595-V12205-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::RoleClassContact;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'CON'  => 'Contact',
			'ECON' => 'Emergency Contact',
			'NOK'  => 'Next Of Kin',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::RoleClassAssignedEntity
## OID: 2.16.840.1.113883.11.11595
## specDomain: V11595 
## (C-0-D11555-V13940-V19313-V19316-V10416-V14006-V11595-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::RoleClassAssignedEntity;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::RoleClass::RoleClassContact',
		],
		_concepts => {	
			'ASSIGNED' => 'Assigned Entity',
			'COMPAR'   => '',
			'SGNOFF'   => 'Signing Authority Or Officer',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::RoleClassAgent
## OID: 2.16.840.1.113883.11.14006
## specDomain: V14006 (C-0-D11555-V13940-V19313-V19316-V10416-V14006-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::RoleClassAgent;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::RoleClass::RoleClassAssignedEntity',
		],
		_concepts => {	
			'AGNT'  => 'Agent',
			'GUARD' => 'Guardian',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::RoleClassEmployee
## OID: 2.16.840.1.113883.11.11569
## specDomain: V11569 (C-0-D11555-V13940-V19313-V19316-V10416-V11569-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::RoleClassEmployee;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'EMP' => 'Employee',
			'MIL' => 'Military Person',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::RoleClassInvestigationSubject
## OID: 2.16.840.1.113883.11.19677
## specDomain: V19587 (C-0-D11555-V13940-V19313-V19316-V10416-V19587-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::RoleClassInvestigationSubject;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'INVSBJ'  => 'Investigation Subject',
			'CASESBJ' => 'Case Subject',
			'RESBJ'   => 'Research Subject',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::RoleClassRelationshipFormal
## OID: 2.16.840.1.113883.11.10416
## abstDomain: V10416 (C-0-D11555-V13940-V19313-V19316-V10416-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::RoleClassRelationshipFormal;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::RoleClass::LicensedEntityRole',
			'HL7::Vocabulary::RoleClass::RoleClassAgent',
			'HL7::Vocabulary::RoleClass::RoleClassEmployee',
			'HL7::Vocabulary::RoleClass::RoleClassInvestigationSubject',
		],
		_concepts => {	
			'CIT'     => 'Citizen',
			'COVPTY'  => 'Covered Party',
			'CRINV'   => 'Clinical Research Investigator',
			'CRSPNSR' => 'Clinical Research Sponsor',
			'GUAR'    => 'Guarantor',
			'PAT'     => 'Patient',
			'PAYEE'   => 'Payee',
			'PAYOR'   => 'Invoice Payor',
			'POLHOLD' => 'Policy Holder',
			'QUAL'    => 'Qualified Entity',
			'SPNSR'   => 'Sponsor',
			'STD'     => 'Student',
			'UNDWRT'  => 'Underwriter',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::RoleClassDistributedMaterial
## OID: 2.16.840.1.113883.11.10418
## specDomain: V10418 (C-0-D11555-V13940-V19313-V19105-V10418-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::RoleClassDistributedMaterial;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'DST' => 'Distributed Material',
			'RET' => 'Retailed Material',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::RoleClassManufacturedProduct
## OID: 2.16.840.1.113883.11.11580
## specDomain: V11580 (C-0-D11555-V13940-V19313-V19105-V11580-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::RoleClassManufacturedProduct;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'MANU' => 'Manufactured Product',
			'THER' => 'Therapeutic Agent',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::RoleClassServiceDeliveryLocation
## OID: 2.16.840.1.113883.11.16927
## specDomain: V16927 (C-0-D11555-V13940-V19313-V19105-V16927-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::RoleClassServiceDeliveryLocation;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'SDLOC'  => 'Service Delivery Location',
			'DSDLOC' => 'Dedicated Service Delivery Location',
			'ISDLOC' => 'Incidental Service Delivery Location',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::RoleClassInactiveIngredient
## OID: 2.16.840.1.113883.11.19089
## specDomain: V19089 (C-0-D11555-V13940-V10429-V10430-V19089-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::RoleClassInactiveIngredient;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'IACT' => 'Inactive Ingredient',
			'COLR' => 'Color Additive',
			'FLVR' => 'Flavor Additive',
			'PRSV' => 'Preservative',
			'STBL' => 'Stabilizer',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::RoleClassMutualRelationship
## OID: 2.16.840.1.113883.11.19316
## abstDomain: V19316 (C-0-D11555-V13940-V19313-V19316-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::RoleClassMutualRelationship;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::RoleClass::RoleClassRelationshipFormal',
		],
		_concepts => {	
			'CAREGIVER' => '',
			'PRS'       => 'Personal Relationship',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::RoleClassPassive
## OID: 2.16.840.1.113883.11.19105
## abstDomain: V19105 (C-0-D11555-V13940-V19313-V19105-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::RoleClassPassive;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::RoleClass::RoleClassDistributedMaterial',
			'HL7::Vocabulary::RoleClass::RoleClassManufacturedProduct',
			'HL7::Vocabulary::RoleClass::RoleClassServiceDeliveryLocation',
		],
		_concepts => {	
			'ACCESS'   => 'Access',
			'BIRTHPL'  => 'Birthplace',
			'EXPR'     => 'Exposed Entity',
			'HLD'      => 'Held Entity',
			'HLTHCHRT' => 'Health Chart',
			'IDENT'    => 'Identified Entity',
			'MNT'      => 'Maintained Entity',
			'OWN'      => 'Owned Entity',
			'RGPR'     => 'Regulated Product',
			'TERR'     => 'Territory Of Authority',
			'WRTE'     => 'Warranted Product',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::RoleClassIsSpeciesEntity
## OID: 2.16.840.1.113883.11.10441
## specDomain: V10441 (C-0-D11555-V13940-V10428-V10441-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::RoleClassIsSpeciesEntity;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'GEN'  => 'Has Generalization',
			'GRIC' => 'Has Generic',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::RoleClassIngredientEntity
## OID: 2.16.840.1.113883.11.10430
## specDomain: V10430 (C-0-D11555-V13940-V10429-V10430-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::RoleClassIngredientEntity;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::RoleClass::RoleClassInactiveIngredient',
		],
		_concepts => {	
			'INGR' => 'Ingredient',
			'ACTI' => 'Active Ingredient',
			'ACTM' => 'Active Moiety',
			'ADTV' => 'Additive',
			'BASE' => 'Base',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::RoleClassLocatedEntity
## OID: 2.16.840.1.113883.11.16815
## specDomain: V16815 (C-0-D11555-V13940-V10429-V16815-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::RoleClassLocatedEntity;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'LOCE' => 'Located Entity',
			'STOR' => 'Stored Entity',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::RoleClassSpecimen
## OID: 2.16.840.1.113883.11.11591
## specDomain: V11591 (C-0-D11555-V13940-V10429-V11591-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::RoleClassSpecimen;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'SPEC' => 'Specimen',
			'ALQT' => 'Aliquot',
			'ISLT' => 'Isolate',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::LicensedEntityRole
## OID: 2.16.840.1.113883.11.16773
## specDomain: V16773 (C-0-D11555-V13940-V16930-V16773-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::LicensedEntityRole;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'LIC'  => 'Licensed Entity',
			'NOT'  => 'Notary Public',
			'PROV' => 'Healthcare Provider',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::RoleClassAssociative
## OID: 2.16.840.1.113883.11.19313
## abstDomain: V19313 (C-0-D11555-V13940-V19313-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::RoleClassAssociative;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::RoleClass::RoleClassMutualRelationship',
			'HL7::Vocabulary::RoleClass::RoleClassPassive',
		],
		_concepts => {		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::RoleClassOntological
## OID: 2.16.840.1.113883.11.10428
## abstDomain: V10428 (C-0-D11555-V13940-V10428-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::RoleClassOntological;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::RoleClass::RoleClassIsSpeciesEntity',
		],
		_concepts => {	
			'INST' => 'Instance',
			'SUBS' => 'Subsumer',
			'SUBY' => 'Subsumed By',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::RoleClassPartitive
## OID: 2.16.840.1.113883.11.10429
## abstDomain: V10429 (C-0-D11555-V13940-V10429-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::RoleClassPartitive;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::RoleClass::RoleClassIngredientEntity',
			'HL7::Vocabulary::RoleClass::RoleClassLocatedEntity',
			'HL7::Vocabulary::RoleClass::RoleClassSpecimen',
		],
		_concepts => {	
			'CONT' => 'Content',
			'MBR'  => 'Member',
			'PART' => 'Part',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::x_DocumentEntrySubject
## OID: 2.16.840.1.113883.11.19367
## abstDomain: V19367 (C-0-D11555-V13940-V19367-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::x_DocumentEntrySubject;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'SPEC' => 'Specimen',
			'PAT'  => 'Patient',
			'PRS'  => 'Personal Relationship',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::x_DocumentSubject
## OID: 2.16.840.1.113883.11.19368
## abstDomain: V19368 (C-0-D11555-V13940-V19368-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::x_DocumentSubject;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'PAT' => 'Patient',
			'PRS' => 'Personal Relationship',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::x_InformationRecipientRole
## OID: 2.16.840.1.113883.11.16772
## abstDomain: V16772 (C-0-D11555-V13940-V16772-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::x_InformationRecipientRole;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'ASSIGNED' => 'Assigned Entity',
			'HLTHCHRT' => 'Health Chart',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::x_RoleClassAccommodationRequestor
## OID: 2.16.840.1.113883.11.19382
## abstDomain: V19382 (C-0-D11555-V13940-V19382-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::x_RoleClassAccommodationRequestor;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'AGNT' => 'Agent',
			'PAT'  => 'Patient',
			'PROV' => 'Healthcare Provider',
			'PRS'  => 'Personal Relationship',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::x_RoleClassCoverage
## OID: 2.16.840.1.113883.11.14008
## abstDomain: V14008 (C-0-D11555-V13940-V14008-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::x_RoleClassCoverage;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'COVPTY'  => 'Covered Party',
			'POLHOLD' => 'Policy Holder',
			'SPNSR'   => 'Sponsor',
			'UNDWRT'  => 'Underwriter',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::x_RoleClassCoverageInvoice
## OID: 2.16.840.1.113883.11.14013
## abstDomain: V14013 (C-0-D11555-V13940-V14013-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::x_RoleClassCoverageInvoice;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'PAYEE' => 'Payee',
			'PAYOR' => 'Invoice Payor',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::x_RoleClassCredentialedEntity
## OID: 2.16.840.1.113883.11.16930
## abstDomain: V16930 (C-0-D11555-V13940-V16930-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::x_RoleClassCredentialedEntity;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::RoleClass::LicensedEntityRole',
		],
		_concepts => {	
			'ASSIGNED' => 'Assigned Entity',
			'QUAL'     => 'Qualified Entity',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::x_RoleClassPayeePolicyRelationship
## OID: 2.16.840.1.113883.11.19395
## abstDomain: V19395 (C-0-D11555-V13940-V19395-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::x_RoleClassPayeePolicyRelationship;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'COVPTY'  => 'Covered Party',
			'GUAR'    => 'Guarantor',
			'POLHOLD' => 'Policy Holder',
			'PROV'    => '',
			'PRS'     => 'Personal Relationship',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass::RoleClassRoot
## OID: 2.16.840.1.113883.11.13940
## specDomain: V13940 (C-0-D11555-V13940-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass::RoleClassRoot;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::RoleClass::RoleClassAssociative',
			'HL7::Vocabulary::RoleClass::RoleClassOntological',
			'HL7::Vocabulary::RoleClass::RoleClassPartitive',
			'HL7::Vocabulary::RoleClass::x_DocumentEntrySubject',
			'HL7::Vocabulary::RoleClass::x_DocumentSubject',
			'HL7::Vocabulary::RoleClass::x_InformationRecipientRole',
			'HL7::Vocabulary::RoleClass::x_RoleClassAccommodationRequestor',
			'HL7::Vocabulary::RoleClass::x_RoleClassCoverage',
			'HL7::Vocabulary::RoleClass::x_RoleClassCoverageInvoice',
			'HL7::Vocabulary::RoleClass::x_RoleClassCredentialedEntity',
			'HL7::Vocabulary::RoleClass::x_RoleClassPayeePolicyRelationship',
		],
		_concepts => {	
			'ROL' => 'Role',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::RoleClass
## OID: 2.16.840.1.113883.11.11555
## vocSet: D11555 (C-0-D11555-cpt) 
## ************************************************************************
package HL7::Vocabulary::RoleClass;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::RoleClass::RoleClassRoot',
		],
		_concepts => {		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
__END__
