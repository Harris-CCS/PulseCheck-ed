use strict;

# Package: IBEX::Table::Column::TextArea
#
# Purpose: Column formatting for textarea field
#
# Methods: get_input_element
#
# Tests:
#

package IBEX::Table::Column::TextArea;

use base 'IBEX::Table::Column::TextField';

use constant INPUT_TAG => 'textarea';

use constant PARAMS => {
  %{__PACKAGE__->SUPER::PARAMS()},
  'maxlength' => '',
  'rows'      => 3,
  'width'     => '200px',
};

# Method:  get_input_element
# Purpose: Build textarea input for display
# Params:  0: IBEX::Table::Row object
# Returns: IBEX::RenderObject::Element
sub get_input_element {
  my $self = shift;
  my $row = shift;

  my $input = $self->SUPER::get_input_element($row);
  $input->set_attribs({'rows'=>$self->rows()});
  if (my $maxlength = $self->maxlength()) {
    $input->set_attribs({
        'onkeypress' => 'return maxLength(this,'.$maxlength.');',
        'onpaste'    => 'return maxLengthPaste(this,'.$maxlength.');',
      });
  }
  return $input;
}

1;
