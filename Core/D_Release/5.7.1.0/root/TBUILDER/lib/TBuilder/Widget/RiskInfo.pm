use strict;

# Package: TBuilder::Widget::RiskInfo
#
# Purpose: Risk Info widget
#
# Methods: render
#          _risk_icon_type

package TBuilder::Widget::RiskInfo;
use IBEX::RenderObject::Element;
use base qw(TBuilder::Widget);

# Method:  render
# Purpose: draw the widget
# Params:  none
# Returns RenderObject::Element
sub render {
    my $self = shift;
    my $row;

    if (my $risk_alert = $self->get_risk_content_data( 0 )) {
        $row = IBEX::RenderObject::Element->new('div', {
                'class'    => 'row',
                'children' => [
                    ['div', $self->tag->get_attribs(), $risk_alert, {
                        'children'  => [
                            ['div', {
                                'class' => 'picis_button '.$self->_risk_icon_type,
                                'id'    => $self->name() . '.rf',
                            }],
                            ['div', {
                                'class'     => 'risk_label',
                                'innerHTML' => $self->label,
                            }],
                        ]
                    }],
                ]
            });
    }

    return $row;
}

# Method:  _risk_icon_type
# Purpose: risk icon type
# Params:  none
# Returns: risk icon css class
sub _risk_icon_type {
    return 'risk_info_on';
}

1;
