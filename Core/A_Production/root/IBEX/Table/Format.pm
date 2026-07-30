use strict;

# Package: IBEX::Table::Format
#
# Purpose: Special formatting for IBEX::Table
#           This object handles simple, single data items (plain text and IBEX::Table::Field)
#
# Methods: new
#          format_text
#
# Tests:   

package IBEX::Table::Format;

use base 'IBEX::Table::Common';

use IBEX::Escape;

use constant PARAMS => {
  %{__PACKAGE__->SUPER::PARAMS()},
  'data' => [],
};

# Method:  new
# Purpose: Create a new IBEX::Table::Format object
# Params:  0: parameter for data (only 1)
#              or
#             parameters hash or hashref
#             keys: values in PARAMS constant
# Returns: self
sub new {
  my $class = shift;
  my $params = ref $_[0] eq ref {} ? shift:
               !(@_ % 2)           ? {@_}:
                                     {'data'=>[@_]};
  return $class->SUPER::new($params);
}

# Method:  format_text
# Purpose: get the formatted text
# Params:  0: IBEX::Table::Row object
# Returns: value
sub format_text {
  my $self = shift;
  my $row = shift;
  my $html_safe = shift;

  my $value;
  my $item = $self->data->[0];
  if (!ref $item) {
    $value = $item;
  }
  elsif (UNIVERSAL::isa($item, 'IBEX::Table::Field')) {
    $value = $row->get_value($item);
  }
  if ($html_safe) {
    $value = IBEX::Escape::html_escape($value);
  }
  return $value;
}

1;
