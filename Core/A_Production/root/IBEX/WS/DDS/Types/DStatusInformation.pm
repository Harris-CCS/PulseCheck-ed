package IBEX::WS::DDS::Types::DStatusInformation;
use strict;
use warnings;


__PACKAGE__->_set_element_form_qualified(1);

sub get_xmlns { 'http://p.com/schemas/DStatusInformation/2009/12' };

our $XML_ATTRIBUTE_CLASS;
undef $XML_ATTRIBUTE_CLASS;

sub __get_attr_class {
    return $XML_ATTRIBUTE_CLASS;
}

use Class::Std::Fast::Storable constructor => 'none';
use base qw(SOAP::WSDL::XSD::Typelib::ComplexType);

Class::Std::initialize();

{ # BLOCK to scope variables

my %DefaultDUnit_of :ATTR(:get<DefaultDUnit>);
my %DefaultDUnitType_of :ATTR(:get<DefaultDUnitType>);
my %DRoutes_of :ATTR(:get<DRoutes>);
my %IsBSABased_of :ATTR(:get<IsBSABased>);
my %IsCustomDMonographAvailable_of :ATTR(:get<IsCustomDMonographAvailable>);
my %IsCustomSingleMaxDAvailable_of :ATTR(:get<IsCustomSingleMaxDAvailable>);
my %IsDMonographAvailable_of :ATTR(:get<IsDMonographAvailable>);
my %IsHepaticImpairment_of :ATTR(:get<IsHepaticImpairment>);
my %IsRenialImpairment_of :ATTR(:get<IsRenialImpairment>);
my %IsRouteRequired_of :ATTR(:get<IsRouteRequired>);
my %IsSingleMaxDAvailable_of :ATTR(:get<IsSingleMaxDAvailable>);
my %IsWeightBased_of :ATTR(:get<IsWeightBased>);

__PACKAGE__->_factory(
    [ qw(        DefaultDUnit
        DefaultDUnitType
        DRoutes
        IsBSABased
        IsCustomDMonographAvailable
        IsCustomSingleMaxDAvailable
        IsDMonographAvailable
        IsHepaticImpairment
        IsRenialImpairment
        IsRouteRequired
        IsSingleMaxDAvailable
        IsWeightBased

    ) ],
    {
        'DefaultDUnit' => \%DefaultDUnit_of,
        'DefaultDUnitType' => \%DefaultDUnitType_of,
        'DRoutes' => \%DRoutes_of,
        'IsBSABased' => \%IsBSABased_of,
        'IsCustomDMonographAvailable' => \%IsCustomDMonographAvailable_of,
        'IsCustomSingleMaxDAvailable' => \%IsCustomSingleMaxDAvailable_of,
        'IsDMonographAvailable' => \%IsDMonographAvailable_of,
        'IsHepaticImpairment' => \%IsHepaticImpairment_of,
        'IsRenialImpairment' => \%IsRenialImpairment_of,
        'IsRouteRequired' => \%IsRouteRequired_of,
        'IsSingleMaxDAvailable' => \%IsSingleMaxDAvailable_of,
        'IsWeightBased' => \%IsWeightBased_of,
    },
    {
        'DefaultDUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
        'DefaultDUnitType' => 'IBEX::WS::DDS::Types::DUnitTypeEnum',
        'DRoutes' => 'IBEX::WS::DDS::Types::ArrayOfDRoute',
        'IsBSABased' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'IsCustomDMonographAvailable' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'IsCustomSingleMaxDAvailable' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'IsDMonographAvailable' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'IsHepaticImpairment' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'IsRenialImpairment' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'IsRouteRequired' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
        'IsSingleMaxDAvailable' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'IsWeightBased' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
    },
    {

        'DefaultDUnit' => 'DefaultDUnit',
        'DefaultDUnitType' => 'DefaultDUnitType',
        'DRoutes' => 'DRoutes',
        'IsBSABased' => 'IsBSABased',
        'IsCustomDMonographAvailable' => 'IsCustomDMonographAvailable',
        'IsCustomSingleMaxDAvailable' => 'IsCustomSingleMaxDAvailable',
        'IsDMonographAvailable' => 'IsDMonographAvailable',
        'IsHepaticImpairment' => 'IsHepaticImpairment',
        'IsRenialImpairment' => 'IsRenialImpairment',
        'IsRouteRequired' => 'IsRouteRequired',
        'IsSingleMaxDAvailable' => 'IsSingleMaxDAvailable',
        'IsWeightBased' => 'IsWeightBased',
    }
);

} # end BLOCK







1;


=pod

=head1 NAME

IBEX::WS::DDS::Types::DStatusInformation

=head1 DESCRIPTION

Perl data type class for the XML Schema defined complexType
DStatusInformation from the namespace http://p.com/schemas/DStatusInformation/2009/12.






=head2 PROPERTIES

The following properties may be accessed using get_PROPERTY / set_PROPERTY
methods:

=over

=item * DefaultDUnit


=item * DefaultDUnitType


=item * DRoutes


=item * IsBSABased


=item * IsCustomDMonographAvailable


=item * IsCustomSingleMaxDAvailable


=item * IsDMonographAvailable


=item * IsHepaticImpairment


=item * IsRenialImpairment


=item * IsRouteRequired


=item * IsSingleMaxDAvailable


=item * IsWeightBased




=back


=head1 METHODS

=head2 new

Constructor. The following data structure may be passed to new():

 { # IBEX::WS::DDS::Types::DStatusInformation
   DefaultDUnit =>  $some_value, # string
   DefaultDUnitType => $some_value, # DUnitTypeEnum
   DRoutes =>  { # IBEX::WS::DDS::Types::ArrayOfDRoute
     DRoute =>  { # IBEX::WS::DDS::Types::DRoute
       DRouteID =>  $some_value, # string
       DUnit =>  $some_value, # string
       DUnitType => $some_value, # DUnitTypeEnum
     },
   },
   IsBSABased =>  $some_value, # boolean
   IsCustomDMonographAvailable =>  $some_value, # boolean
   IsCustomSingleMaxDAvailable =>  $some_value, # boolean
   IsDMonographAvailable =>  $some_value, # boolean
   IsHepaticImpairment =>  $some_value, # boolean
   IsRenialImpairment =>  $some_value, # boolean
   IsRouteRequired =>  $some_value, # string
   IsSingleMaxDAvailable =>  $some_value, # boolean
   IsWeightBased =>  $some_value, # boolean
 },




=head1 AUTHOR

Generated by SOAP::WSDL

=cut

