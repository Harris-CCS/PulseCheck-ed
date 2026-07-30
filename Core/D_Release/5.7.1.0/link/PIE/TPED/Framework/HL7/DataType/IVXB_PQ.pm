#############################################################################
## PACKAGE HL7::DataType::IVXB_PQ
##
## This class based on HL7::DataType::PQ (with extension)
#############################################################################
package HL7::DataType::IVXB_PQ;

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
			['HL7::DataType::REAL', 'value', 0, undef, undef, undef, 0],
			['HL7::DataType::CS', 'unit', 0, undef, '1', undef, 0],
			['HL7::DataType::BL', 'inclusive', 0, undef, 'true', undef, 0],
		],
		'_children' => [
			['HL7::DataType::PQR', 'translation', 0, -1],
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
