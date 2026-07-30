use strict;

# Package: IBEX::Table::Constants
#
# Purpose: Common constants for IBEX::Table objects

package IBEX::Table::Constants;

use base 'IBEX::Constants';

use constant {
  # sort constants
  SORT_ASC  => 1,
  SORT_DESC => -1,
  SORTABLE  => 0,
  NOT_SORTED => -1,
  # My Filter constant
  MY_FILTER => 'My Filter',
};

# html row css classes
use constant ROW_CLASS => [
  'data_row0',
  'data_row1',
];

BEGIN {
    IBEX::Constants::setup_export();
}

1;
