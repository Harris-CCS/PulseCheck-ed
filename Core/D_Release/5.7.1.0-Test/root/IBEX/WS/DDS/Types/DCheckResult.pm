package IBEX::WS::DDS::Types::DCheckResult;
use strict;
use warnings;


__PACKAGE__->_set_element_form_qualified(1);

sub get_xmlns { 'http://p.com/schemas/DCheckResult/2009/12' };

our $XML_ATTRIBUTE_CLASS;
undef $XML_ATTRIBUTE_CLASS;

sub __get_attr_class {
    return $XML_ATTRIBUTE_CLASS;
}

use Class::Std::Fast::Storable constructor => 'none';
use base qw(SOAP::WSDL::XSD::Typelib::ComplexType);

Class::Std::initialize();

{ # BLOCK to scope variables

my %AgeInDaysLow_of :ATTR(:get<AgeInDaysLow>);
my %AgeInDaysHigh_of :ATTR(:get<AgeInDaysHigh>);
my %CustomizedAuthorName_of :ATTR(:get<CustomizedAuthorName>);
my %CustomizedDate_of :ATTR(:get<CustomizedDate>);
my %DCheckStatus_of :ATTR(:get<DCheckStatus>);
my %IsBSABased_of :ATTR(:get<IsBSABased>);
my %IsCustomized_of :ATTR(:get<IsCustomized>);
my %IsHepaticImpairment_of :ATTR(:get<IsHepaticImpairment>);
my %IsRenialImpairment_of :ATTR(:get<IsRenialImpairment>);
my %IsWeightBased_of :ATTR(:get<IsWeightBased>);
my %MDSAbsoluteVariance_of :ATTR(:get<MDSAbsoluteVariance>);
my %MSDPercentageVariance_of :ATTR(:get<MSDPercentageVariance>);
my %MaxNTESingleDAmount_of :ATTR(:get<MaxNTESingleDAmount>);
my %MaxNTESingleDUnit_of :ATTR(:get<MaxNTESingleDUnit>);
my %MaxSingleDAmount_of :ATTR(:get<MaxSingleDAmount>);
my %MaxSingleDUnit_of :ATTR(:get<MaxSingleDUnit>);
my %RouteID_of :ATTR(:get<RouteID>);
my %SourceMaxDAmount_of :ATTR(:get<SourceMaxDAmount>);
my %SourceMaxDUnit_of :ATTR(:get<SourceMaxDUnit>);
my %UnableToCheckMessage_of :ATTR(:get<UnableToCheckMessage>);
my %WeightHigh_of :ATTR(:get<WeightHigh>);
my %WeightLow_of :ATTR(:get<WeightLow>);

__PACKAGE__->_factory(
    [ qw(        AgeInDaysLow
        AgeInDaysHigh
        CustomizedAuthorName
        CustomizedDate
        DCheckStatus
        IsBSABased
        IsCustomized
        IsHepaticImpairment
        IsRenialImpairment
        IsWeightBased
        MDSAbsoluteVariance
        MSDPercentageVariance
        MaxNTESingleDAmount
        MaxNTESingleDUnit
        MaxSingleDAmount
        MaxSingleDUnit
        RouteID
        SourceMaxDAmount
        SourceMaxDUnit
        UnableToCheckMessage
        WeightHigh
        WeightLow

    ) ],
    {
        'AgeInDaysLow' => \%AgeInDaysLow_of,
        'AgeInDaysHigh' => \%AgeInDaysHigh_of,
        'CustomizedAuthorName' => \%CustomizedAuthorName_of,
        'CustomizedDate' => \%CustomizedDate_of,
        'DCheckStatus' => \%DCheckStatus_of,
        'IsBSABased' => \%IsBSABased_of,
        'IsCustomized' => \%IsCustomized_of,
        'IsHepaticImpairment' => \%IsHepaticImpairment_of,
        'IsRenialImpairment' => \%IsRenialImpairment_of,
        'IsWeightBased' => \%IsWeightBased_of,
        'MDSAbsoluteVariance' => \%MDSAbsoluteVariance_of,
        'MSDPercentageVariance' => \%MSDPercentageVariance_of,
        'MaxNTESingleDAmount' => \%MaxNTESingleDAmount_of,
        'MaxNTESingleDUnit' => \%MaxNTESingleDUnit_of,
        'MaxSingleDAmount' => \%MaxSingleDAmount_of,
        'MaxSingleDUnit' => \%MaxSingleDUnit_of,
        'RouteID' => \%RouteID_of,
        'SourceMaxDAmount' => \%SourceMaxDAmount_of,
        'SourceMaxDUnit' => \%SourceMaxDUnit_of,
        'UnableToCheckMessage' => \%UnableToCheckMessage_of,
        'WeightHigh' => \%WeightHigh_of,
        'WeightLow' => \%WeightLow_of,
    },
    {
        'AgeInDaysLow' => 'SOAP::WSDL::XSD::Typelib::Builtin::int',
        'AgeInDaysHigh' => 'SOAP::WSDL::XSD::Typelib::Builtin::int',
        'CustomizedAuthorName' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
        'CustomizedDate' => 'SOAP::WSDL::XSD::Typelib::Builtin::dateTime',
        'DCheckStatus' => 'IBEX::WS::DDS::Types::DCheckStatusEnum',
        'IsBSABased' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'IsCustomized' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'IsHepaticImpairment' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'IsRenialImpairment' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'IsWeightBased' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'MDSAbsoluteVariance' => 'SOAP::WSDL::XSD::Typelib::Builtin::double',
        'MSDPercentageVariance' => 'SOAP::WSDL::XSD::Typelib::Builtin::double',
        'MaxNTESingleDAmount' => 'SOAP::WSDL::XSD::Typelib::Builtin::double',
        'MaxNTESingleDUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
        'MaxSingleDAmount' => 'SOAP::WSDL::XSD::Typelib::Builtin::double',
        'MaxSingleDUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
        'RouteID' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
        'SourceMaxDAmount' => 'SOAP::WSDL::XSD::Typelib::Builtin::double',
        'SourceMaxDUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
        'UnableToCheckMessage' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
        'WeightHigh' => 'SOAP::WSDL::XSD::Typelib::Builtin::int',
        'WeightLow' => 'SOAP::WSDL::XSD::Typelib::Builtin::int',
    },
    {

        'AgeInDaysLow' => 'AgeInDaysLow',
        'AgeInDaysHigh' => 'AgeInDaysHigh',
        'CustomizedAuthorName' => 'CustomizedAuthorName',
        'CustomizedDate' => 'CustomizedDate',
        'DCheckStatus' => 'DCheckStatus',
        'IsBSABased' => 'IsBSABased',
        'IsCustomized' => 'IsCustomized',
        'IsHepaticImpairment' => 'IsHepaticImpairment',
        'IsRenialImpairment' => 'IsRenialImpairment',
        'IsWeightBased' => 'IsWeightBased',
        'MDSAbsoluteVariance' => 'MDSAbsoluteVariance',
        'MSDPercentageVariance' => 'MSDPercentageVariance',
        'MaxNTESingleDAmount' => 'MaxNTESingleDAmount',
        'MaxNTESingleDUnit' => 'MaxNTESingleDUnit',
        'MaxSingleDAmount' => 'MaxSingleDAmount',
        'MaxSingleDUnit' => 'MaxSingleDUnit',
        'RouteID' => 'RouteID',
        'SourceMaxDAmount' => 'SourceMaxDAmount',
        'SourceMaxDUnit' => 'SourceMaxDUnit',
        'UnableToCheckMessage' => 'UnableToCheckMessage',
        'WeightHigh' => 'WeightHigh',
        'WeightLow' => 'WeightLow',
    }
);

} # end BLOCK







1;


=pod

=head1 NAME

IBEX::WS::DDS::Types::DCheckResult

=head1 DESCRIPTION

Perl data type class for the XML Schema defined complexType
DCheckResult from the namespace http://p.com/schemas/DCheckResult/2009/12.






=head2 PROPERTIES

The following properties may be accessed using get_PROPERTY / set_PROPERTY
methods:

=over

=item * AgeInDaysLow


=item * AgeInDaysHigh


=item * CustomizedAuthorName


=item * CustomizedDate


=item * DCheckStatus


=item * IsBSABased


=item * IsCustomized


=item * IsHepaticImpairment


=item * IsRenialImpairment


=item * IsWeightBased


=item * MDSAbsoluteVariance


=item * MSDPercentageVariance


=item * MaxNTESingleDAmount


=item * MaxNTESingleDUnit


=item * MaxSingleDAmount


=item * MaxSingleDUnit


=item * RouteID


=item * SourceMaxDAmount


=item * SourceMaxDUnit


=item * UnableToCheckMessage


=item * WeightHigh


=item * WeightLow




=back


=head1 METHODS

=head2 new

Constructor. The following data structure may be passed to new():

 { # IBEX::WS::DDS::Types::DCheckResult
   AgeInDaysLow =>  $some_value, # int
   AgeInDaysHigh =>  $some_value, # int
   CustomizedAuthorName =>  $some_value, # string
   CustomizedDate =>  $some_value, # dateTime
   DCheckStatus => $some_value, # DCheckStatusEnum
   IsBSABased =>  $some_value, # boolean
   IsCustomized =>  $some_value, # boolean
   IsHepaticImpairment =>  $some_value, # boolean
   IsRenialImpairment =>  $some_value, # boolean
   IsWeightBased =>  $some_value, # boolean
   MDSAbsoluteVariance =>  $some_value, # double
   MSDPercentageVariance =>  $some_value, # double
   MaxNTESingleDAmount =>  $some_value, # double
   MaxNTESingleDUnit =>  $some_value, # string
   MaxSingleDAmount =>  $some_value, # double
   MaxSingleDUnit =>  $some_value, # string
   RouteID =>  $some_value, # string
   SourceMaxDAmount =>  $some_value, # double
   SourceMaxDUnit =>  $some_value, # string
   UnableToCheckMessage =>  $some_value, # string
   WeightHigh =>  $some_value, # int
   WeightLow =>  $some_value, # int
 },




=head1 AUTHOR

Generated by SOAP::WSDL

=cut

