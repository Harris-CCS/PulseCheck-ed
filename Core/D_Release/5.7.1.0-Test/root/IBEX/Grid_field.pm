use strict;

#base package for manipulating a grid string by index
#for example: a permission grid, WWWWXXRR... this class provides methods for reading and writing that grid
#since we do several types of grid in that way... it is expected that classes will inherit from this base class

package IBEX::Grid_field;

use constant DEFAULT_VALUE => 'X';

#0: $class
#1: current grid string
#2: maximum length of grid string
sub new {
  my ( $class, $current_grid, $max_length ) = @_;
  return undef unless $current_grid and $max_length;
  my $self = bless {}, $class;
  my %grid;
  my$i = 0;
  foreach (split //, $current_grid) {
    $grid{$i} = $_;
    $i++;
  }
  $self->{'grid'}       = \%grid;
  $self->{'max_length'} = $max_length;
  return $self;
}

#set a position in the string grid. expand the grid as necessary
#0: $self
#1: index number of position in grid
#2: value to set grid position to
#return: true if grid setting successful
sub set_index {
  my $self = shift;
  my $idx  = shift;
  return 0 if $idx =~ /\D/ or length $idx == 0;    # idx needs to be a whole number
  
  die "Attempt to extend length of grid past $self->{'max_length'}: $!"
    if $idx >= $self->{ 'max_length' };

  my $value = substr shift, 0, 1; # only allow one character values to be set
  return 0 unless length $value;
  $self->{'grid'}->{$idx} = $value;
  return 1;
}

#get a position in the grid
#0: $self
#1: index number of grid position
sub get_index {
  my $self = shift;
  my $idx  = shift;
  return !length( $idx )
    || $idx =~ /\D/ ? '' : $self->{'grid'}->{$idx};
}

#return a string representing the grid
sub get_string {
  my $self = shift;
  return join '', map { $self->{'grid'}->{$_} } sort { $a <=> $b } keys %{$self->{'grid'}};
}

#return a string representing the grid
sub get_max_length {
  my $self = shift;
  return $self->{'max_length'};
}

1;