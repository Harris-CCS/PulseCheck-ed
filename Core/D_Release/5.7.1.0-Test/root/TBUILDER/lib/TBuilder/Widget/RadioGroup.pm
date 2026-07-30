use strict;

# Package: TBuilder::Widget::RadioGroup
#
# Purpose: Object to create a radio group widget
#
# Methods: _on_click
#          get_height
#          render

package TBuilder::Widget::RadioGroup;
use IBEX::RenderObject::Element;
use POSIX qw(ceil floor);
use base qw(TBuilder::Widget);

use constant {
    CHARS_PER_TITLE_LINE => 35,
    CHARS_PER_LINE       => 26,
};

# Method:  _on_click
# Purpose: js handler
# Params:  none
# Returns: js handler
sub _on_click {
    my $self = shift;
    return 'setWidget';
}

# Method:  get_height
# Purpose: Estimates the height of the widget
# Params:  none
# Returns: estimated height in pixels
sub get_height {
  my $self = shift;
  my $lines;
  my $title_lines = 0;

  my @title_lengths = $self->weighted_length();

  foreach my $markup ( @{ $self->markups } ) {
    my @lengths = $markup->weighted_length();

    # The layer triangle is appended to the last line of the markup;
    # the risk symbols are appended to the last line of the title
    if ( $markup->layer ) {
      $lengths[-1] += 2;
    }
    if ( $markup->risk_factor ) {
      $title_lengths[-1] += 2;
    }
    if ( $markup->risk_alert ) {
      $title_lengths[-1] += 2;
    }

    foreach my $length ( @lengths ) {
      $lines += ceil( $length / CHARS_PER_LINE ) || 1;
    }
  }
  foreach my $title_length ( @title_lengths ) {
    $title_lines += ceil ( $title_length / CHARS_PER_TITLE_LINE ) || 1; # A blank line, e.g. <BR><BR>, still takes up vertical space
  }

  $lines += $title_lines || 1; # TBuilder leaves a (vertical) space for the title line even if it's blank

  return ( $self->HEIGHT() * $lines );
}

# Method:  render
# Purpose: Draws widget
# Params:  none
# Returns: IBEX::RenderObject:Element of widget
sub render {
    my $self = shift;

    my @markups = @{$self->markups};
    return if !@markups;

    $self->_set_input;
    $self->_set_javascript;

    my $row = IBEX::RenderObject::Element->new('div', {
            'class'         => 'row',
            'onselectstart' => 'return false;',
        });
    my $title = $row->append_child('div', {
            'class'     => 'label',
            'innerHTML' => $self->label,
        });
    my $rf;
    for (my $i=0; $i<@markups; $i++) {
        if (!$rf) {
            if (my $risk_alert = $self->get_risk_content_data( $i )) {
                $title->append_child('span', $risk_alert, {
                        'class'   => 'picis_button size_tiny risk_factor_off',
                        'id'      => $self->name().'.rf',
                    });
                $rf = 1;
            }
        }
        my $wid = $row->append_child('div', $self->tag->get_attribs($i));
        $wid->append_child('div', {
                'class'    => 'Indicator'.$self->_short_type,
                'children' => [ ['div', {'class'=>'Check'}] ],
            });
        my $label = $wid->append_child('div', {
                'class'     => 'CheckboxLabel',
                'innerHTML' => $markups[$i]->label,
            });
        if ( $markups[$i]->layer ) {
            $self->_set_layer( $i );
            $label->append_child('span', {
                    'id'      => $self->name().'.'.$i.'.o',
                    'class'   => 'layer_opener',
                    'value'   => -1,
                    'onclick' => 'toggleLayer(\''.$self->name().'\','.$i.',event);',
                });
        }
    }
    if ( $self->get_risk_light_data( 0 ) ) {
        $title->append_child('span', {
                'class' => 'risk_light_red',
                'id'    => $self->name() . '.rl',
            });
    }
    $self->get_cbd( $row );

    return ( $row, $self->{ INPUTS } );
}
1;
