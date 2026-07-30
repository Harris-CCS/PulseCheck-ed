use strict;

## Package: IBEX::WS::ERx::PrescriptionList
##
## Purpose: Create a <PrescriptionList> tag for DrFirst calls
##
## Methods: _get_xml_data
##
## Tests:
package IBEX::WS::ERx::PrescriptionList;

use base 'IBEX::WS::ERx';

use constant {
  MAIN_TAG => 'PrescriptionList',
  
  PARAMS => [
    @{__PACKAGE__->SUPER::PARAMS()},
    {'prescriptions' => []}, ## an array of Prescription types that are needed
  ],
};

## Method: _get_xml_data
##
## Purpose: Get the XML data for the PrescriptionList
##
## Parameters: None
##
## Returns: The <PrescriptionList> tag
sub _get_xml_data {
  my $self = shift;    

  return $self->_make_multiple_tags('prescription_status', [map { {'prescription' => $_} } @{$self->data('prescriptions')}]);
}

1;
