use strict;

# Package: IBEX::Table::Column::SuperSearch
#
# Purpose: Column formatting for SuperSearch field
#
# Methods: get_field_names
#          get_input_element
#          js_safe
#          js_safe_hash
#
# Tests:
#

package IBEX::Table::Column::SuperSearch;

use IBEX::HTML::TEMPLATE;
use IBEX::Escape;

use base 'IBEX::Table::Column::TextField';
require 'lib26.ibx';

use constant {
  INPUT_TAG     => 'div',
};

use constant PARAMS => {
  %{__PACKAGE__->SUPER::PARAMS()},
  'url'       => '',
  'maxlength' => '',
  'width'     => '200px',
};

use constant FIELDS => [
  'value',
  'meta',
  'key',
];

# Method:  get_field_names
# Purpose: get the field names associated with input
# Params:  none
# Returns: arrayref of field names
sub get_field_names {
  my $self = shift;

  my @fields;
  foreach my $key (@{$self->FIELDS()}) {
    my $field = $self->fields->{$key};
    if (ref $field eq ref []) {
      my @sub_fields;
      foreach my $sub_field (@{$field}) {
        push @sub_fields, $sub_field->name(); 
      }
      push @fields, \@sub_fields; 
    }
    elsif (ref $field eq ref {}) {
      my %sub_fields;
      foreach my $sub_field (keys %{$field}) {
        $sub_fields{$sub_field} = $field->{$sub_field}->name(); 
      }
      push @fields, \%sub_fields; 
    }
    else {
      push @fields, $field->name();
    }
  }
  return \@fields;
}

# Method:  get_input_element
# Purpose: Build a super search input for display
# Params:  0: IBEX::Table::Row object
# Returns: IBEX::RenderObject::Element
sub get_input_element {
  my $self = shift;
  my $row = shift;

  my $input = $self->SUPER::get_input_element($row);

  my $search_tmpl = IBEX::HTML::TEMPLATE::create('lib26_load_search.tmpl');
  $search_tmpl->param(
    IBEX::AJAX::load_auto_search_template(
      'search_box'       => $self->get_input_id($row) . '_search',
      'search_box_width' => $self->width(),
      'query_url'        => $self->url(),
      'maxlength'        => $self->maxlength(),      
      'skip_src'         => 1,
      'function'         => 'AjaxTableInput.prototype.setValue',
    )
  );
  $input->set_attribs({'innerHTML'=>$search_tmpl->output()});
  return $input;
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
    if (ref $item eq ref []) {
      push @values, $self->js_safe($item); 
    }
    elsif (ref $item eq ref {}) {
      push @values, $self->js_safe_hash($item);
    }
    else {
      push @values, "'".IBEX::Escape::js_html_escape($item)."'";
    }
  }
  return '['.join(',', @values).']';
}

# Method:  js_safe_hash
# Purpose: Get a js in html attribute safe string of the hashref
# Params:  0: arrayref with items to convert
# Returns: js in html attribute safe string
sub js_safe_hash {
  my $self = shift;
  my $item = shift;
  
  my @values;
  foreach my $value_name (keys %{$item}) {
    push @values, "'".IBEX::Escape::js_html_escape($value_name)."':'"
                     .IBEX::Escape::js_html_escape($item->{$value_name})."'";
  }
  return '{'.join(',', @values).'}';
}

1;
