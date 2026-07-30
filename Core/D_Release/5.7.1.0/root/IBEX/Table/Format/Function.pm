use strict;

# Package: IBEX::Table::Format::Function
#
# Purpose: Special formatting for IBEX::Table
#           This object handles formatting done with an external function
#
# Methods: format_text
#          function
#
# Tests:   

package IBEX::Table::Format::Function;

use IBEX::Escape;
use base 'IBEX::Table::Format';

use constant PARAMS => {
  %{__PACKAGE__->SUPER::PARAMS()},
  'function' => '',
};

# Method:  format_text
# Purpose: Formats the value through the specified function
# Params:  0: IBEX::Table::Row object
#          1: flag to return html escaped value
# Returns: formatted text
sub format_text {
  my $self = shift;
  my $row = shift;
  my $html_safe = shift;

  my $function = $self->function();
  my $value = $function->($self->SUPER::format_text($row));
  if ($html_safe) {
    $value = IBEX::Escape::html_escape($value);
  }
  return $value;
}

1;
