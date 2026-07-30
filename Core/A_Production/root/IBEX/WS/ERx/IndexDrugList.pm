use strict;

## Package: IBEX::WS::ERx::IndexDrugList
##
## Purpose: Create a <IndexDrugList> tag for DrFirst calls
##
## Methods: _get_xml_data
##
## Tests:
package IBEX::WS::ERx::IndexDrugList;

use base 'IBEX::WS::ERx';

use constant {
  MAIN_TAG => 'IndexDrugList',
  
  PARAMS => [
    @{__PACKAGE__->SUPER::PARAMS()},
    {'ndcs' => []}, ## an array of drug NDC numbers
  ],
};

## Method: _get_xml_data
##
## Purpose: Get the XML data for the IndexDrugList
##
## Parameters: None
##
## Returns: The <IndexDrugList> tag
sub _get_xml_data {
  my $self = shift;    

  return $self->_make_multiple_tags('index_drug', [map { {'ndc' => $_} } @{$self->data('ndcs')}]);
}

1;
