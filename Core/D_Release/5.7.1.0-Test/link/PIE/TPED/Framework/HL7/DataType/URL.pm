#############################################################################
## PACKAGE HL7::DataType::URL
##
## This class based on HL7::DataType::ANY (with extension)
## 
## A telecommunications address specified according to Internet standard RFC 
## 1738 [http://www.ietf.org/rfc/rfc1738.txt]. The URL specifies the protocol 
## and the contact point defined by that protocol for the resource. Notable 
## uses of the telecommunication address data type are for telephone and 
## telefax numbers, e-mail addresses, Hypertext references, FTP references, 
## etc.  
#############################################################################
package HL7::DataType::URL;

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
			['HL7::DataType::URL', 'value', 0, undef, undef, undef, 0],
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
