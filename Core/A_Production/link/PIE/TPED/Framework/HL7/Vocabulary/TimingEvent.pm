###########################################################################
## FILE HL7::Vocabulary::TimingEvent
###########################################################################
use HL7::Vocabulary::Domain;

## ************************************************************************
## CLASS HL7::Vocabulary::TimingEvent
## OID: 2.16.840.1.113883.11.10706
## vocSet: D10706 (C-0-D10706-cpt) 
## ************************************************************************
package HL7::Vocabulary::TimingEvent;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'AC'  => 'AC',
			'ACD' => 'ACD',
			'ACM' => 'ACM',
			'ACV' => 'ACV',
			'HS'  => 'HS',
			'IC'  => 'IC',
			'ICD' => 'ICD',
			'ICM' => 'ICM',
			'ICV' => 'ICV',
			'PC'  => 'PC',
			'PCD' => 'PCD',
			'PCM' => 'PCM',
			'PCV' => 'PCV',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
__END__
