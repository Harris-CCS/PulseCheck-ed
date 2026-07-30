use strict;

# Package: IBEX::MultiSelect
#
# Purpose: Create a multiselect dropdown
#
# Methods: new
#          data_entry
#          free_text
#          free_text_val
#          get_display
#          id
#          on_blur
#          on_focus
#          on_change
#          options
#          select_all
#          selected
#          style

package IBEX::MultiSelect;

use IBEX::RenderObject::Element;

use constant {
  # options for select_all
  ALL  => 'All',
  NONE => 'None',
  # other default
  OTHER_DEFAULT => 'Other, please describe',
};

use constant PARAMS => {
  'data_entry' => 0,
  'free_text'  => 0,
  'free_text_val' => 0,
  'id'         => '',
  'on_blur'    => '',
  'on_focus'   => '',
  'on_change'  => '',
  'options'    => [],
  'select_all' => ALL(),
  'selected'   => {},
  'style'      => {},
};

# Method:  new
# Purpose: Create a new multiselect dropdown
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

# Method:  data_entry
# Purpose: Set and get the data entry flag of the multiselect dropdown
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

# Method:  free_text
# Purpose: Set and get the placeholder text indicating if the multiselect can allow free text entries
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

# Method:  free_text_val
# Purpose: Set and get the free text value being used
# Params:  0: free_text (optional)
# Returns: free_text flag
sub free_text_val {
  my $self = shift;
  my $free_text = shift;

  if ($free_text) {
    $self->{'free_text_val'} = $free_text;
  }
  return $self->{'free_text_val'};
}

# Method:  get_display
# Purpose: Get the renderable element
# Params:  none
# Returns: IBEX::RenderObject::Element
sub get_display {
  my $self = shift;

  my $id = $self->id();
  my $select_all = $self->select_all();
  my $wrapper = IBEX::RenderObject::Element->new('span', {
    'id'          => $id.'_wrapper',
    'style'       => 'display:inline-block',
    'select_all'  => $self->data_entry() ? '' : $select_all,
    'on_blur'     => $self->on_blur(),
    'on_focus'    => $self->on_focus(),
    'on_change'   => $self->on_change(),
    'onmouseover' => 'new MultiSelect(this);',
    'children' => [
      ['script', {'text'=>'loadJS("javascript/multi_select.js");'}],
      ['input', {'type'=>'hidden','id'=>'data_entry','value'=>$self->data_entry()}]
    ],
  });
  my $display = $wrapper->append_child('div', {
    'id'    => $id.'_label',
    'class' => 'form-control medium',
  });
  $wrapper->append_child('input', {
    'id'    => $id,
  	'name'  => $id,
  	'type'  => 'hidden',
  	'value' => '',
  });
  my $list = $wrapper->append_child('ul', {
    'id'       => $id.'_list',
    'style'     => 'display:none',
    'class'    => 'ui-autocomplete ui-front ui-menu ui-widget ui-widget-content ui-corner-all',
  });

  my $options = $self->options();
  my $selected = $self->selected();
  my @matched;
  foreach my $option (@{$options}) {
    if ($option->{'text'} eq $self->free_text_val() || $option->{'text'} eq $self->free_text()) {
      my $item = $list->append_child('li', {
        'class' => 'ui-menu-item',
        'style' => 'white-space: nowrap !important;',
        'children'  => [
          ['a', {
           'class' => 'ui-corner-all',
           'children'  => [
             ['input', {
              'id'    => $id.'_free_opt',
              'name'  => $id.'_inp',
              'type'  => 'checkbox',
              'checked' => ($self->free_text_val() ? 1 : ''),
             }],
             ['input', {
              'id'          => $id.'_free_inp',
              'name'        => $id.'_free_inp',
              'type'        => 'text',
              'maxlength'   => 80,
              'placeholder' => ($self->free_text() && !$self->free_text_val() ? OTHER_DEFAULT() : ''),
              'value'       => ($self->free_text_val() ? $self->free_text_val() : ''),
             }],
           ],
		  }],
        ],
      });
      push @matched, $option if $self->free_text_val();
      next;
    }
    my $item = $list->append_child('li', {
	  'class' => 'ui-menu-item',
    'style' => 'white-space: nowrap !important;',
	  'data-val' => $option->{'value'},
	  'children'  => [
        ['a', {
         'class' => 'ui-corner-all',
         'children'  => [
	       ['input', {
		    'name'  => $id.'_inp',
		    'type'  => 'checkbox',
            'value' => $option->{'value'},
            'checked' => ($selected->{$option->{'value'}} ? 1 : ''),
	       }],
	       ['label', {
		    'for' => '',
            'innerHTML' => $option->{'text'},
	       }],
	     ],
      }],
     ],
    });
    if ($selected->{$option->{'value'}}) {
      push @matched, $option;
    }
  }

  my @values = keys %{$selected};
  my $free_text_val = %{$selected} && !@matched ? $values[0] : '';
  my $text;
  my $class = 'multiSelectLabel form-control medium';
  if ((!@matched && $select_all eq NONE()) || (@matched == @{$options} && $select_all eq ALL())) {
    $text = $self->data_entry() ? '&nbsp;' : 'All';
  }
  elsif ($free_text_val) {
    $text = $free_text_val;
  }
  elsif (!@matched) {
    $text = 'None';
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
  if (@matched && !$self->data_entry()) {
    $class .= ' multiSelectLabelSelected';
  }

  $display->set_attribs({
    'class'     => $class,
    'innerHTML' => $text,
    'style'     => $self->style(),
  });
  return $wrapper;
}

# Method:  id
# Purpose: Set and get the html id of the multiselect dropdown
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

# Method:  on_blur
# Purpose: Set and get the parameter for a js on_blur
# Params:  0: js function (optional)
# Returns: on_blur function
sub on_blur {
  my $self = shift;
  my $on_blur = shift;

  if ($on_blur) {
    $self->{'on_blur'} = $on_blur;
  }
  return $self->{'on_blur'};
}

# Method:  on_focus
# Purpose: Set and get the parameter for a js on_focus
# Params:  0: js function (optional)
# Returns: on_focus function
sub on_focus {
  my $self = shift;
  my $on_focus = shift;

  if ($on_focus) {
    $self->{'on_focus'} = $on_focus;
  }
  return $self->{'on_focus'};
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
  if ( $self->free_text() ) {
    my $val = $self->free_text_val() ? $self->free_text_val() : $self->free_text();
    $self->{'lookup'}->{$val} = {'text'=>$val, 'value'=>$val};
    push @{$self->{'options'}}, {'text'=>$val, 'value'=>$val};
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
  my %matched = map {$_ => 1} grep {exists $self->{'lookup'}->{$_}} keys %{$self->{'selected'}};
  return \%matched;
}

# Method:  style
# Purpose: Set and get the html style of the multiselect dropdown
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
