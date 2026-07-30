## Package: IBEX::WS::ERx::DrugList
##
## Purpose: Create a <DrugList> tag for DrFirst calls
##
## Methods: _get_xml_data
##
## Tests:

use strict;

package IBEX::WS::ERx::DrugList;

use base 'IBEX::WS::ERx';

use constant {
  MAIN_TAG => 'DrugList',
  
  PARAMS => [
    @{__PACKAGE__->SUPER::PARAMS()},
    {'drug_list' => []}, # a list of drug info where each entry is an array of NDC codes for the drug
  ],
};

## Method: _get_xml_data
##
## Purpose: Get the XML data for the DrugList
##
## Parameters: None
##
## Returns: The <DrugList> tag
sub _get_xml_data {
  my $self = shift;
  return $self->_make_multiple_tags('drug', [map { {'ndcs' => $_} } @{$self->data('drug_list')}]);
}

1;
