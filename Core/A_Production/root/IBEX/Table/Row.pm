use strict;

# Package: IBEX::Table::Row
#
# Purpose: AJAX table row
#
# Methods: add_columns
#          get_buttons
#          get_display
#          get_id
#          get_row_id
#          get_sort_text
#          get_value
#          init
#          is_editable
#          make_button
#          set_columns
#
# Tests: IBEX_Table_Row.t

package IBEX::Table::Row;

use IBEX::RenderObject::Element;
use IBEX::Table::Column;
use IBEX::Table::Constants qw(:all);
use base 'IBEX::Table::Common';

use constant {
  # Buttons
  SAVE       => 'save',
  CANCEL     => 'cancel',
  REMOVE     => 'remove',
  INACTIVATE => 'inactivate',

  # css class names
  SHOW_BUTTON => 'image_button',
  HIDE_BUTTON => 'image_button_hidden',
  SKIP_BUTTON => 'image_button_spacer',
};

use constant PARAMS => {
  'buttons'        => [],
  'class'          => 'IBEX::Table::Format',
  'columns'        => ['IBEX::Table::Column'],
  'editable'       => 'IBEX::Table::Format',
  'group_id'       => '',
  'id_field'       => 'IBEX::Table::Field',
  'show_inputs'    => '',
  'table_editable' => 0,
  'table_id'       => '',
  'indicator'      => 'IBEX::Table::Format',
  'set_focus'      => 'IBEX::Table::Column',
};

use constant BUTTONS => [
  SAVE(),
  CANCEL(),
  REMOVE(),
];

use constant BUTTON_DATA => {
  SAVE()   => {
    'text'  => 'Save',
    'image' => '/tbuilder/htdocs/images/save.gif',
    'name'  => 'save',
  },
  CANCEL() => {
    'text'  => 'Undo',
    'image' => '/rmi/images/undo.png',
    'name'  => 'cancel',
  },
  REMOVE() => {
    'text'  => 'Delete',
    'image' => '/rmi/images/trash.gif',
    'name'  => 'remove',
  },
  INACTIVATE() => {
    'text'  => 'Inactivate',
    'image' => '/rmi/images/inactivate.gif',
    'name'  => 'remove',
  },
};

use constant BUTTON_CLASS => {
  'add' => {
    SAVE()   => SHOW_BUTTON(),
    CANCEL() => SKIP_BUTTON(),
    REMOVE() => SHOW_BUTTON(),
    INACTIVATE() => HIDE_BUTTON(),
  },
  'edit' => {
    SAVE()   => HIDE_BUTTON(),
    CANCEL() => HIDE_BUTTON(),
    REMOVE() => SHOW_BUTTON(),
    INACTIVATE() => SHOW_BUTTON(),
  },
};

# Method:  add_columns
# Purpose: Add columns to the parameter
# Params:  0: array or arrayref of
#                  IBEX::Table::Column objects
#                    or
#                  hashrefs of parameters for IBEX::Table::Columns
# Returns: none
sub add_columns {
  my $self = shift;
  my @columns = ref $_[0] eq ref [] ? @{$_[0]} : @_;

  foreach my $column (@columns) {
    if (!UNIVERSAL::isa($column, 'IBEX::Table::Column')) {
      $column = IBEX::Table::Column->new($column);
    }
    push @{$self->{'columns'}}, $column;
  }

  return;
}

# Method:  get_buttons
# Purpose: Build the buttons for display
# Params:  none
# Returns: IBEX::RenderObject::Element
sub get_buttons {
  my $self = shift;

  my $buttons = IBEX::RenderObject::Element->new('div', {
    'id'    => $self->get_row_id().'_buttons',
    'style' => {
      'text-align' => 'right',
      'white-space' => 'nowrap',
    },
  });

  my $user_buttons = $self->buttons();
  my @buttons = @{$user_buttons} ? @{$user_buttons} : @{BUTTONS()};
  foreach my $button (@buttons) {
    $buttons->append_child($self->make_button($button));
  }
  return $buttons;
}

# Method:  get_display
# Purpose: Build the row for display
# Params:  0: row class
# Returns: IBEX::RenderObject::Element
sub get_display {
  my $self = shift;
  my $row_class = shift;
  
  if (my $class = $self->class()) {
    if (my $custom = $class->format_text($self)) {
      $row_class = $custom;
    }
  }

  my $editable = $self->is_editable();
  my $row = IBEX::RenderObject::Element->new('tr',{
    'class'      => $row_class,
    'editable'   => $editable,
    'id'         => $self->get_row_id(),
    'rowId'      => $self->get_id(),
    'tableId'    => $self->table_id(),
    'showInputs' => $self->show_inputs(),
  });
  if (my $indicator = $self->indicator()) {
    if (my $style = $indicator->format_text($self)) {
      $row->set_style($style);
    }
  }
  foreach my $column (@{$self->{'columns'}}) {
    $row->append_child('td',{
      'class'    => 'grid_bordered',
      'children' => [$column->get_field_display($self)],
    });
  }

  if ($self->table_editable()) {
    my $button_cell = $row->append_child('td', {
        'class' => 'grid_bordered'
      });
    $button_cell->append_child($self->get_buttons()) if $editable;
  }

  if (my $focus = $self->set_focus()) {
    $row->set_attribs({
      'setFocus' => $focus->get_field_name(),
    });
    my $script = 'setTimeout(function(){
      var rowElement = document.getElementById(\''.$self->get_row_id().'\');
      if (rowElement && !rowElement.rowObject) {
        new AjaxTableRow(rowElement);
      }
    },0)';
    $row->append_child('script', {
      'text' => $script
    });
  }
  else {
    $row->set_attribs({'onmouseover'=>'new AjaxTableRow(this);'});
  }
  
  return $row;
}

# Method:  get_id
# Purpose: get the unique ID for the row
# Params:  none
# Returns: id
sub get_id {
  my $self = shift;
  return $self->get_value($self->id_field());
}

# Method:  get_row_id
# Purpose: get the html row ID
# Params:  none
# Returns: row ID
sub get_row_id {
  my $self = shift;
  return $self->table_id().'_row_'.$self->get_id();
}

# Method:  get_sort_text
# Purpose: get the sortable text
# Params:  0: column name
# Returns: text based on hover template
sub get_sort_text {
  my $self = shift;
  my $column = shift;

  return $column->USE_FORMATTED_TEXT() ? lc $column->get_display_text($self) : $self->get_value($column->get_default_field());
}

# Method:  get_value
# Purpose: Get the field value of the row
# Params:  0: IBEX::Table::Field
#             1: boolean to return formatted text
# Returns: value
sub get_value {
  my $self = shift;
  my $field = shift;

  my $field_name = $field->name();
  my $value;
  if ($self->{'fields'}) {
    $value = $self->{'fields'}->{$field_name};
  }
  elsif (my $object = $self->{'object'}) {
    if (my $method = $self->{'method'}) {
      $value = $object->$method($field_name);
    }
    elsif (my $method = $field->method()) {
      $value = $object->$method();
    }
    else {
      $value = $object->$field_name();
    }
  }
  return $value;
}

# Method:  init
# Purpose: initialize parameters
# Params:  0: hashref of parameters
#                in addtion to keys in PARAMS,
#                keys: fields, method, add_id and values in PARAMS constant
#                        if fields is an object, method can be set for retrieving fields
#                        add_id is used to make the HTML element id unique for empty rows
# Returns: none
sub init {
  my $self = shift;
  my $params = shift;

  $self->SUPER::init($params);
  if (ref $params->{'fields'} eq ref {}) {
    $self->{'fields'} = $params->{'fields'};
  }
  elsif (ref $params->{'fields'}) {
    $self->{'object'} = $params->{'fields'};
    if ($params->{'method'}) {
      $self->{'method'} = $params->{'method'};
    }
  }
  elsif ($params->{'add_id'}) {
    $self->{'fields'}->{$self->id_field->name()} = $params->{'add_id'};
    $self->show_inputs(1);
  }

  return;
}

# Method:  is_editable
# Purpose: Check if row is editable
# Params:  none
# Returns: boolean
sub is_editable {
  my $self = shift;

  my $row_editable = $self->table_editable();
  if ($row_editable && (my $editable = $self->editable())) {
    $row_editable = $editable->format_text($self);
  }
  return $row_editable;
}

# Method:  make_button
# Purpose: Create button specified
# Params:  0: button name
# Returns: IBEX::RenderObject::Element
sub make_button {
  my $self = shift;
  my $button = shift;

  my $row_type = $self->show_inputs() ? 'add' : 'edit';
  my $display = BUTTON_CLASS()->{$row_type}->{$button};

  my $icon = IBEX::RenderObject::Element->new('span', {'class'=>$display});
  if ($display ne SKIP_BUTTON()) {
    $icon->set_attribs({
      'style'   => {
        'background-image' => 'url('.BUTTON_DATA()->{$button}->{'image'}.')',
      },
      'id'      => $button.'_'.$self->get_row_id().'_button',
      'name'    => BUTTON_DATA()->{$button}->{'name'},
      'title'   => BUTTON_DATA()->{$button}->{'text'},
      'display' => $display,
    });
  }
  return $icon;
}

# Method:  set_columns
# Purpose: Set columns to the parameter
# Params:  0: array or arrayref of
#                  IBEX::Table::Column objects
#                    or
#                  hashrefs of parameters for IBEX::Table::Columns
# Returns: none
sub set_columns {
  my $self = shift;
  my $columns = ref $_[0] eq ref [] ? shift : \@_;

  $self->{'columns'} = [];
  $self->add_columns($columns);
  return;
}

1;
