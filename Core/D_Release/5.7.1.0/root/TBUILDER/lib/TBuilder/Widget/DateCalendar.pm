use strict;

# Package: TBuilder::Widget::DateCalendar
#
# Purpose: Object to create a date only calendar widget
#
# Methods: _on_blur
#          render

package TBuilder::Widget::DateCalendar;

use IBEX::RenderObject::Element;
use base qw(TBuilder::Widget);

use constant {
  HEIGHT => 36,

  FORMAT => '%m/%d/%Y',
  TIME   => 'false',
};

sub down_convert {
  my $self = shift;
  my $fields = shift;
  my $version = shift;

  if ($version le '0501') {
    $fields->{'clazz'} = 'TBuilder::Widget::DateTimeCalendar';
  }
  return;
}

# Method:  _on_blur
# Purpose: js event handler
# Params:  none
# Returns: onblur handler
sub _on_blur {
  my $self = shift;
  return 'setWidget';
}

# Method:  render
# Purpose: Draw the object
# Params:  none
# Returns: IBEX::RenderObject::Element of object
sub render {
  my $self = shift;

  $self->_set_input;

  $self->_set_javascript;
  if ( $self->markups->[0]->layer ) {
    $self->_set_layer(0);
  }

  my $row = IBEX::RenderObject::Element->new( 'div', { 'class' => 'row' } );
  my $wid = $row->append_child(
    'div', {
      'class'     => 'label',
      'innerHTML' => $self->label,
    }
  );
  $wid->append_child(
    'span', {
      'class'   => 'layer_opener',
      'id'      => $self->name() . '.o',
      'value'   => -1,
      'onclick' => 'toggleLayer(\'' . $self->name() . '\',0,event);',
    }
  ) if ( $self->has_layer );
  $row->append_child( 'input', $self->tag->get_attribs() );
  $row->append_child(
    'span', {
      'class'   => 'picis_button size_small calendar_button',
      'id'      => $self->name() . '_date_button',
      'style'   => 'margin:0px;padding:0px;',
      'onclick' => 'setupCalendar(\'' . $self->name() . '\',\'' . $self->FORMAT() . '\',' . $self->TIME() . ');',
    }
  );
  $self->get_cbd($row);

  return ( $row, $self->{INPUTS} );
}
1;
