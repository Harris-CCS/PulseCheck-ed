
package IBEX::WS::DDS::Typemaps::DDSService;
use strict;
use warnings;

our $typemap_1 = {
               'DoSingleDMaxCheckResponse/DoSingleDMaxCheckResult/CustomizedDate' => 'SOAP::WSDL::XSD::Typelib::Builtin::dateTime',
               'GetDStatusInformationResponse/GetDStatusInformationResult/IsWeightBased' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'GetDStatusInformation/i_termtypeid/Value' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'DoSingleDMaxCheckResponse/DoSingleDMaxCheckResult/UnableToCheckMessage' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'Fault/detail/DosingDecisionSupportServiceFault/ErrorMessage' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDMonographResponse/GetDMonographResult' => 'IBEX::WS::DDS::Types::DMonograph',
               'DoSingleDMaxCheckResponse/DoSingleDMaxCheckResult/CustomizedAuthorName' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'DoSingleDMaxCheckResponse/DoSingleDMaxCheckResult' => 'IBEX::WS::DDS::Types::DCheckResult',
               'GetDMonographResponse/GetDMonographResult/Source' => 'IBEX::WS::DDS::Types::DMonographSourceEnum',
               'Fault/faultcode' => 'SOAP::WSDL::XSD::Typelib::Builtin::anyURI',
               'GetDMonographResponse/GetDMonographResult/IsCustomized' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'DoSingleDMaxCheckResponse/DoSingleDMaxCheckResult/IsHepaticImpairment' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'DoSingleDMaxCheckResponse/DoSingleDMaxCheckResult/IsRenialImpairment' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'GetDMonographResponse' => 'IBEX::WS::DDS::Elements::GetDMonographResponse',
               'Fault/detail/DosingDecisionSupportServiceFault' => 'IBEX::WS::DDS::Elements::DosingDecisionSupportServiceFault',
               'DoSingleDMaxCheckResponse/DoSingleDMaxCheckResult/RouteID' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'DoSingleDMaxCheck/i_singledcheckrequest/TermID' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'DoSingleDMaxCheckResponse/DoSingleDMaxCheckResult/WeightHigh' => 'SOAP::WSDL::XSD::Typelib::Builtin::int',
               'GetDStatusInformationResponse/GetDStatusInformationResult/IsRenialImpairment' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'GetDStatusInformationResponse/GetDStatusInformationResult/DRoutes/DRoute/DUnitType' => 'IBEX::WS::DDS::Types::DUnitTypeEnum',
               'DoSingleDMaxCheck/i_singledcheckrequest/DUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDStatusInformation/i_termid' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDMonograph/i_termid' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDStatusInformation/i_termtypeid' => 'IBEX::WS::DDS::Types::TermTypeId',
               'DoSingleDMaxCheckResponse' => 'IBEX::WS::DDS::Elements::DoSingleDMaxCheckResponse',
               'DoSingleDMaxCheckResponse/DoSingleDMaxCheckResult/SourceMaxDUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDMonographResponse/GetDMonographResult/CustomizedDate' => 'SOAP::WSDL::XSD::Typelib::Builtin::dateTime',
               'GetDStatusInformationResponse/GetDStatusInformationResult/DRoutes/DRoute/DUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'DoSingleDMaxCheck/i_singledcheckrequest/TermTypeID/Value' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'DoSingleDMaxCheck/i_singledcheckrequest/AgeInDays' => 'SOAP::WSDL::XSD::Typelib::Builtin::int',
               'Fault/faultstring' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDStatusInformation/i_ageindays' => 'SOAP::WSDL::XSD::Typelib::Builtin::int',
               'DoSingleDMaxCheckResponse/DoSingleDMaxCheckResult/DCheckStatus' => 'IBEX::WS::DDS::Types::DCheckStatusEnum',
               'DoSingleDMaxCheckResponse/DoSingleDMaxCheckResult/AgeInDaysLow' => 'SOAP::WSDL::XSD::Typelib::Builtin::int',
               'DoSingleDMaxCheck/i_singledcheckrequest/CustomizationSiteID' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDStatusInformationResponse/GetDStatusInformationResult/IsSingleMaxDAvailable' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'GetDStatusInformation' => 'IBEX::WS::DDS::Elements::GetDStatusInformation',
               'Fault/detail' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDStatusInformationResponse/GetDStatusInformationResult/IsCustomDMonographAvailable' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'DoSingleDMaxCheckResponse/DoSingleDMaxCheckResult/AgeInDaysHigh' => 'SOAP::WSDL::XSD::Typelib::Builtin::int',
               'DoSingleDMaxCheck/i_singledcheckrequest/WeightInKG' => 'SOAP::WSDL::XSD::Typelib::Builtin::double',
               'DoSingleDMaxCheckResponse/DoSingleDMaxCheckResult/MSDPercentageVariance' => 'SOAP::WSDL::XSD::Typelib::Builtin::double',
               'DoSingleDMaxCheckResponse/DoSingleDMaxCheckResult/IsBSABased' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'DoSingleDMaxCheck/i_singledcheckrequest/RouteID' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'DoSingleDMaxCheckResponse/DoSingleDMaxCheckResult/MDSAbsoluteVariance' => 'SOAP::WSDL::XSD::Typelib::Builtin::double',
               'DoSingleDMaxCheck/i_singledcheckrequest/UseCustomization' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'DDSServiceFault/ErrorID' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDStatusInformationResponse/GetDStatusInformationResult' => 'IBEX::WS::DDS::Types::DStatusInformation',
               'GetDStatusInformationResponse/GetDStatusInformationResult/DefaultDUnitType' => 'IBEX::WS::DDS::Types::DUnitTypeEnum',
               'GetDMonograph/i_termtypeid/Value' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDStatusInformation/i_routeid' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'DoSingleDMaxCheckResponse/DoSingleDMaxCheckResult/SourceMaxDAmount' => 'SOAP::WSDL::XSD::Typelib::Builtin::double',
               'DoSingleDMaxCheckResponse/DoSingleDMaxCheckResult/MaxSingleDAmount' => 'SOAP::WSDL::XSD::Typelib::Builtin::double',
               'GetDMonograph/i_termtypeid' => 'IBEX::WS::DDS::Types::TermTypeId',
               'DoSingleDMaxCheckResponse/DoSingleDMaxCheckResult/MaxSingleDUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDStatusInformationResponse/GetDStatusInformationResult/DRoutes/DRoute' => 'IBEX::WS::DDS::Types::DRoute',
               'DDSServiceFault' => 'IBEX::WS::DDS::Elements::DDSServiceFault',
               'GetDMonographResponse/GetDMonographResult/CustomizedAuthorName' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDMonographResponse/GetDMonographResult/Content' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDStatusInformationResponse' => 'IBEX::WS::DDS::Elements::GetDStatusInformationResponse',
               'DoSingleDMaxCheckResponse/DoSingleDMaxCheckResult/WeightLow' => 'SOAP::WSDL::XSD::Typelib::Builtin::int',
               'GetDStatusInformationResponse/GetDStatusInformationResult/DRoutes' => 'IBEX::WS::DDS::Types::ArrayOfDRoute',
               'GetDStatusInformationResponse/GetDStatusInformationResult/IsRouteRequired' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'DDSServiceFault/ErrorMessage' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'Fault/detail/DosingDecisionSupportServiceFault/ErrorID' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDStatusInformationResponse/GetDStatusInformationResult/IsBSABased' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'DoSingleDMaxCheck' => 'IBEX::WS::DDS::Elements::DoSingleDMaxCheck',
               'DoSingleDMaxCheck/i_singledcheckrequest/TermTypeID' => 'IBEX::WS::DDS::Types::TermTypeId',
               'DoSingleDMaxCheckResponse/DoSingleDMaxCheckResult/MaxNTESingleDUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'DoSingleDMaxCheckResponse/DoSingleDMaxCheckResult/IsCustomized' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'DoSingleDMaxCheckResponse/DoSingleDMaxCheckResult/IsWeightBased' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'GetDStatusInformationResponse/GetDStatusInformationResult/IsCustomSingleMaxDAvailable' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'GetDStatusInformationResponse/GetDStatusInformationResult/IsDMonographAvailable' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'DoSingleDMaxCheck/i_singledcheckrequest/DAmount' => 'SOAP::WSDL::XSD::Typelib::Builtin::double',
               'GetDStatusInformationResponse/GetDStatusInformationResult/IsHepaticImpairment' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
               'Fault' => 'SOAP::WSDL::SOAP::Typelib::Fault11',
               'DoSingleDMaxCheck/i_singledcheckrequest' => 'IBEX::WS::DDS::Types::SingleDCheckRequest',
               'DoSingleDMaxCheckResponse/DoSingleDMaxCheckResult/MaxNTESingleDAmount' => 'SOAP::WSDL::XSD::Typelib::Builtin::double',
               'Fault/faultactor' => 'SOAP::WSDL::XSD::Typelib::Builtin::token',
               'GetDMonograph' => 'IBEX::WS::DDS::Elements::GetDMonograph',
               'DoSingleDMaxCheck/i_singledcheckrequest/BSA' => 'SOAP::WSDL::XSD::Typelib::Builtin::double',
               'GetDStatusInformationResponse/GetDStatusInformationResult/DRoutes/DRoute/DRouteID' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
               'GetDStatusInformationResponse/GetDStatusInformationResult/DefaultDUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string'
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

IBEX::WS::DDS::Typemaps::DDSService - typemap for DDSService

=head1 DESCRIPTION

Typemap created by SOAP::WSDL for map-based SOAP message parsers.

=cut

