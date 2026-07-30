#############################################################################
## PACKAGE HL7::DataType::GLIST_TS
##
## This class based on HL7::DataType::ANY (with extension)
#############################################################################
package HL7::DataType::GLIST_TS;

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
	my ($class, $name, $data, $serializer) = @_;

	my $self = {
		'_name' => $name,
		'_properties' => [
			['HL7::Vocabulary::NullFlavor', 'nullFlavor', 0, undef, undef, undef, 0],
			['HL7::DataType::INT', 'period', 0, undef, undef, undef, 0],
			['HL7::DataType::INT', 'denominator', 0, undef, undef, undef, 0],
		],
		'_children' => [
			['HL7::DataType::TS', 'head', 1, 1],
			['HL7::DataType::PQ', 'increment', 1, 1],
		],
		_choices => {},
	};
	$self = bless ($self => $class);
	$self->set_serializer($serializer);
	$self->set_binding($data);

	return $self;
}


1;

__END__
