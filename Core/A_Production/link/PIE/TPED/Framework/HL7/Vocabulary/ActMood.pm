###########################################################################
## FILE HL7::Vocabulary::ActMood
###########################################################################
use HL7::Vocabulary::Domain;

## ************************************************************************
## CLASS HL7::Vocabulary::ActMood::ActMoodIntent
## OID: 2.16.840.1.113883.11.10199
## specDomain: V10199 (C-0-D10196-V16742-V10199-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActMood::ActMoodIntent;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'INT'  => 'Intent',
			'APT'  => 'Appointment',
			'ARQ'  => 'Appointment Request',
			'PRMS' => 'Promise',
			'PRP'  => 'Proposal',
			'RQO'  => 'Request',
			'SLOT' => 'Resource Slot',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActMood::ActMoodCompletionTrack
## OID: 2.16.840.1.113883.11.10197
## abstDomain: V10197 (C-0-D10196-V10197-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActMood::ActMoodCompletionTrack;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::ActMood::ActMoodIntent',
		],
		_concepts => {	
			'DEF' => 'Definition',
			'EVN' => 'Event (Occurrence)',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActMood::ActMoodPredicate
## OID: 2.16.840.1.113883.11.10202
## abstDomain: V10202 (C-0-D10196-V10202-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActMood::ActMoodPredicate;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'EVN.CRT' => 'Event Criterion',
			'GOL'     => 'Goal',
			'OPT'     => 'Option',
			'PERM'    => '',
			'PERMRQ'  => '',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActMood::x_ActMoodDefEvn
## OID: 2.16.840.1.113883.11.19375
## abstDomain: V19375 (C-0-D10196-V19375-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActMood::x_ActMoodDefEvn;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'DEF' => 'Definition',
			'EVN' => 'Event (Occurrence)',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActMood::x_ActMoodDefEvnRqoPrmsPrp
## OID: 2.16.840.1.113883.11.19371
## abstDomain: V19371 (C-0-D10196-V19371-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActMood::x_ActMoodDefEvnRqoPrmsPrp;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'DEF'  => 'Definition',
			'EVN'  => 'Event (Occurrence)',
			'PRMS' => 'Promise',
			'PRP'  => 'Proposal',
			'RQO'  => 'Request',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActMood::x_ActMoodDocumentObservation
## OID: 2.16.840.1.113883.11.18943
## abstDomain: V18943 (C-0-D10196-V18943-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActMood::x_ActMoodDocumentObservation;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'INT'  => 'Intent',
			'DEF'  => 'Definition',
			'EVN'  => 'Event (Occurrence)',
			'GOL'  => 'Goal',
			'PRMS' => 'Promise',
			'PRP'  => 'Proposal',
			'RQO'  => 'Request',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActMood::x_ActMoodEvnOrdPrmsPrp
## OID: 2.16.840.1.113883.11.18965
## abstDomain: V18965 (C-0-D10196-V18965-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActMood::x_ActMoodEvnOrdPrmsPrp;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'EVN'  => 'Event (Occurrence)',
			'PRMS' => 'Promise',
			'PRP'  => 'Proposal',
			'RQO'  => 'Request',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActMood::x_ActMoodIntentEvent
## OID: 2.16.840.1.113883.11.16742
## abstDomain: V16742 (C-0-D10196-V16742-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActMood::x_ActMoodIntentEvent;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::ActMood::ActMoodIntent',
		],
		_concepts => {	
			'EVN' => 'Event (Occurrence)',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActMood::x_ActMoodOrdPrms
## OID: 2.16.840.1.113883.11.16735
## abstDomain: V16735 (C-0-D10196-V16735-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActMood::x_ActMoodOrdPrms;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'PRMS' => 'Promise',
			'RQO'  => 'Request',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActMood::x_ActMoodOrdPrmsEvn
## OID: 2.16.840.1.113883.11.16730
## abstDomain: V16730 (C-0-D10196-V16730-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActMood::x_ActMoodOrdPrmsEvn;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'EVN'  => 'Event (Occurrence)',
			'PRMS' => 'Promise',
			'RQO'  => 'Request',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActMood::x_ActMoodRqoPrpAptArq
## OID: 2.16.840.1.113883.11.19372
## abstDomain: V19372 (C-0-D10196-V19372-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActMood::x_ActMoodRqoPrpAptArq;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'APT' => 'Appointment',
			'ARQ' => 'Appointment Request',
			'PRP' => 'Proposal',
			'RQO' => 'Request',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActMood::x_DocumentActMood
## OID: 2.16.840.1.113883.11.19458
## abstDomain: V19458 (C-0-D10196-V19458-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActMood::x_DocumentActMood;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'INT'  => 'Intent',
			'APT'  => 'Appointment',
			'ARQ'  => 'Appointment Request',
			'DEF'  => 'Definition',
			'EVN'  => 'Event (Occurrence)',
			'PRMS' => 'Promise',
			'PRP'  => 'Proposal',
			'RQO'  => 'Request',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActMood::x_DocumentEncounterMood
## OID: 2.16.840.1.113883.11.19459
## abstDomain: V19459 (C-0-D10196-V19459-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActMood::x_DocumentEncounterMood;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'INT'  => 'Intent',
			'APT'  => 'Appointment',
			'ARQ'  => 'Appointment Request',
			'EVN'  => '',
			'PRMS' => 'Promise',
			'PRP'  => 'Proposal',
			'RQO'  => 'Request',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActMood::x_DocumentProcedureMood
## OID: 2.16.840.1.113883.11.19460
## abstDomain: V19460 (C-0-D10196-V19460-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActMood::x_DocumentProcedureMood;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'INT'  => 'Intent',
			'APT'  => 'Appointment',
			'ARQ'  => 'Appointment Request',
			'DEF'  => 'Definition',
			'EVN'  => 'Event (Occurrence)',
			'PRMS' => 'Promise',
			'PRP'  => 'Proposal',
			'RQO'  => 'Request',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActMood::x_DocumentSubstanceMood
## OID: 2.16.840.1.113883.11.19461
## abstDomain: V19461 (C-0-D10196-V19461-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActMood::x_DocumentSubstanceMood;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'INT'  => 'Intent',
			'EVN'  => 'Event (Occurrence)',
			'PRMS' => 'Promise',
			'PRP'  => 'Proposal',
			'RQO'  => 'Request',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ActMood
## vocSet: D10196 (C-0-D10196-cpt) 
## ************************************************************************
package HL7::Vocabulary::ActMood;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::ActMood::ActMoodCompletionTrack',
			'HL7::Vocabulary::ActMood::ActMoodPredicate',
			'HL7::Vocabulary::ActMood::x_ActMoodDefEvn',
			'HL7::Vocabulary::ActMood::x_ActMoodDefEvnRqoPrmsPrp',
			'HL7::Vocabulary::ActMood::x_ActMoodDocumentObservation',
			'HL7::Vocabulary::ActMood::x_ActMoodEvnOrdPrmsPrp',
			'HL7::Vocabulary::ActMood::x_ActMoodIntentEvent',
			'HL7::Vocabulary::ActMood::x_ActMoodOrdPrms',
			'HL7::Vocabulary::ActMood::x_ActMoodOrdPrmsEvn',
			'HL7::Vocabulary::ActMood::x_ActMoodRqoPrpAptArq',
			'HL7::Vocabulary::ActMood::x_DocumentActMood',
			'HL7::Vocabulary::ActMood::x_DocumentEncounterMood',
			'HL7::Vocabulary::ActMood::x_DocumentProcedureMood',
			'HL7::Vocabulary::ActMood::x_DocumentSubstanceMood',
		],
		_concepts => {		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
__END__
