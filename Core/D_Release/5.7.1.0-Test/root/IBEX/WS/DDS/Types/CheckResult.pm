package IBEX::WS::DDS::Types::CheckResult;
use strict;
use warnings;


__PACKAGE__->_set_element_form_qualified(1);

sub get_xmlns { 'http://P.com/schemas/CheckResult/2009/12' };

our $XML_ATTRIBUTE_CLASS;
undef $XML_ATTRIBUTE_CLASS;

sub __get_attr_class {
    return $XML_ATTRIBUTE_CLASS;
}

use Class::Std::Fast::Storable constructor => 'none';
use base qw(SOAP::WSDL::XSD::Typelib::ComplexType);

Class::Std::initialize();

{ # BLOCK to scope variables

my %DaysLow_of :ATTR(:get<DaysLow>);
my %DaysHigh_of :ATTR(:get<DaysHigh>);
my %CustomizedAuthorName_of :ATTR(:get<CustomizedAuthorName>);
my %CustomizedDate_of :ATTR(:get<CustomizedDate>);
my %CheckStatus_of :ATTR(:get<CheckStatus>);
my %IsBBased_of :ATTR(:get<IsBBased>);
my %IsCustomized_of :ATTR(:get<IsCustomized>);
my %IsHI_of :ATTR(:get<IsHI>);
my %IsRI_of :ATTR(:get<IsRI>);
my %IsWB_of :ATTR(:get<IsWB>);
my %MDSAbsoluteVariance_of :ATTR(:get<MDSAbsoluteVariance>);
my %MSDPercentageVariance_of :ATTR(:get<MSDPercentageVariance>);
my %MaxNTESingleAmount_of :ATTR(:get<MaxNTESingleAmount>);
my %MaxNTESingleUnit_of :ATTR(:get<MaxNTESingleUnit>);
my %MaxSingleAmount_of :ATTR(:get<MaxSingleAmount>);
my %MaxSingleUnit_of :ATTR(:get<MaxSingleUnit>);
my %RID_of :ATTR(:get<RID>);
my %SourceMaxAmount_of :ATTR(:get<SourceMaxAmount>);
my %SourceMaxUnit_of :ATTR(:get<SourceMaxUnit>);
my %UnableToCheckMessage_of :ATTR(:get<UnableToCheckMessage>);
my %WeightHigh_of :ATTR(:get<WeightHigh>);
my %WeightLow_of :ATTR(:get<WeightLow>);

__PACKAGE__->_factory(
    [ qw(        DaysLow
        DaysHigh
        CustomizedAuthorName
        CustomizedDate
        CheckStatus
        IsBBased
        IsCustomized
        IsHI
        IsRI
        IsWB
        MDSAbsoluteVariance
        MSDPercentageVariance
        MaxNTESingleAmount
        MaxNTESingleUnit
        MaxSingleAmount
        MaxSingleUnit
        RID
        SourceMaxAmount
        SourceMaxUnit
        UnableToCheckMessage
        WeightHigh
        WeightLow

    ) ],
    {
        'DaysLow' => \%DaysLow_of,
        'DaysHigh' => \%DaysHigh_of,
        'CustomizedAuthorName' => \%CustomizedAuthorName_of,
        'CustomizedDate' => \%CustomizedDate_of,
        'CheckStatus' => \%CheckStatus_of,
        'IsBBased' => \%IsBBased_of,
        'IsCustomized' => \%IsCustomized_of,
        'IsHI' => \%IsHI_of,
        'IsRI' => \%IsRI_of,
        'IsWB' => \%IsWB_of,
        'MDSAbsoluteVariance' => \%MDSAbsoluteVariance_of,
        'MSDPercentageVariance' => \%MSDPercentageVariance_of,
        'MaxNTESingleAmount' => \%MaxNTESingleAmount_of,
        'MaxNTESingleUnit' => \%MaxNTESingleUnit_of,
        'MaxSingleAmount' => \%MaxSingleAmount_of,
        'MaxSingleUnit' => \%MaxSingleUnit_of,
        'RID' => \%RID_of,
        'SourceMaxAmount' => \%SourceMaxAmount_of,
        'SourceMaxUnit' => \%SourceMaxUnit_of,
        'UnableToCheckMessage' => \%UnableToCheckMessage_of,
        'WeightHigh' => \%WeightHigh_of,
        'WeightLow' => \%WeightLow_of,
    },
    {
        'DaysLow' => 'SOAP::WSDL::XSD::Typelib::Builtin::int',
        'DaysHigh' => 'SOAP::WSDL::XSD::Typelib::Builtin::int',
        'CustomizedAuthorName' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
        'CustomizedDate' => 'SOAP::WSDL::XSD::Typelib::Builtin::dateTime',
        'CheckStatus' => 'IBEX::WS::DDS::Types::CheckStatusEnum',
        'IsBBased' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'IsCustomized' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'IsHI' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'IsRI' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'IsWB' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'MDSAbsoluteVariance' => 'SOAP::WSDL::XSD::Typelib::Builtin::double',
        'MSDPercentageVariance' => 'SOAP::WSDL::XSD::Typelib::Builtin::double',
        'MaxNTESingleAmount' => 'SOAP::WSDL::XSD::Typelib::Builtin::double',
        'MaxNTESingleUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
        'MaxSingleAmount' => 'SOAP::WSDL::XSD::Typelib::Builtin::double',
        'MaxSingleUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
        'RID' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
        'SourceMaxAmount' => 'SOAP::WSDL::XSD::Typelib::Builtin::double',
        'SourceMaxUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
        'UnableToCheckMessage' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
        'WeightHigh' => 'SOAP::WSDL::XSD::Typelib::Builtin::int',
        'WeightLow' => 'SOAP::WSDL::XSD::Typelib::Builtin::int',
    },
    {

        'DaysLow' => 'DaysLow',
        'DaysHigh' => 'DaysHigh',
        'CustomizedAuthorName' => 'CustomizedAuthorName',
        'CustomizedDate' => 'CustomizedDate',
        'CheckStatus' => 'CheckStatus',
        'IsBBased' => 'IsBBased',
        'IsCustomized' => 'IsCustomized',
        'IsHI' => 'IsHI',
        'IsRI' => 'IsRI',
        'IsWB' => 'IsWB',
        'MDSAbsoluteVariance' => 'MDSAbsoluteVariance',
        'MSDPercentageVariance' => 'MSDPercentageVariance',
        'MaxNTESingleAmount' => 'MaxNTESingleAmount',
        'MaxNTESingleUnit' => 'MaxNTESingleUnit',
        'MaxSingleAmount' => 'MaxSingleAmount',
        'MaxSingleUnit' => 'MaxSingleUnit',
        'RID' => 'RID',
        'SourceMaxAmount' => 'SourceMaxAmount',
        'SourceMaxUnit' => 'SourceMaxUnit',
        'UnableToCheckMessage' => 'UnableToCheckMessage',
        'WeightHigh' => 'WeightHigh',
        'WeightLow' => 'WeightLow',
    }
);

} # end BLOCK







1;


=pod

=head1 NAME

IBEX::WS::DDS::Types::CheckResult

=head1 DESCRIPTION

Perl data type class for the XML Schema defined complexType
CheckResult from the namespace http://P.com/schemas/CheckResult/2009/12.






=head2 PROPERTIES

The following properties may be accessed using get_PROPERTY / set_PROPERTY
methods:

=over

=item * DaysLow


=item * DaysHigh


=item * CustomizedAuthorName


=item * CustomizedDate


=item * CheckStatus


=item * IsBBased


=item * IsCustomized


=item * IsHI


=item * IsRI


=item * IsWB


=item * MDSAbsoluteVariance


=item * MSDPercentageVariance


=item * MaxNTESingleAmount


=item * MaxNTESingleUnit


=item * MaxSingleAmount


=item * MaxSingleUnit


=item * RID


=item * SourceMaxAmount


=item * SourceMaxUnit


=item * UnableToCheckMessage


=item * WeightHigh


=item * WeightLow




=back


=head1 METHODS

=head2 new

Constructor. The following data structure may be passed to new():

 { # IBEX::WS::DDS::Types::CheckResult
   DaysLow =>  $some_value, # int
   DaysHigh =>  $some_value, # int
   CustomizedAuthorName =>  $some_value, # string
   CustomizedDate =>  $some_value, # dateTime
   CheckStatus => $some_value, # CheckStatusEnum
   IsBBased =>  $some_value, # boolean
   IsCustomized =>  $some_value, # boolean
   IsHI =>  $some_value, # boolean
   IsRI =>  $some_value, # boolean
   IsWB =>  $some_value, # boolean
   MDSAbsoluteVariance =>  $some_value, # double
   MSDPercentageVariance =>  $some_value, # double
   MaxNTESingleAmount =>  $some_value, # double
   MaxNTESingleUnit =>  $some_value, # string
   MaxSingleAmount =>  $some_value, # double
   MaxSingleUnit =>  $some_value, # string
   RID =>  $some_value, # string
   SourceMaxAmount =>  $some_value, # double
   SourceMaxUnit =>  $some_value, # string
   UnableToCheckMessage =>  $some_value, # string
   WeightHigh =>  $some_value, # int
   WeightLow =>  $some_value, # int
 },




=head1 AUTHOR

Generated by SOAP::WSDL

=cut

