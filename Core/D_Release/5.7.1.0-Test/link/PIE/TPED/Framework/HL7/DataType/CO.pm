#############################################################################
## PACKAGE HL7::DataType::CO
##
## This class based on HL7::DataType::CV (with extension)
## 
## Coded data, where the domain from which the codeset comes is ordered. The 
## Coded Ordinal data type adds semantics related to ordering so that models 
## that make use of such domains may introduce model elements that involve 
## statements about the order of the terms in a domain.  
#############################################################################
package HL7::DataType::CO;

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
			['HL7::DataType::CS', 'code', 0, undef, undef, undef, 0],
			['HL7::DataType::UID', 'codeSystem', 0, undef, undef, undef, 0],
			['HL7::DataType::ST', 'codeSystemName', 0, undef, undef, undef, 0],
			['HL7::DataType::ST', 'codeSystemVersion', 0, undef, undef, undef, 0],
			['HL7::DataType::ST', 'displayName', 0, undef, undef, undef, 0],
		],
		'_children' => [
			['HL7::DataType::CR', 'qualifier', 0, 0],
			['HL7::DataType::ED', 'originalText', 0, 1],
			['HL7::DataType::CD', 'translation', 0, 0],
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
