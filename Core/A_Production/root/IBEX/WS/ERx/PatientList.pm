use strict;

## Package: IBEX::WS::ERx::PatientList
##
## Purpose: Create a <PatientList> tag for DrFirst calls
##
## Methods: _get_xml_data
##
## Tests:
package IBEX::WS::ERx::PatientList;

use base 'IBEX::WS::ERx';

use constant {
  MAIN_TAG => 'PatientList',
  
  PARAMS => [
    @{__PACKAGE__->SUPER::PARAMS()},
    {'patients' => ['IBEX::Patient']}, ## an array of IBEX::Patient objects
  ],
};

## Method: _get_xml_data
##
## Purpose: Get the XML data for the PatientList
##
## Parameters: None
##
## Returns: The <PatientList> tag
sub _get_xml_data {
  my $self = shift;    

  my $org = $self->data('org');
  my @patients = map { {'patient' => $_, 'org' => $org} } @{$self->data('patients')};
  return $self->_make_multiple_tags('patient', \@patients);
}

1;
