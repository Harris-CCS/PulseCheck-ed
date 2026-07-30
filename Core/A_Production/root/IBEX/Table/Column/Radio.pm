use strict;

# Package: IBEX::Table::Column::Radio
#
# Purpose: Column formatting for Radio buttons
#
# Methods: get_field_display
#          get_defaults
#          get_input_element
#

package IBEX::Table::Column::Radio;

use base 'IBEX::Table::Column';

use constant PARAMS => {
  %{__PACKAGE__->SUPER::PARAMS()},
  'hidden' => 'IBEX::Table::Format',
};

use constant {
  ALIGN          => 'center',
  DISPLAY_TAG    => 'input',
  DISPLAY_ATTRIB => 'checked',
  INPUT_TYPE     => 'Radio',
};

# Method:  get_field_display
# Purpose: get the display element for the entire field
# Params:  0: IBEX::Table::Row object
# Returns: IBEX::RenderObject::Element object
sub get_field_display {
  my $self = shift;
  my $row = shift;

  my $field_element = $self->SUPER::get_field_element($row);
  $field_element->append_child($self->get_input_element($row));

  return $field_element;
}

# Method:  get_defaults
# Purpose: get the formatted default value
# Params:  0: IBEX::Table::Row object
# Returns: arrayref of value
sub get_defaults {
  my $self = shift;
  my $row = shift;

  return [$self->get_display_text($row,1)];
}

# Method:  get_input_element
# Purpose: get the input element for display
# Params:  0: IBEX::Table::Row object
# Returns: IBEX::RenderObject::Element object
sub get_input_element {
  my $self = shift;
  my $row = shift;

  my $radio = $self->SUPER::get_input_element($row);
  my $hidden = $self->hidden();
  my $is_hidden = UNIVERSAL::isa($hidden, 'IBEX::Table::Format') ? $hidden->format_text($row) : $hidden;

  $radio->set_attribs({
    'style'   => {
      'display' => $is_hidden ? 'none' : '',
    },
    'name'    => $row->group_id(),
    'checked' => $self->get_display_text($row,1),
    'value'   => $row->get_id(),
  });
  
  return $radio;
}

1;
