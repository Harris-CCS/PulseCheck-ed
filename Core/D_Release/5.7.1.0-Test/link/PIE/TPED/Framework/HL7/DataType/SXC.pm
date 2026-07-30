############################################################################
## class TPED::Framework::HL7::DataType::SXC
############################################################################
package TPED::Framework::HL7::DataType::SXC;

############################################################################
## IMPORTS
############################################################################
use strict;
use TPED::Framework::DataType;
use TPED::Framework::HL7::DataType::INT;

############################################################################
## GLOBAL VARIABLES
############################################################################
our $VERSION = '1.0';
our @ISA = qw(TPED::Framework::HL7::DataType::INT);

############################################################################
## LOCAL VARIABLES
############################################################################
my $index = undef;
my @vocabulary = qw();
my @definitions = (
	{
		'name' => 'operator',
		'type' => '',
		'condition' => sub { COND_MAY },
		'at_least' => 0,
		'at_most' => 1,
	},
);

############################################################################
## CONSTRUCTOR
############################################################################
sub new {
    my ($class, %args) = @_;
    
    my $self = $class->SUPER::new(%args);
    bless ($self, $class);
    return $self;
}

############################################################################
## METHODS
############################################################################
##--------------------------------------------------------------------------
## METHOD definitions
##--------------------------------------------------------------------------
sub definitions {
    my ($self) = @_;
    return ($self->SUPER::definitions(), @definitions);
}

##--------------------------------------------------------------------------
## METHOD index
##--------------------------------------------------------------------------
sub index:lvalue {
    $index;
}

1;

__END__

=head1 NAME

TPED::Framework::HL7::DataType::SXC

=head1 SYNOPSIS

=head1 DESCRIPTION

	Class SXC

=head1 REFERENCES

=item HL7 Implementation Guide: CDA Release 2 – Continuity of Care Document (CCD) A CDA implementation of ASTM E2369-05 Standard Specification for Continuity of Care Record© (CCR) April 01, 2007 available through HL7.

=item HL7 Implementation Guide for CDA Release 2 Quality Reporting Document Architecture (QRDA) Draft Standard for Trial Use March 2009. Available at: Quality Reporting Document Architecture (QRDA)

=item HL7 Implementation Guide for CDA Release 2 CDA for Public Health Case Reports (PHCR) Informative Standard October 2009. Available through HL7.

=item HL7 Implementation Guide for CDA Release 2: NHSN Healthcare Associated Infection (HAI) Reports, Release 2 Draft Standard for Trial Use January 2009 Available at: NHSN Healthcare Associated Infection (HAI) Reports

=item Dolin RH, Alschuler L, Boyer S, Beebe C, Behlen FM, Biron PV, Shabo A, (Editors). HL7 Clinical Document Architecture, Release 2.0. ANSI-approved HL7 Standard; May 2005. Ann Arbor, Mich.: Health Level Seven, Inc. Available through HL7 or if an HL7 member with the following link: CDA Release 2 Normative Web Edition.

=item LOINC® : Logical Observation Identifiers Names and Codes, Regenstrief Institute.

=item SNOMED CT® : SNOMED Clinical Terms SNOMED International Organization.

=item Dolin RH, Alschuler L, Boyer S, Beebe C, Behlen FM, Biron PV, Shabo A., HL7 Clinical Document Architecture, Release 2. J Am Med Inform Assoc. 2006;13:30-39. Available at: http://www.jamia.org/cgi/reprint/13/1/30 .

=item Using SNOMED CT in HL7 Version 3; Implementation Guide, Release 1.5. Available through HL7 or if an HL7 member with the following link: Using SNOMED CT in HL7 Version 3

=head1 NOTES

=item Conforms to INT

=item MAY contain [0..1] operator, where its data type is scalar

