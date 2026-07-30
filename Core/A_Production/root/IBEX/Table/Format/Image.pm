use strict;

# Package: IBEX::Table::Format::Image
#
# Purpose: Special formatting for IBEX::Table
#           This object is to place an image
#
# Methods: format_text

package IBEX::Table::Format::Image;

use IBEX::RenderObject::Element;
use base 'IBEX::Table::Format';

use constant PARAMS => {
  %{__PACKAGE__->SUPER::PARAMS()},
  'image' => '',
  'link'  => '',
  'title' => 'IBEX::Table::Format',
};

# Method:  format_text
# Purpose: Draws the html for img
# Params:  0: IBEX::Table::Row object
#          1: flag to return html escaped value
# Returns: html (not RenderObject)
sub format_text {
  my $self = shift;
  my $row = shift;
  my $html_safe = shift;

  my $image = IBEX::RenderObject::Element->new('img', {
      'class' => 'icon',
      'src'   => $self->image(),
      'title' => $self->title()->format_text($row,$html_safe),
    });
  if (my $link = $self->link()) {
    $image = IBEX::RenderObject::Element->new('a', {
        'href'     => $link,
        'children' => [$image],
        'onclick'  => 'if(event.stopPropagation){event.stopPropagation()}else{window.event.cancelBubble=true}',
      });
  }
  return $image->get_html();
}

1;
