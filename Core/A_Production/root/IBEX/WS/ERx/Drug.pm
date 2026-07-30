use strict;

## Package: IBEX::WS::ERx::Drug
##
## Purpose: Used for Drug tags for DrFirst calls
##
## Methods: None unique to this
##
## Tests:
package IBEX::WS::ERx::Drug;

use base 'IBEX::WS::ERx';

use constant {
  MAIN_TAG => 'Drug',

  DATA_MAPPING => {
    'NDCID'           => {'function' => \&_get_ndcs},
    'BrandName'       => {'field' => 'brand' },
    'DrugDescription' => {'function' => '_get_drug_description' },
    'Form'            => {'field' => 'form' },
    'Strength'        => {'field' => 'strength' },
  },

  PARAMS => [
    'ndcs',
    'brand',
    'long_brand',
    'form',
    'strength',
  ],
};

sub _get_ndcs {
  my $self = shift;
  return join ( ',', @{$self->data('ndcs')} );
}

sub _get_drug_description {
  my $self = shift;
  my $strength = $self->data('strength');
  my $doseform = $self->data('form');
  my $route    = $self->data('route');
  my @description_parts = ( $self->data('brand') );
  push @description_parts, $doseform if $doseform;
  push @description_parts, $strength if $strength;
  push @description_parts, $route if $route;
  return join ( ' ', @description_parts );
}

1;