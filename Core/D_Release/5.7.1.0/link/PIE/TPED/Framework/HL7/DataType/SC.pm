#############################################################################
## PACKAGE HL7::DataType::SC
##
## This class based on HL7::DataType::ST (with extension)
## 
## A ST that optionally may have a code attached. The text must always be 
## present if a code is present. The code is often a local code.  
#############################################################################
package HL7::DataType::SC;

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
			['HL7::DataType::CS', 'code', 0, undef, undef, undef, 0],
			['HL7::DataType::UID', 'codeSystem', 0, undef, undef, undef, 0],
			['HL7::DataType::ST', 'codeSystemName', 0, undef, undef, undef, 0],
			['HL7::DataType::ST', 'codeSystemVersion', 0, undef, undef, undef, 0],
			['HL7::DataType::ST', 'displayName', 0, undef, undef, undef, 0],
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
