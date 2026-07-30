use strict;

# Package: IBEX::Select
#
# Purpose: Create a select
#
# Methods: new
#          classes
#          data
#          data_entry
#          get_display
#          id
#          label_classes
#          on_blur
#          on_focus
#          on_change
#          options
#          select_all
#          selected
#          style

package IBEX::SuperSelect;

use IBEX::RenderObject::Element;
use JSON::XS;

use constant {
  # options for select_all
  ALL  => 'All',
  NONE => 'None',

  IS_MULTI => 0,
};

use constant PARAMS => {
  'classes'    => '',
  'data'       => {},
  'data_entry' => 0,
  'free_text'  => 0,
  'id'         => '',
  'label_classes' => '',
  'multiple'   => 0,
  'on_change'  => '',
  'options'    => [],
  'select_all' => ALL(),
  'selected'   => {},
  'style'      => {},
};

# Method:  new
# Purpose: Create a new select
# Params:  0: hashref of options (listed in PARAMS constant)
# Returns: self
sub new {
  my $class = shift;
  my $params = shift;

  my $self = bless {
    'lookup' => {},
  }, $class;

  foreach my $param (keys %{PARAMS()}) {
    my $default = PARAMS->{$param};
    $self->{$param} = ref $default eq ref [] ? []:
                      ref $default eq ref {} ? {}:
                                               $default;
    $self->$param($params->{$param}) if exists $params->{$param};
  }

  return $self;
}

# Method:  classes
# Purpose: Set and get the classes for the wrapper
# Params:  0: space-delimited list of classes
# Returns: string of space-delimited classes for the wrapper
sub classes {
  my $self = shift;
  my $classes = shift;

  if ($classes) {
    $self->{'classes'} = $classes;
  }

  return $self->{'classes'};
}

# Method:  data
# Purpose: Set and get the data values for the input
# Params:  0: hash of data- fields to set
# Returns: data hash
sub data {
  my $self = shift;
  my $data = shift;

  if ($data) {
    $self->{'data'} = $data;
  }
  return $self->{'data'};
}

# Method:  data_entry
# Purpose: Set and get the data entry flag of the select
# Params:  0: data_entry (optional)
# Returns: data_entry flag (0: display only, 1: data entry)
sub data_entry {
  my $self = shift;
  my $data_entry = shift;

  if ($data_entry) {
    $self->{'data_entry'} = $data_entry;
  }
  return $self->{'data_entry'};
}

# Method:  get_display
# Purpose: Get the renderable element
# Params:  none
# Returns: IBEX::RenderObject::Element
sub get_display {
  my $self = shift;

  my $id = $self->id();
  my $select_all = $self->select_all();

  my $wrapper_id = $id.'_wrapper';

  my $selected = $self->selected();
  my $options = $self->options();
  my @option_data;
  my @matched;
  foreach my $option (@{$options}) {
    push @option_data, {'value' => $option->{'value'}, 'text' => $option->{'text'}};
    if ($selected->{$option->{'value'}}) {
      $option->{'selected'} = 1;
      push @matched, $option;
    }
  }
  my @values = keys %{$selected};

  my $free_text_val = %{$selected} && !@matched ? $values[0] : '';

  my $text;
  if ((!@matched && $select_all eq NONE()) || (@matched == @{$options} && $select_all eq ALL())) {
    $text = $self->data_entry() ? '' : 'All';
  }
  elsif ($free_text_val) {
    $text = $free_text_val;
  }
  elsif (!@matched) {
    $text = '';
  }
  elsif (@matched == 1) {
    $text = $matched[0]->{'text'};
  }
  elsif ($self->data_entry()) {
    $text = 'Multiple';
  }
  else {
    $text = 'Filtered';
  }

  my %settings = (
    'classes' => $self->classes(),
    'label_classes' => $self->label_classes(),
    'data' => $self->data(),
    'free_text' => $self->free_text(),
    'free_text_val' => $free_text_val,
    'id'      => $id,
    'label_text' => $text,
    'multiple' => $self->multiple(),
    'none' => '',
    'style' => $self->style(),
    'options' => \@option_data,
  );

  if(%{$selected} && !$self->multiple()) {
    $settings{'selected'} = (keys %{$selected})[0];
  }

  my $wrapper = $self->get_wrapper();
  $wrapper->add_children(
    ['script', {'text'=>'require(["res/javascript/lib/superselect.js"], function(Select){new Select("#' . $wrapper_id . '", false, ' . encode_json(\%settings) .')});'}],
  );

  return $wrapper;
}

sub get_wrapper {
  my $self = shift;

  my $wrapper = IBEX::RenderObject::Element->new('span', {
    'id'          => $self->id() . '_wrapper',
    'select_all'  => $self->data_entry() ? '' : $self->select_all(),
    'change_on'   => $self->on_change(),
  });

  return $wrapper;
}

# Method:  free_text
# Purpose: Set and get the boolean indicating if the superselect can allow free text entries
# Params:  0: free_text (optional)
# Returns: free_text flag
sub free_text {
  my $self = shift;
  my $free_text = shift;

  if ($free_text) {
    $self->{'free_text'} = $free_text;
  }
  return $self->{'free_text'};
}

# Method:  id
# Purpose: Set and get the html id of the superselect select
# Params:  0: id (optional)
# Returns: html id
sub id {
  my $self = shift;
  my $id = shift;

  if ($id) {
    $self->{'id'} = $id;
  }
  return $self->{'id'};
}

# Method:  label_classes
# Purpose: Set and get the classes for the label
# Params:  0: space-delimited list of classes
# Returns: string of space-delimited classes for the label
sub label_classes {
  my $self = shift;
  my $label_classes = shift;

  if ($label_classes) {
    $self->{'label_classes'} = $label_classes;
  }

  return $self->{'label_classes'};
}

# Method:  multiple
# Purpose: Set and get the boolean indicating if the superselect can allow multiple selections
# Params:  0: id (optional)
# Returns: html id
sub multiple {
  my $self = shift;
  my $multiple = shift;

  if ($multiple) {
    $self->{'multiple'} = $multiple;
  }
  return $self->{'multiple'};
}

# Method:  on_change
# Purpose: Set and get the parameter for a js on_change
# Params:  0: js function (optional)
# Returns: on_change function
sub on_change {
  my $self = shift;
  my $on_change = shift;

  if ($on_change) {
    $self->{'on_change'} = $on_change;
  }
  return $self->{'on_change'};
}

# Method:  options
# Purpose: Set and get the options
# Params:  0: array or arrayref of options hashrefs with keys value and text (optional)
# Returns: arrayref of options hashrefs
sub options {
  my $self = shift;
  my @options = ref $_[0] eq ref [] ? @{$_[0]} : @_;

  foreach my $option (@options) {
    $self->{'lookup'}->{$option->{'value'}} = $option;
    push @{$self->{'options'}}, $option;
  }
  return $self->{'options'};
}

# Method:  select_all
# Purpose: Set and get parameter to include a select all option
# Params:  0: behavior of the select all option (optional)
# Returns: select_all setting
sub select_all {
  my $self = shift;
  my $select_all = shift;

  if (defined $select_all) {
    $self->{'select_all'} = $select_all;
  }

  return $self->{'select_all'};
}

# Method:  selected
# Purpose: Set and get the selected options values
# Params:  0: array or arrayref of values
# Returns: hashref of selected values as keys
sub selected {
  my $self = shift;
  my @selected = ref $_[0] eq ref [] ? @{$_[0]} : @_;

  if (@selected) {
    foreach my $selected (@selected) {
      $self->{'selected'}->{$selected} = 1;
    }
  }
  return $self->{'selected'};
}

# Method:  style
# Purpose: Set and get the html style of the superselect select
# Params:  0: style (optional)
# Returns: html style
sub style {
  my $self = shift;
  my $style = shift;

  if ($style) {
    $self->{'style'} = $style;
  }
  return $self->{'style'};
}

1;
