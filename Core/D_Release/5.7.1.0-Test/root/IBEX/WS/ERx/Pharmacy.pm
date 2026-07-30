use strict;

## Package: IBEX::WS::ERx::Pharmacy
##
## Purpose: Create the tags for a Pharmacy in DrFirst

## Tests:
package IBEX::WS::ERx::Pharmacy;

use base 'IBEX::WS::ERx';

use constant {
  MAIN_TAG => 'Pharmacy',

  DATA_MAPPING => {
    'RcopiaID' => {'field' => 'pharmacy_rcopia'},
    'PharmacyState' => {'field' => 'provider_state'},
  },

  PARAMS => [
    'pharmacy_rcopia',
    'provider_state',
  ],
};

1;
