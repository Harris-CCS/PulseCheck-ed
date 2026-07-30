use strict;

# Package: IBEX::WS::ERx::Constants
#
# Purpose: Constants for IBEX::WS::ERx
#
# Usage:   The constants will be in the IBEX::WS::ERx::Constants namespace by default
#          If it is safe to export all constants to the calling namespace, do:
#              use IBEX::WS::ERx::Constants qw(:all);
package IBEX::WS::ERx::Constants;

use parent 'IBEX::Constants';

use constant {
  WITHDREW_ERX_HX_CONSENT => 'This patient has withdrawn consent for e-Rx medication history requests. No medication history from the e-Rx network will display.',
};

BEGIN {
  IBEX::Constants::setup_export();
}

1;