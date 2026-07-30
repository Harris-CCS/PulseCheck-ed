###########################################################################
## FILE HL7::Vocabulary::NullFlavor
###########################################################################
use HL7::Vocabulary::Domain;

## ************************************************************************
## CLASS HL7::Vocabulary::NullFlavor::AskedButUnknown
## OID: 2.16.840.1.113883.11.10614
## specDomain: V10614 (C-0-D10609-V10610-V10612-V10614-cpt) 
## ************************************************************************
package HL7::Vocabulary::NullFlavor::AskedButUnknown;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'ASKU' => 'Asked But Unknown',
			'NAV'  => 'Temporarily Unavailable',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::NullFlavor::Other
## OID: 2.16.840.1.113883.11.10616
## specDomain: V10616 (C-0-D10609-V10610-V10616-cpt) 
## ************************************************************************
package HL7::Vocabulary::NullFlavor::Other;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'OTH'  => 'Other',
			'NINF' => 'Negative Infinity',
			'PINF' => 'Positive Infinity',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::NullFlavor::Unknown
## OID: 2.16.840.1.113883.11.10612
## specDomain: V10612 (C-0-D10609-V10610-V10612-cpt) 
## ************************************************************************
package HL7::Vocabulary::NullFlavor::Unknown;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::NullFlavor::AskedButUnknown',
		],
		_concepts => {	
			'UNK'  => 'Unknown',
			'NASK' => 'Not Asked',
			'TRC'  => '',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::NullFlavor::NoInformation
## OID: 2.16.840.1.113883.11.10610
## specDomain: V10610 (C-0-D10609-V10610-cpt) 
## ************************************************************************
package HL7::Vocabulary::NullFlavor::NoInformation;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::NullFlavor::Other',
			'HL7::Vocabulary::NullFlavor::Unknown',
		],
		_concepts => {	
			'NI'  => 'NoInformation',
			'MSK' => 'Masked',
			'NA'  => 'Not Applicable',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::NullFlavor
## OID: 2.16.840.1.113883.11.10609
## vocSet: D10609 (C-0-D10609-cpt) 
## ************************************************************************
package HL7::Vocabulary::NullFlavor;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::NullFlavor::NoInformation',
		],
		_concepts => {	
			'NP' => 'Not Present',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
__END__
