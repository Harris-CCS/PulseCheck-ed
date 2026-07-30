#############################################################################
## PACKAGE HL7::DataType::ANYNonNull
##
## This class based on HL7::DataType::ANY (with restriction)
## 
## The BooleanNonNull type is used where a Boolean cannot have a null value. A 
## Boolean value can be either true or false.  
#############################################################################
package HL7::DataType::ANYNonNull;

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
			['HL7::Vocabulary::NullFlavor', 'nullFlavor', 0, undef, undef, undef, 1],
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
