use strict;

# Package: TBuilder::Widget::DropDown
#
# Purpose: Create a TBuilder DropDown Widget
#
# Methods: render
#          _on_click

package TBuilder::Widget::DropDown;

use IBEX::RenderObject::Element;
use base qw(TBuilder::Widget);

use constant {
    HEIGHT  => 36,
    RLINDEX => 1,
};

# Method:  render
# Purpose: Draw the widget
# Params:  none
# Returns: IBEX::RenderObject::Element for display and hidden imputs
sub render {
    my $self = shift;

    my @markups = @{$self->markups};
    return if @markups < 2;

    $self->_set_input;
    $self->_set_javascript;

    my @options;
    my $risk_alert;
    for ( my $i=0; $i<@markups; $i++) {
        my $option = {
            'label' => $markups[$i]->label || '&nbsp;',
            'index' => $i,
        };
        if ( $markups[$i]->layer ) {
            $self->_set_layer( $i );
            $option->{'layer'} = $markups[$i]->get_id(1).'.o';
        }

        push @options, $option;

        if (!$risk_alert) {
            $risk_alert = $self->get_risk_content_data( $i );
        }
    }

    my $row = IBEX::RenderObject::Element->new( 'div', { 'class' => 'row' } );

    # Create the title row
    my $title = $row->append_child( 'div', {
            'class'     => 'label',
            'innerHTML' => $self->label,
        });
    $title->append_child( 'span', $risk_alert, {
            'class'   => 'picis_button size_tiny risk_factor_off',
            'id'      => $self->name() . '.rf',
        }) if ( $risk_alert );
    $title->append_child( 'span', {
            'class'   => 'risk_light_red',
            'id'      => $self->name() . '.rl',
        }) if ( $self->get_risk_light_data( 1 ) );

    # Create the display portion of the dropdown
    $row->append_child('div', $self->tag->get_attribs(), {
            'children' => [
                ['span', {'class'=>'dropdown_label'}],
                ['button', {
                    'class'    => 'dropdown_button',
                    'type'     => 'button',
                    'children' => [
                        ['img', {'class'=>'dropdown_img','src'=>'tbuilder/htdocs/images/down_arrow.gif'}],
                    ]
                }],
            ]
        });

    # Create the list portion of the dropdown
    my $list = $row->append_child('div', {
            'class' => 'Layer',
            'id'    => $self->name().'.list',
        });
    foreach my $option ( @options ) {
        $list->append_child('div', $option);
    }

    $self->get_cbd( $row );

    return ( $row, $self->{ INPUTS } );
}
 
# Method:  _on_click
# Purpose: onClick for the widget
# Params:  none
# Returns: javascript string
sub _on_click {
    return 'setWidget';
}

1;
