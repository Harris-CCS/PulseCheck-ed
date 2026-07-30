use strict;

# Package: IBEX::Report::Row
#
# Purpose: Object which encapsulates a row of data.
#          Held in the IBEX::Report container
#
# Methods: new
#          add_calculation_cell
#          add_cell
#          add_display_row
#          count
#          get_cell
#          get_cell_by_name
#          get_cells
#          get_class
#          get_display_rows
#          is_hidden
#          reset_calculated
#          series_calc
#          set_class
#          set_weight
#          _make_cell
#          _set_cells
#
# Tests:  IBEX_Report_Row.t

package IBEX::Report::Row;

use base 'IBEX::Report';
use IBEX::Report::Cell;

# Method:  new
#
# Purpose: Create a new IBEX::Report::Row object
#
# Params:  0: Hash reference with any or all of the following set:
#          cell_types:   Reference to a list holding column types
#          cell_values:  Reference to a list holding row cell values
#          final_rows:   Reference to a list holding filtered and sorted rows
#          header:       Reference to the header row
#          hidden_cells: Reference to a list holding hidden column info
#          is_hidden:    Boolean flag for whether or not this row is hidden
#          is_footer:    Boolean flag for whether or not this row is a footer
#
# Returns: A new IBEX::Report::Row object
sub new {
  my ($class, $init) = @_;

  my $self = bless {}, $class;
  foreach (qw(cell_types hidden_cells is_footer header final_rows is_hidden join_string)) {
    $self->{$_} = $init->{$_};
  }

  $self->{ 'values' }       = [];
  $self->{ 'display_rows' } = [];
  $self->{ 'weight' }       = 1;

  $self->add_cell($_) foreach @{$init->{'cell_values'}};

  return $self;
}

# Method:  add_calculation_cell
#
# Purpose: Add a calculation cell to the row
#
# Params:  0: Calculation type (Use a constant from IBEX::Report)
#          1: Column type (Use a constant from IBEX::Report)
#
# Returns: Boolean flag indicating whether or not the cell was added
sub add_calculation_cell {
  my ( $self, $calc_type, $col_type ) = @_;

  my $good = 1;
  if (IBEX::Report::valid_calc($calc_type) && IBEX::Report::valid_type($col_type)) {
    if ($col_type eq IBEX::Report::CHAR() && $calc_type ne IBEX::Report::COUNT()) {
      $good = 0;
    }
    if ($good) {
      push @{$self->{'calc'}}, {'calc_type' => $calc_type,
                                'col_type'  => $col_type,
                               };
    }
  }
  else {
    $good = 0;
  }

  return $good;
}

# Method:  add_cell
#
# Purpose: Add a cell to the row
#
# Params:  0: Cell value
#
# Returns: The new IBEX::Report::Cell object that was added to the row
sub add_cell {
  my ( $self, $val ) = @_;

  my $obj = $self->_make_cell( $val );
  push( @{ $self->{ 'values' } }, $obj );

  return $obj;
}

# Method:  add_display_row
#
# Purpose: Add a display-only row to and immediately following this Row
#          object.  In HTML, this row will span across all report columns.
#          A display row is not affected by filters or sorts.
#
# Params:  0: Display row value
#
# Returns: None
sub add_display_row {
  my ( $self, $rowdata ) = @_;

  push( @{ $self->{ 'display_rows' } }, $rowdata );

  return;
}

# Method:  count
#
# Purpose: Retrieve the number of cells in the row
#
# Params:  None
#
# Returns: The number of cells in the row
sub count {
  my $self = shift;

  return scalar( $self->get_cells() );
}

# Method:  get_cell
#
# Purpose: Retrieve the IBEX::Report::Cell object in this row at the specified
#          column number.
#
# Params:  0: The column number of the cell
#
# Returns: An IBEX::Report::Cell object.  If the cell does not exist, a new
#          cell is created and returned
sub get_cell {
  my ( $self, $column_number ) = @_;

  unless (defined $self->{'calculated_values'}) {
    $self->get_cells();
  }

  my $cell = $self->{'calculated_values'}->[$column_number];
  unless ( ref( $cell ) ) {
    $cell = $self->_make_cell( '' );
    $cell->{ 'col' } = $column_number;
  }

  return $cell;
}

# Method:  get_cell_by_name
#
# Purpose: Retrieve one or more cells in this row with a specified name
#
# Params:  0: The name of the cell(s) to retrieve
#
# Returns: If requesting an array, will return all cells in the row that have
#          the specified name.  If requesting a scalar, will return the first
#          matching cell that is found in the row
sub get_cell_by_name {
  my ( $self, $name ) = @_;

  if ( wantarray() ) {
    my @cells = grep { $_->get_name() eq $name } $self->get_cells();
    return @cells;
  }
  else {
    foreach ( $self->get_cells() ) {
      return $_ if ( $_->get_name() eq $name );
    }
  }
  return undef;
}

# Method:  get_cells
#
# Purpose: Retrieve the cells in a row
#
# Params:  0: Optional boolean indicating whether hidden cells should be
#             included in the list. Defaults to not providing hidden cells
#
# Returns: A list of cells
sub get_cells {
  my $self = shift;
  my $include_hidden = shift;

  unless ( $self->{ 'calculated_values' } ) {
    ## Get the values of the row.
    ## If we have a hidden row, all of the values are hidden, but we'll want to do calculations with them.
    ## Otherwise, get the displayed values.
    my @values = $self->is_hidden() ? @{$self->{'values'}} : grep { !$_->is_hidden() } @{$self->{'values'}};

    my @calcs;
    foreach my $acalc (@{$self->{'calc'}}) {
      my @tmp_vals;
      foreach my $aval (@values) {
        if ($aval->get_type() eq $acalc->{'col_type'}) {
          push @tmp_vals, $aval->get_eval_value();
        }
      }

      if (@tmp_vals) {
        push @calcs, series_calc($acalc->{'calc_type'}, @tmp_vals);
      }
    }

    my @calculated_values;
    if (@calcs) {
      my $calc_count = 0;
      push @calculated_values, map { $self->_make_cell($_, $calc_count++) } @calcs;
    }

    ## To keep the values in the correct position, use the values for the columns,
    ## then append the values for the calculation columns.
    $self->{'calculated_values'} = [@{$self->{'values'}}, @calculated_values];
  }

  if ($include_hidden) {
    return @{$self->{'calculated_values'}};
  } else {
    return grep { !$_->is_hidden() } @{$self->{'calculated_values'}};
  }
}

# Method:  get_class
#
# Purpose: Retrieve the class attribute value for this row
#
# Params:  None
#
# Returns: The row's class
sub get_class {
  my $self = shift;

  return $self->{ 'class' };
}

# Method:  get_display_rows
#
# Purpose: Retrieve the display rows attached to this object
#
# Params:  None
#
# Returns: A list of display rows
sub get_display_rows {
  my $self = shift;

  return @{ $self->{ 'display_rows' } };
}

# Method:  is_hidden
#
# Purpose: Retrieve the hidden flag for the row
#
# Params:  None
#
# Returns: Boolean indicating whether the row is hidden
sub is_hidden {
  my $self = shift;

  return $self->{'is_hidden'};
}

# Method:  reset_calculated
#
# Purpose: Resets the calculated values attribute for this row
#
# Params:  None
#
# Returns: None
sub reset_calculated {
  my $self = shift;

  $self->{ 'calculated_values' } = undef;

  return;
}

# Method:  series_calc
#
# Purpose: Run the specified calculation on a list of values
#
# Params:  0:  Calculation type (Use a constant from IBEX::Report)
#          1+: Values to perform calculation on
#
# Returns: The result of the calculation
sub series_calc {
  my( $calc_type, @vals ) = @_;

  my $count = scalar(@vals);
  my $out   = 0;
  if ($count) {
    if ( $calc_type eq IBEX::Report::COUNT() ) {
      $out = scalar grep { defined } @vals;
    }
    else {
      my %vals;
      my $avg_count;
      foreach (@vals) {
        my $eval = $_;
        if ( $calc_type eq IBEX::Report::SUM() || $calc_type eq IBEX::Report::AVERAGE() ) {
          if ( length($eval) > 0 ) {
            $out += $eval;
            $avg_count++;
          }
        }
        elsif ( $calc_type eq IBEX::Report::MEDIAN() || $calc_type eq IBEX::Report::MAX() ||
                $calc_type eq IBEX::Report::MIN() || $calc_type eq IBEX::Report::MODE() ) {
          $vals{$eval}++;
        }
      }

      if ( $calc_type eq IBEX::Report::AVERAGE() ) {
        if ($avg_count) {
          $out = sprintf( IBEX::Report::FLOAT_FORMAT(), ( $out / $avg_count ) );
        }
        else {
          $out = 0;
        }
      }
      elsif ( $calc_type eq IBEX::Report::MAX() ) {
        $out = ( sort { $b <=> $a } keys(%vals) )[0];
      }
      elsif ( $calc_type eq IBEX::Report::MIN() ) {
        $out = ( sort { $a <=> $b } keys(%vals) )[0];
      }
      elsif ( $calc_type eq IBEX::Report::MEDIAN() ) {
        my @list = sort { $a <=> $b } @vals;
        my $half = @list / 2;
        if ( @list % 2 ) {
          require IBEX::HTML::TEMPLATE::Utils;
          $half = IBEX::HTML::TEMPLATE::Utils::ceil( $half - 1 );
          $out  = $list[$half];
        }
        else {
          $out = ( $list[ $half - 1 ] + $list[$half] ) / 2;
        }
      }
      elsif ( $calc_type eq IBEX::Report::MODE() ) {
        my @modes;
        my $max_occur = 0;
        foreach ( sort { $vals{$b} <=> $vals{$a} } keys(%vals) ) {
          last if ( @modes && $vals{$_} != $max_occur );

          if ( length($_) > 0 ) {
            push( @modes, $_ );
            $max_occur = $vals{$_};
          }
        }
        $out = join( ';', @modes );
      }
    }
  }

  return $out;
}

# Method:  set_class
#
# Purpose: Set the HTML class attribute for the entire row.  This will override
#          the default class used in the IBEX::Report::render_html() routines
#
# Params:  0: Class name
#
# Returns: None
sub set_class {
  my ( $self, $class ) = @_;

  $self->{ 'class' } = $class;

  return;
}

# Method:  set_weight
#
# Purpose: Sets the weight of the row, which is needed for proper
#          calculation of averages.  Changing the weight of the
#          row will change the weight of each of the cells in the
#          row.
#
# Params:  0: The new weight of the row, a positive integer
#
# Returns: None
sub set_weight {
  my ( $self, $weight ) = @_;

  ##Make sure we get a valid weight, which means a positive integer
  return if $weight < 1 || $weight != int( $weight );

  $self->{ 'weight' } = $weight;
  return;
}

# Method:  _make_cell
#
# Purpose: Make a new IBEX::Report::Cell object
#
# Params:  0: The value of the cell
#          1: The number of the calculation column being added dynamically as
#             a cell.  Used here to accurately set the
#             IBEX::Report::Cell->{'col'} value for the $cell->get_column()
#             call.  (See bug in SR# 1-15376956)
#
# Returns: The new IBEX::Report::Cell object
sub _make_cell {
  my ( $self, $val, $calc_count ) = @_;

  $self->reset_calculated();

  my $this_val = scalar( @{ $self->{ 'values' } } ) + $calc_count;
  my $this_name =
      $self->{ 'header' }
    ? $self->{ 'header' }->get_cell( $this_val )->get_name()
    : '';
  my $obj = IBEX::Report::Cell->new(
                                     $val,
                                     $this_val,
                                     $self->{ 'cell_types' },
                                     $self->{ 'hidden_cells' },
                                     $self->{ 'is_footer' },
                                     $self->{ 'final_rows' },
                                     $this_name,
                                     \$self->{ 'weight' },
																		 $self->{'join_string'},
                                   );

  return $obj;
}

# Method:  _set_cells
#
# Purpose: Set/reset the values in the cells within the row without destroying
#          and recreating the array
#
# Params:  0+: New cell values
#
# Returns: None
sub _set_cells {
  my ( $self, $cell_values ) = @_;

  my $current_count = @{ $self->{ 'values' } };
  for ( my $ix = 0; $ix < @{ $cell_values }; $ix++ ) {
    if ( $ix < $current_count ) {
      my $c = $self->get_cell( $ix );
      $c->set_value( $cell_values->[$ix] );
    }
    else {
      $self->add_cell( $cell_values->[$ix] );
    }
  }

  $self->reset_calculated();

  return;
}

return 1;
