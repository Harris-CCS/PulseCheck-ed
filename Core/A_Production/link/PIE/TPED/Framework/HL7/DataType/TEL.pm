#############################################################################
## PACKAGE HL7::DataType::TEL
##
## This class based on HL7::DataType::URL (with extension)
## 
## A telephone number (voice or fax), e-mail address, or other locator for a 
## resource (information or service) mediated by telecommunication equipment. 
## The address is specified as a Universal Resource Locator (URL) qualified by 
## time specification and use codes that help in deciding which address to use 
## for a given time and purpose.  
#############################################################################
package HL7::DataType::TEL;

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
			['HL7::Vocabulary::TelecommunicationAddressUse', 'use', 0, undef, undef, undef, 0],
		],
		'_children' => [
			['HL7::DataType::SXCM_TS', 'useablePeriod', 0, -1],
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
