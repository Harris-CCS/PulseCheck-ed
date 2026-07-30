#############################################################################
## FILE HL7::DataType::REAL
#############################################################################
##***************************************************************************
## PACKAGE HL7::DataType::REAL
##
## Fractional numbers. Typically used whenever quantities are measured, 
## estimated, or computed from other real numbers. The typical representation 
## is decimal, where the number of significant decimal digits is known as the 
## precision. Real numbers are needed beyond integers whenever quantities of 
## the real world are measured, estimated, or computed from other real 
## numbers. The term "Real number" in this specification is used to mean that 
## fractional values are covered without necessarily implying the full set of 
## the mathematical real numbers.  
##***************************************************************************
package HL7::DataType::REAL;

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
		'_properties' => [],
		'_children' => [],
		_choices => {},
	};
	$self = bless ($self => $class);
	$self->set_serializer($serializer);
	$self->set_binding($data);

	return $self;
}

##***************************************************************************
## PACKAGE HL7::DataType::REAL
##
## This class based on HL7::DataType::QTY (with extension)
## 
## Fractional numbers. Typically used whenever quantities are measured, 
## estimated, or computed from other real numbers. The typical representation 
## is decimal, where the number of significant decimal digits is known as the 
## precision. Real numbers are needed beyond integers whenever quantities of 
## the real world are measured, estimated, or computed from other real 
## numbers. The term "Real number" in this specification is used to mean that 
## fractional values are covered without necessarily implying the full set of 
## the mathematical real numbers.  
##***************************************************************************
package HL7::DataType::REAL;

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
