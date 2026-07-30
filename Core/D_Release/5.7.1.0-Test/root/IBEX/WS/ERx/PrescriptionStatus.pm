use strict;

## Package: IBEX::WS::ERx::PrescriptionStatus
##
## Purpose: Create the tags/data for a Prescription when retreiving status of a submitted prescription in DrFirst
##
## Methods: 
##
## Tests:
package IBEX::WS::ERx::PrescriptionStatus;

use base 'IBEX::WS::ERx';

use constant {
  MAIN_TAG => 'Prescription',  

  DATA_MAPPING => {
    'RcopiaID' => {'field' => 'prescription'},
    'PrescriptionOrderNumber' => { 'field' => 'order_number' },
  },
  
  PARAMS => [
    @{__PACKAGE__->SUPER::PARAMS()},
    'prescription',
    'order_number',
  ],
};

1;