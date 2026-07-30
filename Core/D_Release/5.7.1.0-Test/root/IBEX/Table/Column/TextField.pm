use strict;

# Package: IBEX::Table::Column::TextField
#
# Purpose: Column formatting for text input field
#
# Methods: get_input_element
#
# Tests:
#

package IBEX::Table::Column::TextField;

use base qw(IBEX::Table::Column);

use constant INPUT_TYPE => 'text';

use constant PARAMS => {
  %{__PACKAGE__->SUPER::PARAMS()},
  'maxlength' => '',
};

# Method:  get_input_element
# Purpose: Build text input for display
# Params:  0: IBEX::Table::Row object
# Returns: IBEX::RenderObject::Element
sub get_input_element {
  my $self = shift;
  my $row = shift;
  
  my $input = $self->SUPER::get_input_element($row);
  if (my $maxlength = $self->maxlength()) {
    $input->set_attribs({'maxlength'=>$maxlength});
    if ($maxlength < 20) { ## text fields default to 20 characters
      $input->set_attribs({'size'=>$maxlength});
    }
  }
  return $input;
}

1;
