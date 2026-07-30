use strict;

# Package: IBEX::Table::Column::DropDown
#
# Purpose: Create a dropdown input
#
# Methods: get_input_element
#          get_options
#
# Tests:
#

package IBEX::Table::Column::DropDown;

use IBEX::RenderObject::Element;
use base qw(IBEX::Table::Column);

use constant INPUT_TAG => 'div';

use constant PARAMS => {
  %{__PACKAGE__->SUPER::PARAMS()},
  'options' => [],
};

use constant FIELDS => [
  'value',
  'text',
];

# Method:  get_input_element
# Purpose: Build dropdown input for display
# Params:  0: IBEX::Table::Row object
# Returns: IBEX::RenderObject::Element
sub get_input_element {
  my $self = shift;
  my $row = shift;

  my $input = $self->SUPER::get_input_element($row);
  $input->append_child('select', {
      'id'        => $self->get_input_id($row).'_select',
      'children'  => $self->get_options(),
    });

  return $input;
}

# Method:  get_options
# Purpose: Build options for select dropdown
# Params:  none
# Returns: arrayref of IBEX::RenderObject::Element objects
sub get_options {
  my $self = shift;

  my @options;
  foreach my $option (@{$self->options()}) {
    my $opt = IBEX::RenderObject::Element->new('option', {
        'value'     => $option->{'value'},
        'innerHTML' => $option->{'text'},
      });
    if ($option->{'selected'}) {
      $opt->set_attribs({'selected'=>1});
    }
    push @options, $opt;
  }
  return \@options;
}

1;
