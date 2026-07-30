#############################################################################
## PACKAGE HL7::DataType::ENXP
##
## This class based on HL7::DataType::ST (with extension)
## 
## A character string token representing a part of a name. May have a type 
## code signifying the role of the part in the whole entity name, and a 
## qualifier code for more detail about the name part type. Typical name parts 
## for person names are given names, and family names, titles, etc.  
#############################################################################
package HL7::DataType::ENXP;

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
			['HL7::DataType::BinaryDataEncoding', 'representation', 0, 'TXT', undef, undef, 0],
			['HL7::DataType::CS', 'mediaType', 0, 'text/plain', undef, undef, 0],
			['HL7::DataType::CS', 'language', 0, undef, undef, undef, 0],
			['HL7::Vocabulary::CompressionAlgorithm', 'compression', 0, undef, undef, undef, 1],
			['HL7::DataType::BIN', 'integrityCheck', 0, undef, undef, undef, 1],
			['HL7::Vocabulary::IntegrityCheckAlgorithm', 'integrityCheckAlgorithm', 0, undef, undef, undef, 1],
			['HL7::Vocabulary::EntityNamePartType', 'partType', 0, undef, undef, undef, 0],
			['HL7::Vocabulary::EntityNamePartQualifier', 'qualifier', 0, undef, undef, undef, 0],
		],
		'_children' => [
			['HL7::DataType::TEL', 'reference', 0, 0],
			['HL7::DataType::ED', 'thumbnail', 0, 0],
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
