#############################################################################
## This class based on HL7::DataType::ANY (with extension)
## 
## Binary data is a raw block of bits. Binary data is a protected type that 
## MUST not be used outside the data type specification.  
#############################################################################
package HL7::DataType::BIN;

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
			['HL7::DataType::BinaryDataEncoding', 'representation', 0, undef, 'TXT', undef, 0],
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
