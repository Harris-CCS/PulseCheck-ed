###########################################################################
## FILE HL7::Vocabulary::CalendarCycle
###########################################################################
use HL7::Vocabulary::Domain;

## ************************************************************************
## CLASS HL7::Vocabulary::CalendarCycle::GregorianCalendarCycle
## OID: 2.16.840.1.113883.11.10758
## abstDomain: V10758 (C-0-D10684-V10685-V10758-cpt) 
## ************************************************************************
package HL7::Vocabulary::CalendarCycle::GregorianCalendarCycle;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::CalendarCycle::CalendarCycleOneLetter
## OID: 2.16.840.1.113883.11.10701
## abstDomain: V10701 (C-0-D10684-V10701-cpt) 
## ************************************************************************
package HL7::Vocabulary::CalendarCycle::CalendarCycleOneLetter;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'D' => 'Day Of The Month',
			'H' => 'Hour Of The Day',
			'J' => 'Day Of The Week (Begins With Monday)',
			'M' => 'Month Of The Year',
			'N' => 'Minute Of The Hour',
			'S' => 'Second Of The Minute',
			'W' => 'Week (Continuous)',
			'Y' => 'Year',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::CalendarCycle::CalendarCycleTwoLetter
## OID: 2.16.840.1.113883.11.10685
## abstDomain: V10685 (C-0-D10684-V10685-cpt) 
## ************************************************************************
package HL7::Vocabulary::CalendarCycle::CalendarCycleTwoLetter;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::CalendarCycle::GregorianCalendarCycle',
		],
		_concepts => {	
			'CD' => 'Day (Continuous)',
			'CH' => 'Hour (Continuous)',
			'CM' => 'Month (Continuous)',
			'CN' => 'Minute (Continuous)',
			'CS' => 'Second (Continuous)',
			'CW' => 'Week (Continuous)',
			'CY' => 'Year',
			'DM' => 'Day Of The Month',
			'DW' => 'Day Of The Week (Begins With Monday)',
			'DY' => 'Day Of The Year',
			'HD' => 'Hour Of The Day',
			'MY' => 'Month Of The Year',
			'NH' => 'Minute Of The Hour',
			'SN' => 'Second Of The Minute',
			'WY' => 'Week Of The Year',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::CalendarCycle
## OID: 2.16.840.1.113883.11.10684
## vocSet: D10684 (C-0-D10684-cpt) 
## ************************************************************************
package HL7::Vocabulary::CalendarCycle;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::CalendarCycle::CalendarCycleOneLetter',
			'HL7::Vocabulary::CalendarCycle::CalendarCycleTwoLetter',
		],
		_concepts => {		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
__END__
