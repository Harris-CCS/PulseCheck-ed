#############################################################################
## PACKAGE HL7::DataType::EIVLEvent
##
## This class based on HL7::DataType::CE (with restriction)
## 
## A code for a common (periodical) activity of daily living based on which 
## the event related periodic interval is specified.  
#############################################################################
package HL7::DataType::EIVLEvent;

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
			['HL7::DataType::ST', 'codeSystemVersion', 0, undef, undef, undef, 0],
			['HL7::DataType::ST', 'displayName', 0, undef, undef, undef, 0],
			['HL7::Vocabulary::TimingEvent', 'code', 0, undef, undef, undef, 0],
			['HL7::DataType::UID', 'codeSystem', 0, '2.16.840.1.113883.5.139', undef, undef, 0],
			['HL7::DataType::ST', 'codeSystemName', 0, 'TimingEvent', undef, undef, 0],
		],
		'_children' => [
			['HL7::DataType::ED', 'originalText', 0, 1],
			['HL7::DataType::CR', 'qualifier', 0, 0],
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
