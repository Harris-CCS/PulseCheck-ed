###########################################################################
## FILE HL7::Vocabulary::EntityDeterminer
###########################################################################
use HL7::Vocabulary::Domain;

## ************************************************************************
## CLASS HL7::Vocabulary::EntityDeterminer::EntityDeterminerDetermined
## OID: 2.16.840.1.113883.11.10879
## specDomain: V10879 (C-0-D10878-V10879-cpt) 
## ************************************************************************
package HL7::Vocabulary::EntityDeterminer::EntityDeterminerDetermined;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'KIND'            => 'Described',
			'QUANTIFIED_KIND' => 'Described Quantified',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
## ************************************************************************
## CLASS HL7::Vocabulary::EntityDeterminer
## OID: 2.16.840.1.113883.11.10878
## vocSet: D10878 (C-0-D10878-cpt) 
## ************************************************************************
package HL7::Vocabulary::EntityDeterminer;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [	
			'HL7::Vocabulary::EntityDeterminer::EntityDeterminerDetermined',
			'HL7::Vocabulary::x_DeterminerInstanceKind',
		],
		_concepts => {	
			'INSTANCE' => 'Specific',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
__END__
