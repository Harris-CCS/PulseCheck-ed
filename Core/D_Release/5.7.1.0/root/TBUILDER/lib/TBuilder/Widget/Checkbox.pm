use strict;

# Package: TBuilder::Widget::CheckBox
#
# Purpose: Object to create a checkbox
#
# Methods: get_height
#          _on_click
#          _on_context_menu
#          _on_mouse_over
#          render
#          get_wording

package TBuilder::Widget::Checkbox;
use IBEX::RenderObject::Element;
use POSIX qw(ceil floor);
use base qw(TBuilder::Widget);

use constant {
    RLINDEX => 1,
    CHARS_PER_LINE => 30,
};

# Method:  get_height
# Purpose: Estimate the html height
# Params:  none
# Returns: estimated height in pixels
sub get_height {
  my $self   = shift;
  my @lengths = $self->weighted_length();

  foreach my $markup ( @{ $self->markups } ) {
    if ( $markup->layer ) {
      $lengths[-1] += 2;
    }
    if ( $markup->risk_factor ) {
      $lengths[-1] += 2;
    }
    if ( $markup->risk_alert ) {
      $lengths[-1] += 2;
    }
  }

  my $lines = 0;
  foreach my $length ( @lengths ) {
    $lines += ceil( $length / CHARS_PER_LINE ) || 1; # A blank line, e.g. <BR><BR>, still takes up vertical space
  }

  return ( $self->HEIGHT() * $lines );
}

# Method:  _on_click
# Purpose: js event handler
# Params:  none
# Returns: onclick handler
sub _on_click {
  my $self = shift;
  return 'setWidget';
}

# Method:  _on_context_menu
# Purpose: js event handler
# Params:  none
# Returns: oncontextmenu handler
sub _on_context_menu {
  my $self = shift;
  return 'setWidget';
}

# Method:  _on_mouse_over
# Purpose: js event handler
# Params:  none
# Returns: onmouseover handler
sub _on_mouse_over {
  my $self = shift;
  return 'onHoverText(this,\'' . $self->get_wording . '\');';
}

# Method:  render
# Purpose: Draw the object
# Params:  none
# Returns: IBEX::RenderObject::Element of object
sub render {
    my $self = shift;

    $self->_set_input;
    $self->_parent->checkboxes($self->name);

    my $risk_alert;

    my @markups = @{$self->markups};
    if ( @markups ) {
        $self->_set_javascript;
        for (my $i=0; $i<@markups; $i++) {
            if ( $markups[$i]->layer ) {
                $self->_set_layer( $i );
            }
            if ( !$risk_alert ) {
                $risk_alert = $self->get_risk_content_data( $i );
            }
        }
    }

    my $row = new IBEX::RenderObject::Element( 'div', { class => 'row' } );
    my $wid = $row->append_child( 'div', $self->tag->get_attribs() );
    $wid->append_child('div', {
            'class'    => 'Indicator'.$self->_short_type,
            'children' => [ ['div', {'class'=>'Check'}] ],
        });
    my $label = $wid->append_child('div', {
            'class'     => 'CheckboxLabel',
            'innerHTML' => $self->label,
        });
    if ( $self->has_layer ) {
        $label->append_child('span', {
                'id'      => $self->name() . '.o',
                'class'   => 'layer_opener',
                'value'   => -1,
                'onclick' => 'toggleLayer(\''.$self->name().'\',$(\''.$self->name().'\').value, event);',
            });
    }
    if ( $risk_alert ) {
        $label->append_child('span', $risk_alert, {
                'class'   => 'picis_button size_tiny risk_factor_off',
                'id'      => $self->name() . '.rf',
            });
    }
    if ( $self->get_risk_light_data( 1 ) ) {
        $label->append_child('span', {
                'class' => 'risk_light_red',
                'id'    => $self->name() . '.rl',
            });
    }
    $self->get_cbd( $row );

    return ( $row, $self->{ INPUTS } );
}

# Method:  get_wording
# Purpose: Get the markup wording
# Params:  none
# Returns: markup wording
sub get_wording {
  my $self    = shift;
  my $wording = $self->markups->[1]->wording;
  $wording =~ s/\'/\\\'/g;
  return $wording;
}

1;
