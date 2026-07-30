use strict;

# Package: IBEX::Table::Column
#
# Purpose: AJAX table Column
#
# Methods: fields
#          get_default_field
#          get_defaults
#          get_display_element
#          get_display_id
#          get_display_text
#          get_field
#          get_field_display
#          get_field_element
#          get_field_id
#          get_field_name
#          get_field_names
#          get_filter_display
#          get_hover_text
#          get_input_element
#          get_input_id
#          get_input_wrapper_id
#          get_title_display
#          is_editable
#          js_safe
#          _create_filter
#
# Tests:

package IBEX::Table::Column;

use base 'IBEX::Table::Common';

use IBEX::Escape;
use IBEX::MultiSelect;
use IBEX::RenderObject::Element;
use IBEX::Table::Constants qw(:all);

use constant {
  ALIGN       => 'left',
  BLANK_ENTRY => '_____',
  DEFAULT_FIELD => 'value',
  DEFAULT_SORT  => SORT_ASC(),

  USE_FORMATTED_TEXT => 1,

  INPUT_TAG   => 'input',
  INPUT_TYPE  => '',
  DISPLAY_TAG => 'div',
  DISPLAY_ATTRIB => 'innerHTML',
};

use constant PARAMS => {
  %{__PACKAGE__->SUPER::PARAMS()},
  'display'    => 'IBEX::Table::Format',
  'editable'   => 'IBEX::Table::Format',
  'fields'     => {},
  'filters'    => [],
  'filter_on'  => 'IBEX::Table::Format',
  'header'     => '',
  'hover'      => 'IBEX::Table::Format',
  'edit_label' => 'IBEX::Table::Format',
  'required'   => 0,
  'sortable'   => 0,
  'width'      => '',
};

use constant FIELDS => [
  DEFAULT_FIELD(),
];

use constant SORT_IMAGE => {
  SORT_ASC()  => 'rmi/images/asc.gif',
  SORT_DESC() => 'rmi/images/desc.gif',
  SORTABLE()  => 'rmi/images/updown.gif',
};

# Method:  fields
# Purpose: set and get IBEX::Table::Field objects
# Params:  0: IBEX::Table::Field object or hashref of IBEX::Table::Field objects
#                (hashref is used by some child classes only)
# Returns: hashref of IBEX::Table::Field objects
sub fields {
  my $self = shift;
  my $fields = ref $_[0] eq ref {}               ? shift :
               ref $_[0] eq 'IBEX::Table::Field' ? {DEFAULT_FIELD()=>$_[0]} : undef;

  return $self->SUPER::fields($fields);
}

sub filter_on {
  my $self = shift;
  my $filter_on = shift;

  return $self->SUPER::filter_on($filter_on) || $self->SUPER::filter_on($self->get_default_field());
}

# Method:  get_default_field
# Purpose: get the default field
# Params:  none
# Returns: IBEX::Table::Field
sub get_default_field {
  my $self = shift;
  return $self->get_field(DEFAULT_FIELD());
}

# Method:  get_defaults
# Purpose: get the default values of the fields
# Params:  0: IBEX::Table::Row object
# Returns: arrayref of default values
sub get_defaults {
  my $self = shift;
  my $row = shift;

  my @values;
  foreach my $key (@{$self->FIELDS()}) {
    push @values, $row->get_value($self->get_field($key));
  }
  return \@values;
}

# Method:  get_display_element
# Purpose: get the display element
# Params:  0: IBEX::Table::Row object
# Returns: IBEX::RenderObject::Element
sub get_display_element {
  my $self = shift;
  my $row = shift;

  my $display_element = IBEX::RenderObject::Element->new($self->DISPLAY_TAG(), {
      'id' => $self->get_display_id($row),
    });
  my $display_text = $self->get_display_text($row,1);
  if ($display_text =~ /\S/) {
    $display_element->set_attribs({$self->DISPLAY_ATTRIB()=>$display_text});
  }
  my $hover_text = $self->get_hover_text($row);
  if ($hover_text =~ /\S/) {
    $display_element->set_attribs({'title'=>$hover_text});
  }
  return $display_element;
}

# Method:  get_display_id
# Purpose: get the display element id
# Params:  0: IBEX::Table::Row object
# Returns: HTML id
sub get_display_id {
  my $self = shift;
  my $row = shift;

  return $self->get_field_id($row).'_display';
}

# Method:  get_display_text
# Purpose: get the display text
# Params:  0: IBEX::Table::Row object
#          1: flag to make the text html safe
# Returns: formatted text
sub get_display_text {
  my $self = shift;
  my $row = shift;
  my $html_safe = shift;

  my $display_text;
  if (my $format = $self->display()) {
    $display_text = $format->format_text($row,$html_safe);
  }
  if ($html_safe && $self->is_editable($row) && $display_text !~ /\S/) {
    $display_text = BLANK_ENTRY();
  }
  return $display_text;
}

# Method:  get_field
# Purpose: get the field object based on field key
# Params:  0: field key
# Returns: IBEX::Table::Field object
sub get_field {
  my $self = shift;
  my $field_key = shift;
  return $self->fields()->{$field_key};
}

# Method:  get_field_display
# Purpose: get the display element for the entire field
# Params:  0: IBEX::Table::Row object
# Returns: IBEX::RenderObject::Element object
sub get_field_display {
  my $self = shift;
  my $row = shift;

  my $editable = $self->is_editable($row);
  my $field_element = $self->get_field_element($row);
  if (!$row->show_inputs()) {
    my $display_element = $field_element->append_child( $self->get_display_element($row) );
    if ($editable) {
      $display_element->set_attribs({'class'=>'link'});
    }
  }

  if ($row->show_inputs() || $editable) {
    my $wrapper = $self->get_input_wrapper($row);
    if (!$row->show_inputs()) {
      $wrapper->set_style({'display' => 'none'}); 
    }
    if (my $edit_label = $self->edit_label()) {
      $wrapper->append_child('span', {
        'text' => $edit_label->format_text($row),
        'for'  => $self->get_input_id($row), ## identify what it is labeling
        'style' => 'margin-right:5px',
      });
    }
    $wrapper->append_child($self->get_input_element($row));
    $field_element->append_child($wrapper);
  }

  return $field_element;
}

# Method:  get_field_element
# Purpose: get the outer display element for the field
# Params:  0: IBEX::Table::Row object
# Returns: IBEX::RenderObject::Element object
sub get_field_element {
  my $self = shift;
  my $row = shift;

  my $row_id = $row->get_row_id();

  my $field_name = $self->get_field_name();

  my $element = IBEX::RenderObject::Element->new('div',{
    'id'        => $self->get_field_id($row),
    'rowId'     => $row_id,
    'style'     => 'text-align:'.$self->ALIGN(),
    'editable'  => $self->is_editable($row),
    'fieldName' => $field_name,
    'fieldType' => $self->type(),
  });
  return $element;
}

# Method:  get_field_id
# Purpose: get the field element id
# Params:  0: IBEX::Table::Row object
# Returns: HTML id
sub get_field_id {
  my $self = shift;
  my $row = shift;

  return $row->get_row_id().'_'.$self->get_field_name();
}

# Method:  get_field_name
# Purpose: get the field name associated with input
# Params:  0: field key (optional, defaults to DEFAULT_FIELD)
# Returns: field name
sub get_field_name {
  my $self = shift;
  my $key = shift || DEFAULT_FIELD();

  return $self->get_field($key)->name();
}

# Method:  get_field_names
# Purpose: get the field names associated with input
# Params:  none
# Returns: arrayref of field names
# Notes:   Should be overwritten in child class if fields has more than one item
sub get_field_names {
  my $self = shift;

  my @fields;
  foreach my $key (@{$self->FIELDS()}) {
    push @fields, $self->get_field_name($key);
  }
  return \@fields;
}

# Method:  get_filter_display
# Purpose: Build the column filter for display
# Params:  0: IBEX::Table object
# Returns: IBEX::RenderObject::Element
sub get_filter_display {
  my $self = shift;
  my $table = shift;

  my $filter_th = IBEX::RenderObject::Element->new('th', {'class' => 'filter_none'});
  if (@{$self->filters()}) {
    $filter_th->set_attribs({
        'class'        => 'filter hand',
        'filterable'   => 1,
        'children'     => [$self->_create_filter($table)],
      });
  }

  return $filter_th;
}

# Method:  get_hover_text
# Purpose: get the hover text
# Params:  0: IBEX::Table::Row object
# Returns: text based on hover template
sub get_hover_text {
  my $self = shift;
  my $row = shift;

  my $hover_text;
  if (my $format = $self->hover()) {
    $hover_text = $format->format_text($row,1);
  }
  return $hover_text;
}

# Method:  get_input_element
# Purpose: Build the input element for display
# Params:  0: IBEX::Table::Row object
# Returns: IBEX::RenderObject::Element
sub get_input_element {
  my $self = shift;
  my $row = shift;

  my $tag = $self->INPUT_TAG();
  my $input = IBEX::RenderObject::Element->new($tag, {
    'class'      => $self->required() ? 'required_border' : 'required_border_hidden',
    'id'         => $self->get_input_id($row),
    'fieldNames' => $self->js_safe($self->get_field_names()),
    'fieldType'  => $self->type(),
    'required'   => $self->required(),
  });

  if (lc $tag eq INPUT_TAG()) {
    $input->set_attribs({'type'=>$self->INPUT_TYPE() || $self->type()});
  }

  if (!$row->show_inputs()) {
    $input->set_attribs({'defaults'=>$self->js_safe($self->get_defaults($row))});
  }  
  
  if (my $width = $self->width()) {
    $input->set_style('width'=>$width);
  }
  
  return $input;
}

# Method:  get_input_id
# Purpose: get the html id for the input
# Params:  0: IBEX::Table::Row object
# Returns: element id
sub get_input_id {
  my $self = shift;
  my $row = shift;

  return $self->get_field_id($row).'_input';
}

# Method:  get_input_wrapper
# Purpose: get the html for the input's wrapper
# Params:  0: IBEX::Table::Row object
# Returns: IBEX::RenderObject::Element of the wrapper
sub get_input_wrapper {
  my $self = shift;
  my $row  = shift;
  
  my $div = IBEX::RenderObject::Element->new('div', {
    'id' => $self->get_input_wrapper_id($row),
  });
  
  return $div;
}

# Method:  get_input_wrapper_id
# Purpose: get the html id for the input's wrapper
# Params:  0: IBEX::Table::Row object
# Returns: element id
sub get_input_wrapper_id {
  my $self = shift;
  my $row = shift;

  return $self->get_field_id($row).'_input_wrapper';
}

# Method:  get_title_display
# Purpose: Build the column header for display
# Params:  0: IBEX::Table object
# Returns: IBEX::RenderObject::Element
sub get_title_display {
  my $self = shift;
  my $table = shift;

  my $field_name = $self->get_field_name();
  my $header = IBEX::RenderObject::Element->new('th');
  my $title = $header->append_child('div', {
    'innerHTML' => $self->header(),
    'fieldName' => $field_name,
  });

  if ($self->sortable()) {
    my $sort_rank = $table->sort_rank($field_name);
    my $sort_order = $table->sort_order($field_name);
    my $display_sort = !$sort_rank ? $sort_order : SORTABLE();
    $title->set_attribs({
      'class'     => 'hand nowrap',
      'sortable'  => 1,
      'sortRank'  => $sort_rank,
      'sortOrder' => $sort_order,
      'nextSort'  => -1*$display_sort || $self->DEFAULT_SORT(),
      'children'  => [
        ['img' => {
          'src' => SORT_IMAGE()->{$display_sort},
        }],
      ],
    });
  }

  return $header;
}

# Method:  is_editable
# Purpose: Checks to see if the column in a row is editable
# Params:  0 - an IBEX::Table::Row
# Returns: boolean indicating whether or not the row's column can be edited
sub is_editable {
  my $self = shift;
  my $row = shift;

  my $editable = $self->editable();

  return ($row->is_editable() && $editable) ? $editable->format_text($row) : 0;
}

# Method:  js_safe
# Purpose: Get a js in html attribute safe string of the arrayref
# Params:  0: arrayref with items to convert
# Returns: js in html attribute safe string
sub js_safe {
  my $self = shift;
  my $items = shift;

  my @values;
  foreach my $item (@{$items}) {
    push @values, "'".IBEX::Escape::js_html_escape($item)."'";
  }
  return '['.join(',',@values).']';
}

# Method:  _create_filter
# Purpose: create an ibex_select filter for a column
# Params:  0: IBEX::Table object
# Returns: An IBEX::RenderObject::Element span with the filter
sub _create_filter {
  my $self = shift;
  my $table = shift;

  my $filters = $self->filters();
  return unless @{$filters};

  my $field_name = $self->get_field_name();
  my $filter_name = $field_name . '_filter';
  my $filtered_values = $table->filtered_values($field_name);
  my @selected = map {$_->{'value'}} @{$filtered_values};

  my $multi_select = IBEX::MultiSelect->new({
      'id'         => $filter_name,
      'select_all' => IBEX::MultiSelect::NONE(),
      'options'    => $filters,
      'selected'   => \@selected,
    });
  return $multi_select->get_display();
}

1;
