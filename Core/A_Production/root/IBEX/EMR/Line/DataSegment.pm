use strict;

## Package: IBEX::EMR::Line::DataSegment
##
## Purpose: Handle the different segments of a 'data' section of a chart line
##
## Methods: new
##          chart_writer
##          get_text
##          _parse_data_markup
##          AUTOLOAD
##          DESTROY
##
## Tests: IBEX_EMR_Line_DataSegment.t
package IBEX::EMR::Line::DataSegment;

use IBEX::Escape;

use vars qw($AUTOLOAD);

use constant {
  ## Named positions for the segment
  # mdm: 'medical decision making' code number; needs to remain with clinical_id (name side or value side)
  # meta: unknown, apparently unused
  # lmrp: currently a template placement flag, but read as "icd/lmrp" in the Rules Engine routine 'notify' in patients_data.pm
  NAME_SEGMENTS  => [qw(inactivate_line chart_writer javascript cbd risk clinical_id mdm)],
  VALUE_SEGMENTS => [qw(value cbd abnormal clinical_id meta lmrp mdm)],

  ## delimiter for the name and value parts of the segment
  DELIMITER => '^',
  NAME_VAL_DELIMITER => '=',

  ## abnormal entry
  ABNORMAL => 'U',

  ## ^Q is used to indicate charge by doc
  CBD_PREFIX => 'Q',

  ## ^Q modifiers
  MODIFIER_CHARGE_CPT   => 'C',
  MODIFIER_CHARGE_DIAG  => 'P',
  MODIFIER_CHARGE_GROUP => 'X',
  MODIFIER_CHARGE_ICD   => 'I',
  MODIFIER_CHARGE_SVC   => 'S',

  ## ^G modifiers
  MODIFIER_TABLE_HEADER   => 2,
  MODIFIER_TABLE_ABNORMAL => 1,

  ## The modifier needed to properly force a high ROS score
  MODIFIER_HIGH_ROS => 3,

  ## Different ways to handle scoring
  ADD_TO_SCORE     => 1,
  FORCE_HIGH_ROS   => 'N',
  FORCE_HIGH_SCORE => 'E',

  ## ^ types
  TYPE_CALENDAR      => 'c',
  TYPE_TEXT          => 'c',
  TYPE_CHECKBOX      => 'd',
  TYPE_RADIO         => 'd',
  TYPE_EM_CAVEAT     => 'E',
  TYPE_TABLE         => 'G',
  TYPE_TABLE_CELL    => 'g',
  TYPE_PART_PREPEND  => 'h',
  TYPE_META          => 'm',
  TYPE_HIGH_ROS      => 'n',
  TYPE_DROPDOWN      => 's',
  TYPE_ABNORMAL      => 'U',
};

## Positions for the value side, because the hash values can be redefined based on the type
use constant VALUE_POSITION => {map {VALUE_SEGMENTS()->[$_] => $_} (0..$#{VALUE_SEGMENTS()})};

## Types that need clinical IDs and the abnormal indicator on the value side
use constant VALUE_SIDE_MARKUP => {
  TYPE_CHECKBOX() => 1,
  TYPE_DROPDOWN() => 1,
  TYPE_RADIO()    => 1,
};

## Lower-case types that do not add to score
use constant INPUT_TYPES_NO_SCORE => {
  TYPE_CHECKBOX() => 1,
  TYPE_DROPDOWN() => 1,
  TYPE_TEXT()     => 1,
};

## Segments where entry type determines positioning (either the name side or the value side)
use constant TYPE_DEPENDENT_SEGMENTS => [
  'abnormal',
  'cbd',
  'clinical_id',
  'mdm',
];

use constant PARAMS => {
  map { $_ => 1 } @{NAME_SEGMENTS()}, @{VALUE_SEGMENTS()},  'add_to_score', 'keep_trailing_delimiter', 'label', 'type', 'score',
};

## Method: new
##
## Purpose: Create a new IBEX::EMR::Line::DataSegment object
##
## Parameters: 0: a string from the chart file OR
##                a hash ref with entries for the name and value parts
##
## Returns: A new IBEX::EMR::Line::DataSegment object
sub new {
  my $class = shift;
  my $data_segment = shift;

  my $self = bless {}, $class;

    ## If we're not given a hash ref, parse the information out of the line.
  unless (ref $data_segment eq ref {}) {
    $data_segment = $self->_parse_data_markup($data_segment);
  }

  foreach my $param (keys %{PARAMS()}) {
    if (exists $data_segment->{$param}) {
      $self->$param($data_segment->{$param});
    }
  }

  return $self;
}

## Method: get_text
##
## Purpose: Get the text for the segment
##
## Parameters: None
##
## Returns: A delimited string representation of the segment
sub get_text {
  my $self = shift;

  my %name  = map { $_ => $self->$_() } @{NAME_SEGMENTS()};
  my %value = map { $_ => $self->$_() } @{VALUE_SEGMENTS()};

  my $type = $self->type();

  ## clear out the segments that depend on what type of entry it is
  if (VALUE_SIDE_MARKUP()->{$type}) {
    @name{@{TYPE_DEPENDENT_SEGMENTS()}} = ('') x @{TYPE_DEPENDENT_SEGMENTS()};
    $value{'abnormal'} = ABNORMAL() if $self->abnormal();## make sure it's properly set, in case a boolean was passed in
  }
  else {
    @value{@{TYPE_DEPENDENT_SEGMENTS()}} = ('') x @{TYPE_DEPENDENT_SEGMENTS()};
  }

  ## If we're getting the full text of the segment, the value needs to be properly escaped
  # We do this to a copy of the values, so that calling get_text repeatedly on a given object
  # won't cause repeated escaping (the infamous "<LT>AMP>")
  my %value_copy;
  @value_copy{@{VALUE_SEGMENTS()}} = @value{@{VALUE_SEGMENTS()}};
  $value_copy{'value'} = IBEX::Escape::chart_escape($value{'value'});

  my $name  = join DELIMITER(), @name{@{NAME_SEGMENTS()}};
  if ($self->keep_trailing_delimiter()) {
    $name  =~ s/\Q${\(DELIMITER)}\E+$/${\(DELIMITER)}/;
  } else {
    $name  =~ s/\Q${\(DELIMITER)}\E+$//;
  }

  my $value = join DELIMITER(), @value_copy{@{VALUE_SEGMENTS()}};
  $value =~ s/\Q${\(DELIMITER)}\E+$//;

  return join NAME_VAL_DELIMITER(), grep { defined } $name, $value;
}

## Method: chart_writer
##
## Purpose: Create a new IBEX::EMR::Line::DataSegment object
##
## Parameters: 0: a string from the chart file OR
##                a hash ref with entries for the name and value parts
##
## Returns: A new IBEX::EMR::Line::DataSegment object
sub chart_writer {
  my $self = shift;
  my $chart_writer = shift;

  if (defined $chart_writer) {
    if (length $chart_writer) {
      my $type = substr($chart_writer, 0, 1);
      if ($type ne TYPE_TABLE() && $type ne TYPE_EM_CAVEAT() && $type ne uc TYPE_HIGH_ROS() && $type eq uc $type) {
        $self->score(ADD_TO_SCORE());
        $type = lc $type;
      }
      $self->type($type);
    }
    $self->{'chart_writer'} = $chart_writer;
  }
  elsif ($self->{'chart_writer'} !~ /\S/) {
    my $score = $self->score();
    my $current_type = $self->type();
    my $adjusted_type = $current_type;

    if ($self->abnormal() && ($current_type eq TYPE_TEXT() || $current_type eq TYPE_CALENDAR())) {
      $adjusted_type = TYPE_ABNORMAL();
    }
    elsif ($score eq FORCE_HIGH_SCORE()) {
      $adjusted_type = TYPE_EM_CAVEAT();
    }
    elsif ($score eq FORCE_HIGH_ROS() && ($current_type eq TYPE_DROPDOWN() || $current_type eq TYPE_RADIO() || $current_type eq TYPE_CHECKBOX())) {
      $adjusted_type = TYPE_HIGH_ROS();
    }
    elsif ($score eq ADD_TO_SCORE()) {
      $adjusted_type = uc $current_type;
    }

    ## Text and calendar inputs have the label appear after the type.
    ## High ROS are indicated by "n3"
    my $additional = $current_type eq TYPE_TEXT() || $current_type eq TYPE_CALENDAR() || $current_type eq TYPE_DROPDOWN() ? $self->label()
                   : $adjusted_type eq TYPE_HIGH_ROS() ? MODIFIER_HIGH_ROS()
                   : '';

    $self->{'chart_writer'} = $adjusted_type . $additional;
  }

  return $self->{'chart_writer'};
}

## Method: _parse_data_markup
##
## Purpose: Parse a string represention of the segment
##
## Parameters: 0: the string of the segment
##
## Returns: A hash ref with parameters suitable for the object
sub _parse_data_markup {
  my $self = shift;
  my $data_segment = shift;

  my ($name, $value) = split /\Q${\(NAME_VAL_DELIMITER)}/, $data_segment, 2;
  my $ret;

  @{$ret}{@{NAME_SEGMENTS()}} = split /\Q${\(DELIMITER)}/, $name;

  my @values = split /\Q${\(DELIMITER)}/, $value;

  ## If we were given a string from a chart, the value would have been escaped
  $ret->{'value'} = IBEX::Escape::chart_unescape($values[VALUE_POSITION()->{'value'}]);
  for ('abnormal', 'meta', 'lmrp') {
    $ret->{$_} = $values[VALUE_POSITION()->{$_}];
  }

  ## Charge by documentation and clinical id (and mdm value, associated with clinical_id)
  ## can get assigned to both the name and the value.
  ## Template Builder doesn't allow both fields to have a clinical id,
  ## so we will check to make sure we aren't replacing a good value with nothing.
  ## It was also verified CBD is not done with putting a ^QX code (or whatever) on
  ## both the name and value of an object.
  for ('cbd', 'clinical_id', 'mdm') {
    my $this_value = $values[VALUE_POSITION()->{$_}];
    $ret->{$_} = $this_value if $this_value =~ /\S/;
  }

  return $ret;
}

## Method: AUTOLOAD
##
## Purpose: Used to set/get the different properties of the object
##
## Parameters: 0 (optional): a new value for the property (cannot be undef)
##
## Returns: The value of the property
sub AUTOLOAD {
  my $self = shift;
  my $value = shift;

  my $function = $AUTOLOAD;
  $function =~ s/.*:://;## Remove the IBEX::EMR::Line that would appear at the start

  unless (exists PARAMS()->{$function}) {
    die $AUTOLOAD . ' is not a known subroutine';
  }

  if (defined $value) {
    $self->{$function} = $value;

    ## chart_writer depends on type, score, abnormal, and label, so clear it out when we get new values for them
    if ($function eq 'type' || $function eq 'label' || $function eq 'score' || $function eq 'abnormal') {
      $self->chart_writer('');
    }
  }

  return $self->{$function};
}

## Method: DESTROY
##
## Purpose: Avoid warnings about unknown subroutine DESTROY being called by
## AUTOLOAD
##
## Parameters: None
##
## Returns: None
sub DESTROY { }

1;
