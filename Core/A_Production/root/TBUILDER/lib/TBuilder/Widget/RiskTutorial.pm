use strict;

# Package: TBuilder::Widget::RiskTutorial
#
# Purpose: Risk Tutorial widget
#
# Methods: _risk_icon_type

package TBuilder::Widget::RiskTutorial;
use base qw(TBuilder::Widget::RiskInfo);

# Method:  _risk_icon_type
# Purpose: risk icon type
# Params:  none
# Returns: risk icon css class
sub _risk_icon_type {
    return 'risk_tutorial_on';
}

1;
