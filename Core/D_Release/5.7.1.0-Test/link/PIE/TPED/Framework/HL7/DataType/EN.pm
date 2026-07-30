#############################################################################
## PACKAGE HL7::DataType::EN
##
## This class based on HL7::DataType::ANY (with extension)
## 
## A name for a person, organization, place or thing. A sequence of name 
## parts, such as given name or family name, prefix, suffix, etc. Examples for 
## entity name values are "Jim Bob Walton, Jr.", "Health Level Seven, Inc.", 
## "Lake Tahoe", etc. An entity name may be as simple as a character string or 
## may consist of several entity name parts, such as, "Jim", "Bob", "Walton", 
## and "Jr.", "Health Level Seven" and "Inc.", "Lake" and "Tahoe".  
#############################################################################
package HL7::DataType::EN;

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
			['HL7::Vocabulary::EntityNameUse', 'use', 0, undef, undef, undef, 0],
		],
		'_children' => [
			['_choice', '_selectDelimiter', 0, -1],
			['HL7::DataType::IVL_TS', 'validTime', 0, 1],
		],
		_choices => {
			'_selectDelimiter' => [
				['HL7::DataType::EnDelimiter', 'delimiter', , 0],
				['HL7::DataType::EnFamily', 'family', , 0],
				['HL7::DataType::EnGiven', 'given', , 0],
				['HL7::DataType::EnPrefix', 'prefix', , 0],
				['HL7::DataType::EnSuffix', 'suffix', , 0],
			],
		},
	};
	$self = bless ($self => $class);
	$self->set_serializer($serializer);
	$self->set_binding($data);

	return $self;
}

#############################################################################
## PACKAGE HL7::DataType::EN::Delimiter
##
## This class based on HL7::DataType::ENXP (with restriction)
#############################################################################
package HL7::DataType::EN::Delimiter;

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
			['HL7::Vocabulary::EntityNamePartQualifier', 'qualifier', 0, undef, undef, undef, 0],
			['HL7::Vocabulary::EntityNamePartType', 'partType', 0, 'DEL', undef, undef, 0],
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

#############################################################################
## PACKAGE HL7::DataType::EN::Family
##
## This class based on HL7::DataType::ENXP (with restriction)
#############################################################################
package HL7::DataType::EN::Family;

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
			['HL7::Vocabulary::EntityNamePartQualifier', 'qualifier', 0, undef, undef, undef, 0],
			['HL7::Vocabulary::EntityNamePartType', 'partType', 0, 'FAM', undef, undef, 0],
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

#############################################################################
## PACKAGE HL7::DataType::EN::Given
##
## This class based on HL7::DataType::ENXP (with restriction)
#############################################################################
package HL7::DataType::EN::Given;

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
			['HL7::Vocabulary::EntityNamePartQualifier', 'qualifier', 0, undef, undef, undef, 0],
			['HL7::Vocabulary::EntityNamePartType', 'partType', 0, 'GIV', undef, undef, 0],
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

#############################################################################
## PACKAGE HL7::DataType::EN::Prefix
##
## This class based on HL7::DataType::ENXP (with restriction)
#############################################################################
package HL7::DataType::EN::Prefix;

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
			['HL7::Vocabulary::EntityNamePartQualifier', 'qualifier', 0, undef, undef, undef, 0],
			['HL7::Vocabulary::EntityNamePartType', 'partType', 0, 'PFX', undef, undef, 0],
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

#############################################################################
## PACKAGE HL7::DataType::EN::Suffix
##
## This class based on HL7::DataType::ENXP (with restriction)
#############################################################################
package HL7::DataType::EN::Suffix;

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
			['HL7::Vocabulary::EntityNamePartQualifier', 'qualifier', 0, undef, undef, undef, 0],
			['HL7::Vocabulary::EntityNamePartType', 'partType', 0, 'SFX', undef, undef, 0],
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
