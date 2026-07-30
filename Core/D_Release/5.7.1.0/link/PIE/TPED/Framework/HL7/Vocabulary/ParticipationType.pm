###########################################################################
## FILE HL7::Vocabulary::ParticipationType
###########################################################################
use HL7::Vocabulary::Domain;

## ************************************************************************
## CLASS HL7::Vocabulary::ParticipationType::ParticipationTargetDevice
## OID: 2.16.840.1.113883.11.10298
## specDomain: V10298 (C-0-D10901-V10286-V10298-cpt) 
## ************************************************************************
package HL7::Vocabulary::ParticipationType::ParticipationTargetDevice;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'DEV' => 'Device',
			'NRD' => 'Non-Reuseable Device',
			'RDV' => 'Reusable Device',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ParticipationType::ParticipationTargetSubject
## OID: 2.16.840.1.113883.11.19584
## specDomain: V19584 (C-0-D10901-V10286-V19584-cpt) 
## ************************************************************************
package HL7::Vocabulary::ParticipationType::ParticipationTargetSubject;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'SBJ' => 'Subject',
			'SPC' => 'Specimen',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ParticipationType::ParticipationAncillary
## OID: 2.16.840.1.113883.11.10247
## abstDomain: V10247 (C-0-D10901-V10247-cpt) 
## ************************************************************************
package HL7::Vocabulary::ParticipationType::ParticipationAncillary;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'ADM'     => 'Admitter',
			'ATND'    => 'Attender',
			'CALLBCK' => '',
			'CON'     => 'Consultant',
			'DIS'     => 'Discharger',
			'ESC'     => 'Escort',
			'REF'     => 'Referrer',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ParticipationType::ParticipationIndirectTarget
## OID: 2.16.840.1.113883.11.19032
## specDomain: V19032 (C-0-D10901-V19032-cpt) 
## ************************************************************************
package HL7::Vocabulary::ParticipationType::ParticipationIndirectTarget;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'IND' => 'Indirect Target',
			'BEN' => 'Beneficiary',
			'COV' => 'Coverage Target',
			'HLD' => 'Holder',
			'RCT' => 'Record Target',
			'RCV' => 'Receiver',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ParticipationType::ParticipationInformationGenerator
## OID: 2.16.840.1.113883.11.10251
## abstDomain: V10251 (C-0-D10901-V10251-cpt) 
## ************************************************************************
package HL7::Vocabulary::ParticipationType::ParticipationInformationGenerator;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'AUT' => 'Author (Originator)',
			'ENT' => 'Data Entry Person',
			'INF' => 'Informant',
			'WIT' => 'Witness',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ParticipationType::ParticipationInformationRecipient
## OID: 2.16.840.1.113883.11.10263
## specDomain: V10263 (C-0-D10901-V10263-cpt) 
## ************************************************************************
package HL7::Vocabulary::ParticipationType::ParticipationInformationRecipient;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'IRCP' => '',
			'NOT'  => 'Ugent Notification Contact',
			'PRCP' => 'Primary Information Recipient',
			'REFB' => 'Referred By',
			'REFT' => 'Referred To',
			'TRC'  => 'Tracker',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ParticipationType::ParticipationPhysicalPerformer
## OID: 2.16.840.1.113883.11.10248
## specDomain: V10248 (C-0-D10901-V10248-cpt) 
## ************************************************************************
package HL7::Vocabulary::ParticipationType::ParticipationPhysicalPerformer;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'PRF'  => 'Performer',
			'DIST' => 'Distributor',
			'PPRF' => 'Primary Performer',
			'SPRF' => 'Secondary Performer',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ParticipationType::ParticipationTargetDirect
## OID: 2.16.840.1.113883.11.10286
## specDomain: V10286 (C-0-D10901-V10286-cpt) 
## ************************************************************************
package HL7::Vocabulary::ParticipationType::ParticipationTargetDirect;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::ParticipationType::ParticipationTargetDevice',
			'HL7::Vocabulary::ParticipationType::ParticipationTargetSubject',
		],
		_concepts => {	
			'DIR' => 'Direct Target',
			'BBY' => 'Baby',
			'CSM' => '',
			'DON' => 'Donor',
			'PRD' => 'Product',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ParticipationType::ParticipationTargetLocation
## OID: 2.16.840.1.113883.11.10302
## specDomain: V10302 (C-0-D10901-V10302-cpt) 
## ************************************************************************
package HL7::Vocabulary::ParticipationType::ParticipationTargetLocation;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'LOC'  => 'Location',
			'DST'  => 'Destination',
			'ELOC' => 'Entry Location',
			'ORG'  => 'Origin',
			'RML'  => 'Remote',
			'VIA'  => 'Via',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ParticipationType::ParticipationVerifier
## OID: 2.16.840.1.113883.11.10259
## specDomain: V10259 (C-0-D10901-V10259-cpt) 
## ************************************************************************
package HL7::Vocabulary::ParticipationType::ParticipationVerifier;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'VRF'    => 'Verifier',
			'AUTHEN' => 'Authenticator',
			'LA'     => 'Legal Authenticator',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ParticipationType::x_EncounterPerformerParticipation
## OID: 2.16.840.1.113883.11.16764
## abstDomain: V16764 (C-0-D10901-V16764-cpt) 
## ************************************************************************
package HL7::Vocabulary::ParticipationType::x_EncounterPerformerParticipation;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'PRF'  => 'Performer',
			'CON'  => 'Consultant',
			'SPRF' => 'Secondary Performer',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ParticipationType::x_InformationRecipient
## OID: 2.16.840.1.113883.11.19366
## abstDomain: V19366 (C-0-D10901-V19366-cpt) 
## ************************************************************************
package HL7::Vocabulary::ParticipationType::x_InformationRecipient;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'PRCP' => 'Primary Information Recipient',
			'TRC'  => 'Tracker',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ParticipationType::x_ParticipationAuthorPerformer
## OID: 2.16.840.1.113883.11.19080
## abstDomain: V19080 (C-0-D10901-V19080-cpt) 
## ************************************************************************
package HL7::Vocabulary::ParticipationType::x_ParticipationAuthorPerformer;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'PRF' => 'Performer',
			'AUT' => 'Author (Originator)',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ParticipationType::x_ParticipationVrfRespSprfWit
## OID: 2.16.840.1.113883.11.19083
## abstDomain: V19083 (C-0-D10901-V19083-cpt) 
## ************************************************************************
package HL7::Vocabulary::ParticipationType::x_ParticipationVrfRespSprfWit;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'VRF'  => 'Verifier',
			'RESP' => 'Responsible Party',
			'SPRF' => 'Secondary Performer',
			'WIT'  => 'Witness',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ParticipationType
## OID: 2.16.840.1.113883.11.10901
## vocSet: D10901 (C-0-D10901-cpt) 
## ************************************************************************
package HL7::Vocabulary::ParticipationType;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::ParticipationType::ParticipationAncillary',
			'HL7::Vocabulary::ParticipationType::ParticipationIndirectTarget',
			'HL7::Vocabulary::ParticipationType::ParticipationInformationGenerator',
			'HL7::Vocabulary::ParticipationType::ParticipationInformationRecipient',
			'HL7::Vocabulary::ParticipationType::ParticipationPhysicalPerformer',
			'HL7::Vocabulary::ParticipationType::ParticipationTargetDirect',
			'HL7::Vocabulary::ParticipationType::ParticipationTargetLocation',
			'HL7::Vocabulary::ParticipationType::ParticipationVerifier',
			'HL7::Vocabulary::x_EncounterParticipant',
			'HL7::Vocabulary::ParticipationType::x_EncounterPerformerParticipation',
			'HL7::Vocabulary::ParticipationType::x_InformationRecipient',
			'HL7::Vocabulary::ParticipationType::x_ParticipationAuthorPerformer',
			'HL7::Vocabulary::x_ParticipationEntVrf',
			'HL7::Vocabulary::x_ParticipationPrfEntVrf',
			'HL7::Vocabulary::ParticipationType::x_ParticipationVrfRespSprfWit',
			'HL7::Vocabulary::x_ServiceEventPerformer',
		],
		_concepts => {	
			'CST'  => 'Custodian',
			'RESP' => 'Responsible Party',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
__END__
