use strict;

## Package: IBEX::Toolbar::GoMenu
##
## Purpose: Go Menu html creation/retrieval
##
## Methods: new
##          display
##          get_html
##          href
##          javascript
##
## Tests:   IBEX_Toolbar.t

package IBEX::Toolbar::GoMenu;
use IBEX::Toolbar::Constants qw(:all);

#
# Method:  new
#
# Purpose: Create an IBEX::Toolbar::GoMenu object
#
# Params:  0: initialization hashref
#
# Returns: self
#
sub new {
  my $class = shift;
  my $init  = shift;

  my $self = bless {}, $class;
 
  # add attributes for existing keys of hashref
  foreach (qw(href display javascript)) {
    $self->$_($init->{$_}) if exists $init->{$_};
  }
  
  return $self;
}

#
# Method:  display
#
# Purpose: Get/Set the display attribute
#
# Params:  0: display attr
#
# Returns: display attribute
#
sub display {
  my $self = shift;
  my $display = shift;
  
  if ($display) {
    $self->{'display'} = $display; 
  } 
  
  return $self->{'display'};
}

#
# Method:  get_html
#
# Purpose: Retrieve the composite html string for the Go Menu
#
# Params:  None
#
# Returns: html string
#
sub get_html {
  my $self = shift;
 
  # add beginning IBEX:IBEX_OPTION tag
  my @html = qq[<IBEX:IBEX_OPTION VALUE="];
 
  # add the value to the tag
  my $lnk_jscript = $self->javascript;
  if ( $lnk_jscript ) {
    ### get javascript function name
    $lnk_jscript =~ /^([^\(]+)/;
    if ( $1 ) {
      push @html, q[javascript:] . $1;
    } else {
      return '';
    }
  } else {
    my $url = $self->href;
    ### substitute out patient data
    $url =~ s/\$\$IBEX\$\$$//;
    push @html, $url;
  }

  # add text
  push @html, q[" display="], $self->display, q["></IBEX:IBEX_OPTION>];
  
  return join '', @html;
}
 
#
# Method:  href
#
# Purpose: Get/Set the href attribute
#
# Params:  0: href attr
#
# Returns: href attribute
#
sub href {
  my $self = shift;
  my $href = shift;
  
  if ($href) {
    $self->{'href'} = $href; 
  } 
  
  return $self->{'href'};
}

#
# Method:  javascript
#
# Purpose: Get/Set the javascript attribute
#
# Params:  0: javascript attr
#
# Returns: javascript attribute
#
sub javascript {
  my $self = shift;
  my $javascript = shift;
  
  if ($javascript) {
    $self->{'javascript'} = $javascript; 
  } 
  
  return $self->{'javascript'};
}

1;
