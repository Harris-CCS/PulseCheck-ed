use strict;

# Package: IBEX::Table::Format::Remap
#
# Purpose: Special formatting for IBEX::Table
#           This object will remap known values
#
# Methods: format_text
#

package IBEX::Table::Format::Remap;

use IBEX::Escape;
use base 'IBEX::Table::Format';

use constant PARAMS => {
  %{__PACKAGE__->SUPER::PARAMS()},
  'remap' => {},
};

# Method:  format_text
# Purpose: maps the value to a different value
# Params:  0: IBEX::Table::Row object
#          1: flag to return html escaped value
# Returns: formatted text
sub format_text {
  my $self = shift;
  my $row = shift;
  my $html_safe = shift;

  my $value = $self->remap->{$self->SUPER::format_text($row)};
  if ($html_safe) {
    $value = IBEX::Escape::html_escape($value);
  }
  return $value;
}

1;
