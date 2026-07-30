use strict;

# Package: IBEX::Table::Format::Condition
#
# Purpose: Special formatting for IBEX::Table
#           This object is choose the proper item from data based on the condition
#             $self->condition can be:
#             - scalar (evaluated in the calling program)
#             - IBEX::Table::Field (will evaluate to true if $row->get_value returns a non-zero value)
#             - IBEX::Table::Format (Recursive call to more Format objects)
#           If $self->data contains 1 item, it behaves like an "if"
#           If $self->data contains 2 items, it behaves like a ternary
#
# Methods: format_text
#
# Tests:

package IBEX::Table::Format::Condition;

use base 'IBEX::Table::Format';

use constant PARAMS => {
  %{__PACKAGE__->SUPER::PARAMS()},
  'condition' => 'IBEX::Table::Format',
  'data'      => ['IBEX::Table::Format'],
};

# Method:  format_text
# Purpose: Returns the proper data object
# Params:  0: IBEX::Table::Row
#          1: flag to return html escaped value
# Returns: formatted text
sub format_text {
  my $self = shift;
  my $row = shift;
  my $html_safe = shift;

  my $condition = $self->condition();
  my $data = $self->data();
  my $value;

  if ($condition->format_text($row)) {
    $value = $data->[0]->format_text($row,$html_safe);
  }
  elsif (exists $data->[1]) {
    $value = $data->[1]->format_text($row,$html_safe);
  }
  return $value;
}

1;
