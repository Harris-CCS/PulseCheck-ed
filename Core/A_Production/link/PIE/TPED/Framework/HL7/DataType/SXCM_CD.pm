#############################################################################
## PACKAGE HL7::DataType::SXCM_CD
##
## This class based on HL7::DataType::CD (with extension)
#############################################################################
package HL7::DataType::SXCM_CD;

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
			['HL7::DataType::CS', 'code', 0, undef, undef, undef, 0],
			['HL7::DataType::UID', 'codeSystem', 0, undef, undef, undef, 0],
			['HL7::DataType::ST', 'codeSystemName', 0, undef, undef, undef, 0],
			['HL7::DataType::ST', 'codeSystemVersion', 0, undef, undef, undef, 0],
			['HL7::DataType::ST', 'displayName', 0, undef, undef, undef, 0],
			['HL7::Vocabulary::SetOperator', 'operator', 0, undef, 'I', undef, 0],
		],
		'_children' => [
			['HL7::DataType::ED', 'originalText', 0, 1],
			['HL7::DataType::CR', 'qualifier', 0, -1],
			['HL7::DataType::CD', 'translation', 0, -1],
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
