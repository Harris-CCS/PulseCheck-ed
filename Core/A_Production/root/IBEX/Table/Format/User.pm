use strict;

# Package: IBEX::Table::Format::User
#
# Purpose: Special formatting for IBEX::Table
#           This object will lookup the user's name or initials
#
# Methods: format_text
#

package IBEX::Table::Format::User;

use IBEX::Drs;
use IBEX::Escape;
use base 'IBEX::Table::Format';

use constant PARAMS => {
  %{__PACKAGE__->SUPER::PARAMS()},
  'initials' => 0,
};

our $CACHE = {};

# Method:  format_text
# Purpose: Looks up the user's name or initials
# Params:  0: IBEX::Table::Row object
#          1: flag to return html escaped value
# Returns: formatted text
sub format_text {
  my $self = shift;
  my $row = shift;
  my $html_safe = shift;

  my $user = $self->SUPER::format_text($row);
  if (!exists $CACHE->{$user}) {
    $CACHE->{$user} = IBEX::Drs->new($user);
  }
  my $value = $CACHE->{$user}->get_name($self->initials());
  if ($html_safe) {
    $value = IBEX::Escape::html_escape($value);
  }
  return $value;
}

1;
