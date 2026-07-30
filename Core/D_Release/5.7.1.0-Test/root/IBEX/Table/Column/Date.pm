use strict;

# Package: IBEX::Table::Column::Date
#
# Purpose: Create a Date input
#
# Methods: get_input_element
#
# Tests:
#

package IBEX::Table::Column::Date;

use lib54;
use IBEX::Table::Constants qw(:all);
use base qw(IBEX::Table::Column);

use constant {
  INPUT_TAG    => 'div',
  DEFAULT_SORT => SORT_DESC(),
  USE_FORMATTED_TEXT => 0,
};

use constant PARAMS => {
  %{__PACKAGE__->SUPER::PARAMS()},  
  'calendar'        => 0,
  'future'          => 0,
  'no_blanks'       => 0,
  'required_fields' => 0,
  'start_date'      => 0,
  'time'            => 0,
  'unknown'         => 0,
};

# Method:  get_input_element
# Purpose: Build the date input element for display
# Params:  0: IBEX::Table::Row object
# Returns: IBEX::RenderObject::Element
sub get_input_element {
  my $self = shift;
  my $row = shift;

  my $input = $self->SUPER::get_input_element($row);

  my $params = {
    'prefix'              => $self->get_input_id($row),
    'no_calendar'         => !$self->calendar(),
    'no_setup'            => $self->calendar(),
    'no_blanks'           => $self->no_blanks(),
    'allow_blank_entry'   => !$self->no_blanks(),
    'allow_partial_dates' => !$self->no_blanks(),
    'show_unknown'        => $self->unknown(),
  };

  if (my $required_fields = $self->required_fields()) {
    $params->{'required_fields'} = $self->required_fields();
  }
  
  if (my $start_date = $self->start_date()) {
    if (length $start_date < 12) {
      $start_date .= '0' x (12-length($start_date));
    }
    $params->{'min'} = $start_date;
    $params->{'beg_year'} = substr $start_date, 0, 4;
  }
  if (!$self->future()) {
    $params->{'end_year'} = (localtime)[5] + 1900;
  }

  my $date_widget;
  if ($self->time()) {
    unless (defined $params->{'split_time'}) {
      $params->{'split_time'} = 1; 
    }
    $date_widget = IBEX::LocalizedDateTimeEntry::long_widget($params);
  }
  else {
    $date_widget = IBEX::LocalizedDateTimeEntry::short_widget($params);
  }

  $input->set_attribs({'innerHTML'=>$date_widget});

  return $input;
}

1;
