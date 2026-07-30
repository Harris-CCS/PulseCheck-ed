## Package: IBEX::WS::ERx::ProviderList
##
## Purpose: Create a <ProviderList> tag for DrFirst calls
##
## Methods: _get_xml_data
##
## Tests:

use strict;

package IBEX::WS::ERx::ProviderList;

use base 'IBEX::WS::ERx';

use constant {
  MAIN_TAG => 'ProviderList',
  
  PARAMS => [
    @{__PACKAGE__->SUPER::PARAMS()},
    {'providers' => []}, ## an array of Provider selections that are needed
  ],
};

## Method: _get_xml_data
##
## Purpose: Get the XML data for the ProviderList
##
## Parameters: None
##
## Returns: The <ProviderList> tag
sub _get_xml_data {
  my $self = shift;
  return $self->_make_multiple_tags( 'provider', [map { {'provider_user' => $_} } @{$self->data('providers')}] );
}

1;
