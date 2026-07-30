use strict;

# Package: IBEX::Queries
#
# Purpose: All things orders
#
# Methods: new
#          get_description
#          get_display_value
#          get_mnemonic
#          get_sequence
#          get_value
#          is_active
#
# Tests: IBEX_Queries.t

package IBEX::Queries;

use constant {
  ACTIVE_QUERY_FLAG   => 'A',
  INACTIVE_QUERY_FLAG => 'I',
};

## Method: new
##
## Purpose: Create a new IBEX::Queries object
##
## Parameters: 0 - an hash reference pointing to a row of data from the database
##
## Returns: a new IBEX::Queries object or, if the parameters
##            are incorrect, undef
sub new {
  my $class = shift;

  my ($row_ref) = @_;
  
  if ( $row_ref eq undef || ref $row_ref ne ref {} ) {
    return undef;
  }

  my $self = { row  => $row_ref,  };

  bless $self, $class;

  return $self;
}

## Method: get_description
##
## Purpose: gets the description for the order
##
## Parameters: None
##
## Returns: the order's display_value
sub get_description {
  my $self = shift;
  return $self->{'row'}->{'description'};
}

## Method: get_display_value
##
## Purpose: gets the display_value for the order
##
## Parameters: None
##
## Returns: the order's display_value
sub get_display_value {
  my $self = shift;
  return $self->{'row'}->{'display_value'};
}

## Method: get_mnemonic
##
## Purpose: gets the mnemonic for the order
##
## Parameters: None
##
## Returns: the order's mnemonic
sub get_mnemonic {
  my $self = shift;
  return $self->{'row'}->{'mnemonic'};
}

## Method: get_sequence
##
## Purpose: gets the sequence for the order
##
## Parameters: None
##
## Returns: the order's sequence
sub get_sequence {
  my $self = shift;
  return $self->{'row'}->{'sequence'};
}

## Method: get_value
##
## Purpose: gets the value for the order
##
## Parameters: None
##
## Returns: the order's value
sub get_value {
  my $self = shift;
  return $self->{'row'}->{'value'};
}

## Method: is_active
##
## Purpose: Check if the query is active
##
## Parameters: None
##
## Returns: true of false
sub is_active {
  my $self = shift;
  return $self->{'row'}->{'status'} eq ACTIVE_QUERY_FLAG ? 1 : undef;
}

1;