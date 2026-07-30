use strict;

## Package: IBEX::WS::ERx::SearchDrug
##
## Purpose: Create the tags to do a pharmacy search in DrFirst
##
## Methods: get_all_day
##          get_long_term
##          get_mail_order
##          get_specialty
##          _convert_checkbox
##
## Tests:
package IBEX::WS::ERx::SearchDrug;

use base 'IBEX::WS::ERx';

use constant {
  MAIN_TAG => 'Search',  
  
  DATA_MAPPING => {
    'SearchString' => {'field' => 'drug_search_string'},
    'Maximum' => {'field' => 'drug_search_max', 'default' => 20},
  },
  
  PARAMS => [
    'drug_search_string', 
    'drug_search_max',
  ],
};

1;