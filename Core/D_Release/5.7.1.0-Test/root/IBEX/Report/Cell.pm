use strict;

# Package: IBEX::Report::Cell
#
# Purpose: Smallest unit object representing a single cell of data.
#          Held in the IBEX::Report::Row container
#
# Methods: new
#          age_convert
#          get_calculation
#          get_column
#          get_description
#          get_display_value
#          get_eval_value
#          get_html_class
#          get_html_href
#          get_html_prefix
#          get_name
#          get_sub_total
#          get_suffix
#          get_type
#          get_value
#          is_hidden
#          set_calculation
#          set_description
#          set_field
#          set_html_class
#          set_html_href
#          set_html_prefix
#          set_sub_total
#          set_suffix
#          set_value
#          strip_html
#          _get_checkbox_display
#          _get_eval_value
#
# Tests: report_cell.t
package IBEX::Report::Cell;

use parent 'IBEX::Report';
use IBEX::localeconv;
use IBEX::Report::Row;
use IBEX::Time;

require 'lib20.ibx';

# Method:  new
#
# Purpose: Create a new IBEX::Report::Row object
#
# Params:  0: Cell value
#          1: Cell column position within the IBEX::Report::Row object
#          2: Reference to a list holding column types from IBEX::Report
#          3: Reference to a list holding hidden columns from IBEX::Report
#          4: Boolean flag for whether or not this cell is in a footer
#          5: Reference to filtered and sorted rows from IBEX::Report
#          6: Cell name
#          7: A reference to the weight of the cell, needed for averages
#
# Returns: A new IBEX::Report::Cell object
sub new {
  my (
       $class,       $val,       $column_position,
       $rtypes,      $rhide,     $is_footer,
       $rfinal_rows, $cell_name, $weight,
			 $join_string,
     ) = @_;

  my $self;
  $self->{ 'value' }      = $val;
  $self->{ 'col' }        = $column_position;
  $self->{ 'type' }       = \$rtypes->[$column_position];
  $self->{ 'hide' }       = \$rhide->[$column_position];
  $self->{ 'is_footer' }  = $is_footer;
  $self->{ 'final_rows' } = $rfinal_rows;
  $self->{ 'name' }       = $cell_name;
	$self->{'join_string'}  = $join_string;

  # Make sure weight is set to a scalar reference, defaulted to 1
  $self->{ 'weight' } = ref $weight eq ref \$$ ? $weight : \1;

  bless $self, $class;
}

# Method:  age_convert
#
# Purpose: Convert age in format \d+(Y|M|W|D) to a number of days
#
# Params:  0: Age
#
# Returns: Age in days
sub age_convert {
  my $val = shift;

  my ( $nums, $units );

  if ( $val =~ /(\d+)(Y|M|D|W)?/ ) {
    ( $nums, $units ) = ( $1, $2 );
  }

  return IBEX::Age::daysold( $nums, $units );
}

# Method:  get_calculation
#
# Purpose: Retrieve the calculation constant of a cell
#
# Params:  None
#
# Returns: The calculation constant or undef
sub get_calculation {
  my $self = shift;

  return undef unless $self->{ 'is_footer' };

  my $type = $self->get_type();
  my $calc = $self->{ 'calc' };
  if ( $calc && $calc ne IBEX::Report::COUNT() ) {
    if (    $type eq IBEX::Report::NUMERIC()
         || $type eq IBEX::Report::CURRENCY()
         || $type eq IBEX::Report::HHMM() )
    {
      return $calc;
    }
    else {
      return undef;
    }
  }
  else {
    return $calc;
  }
}

# Method:  get_column
#
# Purpose: Retrieve the column position for this cell
#
# Params:  None
#
# Returns: The column position
sub get_column {
  my $self = shift;

  return $self->{ 'col' };
}

# Method:  get_description
#
# Purpose: Retrieve the description of a cell
#
# Params:  None
#
# Returns: The cell's description
sub get_description {
  my $self = shift;

  return $self->{ 'description' };
}

# Method:  get_display_value
#
# Purpose: Retrieve the value of the cell, suitable for displaying to an
#          end user
#
# Params:  0: Boolean flag to suppress the suffix
#          1: Boolean flag for whether or not an extract is being performed
#
# Returns: The cell's display value
sub get_display_value {
  my ( $self, $suppress_suffix, $extract ) = @_;

  my $type = $self->get_type();
  my $val  = $self->get_value( $extract );

  if ($type eq IBEX::Report::AND_OR_SELECT() && ref $val eq ref []) {

    $val = join($self->{'join_string'}, @{$val});
  }
  elsif ($type eq IBEX::Report::DATE() && IBEX::Report::is_date( $self, $val )){
    return IBEX::Time::date2str( $val, undef, (length($val) == 14) );
  }
  elsif ($val =~ /\S+/ && $type eq IBEX::Report::CURRENCY() && IBEX::Report::is_numeric($self, $val)) {
    return IBEX::localeconv::currency_from_value( $val );
  }
  elsif ($type eq IBEX::Report::NUMERIC() && index( $val, '.') > -1 && IBEX::Report::is_numeric($self, $val)) {
    return sprintf( IBEX::Report::FLOAT_FORMAT(), $val );
  }
  elsif ($type eq IBEX::Report::CHECKBOX()) {
    $val = $self->_get_checkbox_display($val, $suppress_suffix);
  }

  my $suffix = $suppress_suffix ? '' : $self->get_suffix();

  return $val . $suffix;
}

# Method:  get_eval_value
#
# Purpose: Retrieve the value of the cell, converted in a special way
#          according to the data type of the cell
#
# Params:  None
#
# Returns: The cell's eval value
sub get_eval_value {
  my $self = shift;

  $self->_get_eval_value( $self->{ 'value' }, @_ );
}

# Method:  get_html_class
#
# Purpose: Retrieve the HTML class attribute value set for this cell
#
# Params:  None
#
# Returns: The cell's HTML class attribute value
sub get_html_class {
  my $self = shift;

  return $self->{ 'class' };
}

# Method:  get_html_href
#
# Purpose: Retrieve the href attribute value set for this cell
#
# Params:  None
#
# Returns: The cell's href attribute value
sub get_html_href {
  my $self = shift;

  return $self->{ 'href' };
}

# Method:  get_html_prefix
#
# Purpose: Retrieve the prefix attribute value set for this cell
#
# Params:  None
#
# Returns: The cell's prefix attribute value
sub get_html_prefix {
  my $self = shift;

  return $self->{ 'prefix' };
}

# Method:  get_name
#
# Purpose: Retrieve the cell's name
#
# Params:  None
#
# Returns: The cell's name
sub get_name {
  my $self = shift;

  return $self->{ 'name' };
}

# Method:  get_sub_total
#
# Purpose: Retrieve the sub_total attribute value for the cell.  This is used
#          in footer calculations to ignore the cell if necessary
#
# Params:  None
#
# Returns: The cell's sub_total attribute value
sub get_sub_total {
  my $self = shift;

  return $self->{ 'sub_total' };
}

# Method:  get_suffix
#
# Purpose: Retrieve the suffix attribute value for the cell
#
# Params:  None
#
# Returns: The cell's suffix attribute value
sub get_suffix {
  my $self = shift;

  return $self->{ 'suffix' };
}

# Method:  get_type
#
# Purpose: Retrieve the data type constant value of this cell.
#
# Params:  None
#
# Returns: The cell's type attribute value
#
# Note:  If the type hasn't been explicitly set, it is actually a reference to the column's type, so the
#        cell's data type is linked to the column it is in.
sub get_type {
  my $self = shift;

  my $type = $self->{'type'};
  return ref $type ? ${ $self->{ 'type' } } : $type;
}

# Method:  get_value
#
# Purpose: Retrieve the value (internal representation) of the cell, or the
#          calculation value if it has been set and this is a footer cell
#
# Params:  0: Boolean flag for whether or not an extract is being performed
#
# Returns: The value of the cell
sub get_value {
  my ( $self, $extract ) = @_;

  my $val =
    ( $extract == 1 )
    ? strip_html( $self->{ 'value' } )
    : $self->{ 'value' };

  my $calculation = $self->get_calculation();
  if ( $calculation ) {
    my @final;
    my @rows = grep { ref $_ } @{ $self->{ 'final_rows' } };

		# For calculations, we want to make sure we use the correct totals and
		# don't end up doing averages of averages (a number which doesn't make
		# any sense.)  Averages will push the cell's value onto an array a number
		# of times equal to the cell's weight (e.g. if the weight of the cell is
		# 4, the cell's value will be pushed on 4 times), while sums will push the
		# cell's value onto the array once.
    if ( $calculation eq IBEX::Report::AVERAGE() ) {
      foreach my $row ( @rows ) {
        my $cell  = $row->get_cell( $self->get_column() );
        my $value = $cell->get_eval_value();

        # We don't want to add zeroes into the average
        next if $value == 0;

        for ( 1 .. $cell->get_weight() ) {
          push @final, $value;
        }
      }
    } else {
      @final = map { $_->get_cell( $self->get_column() )->get_eval_value() } @rows;
    }

    return IBEX::Report::Row::series_calc( $calculation, @final );
  } else {
  	return $val;
  }
}

# Method:  get_weight
#
# Purpose: Get the weight assigned to the cell, which is needed
#          for proper calculation of averages
#
# Params:  None
#
# Returns: The weight of the cell, which is linked to the row it is in
sub get_weight {
  my $self = shift;

  my $weight = ${ $self->{ 'weight' } };

  # Make sure we have a valid (positive integer) weight
  return int( $weight ) == $weight && $weight > 0 ? $weight : 1;
}

# Method:  is_hidden
#
# Purpose: Retrieve the flag indicating whether or not a cell is hidden.
#          The 'hide' attribute is actually a reference to the column's
#          hidden value, so the cell's attribute is linked to the column it is
#          in.
#
# Params:  None
#
# Returns: Flag indicating whether or not the cell is hidden
sub is_hidden {
  my $self = shift;

  return ${ $self->{ 'hide' } };
}

# Method:  set_type
#
# Purpose: Set the calculation constant for the cell.  Used in footer
#          calculations
#
# Params:  0: Calculation constant (Use a constant from IBEX::Report)
#
# Returns: None
sub set_calculation {
  my ( $self, $calculation ) = @_;

  if ( IBEX::Report::valid_calc( $calculation ) ) {
    $self->set_field( 'calc', $calculation );
  }

  return;
}

# Method:  set_description
#
# Purpose: Set the description of the cell.  In HTML this will be rendered
#          as a title attribute
#
# Params:  0: The cell description
#
# Returns: None
sub set_description {
  my ( $self, $description ) = @_;

  $description =~ tr/"//d;
  $self->set_field( 'description', $description );

  return;
}

# Method:  set_field
#
# Purpose: Set a named attribute's value for this cell
#
# Params:  0: Attribute name
#          1: Attribute value
#
# Returns: None
sub set_field {
  my ( $self, $name, $value ) = @_;

  $self->{ $name } = $value;

  return;
}

# Method:  set_html_class
#
# Purpose: Set the class name value for this cell.  In HTML this will be
#          rendered as a class attribute
#
# Params:  0: The class name
#
# Returns: None
sub set_html_class {
  my ( $self, $class ) = @_;

  $self->set_field( 'class', $class );

  return;
}

# Method:  set_html_href
#
# Purpose: Set the href value for this cell.  In HTML this will be rendered
#          as an <a> tag
#
# Params:  0: The URL to use for the href attribute value
#
# Returns: None
sub set_html_href {
  my ( $self, $url ) = @_;

  $self->set_field( 'href', $url );

  return;
}

# Method:  set_html_prefix
#
# Purpose: Set the HTML prefix for this cell.  Prepended to standard HTML
#          rendered for the cell
#
# Params:  0: HTML prefix
#
# Returns: None
sub set_html_prefix {
  my ( $self, $prefix ) = @_;

  $self->set_field( 'prefix', $prefix );

  return;
}

# Method:  set_sub_total
#
# Purpose: Set the sub_total attribute value for a cell.  Used for footer
#          calculations to ignore the cell if necessary
#
# Params:  0: Flag for whether or not this is a sub total cell.  To make a
#             cell a sub total cell, pass IBEX::Report::SUB_TOTAL.  To reset
#             a cell/clear it as a sub total cell, pass anything else
#
# Returns: None
sub set_sub_total {
  my ( $self, $sub_total ) = @_;

  $self->set_field( 'sub_total', $sub_total );

  return;
}

# Method:  set_suffix
#
# Purpose: Set the suffix attribute value for a cell.  Appended to standard
#          HTML rendered for the cell
#
# Params:  0: HTML suffix
#
# Returns: None
sub set_suffix {
  my ( $self, $suffix ) = @_;

  $self->set_field( 'suffix', $suffix );

  return;
}

# Method:  set_type
#
# Purpose: Retrieve the data type constant value of this cell.  The 'type'
#          attribute is actually a reference to the column's type, so the
#          cell's data type is linked to the column it is in.
#
# Params:  None
#
# Returns: The cell's type attribute value
sub set_type {
  my $self = shift;
  my $type = shift;

  $self->set_field('type', $type);

  return;
}

# Method:  set_value
#
# Purpose: Set the value of the cell
#
# Params:  0: The value for the cell
#
# Returns: Undef if parameter 0 is a reference, otherwise 1
sub set_value {
  my ( $self, $val ) = @_;

  if (ref $val && ref $val ne ref []) {
    return undef;
  }

  $self->{ 'value' } = $val;

  return 1;
}

# Method:  strip_html
#
# Purpose: Retrieves the value of the name attribute in any HTML tag
#
# Params:  0: The value to parse
#
# Returns: The name attribute value if found in the HTML, or the original
#          string that was passed in
sub strip_html {
  my $val = shift;

  if (ref $val eq ref {}) {
    $val = $val->{'value'};
  }

  # Capture everything up to the value declaration for the name attribute,
  # and the single/double quote that encloses the value, if it's present.
  #
  # TODO: Is there some way to run different subregexes based on the presence
  #       or absense of a backreference?  If so, great.  This is broken into
  #       two steps because I didn't know of a different way to do it.
  my ($start, $quote) = ($val =~ /(<.+NAME\s*=\s*)(['"])?/i);

  # We have a name attribute!
  if ($start) {
    my $match;

    # The name attribute has its value enclosed in quotes
    if ($quote) {

      # Find everything between the quotes and return it
      if ($val =~ /\Q$start$quote\E([^$quote]*)\s*(?:$quote)/) {
        return $1;
      }

    # The name attribute does not have its value enclosed in quotes, find
    # everything from the start of the value declaration to a space or the
    # end of the tag.
    } elsif ($val =~ /\Q$start\E(\S*)(?:\s|>)/) {
      return $1;
    }
  }

  # If we got here, return the original value that was passed in
  return $val;
}

# Method: _get_checkbox_display
#
# Purpose: Get the correct value (display or actual value) for a checkbox
#
# Params: 0 - the value data of the checkbox
#         1 - a boolean indicating the value needed is for an extract
#
# Returns: the actual "value" of the checkbox
sub _get_checkbox_display {
  my $self = shift;
  my $val = shift;
  my $for_extract = shift;

  my ($value, $is_checked, $label);
  if (ref $val eq ref {}) {
    $value = $val->{'value'};
    $is_checked = $val->{'checked'} ? 'checked' : '';
    $label = $val->{'label'};
  }
  else {
    $value = $val;
    $is_checked = $val =~ /\S/ ? 'checked' : '';
  }

  if ($for_extract) {
    return $label =~ /\S/ ? $label :
           $is_checked    ? IBEX::Report::CHECKED() :
                            IBEX::Report::UNCHECKED();
  }
  else {
    my $cbx_name = IBEX::Report::make_checkbox_name($self->get_name());
    return qq[<input type="checkbox" name="$cbx_name" value="$value" $is_checked>$label];
  }
}

# Method:  _get_eval_value
#
# Purpose: Converts the given value according to the data type of this cell
#          into a value suitable for comparison
#
# Params:  0: Value
#          1: Boolean flag indicating whether or not trailing zeroes should
#             be stripped off
#
# Returns: The eval value for this cell
sub _get_eval_value {
  my ( $self, $val, $no_trailing_zeroes ) = @_;

  my $type = $self->get_type();

  if ( $type eq IBEX::Report::AGE() ) {
    return ( age_convert( $val ) );
  }
  elsif ( $val =~ /\S/ && $type eq IBEX::Report::HHMM() ) {
    my ( $h, $m ) = split /\:/, $val;
    return ( int( $m + ( $h * 60 ) ) );
  }
  elsif ( $val && $type eq IBEX::Report::DATE() ) {
    my $left = 14 - length( $val );
    if ( $left > 0 && !$no_trailing_zeroes ) {
      $val .= '0' x $left;
    }
    else {
      $val = substr( $val, 0, 14 );
    }
  }
  elsif ( $self->{ 'sub_total' } eq IBEX::Report::SUB_TOTAL() ) {
    return IBEX::Report::SUB_TOTAL();
  }
  elsif ($type eq IBEX::Report::CHECKBOX()) {
    return $val;
  }
  elsif ($type eq IBEX::Report::AND_OR_SELECT()) {
    return ref $val ? $val : [];
  }

  return strip_html( $val );
}

return 1;