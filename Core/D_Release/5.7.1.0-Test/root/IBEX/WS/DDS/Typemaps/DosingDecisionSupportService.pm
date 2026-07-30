
package IBEX::WS::DDS::Typemaps::DosingDecisionSupportService;
use strict;
use warnings;

our $typemap_1 = {
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult/IsHepaticImpairment' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'GetDoseMonograph/i_termid' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDoseStatusInformationResponse/GetDoseStatusInformationResult/IsDoseMonographAvailable' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult' => 'IBEX::WS::DDS::Types::DoseCheckResult',
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult/RouteDescription' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult/MSDPercentageVariance' => 'SOAP::WSDL::XSD::Typelib::Builtin::decimal',
               'DoSingleDoseMaxCheck/i_singledosecheckrequest/TermTypeID' => 'IBEX::WS::DDS::Types::TermTypeId',
               'Fault/faultcode' => 'SOAP::WSDL::XSD::Typelib::Builtin::anyURI',
               'DoSingleDoseMaxCheck/i_singledosecheckrequest' => 'IBEX::WS::DDS::Types::SingleDoseCheckRequest',
               'DosingDecisionSupportServiceFault/ErrorMessage' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDoseMonographResponse/GetDoseMonographResult' => 'IBEX::WS::DDS::Types::DoseMonograph',
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult/CustomizedDate' => 'SOAP::WSDL::XSD::Typelib::Builtin::dateTime',
               'DoSingleDoseMaxCheck/i_singledosecheckrequest/CustomizationSiteID' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'DoSingleDoseMaxCheck/i_singledosecheckrequest/RouteID' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDoseStatusInformationResponse/GetDoseStatusInformationResult/IsSingleMaxDoseAvailable' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'GetDoseStatusInformationResponse/GetDoseStatusInformationResult/DoseRoutes/DoseRoute/DoseStrUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDoseStatusInformationResponse/GetDoseStatusInformationResult/DoseRoutes/DoseRoute/DoseRouteID' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDoseStatusInformation/i_ageindays' => 'SOAP::WSDL::XSD::Typelib::Builtin::int',
               'GetDoseMonographResponse/GetDoseMonographResult/Content' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDoseStatusInformationResponse/GetDoseStatusInformationResult/IsWeightBased' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'GetDoseStatusInformation/i_termid' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult/DoseCheckStatus' => 'IBEX::WS::DDS::Types::DoseCheckStatusEnum',
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult/IsRenalImpairment' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'GetDoseStatusInformationResponse' => 'IBEX::WS::DDS::Elements::GetDoseStatusInformationResponse',
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult/RouteID' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'Fault/faultstring' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult/WeightLow' => 'SOAP::WSDL::XSD::Typelib::Builtin::decimal',
               'GetDoseStatusInformationResponse/GetDoseStatusInformationResult/IsBSABased' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'GetDoseMonographResponse/GetDoseMonographResult/IsCustomized' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'GetDoseMonograph/i_customsetid' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDoseStatusInformation/i_termtypeid/Value' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'Fault/detail' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDoseMonograph' => 'IBEX::WS::DDS::Elements::GetDoseMonograph',
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult/MDSAbsoluteVariance' => 'SOAP::WSDL::XSD::Typelib::Builtin::decimal',
               'DoSingleDoseMaxCheckResponse' => 'IBEX::WS::DDS::Elements::DoSingleDoseMaxCheckResponse',
               'DoSingleDoseMaxCheck/i_singledosecheckrequest/TermID' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDoseMonograph/i_termtypeid/Value' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult/MaxNTESingleDoseQuantityUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDoseStatusInformationResponse/GetDoseStatusInformationResult/IsCustomSingleMaxDoseAvailable' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'GetDoseMonograph/i_termtypeid' => 'IBEX::WS::DDS::Types::TermTypeId',
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult/MaxSingleDoseUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDoseStatusInformationResponse/GetDoseStatusInformationResult/IsCustomDoseMonographAvailable' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult/SourceMaxDoseStrength' => 'SOAP::WSDL::XSD::Typelib::Builtin::decimal',
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult/MaxSingleDoseAmount' => 'SOAP::WSDL::XSD::Typelib::Builtin::decimal',
               'GetDoseStatusInformationResponse/GetDoseStatusInformationResult/IsHepaticImpairment' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'GetDoseMonographResponse/GetDoseMonographResult/CustomizedAuthorName' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult/SourceMaxDoseStrengthUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDoseMonographResponse/GetDoseMonographResult/Source' => 'IBEX::WS::DDS::Types::DoseMonographSourceEnum',
               'DoSingleDoseMaxCheck/i_singledosecheckrequest/AgeInDays' => 'SOAP::WSDL::XSD::Typelib::Builtin::int',
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult/AgeInDaysLow' => 'SOAP::WSDL::XSD::Typelib::Builtin::int',
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult/IsCustomized' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'GetDoseStatusInformation' => 'IBEX::WS::DDS::Elements::GetDoseStatusInformation',
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult/AgeInDaysHigh' => 'SOAP::WSDL::XSD::Typelib::Builtin::int',
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult/UnableToCheckMessage' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'DoSingleDoseMaxCheck/i_singledosecheckrequest/BSA' => 'SOAP::WSDL::XSD::Typelib::Builtin::decimal',
               'GetDoseStatusInformationResponse/GetDoseStatusInformationResult' => 'IBEX::WS::DDS::Types::DoseStatusInformation',
               'DoSingleDoseMaxCheck/i_singledosecheckrequest/UseCustomization' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult/ExceededNTEDoseMax' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'GetDoseStatusInformationResponse/GetDoseStatusInformationResult/DefaultDoseStrUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDoseStatusInformationResponse/GetDoseStatusInformationResult/DoseRoutes/DoseRoute' => 'IBEX::WS::DDS::Types::DoseRoute',
               'DosingDecisionSupportServiceFault/ErrorID' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult/MaxNTESingleDoseQuantity' => 'SOAP::WSDL::XSD::Typelib::Builtin::decimal',
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult/CustomizedAuthorName' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult/MaxNTESingleDoseStrength' => 'SOAP::WSDL::XSD::Typelib::Builtin::decimal',
               'DoSingleDoseMaxCheck/i_singledosecheckrequest/DoseUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult/MaxNTESingleDoseStrengthUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'Fault' => 'SOAP::WSDL::SOAP::Typelib::Fault11',
               'DoSingleDoseMaxCheck/i_singledosecheckrequest/TermTypeID/Value' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDoseStatusInformationResponse/GetDoseStatusInformationResult/IsRouteRequired' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'GetDoseStatusInformationResponse/GetDoseStatusInformationResult/IsRenalImpairment' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'DosingDecisionSupportServiceFault' => 'IBEX::WS::DDS::Elements::DosingDecisionSupportServiceFault',
               'Fault/faultactor' => 'SOAP::WSDL::XSD::Typelib::Builtin::token',
               'GetDoseStatusInformationResponse/GetDoseStatusInformationResult/DefaultDoseQtyUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'DoSingleDoseMaxCheck' => 'IBEX::WS::DDS::Elements::DoSingleDoseMaxCheck',
               'DoSingleDoseMaxCheck/i_singledosecheckrequest/DoseAmount' => 'SOAP::WSDL::XSD::Typelib::Builtin::decimal',
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult/IsWeightBased' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'GetDoseMonographResponse/GetDoseMonographResult/CustomizedDate' => 'SOAP::WSDL::XSD::Typelib::Builtin::dateTime',
               'GetDoseStatusInformation/i_routeid' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult/WeightHigh' => 'SOAP::WSDL::XSD::Typelib::Builtin::decimal',
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult/IsBSABased' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'GetDoseStatusInformationResponse/GetDoseStatusInformationResult/DoseRoutes' => 'IBEX::WS::DDS::Types::ArrayOfDoseRoute',
               'GetDoseMonographResponse' => 'IBEX::WS::DDS::Elements::GetDoseMonographResponse',
               'DoSingleDoseMaxCheck/i_singledosecheckrequest/WeightInKG' => 'SOAP::WSDL::XSD::Typelib::Builtin::decimal',
               'GetDoseStatusInformation/i_termtypeid' => 'IBEX::WS::DDS::Types::TermTypeId',
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult/SourceMaxDoseQuantityUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'DoSingleDoseMaxCheckResponse/DoSingleDoseMaxCheckResult/SourceMaxDoseQuantity' => 'SOAP::WSDL::XSD::Typelib::Builtin::decimal',
               'GetDoseStatusInformationResponse/GetDoseStatusInformationResult/DoseRoutes/DoseRoute/DoseQtyUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string'
             };
;

sub get_class {
  my $name = join '/', @{ $_[1] };
  return $typemap_1->{ $name };
}

sub get_typemap {
    return $typemap_1;
}

1;

__END__

__END__

=pod

=head1 NAME

IBEX::WS::DDS::Typemaps::DosingDecisionSupportService - typemap for DosingDecisionSupportService

=head1 DESCRIPTION

Typemap created by SOAP::WSDL for map-based SOAP message parsers.

=cut

