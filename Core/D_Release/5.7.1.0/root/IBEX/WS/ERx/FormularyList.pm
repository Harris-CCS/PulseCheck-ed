use strict;

## Package: IBEX::WS::ERx::FormularyList
##
## Purpose: Create a <FormularyList> tag for DrFirst calls
##
## Methods: _get_xml_data
##
## Tests:
package IBEX::WS::ERx::FormularyList;

use base 'IBEX::WS::ERx';

use constant {
  MAIN_TAG => 'FormularyList',
  
  PARAMS => [
    @{__PACKAGE__->SUPER::PARAMS()},
    {'formularies' => []}, ## an array of Formulary types that are needed
  ],
};

## Method: _get_xml_data
##
## Purpose: Get the XML data for the FormularyList
##
## Parameters: None
##
## Returns: The <FormularyList> tag
sub _get_xml_data {
  my $self = shift;    

  return $self->_make_multiple_tags('formulary', $self->data('formularies'));
}

1;
