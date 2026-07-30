use strict;

# Package: TBuiler::Widget::Title
#
# Purpose: Build a Title widget
#
# Methods: render
#
package TBuilder::Widget::Title;
use IBEX::RenderObject::Element;
use base qw(TBuilder::Widget);

use constant HEIGHT => 18;

# Method:  render
# Purpose: Create a RenderObject::Element and hidden inputs
# Params:  none
# Returns: RenderObject::Element and hidden inputs
sub render {
    my $self = shift;
    if (@{$self->markups}) {
        $self->_set_input;
        $self->_set_javascript;
    }

    my $row = new IBEX::RenderObject::Element('div', {'class' => 'row',
            'children' => [
            ['span', $self->tag->get_attribs(), {'innerHTML' => $self->label}]
            ]
        });
    return ($row, $self->inputs);
}
1;
