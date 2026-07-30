###########################################################################
## FILE HL7::Vocabulary::SetOperator
###########################################################################
use HL7::Vocabulary::Domain;

## ************************************************************************
## CLASS HL7::Vocabulary::SetOperator
## OID: 2.16.840.1.113883.11.17416
## vocSet: D17416 (C-0-D17416-cpt) 
## ************************************************************************
package HL7::Vocabulary::SetOperator;
{
	
	our @ISA = q(HL7::Vocabulary::Domain);

	my $instance = {
		_expanded => undef,
		_unions => [		],
		_concepts => {	
			'A' => 'Intersect',
			'E' => 'Exclude',
			'H' => 'Convex Hull',
			'I' => 'Include',
			'P' => 'Periodic Hull',
		}
	};

	sub new { return bless($instance => $_[0])}

	1;
}
__END__
