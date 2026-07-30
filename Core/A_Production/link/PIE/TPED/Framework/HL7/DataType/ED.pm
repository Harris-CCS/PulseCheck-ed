#############################################################################
## PACKAGE HL7::DataType::ED
##
## This class based on HL7::DataType::BIN (with extension)
## 
## Data that is primarily intended for human interpretation or for further 
## machine processing is outside the scope of HL7. This includes unformatted 
## or formatted written language, multimedia data, or structured information 
## as defined by a different standard (e.g., XML-signatures.) Instead of the 
## data itself, an ED may contain only a reference (see TEL.) Note that the ST 
## data type is a specialization of the ED data type when the ED media type is 
## text/plain.  
#############################################################################
package HL7::DataType::ED;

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
			['HL7::DataType::CS', 'mediaType', 0, undef, 'text/plain', undef, 0],
			['HL7::DataType::CS', 'language', 0, undef, undef, undef, 0],
			['HL7::Vocabulary::CompressionAlgorithm', 'compression', 0, undef, undef, undef, 0],
			['HL7::DataType::BIN', 'integrityCheck', 0, undef, undef, undef, 0],
			['HL7::Vocabulary::IntegrityCheckAlgorithm', 'integrityCheckAlgorithm', 0, undef, 'SHA-1', undef, 0],
		],
		'_children' => [
			['HL7::DataType::TEL', 'reference', 0, 1],
			['HL7::DataType::Thumbnail', 'thumbnail', 0, 1],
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
