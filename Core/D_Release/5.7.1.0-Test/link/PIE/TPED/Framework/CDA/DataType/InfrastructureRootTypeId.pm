#############################################################################
## PACKAGE CDA::DataType::InfrastructureRootTypeId
##
## This class based on HL7::DataType::II (with restriction)
#############################################################################
package CDA::DataType::InfrastructureRootTypeId;

use strict;

use HL7::DataType;

##***************************************************************************
## GLOBAL VARIABLES
##***************************************************************************
our @ISA = ('HL7::DataType');

##---------------------------------------------------------------------------
## CONSTRUCTOR
##---------------------------------------------------------------------------
sub new {
	my ($class, $name) = @_;

	my $self = { '_name' => $name };
	$self = bless ($self => $class);

	return $self;
}

sub serialize {
	my ($self) = @_;
	my $tag = $self->{'_name'};
	return '<'.$tag.' root="2.16.840.1.113883.1.3" extension="POCD_HD000040"/>';
}

1;

__END__
