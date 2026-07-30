use strict;

# Package: TBuilder::Widget::CheckAll
#
# Purpose: Object to create a check all of the above box
#
# Methods: render
#          _on_click
#          _on_mouse_out
#          _on_mouse_over

package TBuilder::Widget::CheckAll;
use IBEX::RenderObject::Element;
use base qw(TBuilder::Widget);

# Method:  render
# Purpose: Draw the object
# Params:  none
# Returns: IBEX::RenderObject::Element of the object
sub render {
    my $self = shift;
    return if !@{$self->_parent->checkboxes};

    my $row = IBEX::RenderObject::Element->new( 'div', { class => 'row' } );
    my $wid = $row->append_child( 'span', $self->tag->get_attribs(), {'checkboxes',join(',',@{$self->_parent->checkboxes})} );
    $wid->append_child('span', {'class'=>'picis_button size_tiny select_all'});
    $wid->append_child('span', {'innerHTML'=>'&nbsp;All of the Above'});

    return $row;
}

# Method:  _on_click
# Purpose: Tied to the javascript onClick action via Tag.pm
# Params:  none
# Returns: javascript string
sub _on_click {
    my $self = shift;
    return "setWidget";
}

# Method:  _on_mouse_out
# Purpose: Tied to the javascript onMouseOut action via Tag.pm
# Params:  none
# Returns: javascript string
sub _on_mouse_out {
    my $self = shift;
    return "setWidget";
}

# Method:  _on_mouse_over
# Purpose: Tied to the javascript onMouseOver action via Tag.pm
# Params:  none
# Returns: javascript string
sub _on_mouse_over {
    my $self = shift;
    return "setWidget";
}

1;
