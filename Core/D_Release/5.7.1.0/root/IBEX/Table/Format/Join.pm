use strict;

# Package: IBEX::Table::Format::Join
#
# Purpose: Special formatting for IBEX::Table
#           This object is will join all the data objects
#
# Methods: format_text
#
# Tests:

package IBEX::Table::Format::Join;

use base 'IBEX::Table::Format';

use constant PARAMS => {
  %{__PACKAGE__->SUPER::PARAMS()},
  'data' => ['IBEX::Table::Format'],
};

# Method:  format_text
# Purpose: Combines all the data items' formatted text
# Params:  0: IBEX::Table::Row object
#          1: flag to return html escaped value
# Returns: formatted text
sub format_text {
  my $self = shift;
  my $row = shift;
  my $html_safe = shift;

  my $value;
  foreach my $item (@{$self->data()}) {
    $value .= $item->format_text($row,$html_safe);
  }
  return $value;
}

1;
