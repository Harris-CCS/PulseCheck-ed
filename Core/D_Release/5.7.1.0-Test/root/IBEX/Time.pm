use strict;

# Package: IBEX::Time
#
# Purpose: Time handling, display, and manipulation.
#
# Methods: new
#          abbrev_months
#          abbrev_days
#          add_days
#          add_hours
#          add_minutes
#          convert_to_gmt_timestamp
#          date2str
#          datestamp
#          datetime_str
#          days_in_month
#          diff_calendar_days
#          diff_minutes
#          diff_seconds
#          formatted_times
#          formatted_timezone_change
#          full_days
#          full_months
#          get_utc_timestamp
#          injection_infusion_date_times
#          is_dst
#          is_leap_year
#          is_sane_date
#          last_month_range
#          last_quarter_range
#          last_week_range
#          length_of_stay
#          minutes_to_los
#          parse_time_info
#          seconds_to_los
#          short_date
#          short_date_time
#          short_time
#          site_localtime
#          site_utc_time
#          site_time
#          sql_date
#          sql_datetime
#          sql_datetime_to_timestamp
#          subtract_days
#          subtract_hours
#          subtract_minutes
#          timestamp
#          timestamp_no_seconds
#          utc_offset
#          _add_time
#          _days
#          _diff
#          _format_strftime
#          _invalid_date_string
#          _months
#          _time
#          _units_to_los
#
# Tests:   IBEX_Time.t

package IBEX::Time;
use IBEX::AUTH;
use Time::Local;
use POSIX qw(strftime setlocale LC_ALL LC_CTYPE ceil);

# SECOND: The second is the duration of 9,192,631,770 periods of the
# radiation corresponding to the transition between the two hyperfine
# levels of the ground state of the caesium-133 atom. This definition
# refers to a caesium atom at rest at a temperature of 0 K.

# MINUTE: A minute is a unit of time equal to 1/60th of an hour and to
# 60 seconds.

# HOUR: In modern usage, an hour is a unit of time 60 minutes, or 3,600
# seconds in length. It is approximately 1/24 of a median Earth day. An
# hour likely contains 60 minutes due to influences from the Babylonians,
# who used a base-60 counting system.

# DAY: A day is a unit of time equal to 24 hours. It is not an SI (International
# System of Units) unit but it is accepted for use with SI. The SI unit of
# time is the second. The term comes from the Old English daeg, with similar
# terms common in all other Indo-European languages, such as dies in Latin
# and dive in Sanskrit. International System of Units (SI) A day is defined
# as 86,400 seconds, which makes the SI day last exactly 794,243,384,928,000
# periods of caesium-133 atom transitions. In the 19th century it had also
# been suggested to make a decimal fraction (E-4 or E-5) of an astronomic
# day the base unit of time. This was an afterglow of decimal time and calendar,
# which had been given up already.

use constant SECONDS_IN_MINUTE => 60;
use constant MINUTES_IN_HOUR   => 60;
use constant HOURS_IN_DAY      => 24;
use constant SECONDS_IN_HOUR   => MINUTES_IN_HOUR * SECONDS_IN_MINUTE;
use constant SECONDS_IN_DAY    => SECONDS_IN_HOUR * HOURS_IN_DAY;
use constant DIVISORS          => {
  'S' => 1,
  'M' => SECONDS_IN_MINUTE,
  'H' => SECONDS_IN_HOUR,
  'D' => SECONDS_IN_DAY,
};

use constant CURRENT_LOCALE => setlocale(LC_CTYPE);

use constant {
  SHORT_DATE_FLAG => 'short_date',
  LONG_DATE_FLAG  => 'long_date',

  ## Formats for the various date/time stamps
  TIME_STAMP_FORMAT            => '%Y%m%d%H%M%S',
  TIME_STAMP_NO_SECONDS_FORMAT => '%Y%m%d%H%M',
  DATE_STAMP_FORMAT            => '%Y%m%d',

  ## Text for an unknown date
  UNKNOWN => 'Unknown',
};

# Cache month and day names for a given format so they aren't regenerated on
# every call to month or day routines
our ( %month_cache, %day_cache ) = ();

# Generate some timezone values once

use Socket;
our ( $server_ip, $server_use_dst );
{

  # Identufy the IP other computers will use to access ports/etc on this machine
  my $server_name = (gethostbyname('localhost'))[0];
  my $packed_ip = gethostbyname($server_name);
  if (defined $packed_ip) {
    $server_ip = inet_ntoa($packed_ip);
  }

  # Any date that is known to always be within the DST date rage will return
  # an isDst value that can be used to identify the 'use DST' setting.
  $server_use_dst = ( localtime ( timelocal ( 1, 0, 0, 1, 6, 110 ) ) )[8];
}

#
# Method:  new
#
# Purpose: provide a data object for use in the IBEX::Time methods
#          that provides site/timezone distinctions
#
# Returns: IBEX::Time object
#
sub new {
  my ( $class, $site, $time ) = @_;
  my $self = bless {
    'site_time' => $time || time(),
    'site'      => $site,
  }, $class;
  $self->{'base_time'} = $self->{'site_time'};
  $self;
}


# Retrieve the abbreviated (3 character) month names for each of the 12
# months, or just the abbreviated name for one month (indexed 0-11).
# Supports international month strings
#
# Parameters:
#    0: The specific month number, if desired.
#
# Note that if a month number is specified but is less than 0 or greater
# than 11, an empty string is returned.
sub abbrev_months {
  return '' if ( ( $_[0] < 0 ) || ( $_[0] > 11 ) );
  return _months( '%b', ( (@_) ? $_[0] : -1 ) );
}

# Retrieve the abbreviated (3 character) names for the days in the week.
#
# Parameters:
#    0: Day number (optional) 0-6 for Sun-Sat.
sub abbrev_days {
  return _days( '%a', ( (@_) ? $_[0] : -1 ) );
}

# Given an amount of time (in days) and a starting date/time, adds the days to the start date/time.
#
# Parameters:
#   0 : The amount of time (in days) to be added.
#   1 : (optional) The starting date/time to which the days are added.
#         If no date is provided, the current time is used.
#
# Returns:
#   The new date/time, the length of which is the same as the passed-in date/time.
sub add_days {
  return '' if $_[0] =~ /-/;
  return _add_time( 'D', @_ );
}

# Given an amount of time (in hours) and a starting date/time, adds the hours to the start date/time.
#
# Parameters:
#   0 : The amount of time (in hours) to be added.
#   1 : (optional) The starting date/time to which the hours are added.
#         If no date/time is provided, the current date/time is used.
#
# Returns:
#   The new date/time, the length of which is the same as the passed-in date/time.
sub add_hours {
  return '' if $_[0] =~ /-/;
  return _add_time( 'H', @_ );
}

# Given an amount of time (in minutes) and a starting date/time, adds the minutes to the start date/time.
#
# Parameters:
#   0 : The amount of time (in minutes) to be added.
#   1 : (optional) The starting date/time to which the minutes are added.
#         If no date/time is provided, the current date/time is used.
#
# Returns:
#   The new date/time, the length of which is the same as the passed-in date/time.
sub add_minutes {
  return '' if $_[0] =~ /-/;
  return _add_time( 'M', @_ );
}

## Method: compare_timestamps
##
## Purpose: Check if 2 timestamps are equal or not
##
## Parameters: 0 - The first timestamp
##             1 - The second timestamp
##
## Returns: true if timestamps are equal, false otherise
sub compare_timestamps {
  my $time1 = shift;
  my $time2 = shift;

  return $time1 == $time2;
}



## Method: convert_to_gmt_timestamp
##
## Purpose: Convert a local ibex timestamp with gmt offset to a UTC timestamp
##
## Parameters: 0 - The date/time stamp that will be converted
##
## Returns: A 14 char timestamp string
sub convert_to_gmt_timestamp {
  my $offset_string = shift;

  my ( $utc_time, $direction, $hours, $mins ) = unpack( 'A14A1A2A2', $offset_string );

  if ( $direction eq '-' ) {
    $utc_time = add_hours($hours, $utc_time) if ( int($hours) );
    $utc_time = add_minutes($mins, $utc_time) if ( int($mins) );
  }
  elsif ( $direction eq '+' ) {
    $utc_time = subtract_hours($hours, $utc_time) if ( int($hours) );
    $utc_time = subtract_minutes($mins, $utc_time) if ( int($mins) );
  }

  return $utc_time;
}

# Given a date, turn it into a string.
# Supports international date/time formatting.
#
# Parameters:
#    0: date_string: The date string
#       Format: (ibex number) 20060418081605
#               at the minimum, the year portions
#               of the string are required.
#    1: no_day_name: Boolean flag.  If true, the abbreviated day name
#                    is suppressed from the output.  This is only the
#                    case for the English US locale...  Others get
#                    whatever %c gives 'em.
#    2: show_seconds: Boolean flag.  If true, seconds are displayed.
#                     This is only the case for the English US locale...
#                     Others get whatever %c gives 'em.
#
# Note that this does not call _invalid_date_string for validity
# checking, because the value passed in can be as short as 4 characters.
#
# Also note: a string with an odd number of digits is considered invalid
#
# %a: Abbreviated weekday name
# %b: Abbreviated month name
# %d: Day of the month (decimal 1-31)
# %Y: Year including century
# %H: Hour (0-23)
# %M: Minute (0-59)
#
sub date2str {
  my ( $date_string, $no_day_name, $show_seconds ) = @_;

  # Remove 8 or 10 trailing zeroes from date_string if present, because reports
  # dealing with a specific month out of the year will often pass in a
  # string in the format YYYYMM00000000 (or YYYY0000000000 if only year.)
  $date_string =~ s/0{8}(?:00)?$//;

  my $date_length = length $date_string;
  return '' if $date_length % 2;
  return $date_string if $date_length == 4;

  return '' unless is_sane_date($date_string);

  my ( $year, $month, $day, $hour, $min, $sec ) = unpack( 'A4A2A2A2A2A2', $date_string );

  my $fmt = ( $date_length > 6 ) ? $no_day_name ? '%b %d,' : '%a %b %d,' : '%b';
  if ( $date_length > 6 ) {
    return '' if ( !( int($year) && int($month) && int($day) ) );
  }
  else {
    return '' if ( !( int($year) && int($month) ) );

    # Fun strftime feature.  If day is not at least 1, month name will
    # come back as previous month when only fed month and year.
    $day = 1;
  }

  if ( CURRENT_LOCALE =~ /English_United States/ ) {
    $fmt .= ' %Y';

    # Add time format if at least an hour value was passed in (midnight problem)
    if ( length $date_string > 8 ) {
      $fmt .= ' %H:%M';
      $fmt .= ':%S' if $show_seconds;
    }
  }
  else {
    $fmt = "%c";
  }

  _format_strftime( { 'type' => LONG_DATE_FLAG, 'fmt' => $fmt, 'no_day_name' => $no_day_name, 'show_seconds' => $show_seconds, 'date_string' => $date_string },
    $sec, $min, $hour, $day, $month - 1, $year - 1900 );
}

## Method: datestamp
##
## Purpose: Get a date stamp in the format YYYYMMDD
##
## Parameters:  0: time (optional) The Perl-format time
##                 This should be the number of seconds elapsed from the system
##                 epoch, to the date/time that you are converting.  DO NOT
##                 use an ibex number.
##
## Returns: The date for the requested time
##
## Note: If a passed-in time is invalid, the return value will be an
##       empty string.
sub datestamp {
  return _time( DATE_STAMP_FORMAT, $_[0] )
}

# Returns a formatted version of the current date and time,
# or a passed in date and time (in Perl format).
# Supports international date/time formatting.
#
# Parameters:
#    0: date/time (optional) The Perl format time that should
#       be converted to a formatted date/time string.  This
#       should be the number of seconds elapsed from the system
#       epoch, to the date/time that you are converting.  DO NOT
#       use an ibex number.  If you want to convert an ibex number
#       to a formatted date/time string, call the date2str subroutine.
#
#       Perl format times passed into this subroutine look something
#       like this: 1044152331 (Sat Feb 01 2003 20:18).
sub datetime_str {
  return date2str( timestamp( $_[0] ) );
}

# Retrieve the number of days in each month for the current year or a
# specific year, or just the number of days in a specific month (indexed 0-11).
#
# Parameters
#    0: The specific month number, if desired.
#    1: The specific year, if desired.
#
# Note that if a month number is specified but is less than 0 or greater
# than 11, an empty string is returned.
sub days_in_month {
  return '' if ( ( $_[0] < 0 ) || ( $_[0] > 11 ) );
  my @month_days = ( 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 );
  my $YY = $_[1] || ( localtime(time) )[5] + 1900;
  if ( is_leap_year($YY) ) {
    $month_days[1] = 29;
  }
  return (@_) ? $month_days[ $_[0] ] : @month_days;
}

# Given two date strings, calculate the difference between them (in calendar days).
#
# Parameters:
#    0: start_date: The start date string
#    1: end_date:   (optional) The end date string.  If not provided, the
#                   current time is used
#
#    Both of these date strings should be in the format "YYYYMMDD(HHmmSS)?"
#    (hours, minutes, and seconds are optional)
#
# If either of the dates are invalid, an empty string is returned.
# (See is_sane_date subroutine documentation for criteria.)
sub diff_calendar_days {
  my $start_date = shift;
  my $end_date   = shift || timestamp();

  $start_date = substr($start_date, 0, 8) . "000000";
  $end_date   = substr($end_date, 0, 8) . "000000";

  return ''
    unless ( is_sane_date($start_date) || is_sane_date($end_date) );

  return _diff( 'D', $start_date, $end_date );
}

# Given two date strings, calculate the difference between them (in minutes).
#
# Parameters:
#    0: start_date: The start date string
#    1: end_date:   (optional) The end date string.  If not provided, the
#                   current time is used
#    2: round:      (optional) Passed to the _diff routine if the result
#                   to be rounded correctly.
#
#    Both of these date strings should be in the format "YYYYMMDDHHmm(SS)?"
#    (seconds are optional)
#
# If either of the dates are invalid, an empty string is returned.
# (See is_sane_date subroutine documentation for criteria.)
sub diff_minutes {
  my $start_date = shift;
  my $end_date   = shift || timestamp();
  my $round      = shift;

  return ''
    unless ( is_sane_date($start_date) || is_sane_date($end_date) );

  return _diff( 'M', $start_date, $end_date, $round );
}

# Given two date strings, calculate the difference between them (in seconds).
#
# Parameters:
#    0: start_date: The start date string
#    1: end_date:   (optional) The end date string.  If not provided, the
#                   current time is used
#    2: round:      (optional) Passed to the _diff routine if the result
#                   to be rounded correctly.
#
#    Both of these date strings should be in the format "YYYYMMDDHHmm(SS)?"
#    (seconds are optional)
#
# If either of the dates are invalid, an empty string is returned.
# (See is_sane_date subroutine documentation for criteria.)
sub diff_seconds {
  my $start_date = shift;
  my $end_date   = shift || timestamp();
  my $round      = shift;

  return ''
    unless ( is_sane_date($start_date) || is_sane_date($end_date) );

  return _diff( 'S', $start_date, $end_date, $round );
}

# Retrieve the formatted time values for the current time,
# or a passed in time in Perl format.
#
# Parameters
#    0: (optional) Time to format.
#       This should be the number of seconds elapsed from the system
#       epoch, to the date/time that you are converting.  DO NOT
#       use an ibex number.
#
#       Perl format times passed into this subroutine look something
#       like this: 1044152331 (Sat Feb 01 2003 20:18).
#
#       If the time passed in is not in the correct format, or outside
#       of the valid range, an empty array is returned.
sub formatted_times {
  my $time = shift;

  my $site = ref $time ? $time->{'site'} : 0;
  my ( $sec, $min, $hour, $day, $month, $year ) = ( site_localtime( $site, $time || time() ) )[ 0 .. 5 ];
  $month++;
  foreach ( $month, $day, $hour, $min, $sec ) {
    $_ = sprintf( "%02d", $_ );
  }
  if ( ( $sec == 0 )
    && ( $min == 0 )
    && ( $hour == 0 )
    && ( $day == 0 )
    && ( $month == 1 )
    && ( $year == 0 ) )
  {
    return ();
  }
  else {
    return ( $sec, $min, $hour, $day, $month, $year + 1900 );
  }
}

# Given a datetime string from a timezone different than the site timezone,
# convert the datetime string to the new timezone.
#
# Important Notes:
#     This routine is a first attempt at making a generic function to handle
#     a timezone conversion. However, there are a few expectations for the
#     input data supplied. 
#     The format specifiers must be in the following list:
#     d, H, m, M, S, Y, and Z. Other specifiers may be added in the future.
#     Additionally, all of these must currently be provided. If you don't
#     have a timezone, then one must post-pended to the string.
#     The time zone must be three chars in length and be defined in
#     Time::Zone. 
#     The delimiters must be in the following list: '-', ':', ' ', and '/'.
#     The space must be a single space. Likewise to the specifiers, other 
#     delimiters may be added in the future. 
#     The year supplied must be four digits long and the other values two
#     digits, except time zone.
#     Most importantly, the formatting defined in $format must be in
#     agreement with the datetime string $full_date_str.
#
#     Any error in input data or processing will return the original string.                  
#
# Parameters:
#    0: full_date_str: The start date time string
#    1: format:        The ANSI/ISO formatted character string
#                      suitable for printing
#    2: site:          Site
#    3: no_trim:       (Optional) True value will keep the timezone
#                      False value (default) will trim the timezone
#
# Return:
#    Sucess: Formatted datetime string updated for new timezone
#    Failure: Original string based upon $no_trim setting
#
# 
sub formatted_timezone_change {
  my ($full_date_str, $format, $site, $no_trim) = @_;

  require Time::Zone;
  require Time::Local;

  # get the values from the input strings
  my @datetime_vals = split /[-:\s\/]/, $full_date_str;
  my @datetime_fmt  = split /[-:\s\/]/, $format;

  my ($day, $hour, $month, $min, $sec, $year, $tz);
  my $datetime_map = {'d' => \$day,
                      'H' => \$hour,
                      'm' => \$month,
                      'M' => \$min,
                      'S' => \$sec,
                      'Y' => \$year,
                      'Z' => \$tz,
                     };

  # set error return string based upon $no_trim setting
  my $errorResult = $full_date_str;
  unless ($no_trim) {
    $errorResult =~ s/(:\d{2}\s)([\w\s]+)$/$1/;
  }

  # loop through each format specifier 
  foreach my $item (@datetime_fmt) {
    my $format_letter = substr($item, 1, 1);
    if (substr($item, 0, 1) ne '%' || !$datetime_map->{$format_letter}) {
      return $errorResult;
    }
    ${$datetime_map->{$format_letter}} = shift @datetime_vals;
  }

  # validate each date time value from $full_date_str
  if ($day !~ /^\d{2}$/ || $hour !~ /^\d{2}$/ || $month !~ /^\d{2}$/ || $min !~ /^\d{2}$/ || $sec !~ /^\d{2}$/ || $year !~ /^\d{4}$/ || $tz !~ /^\w{3}$/) {
    return $errorResult;
  }
  # subtract one to handle month's wackiness
  $month--;
  # convert to epoch time
  my $time = timegm( $sec, $min, $hour, $day, $month, $year );

  # get the timezone offset in seconds of the given timezone
  my $tz_offset_secs = Time::Zone::tz_offset($tz);
  return $errorResult unless $tz_offset_secs; #since we're not in Greenwich, should be non-zero
  # subtract the calculated offset from the starting epoch to get the actual epoch
  $time -= $tz_offset_secs;

  # create a new Time object for input to the _time() function
  my $obj = IBEX::Time->new($site, $time);
  # get the formatted result string
  my $result = _time( $format,  $obj );

  # compare returned string to input string
  # may want to revist the 'if' condition of this block when time permits
  if ($result eq $full_date_str) {
    # get local timezone offset and add it to the epoch
    my $local_tz_offset = Time::Zone::tz_local_offset();
    $result = POSIX::strftime($format, gmtime($time + $local_tz_offset));
  }

  # trim the timezone info if necessary
  unless ($no_trim) {
    $result =~ s/(:\d{2}\s)([\w\s]+)$/$1/;
  }

  return $result;
}

# Retrieve the full-length names for the days in the week.
#
# Parameters:
#    0: Day number (optional) 0-6 for Sunday-Saturday.
sub full_days {
  return _days( '%A', ( (@_) ? $_[0] : -1 ) );
}

# Retrieve the full month names for each of the 12 months, or just the
# name for one month (indexed 0-11). Supports international month
# strings
#
# Parameters:
#    0: The specific month number, if desired.
#
# Note that if a month number is specified but is less than 0 or greater
# than 11, an empty string is returned.
sub full_months {
  return '' if ( ( $_[0] < 0 ) || ( $_[0] > 11 ) );
  return _months( '%B', ( (@_) ? $_[0] : -1 ) );
}

## Method: get_utc_timestamp
##
## Purpose: Convert a local ibex timestamp with gmt offset to a UTC timestamp
##
## Parameters: 0 - The date/time stamp that will be converted
##
## Returns: A 14 char timestamp string
sub get_utc_timestamp {
  my $offset_string = shift;

  return substr $offset_string, 0, 14;
}


##############################################################################
#
# Given a date/time string, return the appropriate display- and web service-
# formatted values for E/Point injection and infusion.
#
# Parameters:
#    0: date_string: The date string
#       Format: (ibex number) 20060418081605
#               The string should be in the format "YYYYMMDDHHmm(SS)?"
#               (seconds are optional)
#
#       If this date is invalid, an array of empty values is returned.
#       (See is_sane_date subroutine documentation for criteria.)
#       is_sane_date is called to verify date validity
#
# Returns:
#    0: Formatted display date/time
#    1: Formatted web service date/time
#############################################################################
sub injection_infusion_date_times {
  my $date_string = shift;

  return ( '', '' ) unless ( is_sane_date($date_string) );
  my ( $year, $month, $day, $hour, $min ) = unpack( 'A4A2A2A2A2', $date_string );

  $month -= 1;
  $year  -= 1900;

  # Times and dates for display are generated based on locale settings
  # Times and dates for the web service must be in a specific format
  # (MM/DD/YYYY HH:MM)
  my $display_time_fmt = ( CURRENT_LOCALE =~ /English_United States/ ) ? '%H:%M' : '%X';
  my $display_time_val = strftime( $display_time_fmt, 0, $min, $hour, $day, $month, $year );
  my $websvc_time_val  = strftime( '%H:%M',           0, $min, $hour, $day, $month, $year );

  my $display_date_val = _format_strftime( { 'type' => SHORT_DATE_FLAG }, 0, 1, 1, $day, $month, $year );
  my $websvc_date_val = strftime( '%m/%d/%Y', 0, 1, 1, $day, $month, $year );

  my $display = join( ' ', $display_time_val, $display_date_val );
  my $websvc  = join( ' ', $websvc_date_val,  $websvc_time_val );

  return ( $display, $websvc );
}

##############################################################################
#
# Given an optional epoch time value, determine if it is during daylight
# savings time.
#
# Parameters:
#    0: time - (Optional) This should be the number of seconds elapsed from the system
#              epoch
#
# Returns:
#    0: time does not occur during DST
#    1: time occurs during DST
#
# No validation is done in the event of a provided input param.
# If no time param is provided, will use current time. If used in combination
# with a date time string, it is preferrable to convert the date time string 
# to an epoch.
#############################################################################
sub is_dst {
  my $time = shift || time();

  return (localtime($time))[8];
}

# Return 1 or 0 based on whether or not a given year is a leap year.
#
# Parameters
#    0: (optional) A year, in the form YYYY.  If not provided, the
#       current year is used.
# TEST: lib40_is_leap_year.t
sub is_leap_year {
  my $YY = shift || ( localtime(time) )[5] + 1900;
  return ( ( $YY % 4 == 0 ) && ( ( $YY % 100 != 0 ) || ( $YY % 400 == 0 ) ) )
    ? 1
    : 0;
}

################################################################################
#                                                                              #
#   Subroutine for deciding whether or not a date string represents            #
#   a valid date.  Checks to ensure that the string only contains numbers,     #
#   the string length is at least 4, and that year, month, (and day if string  #
#   is 6 digits or more) are all within a valid range                          #
#                                                                              #
#   Modified to replace _invalid_date_string by accepting a time component of  #
#   hours, minutes, and seconds.  The input string must be at least 6 digits.  #
#                                                                              #
#   TEST: lib40_is_sane_date.t                                                 #
#                                                                              #
################################################################################
sub is_sane_date {
  my $date = shift;

  if ($date =~ /\D/ || length($date) < 4 || length($date) % 2) {
    return 0;
  }
  my $curr_y = (localtime)[5] + 1900;
  my ( $y, $m, $d, $hh, $mm, $ss ) = unpack 'A4A2A2A2A2A2', $date;
  return 0 unless $y >= 1800 and $y <= ( $curr_y + 30 );
  if (length($date) > 4) {
    return 0 unless $m > 0 and $m < 13;
  }
  if ( length($date) > 6 ) {
    return 0 unless $d >= 1 && $d <= IBEX::Time::days_in_month($m-1, $y);
  }
  return 1;
}

# Given an ibex date this routine will return the date range of the previous
# month.
#
# Parameters:
#    0: ibex date - in the format "YYYYMMDDHHmmss"
#
# Returns a list containing the from date and thru date.
sub last_month_range {
  my $date = shift;

  my ($year, $month, $day, $hour, $min, $sec) = IBEX::Time::parse_time_info($date);
  $month--;

  unless($month) {
    $month = 12;
    $year--;
  }

  my $year_month = $year . sprintf('%02d', $month);

  return (
    $year_month . '01000000',
    $year_month .  IBEX::Time::days_in_month($month - 1, $year) . '235959',
  );
}

# Given an ibex date this routine will return the date range of the previous
# quarter.
#   Quarters: January-March, April-June, July-September, October-December
#
# Parameters:
#    0: ibex date - in the format "YYYYMMDDHHmmss"
#
# Returns a list containing the from date and thru date.
sub last_quarter_range {
  my $date = shift;

  my ($year, $month, $day, $hour, $min, $sec) = IBEX::Time::parse_time_info($date);

  my @quarters = ([1, 3], [4, 6], [7, 9], [10, 12]);
  my $quarter;
  if ($month <= $quarters[0]->[1]) {
    $quarter = $quarters[-1];
    $year--;
  } else {
    foreach my $q (reverse @quarters) {
      $quarter = $q;
      last if ($q->[1] < $month);
    }
  }

  return (
    $year . sprintf('%02d', $quarter->[0]) . '01000000',
    $year . sprintf('%02d', $quarter->[1]) . IBEX::Time::days_in_month($quarter->[1]-1, $year) . '235959',
  );
}

# Given an ibex date this routine will return the date range of the previous
# week.
#   Week: Sunday - Saturday
#
# Parameters:
#    0: ibex date - in the format "YYYYMMDDHHmmss"
#
# Returns a list containing the from date and thru date.
sub last_week_range {
  my $date = shift;

  my ($year, $month, $day, $hour, $min, $sec) = IBEX::Time::parse_time_info($date);

  my $time = timelocal("", "", "", $day, $month - 1, $year);

  my $thru_date = IBEX::Time::subtract_days((localtime($time))[6] + 1, $date);
  substr($thru_date, 8, 14, '235959');

  my $from_date = IBEX::Time::subtract_days(6, $thru_date);
  substr($from_date, 8, 14, '000000');

  return($from_date, $thru_date);
}

# Retrieve the LOS for a patient.  Returns an array with hours, minutes, and
# the calculated losecs value.
#
# Parameters:
#    0: deptdate: Value from pat table's deptdate column.  This should be
#                  in the format "YYYYMMDDHHmm(SS)?"  (Seconds are optional)
#
# Returns an empty array if the value passed in is not a valid date string.
# (See is_sane_date subroutine documentation for criteria.)
sub length_of_stay {
  my $deptdate = shift;
  return () unless is_sane_date($deptdate);
  my $LOSsecs = diff_seconds($deptdate);
  my $hours   = int( $LOSsecs / SECONDS_IN_HOUR );
  my $minutes = sprintf( "%02d", ( $LOSsecs % SECONDS_IN_HOUR ) / SECONDS_IN_MINUTE );
  return ( $hours, $minutes, $LOSsecs );
}

# Return the formatted LOS string generated from minutes.
# (Pass in 58, this will return ":58", pass in 289, this will return "4:49")
#
# Parameters:
#    0: The number of minutes for a patient's LOS
sub minutes_to_los {
  return _units_to_los( 'M', $_[0] );
}

# Retrieve the year, month, day, hours, minutes, and (optionally) seconds
# from a 14- (or 12-) character string with the format YYYYMMDDHHMM(SS)?
# If a 12 character string is provided, seconds returned will always be 00.
#
# Parameters:
#    0: input_string: The 12- or 14-character string
#    1: skip_check: Set to true if the input string should not be checked
#       for validity with _invalid_date_string.  This check is performed by
#       default. Turned on when parse_time_info is called from
#       _invalid_date_string subroutine, in order to prevent an infinite
#       loop.
#
# Note that if the length of the string is not 12 or 14 characters, an
# empty array is returned.  (Assuming that validity checking has not been
# turned off.)
sub parse_time_info {
  my $input_string = shift;
  my $skip_check = shift || 0;
  if ( !$skip_check ) {
    return ()
      unless is_sane_date($input_string);
  }
  my ( $yr, $mnth, $day, $hr, $min, $sec ) = unpack( 'A4A2A2A2A2A2', $input_string );
  return ( $yr, $mnth, $day, $hr, $min, $sec || "00" );
}

# Return the formatted LOS string generated from seconds.
# Note that the resulting hours and minutes are rounded down.  This
# means that if you pass in 3600 seconds, this subroutine will return
# "1:00", but if you pass in 3599 seconds, it will return ":59"
#
# Parameters:
#    0: The number of seconds for a patient's LOS
sub seconds_to_los {
  return _units_to_los( 'S', $_[0] );
}

# Given a date/time string, return the short date. (MM/DD/YYYY)
# Supports international date/time formatting.
#
# Parameters:
#    0: date_string (optional): The date string
#       Format: (ibex number) 20060418081605
#               at the minimum, the year, month, and day portions
#               of the string are required.
#
#       If this is not passed in, a NULL STRING will be returned
#
# Note that this does not call _invalid_date_string for validity
# checking, because the value passed in can be as short as 8 characters.
# Strings less than 8 digits long will cause this subroutine to return an
# empty string.
sub short_date {
  my $date_string = shift;
  return "" if ( !$date_string );
  return "" if ( ( $date_string =~ /\D/ ) || ( length($date_string) < 8 ) );
  my ( $year, $month, $day, $hour, $min ) = unpack( 'A4A2A2A2A2', $date_string );
  _format_strftime( { 'type' => SHORT_DATE_FLAG }, 0, 1, 1, $day, $month - 1, $year - 1900 );
}

# Given a date/time string, return the short date and time (MM/DD/YYYY HH:MM)
#
# Parameters:
#    0: date_string (optional): The date string
#       Format: (ibex number) 20060418081605
#               The string should be in the format "YYYYMMDDHHmm(SS)?"
#               (seconds are optional)
#
#       If this date is invalid, an empty string is returned.
#       (See is_sane_date subroutine documentation for criteria.)
#
#       If this is not passed in, the current date/time is used.
sub short_date_time {
  my $date_string = shift || timestamp();
  my $short_date  = short_date($date_string);
  my $short_time  = short_time($date_string);
  my $ret_val     = "$short_date $short_time";
  $ret_val =~ s/\s+$//;
  $ret_val =~ s/^\s+//;
  return $ret_val;
}

##############################################################################
#
# Given a date/time string, return the short time (HH:MM)
#
# Parameters:
#    0: date_string (optional): The date string
#       Format: (ibex number) 20060418081605
#               The string should be in the format "YYYYMMDDHHmm(SS)?"
#               (seconds are optional)
#
#       If this date is invalid, an empty string is returned.
#       (See is_sane_date subroutine documentation for criteria.)
#       is_sane_date is called to verify date validity
#
#       If this is not passed in, the current date/time is used.
#
#############################################################################
sub short_time {
  my $date_string = shift || timestamp();
  return "" unless ( is_sane_date($date_string) );
  my ( $year, $month, $day, $hour, $min ) = unpack( 'A4A2A2A2A2', $date_string );
  my $fmt;
  if ( CURRENT_LOCALE =~ /English_United States/ ) {
    $fmt = "%H:%M";
  }
  else {
    $fmt = "%X";
  }
  strftime( $fmt, 0, $min, $hour, $day, $month - 1, $year - 1900 );
}


# Method: site_localtime
#
# Purpose:
#   To be used by a serve that needs to support sites in different time
#   zones than the timezone where the server resides.
#
# Note:
#   Uses the site_time method to get the appropriate epoch time value,
#   then adjust the spting forward hour offset if the server uses DST
#   and the site tome does not.
#
# Parameters:
#   1: Site number for the timezone adjusted time
#   2: (optional) entered epoch time - should only be used for testing
#
# Returns:
#   1: the time value
our ( @site_org, @timezones ); # Timezone caching ( loaded in site_time )
sub site_localtime {
  my ( $site, $time_info ) = @_;

  # Adjust epoch time for time zone diferences
  $time_info = site_time( $site, ( ref( $time_info ) ? $time_info->{'base_time'} : $time_info ) );
  my $site_time = $time_info->{'site_time'};
  my $org = $site_org[$site];

  my ( $SS, $MN, $HH, $DD, $MM, $YY, $DW, $YD, $isDst ) = localtime( $site_time );

  # There is no need for adjustment if there is no Services Server
  # or if a timezone is not specified for the site or the server.
  unless (    $org->{'site_timezone'}
           && $org->{'services_timezone'}
           && $org->{'services_ip'} eq $server_ip ) {
    if ( wantarray ) {
      return ( $SS, $MN, $HH, $DD, $MM, $YY, $DW, $YD, $isDst );
    } else {
      return scalar localtime( $site_time );
    }
  }

  # Return the local time info if the server and site match for 'use DST'
  if (    ( $org->{'site_use_dst'} eq 'Y' && $server_use_dst )
       || ( $org->{'site_use_dst'} eq 'N' && ! $server_use_dst ) ) {
    if ( wantarray ) {
      return ( $SS, $MN, $HH, $DD, $MM, $YY, $DW, $YD, $isDst );
    } else {
      return scalar localtime( $site_time );
    }
  }

  if ( $server_use_dst ) {
    if ( $MM == 2 ) {
      # The spring forward DST adjustment needs special handling since
      # the server will go back to 1:00 if the returned time value for the
      # previous houe is not in DST. The Start month is always March and
      # the day on which it occurs is determined by the condition where the
      # previous houe is not in DST and the current hour is in DST.
      if ( $HH == 3 && $isDst != (localtime( $site_time - SECONDS_IN_HOUR ))[8] ) {
        @{$time_info->{'time_list'}} = ( $SS, $MN, 2, $DD, $MM, $YY, $DW, $YD, 0 );
        if ( wantarray ) {
          return ( $SS, $MN, 2, $DD, $MM, $YY, $DW, $YD, 0 );
        } else {
          my $localtime = scalar localtime( $site_time );
          substr ( $localtime, 12, 1 ) = '2';
          return ( $localtime );
        }
      }
    }
    # Make adjustments to site time values to be as if not in DST
    # When not in one of the transitions, the isDst 1 is the correct non-adjusted time
    if ( wantarray ) {
      if ( $isDst ) {
        return ( ( localtime( $site_time - SECONDS_IN_HOUR ))[0 .. 7], 0 );
      } else {
        return ( $SS, $MN, $HH, $DD, $MM, $YY, $DW, $YD, 0 );
      }
    } else {
      return ( scalar localtime( $isDst ? ( $site_time - SECONDS_IN_HOUR ) : $site_time ) );
    }
  }

  # The complex DST calculations are only necessary whent the site is uses DST
  # for time and the server does not/
  #
  # Determine if the adjusted date falls in DST and the spring forward transition
  #
  # Values based on the Energy Policy Act of 2005
  #
  my $DFS = ( ( $DD - 1 ) % 7 ) - $DW;
  if ( $DFS < 0 ) { $DFS += 7; }
  $DFS++;
  my $startmonth = 2;           # Jan. to end of Feb are not DST
  my $startdate  = 7 + $DFS;    # The change is on the 2nd Sunday of Mar.
  my $endmonth   = 10;          # Dec. is not DST
  my $enddate    = $DFS;        # The change is on the 1st Sunday of Nov.

  # check for full months not in DST
  my $in_dst = 1;
  if    ( $MM < $startmonth ) { $in_dst = 0; }
  elsif ( $MM > $endmonth )   { $in_dst = 0; }

  # check for the the 2nd Sunday in the first month of DST
  elsif ( $MM == $startmonth ) {
    if ( $DD < $startdate ) {
      $in_dst = 0;  # have not reached the start Sunday yet
    } elsif ( $DD == $startdate ) {    # this is the start Sunday
      $in_dst = 0 if $HH < 2;
    }
  }
  elsif ( $MM == $endmonth ) {
    # check for the 1st Sunday in the last month of DST
    if ( $DD > $enddate ) {
      $in_dst = 0;                # past the ending Sunday yet
    } elsif ( $DD == $enddate ) { # this is the start Sunday
      $in_dst = 0 if $HH >= 1;     # it is after 2am on the first Sunday
    }
  }

  # Return the appropriate information
  if ( $org->{'site_use_dst'} && $in_dst ) {
    if ( wantarray ) {
      return ( (localtime( $site_time + SECONDS_IN_HOUR ))[0..7], 1 );
    } else {
      return ( scalar localtime( $site_time + SECONDS_IN_HOUR ) );
    }
  }
  if ( wantarray ) {
    return ( $SS, $MN, $HH, $DD, $MM, $YY, $DW, $YD, $isDst );
  } else {
    return ( scalar localtime( $site_time ) );
  }
}



# Method: site_time
#
# Purpose: To be used by a server that needs to support sites in different time
#   zones than the timezone where the server resides.
#
# Note: currently, this is only for use by the Services server, though it could
#   be used by any web server serving sites in multiple time zones. The core
#   code would require a large amount of updated code to support multi time-zone
#   site support for web servers.
#
#   Application programs should never supply the test time. It is only to be used
#   to timezone adjust the epoch time for testing purposes
#
# Parameters:
#   1: Site number for the timezone adjusted time
#   2: (optional) entered epoch time - should only be used for testing
#
# Returns:
#   1: the site_time object
#
sub site_time {
  my ( $site, $time_info ) = @_;

  $time_info = IBEX::Time->new ( $site, ( ref( $time_info ) ? $time_info->{'base_time'} : $time_info ) );

  if ($site && !$site_org[$site]) {
    my $db = IBEX::DB->create();
    while ( my $org = $db->select_rows( 'SELECT site,site_timezone,site_use_dst,services_timezone,services_ip FROM org' ) ) {
      $site_org[$org->{'site'}] = $org;
    }
    while ( my $tz = $db->select_rows( 'SELECT * FROM timezones' ) ) {
      $timezones[$tz->{'num'}] = $tz;
    }
  }
  my $org = $site_org[$site];

  #
  # The value returned by time() is the epoch time for GMT
  #
  # Every computer around the world that is synced to GMT time will return
  # the exact same value when requested at the same instant in time regardless
  # of the time zone of the computer.
  #
  return $time_info unless $org->{'site_timezone'};
  return $time_info unless $org->{'services_timezone'};
  return $time_info unless $org->{'services_ip'} eq $server_ip;

  # determine how many seconds to adjust for the site specified timezone.
  my ( $adjust, $hours, $minutes );
  if ( $timezones[$org->{'site_timezone'}]->{'gmt_offset'} =~ /^(\+|\-)(\d{2})\:(\d{2})$/ ) {
    $adjust  = $1 eq '-' ? -1 : 1;
    $hours   = $2;
    $minutes = $3;
  } else {
    return $time_info;
  }
  my $site_adjust = ( ( $hours * SECONDS_IN_HOUR() ) + ( $minutes * SECONDS_IN_MINUTE ) ) * $adjust;

  # Determine how many seconds to adjust for the server specified timezone.
  if ( $timezones[$org->{'services_timezone'}]->{'gmt_offset'} =~ /^(\+|\-)(\d{2})\:(\d{2})$/ ) {
    $adjust  = $1 eq '-' ? -1 : 1;
    $hours   = $2;
    $minutes = $3;
  } else {
    return $time_info;
  }
  my $server_adjust = ( ( $hours * SECONDS_IN_HOUR() ) + ( $minutes * SECONDS_IN_MINUTE() ) ) * $adjust;
  $time_info->{'site_time'} = $time_info->{'base_time'} + $site_adjust - $server_adjust;
  return $time_info;
}


# Method: site_utc_time
#
# Purpose:
#   To be used by a serve that needs to support sites in different time
#   zones than the timezone where the server resides.
#
# Note:
#   Uses the site_time method to get the appropriate epoch time value,
#   then adjust the spting forward hour offset if the server uses DST
#   and the site tome does not.
#
# Parameters:
#   1: Site number for the timezone adjusted time
#   2: (optional) entered epoch time - should only be used for testing
#
# Returns:
#   1: the utc time value
sub site_utc_time {
  my $site_info = site_time ( @_ );
  return $site_info->{'site_time'};
}


## Method: sql_date
##
## Purpose: Convert a timestamp to an date entry that can be used by SQL
##
## Parameters: 0 (optional) - The date or date/time stamp that will be converted
##                            If omitted, the current date is used
##
## Returns: A string suitable for inserting into a SQL datetime field
sub sql_date {
  my $date_string = shift || datestamp();

  return sql_datetime( substr( $date_string, 0, 8 ) );
}

## Method: sql_datetime
##
## Purpose: Convert a timestamp to an date/time entry that can be used by SQL
##
## Parameters: 0 (optional) - The date or date/time stamp that will be converted
##                            If omitted, the current date/time is used
##
## Returns: A string suitable for inserting into a SQL datetime field
sub sql_datetime {
  my $date_string = shift || timestamp();

  return if !is_sane_date($date_string) || length($date_string) < 8;

  my ($year, $month, $day, $hour, $minute, $second) = parse_time_info($date_string, 1);

  my $sql_datetime = join('-', $year, $month, $day);

  # sprintf these in case the string is less than 14 chars
  if ( length( $date_string ) > 8 ) {
    $sql_datetime .= sprintf( " %02d:%02d:%02d", $hour, $minute, $second );
  }

  return $sql_datetime;
}

## Method: sql_datetime_to_timestamp
##
## Purpose: Convert a sql datetime to a timestamp
##
## Parameters: 0 (optional) - The sql datetime
##
## Returns: A string formatted the same as the timestamps
sub sql_datetime_to_timestamp {
  my $sql_date = shift;

  ## The sql date parts are separated by colons, dashes, and spaces
  ## 2011-05-31 12:14:55 is an example
  my $date_string = join '', split /[-:\s]/, $sql_date;
  return substr $date_string, 0, 14;
}

# Given an amount of time (in days) and a starting date, subtracts the minutes from the start date/time.
#
# Parameters:
#   0 : The amount of time (in days) to be subtracted.
#   1 : (optional) The starting date/time from which the days are subtracted.
#         If no date/time is provided, the current date/time is used.
#
# Returns:
#   The new date/time, the length of which is the same as the passed-in date/time.
sub subtract_days {
  return _add_time( 'D', '-' . $_[0], $_[1] );
}

# Given an amount of time (in hours) and a starting date/time, subtracts the minutes from the start date/time.
#
# Parameters:
#   0 : The amount of time (in hours) to be subtracted.
#   1 : (optional) The starting date/time from which the hours are subtracted.
#         If no date/time is provided, the current time is used.
#
# Returns:
#   The new date/time, the length of which is the same as the passed-in date/time.
sub subtract_hours {
  return _add_time( 'H', '-' . $_[0], $_[1] );
}

# Given an amount of time (in minutes) and a starting date/time, subtracts the minutes from the start date/time.
#
# Parameters:
#   0 : The amount of time (in minutes) to be subtracted.
#   1 : (optional) The starting date/time from which the minutes are subtracted.
#         If no date/time is provided, the current time is used.
#
# Returns:
#   The new date/time, the length of which is the same as the passed-in date/time.
sub subtract_minutes {
  return _add_time( 'M', '-' . $_[0], $_[1] );
}

# Generate and return a timestamp in the format YYYYMMDDHHmmSS
# Can be passed a time in Perl format instead of using localtime.
#
# Parameters:
#    0: time (optional) The Perl-format time
#       This should be the number of seconds elapsed from the system
#       epoch, to the date/time that you are converting.  DO NOT
#       use an ibex number.
#
#       Perl format times passed into this subroutine look something
#       like this: 1044152331 (Sat Feb 01 2003 20:18).
#
# Note that if a passed-in time is invalid, the return value will be an
# empty string.
sub timestamp {
  return _time( TIME_STAMP_FORMAT, $_[0] );
}

# Generate and return a timestamp in the format YYYYMMDDHHmm
# Can be passed a time in Perl format instead of using localtime.
#
# Parameters:
#    0: time (optional) The Perl-format time
#       This should be the number of seconds elapsed from the system
#       epoch, to the date/time that you are converting.  DO NOT
#       use an ibex number.
#
#       Perl format times passed into this subroutine look something
#       like this: 1044152331 (Sat Feb 01 2003 20:18).
#
# Note that if a passed-in time is invalid, the return value will be an
# empty string.
sub timestamp_no_seconds {
  return _time( TIME_STAMP_NO_SECONDS_FORMAT, $_[0] );
}

# Returns a number specifying the current offset in hours from local time to GMT time.
# This routine can be used to format an offset string for telling other systems what the time zone offset is.
# (example: -500)
# This routine will have a quirk in that daylight savings time is taken into account (we are simply doing a gmtime() - localtime()).
# That causes the offset to shift one hour depending on the time of year.
# I think this is OK though.
sub utc_offset {
  my @gm = gmtime( time() );
  $gm[5] += 1900;
  $gm[4]++;
  my ( $val, $sign ) = _diff( 'H', join( '', map { length($_) == 1 ? '0' . $_ : $_ } @gm[ 5, 4, 3, 2, 1, 0 ] ), timestamp() );
  ($sign) ? ( $val * -1 ) : $val;
}

# "Internal" subroutine used to add a positive or negative number of time units to a
#   date/time by converting the starting date/time and adding the given number of time
#   units, which are converted to seconds, to it.  Checks to make sure a valid date/time
#   and number of units are used.  If the addition would create a time prior to the epoch
#   (Jan 1, 1970) or a date/time prior to that is used, the routine will return nothing.
#
# Parameters:
#   0 : The units to use for the addition : M -> Minutes, H -> Hours, D -> Days
#   1 : The amount of time units to be added. Checks to make sure only valid numbers are used.
#   2 : (Optional) The starting date/time to which the time units are added.  If no
#         date/time is given, the current date/time is used.
#
# Returns:
#   The new date/time, whose length is the same as the passed-in date/time.  If one was not
#     passed in, the length is 14 (the length of the date/time generated by IBEX::Time::timestamp()).
sub _add_time {
  my $units     = shift;
  my $diffamt   = shift;
  my $startdate = shift || timestamp_no_seconds();

  return '' unless is_sane_date($startdate) && $diffamt =~ /^-?\d+$/;

  my %multfactors = (
    'M' => SECONDS_IN_MINUTE,
    'H' => SECONDS_IN_HOUR,
    'D' => SECONDS_IN_DAY
  );
  my $multfactor = $multfactors{$units} || 1;
  my $secondstoadd = $multfactor * $diffamt;

  my ( $syear, $smnth, $sday, $shr, $smin, $ssec ) = parse_time_info($startdate);
  my $starttime = eval { timelocal( $ssec, $smin, $shr, $sday, $smnth - 1, $syear ); };
  return '' if $@;

  my $endtime = $starttime + $secondstoadd;
  return substr(timestamp($endtime), 0, length $startdate);
}

# "Internal" subroutine for handling days.  Called by full_days and
# abbrev_days subroutines.  Supports international day name strings
sub _days {
  my $fmt     = shift;
  my $day_num = shift;
  unless ( $day_cache{$fmt} ) {
    $day_cache{$fmt} = [ map { strftime( $fmt, 0, 1, 1, 1, 1, 1, $_ ) } ( 0 .. 6 ) ];
  }
  return ( $day_num < 0 )
    ? @{ $day_cache{$fmt} }
    : $day_cache{$fmt}->[$day_num];
}

# "Internal" subroutine for calculating unit differences in timestamps.
# Called by diff_seconds and diff_minutes subroutines.  Supports calculation
# of differences in days, hours, minutes, or seconds based on $unit parameter.
# ('D', 'H', 'M', or 'S').  Default return is difference in seconds.
#
# This routine can expect to return an array. In that case, a second return value will
# indicate a negative value. This is mainly to support the utc_offset() function.
#
# Note that this uses timelocal, which caches date strings and can allow
# an invalid date to be recognized as a valid date.  If a full, correct date
# string is passed to this subroutine, followed by a full date string that
# has some of the same time/date info, but some invalid numbers, timelocal
# will use the previously cached date and just add the difference to the
# return value, which leads this subroutine to believe that it is a valid
# date.  For instance, pass 20060518082544, followed by 20060518082599.
# timelocal will just add 55 seconds to 20060518082544, and pass back
# May 18 2005, 08:26:39.  This behavior is documented for timelocal.
sub _diff {
  my ( $unit, $start_date, $end_date, $round ) = @_;

  my $divisor = DIVISORS->{$unit} || 1;

  my ( $syear, $smnth, $sday, $shr, $smin, $ssec ) = parse_time_info($start_date);
  my ( $eyear, $emnth, $eday, $ehr, $emin, $esec ) = parse_time_info($end_date);

  my $stime = eval { timelocal( $ssec, $smin, $shr, $sday, $smnth - 1, $syear - 1900 ); };
  return -1 if $@;

  my $etime = eval { timelocal( $esec, $emin, $ehr, $eday, $emnth - 1, $eyear - 1900 ); };
  return -1 if $@;

  my $val = ( ( $etime - $stime ) / $divisor );

  if ($round) {
    if ( $val =~ /\.(d)/ && $1 < 5 ) {
      $val = sprintf "%.0d", $val;
    }
    else {
      $val = ceil($val);
    }
  }
  else {
    $val = int( abs( $etime - $stime ) / $divisor );
  }

  return ( wantarray() && $stime > $etime ) ? ( $val, 1 ) : $val;
}

# Pre-strftime formatter for short and long date formats.  Allows the system to
# override a provided format with a site-defined short or long date format,
# which should have been set by IBEX::AUTH but will be set by this routine if
# necessary.
#
# Params:
#   0: Formatting information hash reference
#      - type: Short or long date flag constant (see start of package)
#      - no_day_name: Do not display day name
#      - show_seconds: Show seconds if date string provided meets criteria
#      - date_string: The date string to format
#
# Long date formatting is more complicated than short date formatting and
# expects that some pre-processing be done by the calling routine.
#
# Returns: Readable representation of date/time string using appropriate format
sub _format_strftime {
  my $fmt_info = shift;
  my @args     = @_;

  # Set short and long date formats if not already set.
  # Typically set in IBEX::AUTH::authenticate.
  if ( !defined $IBEX::AUTH::SHORT_DATE_FMT || !defined $IBEX::AUTH::LONG_DATE_FMT ) {
    my $SITE = $IBEX::AUTH::USER_SITE || $main::SITE || 1;
    require IBEX::DB;
    my $DB = IBEX::DB->allocate();
    my $res = $DB->select_row( "SELECT TOP 1 short_date_fmt,long_date_fmt FROM drs WHERE site=?", $SITE );

    $IBEX::AUTH::SHORT_DATE_FMT = $res->{'short_date_fmt'};
    $IBEX::AUTH::LONG_DATE_FMT  = $res->{'long_date_fmt'};
  }

  if ( $fmt_info->{'type'} eq SHORT_DATE_FLAG ) {
    $fmt_info->{'fmt'} = $IBEX::AUTH::SHORT_DATE_FMT ? $IBEX::AUTH::SHORT_DATE_FMT : '%x';

    # LONG_DATE_FLAG Formatting:
    # - Some default format must be provided
    # - Formatting info key 'no_day_name' can be provided to remove the day name
    # - Formatting info key 'show_seconds' can be provided to show seconds
    # - To include hours, minutes, or seconds, 'date_string' must be provided and
    #   it must be more than 8 characters long.
  }
  else {

    # If we're overriding the provided format with a custom format, try to
    # remove format specifiers based on the 'no_day_name' flag that may have
    # been provided, and the length of the string.
    if ($IBEX::AUTH::LONG_DATE_FMT) {
      $fmt_info->{'fmt'} = $IBEX::AUTH::LONG_DATE_FMT;

      if ( $fmt_info->{'no_day_name'} || length $fmt_info->{'date_string'} < 8 ) {
        $fmt_info->{'fmt'} =~ s/%a[^%]*//gi;

        # Remove a day number as well if we do not have a date string
        # containing year, month, and day.
        if ( length $fmt_info->{'date_string'} < 8 ) {
          $fmt_info->{'fmt'} =~ s/%d[^%]*//gi;
        }
      }

      # The provided date_string must be more than 8 characters to show
      # hours, minutes, and (if desired) seconds.
      if ( length $fmt_info->{'date_string'} > 8 ) {
        $fmt_info->{'fmt'} .= ' %H:%M';
        if ( $fmt_info->{'show_seconds'} ) {
          $fmt_info->{'fmt'} .= ':%S';
        }
      }
    }
  }

  strftime( $fmt_info->{'fmt'}, @args );
}

# "Internal" subroutine for deciding whether or not a date string represents
# a valid date.  Checks to ensure that the string only contains numbers,
# the string length is 12 or 14 characters, and that year, month, day, hour,
# minute, and (optionally) second specified are valid.
#
# Note that this uses timelocal, but is not subject to the same problems
# with timelocal that the _diff subroutine experiences, since this
# subroutine only makes one call to timelocal.
sub _invalid_date_string {
  my $date_string = shift;
  return 1 if ( $date_string =~ /\D/ );
  return 1
    if ( length($date_string) != 12 && length($date_string) != 14 );
  my ( $year, $month, $day, $hour, $min, $sec ) = parse_time_info( $date_string, 1 );
  my $time = eval { timelocal( $sec, $min, $hour, $day, $month - 1, $year - 1900 ); };
  return 1 if $@;
}

# "Internal" subroutine for handling months.  Called by full_months
# and abbrev_months subroutines.
sub _months {
  my $fmt       = shift;
  my $month_num = shift;
  unless ( $month_cache{$fmt} ) {
    $month_cache{$fmt} = [ map { strftime( $fmt, 0, 0, 0, 1, $_, 1 ) } ( 0 .. 11 ) ];
  }
  return ( $month_num < 0 )
    ? @{ $month_cache{$fmt} }
    : $month_cache{$fmt}->[$month_num];
}

# "Internal" subroutine for handling timestamps.
#
# Parameters:
#    0: The format string for the display of the date/time
#    1: (optional) Perl-format time to use, instead of current time.
#
# Note that if a passed-in time is invalid, the return value will be an
# empty string.
sub _time {
  my $fmt      = shift;
  my $time_val = shift;

  my $site = ref $time_val ? $time_val->{'site'} : 0;
  my @time_val = site_localtime( $site, ( $time_val || time() ) );
  return (@time_val) ? strftime( $fmt, @time_val ) : '';
}

# "Internal" subroutine for handling LOS calculation.  Called by
# minutes_to_los and seconds_to_los subroutines.
#
# Parameters:
#    0: $unit: Unit of time.  'M' or 'S', for "Minutes" or "Seconds."
#    1: $number: The quantity of time to use
sub _units_to_los {
  my $unit   = shift;
  my $number = shift;
  return "" if ( ( $number < 0 ) || ( $number =~ /\D/ ) );
  $number = ceil( $number / SECONDS_IN_MINUTE ) if ( $unit eq 'S' );
  my $hours = int( $number / MINUTES_IN_HOUR ) || "";
  return "$hours:" . sprintf( "%02d", ( $number % MINUTES_IN_HOUR ) );
}

1;
