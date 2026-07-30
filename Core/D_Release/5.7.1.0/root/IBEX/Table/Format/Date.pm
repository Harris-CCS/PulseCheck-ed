use strict;

# Package: IBEX::Table::Format::Date
#
# Purpose: Formatting for dates
#
# Methods: format_text
#

package IBEX::Table::Format::Date;

use IBEX::Escape;
use IBEX::Time;
use base 'IBEX::Table::Format';

use constant PARAMS => {
  %{__PACKAGE__->SUPER::PARAMS()},
  'full_date' => 0,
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

  my $value = $self->SUPER::format_text($row);
  if ($value !~ /\D/ && length $value > 4) {
    $value = IBEX::Time::date2str($value,!$self->full_date());
  }
  if ($html_safe) {
    $value = IBEX::Escape::html_escape($value);
  }
  return $value;
}

1;
