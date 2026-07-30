use strict;

# Package: IBEX::HTML::TEMPLATE::Utils
#
# Purpose: Helper routines for IBEX::HTML::TEMPLATE
#
# Methods: array_to_columns
#          array_to_ibex48tmpl
#          ceil
#
# Tests: lib14_basicfunctions.t

package IBEX::HTML::TEMPLATE::Utils;

# Method:  array_to_columns
#
# Purpose: Turn a flat array into a nested array organized so there are only
#          a certain number of elements per nested array basically make a grid
#          with a certain number of columns the order of population if
#          top-down, then left-right. This routine does not perform sorting.
#
# Params:  0: reference to flat array
#          1: maximum number of columns
#
# Returns: array reference (array of arrays)
sub array_to_columns {
  my ( $r_array, $num_cols ) = @_;
  my @new_grid;
  $num_cols = $num_cols || 4;
  if ( ref( $r_array ) eq 'ARRAY' ) {
    my $num_rows = ceil( @{ $r_array } / $num_cols );
    while ( @{ $r_array } ) {
      for my $col ( 0 .. $num_cols - 1 ) {
        for my $row ( 0 .. $num_rows - 1 ) {
          $new_grid[$row]->[$col] = shift( @{ $r_array } );
        }
      }
    }
  }

  return \@new_grid;
}

# Method:  array_to_ibex48tmpl
#
# Purpose: Format an array into a number of columns for ibex48.tmpl
#
# Params:  0: reference to array
#          1: maximum number of columns
#
# Returns: Hash ref for use in ibex48.tmpl
sub array_to_ibex48tmpl {
  my ( $r_array, $num_cols ) = @_;

  return {
           SUBSECTION_CELLS => [
                          map { { SUBSECTION_ROW => $_ } }
                            @{ array_to_columns( $r_array, $num_cols ) }
           ]
         };
}

# Method:  ceil
#
# Purpose: A replacement for the POSIX::ceil function, so we do not have to
#          use POSIX as much.
#
# Params:  0: Input number
#
# Returns: The smallest integer value greater than or equal to the given
#          numerical argument.
sub ceil {
  my $num     = shift;
  my $num_int = int( $num );

  return
      ( $num_int == $num ) ? $num
    : ( $num < 0 )         ? $num_int
    :                        ( $num_int + 1 );
}

return 1;