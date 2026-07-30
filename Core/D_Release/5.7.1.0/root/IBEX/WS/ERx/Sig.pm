use strict;

## Package: IBEX::WS::ERx::Sig
##
## Purpose: Create a <Sig> tag and its subordinate information for DrFirst calls
##
## Methods: _get_xml_data
##
## Tests:
package IBEX::WS::ERx::Sig;

use base 'IBEX::WS::ERx';

use constant {
  MAIN_TAG => 'Sig',
  
  DATA_MAPPING => {
    'Dose'                  => {'field'   => 'dose'}, 
    'DoseUnit'              => {'field'   => 'dose_unit'},
    'DoseTiming'            => {'field'   => 'dose_timing'},
    'Quantity'              => {'field'   => 'quantity'},
    'QuantityUnit'          => {'field'   => 'quantity_unit'},
    'SubstitutionPermitted' => {'field'   => 'substitution'},
    'OtherNotes'            => {'field'   => 'pharm_notes'},
    'PatientNotes'          => {'field'   => 'patient_notes'},
    'Refills'               => {'field'   => 'refills'},
    'Drug'                  => {'tag_set' => 'drug'},
  },
  
  PARAMS => [
    'dose',
    'dose_unit',
    'dose_timing',
    'quantity',
    'quantity_unit',
    'substitution',
    'pharm_notes',
    'patient_notes',
    'refills',
  ],
};

1;