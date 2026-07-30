use strict;

################################################################################
##
## Package: IBEX::Table::Field
##
## Purpose: AJAX table Field
##
## Methods: method
##
## Tests: 
##
################################################################################

package IBEX::Table::Field;

use base 'IBEX::Table::Common';

use constant PARAMS => {
  %{__PACKAGE__->SUPER::PARAMS()},
  'method' => '',
  'name'   => '',
};

##------------------------------------------------------------------------------
##
## Method: method
##
## Purpose: set and get method to retrieve field
##
## Parameters: 0: method name (optional)
##
## Returns: method name
##
##------------------------------------------------------------------------------
sub method {
  my $self = shift;
  my $method = shift;
  return $self->SUPER::method($method) || $self->name();
}

1;
