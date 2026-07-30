package IBEX::WS::DDS::Types::DoseCheckResult;
use strict;
use warnings;


__PACKAGE__->_set_element_form_qualified(1);

sub get_xmlns { 'http://picis.com/schemas/DoseCheckResult/2009/12' };

our $XML_ATTRIBUTE_CLASS;
undef $XML_ATTRIBUTE_CLASS;

sub __get_attr_class {
    return $XML_ATTRIBUTE_CLASS;
}

use Class::Std::Fast::Storable constructor => 'none';
use base qw(SOAP::WSDL::XSD::Typelib::ComplexType);

Class::Std::initialize();

{ # BLOCK to scope variables

my %AgeInDaysHigh_of :ATTR(:get<AgeInDaysHigh>);
my %AgeInDaysLow_of :ATTR(:get<AgeInDaysLow>);
my %CustomizedAuthorName_of :ATTR(:get<CustomizedAuthorName>);
my %CustomizedDate_of :ATTR(:get<CustomizedDate>);
my %DoseCheckStatus_of :ATTR(:get<DoseCheckStatus>);
my %ExceededNTEDoseMax_of :ATTR(:get<ExceededNTEDoseMax>);
my %IsBSABased_of :ATTR(:get<IsBSABased>);
my %IsCustomized_of :ATTR(:get<IsCustomized>);
my %IsHepaticImpairment_of :ATTR(:get<IsHepaticImpairment>);
my %IsRenalImpairment_of :ATTR(:get<IsRenalImpairment>);
my %IsWeightBased_of :ATTR(:get<IsWeightBased>);
my %MDSAbsoluteVariance_of :ATTR(:get<MDSAbsoluteVariance>);
my %MSDPercentageVariance_of :ATTR(:get<MSDPercentageVariance>);
my %MaxNTESingleDoseQuantity_of :ATTR(:get<MaxNTESingleDoseQuantity>);
my %MaxNTESingleDoseQuantityUnit_of :ATTR(:get<MaxNTESingleDoseQuantityUnit>);
my %MaxNTESingleDoseStrength_of :ATTR(:get<MaxNTESingleDoseStrength>);
my %MaxNTESingleDoseStrengthUnit_of :ATTR(:get<MaxNTESingleDoseStrengthUnit>);
my %MaxSingleDoseAmount_of :ATTR(:get<MaxSingleDoseAmount>);
my %MaxSingleDoseUnit_of :ATTR(:get<MaxSingleDoseUnit>);
my %RouteDescription_of :ATTR(:get<RouteDescription>);
my %RouteID_of :ATTR(:get<RouteID>);
my %SourceMaxDoseQuantity_of :ATTR(:get<SourceMaxDoseQuantity>);
my %SourceMaxDoseQuantityUnit_of :ATTR(:get<SourceMaxDoseQuantityUnit>);
my %SourceMaxDoseStrength_of :ATTR(:get<SourceMaxDoseStrength>);
my %SourceMaxDoseStrengthUnit_of :ATTR(:get<SourceMaxDoseStrengthUnit>);
my %UnableToCheckMessage_of :ATTR(:get<UnableToCheckMessage>);
my %WeightHigh_of :ATTR(:get<WeightHigh>);
my %WeightLow_of :ATTR(:get<WeightLow>);

__PACKAGE__->_factory(
    [ qw(        AgeInDaysHigh
        AgeInDaysLow
        CustomizedAuthorName
        CustomizedDate
        DoseCheckStatus
        ExceededNTEDoseMax
        IsBSABased
        IsCustomized
        IsHepaticImpairment
        IsRenalImpairment
        IsWeightBased
        MDSAbsoluteVariance
        MSDPercentageVariance
        MaxNTESingleDoseQuantity
        MaxNTESingleDoseQuantityUnit
        MaxNTESingleDoseStrength
        MaxNTESingleDoseStrengthUnit
        MaxSingleDoseAmount
        MaxSingleDoseUnit
        RouteDescription
        RouteID
        SourceMaxDoseQuantity
        SourceMaxDoseQuantityUnit
        SourceMaxDoseStrength
        SourceMaxDoseStrengthUnit
        UnableToCheckMessage
        WeightHigh
        WeightLow

    ) ],
    {
        'AgeInDaysHigh' => \%AgeInDaysHigh_of,
        'AgeInDaysLow' => \%AgeInDaysLow_of,
        'CustomizedAuthorName' => \%CustomizedAuthorName_of,
        'CustomizedDate' => \%CustomizedDate_of,
        'DoseCheckStatus' => \%DoseCheckStatus_of,
        'ExceededNTEDoseMax' => \%ExceededNTEDoseMax_of,
        'IsBSABased' => \%IsBSABased_of,
        'IsCustomized' => \%IsCustomized_of,
        'IsHepaticImpairment' => \%IsHepaticImpairment_of,
        'IsRenalImpairment' => \%IsRenalImpairment_of,
        'IsWeightBased' => \%IsWeightBased_of,
        'MDSAbsoluteVariance' => \%MDSAbsoluteVariance_of,
        'MSDPercentageVariance' => \%MSDPercentageVariance_of,
        'MaxNTESingleDoseQuantity' => \%MaxNTESingleDoseQuantity_of,
        'MaxNTESingleDoseQuantityUnit' => \%MaxNTESingleDoseQuantityUnit_of,
        'MaxNTESingleDoseStrength' => \%MaxNTESingleDoseStrength_of,
        'MaxNTESingleDoseStrengthUnit' => \%MaxNTESingleDoseStrengthUnit_of,
        'MaxSingleDoseAmount' => \%MaxSingleDoseAmount_of,
        'MaxSingleDoseUnit' => \%MaxSingleDoseUnit_of,
        'RouteDescription' => \%RouteDescription_of,
        'RouteID' => \%RouteID_of,
        'SourceMaxDoseQuantity' => \%SourceMaxDoseQuantity_of,
        'SourceMaxDoseQuantityUnit' => \%SourceMaxDoseQuantityUnit_of,
        'SourceMaxDoseStrength' => \%SourceMaxDoseStrength_of,
        'SourceMaxDoseStrengthUnit' => \%SourceMaxDoseStrengthUnit_of,
        'UnableToCheckMessage' => \%UnableToCheckMessage_of,
        'WeightHigh' => \%WeightHigh_of,
        'WeightLow' => \%WeightLow_of,
    },
    {
        'AgeInDaysHigh' => 'SOAP::WSDL::XSD::Typelib::Builtin::int',
        'AgeInDaysLow' => 'SOAP::WSDL::XSD::Typelib::Builtin::int',
        'CustomizedAuthorName' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
        'CustomizedDate' => 'SOAP::WSDL::XSD::Typelib::Builtin::dateTime',
        'DoseCheckStatus' => 'IBEX::WS::DDS::Types::DoseCheckStatusEnum',
        'ExceededNTEDoseMax' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'IsBSABased' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'IsCustomized' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'IsHepaticImpairment' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'IsRenalImpairment' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'IsWeightBased' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'MDSAbsoluteVariance' => 'SOAP::WSDL::XSD::Typelib::Builtin::decimal',
        'MSDPercentageVariance' => 'SOAP::WSDL::XSD::Typelib::Builtin::decimal',
        'MaxNTESingleDoseQuantity' => 'SOAP::WSDL::XSD::Typelib::Builtin::decimal',
        'MaxNTESingleDoseQuantityUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
        'MaxNTESingleDoseStrength' => 'SOAP::WSDL::XSD::Typelib::Builtin::decimal',
        'MaxNTESingleDoseStrengthUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
        'MaxSingleDoseAmount' => 'SOAP::WSDL::XSD::Typelib::Builtin::decimal',
        'MaxSingleDoseUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
        'RouteDescription' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
        'RouteID' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
        'SourceMaxDoseQuantity' => 'SOAP::WSDL::XSD::Typelib::Builtin::decimal',
        'SourceMaxDoseQuantityUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
        'SourceMaxDoseStrength' => 'SOAP::WSDL::XSD::Typelib::Builtin::decimal',
        'SourceMaxDoseStrengthUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
        'UnableToCheckMessage' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
        'WeightHigh' => 'SOAP::WSDL::XSD::Typelib::Builtin::decimal',
        'WeightLow' => 'SOAP::WSDL::XSD::Typelib::Builtin::decimal',
    },
    {

        'AgeInDaysHigh' => 'AgeInDaysHigh',
        'AgeInDaysLow' => 'AgeInDaysLow',
        'CustomizedAuthorName' => 'CustomizedAuthorName',
        'CustomizedDate' => 'CustomizedDate',
        'DoseCheckStatus' => 'DoseCheckStatus',
        'ExceededNTEDoseMax' => 'ExceededNTEDoseMax',
        'IsBSABased' => 'IsBSABased',
        'IsCustomized' => 'IsCustomized',
        'IsHepaticImpairment' => 'IsHepaticImpairment',
        'IsRenalImpairment' => 'IsRenalImpairment',
        'IsWeightBased' => 'IsWeightBased',
        'MDSAbsoluteVariance' => 'MDSAbsoluteVariance',
        'MSDPercentageVariance' => 'MSDPercentageVariance',
        'MaxNTESingleDoseQuantity' => 'MaxNTESingleDoseQuantity',
        'MaxNTESingleDoseQuantityUnit' => 'MaxNTESingleDoseQuantityUnit',
        'MaxNTESingleDoseStrength' => 'MaxNTESingleDoseStrength',
        'MaxNTESingleDoseStrengthUnit' => 'MaxNTESingleDoseStrengthUnit',
        'MaxSingleDoseAmount' => 'MaxSingleDoseAmount',
        'MaxSingleDoseUnit' => 'MaxSingleDoseUnit',
        'RouteDescription' => 'RouteDescription',
        'RouteID' => 'RouteID',
        'SourceMaxDoseQuantity' => 'SourceMaxDoseQuantity',
        'SourceMaxDoseQuantityUnit' => 'SourceMaxDoseQuantityUnit',
        'SourceMaxDoseStrength' => 'SourceMaxDoseStrength',
        'SourceMaxDoseStrengthUnit' => 'SourceMaxDoseStrengthUnit',
        'UnableToCheckMessage' => 'UnableToCheckMessage',
        'WeightHigh' => 'WeightHigh',
        'WeightLow' => 'WeightLow',
    }
);

} # end BLOCK







1;


=pod

=head1 NAME

IBEX::WS::DDS::Types::DoseCheckResult

=head1 DESCRIPTION

Perl data type class for the XML Schema defined complexType
DoseCheckResult from the namespace http://picis.com/schemas/DoseCheckResult/2009/12.






=head2 PROPERTIES

The following properties may be accessed using get_PROPERTY / set_PROPERTY
methods:

=over

=item * AgeInDaysHigh


=item * AgeInDaysLow


=item * CustomizedAuthorName


=item * CustomizedDate


=item * DoseCheckStatus


=item * ExceededNTEDoseMax


=item * IsBSABased


=item * IsCustomized


=item * IsHepaticImpairment


=item * IsRenalImpairment


=item * IsWeightBased


=item * MDSAbsoluteVariance


=item * MSDPercentageVariance


=item * MaxNTESingleDoseQuantity


=item * MaxNTESingleDoseQuantityUnit


=item * MaxNTESingleDoseStrength


=item * MaxNTESingleDoseStrengthUnit


=item * MaxSingleDoseAmount


=item * MaxSingleDoseUnit


=item * RouteDescription


=item * RouteID


=item * SourceMaxDoseQuantity


=item * SourceMaxDoseQuantityUnit


=item * SourceMaxDoseStrength


=item * SourceMaxDoseStrengthUnit


=item * UnableToCheckMessage


=item * WeightHigh


=item * WeightLow




=back


=head1 METHODS

=head2 new

Constructor. The following data structure may be passed to new():

 { # IBEX::WS::DDS::Types::DoseCheckResult
   AgeInDaysHigh =>  $some_value, # int
   AgeInDaysLow =>  $some_value, # int
   CustomizedAuthorName =>  $some_value, # string
   CustomizedDate =>  $some_value, # dateTime
   DoseCheckStatus => $some_value, # DoseCheckStatusEnum
   ExceededNTEDoseMax =>  $some_value, # boolean
   IsBSABased =>  $some_value, # boolean
   IsCustomized =>  $some_value, # boolean
   IsHepaticImpairment =>  $some_value, # boolean
   IsRenalImpairment =>  $some_value, # boolean
   IsWeightBased =>  $some_value, # boolean
   MDSAbsoluteVariance =>  $some_value, # decimal
   MSDPercentageVariance =>  $some_value, # decimal
   MaxNTESingleDoseQuantity =>  $some_value, # decimal
   MaxNTESingleDoseQuantityUnit =>  $some_value, # string
   MaxNTESingleDoseStrength =>  $some_value, # decimal
   MaxNTESingleDoseStrengthUnit =>  $some_value, # string
   MaxSingleDoseAmount =>  $some_value, # decimal
   MaxSingleDoseUnit =>  $some_value, # string
   RouteDescription =>  $some_value, # string
   RouteID =>  $some_value, # string
   SourceMaxDoseQuantity =>  $some_value, # decimal
   SourceMaxDoseQuantityUnit =>  $some_value, # string
   SourceMaxDoseStrength =>  $some_value, # decimal
   SourceMaxDoseStrengthUnit =>  $some_value, # string
   UnableToCheckMessage =>  $some_value, # string
   WeightHigh =>  $some_value, # decimal
   WeightLow =>  $some_value, # decimal
 },




=head1 AUTHOR

Generated by SOAP::WSDL

=cut

