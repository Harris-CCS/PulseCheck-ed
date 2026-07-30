package IBEX::WS::DDS::Types::DoseStatusInformation;
use strict;
use warnings;


__PACKAGE__->_set_element_form_qualified(1);

sub get_xmlns { 'http://picis.com/schemas/DoseStatusInformation/2009/12' };

our $XML_ATTRIBUTE_CLASS;
undef $XML_ATTRIBUTE_CLASS;

sub __get_attr_class {
    return $XML_ATTRIBUTE_CLASS;
}

use Class::Std::Fast::Storable constructor => 'none';
use base qw(SOAP::WSDL::XSD::Typelib::ComplexType);

Class::Std::initialize();

{ # BLOCK to scope variables

my %DefaultDoseQtyUnit_of :ATTR(:get<DefaultDoseQtyUnit>);
my %DefaultDoseStrUnit_of :ATTR(:get<DefaultDoseStrUnit>);
my %DoseRoutes_of :ATTR(:get<DoseRoutes>);
my %IsBSABased_of :ATTR(:get<IsBSABased>);
my %IsCustomDoseMonographAvailable_of :ATTR(:get<IsCustomDoseMonographAvailable>);
my %IsCustomSingleMaxDoseAvailable_of :ATTR(:get<IsCustomSingleMaxDoseAvailable>);
my %IsDoseMonographAvailable_of :ATTR(:get<IsDoseMonographAvailable>);
my %IsHepaticImpairment_of :ATTR(:get<IsHepaticImpairment>);
my %IsRenalImpairment_of :ATTR(:get<IsRenalImpairment>);
my %IsRouteRequired_of :ATTR(:get<IsRouteRequired>);
my %IsSingleMaxDoseAvailable_of :ATTR(:get<IsSingleMaxDoseAvailable>);
my %IsWeightBased_of :ATTR(:get<IsWeightBased>);

__PACKAGE__->_factory(
    [ qw(        DefaultDoseQtyUnit
        DefaultDoseStrUnit
        DoseRoutes
        IsBSABased
        IsCustomDoseMonographAvailable
        IsCustomSingleMaxDoseAvailable
        IsDoseMonographAvailable
        IsHepaticImpairment
        IsRenalImpairment
        IsRouteRequired
        IsSingleMaxDoseAvailable
        IsWeightBased

    ) ],
    {
        'DefaultDoseQtyUnit' => \%DefaultDoseQtyUnit_of,
        'DefaultDoseStrUnit' => \%DefaultDoseStrUnit_of,
        'DoseRoutes' => \%DoseRoutes_of,
        'IsBSABased' => \%IsBSABased_of,
        'IsCustomDoseMonographAvailable' => \%IsCustomDoseMonographAvailable_of,
        'IsCustomSingleMaxDoseAvailable' => \%IsCustomSingleMaxDoseAvailable_of,
        'IsDoseMonographAvailable' => \%IsDoseMonographAvailable_of,
        'IsHepaticImpairment' => \%IsHepaticImpairment_of,
        'IsRenalImpairment' => \%IsRenalImpairment_of,
        'IsRouteRequired' => \%IsRouteRequired_of,
        'IsSingleMaxDoseAvailable' => \%IsSingleMaxDoseAvailable_of,
        'IsWeightBased' => \%IsWeightBased_of,
    },
    {
        'DefaultDoseQtyUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
        'DefaultDoseStrUnit' => 'SOAP::WSDL::XSD::Typelib::Builtin::string',
        'DoseRoutes' => 'IBEX::WS::DDS::Types::ArrayOfDoseRoute',
        'IsBSABased' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'IsCustomDoseMonographAvailable' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'IsCustomSingleMaxDoseAvailable' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'IsDoseMonographAvailable' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'IsHepaticImpairment' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'IsRenalImpairment' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'IsRouteRequired' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'IsSingleMaxDoseAvailable' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
        'IsWeightBased' => 'SOAP::WSDL::XSD::Typelib::Builtin::boolean',
    },
    {

        'DefaultDoseQtyUnit' => 'DefaultDoseQtyUnit',
        'DefaultDoseStrUnit' => 'DefaultDoseStrUnit',
        'DoseRoutes' => 'DoseRoutes',
        'IsBSABased' => 'IsBSABased',
        'IsCustomDoseMonographAvailable' => 'IsCustomDoseMonographAvailable',
        'IsCustomSingleMaxDoseAvailable' => 'IsCustomSingleMaxDoseAvailable',
        'IsDoseMonographAvailable' => 'IsDoseMonographAvailable',
        'IsHepaticImpairment' => 'IsHepaticImpairment',
        'IsRenalImpairment' => 'IsRenalImpairment',
        'IsRouteRequired' => 'IsRouteRequired',
        'IsSingleMaxDoseAvailable' => 'IsSingleMaxDoseAvailable',
        'IsWeightBased' => 'IsWeightBased',
    }
);

} # end BLOCK







1;


=pod

=head1 NAME

IBEX::WS::DDS::Types::DoseStatusInformation

=head1 DESCRIPTION

Perl data type class for the XML Schema defined complexType
DoseStatusInformation from the namespace http://picis.com/schemas/DoseStatusInformation/2009/12.






=head2 PROPERTIES

The following properties may be accessed using get_PROPERTY / set_PROPERTY
methods:

=over

=item * DefaultDoseQtyUnit


=item * DefaultDoseStrUnit


=item * DoseRoutes


=item * IsBSABased


=item * IsCustomDoseMonographAvailable


=item * IsCustomSingleMaxDoseAvailable


=item * IsDoseMonographAvailable


=item * IsHepaticImpairment


=item * IsRenalImpairment


=item * IsRouteRequired


=item * IsSingleMaxDoseAvailable


=item * IsWeightBased




=back


=head1 METHODS

=head2 new

Constructor. The following data structure may be passed to new():

 { # IBEX::WS::DDS::Types::DoseStatusInformation
   DefaultDoseQtyUnit =>  $some_value, # string
   DefaultDoseStrUnit =>  $some_value, # string
   DoseRoutes =>  { # IBEX::WS::DDS::Types::ArrayOfDoseRoute
     DoseRoute =>  { # IBEX::WS::DDS::Types::DoseRoute
       DoseQtyUnit =>  $some_value, # string
       DoseRouteID =>  $some_value, # string
       DoseStrUnit =>  $some_value, # string
     },
   },
   IsBSABased =>  $some_value, # boolean
   IsCustomDoseMonographAvailable =>  $some_value, # boolean
   IsCustomSingleMaxDoseAvailable =>  $some_value, # boolean
   IsDoseMonographAvailable =>  $some_value, # boolean
   IsHepaticImpairment =>  $some_value, # boolean
   IsRenalImpairment =>  $some_value, # boolean
   IsRouteRequired =>  $some_value, # boolean
   IsSingleMaxDoseAvailable =>  $some_value, # boolean
   IsWeightBased =>  $some_value, # boolean
 },




=head1 AUTHOR

Generated by SOAP::WSDL

=cut

