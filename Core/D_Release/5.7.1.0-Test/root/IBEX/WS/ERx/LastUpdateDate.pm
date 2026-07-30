use strict;

## Package: IBEX::WS::ERx::LastUpdateDate
##
## Purpose: Create the tags for a LastUpdateDate in DrFirst

## Tests:
package IBEX::WS::ERx::LastUpdateDate;
  
use base 'IBEX::WS::ERx';

use constant {
  MAIN_TAG => 'LastUpdateDate',

  DATA_MAPPING => {
    '' => {'field' => 'last_update_date'}
  },
  PARAMS => [
    'last_update_date',
  ],
};

1;
