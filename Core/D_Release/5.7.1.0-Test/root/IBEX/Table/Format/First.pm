use strict;

# Package: IBEX::Table::Format::First
#
# Purpose: Special formatting for IBEX::Table
#           This object is will use the first item that contains data
#
# Methods: format_text
#
# Tests:

package IBEX::Table::Format::First;

use base 'IBEX::Table::Format';

use constant PARAMS => {
  %{__PACKAGE__->SUPER::PARAMS()},
  'data' => ['IBEX::Table::Format'],
};

# Method:  format_text
# Purpose: Return formatted text for the first item that contains data
# Params:  0: IBEX::Table::Row object
#          1: flag to return html escaped value
# Returns: formatted text
sub format_text {
  my $self = shift;
  my $row = shift;
  my $html_safe = shift;

  my $value;
  foreach my $item (@{$self->data()}) {
    if ($value = $item->format_text($row,$html_safe)) {
      last;
    }
  }
  return $value;
}

1;
