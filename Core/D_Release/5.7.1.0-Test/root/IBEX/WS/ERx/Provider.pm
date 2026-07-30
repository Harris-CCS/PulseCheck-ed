use strict;

## Package: IBEX::WS::ERx::Provider
##
## Purpose: Create the tags for a Provider in DrFirst

## Tests:
package IBEX::WS::ERx::Provider;

use base 'IBEX::WS::ERx';

use constant {
  MAIN_TAG => 'Provider',  
  
  DATA_MAPPING => {
    'RcopiaID' => {'field' => 'provider_rcopia'},
    'Username' => {'field' => 'provider_user'},
  },
  
  PARAMS => [
    'provider_rcopia',
    'provider_user',
  ],
};

1;
