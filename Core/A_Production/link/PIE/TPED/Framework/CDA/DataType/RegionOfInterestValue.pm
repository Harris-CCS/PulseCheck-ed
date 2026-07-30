#############################################################################
## PACKAGE CDA::DataType::RegionOfInterestValue
##
## This class based on HL7::DataType::INT (with extension)
#############################################################################
package CDA::DataType::RegionOfInterestValue;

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
			['HL7::DataType::INT', 'value', 0, undef, undef, undef, 0],
			['http://www.w3.org/2001/XMLSchema::Boolean', 'unsorted', 0, undef, 'false', undef, 0],
		],
		'_children' => [],
		_choices => {},
	};
	$self = bless ($self => $class);
	$self->set_serializer($serializer);
	$self->set_binding($data);

	return $self;
}


1;

__END__
