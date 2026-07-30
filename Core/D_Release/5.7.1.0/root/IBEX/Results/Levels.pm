use strict;

## Package: IBEX::Results::Levels
##
## Purpose: Abstracts the determination of the results severity level
##
## Methods: new
##          config_info
##          get_config_xml
##          get_entry
##          get_hl7_column_order
##          get_hl7_column_placer
##          get_hl7_column_value
##          get_hl7_columns
##          get_hl7_entry
##          get_hl7_field
##          save_config_xml
##          set_entry
##          _build_hl7_data
##
## Tests: IBEX_Results.t
package IBEX::Results::Levels;

use constant {

  # Flags for various types of results
  ABNORMAL_RESULT_FLAG      => 'a',
  LOW_CRITICAL_RESULT_FLAG  => 'll',
  LOW_RESULT_FLAG           => 'l',
  HIGH_CRITICAL_RESULT_FLAG => 'hh',
  HIGH_RESULT_FLAG          => 'h',

  # Ranges/results for 'negative'
  NON_NUM_NEG => {
    'NEG'      => 1,
    'NEGATIVE' => 1,
    'N'        => 1,
  },

  # Ranges/results for 'positive'
  NON_NUM_POS => {
    'POS'      => 1,
    'POSITIVE' => 1,
    'P'        => 1,
  },
};

use constant {

  # Standard abnormal style classes: maps level to style class
  RESULTS_CLASSES => {
    ABNORMAL_RESULT_FLAG()      => 'results_abnormal',
    LOW_CRITICAL_RESULT_FLAG()  => 'results_low_critical',
    LOW_RESULT_FLAG()           => 'results_low',
    HIGH_CRITICAL_RESULT_FLAG() => 'results_high_critical',
    HIGH_RESULT_FLAG()          => 'results_high',
  },
};

## Method: new
##
## Purpose: Create a new IBEX::Results::Levels object
##
## Parameters: 0 - Optional reference to a hash of level/code information:
##                  - codes => reference to a hash of abnormal result info
##                             where the keys are idx.id and the values are
##                             idx.misc for idx.type='BA'
##
## Returns: A new IBEX::Results::Levels object
sub new {
  my $class = shift;
  my $self = shift || {};

  return bless $self, $class;
}

## Method: get_level
##
## Purpose: Determine the appropriate level for a result flag, range, and
##          result.
##
## Parameters: 0 - Reference to a hash of results information containing:
##                  - flag   => result flag
##                  - range  => result range
##                  - result => result data
##
## Returns: The appropriate level scalar, or undef if none
sub get_level {
  my $self = shift;
  my $data = shift;

  if (exists $self->{'codes'}->{ uc $data->{'flag'} }) {
    return $self->{'codes'}->{ uc $data->{'flag'} };
  }

  my ($range, $result) = ($data->{'range'}, $data->{'result'});

  tr/ //d for ($range, $result);    # Remove spaces

  my ($min, $max);
  my $re_nonnum = qr/[^-\d\.]/;

  if (exists NON_NUM_NEG->{ uc $range }) {
    return (exists NON_NUM_NEG->{ uc $result } ? undef : ABNORMAL_RESULT_FLAG);
  } elsif (exists NON_NUM_POS->{ uc $range }) {
    return (exists NON_NUM_POS->{ uc $result } ? undef : ABNORMAL_RESULT_FLAG);
  } elsif (substr($range, 0, 1) eq '<') {
    $max = substr($range, 1);
    if ($max !~ $re_nonnum and $result !~ $re_nonnum and $result > $max) {
      return HIGH_CRITICAL_RESULT_FLAG;
    }
  } elsif (substr($range, 0, 1) eq '>') {
    $min = substr($range, 1);
    if ($min !~ $re_nonnum and $result !~ $re_nonnum and $result < $min) {
      return LOW_CRITICAL_RESULT_FLAG;
    }
  } else {
    ($min, $max) = split(/-/, $range);
    if (length $min and length $max) {
      if ($max !~ $re_nonnum and $result !~ $re_nonnum and $result > $max) {
        return HIGH_CRITICAL_RESULT_FLAG;
      }
      if ($min !~ $re_nonnum and $result !~ $re_nonnum and $result < $min) {
        return LOW_CRITICAL_RESULT_FLAG;
      }
    }
  }

  return undef;
}

## Method: get_style_class
##
## Purpose: Get the class name for a particular result level
##
## Parameters: 0 - Scalar level code or a reference to a hash of results
##                 information. See get_level method for details.
##
## Returns: Class name scalar or undef if none
sub get_style_class {
  my $self  = shift;
  my $level = shift;

  return
    (ref $level) ? RESULTS_CLASSES->{ $self->get_level($level) } :
                   RESULTS_CLASSES->{$level};
}

1;
