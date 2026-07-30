use strict;

## Package: IBEX::WS::ERx::Prescription
##
## Purpose: Create the tags/data for a Prescription in DrFirst
##
## Methods: 
##
## Tests:
package IBEX::WS::ERx::Prescription;

use base 'IBEX::WS::ERx';

use constant {
  MAIN_TAG => 'Prescription',  

  DATA_MAPPING => {
    'Patient'  => {'tag_set'  => 'patient'}, 
    'Pharmacy' => {'tag_set'  => 'pharmacy'},
    'Provider' => {'tag_set'  => 'provider'},
    'Sig'      => {'tag_set'  => 'sig'},
    'EligibilityCheckIDList'  => {'function' => \&get_insurance},
  },
  
  PARAMS => [
    'insurance',
    @{__PACKAGE__->SUPER::PARAMS()}
  ],
};

## Method: get_insurance
##
## Purpose: Get the insurance CheckID for the patient
##
## Parameters: None
##
## Returns: a hash ref used to make a <CheckID> tag with the patient's current insurance
sub get_insurance {
  my $self = shift;
  
  return {'CheckID' => [$self->data('insurance')]};
}

1;