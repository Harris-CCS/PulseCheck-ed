#############################################################################
## PACKAGE HL7::DataType::CD
##
## This class based on HL7::DataType::ANY (with extension)
## 
## A concept descriptor represents any kind of concept usually by giving a 
## code defined in a code system. A concept descriptor can contain the 
## original text or phrase that served as the basis of the coding and one or 
## more translations into different coding systems. A concept descriptor can 
## also contain qualifiers to describe, e.g., the concept of a "left foot" as 
## a postcoordinated term built from the primary code "FOOT" and the qualifier 
## "LEFT". In exceptional cases, the concept descriptor need not contain a 
## code but only the original text describing that concept.  
#############################################################################
package HL7::DataType::CD;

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
			['HL7::DataType::ED', 'originalText', 0, 1],
			['HL7::DataType::CR', 'qualifier', 0, -1],
			['HL7::DataType::CD', 'translation', 0, -1],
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
