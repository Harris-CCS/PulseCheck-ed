use strict;

# Package: TBuilder::Widget::DateTimeCalendar
#
# Purpose: Object to create a date and time calendar widget
#
# Methods: none

package TBuilder::Widget::DateTimeCalendar;
use base qw(TBuilder::Widget::DateCalendar);

use constant {
  FORMAT => '%m/%d/%Y %H:%M',
  TIME   => 'true',
};

1;
