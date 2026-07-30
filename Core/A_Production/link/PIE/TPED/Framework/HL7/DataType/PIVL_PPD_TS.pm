#############################################################################
## PACKAGE HL7::DataType::PIVL_PPD_TS
##
## This class based on HL7::DataType::SXCM_PPD_TS (with extension)
## 
## Note: because this type is defined as an extension of SXCM_T, all of the 
## attributes and elements accepted for T are also accepted by this 
## definition. However, they are NOT allowed by the normative description of 
## this type. Unfortunately, we cannot write a general purpose schematron 
## contraints to provide that extra validation, thus applications must be 
## aware that instance (fragments) that pass validation with this might might 
## still not be legal.  
#############################################################################
package HL7::DataType::PIVL_PPD_TS;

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
			['HL7::DataType::TS', 'value', 0, undef, undef, undef, 0],
			['HL7::Vocabulary::ProbabilityDistributionType', 'distributionType', 0, undef, undef, undef, 0],
			['HL7::Vocabulary::SetOperator', 'operator', 0, undef, 'I', undef, 0],
			['HL7::Vocabulary::CalendarCycle', 'alignment', 0, undef, undef, undef, 0],
			['HL7::DataType::BL', 'institutionSpecified', 0, undef, 'false', undef, 0],
		],
		'_children' => [
			['HL7::DataType::PQ', 'standardDeviation', 0, 1],
			['HL7::DataType::IVL_PPD_TS', 'phase', 0, 1],
			['HL7::DataType::PPD_PQ', 'period', 0, 1],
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
