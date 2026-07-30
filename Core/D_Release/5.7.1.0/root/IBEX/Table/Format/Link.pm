use strict;

# Package: IBEX::Table::Format::Link
#
# Purpose: Formatting for links
#
# Methods: format_text
package IBEX::Table::Format::Link;

use IBEX::RenderObject::Element;
use base 'IBEX::Table::Format';

use constant PARAMS => {
  %{__PACKAGE__->SUPER::PARAMS()},
  'href'    => 'IBEX::Table::Format',
  'onclick' => 'IBEX::Table::Format',
};


# Method:  format_text
# Purpose: Returns the proper data object
# Params:  0: IBEX::Table::Row
#          1: flag to return html escaped value
# Returns: formatted text
sub format_text {
  my $self = shift;
  my $row = shift;

  
  my $href = $self->href();
  my $link = IBEX::RenderObject::Element->new('a', {
      'href'      => $href ? $href->format_text($row) : '#',
      'innerHTML' => $self->SUPER::format_text($row),
    });

  if (my $onclick = $self->onclick()) {
    $link->set_attribs({'onclick'=>$onclick->format_text($row)});
  }
  
  return $link->get_html();
}

1;
