use strict;

## Package: IBEX::WS::ERx::Formulary
##
## Purpose: Used for Formulary tags for DrFirst calls
##
## Methods: None unique to this 
##
## Tests:
package IBEX::WS::ERx::Formulary;

use base 'IBEX::WS::ERx';

use constant {
  MAIN_TAG => 'Formulary',
  
  DATA_MAPPING => {
    'SourceNetwork' => {'field' => 'srcNetwork'},
    'PublisherID'   => {'field' => 'publisherID'},
    'Type'          => {'field' => 'type'},
    'ExternalID'    => {'field' => 'externalID'}
  },
  
  PARAMS => [
    @{__PACKAGE__->SUPER::PARAMS()},
    {'srcNetwork' => 1},
    {'publisherID' => 1},
    {'type' => 1},
    {'externalID' => 1},
  ],
  
  TYPE_FSL => 'fsl', # Formulary Status List
  TYPE_ALT => 'alt', # Alternatives List
  TYPE_COVER => 'cov', # Coverage List
  TYPE_COPAY => 'cop', # Co-pay list
};

1;