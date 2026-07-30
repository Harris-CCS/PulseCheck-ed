use strict;

# Package: TBuilder::Widget::SelectBox
#
# Purpose: Object to create a multi select box
#
# Methods: _on_click
#          render

package TBuilder::Widget::SelectBox;

use IBEX::RenderObject::Element;
use base qw(TBuilder::Widget);

use constant HEIGHT => 92;

# Method:  _on_click
# Purpose: js event handler
# Params:  none
# Returns: onclick handler
sub _on_click {
    my $self = shift;
    return 'setWidget';
}

# Method:  render
# Purpose: Draw the object
# Params:  none
# Returns: IBEX::RenderObject::Element of object
sub render {
    my $self = shift;

    my @markups = @{$self->markups};
    return if !@markups;

    $self->_set_javascript;

    my $row = new IBEX::RenderObject::Element('div', {
            'class'         => 'row',
            'onselectstart' => 'return false;',
        });
    my $title = $row->append_child('div', {
            'class'     => 'label',
            'innerHTML' => $self->label
        });
    my $wid = $row->append_child('div', {
            'class' => 'SelectScroll',
            'id'    => $self->name(),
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
        $self->_set_input($i);
        my $opt = $wid->append_child('div', $self->tag->get_attribs($i));
        $opt->append_child('span', {
                'class'     => 'w_label',
                'innerHTML' => $markups[$i]->label,
            });
        if ( $markups[$i]->layer ) {
            $self->_set_layer( $i );
            $opt->append_child('span', {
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
