###########################################################################
## FILE HL7::Vocabulary::ActClass
###########################################################################
use HL7::Vocabulary::Domain;

use strict;

no warnings "redefine";

## ************************************************************************
## CLASS HL7::Vocabulary::ActClass::ActClinicalDocument
## specDomain: V13948 (C-0-D11527-V13856-V19445-V19442-V18938-V13948-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActClass::ActClinicalDocument;
{
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'DOCCLIN'   => 'Clinical Document',
			'CDALVLONE' => 'CDA Level One Clinical Document',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActClass::ActClassPublicHealthCase
## OID: 2.16.840.1.113883.11.11530
## specDomain: V11530 (C-0-D11527-V13856-V11529-V19580-V11530-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActClass::ActClassPublicHealthCase;
{
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'CASE' => 'Public Health Case',
			'OUTB' => 'Outbreak',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActClass::ActClassDocument
## OID: 2.16.840.1.113883.11.18938
## specDomain: V18938 (C-0-D11527-V13856-V19445-V19442-V18938-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActClass::ActClassDocument;
{
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::ActClass::ActClinicalDocument',
		],
		_concepts => {	
			'DOC' => 'Document',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActClass::ActClassFinancialContract
## OID: 2.16.840.1.113883.11.14003
## specDomain: V14003 (C-0-D11527-V13856-V14002-V14003-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActClass::ActClassFinancialContract;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'FCNTRCT' => 'Financial Contract',
			'COV'     => 'Coverage',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActClass::ActClassCondition
## OID: 2.16.840.1.113883.11.19580
## specDomain: V19580 (C-0-D11527-V13856-V11529-V19580-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActClass::ActClassCondition;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::ActClass::ActClassPublicHealthCase',
		],
		_concepts => {	
			'COND' => 'Condition',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActClass::ActClassObservationSeries
## OID: 2.16.840.1.113883.11.18875
## specDomain: V18875 (C-0-D11527-V13856-V11529-V18875-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActClass::ActClassObservationSeries;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'OBSSER' => 'Observation Series',
			'OBSCOR' => 'Correlated Observation Sequences',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActClass::ActClassROI
## OID: 2.16.840.1.113883.11.17893
## abstDomain: V17893 (C-0-D11527-V13856-V11529-V17893-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActClass::ActClassROI;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'ROIBND' => 'Bounded ROI',
			'ROIOVL' => 'Overlay ROI',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActClass::ActClassComposition
## OID: 2.16.840.1.113883.11.19442
## specDomain: V19442 (C-0-D11527-V13856-V19445-V19442-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActClass::ActClassComposition;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::ActClass::ActClassDocument',
		],
		_concepts => {	
			'COMPOSITION' => 'Composition',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActClass::ActClassEntry
## OID: 2.16.840.1.113883.11.19444
## specDomain: V19444 (C-0-D11527-V13856-V19445-V19444-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActClass::ActClassEntry;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'ENTRY'   => 'Entry',
			'BATTERY' => 'Battery',
			'CLUSTER' => 'Cluster',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActClass::ActClassExtract
## OID: 2.16.840.1.113883.11.19441
## specDomain: V19441 (C-0-D11527-V13856-V19445-V19441-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActClass::ActClassExtract;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'EXTRACT' => 'Extract',
			'EHR'     => 'Electronic Health Record',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActClass::ActClassOrganizer
## OID: 2.16.840.1.113883.11.19443
## specDomain: V19443 (C-0-D11527-V13856-V19445-V19443-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActClass::ActClassOrganizer;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'ORGANIZER' => 'Organizer',
			'CATEGORY'  => 'Category',
			'DOCBODY'   => 'Document Body',
			'DOCSECT'   => 'Document Section',
			'TOPIC'     => 'Topic',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActClass::ActClassContract
## OID: 2.16.840.1.113883.11.14002
## specDomain: V14002 (C-0-D11527-V13856-V14002-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActClass::ActClassContract;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::ActClass::ActClassFinancialContract',
		],
		_concepts => {	
			'CNTRCT' => 'Contract',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActClass::ActClassControlAct
## OID: 2.16.840.1.113883.11.11534
## specDomain: V11534 (C-0-D11527-V13856-V11534-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActClass::ActClassControlAct;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'CACT' => 'Control Act',
			'ACTN' => 'Action',
			'INFO' => 'Information',
			'STC'  => 'State Transition Control',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActClass::ActClassObservation
## OID: 2.16.840.1.113883.11.11529
## specDomain: V11529 (C-0-D11527-V13856-V11529-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActClass::ActClassObservation;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::ActClass::ActClassCondition',
			'HL7::Vocabulary::ActClass::ActClassObservationSeries',
			'HL7::Vocabulary::ActClass::ActClassROI',
		],
		_concepts => {	
			'OBS'    => 'Observation',
			'ALRT'   => 'Detected Issue',
			'CLNTRL' => 'Clinical Trial',
			'CNOD'   => 'Condition Node',
			'DGIMG'  => 'Diagnostic Image',
			'INVSTG' => '',
			'SPCOBS' => 'Specimen Observation',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActClass::ActClassSupply
## OID: 2.16.840.1.113883.11.11535
## specDomain: V11535 (C-0-D11527-V13856-V11535-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActClass::ActClassSupply;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'SPLY' => 'Supply',
			'DIET' => 'Diet',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActClass::ActContainer
## abstDomain: V19445 (C-0-D11527-V13856-V19445-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActClass::ActContainer;
{
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::ActClass::ActClassComposition',
			'HL7::Vocabulary::ActClass::ActClassEntry',
			'HL7::Vocabulary::ActClass::ActClassExtract',
			'HL7::Vocabulary::ActClass::ActClassOrganizer',
		],
		_concepts => {	
			'FOLDER' => 'Folder',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActClass::ActClassRoot
## OID: 2.16.840.1.113883.11.13856
## specDomain: V13856 (C-0-D11527-V13856-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActClass::ActClassRoot;
{	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::ActClass::ActClassContract',
			'HL7::Vocabulary::ActClass::ActClassControlAct',
			'HL7::Vocabulary::ActClass::ActClassObservation',
			'HL7::Vocabulary::ActClass::ActClassSupply',
			'HL7::Vocabulary::ActClass::ActContainer',
			'HL7::Vocabulary::x_ActClassDocumentEntryAct',
			'HL7::Vocabulary::x_ActClassDocumentEntryOrganizer',
		],
		_concepts => {	
			'ACT'      => 'Act',
			'ACCM'     => 'Accommodation',
			'ACCT'     => 'Account',
			'ACSN'     => 'Accession',
			'ADJUD'    => 'Financial Adjudication',
			'CONS'     => 'Consent',
			'CONTREG'  => 'Container Registration',
			'CTTEVENT' => 'Clinical Trial Timepoint Event',
			'DISPACT'  => '',
			'ENC'      => 'Encounter',
			'INC'      => 'Incident',
			'INFRM'    => 'Inform',
			'INVE'     => 'Invoice Element',
			'LIST'     => 'Working List',
			'MPROT'    => '',
			'PCPR'     => 'Patient Care Provision',
			'PROC'     => 'Procedure',
			'REG'      => 'Registration',
			'REV'      => '',
			'SBADM'    => 'Substance Administration',
			'SPCTRT'   => 'Specimen Treatment',
			'SUBST'    => 'Substitution',
			'TRNS'     => 'Transportation',
			'VERIF'    => '',
			'XACT'     => 'Financial Transaction',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActClass
## vocSet: D11527 (C-0-D11527-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActClass;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::ActClass::ActClassRoot',
		],
		_concepts => {		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
__END__
