use strict;

## Package: IBEX::Procedures::Element
##
## Purpose: Generic simple object to represent an element of a procedure
##
## Methods: new
##          get_code_system
##          get_code_system_name
##          get_display_name
##          get_qualifiers
##
## Tests:   IBEX_Procedures_Element.t

package IBEX::Procedures::Element;
use base 'IBEX::Procedures';

## Method:  new
##
## Purpose: Create a new IBEX::Procedures::Element object
##
## Params:  0: Reference to a hash of input data
##
## Returns: A new IBEX::Procedures::Element object
sub new {
  my $class = shift;
  my $data  = shift;

  my $self = bless {IBEX::Procedures::DATA_KEY() => $data}, $class;

  return $self;
}

## Method:  get_code_system
##
## Purpose: Get the code system for this element
##
## Params:  None
##
## Returns: The code system for the element
sub get_code_system {
  my $self = shift;

  return $self->_get('oid');
}

## Method:  get_code_system_name
##
## Purpose: Get the code system name for this element
##
## Params:  None
##
## Returns: The code system name for the element
sub get_code_system_name {
  my $self = shift;

  return $self->_get('system_name');
}

## Method:  get_display_name
##
## Purpose: Get the display name for this element
##
## Params:  None
##
## Returns: The display name for the element
sub get_display_name {
  my $self = shift;

  return $self->_get('display_name');
}

## Method:  get_qualifiers
##
## Purpose: Get the qualifiers for this element
##
## Params:  None
##
## Returns: A reference to a list of qualifier IBEX::Procedures::Element
##          objects
sub get_qualifiers {
  my $self = shift;

  return $self->_get('qualifiers');
}

1;
