#############################################################################
## NAMESPACE HL7::DataType::ADXP
#############################################################################
use strict;

use HL7::DataType;
use HL7::DataType::BinaryDataEncoding;

##***************************************************************************
## PACKAGE HL7::DataType::ADXP
##
## This class based on HL7::DataType::ST (with extension)
## 
## A character string that may have a type-tag signifying its role in the 
## address. Typical parts that exist in about every address are street, house 
## number, or post box, postal code, city, country but other roles may be 
## defined regionally, nationally, or on an enterprise level (e.g. in military 
## addresses). Addresses are usually broken up into lines, which are indicated 
## by special line-breaking delimiter elements (e.g., DEL).  
##***************************************************************************
package HL7::DataType::ADXP;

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
			['HL7::Vocabulary::AddressPartType', 'partType', 0, undef, undef, undef, 0],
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

##***************************************************************************
## PACKAGE HL7::DataType::ADXP::Delimiter
##
## This class based on HL7::DataType::ADXP (with restriction)
##***************************************************************************
package HL7::DataType::ADXP::Delimiter;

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
			['HL7::Vocabulary::AddressPartType', 'partType', 0, 'DEL', undef, undef, 0],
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

##***************************************************************************
## PACKAGE HL7::DataType::ADXP::Country
##
## This class based on HL7::DataType::ADXP (with restriction)
##***************************************************************************
package HL7::DataType::ADXP::Country;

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
			['HL7::Vocabulary::AddressPartType', 'partType', 0, 'CNT', undef, undef, 0],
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

##***************************************************************************
## PACKAGE HL7::DataType::ADXP::State
##
## This class based on HL7::DataType::ADXP (with restriction)
##***************************************************************************
package HL7::DataType::ADXP::State;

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
			['HL7::Vocabulary::AddressPartType', 'partType', 0, 'STA', undef, undef, 0],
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

##***************************************************************************
## PACKAGE HL7::DataType::ADXP::County
##
## This class based on HL7::DataType::ADXP (with restriction)
##***************************************************************************
package HL7::DataType::ADXP::County;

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
			['HL7::Vocabulary::AddressPartType', 'partType', 0, 'CPA', undef, undef, 0],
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

##***************************************************************************
## PACKAGE HL7::DataType::ADXP::City
##
## This class based on HL7::DataType::ADXP (with restriction)
##***************************************************************************
package HL7::DataType::ADXP::City;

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
			['HL7::Vocabulary::AddressPartType', 'partType', 0, 'CTY', undef, undef, 0],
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

##***************************************************************************
## PACKAGE HL7::DataType::ADXP::PostalCode
##
## This class based on HL7::DataType::ADXP (with restriction)
##***************************************************************************
package HL7::DataType::ADXP::PostalCode;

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
			['HL7::Vocabulary::AddressPartType', 'partType', 0, 'ZIP', undef, undef, 0],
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

##***************************************************************************
## PACKAGE HL7::DataType::ADXP::StreetAddressLine
##
## This class based on HL7::DataType::ADXP (with restriction)
##***************************************************************************
package HL7::DataType::ADXP::StreetAddressLine;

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
			['HL7::Vocabulary::AddressPartType', 'partType', 0, 'SAL', undef, undef, 0],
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

##***************************************************************************
## PACKAGE HL7::DataType::ADXP::HouseNumber
##
## This class based on HL7::DataType::ADXP (with restriction)
##***************************************************************************
package HL7::DataType::ADXP::HouseNumber;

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
			['HL7::Vocabulary::AddressPartType', 'partType', 0, 'BNR', undef, undef, 0],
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

##***************************************************************************
## PACKAGE HL7::DataType::ADXP::HouseNumberNumeric
##
## This class based on HL7::DataType::ADXP (with restriction)
##***************************************************************************
package HL7::DataType::ADXP::HouseNumberNumeric;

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
			['HL7::Vocabulary::AddressPartType', 'partType', 0, 'BNN', undef, undef, 0],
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

##***************************************************************************
## PACKAGE HL7::DataType::ADXP::Direction
##
## This class based on HL7::DataType::ADXP (with restriction)
##***************************************************************************
package HL7::DataType::ADXP::Direction;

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
			['HL7::Vocabulary::AddressPartType', 'partType', 0, 'DIR', undef, undef, 0],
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

##***************************************************************************
## PACKAGE HL7::DataType::ADXP::StreetName
##
## This class based on HL7::DataType::ADXP (with restriction)
##***************************************************************************
package HL7::DataType::ADXP::StreetName;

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
			['HL7::Vocabulary::AddressPartType', 'partType', 0, 'STR', undef, undef, 0],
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

##***************************************************************************
## PACKAGE HL7::DataType::ADXP::StreetNameBase
##
## This class based on HL7::DataType::ADXP (with restriction)
##***************************************************************************
package HL7::DataType::ADXP::StreetNameBase;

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
			['HL7::Vocabulary::AddressPartType', 'partType', 0, 'STB', undef, undef, 0],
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

##***************************************************************************
## PACKAGE HL7::DataType::ADXP::StreetNameType
##
## This class based on HL7::DataType::ADXP (with restriction)
##***************************************************************************
package HL7::DataType::ADXP::StreetNameType;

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
			['HL7::Vocabulary::AddressPartType', 'partType', 0, 'STTYP', undef, undef, 0],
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

##***************************************************************************
## PACKAGE HL7::DataType::ADXP::AdditionalLocator
##
## This class based on HL7::DataType::ADXP (with restriction)
##***************************************************************************
package HL7::DataType::ADXP::AdditionalLocator;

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
			['HL7::Vocabulary::AddressPartType', 'partType', 0, 'ADL', undef, undef, 0],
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

##***************************************************************************
## PACKAGE HL7::DataType::ADXP::UnitID
##
## This class based on HL7::DataType::ADXP (with restriction)
##***************************************************************************
package HL7::DataType::ADXP::UnitID;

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
			['HL7::Vocabulary::AddressPartType', 'partType', 0, 'UNID', undef, undef, 0],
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

##***************************************************************************
## PACKAGE HL7::DataType::ADXP::UnitType
##
## This class based on HL7::DataType::ADXP (with restriction)
##***************************************************************************
package HL7::DataType::ADXP::UnitType;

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
			['HL7::Vocabulary::AddressPartType', 'partType', 0, 'UNIT', undef, undef, 0],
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

##***************************************************************************
## PACKAGE HL7::DataType::ADXP::CareOf
##
## This class based on HL7::DataType::ADXP (with restriction)
##***************************************************************************
package HL7::DataType::ADXP::CareOf;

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
			['HL7::Vocabulary::AddressPartType', 'partType', 0, 'CAR', undef, undef, 0],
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

##***************************************************************************
## PACKAGE HL7::DataType::ADXP::CensusTract
##
## This class based on HL7::DataType::ADXP (with restriction)
##***************************************************************************
package HL7::DataType::ADXP::CensusTract;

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
			['HL7::Vocabulary::AddressPartType', 'partType', 0, 'CEN', undef, undef, 0],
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

##***************************************************************************
## PACKAGE HL7::DataType::ADXP::DeliveryAddressLine
##
## This class based on HL7::DataType::ADXP (with restriction)
##***************************************************************************
package HL7::DataType::ADXP::DeliveryAddressLine;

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
			['HL7::Vocabulary::AddressPartType', 'partType', 0, 'DAL', undef, undef, 0],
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

##***************************************************************************
## PACKAGE HL7::DataType::ADXP::DeliveryInstallationType
##
## This class based on HL7::DataType::ADXP (with restriction)
##***************************************************************************
package HL7::DataType::ADXP::DeliveryInstallationType;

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
			['HL7::Vocabulary::AddressPartType', 'partType', 0, 'DINST', undef, undef, 0],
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

##***************************************************************************
## PACKAGE HL7::DataType::ADXP::DeliveryInstallationArea
##
## This class based on HL7::DataType::ADXP (with restriction)
##***************************************************************************
package HL7::DataType::ADXP::DeliveryInstallationArea;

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
			['HL7::Vocabulary::AddressPartType', 'partType', 0, 'DINSTA', undef, undef, 0],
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

##***************************************************************************
## PACKAGE HL7::DataType::ADXP::DeliveryInstallationQualifier
##
## This class based on HL7::DataType::ADXP (with restriction)
##***************************************************************************
package HL7::DataType::ADXP::DeliveryInstallationQualifier;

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
			['HL7::Vocabulary::AddressPartType', 'partType', 0, 'DINSTQ', undef, undef, 0],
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

##***************************************************************************
## PACKAGE HL7::DataType::ADXP::DeliveryMode
##
## This class based on HL7::DataType::ADXP (with restriction)
##***************************************************************************
package HL7::DataType::ADXP::DeliveryMode;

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
			['HL7::Vocabulary::AddressPartType', 'partType', 0, 'DMOD', undef, undef, 0],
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

##***************************************************************************
## PACKAGE HL7::DataType::ADXP::DeliveryModeIdentifier
##
## This class based on HL7::DataType::ADXP (with restriction)
##***************************************************************************
package HL7::DataType::ADXP::DeliveryModeIdentifier;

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
			['HL7::Vocabulary::AddressPartType', 'partType', 0, 'DMODID', undef, undef, 0],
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

##***************************************************************************
## PACKAGE HL7::DataType::ADXP::BuildingNumberSuffix
##
## This class based on HL7::DataType::ADXP (with restriction)
##***************************************************************************
package HL7::DataType::ADXP::BuildingNumberSuffix;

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
			['HL7::Vocabulary::AddressPartType', 'partType', 0, 'BNS', undef, undef, 0],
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

##***************************************************************************
## PACKAGE HL7::DataType::ADXP::PostBox
##
## This class based on HL7::DataType::ADXP (with restriction)
##***************************************************************************
package HL7::DataType::ADXP::PostBox;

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
			['HL7::Vocabulary::AddressPartType', 'partType', 0, 'POB', undef, undef, 0],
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

##***************************************************************************
## PACKAGE HL7::DataType::ADXP::Precinct
##
## This class based on HL7::DataType::ADXP (with restriction)
##***************************************************************************
package HL7::DataType::ADXP::Precinct;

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
			['HL7::Vocabulary::AddressPartType', 'partType', 0, 'PRE', undef, undef, 0],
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
