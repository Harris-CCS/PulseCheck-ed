###########################################################################
## FILE HL7::Vocabulary::ContextControl
###########################################################################
use HL7::Vocabulary::Domain;

## ************************************************************************
## CLASS HL7::Vocabulary::ContextControl::ContextControlAdditive
## OID: 2.16.840.1.113883.11.18934
## abstDomain: V18934 (C-0-D16478-V18934-cpt) 
## ************************************************************************
package HL7::Vocabulary::ContextControl::ContextControlAdditive;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'AN' => 'Additive, Non-Propagating',
			'AP' => 'Additive, Propagating',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ContextControl::ContextControlNonPropagating
## OID: 2.16.840.1.113883.11.18937
## abstDomain: V18937 (C-0-D16478-V18937-cpt) 
## ************************************************************************
package HL7::Vocabulary::ContextControl::ContextControlNonPropagating;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'AN' => 'Additive, Non-Propagating',
			'ON' => 'Overriding, Non-Propagating',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ContextControl::ContextControlOverriding
## OID: 2.16.840.1.113883.11.18935
## abstDomain: V18935 (C-0-D16478-V18935-cpt) 
## ************************************************************************
package HL7::Vocabulary::ContextControl::ContextControlOverriding;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'ON' => 'Overriding, Non-Propagating',
			'OP' => 'Overriding, Propagating',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ContextControl::ContextControlPropagating
## OID: 2.16.840.1.113883.11.18936
## abstDomain: V18936 (C-0-D16478-V18936-cpt) 
## ************************************************************************
package HL7::Vocabulary::ContextControl::ContextControlPropagating;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'AP' => 'Additive, Propagating',
			'OP' => 'Overriding, Propagating',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::ContextControl
## OID: 2.16.840.1.113883.11.16478
## vocSet: D16478 (C-0-D16478-cpt) 
## ************************************************************************
package HL7::Vocabulary::ContextControl;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::ContextControl::ContextControlAdditive',
			'HL7::Vocabulary::ContextControl::ContextControlNonPropagating',
			'HL7::Vocabulary::ContextControl::ContextControlOverriding',
			'HL7::Vocabulary::ContextControl::ContextControlPropagating',
		],
		_concepts => {		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
__END__
