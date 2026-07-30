## Package: IBEX::Patient::Meds::Rx
##
## Purpose: Main sub class for reading and writing RX meds for patient
##          most anything that is RX specific (as oppossed to medication services) should be done here
##
## Methods: new
##
## Tests:
package IBEX::Patient::Meds::Rx;
use strict;
use parent 'IBEX::Patient::Meds';

## Method: new
##
## Purpose: Create a new IBEX::Patient::Meds::Rx object
##
## Parameters:
##   0: db handle (will be converted to IBEX:DB)
##   1: $IBEX
##   2: $SITE
##   3: $USER
##
## Returns: a new IBEX::Patient::Meds::Rx object
sub new {
  my ( $class, $db, $ibex, $site, $user ) = @_;
  return $class->SUPER::new( $db, $ibex, $site, $user, $class->RX_TYPE() );
}

1;