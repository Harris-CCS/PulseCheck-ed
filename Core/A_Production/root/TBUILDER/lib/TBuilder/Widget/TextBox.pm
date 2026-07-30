use strict;

# Package: TBuilder::Widget::TextBox
#
# Purpose: Object to create a textbox
#
# Methods: _on_click
#          _on_blur
#          render

package TBuilder::Widget::TextBox;
use IBEX::RenderObject::Element;
use base qw(TBuilder::Widget);

use constant HEIGHT => 66;

# Method:  _on_click
# Purpose: js event handler
# Params:  none
# Returns: onclick handler
sub _on_click {
    my $self = shift;
    my $opener;
    if ( $self->markups->[0]->layer ) {
        $opener = 'openLayer(\'' . $self->markups->[0]->layer->name() . '\',this,event);';
    }
    return $opener;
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

    if ( $self->markups->[0]->layer ) {
        $self->_set_layer( 0 );
    }
    $self->_set_javascript;

    my $row = IBEX::RenderObject::Element->new( 'div', { class => 'row' } );
    my $wid = $row->append_child('div', {
            'class'     => 'label',
            'innerHTML' => $self->label,
        });
    $wid->append_child('span', {
            'class'   => 'layer_opener',
            'id'      => $self->name() . '.o',
            'value'   => -1,
            'onClick' => 'toggleLayer(\''.$self->name().'\',0,event);',
        }) if ( $self->has_layer );
    $wid->append_child('span', {'innerHTML'=>'&nbsp;'});
    $wid->append_child('span', {
            'class'   => 'picis_button size_tiny library_opener',
            'onClick' => 'openLibrary(\'' . $self->name() . '\')',
        });
    $wid->append_child('span', {'innerHTML'=>'&nbsp;'});
    $wid->append_child('span', {
            'class'   => 'picis_button size_tiny library_store',
            'onClick' => 'storeToLibrary(\'' . $self->name() . '\')',
        });
    if (my $risk_alert = $self->get_risk_content_data( 0 )) {
        $wid->append_child('span', $risk_alert, {
                'class'   => 'picis_button size_tiny risk_factor_off',
                'id'      => $self->name() . '.rf',
            });
    }
    $wid->append_child('span', {
            'class' => 'risk_light_red',
            'id'    => $self->name() . '.rl',
        }) if ( $self->get_risk_light_data( 0 ) );
    $row->append_child('textarea', $self->tag->get_attribs(), {
            'cols' => 10,
            'rows' => 3,
        });

    $self->get_cbd( $row );

    return ( $row, $self->{ INPUTS } );
}
1;
