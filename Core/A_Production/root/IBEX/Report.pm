use strict;

# Package: IBEX::Report
#
# Purpose: Object used for reporting, capable of rendering, sorting, filtering,
#          and calculating.
#
# Methods: new
#          add_calculation_column
#          add_filter
#          add_footer
#          add_hidden_row
#          add_row
#          add_sort
#          add_submit
#          column_count
#          column_name_to_number
#          column_number_to_name
#          extract
#          fetch_footer_rows
#          fetch_row
#          get_column_type
#          get_filter_strings
#          get_grid_file
#          get_grid_file_name
#          get_header
#          get_sort_strings
#          get_sql
#          has_filters
#          has_results_from_current_site
#          has_sorts
#          hide_columns
#          hide_filter
#          hide_sort
#          html_render
#          is_age
#          is_date
#          is_hhmm
#          is_numeric
#          read_from_file
#          remove_all_filters
#          remove_all_sorts
#          remove_filter
#          remove_sort
#          render_comma
#          render_comma_footers
#          render_comma_header
#          render_comma_rows
#          render_excel
#          render_excel_footers
#          render_excel_header
#          render_excel_rows
#          render_html
#          render_html_footers
#          render_html_header
#          render_html_rows
#          render_tab
#          render_tab_footers
#          render_tab_header
#          render_tab_rows
#          results_from_current_site
#          row_count
#          set_base_url
#          set_column_type
#          set_grid_file
#          set_header
#          set_ibex_column
#          set_sql
#          suppress_controls
#          unhide_all
#          unhide_columns
#          unique_values
#          valid_calc
#          valid_type
#          write_to_file
#          _add_row
#          _age_in_range
#          _apply_query_string
#          _base_link
#          _blank_uniq
#          _clean_for_excel
#          _clean_gridfile
#          _date_uniq
#          _default_to_zero
#          _eval_type
#          _eval_types
#          _extract_data_from_html
#          _fetch_rows
#          _filter_row
#          _filter_sort_rows
#          _get_url_param
#          _hide_unhide
#          _html_row
#          _internal_set_column_type
#          _reset_final_rows
#          _set_column_count
#          _set_column_type
#          _sort_rows
#          _strip_html
#          _swap_char
#          _swap_date
#          _swap_num
#          _temp_unhide_ibex
#          _translate_cell_html_tags
#          _txt
#          _value_escape
#          enter_and_display_dropdowns
#          extract_form
#          _add_dropdown_option
#
# Tests: IBEX_Report.t
package IBEX::Report;

use IBEX::OrgOptions;
use IBEX::Permission;
use IBEX::Report::Row;
use IBEX::Report::Cell;
use IBEX::Time;
use IBEX::Utils;
use IBEX::DB;
use IBEX::Escape;
use Storable;
use Spreadsheet::WriteExcelXML;
use Time::Local;

use constant {

  # Column type constants
  AGE           => 'A',
  AND_OR_SELECT => 'AOS',
  CHAR          => 'T',
  CHECKBOX      => 'CBX',
  CURRENCY      => 'CT',
  DATE          => 'D',
  DOB           => 'DOB',
  HHMM          => 'HHMM',
  NUMERIC       => 'N',

  # Calc constants
  AVERAGE   => 'A',
  COUNT     => 'C',
  MAX       => 'MX',
  MEDIAN    => 'M',
  MIN       => 'MN',
  MODE      => 'MD',
  SUB_TOTAL => 'SUB',
  SUM       => 'S',

  # Format used when displaying floating point numbers
  FLOAT_FORMAT => "%.3f",

  # Image constants
  FILTER       => '<IMG CLASS="icon" SRC="/rmi/images/filter.gif" ',
  FILTER_APPLY => '<INPUT TYPE="image" NAME="g19g" CLASS="icon" SRC="/rmi/images/do_filter.gif" ',
  SORT_ASC     => '<IMG HEIGHT=10 WIDTH=11 CLASS="icon" SRC="/rmi/images/down.gif" ',
  SORT_DESC    => '<IMG HEIGHT=10 WIDTH=11 CLASS="icon" SRC="/rmi/images/up.gif" ',

  # Checkbox constants
  CHECKED   => 'Yes',
  UNCHECKED => 'No',

  # Multi-select filter selection joining constants
  AND => 'a',
  OR  => 'o',

  # Extract type constants
  EXCEL  => 'E',
  COMMA  => 'C',
  TABBED => 'T',

  NO_VALUE => '****',
};

# Age unit to description mapping
use constant AGE_UNITS => {
  'D' => 'days',
  'W' => 'weeks',
  'M' => 'months',
  'Y' => 'years',
  ''  => 'years',
  ' ' => 'years',
};

# Cell classes based on column type
use constant CLASSES => {
  AGE()           => 'grid',
  AND_OR_SELECT() => 'grid',
  CHAR()          => 'grid',
  CHECKBOX()      => 'grid',
  CURRENCY()      => 'grid_num',
  DATE()          => 'grid',
  HHMM()          => 'grid_num',
  NUMERIC()       => 'grid_num',
};

# Columns types that can have their data graphed
use constant GRAPHABLE_COLUMNS => {
  AGE()      => 1,
  CURRENCY() => 1,
  HHMM()     => 1,
  NUMERIC()  => 1,
};

# Valid calculations
use constant VALID_CALCS => {
  AVERAGE() => 1,
  COUNT()   => 1,
  MAX()     => 1,
  MEDIAN()  => 1,
  MIN()     => 1,
  MODE()    => 1,
  SUM()     => 1,
};

# Valid column types
use constant VALID_TYPES => {
  AGE()           => 1,
  AND_OR_SELECT() => 1,
  CHAR()          => 1,
  CHECKBOX()      => 1,
  CURRENCY()      => 1,
  DATE()          => 1,
  HHMM()          => 1,
  NUMERIC()       => 1,
};

# Precedence for column types, and the routine that validates a given type
# Do not put these in alphabetical order. You will break things.
use constant PRECEDENCE => [
  [ DATE(),     \&is_date ],
  [ NUMERIC(),  \&is_numeric ],
  [ CURRENCY(), \&is_numeric ],
  [ AGE(),      \&is_age ],
  [ HHMM(),     \&is_hhmm ],
];

# Method:  new
#
# Purpose: Create a new IBEX::Report object
#
# Params:  0: Optional file name for the gridfile (where Report object is saved to disk)
#
# Returns: A new IBEX::Report object
sub new {
  my ($class, $filename, $options) = @_;

  my $self = bless {
    'col_map'      => {},
    'col_types'    => [],
    'file'         => '',
    'filter_types' => [],
    'filters'      => [],
    'footers'      => [],
    'header'       => [],
    'hide'         => [],
    'rows'         => [],
    'sorts'        => [],
    'join_string'  => $options->{'join_string'} || ', ',
    'ci_sort'      => [],
  }, $class;

  $self->set_grid_file($filename) if $filename;

  return $self;
}

# Method:  add_calculation_column
#
# Purpose: Adds a column to the right of any real column that attempts to
#          calculate values horizontally across the row
#
#          A calculation column only calculates against one data type of
#          the values in a row at a time (for the case where each column
#          holds a separate data type.)  A calculation column is created
#          on the fly by a call to fetch_row and takes into consideration
#          rows that are hidden. Calc columns are dynamic.
#
# Params:  0: Calculation type constant (use constants from this module)
#          1: Column type constant (use constants from this module)
#
# Returns: Boolean indicating success or failure of addition
sub add_calculation_column {
  my ($self, $calc_type, $column_type) = @_;
  my $good = $self;
  my $max  = -1;
  foreach ($self->_fetch_rows(1)) {
    $_->reset_calculated();
    unless ($_->add_calculation_cell($calc_type, $column_type)) {
      $good = undef;
    }
    my $count = $_->count();
    $max = $count if ($good && $count > $max);
  }
  if ($max > 0) {
    $self->_set_column_type($max - 1, $column_type);
    $self->suppress_controls($max - 1);
  }

  return $good;
}

# Method:  add_filter
#
# Purpose: Adds a filter to a column. There can only be one filter per
#          column, so calling this method again on a column that already
#          has a filter will overwrite it
#
#          A calculation column only calculates against one data type of
#          the vaules in a row at a time (for the case where each column
#          holds a separate data type.)  A calculation column is created
#          on the fly by a call to fetch_row and takes into consideration
#          rows that are hidden. Calc columns are dynamic.
#
# Params:  0: Column name or number
#          1: Filtering criteria (based on column type)
#               CHAR:    One or more inclusive values to look for.
#                        Wildcards are not allowed.
#               NUMERIC:
#                 $filters[0]: Lower threshold number
#                 $filters[1]: Upper threshold number
#
#               CURRENCY:
#                 $filters[0]: Lower threshold number
#                 $filters[1]: Upper threshold number
#
#               DATE:
#                 $filters[0]: Lower threshold date in YYYYMMDDHHmmSS format
#                 $filters[1]: Upper threshold date in YYYYMMDDHHmmSS format
#
#               AGE:
#                 $filters[0]: Lower threshold number
#                 $filters[1]: Lower threshold unit
#                 $filters[2]: Upper threshold number
#                 $filters[3]: Upper threshold unit
#
#               HHMM:
#                 $filters[0]: Lower threshold number in minutes
#                 $filters[1]: Upper threshold number in minutes
#
#               CHECKBOX:
#                 $filters[0]: Unchecked
#                 $filters[1]: Checked
#
# Returns: undef if it can not add the filter because adding it violates
#          the validation check as specified by the column type below
#
# TODO: Investigate possible removal of eval
sub add_filter {
  my ($self, $col_namnum, @filters) = @_;
  my $num;
  eval { $num = $self->column_name_to_number($col_namnum); };
  my $col_type = $self->get_column_type($num);

  # Validate proper @filters passed into add_filter for a particular data type.
  if ($col_type eq AGE) {
    if ($filters[0] !~ /\d/ ||
        $filters[2] !~ /\d/ ||
        !$filters[1] ||
        !$filters[3]) {
      return (undef);
    }
  }

  if (scalar(@filters) == 0 || $@) {
    return $self;
  }

  $self->{'filters'}->[$num] = \@filters;

  return $self;
}

# Method:  add_footer
#
# Purpose: Much like add_row except for adding one or more footers
#
# Params:  0+: Footer cell values
#
# Returns: IBEX::Report::Row object for footer that was added
sub add_footer {
  my ($self, @tmp) = @_;

  return $self->_add_row('footers', \@tmp, 1);
}

# Method:  add_hidden_row
#
# Purpose: Add a hidden row to the report
#
# Params:  0+: Row cell values
#
# Returns: IBEX::Report::Row object for row that was added
sub add_hidden_row {
  my $self = shift;

  ## blank out the column count to make sure it doesn't count all the hidden cells
  undef $self->{'column_count'};

  my @tmp   = @_;
  my $rvals = \@tmp;

  $self->_eval_types($rvals);
  for (0 .. @tmp - 1) {
    $self->{'hide'}->[$_] = 1;
    $self->{'suppress'}->[$_] = 1;
  }
  $self->{'no_filter'} = 1;
  return $self->_add_row('rows', $rvals, undef, undef, 1);
}

# Method:  add_row
#
# Purpose: Add a new row to the report
#
# Params:  0+: Row cell values
#
# Returns: IBEX::Report::Row object for row that was added
sub add_row {
  my $self = shift;

  my @tmp   = @_;
  my $rvals = \@tmp;

  $self->_eval_types($rvals);
  return $self->_add_row('rows', $rvals);
}

# Method:  add_sort
#
# Purpose: Add a sort to a column.  Defaults to ascending, but second parameter
#          can override that to descending.
#
#          Calling the method twice on the same column toggles ascending to
#          descending.  Calling it three times toggles decending to removing
#          the sort on the column.
#          Off -> Ascending -> Descending -> Off -> etc.
#
#          More than one column can have a sort.  The order they are added is
#          the order of precedence.
#
# Params:  0: Column name or number
#          1: Boolean flag for descending sort
#
# Returns: Calling object
#
# TODO: Investigate possible removal of eval
sub add_sort {
  my ($self, $col_namnum, $desc) = @_;

  my $column_num;
  eval { $column_num = $self->column_name_to_number($col_namnum); };
  return $self if $@;

  my $found;
  foreach my $asort (@{ $self->{'sorts'} }) {
    if ($asort->[0] == $column_num) {
      if ($column_num == 0) {
        $asort->[0] = 0;    #needed to handle column zero special because undef == 0... otherwise get_sort_strings wasn't working correctly
      }
      if ($found) {
        $asort = undef;
      } else {
        my $new_val = 1;
        if ($asort->[1] == 1) {
          $new_val = 2;     #toggle ascending to descending
        } elsif ($asort->[1] == 2) {
          $asort = undef;
          $found = 1;
          next;             #toggle descending to off
        }
        $asort->[1] = $new_val;
      }
      $found = 1;
    }
  }

  unless ($found) {
    push(@{ $self->{'sorts'} }, [ $column_num, $desc ? 2 : 1 ]);
  }

  return $self;
}

# Method:  add_submit
#
# Purpose: Add a submit button to the footer
#
# Params:  0: Submit button name
#          1: Radio button to test against using JS checkSubmit() function
#
# Returns: The HTML for the submit row
sub add_submit {
  my ($self, $name, $rad, $str) = @_;

  my $cnt = $self->get_header();
  my $submit = qq[<TR CLASS="grid_footer"><TD COLSPAN="$cnt"><CENTER><INPUT TYPE="SUBMIT" NAME="drillb" VALUE="$name" ];
  if ( $name eq 'Drill Down SVC' ) {

    $submit .= qq[onClick= "return checkSelection('$rad');"];
  }
  elsif ($rad =~ /^ci_other/) {
    $submit .= qq[onClick= "return checkIndicatorSelection('$str');"];
  }
  elsif ($rad && $name ne 'Drill Down SVC') {
    $submit .= qq[onClick="return checkSubmit('$rad');"];
  }


  $submit .= '></CENTER></TD></TR>';

  return $self->{'submit'} = $submit;
}

# Method:  column_count
#
# Purpose: Retrieve the number of columns present in the report
#
# Params:  None
#
# Returns: The number of columns present in the report
sub column_count {
  my $self = shift;

  unless (defined $self->{'column_count'}) {
    $self->{'column_count'} = 0;
    ## Go thru the rows to find the widest column, if the header hasn't been set
    foreach my $row (@{$self->{'rows'}}) {
      if (ref $row) {
        my $count = $row->count;
        $self->{'column_count'} = $count if $count > $self->{'column_count'};
      }
    }
  }

  return $self->{'column_count'};
}


# Method:  column_name_to_number
#
# Purpose: Retrieve the column number associated with a column name
#
# Params:  0: Column name (or number)
#
# Returns: The column number.  If the column number for a given name is
#          found, its number is returned.  If a column number is passed
#          in, then that number is returned.
sub column_name_to_number {
  my ($self, $column_name_or_number) = @_;

  if (exists($self->{'col_map'}->{$column_name_or_number})) {
    return ($self->{'col_map'}->{$column_name_or_number});
  }
  if ($column_name_or_number =~ /\D/) {
    die("Can not find column specified by name '$column_name_or_number'");
  } else {
    return $column_name_or_number;
  }
}

# Method:  column_number_to_name
#
# Purpose: Retrieve the column name associated with a column number
#
# Params:  0: Column number
#
# Returns: Column name scalar
sub column_number_to_name {
  my ($self, $column_number) = @_;

  my $h   = $self->{'header'}->[0];
  my $val = undef;
  if ($h) {
    my $cell = $h->get_cell($column_number);
    $val = ($cell) ? $cell->get_value() : undef;
  }

  return $val;
}

# Method:  extract
#
# Purpose: Recreate the Report object be reading it from the disk (it's
#          saved to the disk using Storable)
#
# Params:  0: Optional extraction query string to manipulate the report
#
# Returns: Nothing
sub extract {
  my ($self, $extraction) = @_;

  $_[0] = $self->read_from_file($self->get_grid_file());
  if (ref $_[0]) {
    bless $_[0], __PACKAGE__ unless $_[0]->isa(__PACKAGE__);
    $_[0]->_apply_query_string($extraction);
  }

  return;
}

# Method:  fetch_footer_rows
#
# Purpose: Retrieve the list of footers.
#
# Params:  None
#
# Returns: The array of IBEX::Report::Row objects for the footer rows
sub fetch_footer_rows {
  my $self = shift;

  return @{$self->{'footers'}};
}

# Method:  fetch_row
#
# Purpose: Retrieve a specified row (based on row number)
#
# Params:  0: Row number
#
# Returns: The IBEX::Report::Row object for the requested row
sub fetch_row {
  my ($self, $num_to_get) = @_;

  $self->_filter_sort_rows();

  return $self->{'final_rows'}->[$num_to_get];
}

# Method:  filter_type
#
# Purpose: Retrieve a specified column's filtering type
#
# Params:  0: Column number
#
# Returns: The filter type for the row
sub filter_type {
  my ($self, $num_to_get) = @_;

  return $self->{'filter_types'}->[$num_to_get];
}

# Method:  get_column_type
#
# Purpose: Retrieve the column type associated with a certain column
#
# Params:  0: Column name or number
#
# Returns: Column type constant of the specified column, or undef
sub get_column_type {
  my ($self, $col_namnum) = @_;

  my $num;
  eval { $num = $self->column_name_to_number($col_namnum); };

  return ($@) ? undef : $self->{'col_types'}->[$num];
}

# Method:  get_filter_strings
#
# Purpose: Retrieve human readable string (or strings) that represent the
#          various filters applied to the report
#
# Params:  None
#
# Returns: In list context, returns a list of strings.  In scalar context,
#          returns one string (list items joined together by ' and ')
sub get_filter_strings {
  my $self = shift;

  my @filter;
  for (my $ix = 0; $ix < @{ $self->{'filters'} }; $ix++) {
    my $arr = $self->{'filters'}->[$ix];

    next if !$arr || @{$arr} == 0 || $self->{'hide'}[$ix];

    my $filter_type = $self->filter_type($ix);
    my $str = $self->column_number_to_name($ix) || 'column ' . $ix;
    $str .= ':' unless ($filter_type eq AND() || $filter_type eq OR());

    my $ct = $self->get_column_type($ix);
    if ($ct eq NUMERIC) {
      $str .= 'from ' . _default_to_zero($arr->[0]) . ' to ' . _default_to_zero($arr->[1]);
    }
    if ($ct eq CURRENCY) {
      require IBEX::localeconv;
      $str .= 'from ' . IBEX::localeconv::_currency_from_value(_default_to_zero($arr->[0])) . ' to ' . IBEX::localeconv::_currency_from_value(_default_to_zero($arr->[1]));
    } elsif ($ct eq DATE) {
      my $from_date_str = ($arr->[0] !~ /^\d+$/) ? $arr->[0] : IBEX::Time::date2str($arr->[0], undef, (length($arr->[0]) == 14));
      my $thru_date_str = ($arr->[1] !~ /^\d+$/) ? $arr->[1] : IBEX::Time::date2str($arr->[1], undef, (length($arr->[1]) == 14));
      $str .= 'from ' . $from_date_str . ' to ' . $thru_date_str;
    } elsif ($ct eq AGE) {
      $str .= 'from ' . _default_to_zero($arr->[0]) . ' ' . IBEX::Report::AGE_UNITS()->{ $arr->[1] } . ' to ' . _default_to_zero($arr->[2]) . ' ' . IBEX::Report::AGE_UNITS()->{ $arr->[3] };
    } elsif ($ct eq HHMM) {
      $str .= 'from ' . _default_to_zero($arr->[0]) . ' minutes to ' . _default_to_zero($arr->[1]) . ' minutes';
    } else {
      $str .= ' includes ';
      if ($filter_type eq AND()) {
        $str .= 'all of the following: ';
      } elsif ($filter_type eq OR()) {
        $str .= 'any of the following: '
      }
      $str .= join(', ', map { $_ =~ /\S/ ? $_ : '(blank)' } @{$arr});
    }

    push(@filter, $str);
  }

  return (wantarray()) ? @filter : join(' and ', @filter);
}

# Method:  get_grid_file
#
# Purpose: Retrieve the full path to the grid file for the report
#
# Params:  None
#
# Returns: The grid file full path
sub get_grid_file {
  my $self = shift;

  return $self->{'file'};
}

# Method:  get_grid_file_name
#
# Purpose: Retrieve the the name of the grid file for the report
#
# Params:  None
#
# Returns: The grid file name
sub get_grid_file_name {
  my $self = shift;

  my $filename = $self->get_grid_file();
  $filename =~ s/^.*$IBEX::DIR//;

  return $filename;
}

# Method:  get_header
#
# Purpose: Retrieve the header of the report table
#
# Params:  0: None
#
# Returns: An array of IBEX::Report::Cell objects representing the header of
#          the table. The values double as column names for other calls that
#          accept either column number or name. In scalar context returns the
#          number of columns
sub get_header {
  my $self = shift;

  my @out;
  if ($self->{'header'}->[0] && ref $self->{'header'}->[0]) {
    @out = $self->{'header'}->[0]->get_cells();
  }

  return wantarray() ? @out : scalar @out;
}

# Method:  get_sort_strings
#
# Purpose: Retrieve a human readable string (or list of strings in list
#          context) that represents how the sorts are applied
#
# Params:  None
#
# Returns: Sort string or strings depending on calling context
sub get_sort_strings {
  my $self = shift;

  my @sort;
  foreach my $asort (@{ $self->{'sorts'} }) {
    next unless defined $asort->[0];

    my $col = $self->column_number_to_name($asort->[0]) || 'column ' . $asort->[0];
    push(@sort, $col . (($asort->[1] == 2) ? ', descending' : ''));
  }

  return (wantarray()) ? @sort : join(' and then by ', @sort);
}

# Method:  get_sql
#
# Purpose: Returns the SQL statement that was set in the object.
#
# Params:  None
#
# Returns: SQL statement
sub get_sql {
  my $self = shift;

  return $self->{'sql'};
}

# Method:  has_filters
#
# Purpose: Retrieve flag for whether or not this report has filters applied
#
# Params:  None
#
# Returns: Boolean flag indicating whether or not the report has filters
sub has_filters {
  my $self = shift;

  return grep { (ref($_) eq ref [] && scalar(@{$_}) > 0) ? 1 : 0 } @{ $self->{'filters'} };
}

# Method:  has_results_from_current_site
#
# Purpose: Retrieve flag for whether or not this report has results that came
#          from the user's current site.  Report can still have results from
#          other sites - this reports true if any results in the report came
#          from the user's current site.
#
# Params:  None
#
# Returns: Boolean flag indicating whether or not the report has results that
#          came from the user's current site
sub has_results_from_current_site {
  my $self = shift;

  return $self->{'results_from_current_site'};
}

# Method:  has_sorts
#
# Purpose: Retrieve flag for whether or not this report has sorts applied
#
# Params:  None
#
# Returns: Boolean flag indicating whether or not the report has sorts
sub has_sorts {
  my $self = shift;

  return grep { (ref($_) eq ref [] && scalar(@{$_}) > 0) ? 1 : 0 } @{ $self->{'sorts'} };
}

# Method:  hide_columns
#
# Purpose: Set one or more columns as hidden
#
# Params:  0+: Column names (or numbers) to hide
#
# Returns: Calling object
sub hide_columns {
  my $self = shift;

  $self->_hide_unhide(1, @_);
}

# Method:  hide_filter
#
# Purpose: Cause the report to not show the filter option
#
# Params:  None
#
# Returns: None
sub hide_filter {
  my $self = shift;
  $self->{'no_filter'} = 1;
  return;
}

# Method:  hide_sort
#
# Purpose: Cause the report to not show the sort option
#
# Params:  None
#
# Returns: None
sub hide_sort {
  my $self = shift;
  $self->{'no_sort'} = 1;
  return;
}

# Method:  html_render
#
# Purpose: Render the report object in HTML, showing filtering and sorting
#          information, and save it to the disk in its current state
#
# Params:  0: Base URL
#
# Returns: None
sub html_render {
  my ($self, $URL) = @_;

  if ($self->has_filters()) {
    print '<br><br>', scalar($self->get_filter_strings()), '<br>';
  }

  if ($self->has_sorts()) {
    print '<br>Sort: ', scalar($self->get_sort_strings()), '<br>';
  }

  print $self->render_html($URL);

  # This is important - rows are only filtered/sorted once per screen display.
  # 'final_rows' content must be undef'd when the object is written to the disk
  # with Storable, otherwise filtering/sorting will be impossible.
  $self->_reset_final_rows();
  delete $self->{'_ibex_cell'};
  delete $self->{'_searched_cells'};

  $self->write_to_file();

  return;
}

# Method:  is_age
#
# Purpose: Determine if a value appears to be an age
#
# Params:  0: Value to check
#
# Returns: Boolean flag indicating whether or not the value appears to be
#          an age
sub is_age {
  my ($self, $val) = @_;
  my $ret = AGE;

  return $ret unless defined($val);

  $val =~ tr/ //d;
  my $check1 = $val =~ /^([0-9]{1,3})(Y|M|D|W)$/;
  my $digit = $1;

  if (!$check1 || !_age_in_range($digit)) {
    $ret = 0;
  }

  unless ($ret) {
    if ($val =~ /^[0-9]{1,3}$/ &&
        _age_in_range($val) &&
        $val !~ /^0/) {
      $ret = AGE;    #if integer, still may be age. Precendence will keep it from slipping to $AGE erroneously
    }
  }

  return $ret;
}

# Method:  is_date
#
# Purpose: Determine if a value appears to be a date
#
# Params:  0: Value to check
#
# Returns: Boolean flag indicating whether or not the value appears to be
#          a date
sub is_date {
  my ($self, $val) = @_;

  return DATE unless defined($val);

  my $ret = IBEX::Time::is_sane_date($val) ? DATE : 0;

  return $ret;
}

# Method:  is_hhmm
#
# Purpose: Determine if a value appears to be a time (in HH:MM format)
#
# Params:  0: Value to check
#
# Returns: Boolean flag indicating whether or not the value appears to be
#          a time
sub is_hhmm {
  my ($self, $val) = @_;

  # Allow literal zero to be an HHMM column
  return HHMM if ($val eq '0');

  return ($val =~ /^\d{0,6}\:\d{2}$/) ? HHMM : undef;
}

# Method:  is_numeric
#
# Purpose: Determine if a value is numeric
#
# Params:  0: Value to check
#
# Returns: Boolean flag indicating whether or not the value is numeric
sub is_numeric {
  my ($self, $val) = @_;

  my $ret = NUMERIC;
  return $ret unless defined($val);
  return 0 if ($val =~ /^0/ && int($val) > 0);

  my $decimal_count = ($val =~ tr/.//);
  $val =~ tr/.//d;
  $val =~ s/^\-//;
  $ret = 0 if ($val =~ /\D/ || $decimal_count > 1);

  return $ret;
}

# Method: make_checkbox_name
#
# Purpose: Create the name attribute for checkboxes
#
# Params: The name of the column the checkbox is in
#
# Returns: The name attribute that should be used for the checkbox
sub make_checkbox_name {
  shift if ref $_[0] eq __PACKAGE__;
  my $column_name = shift;

  my $cbx_name = lc($column_name);
  $cbx_name =~ tr/ /_/;
  $cbx_name .= '_cbx';

  return $cbx_name;
}

# Method:  read_from_file
#
# Purpose: Retrieve an IBEX::Report object from a Storable file written
#          to the disk
#
# Params:  0: File name on disk
#
# Returns: New IBEX::Report object created from Storable file
sub read_from_file {
  my ($self, $filename) = @_;

  $filename = $self->_clean_gridfile($filename);
  my $obj = Storable::retrieve($filename);

  return (index(ref($obj), __PACKAGE__) == 0) ? $obj : undef;
}

# Method:  remove_all_filters
#
# Purpose: Remove all filters from the report
#
# Params:  None
#
# Returns: None
sub remove_all_filters {
  my $self = shift;

  $self->{'filters'} = [];
  $self->{'filter_types'} = [];

  return;
}

# Method:  remove_all_sorts
#
# Purpose: Remove all sorts from the report
#
# Params:  None
#
# Returns: None
sub remove_all_sorts {
  my $self = shift;

  $self->{'sorts'} = [];

  return;
}

# Method:  remove_filter
#
# Purpose: Remove a filter from the specified column
#
# Params:  0: Column name or number
#
# Returns: Calling object
sub remove_filter {
  my ($self, $col_namnum) = @_;

  my $num;
  eval { $num = $self->column_name_to_number($col_namnum); };
  return $self if $@;

  $self->{'filters'}->[$num] = undef;
  $self->{'filter_types'}->[$num] = undef;

  return $self;
}

# Method:  remove_sort
#
# Purpose: Remove a sort from the specified column
#
# Params:  0: Column name or number
#
# Returns: Calling object
sub remove_sort {
  my ($self, $col_namnum) = @_;

  my $num;
  eval { $num = $self->column_name_to_number($col_namnum); };
  return $self if $@;

  foreach (@{ $self->{'sorts'} }) {
    $_ = undef if ($_->[0] == $num);
  }

  return $self;
}

# Method:  render_comma
#
# Purpose: Output the report in comma-delimited format
#
# Params:  0: Boolean flag indicating whether or not eval values should be
#             used for report values
#
# Returns: Resulting scalar
#
# TODO: Combine bulk of render_comma* and render_tab* logic into some kind
#       of _render_delimited routine
sub render_comma {
  my ($self, $use_eval_values) = @_;

  return IBEX::Escape::html_unescape(
    join('',
      $self->render_comma_header(),
      $self->render_comma_rows($use_eval_values, !$use_eval_values),
      $self->render_comma_footers(),
    )
  );
}

# Method:  render_comma_footers
#
# Purpose: Output the report footers in comma-delimited format
#
# Params:  None
#
# Returns: Resulting scalar
sub render_comma_footers {
  my $self = shift;

  my $out;
  $self->_temp_unhide_ibex();
  foreach my $footer ($self->fetch_footer_rows()) {
    my @line_vals;
    foreach my $cell ($footer->get_cells()) {
      my $val = $cell->get_value();
      $val =~ tr/"//d;
      push @line_vals, $val;
    }
    $out .= '"' . (join '","', @line_vals) . '"' . "\n";
  }
  $self->_temp_unhide_ibex(1);

  return $out;
}

# Method:  render_comma_header
#
# Purpose: Output the report header in comma-delimited format
#
# Params:  None
#
# Returns: Resulting scalar
sub render_comma_header {
  my $self = shift;

  $self->_temp_unhide_ibex();
  my @vals;
  foreach my $header_cell ($self->get_header()) {
    my $val = _translate_cell_html_tags(COMMA, $header_cell->get_display_value(1));
    $val =~ tr/"//d;
    push @vals, $val;
  }
  my $out;
  if (@vals) {
    $out = '"' . (join '","', @vals) . '"' . "\n";
  }

  $self->_temp_unhide_ibex(1);

  return $out;
}

# Method:  render_comma_rows
#
# Purpose: Output the report rows comma-delimited format
#
# Params:  0: Boolean flag indicating whether or not eval values should be
#             used for report values
#
#          1: Boolean flag indicating whether or not an extract is being
#             performed
#
# Returns: Resulting scalar
sub render_comma_rows {
  my( $self, $use_eval_values, $extract ) = @_;

  my $out;
  $self->_temp_unhide_ibex();
  foreach my $row ( $self->_fetch_rows() ) {
    my @vals;
    foreach my $cell ($row->get_cells()) {
    	my $type = $cell->get_type;
      my $val = _translate_cell_html_tags(
        COMMA,
        $use_eval_values && $type ne CHECKBOX && $type ne AND_OR_SELECT
              ? $cell->get_eval_value(1)
              : $cell->get_display_value( 1, $extract )
      );
      $val =~ tr/"//d;
      $val =~ s/&quot;//g;
      push @vals, $val;
    }
    $out .= '"' . ( join '","', @vals ) . '"' . "\n";

    foreach my $drow ( $row->get_display_rows() ) {
      ## remove HTML tags
      my $clean_row = $self->_extract_data_from_html($drow);
      $clean_row = _translate_cell_html_tags(COMMA, _strip_html($clean_row));
      $clean_row =~ tr/"//d;
      $clean_row =~ s/\n+/\n/g;
      $out .= $clean_row;
    }
  }

  $self->_temp_unhide_ibex(1);

  return $out;
}

# Method:  render_excel
#
# Purpose: Output the report in XML format
#
# Params:  0: The file name or file handle to which Excel is written in XML format
#          1: Boolean flag indicating whether or not eval values should be
#             used for report values
#
# Returns: None
sub render_excel {
  my ($self, $excel_file, $use_eval_values) = @_;

  my $user_friendly = !$use_eval_values;
  my $workbook = Spreadsheet::WriteExcelXML->new($excel_file);

  my $worksheet = $workbook->add_worksheet();
  my $row = 0;

  $self->render_excel_header($worksheet,\$row);
  $self->render_excel_rows($workbook, $worksheet,\$row, $user_friendly);
  $self->render_excel_footers($worksheet, \$row);

  return;
}

# Method:  render_excel_footers
#
# Purpose: Output the report footers in XML format
#
# Params:  0: worksheet added from the Spreadsheet::WriteExcelXML object
#          1: Reference to a Row cell to which the data is written to
#
# Returns: None
sub render_excel_footers {
  my ($self, $sheet, $row) = @_;

  foreach my $footer ($self->fetch_footer_rows()) {
    my $footer_col = 0;
    foreach my $cell ($footer->get_cells()) {
      $sheet->write(${$row}, $footer_col, $cell->get_value());
      $footer_col++;
    }
  }

  return;
}

# Method:  render_excel_header
#
# Purpose: Output the report header in XML format
#
# Params:  0: worksheet added from the Spreadsheet::WriteExcelXML object
#          1: Reference to a Row cell to which the data is written to
#
# Returns: None
sub render_excel_header {
  my ($self, $sheet, $row) = @_;

  my $header_col = 0;
  foreach ($self->get_header()) {
    $sheet->write(${$row}, $header_col, IBEX::Escape::html_unescape(_translate_cell_html_tags(EXCEL, $_->get_display_value(1))));
    $header_col++;
  }
  ${$row}++;

  return;
}

# Method:  render_excel_rows
#
# Purpose: Output the report rows in XML format
#
# Params:  0: Spreadsheet::WriteExcelXML object
#          1: worksheet added from the Spreadsheet::WriteExcelXML object
#          2: Reference to a Row cell to which the data is written to
#          3: Boolean flag indicating whether or not eval values should be
#             used for report values
#
# Returns: None
sub render_excel_rows {
    my( $self, $book, $sheet, $row, $user_friendly ) = @_;

    my %fmt = (
      IBEX::Report::CURRENCY()     => $book->add_format( num_format => '($#,##0.00)' ),
      IBEX::Report::FLOAT_FORMAT() => $book->add_format( num_format => '#,###0.000' ),
      IBEX::Report::CHAR()         => $book->add_format( num_format => '@' ),
      IBEX::Report::CHECKBOX()     => $book->add_format( num_format => '@' ),
      IBEX::Report::NUMERIC()      => $book->add_format( num_format => '0' ),
      IBEX::Report::DATE()         => $book->add_format( num_format => 'ddd mmm dd yyyy hh:mm:ss' ),
      IBEX::Report::HHMM()         => $book->add_format( num_format => '[h]:mm' ),
      IBEX::Report::DOB()          => $book->add_format( num_format => 'ddd mmm dd yyyy' ),
    );

    foreach my $fetch_row ( $self->_fetch_rows() ) {
      my $col = 0;
      foreach my $cell ( $fetch_row->get_cells() ) {
        my $type      = $cell->get_type();
        my $is_checkbox = $type eq CHECKBOX;
        my $disp_val  = $cell->get_display_value($is_checkbox);
        my $eval_val  = $cell->get_eval_value(1);

        ## Checkbox and non-user-friendly values should use the eval value
        my $final_val = $user_friendly || $is_checkbox ? _clean_for_excel($cell, $disp_val) : $eval_val;

        my $format;
        if ( $type eq IBEX::Report::AGE() ) {
          $format = ($user_friendly) ? $fmt{ IBEX::Report::CHAR() } : $fmt{ IBEX::Report::NUMERIC() };
          $sheet->write( ${$row}, $col, IBEX::Escape::html_unescape($final_val), $format );
        }
        elsif ( $type eq IBEX::Report::HHMM() ) {
          $final_val = $eval_val / (24 * 60) if ($user_friendly);
          $format = ($user_friendly) ? $fmt{ IBEX::Report::HHMM() } : $fmt{ IBEX::Report::NUMERIC() };
          $sheet->write( ${$row}, $col, $final_val, $format );
        }
        elsif ( $type eq IBEX::Report::DATE() ) {
          if ( $user_friendly && length($eval_val) >= 8 ) {
            my ($year, $month, $day, $hour, $minute, $second) = unpack( 'A4A2A2A2A2A2', $eval_val );
            my $str = $year . '-' . $month . '-' . $day;
            $hour   ||= '00';
            $minute ||= '00';
            $second ||= '00';
            $str .= 'T' . $hour . ':' . $minute . ':' . $second;
            $final_val = $str;
          }
          if ( $user_friendly ) {
            if ( length($eval_val) > 8 ) {
              $format = $fmt{ IBEX::Report::DATE() };
            }
            elsif ( length($eval_val) == 6 ) {
              $final_val = IBEX::Time::abbrev_months(int(substr($eval_val, 4)) - 1)
                         . ' ' . substr($eval_val, 0, 4);
              $format = $fmt{ IBEX::Report::CHAR() };
            }
            else {
              $format = $fmt{ IBEX::Report::DOB() };
            }
          }
          else {
            $format = $fmt{ IBEX::Report::NUMERIC() };
          }
          $sheet->write_date_time( ${$row}, $col, $final_val, $format );
        }
        elsif ( $type eq IBEX::Report::NUMERIC() && index( $final_val, '.' ) > -1 && is_numeric($final_val) ) {
          $format = $fmt{ IBEX::Report::FLOAT_FORMAT() };
          $sheet->write( ${$row}, $col, IBEX::Escape::html_unescape($final_val), $format );
        }
        elsif ($is_checkbox) {
          $format = $fmt{$type};
          $sheet->write( ${$row}, $col, IBEX::Escape::html_unescape($final_val), $format );
        }
        elsif ( $type eq IBEX::Report::CHAR() && # Plugin reports do their own special date formats; and sql DATEADD can tack on seconds + milliseconds, ignore
                ($final_val =~ m[^\s*(\d{2})[-/](\d{2})[-/](\d{4})\s+(\d{2}):(\d{2})(?::\d\d(?:\.\d\d\d)?)?\s*$] # Month, day, year
                 ||
                 $final_val =~ m[^\s*(\d{4})[-/](\d{2})[-/](\d{2})\s+(\d{2}):(\d{2})(?::\d\d(?:\.\d\d\d)?)?\s*$])) { # Year, month, day (generated by sql functions)
          my ($month, $day, $year, $hour, $minute) = (length($1) == 2) ? ($1, $2, $3, $4, $5) : ($2, $3, $1, $4, $5);
          if ( $user_friendly ) {
            $format = $fmt{IBEX::Report::DATE()};
            $final_val = $year . '-' .  $month . '-' . $day . 'T' . $hour . ':' . $minute . ':00';
          } else {
            $format = $fmt{IBEX::Report::NUMERIC()};
            $final_val = $year . $month . $day . $hour . $minute;
          }
          $sheet->write_date_time( ${$row}, $col, $final_val, $format );
        }
        else {
          $format = $fmt{$type};
          if (ref $eval_val eq ref[]) {
            $eval_val = join(', ', @{$eval_val});
          }
          my @vals = map { _translate_cell_html_tags( EXCEL, _strip_html($_) ) } @{$self->_extract_data_from_html($eval_val, 1)};
          $final_val = join("\n", @vals);
          $sheet->write( ${$row}, $col, IBEX::Escape::html_unescape($final_val), $format );
        }
        $col++;
      }
      ${$row}++;

      foreach my $dis_row ( $fetch_row->get_display_rows() ) {
        $col = 0;
        my $clean_row = $self->_extract_data_from_html( $dis_row, 1 );
        foreach my $clrow ( @{$clean_row} ) {
          $sheet->write( ${$row}, $col, _translate_cell_html_tags( EXCEL, _strip_html($clrow) ) );
          ${$row}++;
        }
      }
    }

    return;
}

# Method:  render_html
#
# Purpose: Output the report in HTML format
#
# Params:  0: Base URL
#          1: Boolean flag indicating whether or not filters should be shown
#
# Returns: Resulting scalar
sub render_html {
  my ($self, $base_url, $show_filter) = @_;

  # Make sure the 'ibex' column is hidden from HTML display. Some reports
  # will unhide it for Excel/CSV/tab-delimited extract.
  $self->_temp_unhide_ibex(1);

  my $html = join('', $self->render_html_header($base_url, $show_filter), $self->render_html_rows(), $self->render_html_footers(),);

  $self->_temp_unhide_ibex(0);

  return $html;
}

# Method:  render_html_footers
#
# Purpose: Output the report footers in HTML format
#
# Params:  None
#
# Returns: Resulting scalar
sub render_html_footers {
  my $self = shift;
  my @out;

  return '' unless scalar($self->_fetch_rows(1));

  foreach ($self->fetch_footer_rows()) {
    push(@out, $self->_html_row($_, ($_->get_class() || 'grid_footer')));
  }
  push(@out, $self->{'submit'});

  return join('', @out, '<script type="text/javascript" src="/javascript/reports.js"></script>');
}

# Method:  render_html_header
#
# Purpose: Output the report header in HTML format
#
# Params:  0: Base URL
#          1: Boolean flag indicating whether or not filters should be shown
#
# Returns: Resulting scalar
sub render_html_header {
  my ($self, $base_url, $show_filter) = @_;

  return ('No records') unless scalar($self->_fetch_rows(1));

  $show_filter = 1
    if ($self->has_filters() || $self->{'show_filters'});

  my (@cells, $out);
  my $ix       = 0;
  my $dcolloop = 0;

  foreach my $acell ($self->get_header()) {
    $acell->set_field('postfix',         '');
    $acell->set_field('pre_filter_icon', '');
    my $filter;
    $ix = $acell->get_column();

    if ($dcolloop == 0) {
      my @params = _get_url_param($base_url);
      my $hidden = '<STYLE>TH.my_grid_left, TD.my_grid_left{ text-align: left; vertical-align: middle; text-color: inherit; }</STYLE>';

      foreach my $param (@params) {
        $hidden .= qq[<input type="hidden" name="$param->{'name'}" value="] . IBEX::Escape::html_escape($param->{'value'}) . q[">];
      }
      unless ($self->{'no_filter'}) {
        my $txt = $show_filter ? 'Clear all filters and sorts' : 'Show filter';
        $acell->set_field('pre_filter_icon', '<A HREF="' . &_base_link($base_url, 'ig_sf=' . ($show_filter ^ 1)) . '">' . FILTER . qq[ TITLE="$txt"></A>]);
      }

      $acell->set_html_prefix($hidden);
      $acell->set_html_class('grid my_grid_left');
    }

    unless ($self->{'suppress'}->[$ix]) {
      #sort link
      $acell->set_html_href(&_base_link($base_url, 'ig_s=' . $acell->get_column())) unless $self->{'no_sort'};
      foreach my $asort ($self->has_sorts()) {
        if ($asort->[0] == $acell->get_column() && $asort->[1]) {
          my $img = SORT_ASC . ' TITLE="Acsending sort">';
          if ($asort->[1] == 2) {
            $img = SORT_DESC . ' TITLE="Descending sort">';
          }
          $acell->set_field('postfix', $img);
        }
      }
    }

    push(@cells, $acell);
    $dcolloop++;
  }

  my $filters = '';
  if ($show_filter) {

    #links on inserted second header row (link to hide the column)
    $filters  = '<TR CLASS="grid_header">';
    $ix       = 0;
    $dcolloop = 0;
    foreach my $acell (@cells) {
      $ix = $acell->get_column();
      my $apply = '';
      if ($dcolloop++ == 0) {
        $apply = FILTER_APPLY . ' TITLE="Apply filter">&nbsp;&nbsp;';
      }
      my $href = ' <A CLASS="tabbed_link" HREF="' . &_base_link($base_url, 'ig_h=' . $ix) . '">hide</A>';
      if ($self->{'suppress'}->[$ix] || @cells < 2) {
        $href = '&nbsp;';
      }
      $filters .= '<TD CLASS="grid_entry_link ' . (($dcolloop - 1 == 0) ? 'my_grid_left' : '') . '">&nbsp;' . $apply . $href . '</TD>';
    }
    $filters .= '</TR>' . "\n";
    $filters .= '<TR CLASS="grid_header">';
    $ix = 0;

    foreach my $acell (@cells) {
      my $filter;
      $filters .= '<TD CLASS="grid_entry_link">';
      my $col  = $acell->get_column();
      my $cell_type    = $self->get_column_type($col);
      my $name = 'ig_f' . $col;
      if (!$self->{'suppress'}->[$col]) {
        if ($cell_type eq NUMERIC || $cell_type eq CURRENCY || $cell_type eq HHMM) {
          my $add = ($cell_type eq HHMM) ? ' minutes' : '';
          $filter = _txt($name, 3, undef, $self->{'filters'}->[$col]->[0]) . '<BR>to<BR>' . _txt($name, 3, undef, $self->{'filters'}->[$col]->[1]) . $add;
        }
        elsif ($cell_type eq AGE) {
          my $opts_sub = sub {
            my @options;
            foreach my $age_unit (qw(Y M W D)) {
              my $selected = $self->{'filters'}->[$col]->[ $_[0] ] eq $age_unit ? 'selected' : '';
              push @options, qq[<option value="$age_unit" $selected>] . AGE_UNITS->{$age_unit} . '</option>';
            }
            return join '', @options;
          };
          $filter = _txt($name, 3, 3, $self->{'filters'}->[$col]->[0]) .
                    qq[<SELECT NAME="$name">] . &$opts_sub(1) . '</SELECT><BR>to<BR>' .
                    _txt($name, 3, 3, $self->{'filters'}->[$col]->[2]) .
                    qq[<SELECT NAME="$name">] . &$opts_sub(3) . '</SELECT>';
        }
        elsif ($cell_type eq DATE) {
          my $date = '<SELECT NAME="' . $name . '">';
          my $opts = '<OPTION VALUE=""></OPTION>';

          #complex dealing with blank date selection where a non-selection also exists
          my $opts_sub = sub {
            my $options = '<option value=""></option>';
            my $this_filt = $self->{'filters'}->[$col]->[ $_[0] ];
            if (!$this_filt && defined($this_filt)) {
              $this_filt = '-1';
            }
            foreach (sort $self->unique_values($acell->get_column(), 1)) {
              my $select = $this_filt eq _blank_uniq($_, 1) ? 'selected' : '';
              $options .= '<option value="' . ($_ =~ /^\d+/ ? $_ : $_ =~ /\S/ ? $_ : '-1') . '" ' . $select . '>' . _date_uniq($_) . '</option>';
            }
            return $options;
          };
          $filter = $date . &$opts_sub(0) . '</SELECT><BR>to<BR>' . $date . &$opts_sub(1) . '</SELECT>';
        }
        elsif ($cell_type eq CHECKBOX) {
          $filter = qq[<select multiple size=4 name="$name">];
          my %select = map { $_ => 1 } @{ $self->{'filters'}->[$col] };
          foreach my $is_checked_label (CHECKED, UNCHECKED) {
            my $selected = exists $select{$is_checked_label} ? 'selected' : '';
            $filter .= qq[<option value="$is_checked_label" $selected>$is_checked_label</option>];
          }

          $filter .= '</select>';
        }
        else {
          if ($cell_type eq AND_OR_SELECT) {
            my $filter_type = $self->filter_type($col);
            $filter .= qq[<input type="radio" name="${name}_ao" value="] . AND() . '"' . ($filter_type eq AND() ? ' CHECKED' : '') . '>ALL (and)&nbsp;';
            $filter .= qq[<input type="radio" name="${name}_ao" value="] . OR()  . '"' . ($filter_type ne AND() ? ' CHECKED' : '') . '>ANY (or)<br>'; #"
          }
          $filter .= qq[<select multiple size=4 name="$name">];
          my %select = map { $_ => 1 } @{ $self->{'filters'}->[$col] };

          foreach my $val (sort { lc($a) cmp lc($b) } $self->unique_values($acell->get_column(), 1)) {
            unless ($val eq IBEX::Report::SUB_TOTAL) {
              my $opt_val = $val =~ /\S/ ? IBEX::Escape::url_escape($val) : '-1';
              my $selected = exists $select{$val} ? 'selected' : '';
              my $display = _blank_uniq($val);
              $filter .= qq[<option value="$opt_val" $selected>$display</option>];
            }
          }

          $filter .= '</select>';
        }
      }
      else {
        $filter = '&nbsp;';
      }
      $filters .= $filter . '</TD>' . "\n";
    }

    $filters .= '</TR>' . "\n";
  }

  return $self->_html_row(\@cells, 'grid_header', 1) . $filters;
}

# Method:  render_html_rows
#
# Purpose: Output the report rows in HTML format
#
# Params:  None
#
# Returns: Resulting scalar
sub render_html_rows {
  my $self = shift;

  my $mod = 0;
  my @out;

  foreach my $arow ($self->_fetch_rows()) {
    push(@out, $self->_html_row($arow, $arow->get_class() || (($mod % 2) ? 'data_row1' : 'data_row0')));
    $mod++;
  }

  return join('', @out);
}

# Method:  render_tab
#
# Purpose: Output the report in tab-delimited format
#
# Params:  0: Boolean flag indicating whether or not eval values should be
#             used for report values
#
# Returns: Resulting scalar
#
# TODO: Combine bulk of render_comma* and render_tab* logic into some kind
#       of _render_delimited routine
sub render_tab {
  my ($self, $use_eval_values) = @_;

  return IBEX::Escape::html_unescape(
    join('',
      $self->render_tab_header(),
      $self->render_tab_rows($use_eval_values, !$use_eval_values),
      $self->render_tab_footers(),
    )
  );
}

# Method:  render_tab_footers
#
# Purpose: Output the report footers in tab-delimited format
#
# Params:  None
#
# Returns: Resulting scalar
sub render_tab_footers {
  my $self = shift;

  my $out;
  $self->_temp_unhide_ibex();
  foreach my $footer ($self->fetch_footer_rows()) {
    my @out;
    foreach my $cell ($footer->get_cells()) {
      push @out, $cell->get_value()
    }
    $out .= (join "\t", @out) . "\n";
  }
  $self->_temp_unhide_ibex(1);

  return $out;
}

# Method:  render_tab_header
#
# Purpose: Output the report header in tab-delimited format
#
# Params:  None
#
# Returns: Resulting scalar
sub render_tab_header {
  my $self = shift;

  $self->_temp_unhide_ibex();
  my @out;
  foreach my $header_cell ($self->get_header()) {
    push @out, _translate_cell_html_tags(TABBED, $header_cell->get_display_value(1));
  }
  my $out = join "\t", @out;
  $out .= "\n" if $out;
  $self->_temp_unhide_ibex(1);

  return $out;
}

# Method:  render_tab_rows
#
# Purpose: Output the report rows in tab-delimited format
#
# Params:  0: Boolean flag indicating whether or not eval values should be
#             used for report values
#
#          1: Boolean flag indicating whether or not an extract is being
#             performed
#
# Returns: Resulting scalar
sub render_tab_rows {
    my( $self, $use_eval_values, $extract ) = @_;

    my $out;
    $self->_temp_unhide_ibex();

    foreach my $row ( $self->_fetch_rows() ) {
        my @out;
        foreach my $cell ( $row->get_cells() ) {
            my $type = $cell->get_type;
            push @out, _translate_cell_html_tags (
              TABBED,
              $use_eval_values && $type ne CHECKBOX && $type ne AND_OR_SELECT
                ? $cell->get_eval_value(1)
                : _clean_for_excel( $cell, $cell->get_display_value( 1, $extract ) )
            );
        }

        $out .= ( join "\t", @out ) . "\n";

        foreach my $drow ( $row->get_display_rows() ) {
            my $clean_row = $self->_extract_data_from_html($drow);
            $clean_row = _translate_cell_html_tags ( TABBED, _strip_html($clean_row) );
            $clean_row =~ s/\n+/\n/g;
            $out .= $clean_row;
        }
    }
    $self->_temp_unhide_ibex(1);

    return $out;
}

# Method:  results_from_current_site
#
# Purpose: Set the value for the flag that specifies whether or not the report
#          contains results from the user's current site.
#
# Params:  0: Boolean flag
#
# Returns: None
sub results_from_current_site {
  my ($self, $flag) = @_;

  $self->{'results_from_current_site'} = $flag;

  return;
}

# Method:  row_count
#
# Purpose: Retrieve the number of rows in the report
#
# Params:  None
#
# Returns: Number of rows in the report
sub row_count {
  my $self = shift;

  $self->_filter_sort_rows();

  return scalar(grep { ref($_) } @{ $self->{'final_rows'} });
}

# Method:  set_base_url
#
# Purpose: Set the base URL for the report
#
# Params:  0: Base URL
#
# Returns: None
sub set_base_url {
  my ($self, $base_url) = @_;

  $self->{'baseurl'} = $base_url;

  return;
}

# Method:  set_column_type
#
# Purpose: Set the column type for a particular column
#
# Params:  0: Column name or number
#          1: Column type constant (use constants from this module)
#
# Returns: None
sub set_column_type {
  my ($self, $col_namnum, $type) = @_;

  my $num;
  eval { $num = $self->column_name_to_number($col_namnum); };
  return undef if $@;

  if (defined($type)) {
    $self->{'col_types_override'}->[$num] = 1;
    $self->_set_column_type($num, $type);
  }

  return;
}

# Method:  set_grid_file
#
# Purpose: Set the path for the grid file for this report
#
# Params:  0: Full path to grid file
#
# Returns: None
sub set_grid_file {
  my ($self, $gridfile) = @_;

  $self->{'file'} = $self->_clean_gridfile($gridfile);

  return;
}

# Method:  set_ibex_column
#
# Purpose: Set the column that will have an input with the patient's ibex number for this report
#
# Params:  0: column position that will have the ibex input
#
# Returns: None
sub set_ibex_column {
  my $self = shift;
  my $ibex_col_pos = shift;

  $self->{'_ibex_cell'} = $ibex_col_pos;
  return;
}

# Method:  set_header
#
# Purpose: Set the names & (optionally) column types for columns in the report.
#
#          The names become the value of the header cells when displaying the
#          header.  A report can only have one header
#
# Params:  0: Reference to the list of columns
#          1: (Optional) reference to the list of column types
#
# Returns: None
sub set_header {
  my ($self, $header_cols, $col_types) = @_;

  return undef if (ref($header_cols) ne ref []);
  return undef if ($col_types && ref($col_types) ne ref []);

  my (@copy_cols, $header_row);
  my $ix = 0;
  $self->{'col_map'} = {};
  for (@{$header_cols}) {
    push(@copy_cols, $_);
    $self->{'col_map'}->{$_} = $ix;
    $ix++;
  }

  # Header already exists, simply reset values
  if ($self->get_header()) {
    $self->{'header'}->[0]->unhide_all();
    $self->{'header'}->[0]->_set_cells(\@copy_cols);
    $header_row = $self->{'header'}->[0];
    foreach(@{$self->{'col_types_override'}}, @{$self->{'col_types'}}) {
      $_ = undef;
    }

  # New header
  } else {
    $header_row = $self->_add_row('header', \@copy_cols, undef, 1);
  }

  if ($col_types) {
    $ix = 0;
    for (@{$col_types}) {
      $self->set_column_type($ix, $col_types->[$ix]);
      $ix++;
    }
  }

  foreach (@{ $self->{'header'}->[0]->{'values'} }) {
    $_->{'name'} = $_->{'value'};
  }

  # Specially handle a column called 'ibex' as a hidden column that gets prepended to first column as a radio button html on html render
  my $ibex;
  eval { $ibex = $self->column_name_to_number('ibex') };
  unless ($@) {
    $self->hide_columns($ibex);
    if (!$col_types->[$ibex]) {
      $self->set_column_type($ibex, CHAR);
    }
  }

  ## set the number of columns to be the width of the header
  $self->_set_column_count($header_row->count);

  return $header_row;
}

# Method:  set_sql
#
# Purpose: Sets the SQL statement used in the report object.
#
# Params:  0: SQL statement
#
# Returns: None
sub set_sql {
  my $self = shift;
  my $sql  = shift;

  $self->{'sql'} = $sql;

  return;
}

# Method:  suppress_controls
#
# Purpose: Tells the render_html_header() routine to NOT print the filter/sort/
#          hide controls for the specified column.  Only applies to HTML
#          rendering
#
# Params:  0: Column name or number
#
# Returns: None
sub suppress_controls {
  my ($self, $col_namnum) = @_;

  my $num;
  eval { $num = $self->column_name_to_number($col_namnum); };
  return 0 if $@;

  $self->{'suppress'}->[$num] = 1;

  return 1;
}

# Method:  unhide_all
#
# Purpose: Set all report columns to be visible
#
# Params:  None
#
# Returns: Calling object
sub unhide_all {
  my $self = shift;

  foreach (@{ $self->{'hide'} }) {
    $_ = undef;
  }

  return $self;
}

# Method:  unhide_columns
#
# Purpose: Set one or more columns to be visible
#
# Params:  0+: Column names (or numbers)
#
# Returns: Calling object
sub unhide_columns {
  my $self = shift;

  return $self->_hide_unhide(undef, @_);
}

# Method:  unique_values
#
# Purpose: Return a list of unique values in any column
#
# Params:  0: Column name or number
#          1: Boolean flag indicating whether or not the eval value of the cell
#             should be used
#
# Returns: A list of unique values
sub unique_values {
  my ($self, $col_namnum, $get_eval_val) = @_;

  my $num;
  eval { $num = $self->column_name_to_number($col_namnum); };
  return '' if $@;

  my %uniq;
  foreach my $row ($self->_fetch_rows(1)) {
    my $cell_val = $get_eval_val ? $row->get_cell($num)->get_eval_value(1) : $row->get_cell($num)->get_display_value();
    $cell_val = [$cell_val] unless ref $cell_val eq ref [];
    @uniq{@{$cell_val}} = ((1) x @{$cell_val});
  }

  return keys %uniq;
}

# Method:  valid_calc
#
# Purpose: Determine whether or not a supplied value is a valid calculation
#          constant from this module
#
# Params:  0: Value to check
#
# Returns: Boolean
sub valid_calc {
  my $calc = shift;

  return VALID_CALCS->{$calc};
}

# Method:  valid_type
#
# Purpose: Determine whether or not a supplied value is a valid column type
#          constant from this module
#
# Params:  0: Value to check
#
# Returns: Boolean
sub valid_type {
  my $type = shift;

  return VALID_TYPES->{$type};
}

# Method:  write_to_file
#
# Purpose: Using Storable, write the Report object to a file on the disk
#
# Params:  0: Optional filename where Report should be stored.  If not
#             provided, the current grid file for the Report is used
#
# Returns: The result of the Storable::store call
sub write_to_file {
  my ($self, $filename) = @_;

  $filename ||= $self->get_grid_file();
  $filename = $self->_clean_gridfile($filename);

  return Storable::store($_[0], $filename);
}

#
# Start of private methods
#

# Method:  _add_row
#
# Purpose: Add a row to the report
#
# Params:  0: Type of row (header, footer, etc.)
#          1: Reference to a list of cell values
#          2: Flag indicating whether or not the row is a footer
#          3: Flag indicating whether or not the row is a header
#
# Returns: New IBEX::Report::Row object
sub _add_row {
  my ($self, $store, $rvalues, $is_footer, $is_header, $is_hidden) = @_;

  foreach (@{$rvalues}) {
    $_ = _clean_value($_);
  }

  my $row = IBEX::Report::Row->new({'cell_types'   => $self->{'col_types'},
                                    'hidden_cells' => $self->{'hide'},
                                    'is_footer'    => $is_footer,
                                    'header'       => $is_header ? undef : $self->{'header'}->[0],
                                    'final_rows'   => $is_footer ? $self->{'final_rows'} : undef,
                                    'is_hidden'    => $is_hidden,
                                    'cell_values'  => $rvalues,
                                    'join_string'  => $self->{'join_string'},
                                   }
                                  );



  push @{ $self->{$store} }, $row;
  push @{ $self->{'final_rows'} }, $row unless ($is_header || $is_footer);

  return $row;
}

# Method:  _age_in_range
#
# Purpose: Determine whether or not a provided age is within the valid range
#          of ages
#
# Params:  0: Age value
#
# Returns: Boolean
sub _age_in_range {
  my $age = shift;

  return ($age < 1 || $age > 140) ? 0 : 1;
}


# Method:  _apply_query_string
#
# Purpose: Take a query string and manipulate the report appropriately, based
#          on key=value pairs in the query string
#
# Params:  0: Query string
#
# Returns: Boolean indicating whether or not the query string affected the
#          report
sub _apply_query_string {
  my ($self, $query_string) = @_;

  my ($clear, $sort, $filter, %filt, @filt_type, $hide);
  foreach (IBEX::Utils::parse_params($query_string)) {
    my $nam = $_->{'name'};
    my $val = $_->{'val'};

    if ($nam eq 'ig_sf') {
      if ($val eq '1') {
        $self->{'show_filters'} = 1;
      } elsif ($val eq '0') {
        $clear = 1;
      }
    } elsif ($nam eq 'ig_s') {
      $sort++;
      $self->add_sort($val);
    } elsif ($nam eq 'ig_h') {
      $hide = 0;
      $self->hide_columns($val);
    } elsif (substr($nam, 0, 4) eq 'ig_f') {
      $filter++;
      my $col = substr($nam, 4);
      if ($nam =~ /_ao$/) {
        $col =~ s/_ao$//;
        $filt_type[$col] = $val;
      } else {
        push @{$filt{$col}}, $val;
      }
    }
  }

  if ($clear && ($sort || $filter || $hide)) {
    $clear = 0;
  }

  if ($clear) {
    my $old = $self->has_filters() || $self->has_sorts();
    $self->remove_all_filters();
    $self->remove_all_sorts();
    $self->unhide_all();

    # Close filters if there were previously, trying to be intelligent and
    # show filters when I think user might want them and not when they might
    # not
    unless ($old) {
      $self->{'show_filters'} = 0;
    }
  }
  elsif ($filter) {
    $self->remove_all_filters();
    $self->{'filter_types'} = \@filt_type;
    foreach my $afilt (keys %filt) {
      unless (grep { length($_) == 0 } @{$filt{$afilt}}) {
        my @filters;
        foreach (@{$filt{$afilt}}) {
          push @filters, $_ eq '-1' ? '' : IBEX::Escape::url_unescape($_);
        }
        $self->add_filter($afilt, @filters);
      }
    }
  }

  return $filter || $sort || $clear;
}

# Method:  _base_link
#
# Purpose: Append to the base link for a cell
#
# Params:  0: Base link
#          1: Value to append
#
# Returns: Modified base link
sub _base_link {
  my ($base, $add) = @_;

  if (index($base, '?') > -1) {
    $base .= '&' . $add;
  } else {
    $base .= '?' . $add;
  }

  return $base;
}

# Method:  _blank_uniq
#
# Purpose: Do something with blank values and unique values...
#
# Params:  0: Value
#          1: Doesn't appear to be used
#
# Returns: Modified value
#
# TODO: Figure out what this does
sub _blank_uniq {
  if (length($_[0]) == 0) {
    return ($_[1]) ? '-1' : '... blank ...';
  } elsif ($_[0] eq IBEX::Report::SUB_TOTAL) {
    return IBEX::Report::SUB_TOTAL;
  } else {
    return $_[0];
  }
}

# Method:  _clean_for_excel
#
# Purpose: Make sure all HH:MM columns have hours included
#
# Params:  0: HH::MM cell value
#
# Returns: New cell value
#
# TODO: Make extracts use Excel XML so we can define cell types when extracting
#       and make our lives much easier
sub _clean_for_excel {
  my ($self, $retval) = @_;

  if ($self->get_type() eq HHMM) {
    $retval =~ tr/ //d;
    unless ($retval =~ /^\d+:/) {
      $retval = '0' . $retval;
    }
  }

  return $retval;
}

# Method:  _clean_gridfile
#
# Purpose: Remove anything that's not a word character or a '.' from the grid
#          file name, to eliminate characters that will blow up Storable.
#          Like '?'.
#
# Params:  0: Grid file name
#
# Returns: Modified grid file name
sub _clean_gridfile {
  my ($self, $gridfile) = @_;

  my @grid_parts = split(/$IBEX::DIR+/, $gridfile);
  $grid_parts[-1] =~ tr/A-Za-z0-9_. /_/c;
  $gridfile = join($IBEX::DIR, @grid_parts);

  return $gridfile;
}

# Method: _clean_value
#
# Purpose: Clean up values for the report
#
# Params:  0: Value
#
# Returns: Cleaned-up value
sub _clean_value {
  my $value = shift;

  if (ref $value eq ref []) {
    foreach (@{$value}) {
      $_ = _clean_value($_);
    }
  }
  elsif (ref $value eq ref {}) {
    foreach my $key (keys %{$value}) {
      $value->{$key} = _clean_value($value->{$key});
    }
  }
  else {
    $value = _value_escape($value);
  }

  return $value;
}

# Method:  _date_uniq
#
# Purpose: Not entirely sure
#
# Params:  0: Value
#          1: Dunno
#
# Returns: Value
sub _date_uniq {

  # Second parameter doesn't appear to ever be sent to this subroutine.
  my ($date, $param2) = @_;
  if (length($date)) {
    return ($date !~ /^\d+$/) ? $date : IBEX::Time::date2str($date, undef, (length($date) == 14));
  } else {
    return _blank_uniq($date, $param2);
  }
}

# Method:  _default_to_zero
#
# Purpose: Set an undefined or false value to '0'
#
# Params:  0: Value
#
# Returns: None
sub _default_to_zero {
  my $val = shift;
  $val ||= 0;

  return $val;
}

# Method:  _eval_type
#
# Purpose: Automatically infer the specified value's data type
#
# Params:  0: Value
#          1: Column type
#
# Returns: Data type
sub _eval_type {
  my ($self, $val, $current_col_type) = @_;

  my $start = 0;
  if ($current_col_type eq CHAR) {
    return (CHAR);
  } elsif ($current_col_type eq AND_OR_SELECT) {
    return (AND_OR_SELECT);
  } elsif ($current_col_type) {
    for (my $scol = 0; $scol < @{ PRECEDENCE() }; $scol++) {
      if (PRECEDENCE->[$scol]->[0] eq $current_col_type) {
        $start = $scol;
        last;
      }
    }
  }

  foreach my $col ($start .. $#{ PRECEDENCE() }) {
    my $code = PRECEDENCE->[$col]->[1];
    my $test = $self->$code($val);
    return $test if $test;
  }

  return CHAR;
}

# Method:  _eval_types
#
# Purpose: Automatically infer and set the specified column's data type
#
# Params:  0: Reference to a list of values in the column
#
# Returns: None
sub _eval_types {
  my ($self, $rvals) = @_;

  for (my $ix = 0; $ix < @{$rvals}; $ix++) {

    # Handle blanks specially, all types allow blanks... so don't change
    # what is already set for the column
    next unless (length($rvals->[$ix]) > 0);

    my $col_type = $self->{'col_types'}->[$ix];
    my $type = $self->_eval_type($rvals->[$ix], $col_type);

   my $r = $self->_internal_set_column_type($ix, $type) if $col_type ne $type;
  }

  return;
}

# Method:  _extract_data_from_html
#
# Purpose: Takes a row and extracts named information embedded in the HTML of
#          cells in the row.
#
# Params:  0: Report row
#          1: Flag for Excel
#
# Returns: string if not doing Excel extract or array ref if doing Excel extract
sub _extract_data_from_html {
  my( $self, $drow, $excel ) = @_;

  my @row = split /<\s*br\s*>/i, $drow;
  my $clean_row = $excel ? [] : undef;
  foreach my $row_val (@row) {
    $row_val = IBEX::Report::Cell::strip_html($row_val);

    if ($excel) {
      push @{$clean_row}, $row_val;
    } else {
      $clean_row .= "$row_val\n";
    }
  }

  return $clean_row;
}

# Method:  _fetch_rows
#
# Purpose: Retrieve a list of all rows, unfiltered and sorted, in the report
#
# Params:  0: Boolean flag for whether or not all rows should be returned.
#             Default is to return only the rows available after filters
#             have been applied.
#
# Returns: List of rows
sub _fetch_rows {
  my ($self, $get_all) = @_;

  if ($get_all) {
    return @{ $self->{'rows'} };
  } else {
    $self->_filter_sort_rows();
    return grep { ref $_ } @{ $self->{'final_rows'} };
  }
}

# Method:  _filter_row
#
# Purpose: Perform filtering on the report
#
# Params:  0: Row
#
# Returns: Boolean flag indicating whether or not the row meets the filter criteria
sub _filter_row {
  my ($self, $row) = @_;

  my $ret = 1;

  for (my $afilter = 0; $afilter < @{ $self->{'filters'} }; $afilter++) {
    my $this_filter = $self->{'filters'}->[$afilter];

    ## don't try applying filters on hidden columns
    next if !defined $this_filter ||
            !@{$this_filter} ||
            $self->{'hide'}->[$afilter];

    my $type = $self->get_column_type($afilter);
    my $cell = $row->get_cell($afilter);
    my $val  = $cell->get_eval_value();
    if ($type eq AND_OR_SELECT) {
      $ret = 0;
      my %cell_vals = map { $_ => 1 } @{$val};
      my $filter_type = $self->filter_type($afilter);
      my $needs_matches = ($filter_type eq AND()) ? scalar(@{$this_filter}) : 1;
      my $found_matches = 0;
      my %seen;
      foreach(@{$this_filter}) {
        $found_matches++ if (exists $cell_vals{$_} && !$seen{$_}++);
        if ($found_matches == $needs_matches) {
          $ret = 1;
          last;
        }
      }
    } elsif (!$type || $type eq CHAR) {
      $ret = grep { $val eq $_ } @{$this_filter};
    } elsif ($type eq DATE) {
      my ($low, $high) = _swap_date(@{$this_filter});
      $val = 0 if ($val =~ /\D/);
      $ret = ($val ge $low && $val le $high);
    } elsif ($type eq AGE) {
      my ($low, $high) = _swap_num(IBEX::Report::Cell::age_convert(int($this_filter->[0]) . $this_filter->[1]), IBEX::Report::Cell::age_convert(int($this_filter->[2]) . $this_filter->[3]));
      $ret = ($val >= $low && $val <= $high);
    } elsif ($type eq CHECKBOX) {
      $val = $cell->get_value();
      my $checked = ref $val eq ref {} ? $val->{'checked'} : $val;
      $ret = (($checked && grep { $_ eq CHECKED } @{$this_filter}) || (!$checked && grep { $_ eq UNCHECKED } @{$this_filter}));
    }
    else {
      my ($low, $high) = _swap_num(@{$this_filter});
      $ret = ($val >= $low && $val <= $high);
    }
    unless ($ret) {
      return 0;
    }
  }

  return $ret;
}

# Method:  _filter_sort_rows
#
# Purpose: Filter and sort report rows
#
# Params:  None
#
# Returns: None
sub _filter_sort_rows {
  my $self = shift;

  return if grep { ref $_ } @{$self->{'final_rows'}};

  my @filtered;
  if ($self->has_filters()) {
    @filtered = grep { _filter_row($self, $_) } @{ $self->{'rows'} };
    ## if we get a filtered row, the footers need to be cleared so new values are used
    foreach ($self->fetch_footer_rows()) {
      $_->reset_calculated();
    }
  }
  else {
    @filtered = @{ $self->{'rows'} };
  }

  $self->_reset_final_rows();
  my @final_rows = ($self->has_sorts() && scalar(@filtered) > 1) ?
                              sort { _sort_rows($self) } @filtered :
                              @filtered;
  my $i = 0;
  foreach(@final_rows) {
    $self->{'final_rows'}->[$i] = $_;
    $i++;
  }

  return;
}

# Method:  _get_url_param
#
# Purpose: Parse parameters out of a URL
#
# Params:  URL
#
# Returns: In list context, a list of name=value pairs from the query string.
#          In scalar context, the query string
#
# TODO: Can this be replaced with a routine in IBEX::Utils?
sub _get_url_param {
  my ($url) = @_;
  my $out;
  my $question = index($url, '?');
  $out = ($question > -1) ? substr($url, $question + 1) : $url;

  if (wantarray()) {
    my @out;
    foreach my $p (split(/\&/, $out)) {
      my ($name, $value) = split(/=/, $p, 2);
      push @out, {'name'  => IBEX::Escape::url_unescape($name),
                  'value' => IBEX::Escape::url_unescape($value)
                 };
    }
    return @out;
  }
  else {
    return $out;
  }
}

# Method:  _hide_unhide
#
# Purpose: Hide or unhide a column
#
# Params:  0:  Boolean flag for whether or not the column(s) should be hidden
#          1+: List of column names (or numbers) to hide or unhide
#
# Returns: Calling object
sub _hide_unhide {
  my ($self, $hide_val, @col_namnum) = @_;

  foreach (@col_namnum) {
    my $num;
    eval { $num = $self->column_name_to_number($_); };
    next if $@;
    $self->{'hide'}->[$num] = $hide_val;
  }

  foreach (@{$self->{'rows'}}) {
    $_->reset_calculated();
  }

  $self->_set_column_count($self->{'header'}->[0]->count);

  return $self;
}

# Method:  _html_row
#
# Purpose: Generate an HTML representation of a single row
#
# Params:  0: Row
#          1: Class attribute for row
#          2: Boolean flag indicating whether or not the row is the header row
#
# Returns: HTML scalar
sub _html_row {
  my ($self, $row, $row_class, $is_header) = @_;
  my $row_tag   = ($is_header) ? 'H' : 'D';

  my (@cells, @display_rows);
  my $gridfile = $self->get_grid_file_name();

  if ($is_header) {
    @cells = @{$row};
  } else {
    @cells        = $row->get_cells();
    @display_rows = $row->get_display_rows();
  }

  my $row_start = '<TR CLASS="' . $row_class . '"';
  if (ref $row eq 'IBEX::Report::Row') {
    my @cell_list = $row->get_cells(1);
    my $start = 0;
    my $end   = @cell_list;
    if ($self->{'_searched_cells'}) {
      if (defined $self->{'_ibex_cell'}) {
        $start = $self->{'_ibex_cell'};
        $end   = $self->{'_ibex_cell'} + 1;
      } else {
        $start = 0;
        $end   = 0;
      }
    }
    $self->{'_searched_cells'} = 1;
    for(my $i=$start; $i<$end; $i++) {
      my $ibex_cell_content = $cell_list[$i]->get_html_prefix();
      if ($ibex_cell_content =~ /NAME\s*=\s*['"]?ibex['"]?/i && $ibex_cell_content =~ /VALUE\s*=\s*['"]?(\d{14})['"]?/i) {
        $row_start .= ' id="tr_' . $1 . '"' if ($ibex_cell_content !~ /TYPE\s*=\s*['"]?hidden['"]?/i);
        $self->{'_ibex_cell'} = $i;
        last;
      }
    }
  }
  $row_start .= '>';

  my $hrow = $row_start;
  my $count = 0;
  my $column_count = $self->column_count;
  foreach my $acell (@cells) {
    $count++;

    if ($is_header) {
      $acell->set_type(CHAR);
    }

    my $cell_type = $acell->get_type();
    my $default_class = CLASSES->{$cell_type} || 'grid';

    my $cell = '<T' . $row_tag . ' CLASS="' . ($acell->get_html_class() || $default_class) . '"';

    $cell .= ' VALIGN="BOTTOM"' if $is_header;
    if ($acell->get_description() =~ /\S/) {
      $cell .= ' TITLE="' . $acell->get_description() . '"'
    }
    $cell .= '>';

    if ($is_header && $acell->{'pre_filter_icon'}) {
      $cell .= $acell->{'pre_filter_icon'};
    }
    $cell .= $acell->get_html_prefix();

    my $href = $acell->get_html_href();
    my $cval = $acell->get_display_value();
    if ($href) {
      $cell .= '<A HREF="' . $href . '">' . $cval . '</A>';
    } else {
      $cell .= $cval;
    }

    ## Let's set the values needed for headers!
    if ($is_header) {
      if ($acell->{'postfix'}) {
        $cell .= ' ' . $acell->{'postfix'};
      }

      my $col_type = $self->{'col_types'}->[$count - 1];

      if (GRAPHABLE_COLUMNS->{$col_type}) {
        $cell .= '<BR><A TITLE="Graph column data, as appropriate" HREF="#" onClick="show_graph(\'' . $gridfile . '\',' . $acell->get_column() . ');"><IMG SRC=rmi/images/small-chart.gif BORDER=0></A>';
      }

      if ($col_type eq CHECKBOX) {
        my $cbx_name = make_checkbox_name($acell->get_name());
        my $cbx_id = $cbx_name . '_hdr';
        $cell .= qq[<br><input type="checkbox" id="$cbx_id" onclick="selectCheckboxes(this, '$cbx_name')">];
      }
    }

    $cell .= '</T' . $row_tag . '>';
    $hrow .= $cell;
  }


  if ($count < $column_count) {
    my $blank = '<T' . $row_tag . ' CLASS="grid"></T' . $row_tag . '>';
    $hrow .= ($blank) x ($column_count - $count);
  }

  $hrow .= '</TR>' . "\n";
  foreach my $arow (@display_rows) {
    $hrow .= $row_start . '<T' . $row_tag . ' CLASS="grid" COLSPAN="' . ($column_count + 1) . '">' . $arow . '</T' . $row_tag . '>';
  }

  return $hrow;
}

# Method:  _internal_set_column_type
#
# Purpose: Only sets the column type IF a call to set_column_type has not
#          already been made for the column. This allows an external
#          implementation to override the internal column type matching
#          system (_eval_column_types)
#
# Params:  0: Column name or number
#          1: Column type (use constants from this module)
#
# Returns: Result of _set_column_type, or undef
sub _internal_set_column_type {
  my ($self, $col_namnum, $type) = @_;

  my $num;
  eval { $num = $self->column_name_to_number($col_namnum); };
  return undef if $@;

  unless ($self->{'col_types_override'}->[$num]) {
    return $self->_set_column_type($num, $type);
  }

  return undef;
}

# Method:  _reset_final_rows
#
# Purpose: Clear out all rows stored in final_rows, which represent
#          the rows displayed to the user after filtering/sorting.
#
# Params:  None
#
# Returns: None
sub _reset_final_rows {
  my $self = shift;

  $_ = undef foreach(@{$self->{'final_rows'}});

  return;
}

# Method:  _set_column_count
#
# Purpose: Set the total number of columns the report should have
#
# Params:  0: The number of columns the report should have
#
# Returns: None
sub _set_column_count {
  my ($self, $column_count) = @_;

  $self->{'column_count'} = $column_count;

  return;
}

# Method:  _set_column_type
#
# Purpose: Unconditionally set the type of a particular column
#
# Params:  0: Column number
#          1: Column type (use constants from this module)
#
# Returns: Result of _set_column_type, or undef
sub _set_column_type {
  my ($self, $col_num, $type) = @_;

  $type = CHAR unless valid_type($type);
  $self->{'col_types'}->[$col_num] = $type;

  return;
}

# Method:  _sort_rows
#
# Purpose: Perform sorting on the report
#
# Params:  None
#
# Returns: Result of comparison needed for sorting rows
sub _sort_rows {
  my $self = shift;

  my $ret = 0;
  foreach my $asort (@{ $self->{'sorts'} }) {
    if (!$asort ||
        !defined($asort) ||
        ref($asort) ne ref [] ||
        scalar(@{$asort}) == 0) {
      next;
    }

    my $one = $a;
    my $two = $b;
    if ($asort->[1] == 2) {
      $one = $b;
      $two = $a;
    }
    my $type = $self->get_column_type($asort->[0]);
    $one = $one->get_cell($asort->[0])->get_eval_value();
    $two = $two->get_cell($asort->[0])->get_eval_value();
    if (!$type || $type eq CHAR || $type eq DATE || ($type eq CHECKBOX && ref $one ne ref {})) {
      $ret = (lc($one) cmp lc($two));
    }
    elsif ($type eq AND_OR_SELECT) {
      $ret = lc join(', ', @{$one}) cmp lc join(', ', @{$two});
    }
    elsif ($type eq CHECKBOX) {
      $ret = $one->{'checked'} <=> $two->{'checked'};
    }
    else {
      ## Doing a numeric sort, and we want blanks before zeroes
      if ($one !~ /\S/) {
        $ret = $two =~ /\S/ ? -1 : 0;
      }
      elsif ($two !~ /\S/) {
        $ret = 1;
      }
      else {
        $ret = ($one <=> $two);
      }
    }
    last if $ret;
  }

  return $ret;
}

# Method:  _strip_html
#
# Purpose: Strip certain HTML elements from a provided value
#
# Params:  0: Value
#
# Returns: Resulting value
sub _strip_html {
  my $value = shift;
  $value =~ s/<\/?(?:span|div).*?>//gi;
  $value =~ s/<\/?br>//gi;
  $value =~ s/<\/?b>/, /gi;

  return IBEX::Escape::html_unescape($value);
}

# Method:  _swap_char
#
# Purpose: For sorting of non-numerics, ensure a low value comes before a
#          high value in a filter
#
# Params:  0: Value 1
#          1: Value 2
#
# Returns: Reordered values
sub _swap_char {
  my ($one, $two) = @_;

  if ($one gt $two) {
    return ($two, $one);
  } else {
    return ($one, $two);
  }
}

# Method:  _swap_date
#
# Purpose: For sorting of dates, ensure a low value comes before a
#          high value in a filter.  This also accounts for having
#          only a year or a year and a month.
#
# Params:  0: Value 1
#          1: Value 2
#
# Returns: Reordered values
sub _swap_date {
  my ($one, $two) = @_;

  $one =~ s/0{8}(?:00)?$//;
  $two =~ s/0{8}(?:00)?$//;

  $one = 0 if ($one =~ /\D/);
  $two = 0 if ($two =~ /\D/);

  if ($one lt $two) {
    return ($one, $two);
  }
  else {
    my $new_two = $two . ('9' x (14 - length $two));
    if ($one lt $new_two) {
      return ($one, $new_two);
    }
    else {
      my $new_one = $one . ('9' x (14 - length $one));
      return ($two, $new_one);
    }
  }
}

# Method:  _swap_num
#
# Purpose: For sorting of numerics, ensure a low value comes before a
#          high value in a filter
#
# Params:  0: Value 1
#          1: Value 2
#
# Returns: Reordered values
sub _swap_num {
  my ($one, $two) = @_;

  if ($one > $two) {
    return ($two, $one);
  } else {
    return ($one, $two);
  }
}

# Method:  _temp_unhide_ibex
#
# Purpose: For certain render formats, temporarily unhide the column named
#          'ibex'.
#
# Params:  0: Boolean flag indicating whether or not a rehide of the column
#             should be performed
#
# Returns: Calling object
sub _temp_unhide_ibex {
  my ($self, $rehide) = @_;

  my $ibex;
  eval { $ibex = $self->column_name_to_number('ibex'); };
  unless ($@) {
    return
      $rehide ? $self->hide_columns($ibex) :
                $self->unhide_columns($ibex);
  }
}

# Method:  _translate_cell_html_tags
#
# Purpose: HTML may exist within a cell.
# Translate the HTML tags to generate a usable string
#
# Params:  0: The cell text
#
# Returns: The translated cell text
sub _translate_cell_html_tags {

  my ( $type, $line ) = @_;
  $line =~ s[</??TABLE>][]gi;
  $line =~ s[</TR>\s*<TR[^>]*>][<BR>]gi if $type eq EXCEL; # force new line between rows
  $line =~ s[</TR>\s*<TR[^>]*>][ | ]gi if $type ne EXCEL; # new lines will break text output for use.
  $line =~ s[</??TR[^>]*>][ ]gi;
  $line =~ s[</TD>\s*<TD>][ - ]gi;
  $line =~ s[</??TD>][]gi;
  $line =~ s[\s*<BR>\s*][\n]gi if $type eq EXCEL; # for supplied breaks and between rows.
  $line =~ s[\s*<BR>\s*][|]gi if $type ne EXCEL; # for supplied breaks and between rows.
  $line =~ s[^\s*][];
  $line =~ s[\n\s*][\n]gi;

  return $line;
}

# Method:  _txt
#
# Purpose: Make an HTML text box input
#
# Params:  0: Input name
#          1: Input size
#          2: Input maxlength
#          3: Input value
#
# Returns: HTML input scalar
sub _txt {
  my ($name, $size, $maxlength, $value) = @_;

  $size = ($size) ? ' SIZE="' . $size . '" ' : '';
  $maxlength = ' MAXLENGTH="' . $maxlength . '" ' if $maxlength;

  return '<INPUT TYPE="TEXT" VALUE="' . $value . '" NAME="' . $name . '" ' . $maxlength . $size . '>';
}

# Method:  _value_escape
#
# Purpose: Escape values by removing certain characters and replacing others
#
# Params:  0: Value
#
# Returns: Escaped value
sub _value_escape {
  my $value = shift;

  $value =~ tr/\t\n//d;
  $value =~ s/^\s+//;
  $value =~ s/\s+$//;
  $value =~ s/\&nbsp;//gi;

  return $value;
}


## Non-object-oriented routines.
##
## TODO: Make them use OO
our $dropdown_value;
our $javascript_check = '(place && !/\\S/.test(e)) || ';

sub enter_and_display_dropdowns {
  my $grid = shift;
  my $org = shift;

  my $GRD = IBEX::Permission->new($grid);
  my $org_opts = IBEX::OrgOptions->new($org->{'opts'});
  my $gotmd = $org_opts->get_option(IBEX::OrgOptions::ADV_ADM_MD_CHART()) eq IBEX::OrgOptions::YES();
  my $gotrn = $org_opts->get_option(IBEX::OrgOptions::ADV_ADM_RN_CHART()) eq IBEX::OrgOptions::YES();
  my $fullpc = $org_opts->get_option(IBEX::OrgOptions::PULSECHECK_LITE()) ne IBEX::OrgOptions::YES();;

  if ( $GRD->is_at_least_read(IBEX::Permission::PHYSICIAN_CHART()) ||
       $GRD->is_at_least_read(IBEX::Permission::NURSE_CHART()) ||
       $GRD->is_at_least_read(IBEX::Permission::TRIAGE()) ) {
    $dropdown_value = 'e';

    print q[<INPUT TYPE="SUBMIT" VALUE="Enter:" NAME=document onclick="return checkDrop('doc', 'Enter');">],"\n";
    print '<SELECT NAME=doc onChange="goThere(\'document\',this.form);">',"\n";
    print '<OPTION VALUE="" SELECTED> </OPTION>', "\n";
    if ($gotmd) {
      _add_dropdown_option($GRD, IBEX::Permission::PHYSICIAN_CHART(), 'chart', 'Physician Chart', 'w' );
    }
    if ($gotrn) {
      _add_dropdown_option($GRD, IBEX::Permission::NURSE_CHART(), 'rn', 'Nurse Chart', 'w' );
    }
    _add_dropdown_option($GRD, IBEX::Permission::CARE_COORD_REQUEST(), 'cc_req', 'Care Coordinator Request', 'w' );
    my $admission_request_setting = $org_opts->get_option(IBEX::OrgOptions::ADMISSION_REQ());
    if ($admission_request_setting eq IBEX::OrgOptions::CORE() || $admission_request_setting eq IBEX::OrgOptions::CORE_INTERFACE()) {
      _add_dropdown_option($GRD, IBEX::Permission::ADMISSION_REQUEST(), 'adm', 'Admission Request', 'x' );
    }
    if ( $org->{'gotrx'} eq 'Y' || $org->{'gotmeds'} eq 'Y' ) {
      _add_dropdown_option($GRD, IBEX::Permission::ALLERGIES(), 'alg', 'Allergies', 'x' );
    }
    if ( $org->{'gotmeds'} eq 'Y' ) {
      _add_dropdown_option($GRD, IBEX::Permission::CHANGE_PATIENT(), 'curmeds', 'Current Medications', 'x' );
    }
    if ( $fullpc ) {
      _add_dropdown_option($GRD, IBEX::Permission::CHART_ARCHIVE(), 'chg_req', 'Change Request', 'w' );
      _add_dropdown_option($GRD, IBEX::Permission::CHARGE_RPTS(), 'chrgs', 'Charges',      'x' );
      _add_dropdown_option($GRD, IBEX::Permission::CHART_CODING(), 'cpt',   'Chart Coding', 'x' );
      _add_dropdown_option($GRD, IBEX::Permission::FINAL_DIAGNOSIS(), 'final', 'Final Diagnosis', 'w' );
    }
    if ($gotrn) {
      _add_dropdown_option($GRD, IBEX::Permission::FLOWSHEET(), 'as', 'Flowsheet', 'x' );
    }
    if ( $fullpc ) {
      _add_dropdown_option($GRD, IBEX::Permission::FORMS(), 'forms', 'Forms', 'w' );
      unless ($org_opts->get_option(IBEX::OrgOptions::GREETER_PAGE_SORT()) eq IBEX::OrgOptions::NO()) {
        _add_dropdown_option($GRD, IBEX::Permission::GREET(), 'greet', 'Greet', 'w' );
      }
      unless ($org_opts->get_option(IBEX::OrgOptions::CALL_IN_SORT()) eq IBEX::OrgOptions::NO()) {
        _add_dropdown_option($GRD, IBEX::Permission::CALL_IN(), 'callin', 'Call In', 'w' );
      }
    }
    if ( $org->{'scanroot'} =~ /\S/ ) {
      _add_dropdown_option($GRD, IBEX::Permission::IMAGING(), 'scan', 'Imaging', 'x' );
    }
    if ( $fullpc ) {
      _add_dropdown_option($GRD, IBEX::Permission::INSTRUCTIONS(), 'inst', 'Instructions', 'x' );
    }
    if ($gotmd) {
      _add_dropdown_option($GRD, IBEX::Permission::PHYSICIAN_CHART(), 'lab', 'Lab', 'w' );
    }
    if ( $org->{'gotmeds'} eq 'Y' ) {
      _add_dropdown_option($GRD, IBEX::Permission::MED_RECONCILIATION(), 'medrec', 'Medication Reconciliation', 'x' );
      _add_dropdown_option($GRD, IBEX::Permission::MEDICATION_SVC(),  'medord', 'Medication Services',       'w' );
    }
    if ( $fullpc ) {
      _add_dropdown_option($GRD, IBEX::Permission::ORDERS(), 'task', 'My Tasks', 'w' );
    }
    if ($gotrn) {
      _add_dropdown_option($GRD, IBEX::Permission::NURSE_CHART(), 'nn', 'Nursing Notes', 'w' );
    }
    if ( $fullpc ) {
      _add_dropdown_option($GRD, IBEX::Permission::ORDERS(), 'ord', 'Orders', 'w' );
    }
    _add_dropdown_option($GRD, IBEX::Permission::UPDATE_ARCHIVE(), 'change', 'Patient Data', 'w' );
    if ( $fullpc ) {
      _add_dropdown_option($GRD, IBEX::Permission::PATIENT_DOCUMENTS(), 'dsign',    'Patient Documents', 'x' );
      _add_dropdown_option($GRD, IBEX::Permission::PATIENT_NOTES(), 'comments', 'Patient Note',      'x' );
    }
    if ($gotmd) {
      _add_dropdown_option($GRD, IBEX::Permission::PHYSICIAN_CHART(), 'cor', 'Physician Notes', 'w' );
    }
    if ( $org->{'gotrx'} eq 'Y' ) {
      _add_dropdown_option($GRD, IBEX::Permission::PRESCRIPTIONS(), 'rx', 'Prescriptions', 'w' );
    }
    if ($org_opts->get_option(IBEX::OrgOptions::PROBLEM_LIST()) eq IBEX::OrgOptions::YES()) {
      _add_dropdown_option($GRD, IBEX::Permission::PROBLEM_LIST(), 'problemlist', 'Problem List', 'x' );
    }
    _add_dropdown_option($GRD, IBEX::Permission::TRIAGE(), '24hour', 'Readmit', 'w' );
    if ($org_opts->get_option(IBEX::OrgOptions::TWO_STEP_TRIAGE()) eq IBEX::OrgOptions::YES()) {
      _add_dropdown_option($GRD, IBEX::Permission::TRIAGE(), 'readmit2', 'Triage Step 1', 'w' );
    }
    _add_dropdown_option($GRD, IBEX::Permission::TRIAGE(), 'readmit', 'Triage', 'w' );
    if ($gotmd) {
      _add_dropdown_option($GRD, IBEX::Permission::PHYSICIAN_CHART(), 'xray', 'X-Ray', 'w' );
    }
    print '</SELECT>', "\n";
  }

  my $sel = '';
  if ( $GRD->is_at_least_read(IBEX::Permission::PHYSICIAN_CHART()) ||
       $GRD->is_at_least_read(IBEX::Permission::NURSE_CHART()) ||
       $GRD->is_at_least_read(IBEX::Permission::VISIT_HISTORY()) ) {
    $dropdown_value = 'd';
    print q[<INPUT TYPE="SUBMIT" VALUE="Display:" NAME="display" onclick="return checkDrop('dis', 'Display');">], "\n";
    print '<SELECT NAME=dis onChange="goThere(\'display\',this.form);">',"\n";
    print '<OPTION VALUE="" SELECTED> </OPTION>', "\n";
    if ($gotmd) {
      _add_dropdown_option($GRD, IBEX::Permission::PHYSICIAN_CHART(), 'files', 'Physician Chart', 'x' );
    }
    if ($gotrn) {
      _add_dropdown_option($GRD, IBEX::Permission::NURSE_CHART(), 'nurse', 'Nurse Chart', 'x' );
    }
    if ($gotmd && $GRD->is_at_least_read(IBEX::Permission::PHYSICIAN_CHART())) {
      _add_dropdown_option($GRD, IBEX::Permission::PHYSICIAN_CHART(), 'vsum', 'Print Summary', 'x' );
    } elsif ($gotrn) {
      _add_dropdown_option($GRD, IBEX::Permission::NURSE_CHART(), 'vsum', 'Print Summary', 'x' );
    }
    if ( $fullpc ) {
      _add_dropdown_option($GRD, IBEX::Permission::ORDERS(), 'results', 'Results', 'x' );
    }
    _add_dropdown_option($GRD, IBEX::Permission::VISIT_HISTORY(), 'visits', 'Visit History', 'x' );
    if ( $IBEX::AUTH::GLPAGE eq 'ibex76' ) {
      $sel = ' visit';
      _add_dropdown_option($GRD, IBEX::Permission::VISIT_HISTORY(), 'visitl', 'Visit Detail', 'x', 1 );
    } else {
      _add_dropdown_option($GRD, IBEX::Permission::VISIT_HISTORY(), 'visitl', 'Visit Detail', 'x' );
    }
    if ($org_opts->get_option(IBEX::OrgOptions::LOG_CHART_VIEWS()) eq IBEX::OrgOptions::YES()) {
      _add_dropdown_option($GRD, IBEX::Permission::AUDIT_CHART_VIEWS(), 'vues', 'Audit Chart Views', 'x' );
    }
    print '</SELECT>', "\n";
  }

  $javascript_check = substr( $javascript_check, 0, -4 );

  print <<EOF;
<script type="text/javascript">
var tf="";
function goThere(place, tele) {
  tf=tele.name;
  var dfe=document.forms[tf].elements;

  if((_optionChosen(dfe['doc']) || _optionChosen(dfe['dis'])) && CheckPatient(place)) {
    document.getElementById("lastField").name=place;
    document.forms[tf].submit();
  }
}

function checkDrop(dropdown, subname) {
  if(tf=="") {
    tf="forma";
  }

  var dfe=document.forms[tf].elements;
  if (dfe[dropdown]) {
    if(!_optionChosen(dfe[dropdown])) {
      alert('Please select an option from the ' + subname + ' dropdown.');
      return false;
    }
  }
}

function CheckPatient(place) {
  if(tf=="") {
    tf="forma";
  }
  var dfe=document.forms[tf].elements;
  if(document.forms[tf].length > 2) {
    if (document.forms[0].elements["dis"]) {
      var d=dfe["dis"].options[document.forms[0].elements["dis"].selectedIndex].value;
    }
    var e=dfe["doc"].options[document.forms[0].elements["doc"].selectedIndex].value;
    if($javascript_check) {
      if(typeof(dfe["ibex"])=="undefined") {
        return true;
      }
      var Rnum = dfe["ibex"].length;

      if(typeof(Rnum)=="undefined") {
        if (!dfe["ibex"].checked) {
          alert("Please select a patient$sel");
          return false;
        }
        return true;
      }
      var gcheck=false;
      for(var i = 0; i < Rnum; i++) {
        if(document.forms[tf].ibex[i].checked) {
          gcheck=true;
        }
      }
      if(gcheck) {
        return true;
      } else {
        alert("Please select a patient$sel");
        return false;
      }
    }
  }
  return true;
}

function _optionChosen(dropdown) {
  if (typeof(dropdown) == "object") {
    return /\\S/.test(dropdown.options[dropdown.selectedIndex].value);
  } else {
    return true;
  }
}
</script>
<input type="hidden" id="lastField">
EOF

  return;
}

sub extract_form {
  my ( $x, $t, $c );

  my $IDB = IBEX::DB->allocate();
  my $HUMAN = $IDB->select_row("SELECT substring(shw,33,1) AS human FROM drs WHERE num=?",$IBEX::AUTH::USER)->{'human'};

  my $r = '<input type="radio" name="t" value=';
  my $k = ' CHECKED';
  my $h = '<input type="hidden" value="';
  if ( $_[2] eq 'C' ) {
    $c = $k;
  } elsif ( $_[2] eq 'T' ) {
    $t = $k;
  } else {
    $x = $k;
  }
  print '<form action="ibex3s.ibx" method="POST" target="_blank"><div class="centered">';
  print $r, 'xls', $x, '>Microsoft Excel ', $r, 'txt', $t, '>Tab Delimited ', $r, 'csv', $c, '>Comma Separated ';
  print $h, $_[0], '" NAME=ep>';
  print $h, $_[3], '" NAME=gridfile>';
  print '<input type="submit" value="Extract" name="x"></div>';
  print '<div class="centered"><input type="checkbox" name="human" value="Y"',($HUMAN eq 'Y' ? ' checked' : ''),'> User friendly dates, LOS, and ages</div>';
  print '</form>';
}

sub _add_dropdown_option {
  my ($GRD, $perm, $element_value, $element_name, $permission, $skip_required_js)  = @_;

  if ( $permission eq 'w' ) {
    return if ( !$GRD->is_write($perm) );
  } elsif ( $permission eq 'x' ) {
    return if ( $GRD->is_exclude($perm) );
  } else {
    return;
  }
  unless ($skip_required_js) {
    $javascript_check .= $dropdown_value . '=="' . $element_value . '" || ';
  }
  if ( $GRD->is_at_least_read($perm) ) {
    print '<OPTION VALUE=', $element_value, '>', $element_name, '</OPTION>', "\n";
  }
}

return 1;
