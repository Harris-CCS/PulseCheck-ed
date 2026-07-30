#############################################################################
## PACKAGE HL7::DataType::Thumbnail
##
## This class based on HL7::DataType::ED (with restriction)
## 
## A thumbnail is an abbreviated rendition of the full data. A thumbnail 
## requires significantly fewer resources than the full data, while still 
## maintaining some distinctive similarity with the full data. A thumbnail is 
## typically used with by-reference encapsulated data. It allows a user to 
## select data more efficiently before actually downloading through the 
## reference.  
#############################################################################
package HL7::DataType::Thumbnail;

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
			['HL7::DataType::Thumbnail', 'thumbnail', 0, 0],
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
