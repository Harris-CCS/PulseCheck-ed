#############################################################################
## PACKAGE HL7::DataType::RUID
##
## This class based on http://www.w3.org/2001/XMLSchema::String (with 
## restriction)
## 
## HL7 reserved identifiers are strings consisting only of (US-ASCII) letters, 
## digits and hyphens, where the first character must be a letter. HL7 may 
## assign these reserved identifiers as mnemonic identifiers for major 
## concepts of interest to HL7.  
#############################################################################
package HL7::DataType::RUID;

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
		'_properties' => [],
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
