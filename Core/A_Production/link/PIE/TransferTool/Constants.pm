use strict;

package TransferTool::Constants;

use base 'IBEX::Constants';

use constant {
  TRUE    => 1,
  FALSE   => 0,
  
  SUCCESS => 1,
  FAILURE => 0,
  
  YES     => 1,
  NO      => 0,
  
  ACTIVE => 1,
  INACTIVE => 0,
  
  STOPPED  => 0,
  STARTED  => 1,
  
  SECONDS_IN_DAY  => (60 * 60) * 24,
  
};

# Error messages
use constant {
  ERROR_INVALID_XML => 'The PulseCheck Trigger file does not contain valid XML.',
};

BEGIN {
    IBEX::Constants::setup_export();
}


1;
