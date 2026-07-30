###########################################################################
## FILE HL7::Vocabulary::ActRelationshipType
###########################################################################
use HL7::Vocabulary::Domain;

## ************************************************************************
## CLASS HL7::Vocabulary::ActRelationshipType::ActRelationshipReason
## OID: 2.16.840.1.113883.11.19376
## specDomain: V19376 (C-0-D10317-V18977-V19376-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActRelationshipType::ActRelationshipReason;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'RSON'  => 'Has Reason',
			'MITGT' => 'Mitigates',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActRelationshipType::ActRelationshipExcerpt
## OID: 2.16.840.1.113883.11.18660
## specDomain: V18660 (C-0-D10317-V10337-V18660-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActRelationshipType::ActRelationshipExcerpt;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'XCRPT'   => 'Excerpts',
			'VRXCRPT' => 'Excerpt Verbatim',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActRelationshipType::ActRelationshipFulfills
## OID: 2.16.840.1.113883.11.10342
## specDomain: V10342 (C-0-D10317-V10337-V10342-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActRelationshipType::ActRelationshipFulfills;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'FLFS' => 'Fulfills',
			'OCCR' => 'Occurrence',
			'OREF' => 'References Order',
			'SCH'  => 'Schedules Request',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActRelationshipType::ActRelationshipReplacement
## OID: 2.16.840.1.113883.11.10338
## specDomain: V10338 (C-0-D10317-V10337-V10338-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActRelationshipType::ActRelationshipReplacement;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'RPLC' => 'Replaces',
			'SUCC' => 'Succeeds',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActRelationshipType::ActRelationshipConditional
## OID: 2.16.840.1.113883.11.18977
## abstDomain: V18977 (C-0-D10317-V18977-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActRelationshipType::ActRelationshipConditional;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::ActRelationshipType::ActRelationshipReason',
		],
		_concepts => {	
			'CIND' => 'Has Contra-Indication',
			'PRCN' => 'Has Pre-Condition',
			'TRIG' => 'Has Trigger',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActRelationshipType::ActRelationshipHasComponent
## OID: 2.16.840.1.113883.11.10318
## specDomain: V10318 (C-0-D10317-V10318-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActRelationshipType::ActRelationshipHasComponent;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'COMP'  => 'Has Component',
			'ARR'   => 'Arrival',
			'CTRLV' => 'Has Control Variable',
			'DEP'   => 'Departure',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActRelationshipType::ActRelationshipOutcome
## OID: 2.16.840.1.113883.11.10324
## specDomain: V10324 (C-0-D10317-V10324-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActRelationshipType::ActRelationshipOutcome;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::ActRelationshipObjective',
		],
		_concepts => {	
			'OUTC' => 'Has Outcome',
			'GOAL' => 'Has Goal',
			'RISK' => 'Has Risk',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActRelationshipType::ActRelationshipPertains
## OID: 2.16.840.1.113883.11.10329
## specDomain: V10329 (C-0-D10317-V10329-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActRelationshipType::ActRelationshipPertains;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::ActRelationshipAccounting',
			'HL7::Vocabulary::TemporallyPertains',
			'HL7::Vocabulary::ActRelationshipType::HasSupport',
		],
		_concepts => {	
			'PERT'     => 'Has Pertinent Information',
			'AUTH'     => 'Authorized By',
			'CAUS'     => 'Is Etiology For',
			'COVBY'    => 'Covered By',
			'DRIV'     => 'Is Derived From',
			'EXPL'     => 'Has Explanation',
			'ITEMSLOC' => 'ItemsLocated',
			'LIMIT'    => 'Limited By',
			'MFST'     => 'Is Manifestation Of',
			'NAME'     => 'Assigns Name',
			'PREV'     => 'Has Previous Instance',
			'REFR'     => 'Refers To',
			'REFV'     => 'Has Reference Values',
			'SUBJ'     => 'Has Subject',
			'SUMM'     => 'Summarized By',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActRelationshipType::ActRelationshipSequel
## OID: 2.16.840.1.113883.11.10337
## specDomain: V10337 (C-0-D10317-V10337-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActRelationshipType::ActRelationshipSequel;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::ActRelationshipType::ActRelationshipExcerpt',
			'HL7::Vocabulary::ActRelationshipType::ActRelationshipFulfills',
			'HL7::Vocabulary::ActRelationshipType::ActRelationshipReplacement',
		],
		_concepts => {	
			'SEQL' => 'Is Sequel',
			'APND' => 'Is Appendage',
			'DOC'  => 'Documents',
			'ELNK' => 'EpisodeLink',
			'GEN'  => 'Has Generalization',
			'GEVL' => 'Evaluates (Goal)',
			'INST' => 'Instantiates (Master)',
			'MTCH' => 'Matches (Trigger)',
			'OPTN' => 'Has Option',
			'REV'  => 'Reverses',
			'UPDT' => 'Updates (Condition)',
			'XFRM' => 'Transformation',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActRelationshipType::x_ActRelationshipDocument
## OID: 2.16.840.1.113883.11.11610
## abstDomain: V11610 (C-0-D10317-V11610-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActRelationshipType::x_ActRelationshipDocument;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'RPLC' => 'Replaces',
			'APND' => 'Is Appendage',
			'XFRM' => 'Transformation',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActRelationshipType::x_ActRelationshipEntry
## OID: 2.16.840.1.113883.11.19446
## abstDomain: V19446 (C-0-D10317-V19446-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActRelationshipType::x_ActRelationshipEntry;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'COMP' => 'Has Component',
			'DRIV' => 'Is Derived From',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActRelationshipType::x_ActRelationshipEntryRelationship
## OID: 2.16.840.1.113883.11.19447
## abstDomain: V19447 (C-0-D10317-V19447-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActRelationshipType::x_ActRelationshipEntryRelationship;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'XCRPT' => 'Excerpts',
			'COMP'  => 'Has Component',
			'RSON'  => 'Has Reason',
			'SPRT'  => 'Has Support',
			'CAUS'  => 'Is Etiology For',
			'GEVL'  => 'Evaluates (Goal)',
			'MFST'  => 'Is Manifestation Of',
			'REFR'  => 'Refers To',
			'SAS'   => '',
			'SUBJ'  => '',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActRelationshipType::x_ActRelationshipExternalReference
## OID: 2.16.840.1.113883.11.19000
## abstDomain: V19000 (C-0-D10317-V19000-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActRelationshipType::x_ActRelationshipExternalReference;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'XCRPT' => 'Excerpts',
			'RPLC'  => '',
			'SPRT'  => 'Has Support',
			'ELNK'  => 'EpisodeLink',
			'REFR'  => 'Refers To',
			'SUBJ'  => 'Has Subject',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActRelationshipType::x_ActRelationshipPatientTransport
## OID: 2.16.840.1.113883.11.19005
## abstDomain: V19005 (C-0-D10317-V19005-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActRelationshipType::x_ActRelationshipPatientTransport;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'ARR' => 'Arrival',
			'DEP' => 'Departure',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActRelationshipType::x_ActRelationshipPertinentInfo
## OID: 2.16.840.1.113883.11.19562
## abstDomain: V19562 (C-0-D10317-V19562-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActRelationshipType::x_ActRelationshipPertinentInfo;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'SPRT' => 'Has Support',
			'CAUS' => 'Is Etiology For',
			'MFST' => 'Is Manifestation Of',
			'REFR' => 'Refers To',
			'SUBJ' => 'Has Subject',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActRelationshipType
## OID: 2.16.840.1.113883.11.10317
## vocSet: D10317 (C-0-D10317-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActRelationshipType;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::ActRelationshipType::ActRelationshipConditional',
			'HL7::Vocabulary::ActRelationshipType::ActRelationshipHasComponent',
			'HL7::Vocabulary::ActRelationshipType::ActRelationshipOutcome',
			'HL7::Vocabulary::ActRelationshipType::ActRelationshipPertains',
			'HL7::Vocabulary::ActRelationshipType::ActRelationshipSequel',
			'HL7::Vocabulary::ActRelationshipType::x_ActRelationshipDocument',
			'HL7::Vocabulary::ActRelationshipType::x_ActRelationshipEntry',
			'HL7::Vocabulary::ActRelationshipType::x_ActRelationshipEntryRelationship',
			'HL7::Vocabulary::ActRelationshipType::x_ActRelationshipExternalReference',
			'HL7::Vocabulary::ActRelationshipType::x_ActRelationshipPatientTransport',
			'HL7::Vocabulary::ActRelationshipType::x_ActRelationshipPertinentInfo',
		],
		_concepts => {		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
__END__
