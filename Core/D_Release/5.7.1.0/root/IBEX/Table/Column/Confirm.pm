use strict;

# Package: IBEX::Table::Column::Confirm
#
# Purpose: Column formatting for confirm checkbox
#
# Methods: get_title_display
#

package IBEX::Table::Column::Confirm;

use IBEX::Table::Constants qw(:all);
use base 'IBEX::Table::Column::Checkbox';

use constant PARAMS => {
  %{__PACKAGE__->SUPER::PARAMS()},
  'interact' => 0,
};

use constant DEFAULT_SORT => SORT_DESC();

# Method:  get_title_display
# Purpose: add a select all checkbox to the title display
# Params:  0: IBEX::Table object
# Returns: IBEX::RenderObject::Element object
sub get_title_display {
  my $self = shift;
  my $table = shift;

  my $header = $self->SUPER::get_title_display($table);
  if ($table->editable() && $self->editable()) {
    my $field_name = $self->get_field_name();
    $header->append_child('input', {
        'fieldName' => $field_name,
        'type'      => 'checkbox',
        'interact'  => $self->interact(),
        'id'        => $field_name . '_select_all',
      });
  }
  return $header;
}

1;
