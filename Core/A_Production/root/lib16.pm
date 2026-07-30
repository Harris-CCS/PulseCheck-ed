# still around for the interface (ibexmed.ibx) that uses this.
# Everything else should be using IBEX::Medication, IBEX::Patient::Meds, and their sub classes

use strict;

package IBEX::MEDICATION;

use IBEX::Medication;

sub load_from_patient {
  shift; ## get rid of the IBEX::MEDICATION class
  return IBEX::Medication->load_from_patient(@_);
}

1;