#############################################################################
## PACKAGE HL7::DataType::SLIST_PQ
##
## This class based on HL7::DataType::ANY (with extension)
#############################################################################
package HL7::DataType::SLIST_PQ;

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
		],
		'_children' => [
			['HL7::DataType::PQ', 'origin', 1, 1],
			['HL7::DataType::PQ', 'scale', 1, 1],
			['HL7::DataType::List_int', 'digits', 1, 1],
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
