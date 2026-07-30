use strict;

## Package: IBEX::WS::ERx::IndexDrug
##
## Purpose: Used for Drug tags for DrFirst calls
##
## Methods: None unique to this 
##
## Tests:
package IBEX::WS::ERx::IndexDrug;

use base 'IBEX::WS::ERx';

use constant {
  MAIN_TAG => 'IndexDrug',
  
  DATA_MAPPING => {
    'NDCID' => {'field' => 'ndc'}, 
  },
  
  PARAMS => [
    @{__PACKAGE__->SUPER::PARAMS()},
    {'ndc' => 1}, ## an ndc number
  ],
};

1;