use strict;

# Package: IBEX::Table::Column::Notes
#
# Purpose: Column formatting for notes field
#
# Methods: get_display_text
#
# Tests:
#

package IBEX::Table::Column::Notes;

use base qw(IBEX::Table::Column::TextArea);

use constant {
  DISPLAY_TAG    => 'img',
  DISPLAY_ATTRIB => 'src',
  USE_FORMATTED_TEXT => 0,
};

# Method:  get_display_text
# Purpose: get the display image for empty or filled notes
# Params:  0: IBEX::Table::Row object
# Returns: image
sub get_display_text {
  my $self = shift;
  my $row = shift;

  if ($self->SUPER::get_display_text($row) =~ /\S/) {
    return 'rmi/images/note.gif';
  }
  return 'rmi/images/note_blank.gif';
}

1;
