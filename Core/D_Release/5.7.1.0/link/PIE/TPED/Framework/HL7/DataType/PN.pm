#############################################################################
## PACKAGE HL7::DataType::PN
##
## This class based on HL7::DataType::EN (with extension)
## 
## A name for a person. A sequence of name parts, such as given name or family 
## name, prefix, suffix, etc. PN differs from EN because the qualifier type 
## cannot include LS (Legal Status).  
#############################################################################
package HL7::DataType::PN;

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
				['HL7::DataType::EN::Delimiter', 'delimiter', , 0],
				['HL7::DataType::EN::Family', 'family', , 0],
				['HL7::DataType::EN::Given', 'given', , 0],
				['HL7::DataType::EN::Prefix', 'prefix', , 0],
				['HL7::DataType::EN::Suffix', 'suffix', , 0],
			],
		},
	};
	$self = bless ($self => $class);
	$self->set_serializer($serializer);
	$self->set_binding($data);

	return $self;
}


1;

__END__
