#  IBEX::LocalizedDateTimeEntry
#
#  This package handles the display of localized date/time entry fields.
#
package IBEX::LocalizedDateTimeEntry;

use strict;
use POSIX qw(strftime);
use IBEX::AUTH;
use IBEX::DB;
use IBEX::die_handler;
use IBEX::Time;
use IBEX::HTML::TEMPLATE;

# Data input display types.  Any types listed here must also exist in the
# %valid_types hash in the set_type subroutine below, or they will default
# to rendering as select boxes.
our $FREE_TEXT    = 'F';    # Render data input fields as text fields
our $SELECT_BOXES = 'S';    # Render data input fields as select boxes

# Widget cache...  An uglier version of Memoize, which would not work because
# prefix parameters will change with every widget.  Benchmarking shows that
# pulling a widget out of the cache is nearly 200 times faster than creating
# a widget.  Big help for screens that have many date widgets
our %widget_cache = ();

# List types
use constant { MONTH     => 'M',  # Months list (01-12, Jan-Dec, or January-December)
               DAY       => 'D',  # Days list (01-31)
               CENTURY   => 'C',  # Century list ($CUR_CENT-$CENTS_BACK)-$CUR_CENT
               YEAR      => 'Y',  # Year list ($CUR_YEAR-$YEARS_BACK)-($CUR_YEAR+$YEARS_FORWARD)
               YEAR_TENS => 'Y1', # Year tens place list (0-9)
               YEAR_ONES => 'Y2', # Year ones place list (0-9)
               HOURS     => 'H',  # Hours list (00-23)
               MINUTES   => 'MM'  # Minutes list (00-59)
};

# Year, month, and day field expansion flags
use constant { ALWAYS  => 1,  # Always expand fields
               DEFAULT => 0,  # Follow default behavior
               NEVER   => -1, # Never expand fields
};

# The current year.  Used to define year selection range in a year list
our $CUR_YEAR = (localtime)[5] + 1900;

# The current century. Used to define century selection range in a century list
my $CUR_CENT = int($CUR_YEAR / 100);

# The number of years that a year selection list should go back
our $YEARS_BACK = 130;

# The number of years that a year selection list should go forward
our $YEARS_FORWARD = 2;

# The number of centuries that a century selection list should go back
my $CENTS_BACK = 2;

# Holds error messages that are thrown
our @error_messages = ();

our $reports_from_prefix = qr/^.dfrom/;
our $reports_thru_prefix = qr/^.dthru/;

# Defines strings to match against when examining the provided date/time
# format, and the types of lists that each string represents.  Each format
# string must be enclosed in brackets, such as [MM] to create a list with
# the months listed as 01-12.
our %modifiers = ('MMMM' => MONTH,     # Full month name
                  'MMM'  => MONTH,     # Abbreviated month name
                  'HH'   => HOURS,     # Hour in 24 hour range (0-23)
                  'mm'   => MINUTES,   # Minute (00-59)
                  'dd'   => DAY,       # Day of the month (01-31)
                  'MM'   => MONTH,     # Month (01-12)
                  'yyyy' => YEAR,      # Year including century
                  'yy'   => CENTURY,   # Year without a century
                  'yt'   => YEAR_TENS, # Tens place in year
                  'yo'   => YEAR_ONES, # Ones place in year
                  'HHmm' => HOURS,     # Hours (0-23) followed by the
                                       #  locale-specific separator and 00,
                                       #  all in one field
);

# Defines ranges of numbers that should appear in select boxes when they
# are created.  First array position is the start number, and second array
# position is the end number.
#
# Century and year dropdowns depend on the current century/year to decide
# on their minimum and maximum values.
our %ranges = (MONTH()     => [ 1,                       12 ],
               DAY()       => [ 1,                       31 ],
               CENTURY()   => [ $CUR_CENT - $CENTS_BACK, $CUR_CENT ],
               YEAR()      => [ $CUR_YEAR - $YEARS_BACK, $CUR_YEAR + $YEARS_FORWARD ],
               YEAR_TENS() => [ 0,                       9 ],
               YEAR_ONES() => [ 0,                       9 ],
               HOURS()     => [ 0,                       23 ],
               MINUTES()   => [ 0,                       59 ]
);

# Defines formats for sprintf when outputting values.  Note that the format
# for hours is modified based on whether or not it is being used in a select
# box with the [HHmm] format.  It will have '0000' or '5959' appended to it
# if being used in a select box for reports
our %formats = (MONTH()     => "%02d",
                DAY()       => "%02d",
                CENTURY()   => "%02d",
                YEAR()      => "%04d",
                YEAR_TENS() => "%01d",
                YEAR_ONES() => "%01d",
                HOURS()     => "%02d",
                MINUTES()   => "%02d"
);

# Defines labels for select/text boxes, if labels are turned on.  These are
# run through IBEX::STRING_LOCALE::get text in lib40 to get the locale-specific
# version of the word.
our %labels = (MONTH()   => 'Month',
               DAY()     => 'Day',
               CENTURY() => 'Year',
               YEAR()    => 'Year',
               HOURS()   => 'Hour',
               MINUTES() => 'Minute',
               'DATE'    => 'Date',
               'TIME'    => 'Time'
);

# Defines names for select/text boxes.  These are used to specify the last part
# of the NAME attribute in the inputs.  The first part is the prefix
# ($self->{'prefix'}), if it is set.  The two parts are concatenated together
# in lib54.tmpl without any space between them.
our %suffixes = (MONTH()     => 'mm',
                 DAY()       => 'dd',
                 CENTURY()   => 'cent',
                 YEAR()      => 'yy',
                 YEAR_TENS() => 'y1',
                 YEAR_ONES() => 'y2',
                 HOURS()     => 'hh',
                 MINUTES()   => 'min'
);

# Defines separators for times/dates.
my $locale_date = strftime("%x", localtime);
$locale_date =~ s/[\w\d]//g;
my $date_separator = substr($locale_date, 0, 1) || '/';
my $locale_time = strftime("%X", localtime);
$locale_time =~ s/[\w\d]//g;
my $time_separator = substr($locale_time, 0, 1) || ':';
our %separators = ('timesep' => $time_separator, 'datesep' => $date_separator);

1;

# Class constructor
#
# Parameters:
#   $hashref: A hash reference with the following keys:
#     format:      The string that specifies the format for the input field(s)
#     datetime:    The date/time string to store in the case of repopulating
#                  fields.  This should be a 14- (or 12-) character string with
#                  the format YYYYMMDDHHMM(SS)?
#     min:         The date/time string that represents the minimum date/time
#                  that a user can enter into this field group.  This should
#                  be a 14- (or 12-) character string with the format
#                  YYYYMMDDHHMM(SS)?
#     max:         The date/time string that represents the maximum date/time
#                  that a user can enter into this field group.  This should
#                  be a 14- (or 12-) character string with the format
#                  YYYYMMDDHHMM(SS)?
#
#     Out of these keys, only the format key (and its value) is required.
#
# Examples:
#   format:   [MMM] [dd] [yyyy] [HH][timesep][mm]
#   datetime: 20061114111705
#
#   Would create 5 or 7 select boxes, depending on whether or not the
#   programmer has set the break_down_year flag (see below.)  The first has
#   abbreviated month names with 'Nov' selected. The second has days ranging
#   from 01-31, with '14' selected. The third would be either a list of
#   years with '2006' selected, or three boxes.  In the case of the latter,
#   the first box would be a list of centuries with '20' selected, the second
#   box would be 0-9, with '0' selected, and the third box would be 0-9, with
#   '6' selected.  The next box would contain the hours from 00-23, with '11'
#   selected.  Next the locale-specific time separator would be inserted, and
#   finally, a box with the minutes from 00-59, with '17' selected.
#
#   format:   [MM] [dd] [yyyy]
#   datetime: 20061114111705
#
#   Would create 3 or 5 select boxes.  The first has month numbers from 01-12,
#   with '11' selected.  The second has days ranging from 01-31, with '14'
#   selected.  The third would be either a list of years with '2006' selected,
#   or three boxes.  In the case of the latter, the first box would be a list
#   of centuries with '20' selected, the second box would be 0-9, with '0'
#   selected, and the third box would be 0-9, with '6' selected.
#
# All valid formatting strings (with the exception of 'datesep' for date
# separator, and 'timesep' for time separator) are specified in the %modifiers
# hash at the beginning of this package.
sub new {
  my ($class, $hashref) = @_;
  my $self = {};

  if (!$hashref->{'format'}) {
    push(@error_messages, "IBEX::LocalizedDateTimeEntry object requires a formatting string");
    return 0;
  }

  $class = ref($class) || $class;
  bless $self, $class;

  # Set the widget's format
  $self->set_format($hashref->{'format'});

  # Get minimum and maximum range values.  In order to prevent potential
  # problems with validation in client09, min and max are reversed if
  # min > max.  Max is 30 minutes and 59 seconds in the future (59 extra
  # seconds because users cannot manipulate seconds themselves.)
  #
  # If end_year is specified in the arguments, that year will replace the
  # year in the max date field.  Otherwise, unless a max argument that
  # matches end_year is specified, the current time + 30 minutes will replace
  # the maximum date and give unexpected results.  This behavior does not
  # apply to the min argument, since it does not fail over to a default
  # value.
  my $min = $hashref->{'min'};
  my $max =
    $hashref->{'max'} ? $hashref->{'max'} :
                        IBEX::Time::add_minutes(30) . "59";

  if ($max =~ /\S/ && $hashref->{'end_year'} =~ /\S/) {
    substr($max, 0, 4) = substr($hashref->{'end_year'}, 0, 4);
  }

  ($min, $max) = ($max, $min) if ($max < $min);

  $self->set_minimum($min);
  $self->set_prefix($hashref->{'prefix'}) if $hashref->{'prefix'};
  $self->set_datetime($hashref->{'datetime'});
  $self->set_maximum($max);

  return 0 if @error_messages;

  $self;
}

# Set the year, month, and day field expansion flag
#
# Parameters:
#   $expand_ymd_flag: Flag for field expansion.  Possible values are
#     ALWAYS, DEFAULT, and NEVER constants defined in this package.
#
#     Default behavior depends on widget type and date/time format.
sub set_expand_ymd_flag {
  my ($self, $expand_ymd_flag) = @_;
  if ($expand_ymd_flag != ALWAYS && $expand_ymd_flag != NEVER &&
      $expand_ymd_flag != DEFAULT) {
    $expand_ymd_flag = DEFAULT;
  }
  $self->{'expand_ymd'} = $expand_ymd_flag;
}

# Get the year, month, and day field expansion flag
sub _get_expand_ymd_flag {
  my $self = shift;
  return $self->{'expand_ymd'};
}

# Set the JS finish function to call for this widget
#
# Parameters:
#   $finish: Name of pointer to JS function
sub set_finish_func {
  my ($self, $finish) = @_;
  $self->{'finish_func'} = $finish;
}

# Get the JS finish function to call for this widget
sub get_finish_func {
  my $self = shift;
  return $self->{'finish_func'};
}

# Set the formatting string for this widget
#
# Parameters:
#   $format_str: The format to use
sub set_format {
  my ($self, $format_str) = @_;
  $self->{'format'} = $format_str;
}

# Get the formatting string for this widget
sub get_format {
  my $self = shift;
  return $self->{'format'};
}

# Set the type for the data input fields
#
# Parameters:
#   $display_type: The type to set.  Supports anything listed in the
#                  valid_types hash. Any other types will be changed to a
#                  select box type.
sub set_type {
  my ($self, $display_type) = @_;

  # Valid data input display types
  my %valid_types = ($FREE_TEXT    => 1,
                     $SELECT_BOXES => 1);

  $display_type = uc($display_type);

  $self->{'display_type'} =
    exists($valid_types{$display_type}) ? $display_type :
                                          $SELECT_BOXES;
}

# Returns flag for whether or not the widget is using select boxes for input
# (as opposed to free text input.)
sub _is_select {
  my $self = shift;
  return ($self->{'display_type'} eq $SELECT_BOXES) ? 1 : 0;
}

# Set the date/time values retrieved from a given string that is a 14- (or 12-)
# character string with the format YYYYMMDDHHMM(SS)?
#
# Parameters:
#   $datetime: The string in the format specified above.  This string is run
#              through the parse_time_info subroutine in lib40's IBEX::Time
#              package.  If for some reason it does not pass the checks in
#              in the _invalid_date_string subroutine in lib40's IBEX::Time
#              package, the date/time attributes for this object will all
#              be empty.
#
# Note that this only handles dates occurring on or after 1800.  Others will
# show up as empty fields as if $datetime had not been provided to the class
# constructor.  Any value that is not returned from parse_time_info is replaced
# by -1 so that the _get_text_and_length subroutine knows to leave the
# appropriate fields completely blank (instead of putting a sprintf'd 0 in) so
# that this package can be used to display date/time entry fields that are
# initially completely blank.
sub set_datetime {
  my ($self, $datetime) = @_;

  if ($datetime =~ /\S/) {
    if (IBEX::Time::is_sane_date($datetime)) {
      if (length($datetime) < 14) {
        $datetime .= '0' x (14 - length($datetime));
      }
    } else {
      $datetime = "";
    }
  }

  my ($yr, $mnth, $day, $hour, $min, $sec) = IBEX::Time::parse_time_info($datetime, 1);

  # For thrudate fields, subtract one from the hours if the timestamp does
  # not already end in '5959' (240000 -> 235959, 205959 -> 205959), or if
  # the timestamp does end in 5959 and the hours are 24 or more
  if ($self->{'prefix'} =~ $reports_thru_prefix) {
    if (($hour > 0 && ($min ne '59' || $sec ne '59')) ||
        ($hour >= 24 && ($min eq '59' && $sec eq '59'))) {
      $hour -= 1;
      substr($datetime, 8, 2, sprintf('%02d', $hour));
    }
  }

  $self->{ YEAR() } = $yr || -1;
  if (int($self->{ YEAR() }) >= 1800) {
    $self->{ CENTURY() }   = substr($yr, 0,  2);
    $self->{ YEAR_TENS() } = substr($yr, -2, 1);
    $self->{ YEAR_ONES() } = substr($yr, -1, 1);
  } else {
    $self->{ CENTURY() }   = -1;
    $self->{ YEAR_TENS() } = -1;
    $self->{ YEAR_ONES() } = -1;
  }
  $self->{ MONTH() }   = $mnth || -1;
  $self->{ DAY() }     = $day  || -1;
  $self->{ HOURS() }   = $hour || -1;
  $self->{ MINUTES() } = $min  || -1;
  $self->set_timestamp($datetime);
}

# Set the timestamp for this widget
#
# Parameters:
#   $timestamp: The timestamp to set
sub set_timestamp {
  my ($self, $timestamp) = @_;
  $self->{'timestamp'} = $timestamp;
}

# Get the timestamp being used for this widget
sub get_timestamp {
  my $self = shift;
  return $self->{'timestamp'};
}

# Set the prefix for data input field names.
#
# Parameters:
#   $prefix: The prefix to set
sub set_prefix {
  my ($self, $prefix) = @_;
  $self->{'prefix'} = $prefix;
}

# Set the minimum value for this group of fields.
#
# Parameters:
#   $min: The minimum value string.
#         Format: 14- or 12-digit string in YYYYMMDDHHMM(SS)?
sub set_minimum {
  my ($self, $min) = @_;
  $self->_set_range('min', $min);
}

# Set the maximum value for this group of fields
#
# Parameters:
#   $max: The maximum value string.
#         Format: 14- or 12-digit string in YYYYMMDDHHMM(SS)?
sub set_maximum {
  my ($self, $max) = @_;
  $self->_set_range('max', $max);
}

# "Internal" subroutine to set min/max.
#
# Parameters:
#   $range_type: 'max' or 'min' scalar for range type
#   $value:      Value to set for range type
sub _set_range {
  my ($self, $range_type, $value) = @_;
  my %rangetypes = ('max' => "Maximum", 'min' => "Minimum");

  return if !$value;

  # Error if $value is not a 14- or 12-digit string.
  if ($value !~ /^\d{12,14}$/) {
    push(
      @error_messages, "$rangetypes{$range_type} '$value' is invalid.
      $rangetypes{$range_type} must be a 14- or 12-digit string");
  }
  if (!exists($rangetypes{$range_type})) {
    push(@error_messages, "$range_type is not a valid range type.  Valid range types are: " . join(',', keys(%rangetypes)));
  }
  return 0 if (@error_messages);

  # Convert seconds to '59' for max range and '00' for min range...
  # Date/time entry fields will not be using seconds, but existing seconds
  # values may need to be preserved.  Converting them this way ensures that
  # the user can enter times without specifying seconds and still pass range
  # validation.
  $value = substr($value, 0, 12);
  $value .= (($range_type eq 'max') ? "59" : "00");
  $self->{$range_type} = $value;
}

# Turn the use of labels when rendering the fields on or off.
#
# If labels are turned on, each data input field will be preceded by
# the locale-specific label for its type (defined in the %labels hash), a
# colon, and a non-breaking space ('&nbsp;')
#
# Additionally, labels are changed/omitted based upon field type and the
# presence of date/time separators in the format string.  If labels are
# turned on and a format string similar to [MM][datesep][dd][datesep][yyyy]
# is used, the output will not be
#   Month: [MM]/Day: [dd]/ Year: [yyyy]
# Instead, the output will be
#   Date: [MM]/[dd]/[yyyy]
#
# But if the format string [MM][dd][yyyy] is used, the output will be
#   Month: [MM] Day: [dd] Year: [yyyy]
# as expected.
#
# The same is true for a format string similar to [HH][timesep][mm].  The
# output will not be
#   Hour: [HH]: Minute:[mm]
# Instead, the output will be
#   Time: [HH]:[mm]
#
# But if the format string [HH][mm] is used, the output will be
#   Hour: [HH] Minute: [mm]
# as expected.
#
# If labels are turned off, nothing is printed before the data input field.
#
# See lib54.tmpl and the bottom portion of the _create_field subroutine for
# more details.
#
# Parameters:
#   $use_labels_flag: Boolean value to set the use of labels.
sub use_labels {
  my ($self, $use_labels_flag) = @_;
  $self->{'use_labels'} = $use_labels_flag;
}

# Returns flag for whether or not labels are being used in the widget
sub _using_labels {
  my $self = shift;
  return ($self->{'use_labels'}) ? 1 : 0;
}

# Turn the use of blank first rows when rendering select boxes on or off.
#
# If blank first rows are turned on, each select field will have an empty
# row (with a value of ' ' - not '') as its first row.
#
# If blank first rows are turned off, the first row will be whatever row
# should be first based on the type of list.
#
# Parameters:
#   $use_blank_first_row_flag: Boolean value to set the use of blank first
#                              rows.
sub use_blank_first_row {
  my ($self, $use_blank_first_row_flag) = @_;
  $use_blank_first_row_flag = 0 unless $self->_is_select();
  $self->{'use_blank_first_row'} = $use_blank_first_row_flag;
}

# Returns flag for whether or not the first row of each <select> element
# in the widget should be blank
sub _using_blank_first_row {
  my $self = shift;
  return ($self->{'use_blank_first_row'}) ? 1 : 0;
}

# Turn auto setup of the Calendar widget off and on.  Default is on.
#
# Parameters:
#   $auto_setup_flag: Boolean value to turn auto setup on or off.  Auto
#                     setup should be turned off when the widget is used
#                     in pages that are slow to load, such as Triage.
#
#                     When auto setup is turned off, a JS function will
#                     still need to be called in order to setup the
#                     calendar widget.  This should be done in the page
#                     body's onload event.
sub no_auto_setup {
  my ($self, $auto_setup_flag) = @_;
  $self->{'no_setup'} = $auto_setup_flag;
}

# Return flag for whether or not auto setup is turned off
sub _get_no_setup_flag {
  my $self = shift;
  return $self->{'no_setup'};
}

# Turn custom setup of the Calendar widget off and on.  Default is off.
#
# Parameters:
#   $custom_setup_flag: Boolean value to turn custom setup on or off.
#                       Custom setup can be turned on to allow the
#                       programmer to create a single setup function to cut
#                       down on page size and load time.  The name of this
#                       function is cSetup, and it accepts 4 parameters:
#                         1) The prefix of the Calendar widget to set up
#                         2) The minimum year to display
#                         3) The maximum year to display
#                         4) Boolean flag for whether or not the widget
#                            shows time inputs.
#                         See lib54.tmpl and ibex6a.tmpl for more details.
sub custom_setup {
  my ($self, $custom_setup_flag) = @_;
  $self->{'custom_setup'} = $custom_setup_flag;
}

# Return flag for whether or not custom setup is turned on
sub _get_custom_setup_flag {
  my $self = shift;
  return $self->{'custom_setup'};
}

# Turn the displaying of the Calendar widget off and on.  Default is on.
#
# Parameters:
#   $calendar_flag: Boolean value to turn calendar widget on or off.
sub no_calendar {
  my ($self, $calendar_flag) = @_;
  $self->{'no_calendar'} = $calendar_flag;
}

# Return flag for whether or not auto setup is turned off
sub _get_no_calendar_flag {
  my $self = shift;
  return $self->{'no_calendar'};
}

# Turn display-only mode on and off.  Default is off.
#
# Parameters:
#   $display_only_flag: Boolean value to turn on display-only mode.  Display-
#                       only mode means that only the selected/entered values
#                       for each field will be displayed, and the text/select
#                       inputs and calendar widget will not be shown.
sub displayonly {
  my ($self, $display_only_flag) = @_;
  $self->{'displayonly'} = $display_only_flag;
}

# Return flag for whether or not display-only mode is turned on
sub _get_displayonly_flag {
  my $self = shift;
  return $self->{'displayonly'};
}

# Enable/disable completely blank entries from the user.  Default is disabled.
#
# Parameters:
#   $blank_entry_flag: Boolean value to set blank entry allowable mode.  If
#                      set, the user is able to enter blank values in the
#                      date/time entry fields even if there is a minimum
#                      allowable date/time specified for the field.
sub allow_blank_entry {
  my ($self, $blank_entry_flag) = @_;
  $self->{'allow_blank_entry'} = $blank_entry_flag;
}

# Method: show_unknown
#
# Purpose: Enable/disable "Unknown" entries from the user.  Default is disabled.
#
# Parameters: 0 - Boolean value to set blank entry allowable mode.  If
#                 set, the user is able to enter blank values in the
#                 date/time entry fields even if there is a minimum
#                 allowable date/time specified for the field.
#
# Returns: the boolean indicating whether or not the Unknown option should display
sub show_unknown {
  my $self = shift;
  my $show_unknown = shift;

  if (defined $show_unknown) {
    $self->{'show_unknown'} = $show_unknown;
  }

  return $self->{'show_unknown'};
}

# Return flag for whether or not blank entries are allowed.
sub _get_allow_blank_entry_flag {
  my $self = shift;
  return $self->{'allow_blank_entry'};
}

# Set the minimum required field. Defaults to all fields.
#
# Parameters:
#   $required_fields: Minimum required field to pass validation.
sub set_required_fields {
  my ($self, $required_fields) = @_;
  $self->{'required_fields'} = $required_fields;
}

# Return minimum required field.
sub _get_required_fields {
  my $self = shift;
  return $self->{'required_fields'};
}

# Set the 'allow partial dates' flag. Defaults to disallowed.
#
# Parameters:
#   $allow_partial_dates: Boolean value to set allowing of partial dates.
sub allow_partial_dates {
  my ($self, $allow_partial_dates) = @_;
  $self->{'allow_partial_dates'} = $allow_partial_dates;
}

# Return 'allow partial dates' flag.
sub _get_allow_partial_dates_flag {
  my $self = shift;
  return $self->{'allow_partial_dates'};
}

# Specify whether or not to break down years when rendering year fields.
#
# Parameters:
#   $break_down_year_flag: Boolean value to set the breaking down of year lists
sub break_down_year {
  my ($self, $break_down_year_flag) = @_;
  $self->{'break_down_year'} = $break_down_year_flag;
}

# Retrieve the locale-specific label for a given list type.
#
# Parameters:
#   $list_type: The type of list that the label is being applied to
sub _get_label {
  my ($self, $list_type) = @_;
  return $labels{$list_type};
}

# Set up the template file and its parameters to display the data entry fields
# associated with this object's date/time values and their format.
sub display_entry {
  my $self = shift;
  my $tmpl = IBEX::HTML::TEMPLATE::create('lib54.tmpl');
  my @input_list;

  # Get the list of formatting values out of the format string
  my @formatting_values = ($self->get_format() =~ /\[([^\]]+)\]/g);

  # Error if there were no formatting values found in the format string
  if (!@formatting_values) {
    push(@error_messages, "No formatting values found in string " . $self->get_format());
    return 0;
  }

  # Tell the template that this series of fields uses a time and/or date
  # separator, if one has been specified in the format.
  $self->{'has_timesep'} = 1 if ($self->get_format() =~ /\[timesep\]/);
  $self->{'has_datesep'} = 1 if ($self->get_format() =~ /\[datesep\]/);

  # Clear the date label printed flag in case we need to print out a "Date"
  # label for a month/day/year combo with a separator between them.
  $self->{'printed_date_label'} = 0 if ($self->_using_labels());

  # Go through each of the formatting values
  foreach my $r (@formatting_values) {

    # If the format is specified as yyyy and the user wants to break down
    # years, render the year as three separate fields
    if (($r eq 'yyyy') && ($self->{'break_down_year'})) {
      push(@input_list, $self->_create_field('yy'), $self->_create_field('yt'), $self->_create_field('yo'));

    # If we've found a time or date separator, push it onto the list of fields
    # for the template file
    } elsif ($r =~ /sep$/) {
      push(@input_list, { $r => $separators{$r}, 'has_sep' => 1 });

    # Otherwise render the field specified by this formatting value, if the
    # formatting value is valid.
    } elsif (exists($modifiers{$r})) {
      push(@input_list, $self->_create_field($r));

      # If we get to this point, add an error to the list stating that the
      # given formatting value is not valid.
    } else {
      push(@error_messages, "[$r] is not a valid formatting value");
      next;
    }
  }

  # If there were error messages generated, return 0 and do not print the tmpl
  if (@error_messages) {
    return 0;

    # Otherwise send the list of inputs to the template, cleanup the template
    # output, and print it out.
  }
  else {
    my (
      # Flag set when the first date field (month, day, or year) is found
      $found_first_date,

      # Flag set when the last date field (month, day, or year) is found
      $found_last_date,

      # Flag set when a time field (hours or minutes) is found
      $found_time,

      # Flag set when the first time field (hours or minutes) is found
      $found_first_time,

      # A localized string representation of the minimum acceptable date.
      # Makes more sense than telling the user to enter a date after
      # 20060328102900.
      $min_datestr,

      # A localized string representation of the maximum acceptable date.
      # Makes more sense than telling the user to enter a date before
      # 20060328102900.
      $max_datestr,
    );

    # If a minimum and/or maximum date has been specified, parse it and create
    # a localization-safe string representation for it.  These string
    # representations are used by client09.js when reporting out of range error
    # messages to the user.
    foreach my $range_type ('min', 'max') {
      if ($self->{$range_type}) {
        my ($yr, $mnth, $day, $hour, $min, $sec) = IBEX::Time::parse_time_info($self->{$range_type}, 1);
        $self->{ $range_type . '_' . YEAR() } = $yr;
        $ranges{ YEAR() }[ ($range_type eq 'min') ? 0 : 1 ] = substr($yr, 0, 4);
        if (int($self->{ $range_type . '_' . YEAR() }) >= 1800) {
          $self->{ $range_type . '_' . CENTURY() }   = substr($yr, 0,  2);
          $self->{ $range_type . '_' . YEAR_TENS() } = substr($yr, -2, 1);
          $self->{ $range_type . '_' . YEAR_ONES() } = substr($yr, -1, 1);
        }
        $self->{ $range_type . '_' . MONTH() }   = $mnth;
        $self->{ $range_type . '_' . DAY() }     = $day;
        $self->{ $range_type . '_' . HOURS() }   = $hour;
        $self->{ $range_type . '_' . MINUTES() } = $min;

        # After parsing the date/time values out of the field, create the
        # string used for error alerts in client09.js.
        my @parts;
        foreach my $r (@formatting_values) {
          my $list_type = $modifiers{$r};
          next if $list_type !~ /\S/;

          # Each entry in @parts is the localized date unit type (Month, Day,
          # Year, Hour, etc.) followed by a colon and the value for that part
          # of the range entry, in the format specified by the format string.
          push(@parts, $self->_get_label($list_type) . ": " . ($self->_get_text_and_length($self->{ $range_type . "_$list_type" }, $r))[0]);
        }

        # Escaped newlines are converted to actual newlines in client09.js to
        # make the message easier to read.
        $self->{ $range_type . "ds" } = join("\\n", @parts);
      }
    }

    # Go through the fields and link them together (each field points to the
    # field that follows it within the group.)  This is only done to text
    # fields and used for automatic cursor movement from one field to the next
    # when the user is filling out the fields.
    for (my $i = 0; $i < @input_list; $i++) {
      my $field = $input_list[$i];
      if (!$field->{'options'} && !$field->{'has_sep'}) {
        my $offset     = 1;
        my $next_field = $input_list[ $i + $offset ];
        while ($next_field->{'has_sep'}) {
          $offset++;
          $next_field = $input_list[ $i + $offset ];
        }
        $i += ($offset - 1);
        $field->{'next_field'} = $next_field->{'prefix'} . $next_field->{'suffix'};
      }

      # Set the found time flag if the format string has hours or minutes
      # included.  This is done so that the calendar widget knows whether or
      # not it needs to show its time selection area.
      $found_time = 1 if ($self->get_format() =~ /\[HH\]|mm\]/);

      # This is ugly (or magical and mysterious, take your pick.)
      # The template file needs to know where the first field for date entry
      # is, and where the last field for date entry is.  (Note that "date
      # entry" means "not hours, minutes, or some combination of the two.")
      # It needs to know this so that it can wrap a span around the date entry
      # fields that allows the fields to be displayed if the user desires, and
      # hidden from view (though still updated and validated) by default.

      # Year, month, and day field collapsing.  This is only done if the
      # programmer has specified that the fields should never be expanded, or
      # if the fields are following the default behavior, which is to collapse
      # the fields unless the format for this widget contains a combined hours/
      # minutes field or the input type is set to select boxes, because if either
      # of these conditions are true, having dates collapsed by default would
      # be an annoyance.
      if ($self->_get_expand_ymd_flag() == NEVER ||
          ($self->_get_expand_ymd_flag() != ALWAYS && !($self->get_format() =~ /\[HHmm\]/ || $self->_is_select()))
      ) {
        # If this field suffix is not the suffix for hours/minutes/both, and we
        # haven't found the first date field yet, mark this field as the first
        # date field.
        if ($field->{'suffix'} =~ /\S/ && $field->{'suffix'} !~ /^hh/i && $field->{'suffix'} ne 'min' && !$found_first_date) {
          $field->{'first_date'} = 1;
          $found_first_date = 1;
        }
        # Otherwise, if this field suffix is the suffix for hours/minutes/both,
        # set the found_time flag.
        elsif (($field->{'suffix'} =~ /^hh/i || $field->{'suffix'} eq 'min')) {

          # If we get to this point and have already found the first date
          # field, we need to step backwards and find the last date field (we
          # know it's behind us, since we just found a time field and we've
          # previously seen a date field.
          if ($found_first_date) {

            # Step backwards, and as soon as we find a field that isn't an
            # hours/minutes/both entry field, mark that as the last date
            # field.
            for (my $j = 2; $j > 0; $j--) {
              if ($input_list[ $i - $j ]->{'suffix'} =~ /\S/ &&
                  $input_list[ $i - $j ]->{'suffix'} !~ /^hh/i &&
                  $input_list[ $i - $j ]->{'suffix'} ne 'min') {
                $input_list[ $i - $j ]->{'last_date'} = 1;
                $found_last_date = 1;
                last;
              }
            }
          }
        }
      }
      elsif ($found_time && !$found_first_time && $i >= 2) {
        # Step backwards, and as soon as we find a field that isn't an
        # hours/minutes/both entry field, mark the next as the first_time
        # field.
        for (my $j = 2; $j > 0; $j--) {
          if ($input_list[ $i - $j ]->{'suffix'} =~ /\S/ &&
              $input_list[ $i - $j ]->{'suffix'} !~ /^hh/i &&
              $input_list[ $i - $j ]->{'suffix'} ne 'min' &&
              ( $input_list[ $i - $j + 1 ]->{'suffix'} =~ /^hh/i ||
                $input_list[ $i - $j + 1 ]->{'suffix'} eq 'min'
              )
          ) {
            $input_list[ $i - $j + 1 ]->{'first_time'} = 1;
            $found_first_time = 1;
            last;
          }
        }
      }
    }

    # It's possible that the last date field is the last field in the group
    # (time was omitted or came before the date).  In that case, if we've
    # found a date field before, but didn't find the last date field, mark
    # the last field in the list as the last date field.
    if ($found_first_date && !$found_last_date) {
      $input_list[$#input_list]->{'last_date'} = 1;
    }

    # If we never found a time field, but did find the first date field, we
    # need to erase the first_date and last_date flags from any field that
    # may have one of them...  This is done so that if the time is not
    # in the widget group, there is no option to hide/show the date fields
    # in the group.  In this case the date fields in the group should always
    # be shown.
    #
    # If this widget is being used for display-purposes only, then each field
    # needs to know it (no globals in the tmpls.)
    foreach my $field (@input_list) {
      if (!$found_time && $found_first_date) {
        $field->{'first_date'} = 0 if ($field->{'first_date'});
        $field->{'last_date'}  = 0 if ($field->{'last_date'});
      }
      $field->{'displayonly'} = $self->_get_displayonly_flag();
    }

    # These parameters are only set on the first field in the list, and the
    # tmpl logic only uses these parameters within a
    # <tmpl_if __first__>...</tmpl_if> logic block inside of loops.
    $input_list[0]->{'min'}   = $self->{'min'};    # Minimum date/time
    $input_list[0]->{'minds'} = $self->{'minds'};  # " string representation
    $input_list[0]->{'max'}   = $self->{'max'};    # Maximum date/time
    $input_list[0]->{'maxds'} = $self->{'maxds'};  # " string representation

    # Timestamp provided to object.
    my $timestamp = $self->get_timestamp();
    $input_list[0]->{'val'} = $timestamp if ($timestamp !~ /^0+$/);
    $input_list[0]->{'dt'} = substr($timestamp,0,4) . '-' . substr($timestamp,4,2)
                             . '-' . substr($timestamp,6,2) . ' ' . substr($timestamp,8,2)
                             . ':' . substr($timestamp,10,2) . ':' . substr($timestamp,12,2)
                             if ($timestamp and $timestamp !~ /^0+$/);

    # Timestamp for the current time.  Used for validation.
    $input_list[0]->{'def_time'} = ($timestamp !~ /^0+$/) ? $timestamp : IBEX::Time::timestamp();

    # These parameters are only set on the last field in the list, and the
    # tmpl logic only uses these parameters within a
    # <tmpl_if __last__>...</tmpl_if> logic block inside a loop.

    # Flag time-based changes.  If this group has time fields, the calendar
    # widget shows time and works in double-click mode.  If this group does not
    # have time fields, the calendar widget does not display time and works in
    # single-click mode.
    $input_list[-1]->{'has_time'} = $found_time;

    # Minimum year on calendar
    $input_list[-1]->{'minyear'} = $ranges{ YEAR() }[0];

    # Maximum year on calendar
    $input_list[-1]->{'maxyear'} = $ranges{ YEAR() }[1];

    # The tiptext for the calendar icon
    $input_list[-1]->{'show_calendar_label'} = 'Show calendar';

    # Auto setup flag
    $input_list[-1]->{'no_setup'} = $self->_get_no_setup_flag();

    # Custom setup flag
    $input_list[-1]->{'custom_setup'} = $self->_get_custom_setup_flag();

    # Hide calendar widget
    $input_list[-1]->{'no_calendar'} = $self->_get_no_calendar_flag();

    # Finish function
    $input_list[-1]->{'finish_func'} = $self->get_finish_func();

    # Allow blank entries
    $input_list[-1]->{'allow_blank_entry'} = $self->_get_allow_blank_entry_flag();

    # Set minimum required fields
    $input_list[-1]->{'required_fields'} = $self->_get_required_fields();

    # Allow partial dates
    $input_list[-1]->{'allow_partial_dates'} = $self->_get_allow_partial_dates_flag();

    # Include the checkbox for unknown dates
    if ($self->show_unknown()) {
      $input_list[-1]->{'show_unknown'} = 1;
      $input_list[-1]->{'unknown_checked'} = $self->{'val'} eq IBEX::Time::UNKNOWN;
      $input_list[-1]->{'unknown_value'} = IBEX::Time::UNKNOWN();
    }

    # Show the clear icon if appropriate.  Needs to either be a select box type
    # with blank rows or a text box type, and has to allow blank entries or
    # not have a minimum necessary value.
    $input_list[-1]->{'show_clear'} =
      ((($self->{'display_type'} eq $SELECT_BOXES && $self->_using_blank_first_row())
      ||
      $self->{'display_type'} ne $SELECT_BOXES)
      &&
      ($self->_get_allow_blank_entry_flag() || !$self->{'min'}));

    # Reports indicator.  Reports should not show the "Mins Earlier" buttons.
    if ($self->{'prefix'} =~ $reports_from_prefix ||
        $self->{'prefix'} =~ $reports_thru_prefix) {
      $input_list[-1]->{'for_reports'} = 1;
    }

    $tmpl->param('input_list' => \@input_list);
    return _cleanup($tmpl->output());
  }
}

# Create data entry fields based on field type, display type, selected value,
# prefix/suffix, etc.
#
# Parameters:
#   $fmt: The single formatting value that applies to this field
sub _create_field {
  my ($self, $fmt) = @_;
  my %input_hash = ('type' => $fmt);

  my $list_type = $modifiers{$fmt};
  my ($start, $end);

  # The value/selected row for this field based on the date/time value
  my $selected = $self->{$list_type} if ($self->{$list_type});

  # Set the prefix
  $input_hash{'prefix'} = $self->{'prefix'};

  # Set the suffix if it exists
  if (exists($suffixes{$list_type})) {
    $input_hash{'suffix'} = $suffixes{$list_type};
  }

  # Handle select box display
  if ($self->_is_select()) {

    my @options;
    $input_hash{'select'} = 1;

    # Get the starting end ending numbers for the range of values in the
    # select box
    ($start, $end) = @{ $ranges{$list_type} }[ 0, 1 ];

    # Put the empty first row into the list of options, if necessary
    if ($self->_using_blank_first_row()) {
      push(@options, {
             'text'     => '',
             'value'    => '',
             'selected' => ($selected !~ /\S/)
           }
      );
    }

    # Create the range of values.  Reverse them if creating a year drop down
    my @range = ($start .. $end);
    @range = reverse(@range) if ($list_type eq YEAR);

    # Go through the range of values and create options for each
    foreach my $val (@range) {
      my $value = sprintf($formats{$list_type}, $val);
      my ($text) = $self->_get_text_and_length($val, $fmt);
      my $selected_current;

      # Hour fields are a special case based on their prefix and the format
      # that requires them.  This is done for reports, which is why the
      # logic is based on the prefix starting with either adfrom or adthru.
      #
      # If we're making an hours field and it is from the [HHmm] format, then
      # we may need to adjust its values and text to select the proper entries.
      # Fields that are select boxes and start with adfrom need to have '0000'
      # appended to their value.  Fields that are select boxes and start with
      # adthru need to offset their text by 1 hour and append '5959' to their
      # values.  This results in an adfromhh field that goes from 00:00 to
      # 23:00 with values ranging from 000000 to 230000, and an adthruhh field
      # that goes from 01:00 to 24:00 with values ranging from 005959 to
      # 235959, with the proper entry selected.
      if ($list_type eq HOURS && $self->get_format() =~ /HHmm/) {
        if ($self->{'prefix'} =~ $reports_from_prefix) {
          $value .= "0000";
          if ($val == $start) {
            $self->set_timestamp(substr($self->get_timestamp(), 0, 10) . "0000");
          }
        }
        elsif ($self->{'prefix'} =~ $reports_thru_prefix) {
          ($text) = $self->_get_text_and_length($val + 1, $fmt);
          $value .= "5959";

          if ($val == $start) {
            $self->set_timestamp(substr($self->get_timestamp(), 0, 10) . "5959");
          }

          $selected_current = 1 if ($val == ($selected - 1));
        }
      }

      $selected_current = 1 if ($val == $selected);

      push(@options, {
             'text'     => $text,
             'value'    => $value,
             'selected' => $selected_current
           }
      );
    }

    $input_hash{'options'} = \@options;
    $input_hash{'options_string'} = join('', map { qq(<option value="$_->{'value'}") . ($_->{'selected'} ? ' selected' : '') . '>' . $_->{'text'} . '</option>' } @options);

    # Year and month select boxes need to call a JS function that modifies
    # the number of days in the day selection drop down.
    $input_hash{'is_year_or_month'} =
      (($list_type eq MONTH) || ($list_type eq CENTURY) || ($list_type eq YEAR) || ($list_type eq YEAR_TENS) || ($list_type eq YEAR_ONES));

  # Handle text box display
  } else {
    my ($text, $override_length) = $self->_get_text_and_length($selected, $fmt);
    $input_hash{'value'} = $text;
    my ($list_type_length) = ($formats{$list_type} =~ /([1-9])/);
    $input_hash{'size'} = $override_length || $list_type_length;

    # Do a bit of a hack for the size
    $input_hash{'width'} = ($input_hash{'size'} == 2 ? 40 : 60);

    # Create a tiptext for each field that tells what type of field it is
    $input_hash{'tiptext'} = $self->_get_label($list_type);

    # Hour and minute fields need to call a JS function that populates the
    # month, day, and year fields with the current month, day, and year
    # (if the field values are empty) when the fields are first clicked
    $input_hash{'is_hour_or_minute'} = ($list_type eq HOURS || $list_type eq MINUTES);
  }

  # Define the locale-specific label for this field if necessary.
  if ($self->_using_labels()) {

    # Handle hours and minutes lists
    if ($list_type eq HOURS || $list_type eq MINUTES) {

      # If there's no separator for the two, print a label for each
      if (!$self->{'has_timesep'}) {
        $input_hash{'label'} = $self->_get_label($list_type);
      }

    # Otherwise, if this is a field that makes up a date and the date string
    # has date separators...
    } elsif (($list_type eq MONTH || $list_type eq DAY || $list_type eq YEAR || $list_type eq CENTURY) &&
             ($self->{'has_datesep'})) {

      # If we have not yet printed out the "DATE" label for this series of
      # fields (can't use logic for hours/minutes above because day may
      # come before month), then set the "DATE" label and set the printed
      # date label flag
      if (!$self->{'printed_date_label'}) {
        $input_hash{'label'} = $self->_get_label('DATE');
        $self->{'printed_date_label'} = 1;
      }

      # Finally, if this list type is not the tens or ones place in a broken
      # down year, print its label.  (Tens and ones places in years do not
      # get a label, since the century field would get a "Year" label before
      # them.)
    } elsif ($list_type ne YEAR_TENS && $list_type ne YEAR_ONES) {
      $input_hash{'label'} = $self->_get_label($list_type);
    }
  }

  return \%input_hash;
}

# Get the text to place in an option row or text box.  Also return the override
# length, a value that overrides the length value for a given format in the
# %lengths hash.  The override length value applies when something other than
# the standard numbers will be used in the field.
#
# Parameters:
#   $val: The value of the row/text box
#   $fmt: The formatting value that will be applied to $val
sub _get_text_and_length {
  my ($self, $val, $fmt) = @_;
  my $list_type = $modifiers{$fmt};
  my ($text, $override_length);

  # Empty text and no override length if a value for this field was not
  # specified (or properly parsed) from the $datetime value in the
  # class constructor.  This allows empty text input fields when desired.
  return ('', 0) if (int($val) < 0);

  # Turn MMM into the locale-specific abbreviated month name, and use 3
  # characters for its field instead of just 2.
  if ($fmt eq 'MMM') {
    $text            = IBEX::Time::abbrev_months($val - 1);
    $override_length = 3;

  # Turn MMMM into the locale-specific full month name, and use 12 characters
  # for its field instead of just 2.
  } elsif ($fmt eq 'MMMM') {
    $text            = IBEX::Time::full_months($val - 1);
    $override_length = 12;

  # Turn HHmm into the hour followed by the locale-specific hours/minutes
  # separator and 00, and add the required number of characters to the length
  # of its field.
  } elsif ($fmt eq 'HHmm') {
    $text = sprintf($formats{$list_type}, $val) . $separators{'timesep'} . "00";
    ($override_length) = (($formats{$list_type} =~ /([1-9])/) || 2) + 3;

  # Every other formatting value is handled normally and has no override length
  } else {
    $text = sprintf($formats{$list_type}, $val);
  }

  return ($text, $override_length);
}

# Remove unnecessary whitespace from the template output.  We need this in
# order to prevent extra visible spacing between fields and/or labels.
sub _cleanup {
  my $output = shift;
  $output =~ s/\n+(\s+\n)?/\n/g;
  $output =~ s/>\n\s+([^<]+)\n\s+</>$1</g;
  $output =~ s/>\n\s+</></g;
  return $output;
}

# Get a string of error messages
sub errmsg {
  my $self    = shift;
  my $delim   = exists $ENV{'REQUEST_METHOD'} ? '<br>' : "\n";
  my $err_str = join($delim, @error_messages);
  @error_messages = ();
  return $err_str;
}

# Subroutines to simplify the creation and display of date/time entry widgets
# on the screen.  These return the fully-rendered HTML/JS code from lib54.tmpl,
# so they have to be sent to the template files they are used in.  This breaks
# our convention of not sending HTML from the backend, but I don't see a way
# around it since there may be multiple instances of date/time entry widgets
# on a single screen.

# Create a "short" widget, which is just date entry
#
# Parameters:
#   $opts:  Hash reference with the following keys:
#     prefix:     Name that all rendered fields should start with (adfrom,
#                 adthru)
#
#     datetime:   The 14- (or 12-) digit date/time value, specified in the
#                 format YYYYMMDDHHMM(SS)?
#
#     min:        If desired, the minimum date/time value that a user can enter
#                 and still pass range validation.  Same format as $datetime.
#
#     max:        If desired, the maximum date/time value that a user can enter
#                 and still pass range validation.  Same format as $datetime.
#
#     type:       Type of fields to render.  'F' for free text, 'S' (or
#                 anything else) for select boxes.
#
#     beg_year:   Used by reports to modify the year selection ranges in drop
#                 downs.  The value associated with this key specifies the
#                 year that the drop downs should start at.  This also makes
#                 the drop downs end at the current year, since reports cannot
#                 report on data from the future.
#
#     end_year:   Used to modify the year selection ranges in drop downs.  The
#                 value associated with this key specifies the year that the
#                 drop downs should end at.  When combined with the beg_year
#                 key, the end year modification behavior described for the
#                 beg_year key is overriden.
#
#                 Note that years are reversed in the drop downs.  So beg_year,
#                 while it is the starting point and the earliest year, will
#                 actually show up at the bottom of the list.
#
#     split_time: If provided, breaks [HHmm] format into [HH][timesep][mm]
#                 format, regardless of input field type.  At this time, this
#                 feature is used primarily by order entry (ibex6a.)
#
#     no_blanks:  If provided, overrides the default behavior of using blank
#                 first rows in any select box type widget that lacks an [HHmm]
#                 format string.
#
#     no_setup:   Flag specifying whether or not the Calendar widget for the
#                 date/time entry group should set itself up automatically (as
#                 soon as it renders.)  It will set itself up this way by
#                 default, but for slow-loading screens like Triage, it is
#                 possible to create an IE error by clicking on the Calendar
#                 widget before the screen has finished loading.  Who would do
#                 something so ridiculous?  Robert.  When auto setup is turned
#                 off, the Calendar widget still has to be setup.  The tmpl
#                 file will create a JS function, setup<prefix>Calendar(), that
#                 can be called in the page body's onload event to setup the
#                 Calendar widget.
#
#   custom_setup: If this flag is specified, none of the JS setup code is
#                 included or run.  It is up to the programmer to create JS
#                 functions to make the Calendar widget work.  See the Orders
#                 screen (ibex6a) for more on this.  lib54.tmpl specifies a
#                 call to the JS function cSetup, which accepts four parameters
#                 as its input.
#                   1) The prefix of the Calendar widget to set up
#                   2) The minimum year to display
#                   3) The maximum year to display
#                   4) Boolean flag for whether or not the widget shows time
#                      inputs.
#                   See lib54.tmpl and ibex6a.tmpl for more details.
#
#    finish_func: Allows the programmer to specify the name of a JS function
#                 to be called by the calendar widget (and the time entry
#                 fields) upon successful validation of the time provided by
#                 the user.  Prefix and timestamp value are passed to this
#                 function.  This input is ignored for fields that are set to
#                 display only
#
#   allow_blank_entry: If this flag is specified, the widget will allow the
#                      user to enter a completely blank date/time, even if
#                      a minimum allowable time is specified.
#
#     required_fields:   Minimum required field to pass validation. Use one of the
#                 field type constants. For example, if MONTH is passed in,
#                 YEAR and MONTH are required, but DAY, HOURS, and MINUTES are
#                 not required. Use 0 to set no required fields. If any non-zero
#                 value is passed in that does not match one of the field type
#                 constants, all fields will be required.
#                 (Default is all fields required.)
#
#     expand_ymd: Allows the programmer to override the default format- and
#                 type-determined field hide/show feature to force the year,
#                 month, and day fields to be hidden or shown automatically.
#                 Typically in long widgets these fields are hidden until the
#                 user clicks on the calendar widget.
#
#    no_calendar: Hides the calendar widget.
#
#   Out of these keys, only datetime (and its value) is required.
sub short_widget {
  my $opts = shift;
  $opts->{'datetype'} = "short";
  return _create_widget($opts);
}

# Create a "long" widget, which is the same as above but includes time as well.
#
# Parameters:
#   See parameters information for the short_widget subroutine.
sub long_widget {
  my $opts = shift;
  $opts->{'datetype'} = "long";
  return _create_widget($opts);
}

# Create a "short" display-only widget, which is the same as what you would
# get from the short_widget() subroutine, but this method tells the object
# and the tmpl that the date being fed to it will be used for display
# purposes only...  It won't have select/text boxes or the calendar widget,
# it will just show the date.
#
# This could come in handy if the application ever moves to a user-selectable
# date format that is to be applied system-wide.
#
# Parameters:
#   See parameters information for the short_widget subroutine.
sub short_display {
  my $opts = shift;
  $opts->{'displayonly'} = 1;
  return short_widget($opts);
}

# Same as above, but display includes time as well.
#
# Parameters:
#   See parameters information for the short_widget subroutine.
sub long_display {
  my $opts = shift;
  $opts->{'displayonly'} = 1;
  return long_widget($opts)
}

# "Internal" routine to create a widget, called by short_widget or long_widget.
#
# Parameters:
#   $opts: Reference to hash of options
#   See parameters information for the short_widget subroutine.
sub _create_widget {
  my $opts = shift;

  # We may be able to return a cached widget if we've already got
  # a widget created with these parameters but using a different prefix

  # Have to pull date format each time in case site settings were
  # changed but this library is still cached
  my $IDB         = IBEX::DB->allocate();
  my $date_format = ($IDB->select_row("SELECT dateformat FROM org WHERE site=$IBEX::AUTH::USER_SITE"))->{'dateformat'};
  $date_format ||= "[MMM][dd][yyyy] [HHmm]";
  $opts->{'date_format'} = $date_format;

  # Hash key based on all parameters that are not used to uniquely
  # identify rendered HTML elements (prefix)
  my $key = join(',', map { "$_:$opts->{$_}" }
                   grep { $_ ne 'prefix' }
                   sort { $a cmp $b } keys(%{$opts})
  );
  my $prefix = $opts->{'prefix'};

  # If the cached widget has been found...
  if ($widget_cache{$key}) {

    # Get it and replace the prefix placeholder with the desired prefix
    # for the new widget being requested
    my $cached_widget = $widget_cache{$key};
    $cached_widget =~ s/\[PREFIX\]/$prefix/g;
    return $cached_widget;
  }

  # Need to be sure date and time separators are in place if if display-only
  # mode has been turned on
  if ($opts->{'displayonly'}) {
    $date_format =~ s/\]\[/\]\[datesep\]\[/g;
    $date_format =~ s/HHmm/HH\]\[timesep\]\[mm/g;
  }

  # Reports and admin screens may need to modify year selection ranges
  my ($beg_year, $end_year) = ($CUR_YEAR - $YEARS_BACK, $CUR_YEAR + $YEARS_FORWARD);

  if (int($opts->{'beg_year'})) {
    if (int($opts->{'end_year'})) {

      # If the beg_year and end_year are valid, change beginning and ending
      # year to the specified years
      ($beg_year, $end_year) = ($opts->{'beg_year'}, $opts->{'end_year'});
    }
    else {
      # If beg_year is valid, change the beginning year to the specified year
      # and change the ending year to the current year
      ($beg_year, $end_year) = ($opts->{'beg_year'}, $CUR_YEAR);
    }
  }
  # Otherwise, if end_year is valid, change the ending year to the specified
  # year
  elsif (int($opts->{'end_year'})) {
    $end_year = $opts->{'end_year'};
  }

  # Set the year ranges to the new range
  $ranges{ YEAR() } = [ $beg_year, $end_year ];

  # If this widget is going to use free text fields, convert our HHmm (hour and
  # minute grouped) format into [HH][timesep][mm] and convert [MMM]
  # (3-character abbreviated month) into [MM] (two digit month).
  if ($opts->{'type'} eq 'F') {
    $date_format =~ s/\[HHmm\]/\[HH\]\[timesep\]\[mm\]/;
    $date_format =~ s/\[MMM\]/\[MM\]/;
  }

  # If this widget has been told to split apart hours and minutes in the time
  # group, convert our HHmm (hour and minute grouped) format into [HH][mm].
  # [timesep] is left out here because it would already be in the format if
  # this were a free text input, which already breaks these apart (see above)
  # and if it is a select input, we do not want to include the time separator.
  if ($opts->{'split_time'}) {
    $date_format =~ s/\[HHmm\]/\[HH\]\[mm\]/;
  }

  my $dt_entry_object;

  # Long format (date and time)
  if ($opts->{'datetype'} eq 'long') {
    $opts->{'format'} = $date_format;
    $dt_entry_object = IBEX::LocalizedDateTimeEntry->new($opts);
  }
  # Short format (date only)
  else {
    # Need to strip out [HH.*mm] for short dates, and the content being
    # stripped could be either [HHmm] or [HH][timesep][mm], depending on
    # type and display-only parameters.
    $date_format =~ s/\]\s*\[HH.*mm\]$/\]/;
    $opts->{'format'} = $date_format;
    $dt_entry_object = IBEX::LocalizedDateTimeEntry->new($opts);
  }

  # Set the prefix and type and return the rendered widget if object creation
  # was successful, otherwise return messages for the errors encountered.
  if ($dt_entry_object) {
    $dt_entry_object->set_prefix($opts->{'prefix'});
    $dt_entry_object->set_type($opts->{'type'});

    # Labels are only turned on with free text boxes.  The purpose of a number
    # being entered with a select box is, we believe, obvious.
    if ($opts->{'type'} eq $FREE_TEXT) {
      $dt_entry_object->use_labels(1);
    }
    # Turn maximum range value off for select boxes, unless it was provided to
    # the constructor.  This is done to eliminate the default one hour into the
    # future maximum range on select boxes.
    elsif ((!$opts->{'max'}) &&
             ($opts->{'format'} =~ /\[HHmm\]/)) {
      $dt_entry_object->{'max'} = undef;
    }

    # Most fields use blank first rows (to allow empty values), but this is not
    # the case with reports.  Override this behavior if the no_blanks flag is
    # specified.
    if ((!$opts->{'no_blanks'}) &&
        ($opts->{'format'} !~ /\[HHmm\]/)) {
      $dt_entry_object->use_blank_first_row(1);
    }

    # Turn off any kind of setup if necessary
    if ($opts->{'custom_setup'}) {
      $dt_entry_object->custom_setup(1);
    }
    # Else turn off auto setup of the calendar widget if necessary.
    elsif ($opts->{'no_setup'}) {
      $dt_entry_object->no_auto_setup(1);
    }
    # Else don't display the calendar widget
    elsif ($opts->{'no_calendar'}) {
      $dt_entry_object->no_calendar(1);
    }

    # Turn on display-only mode if necessary.
    if ($opts->{'displayonly'}) {
      $dt_entry_object->displayonly(1);
    }
    # Some settings are ignored for display-only use
    else {
      if ($opts->{'finish_func'} =~ /\S/) {
        $dt_entry_object->set_finish_func($opts->{'finish_func'});
      }

      my $allow_blank_entry = exists $opts->{'allow_blank_entry'} ? $opts->{'allow_blank_entry'} : 0;
      $dt_entry_object->allow_blank_entry($allow_blank_entry);

      my $required_fields = exists $opts->{'required_fields'} ? $opts->{'required_fields'} : 0;
      $required_fields = $suffixes{$required_fields} if exists $suffixes{$required_fields};
      $dt_entry_object->set_required_fields($required_fields);

      my $allow_partial_dates = exists $opts->{'allow_partial_dates'} ? $opts->{'allow_partial_dates'} : 0;
      $dt_entry_object->allow_partial_dates($allow_partial_dates);

      if ($opts->{'expand_ymd'} =~ /\S/) {
        $dt_entry_object->set_expand_ymd_flag($opts->{'expand_ymd'});
      }
      if ($opts->{'show_unknown'}) {
        $dt_entry_object->show_unknown(1);
      }
    }

    my $output = $dt_entry_object->display_entry();

    # Replace the prefix with a known placeholder and cache the widget
    my $store_widget = $output;
    $store_widget =~ s/\Q$prefix/[PREFIX]/g;
    $widget_cache{$key} = $store_widget;

    return $output;
  }
  else {
    return errmsg();
  }
}
