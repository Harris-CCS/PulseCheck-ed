## Package: IBEX::WS::ERx::ProviderState
##
## Purpose: Create the tags for a ProviderState in DrFirst
##
## Tests:

use strict;

package IBEX::WS::ERx::ProviderState;

use base 'IBEX::WS::ERx';

use constant {
  MAIN_TAG => 'ProviderState',  
  
  DATA_MAPPING => {
    'State' => {'field' => 'provider_state'},
  },
  
  PARAMS => [
    'provider_state',
  ],
};

1;
