use strict;

## Package: IBEX::Toolbar::Link
##
## Purpose: Toolbar link html creation/retrieval
##
## Methods: new
##          class
##          display
##          get_html
##          href
##          id
##          javascript
##          name
##          patient
##          title
##
## Tests:   IBEX_Toolbar.t

package IBEX::Toolbar::Link;
use IBEX::Toolbar::Constants qw(:all);
#
# Method:  new
#
# Purpose: Create an IBEX::Toolbar::Link object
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
  foreach (qw(href display title patient javascript name)) {
    $self->$_($init->{$_}) if exists $init->{$_};
  }
  
  return $self;
}

#
# Method:  class
#
# Purpose: Get/Set the class attribute
#
# Params:  0: class attr
#
# Returns: class attribute
#
sub class {
  my $self = shift;
  my $class = shift;
  
  if ($class) {
    $self->{'class'} = $class; 
  } 
  
  return $self->{'class'};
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
# Purpose: Retrieve the composite html string for the link
#
# Params:  None
#
# Returns: html string
#
sub get_html {
  my $self = shift;
 
  # add class and target
  my @html = ( qq[<a class="], CLASS_TOOLBAR() );
  push @html, CLASS_NON_PAT() if $self->patient;
  push @html, CLASS_ALL_LINKS() if ( $self->class eq CLASS_ALL_TOOLBAR() );
  push @html, q[" target="_top"];
 
  # add href
  if (my $href = $self->href) {
    push @html, qq[ href="$href"];
  }
 
  # add title, if there is one
  if (my $title = $self->title) {
    push @html, qq[ title="$title"];  
  }
 
  if ($self->patient) {
    # add name
    if (my $name = ($self->name ? $self->name : $self->href)) {
      push @html, qq[ name="$name"];  
    }

    # define 'onclick' javascript test
    my $onclick = q[(this.className=='] . $self->class . q[')];

    # add onclick 
    if ( $self->javascript ) {
      push @html, q[ onclick="if] . $onclick . q[{return ] . $self->javascript . q[};"];
      # add href - necessary if javascript
      push @html, q[ href=""];
    } else {
      push @html, q[ onclick="return] . $onclick . ';"';
    }
  }
  elsif ($self->href =~ /\$\$IBEX\$\$/) {## handle semi-patient-specific links (DCI)
    if (my $name = ($self->name ? $self->name : $self->href)) {
      push @html, qq[ name="$name"];  
    }
  }
  elsif ($self->javascript) {
    push @html, q[ onclick="] . $self->javascript . q["];
    push @html, q[ href=""];
  }
  
  # add display
  push @html, '>';
  push @html, $self->display;
  push @html, '</a>' . "\n";
  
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
# Method:  id
#
# Purpose: Get/Set the id attribute
#
# Params:  0: id attr
#
# Returns: id attribute
#
sub id {
  my $self = shift;
  my $id = shift;
  
  if (defined $id) {
    $self->{'id'} = $id; 
  } 
  
  return $self->{'id'};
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

#
# Method:  name
#
# Purpose: Get/Set the name attribute
#
# Params:  0: name attr
#
# Returns: name attribute
#
sub name {
  my $self = shift;
  my $name = shift;
  
  if ($name) {
    $self->{'name'} = $name; 
  } 
  
  return $self->{'name'};
}

#
# Method:  patient
#
# Purpose: Get/Set the patient attribute
#
# Params:  0: patient attr
#
# Returns: patient attribute
#
sub patient {
  my $self = shift;
  my $patient = shift;
  
  if ($patient) {
    $self->{'patient'} = $patient; 
  } 
  
  return $self->{'patient'};
}

#
# Method:  title
#
# Purpose: Get/Set the title attribute
#
# Params:  0: title attr
#
# Returns: title attribute
#
sub title {
  my $self = shift;
  my $title = shift;
  
  if ($title) {
    $self->{'title'} = $title; 
  } 
  
  return $self->{'title'};
}

1;
