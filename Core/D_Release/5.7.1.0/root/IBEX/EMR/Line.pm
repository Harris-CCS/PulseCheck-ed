use strict;

## Package: IBEX::EMR::Line
##
## Purpose: Handle creation and reading of lines in the EMR
##
## Methods: new
##          data
##          emr_line
##          get_text
##          user_time
##          _get_data_text
##          _handle_vs_entry
##          _make_data_segment
##          AUTOLOAD
##
## Tests: IBEX_EMR_Line.t
package IBEX::EMR::Line;

use IBEX::EMR;
use IBEX::EMR::Line::DataSegment;
use IBEX::Escape;
use vars qw($AUTOLOAD);

use constant {
  HEADER_SEGMENTS => [qw(sys_time user losecs level status doc_id no_link inactive_time inactive_user table_xref audio chart_xref user_time)],
  PART_SEGMENTS   => [qw(nct section part)],
  DATA            => 'data',
  HIDDEN          => [qw(_line_number)], # these have keys in the IBEX::EMR object but should not be included in get_text
                                         # A leading underscore indicates a read-only value; AUTOLOAD should get but not try to set

  DELIMITER_HEADER => ':',
  DELIMITER_DATA   => '&',
  DELIMITER_LINE   => '|',
};

## Set the order of the params so that we handle 'data' last
use constant PARAMS => [@{HEADER_SEGMENTS()}, @{PART_SEGMENTS()}, DATA(), @{HIDDEN()}];
use constant PARAMS_LOOKUP => { map { $_ => 1 } @{PARAMS()} };

## Method: new
##
## Purpose: Create a new IBEX::EMR::Line object
##
## Parameters: 0: a line directly from the chart file OR
##                a hash reference to the different parts of the line
##             1 (optional): a boolean indicating the line is used for signing, and data should not change
##
## Returns: a new IBEX::EMR::Line object
##
## Note: Here's a listing of what each location maps to:
##
##    0       1       2        3      4
##  header | nct | section | part | data
##
##  The header (which should not be sent in directly if using a hash ref (use the header parts)) maps as follows:
##
##     0         1       2       3        4        5                  6           7                8             9          10        11           12
##  sys_time : user : losecs : level : status : doc_id (for pen) : no_link : inactive_time : inactive_user : table_xref : audio : chart_xref : user_time
sub new {
  my $class = shift;
  my $line = shift;
  my $for_signing = shift;

  my %fields;
  if (ref $line eq ref {}) {
    %fields = %{$line};
  }
  elsif (ref $line eq __PACKAGE__) {
    return $line;
  }
  else {
    chomp $line;
    @fields{'header', @{PART_SEGMENTS()}, DATA()} = split /\Q${\(DELIMITER_LINE)}/, $line;
    @fields{ @{HEADER_SEGMENTS()} } = split /\Q${\(DELIMITER_HEADER)}/, $fields{'header'};
  }

  # get_text does a chart_escape on the part; after being written to the chart file and read back in,
  # the part should be unescaped.
  $fields{'part'} = IBEX::Escape::chart_unescape($fields{'part'}) if exists $fields{'part'};

  ## set 'data' so it won't blow up if accessed and nothing had been set for it
  my $self = bless {'data' => [], 'for_signing' => $for_signing}, $class;

  foreach my $param (@{PARAMS()}) {
    if (exists $fields{$param}) {
      $self->$param($fields{$param});
    }
    elsif ($param =~ /^_(.+)$/ && exists $fields{$1}) {
      my $emr_param = $1; # IBEX::EMR uses line_number key, we use _line_number to indicate read-only
      $self->$param($fields{$emr_param});
    }
  }

  return $self;
}

## Method: data
##
## Purpose: Get/set the 'data' section of the line
##
## Parameters: 0 (optional): The new value for 'data' can be one of the following:
##                           array ref of any of the other valid types,
##                           hash ref of values appropriate for a new IBEX::EMR::Line::DataSegment object,
##                           an IBEX::EMR::Line::DataSegment object,
##                           string of data from the chart file
##
## Returns: An array ref of IBEX::EMR::Line::DataSegment objects when not FLOWSHEET entries.
##          If the line is a FLOWSHEET entry, an array ref of the data string is returned
sub data {
  my $self = shift;
  my $data = shift;

  if (defined $data) {
    my @data;
    if (ref $data eq ref []) {
      @data = @{$data};
    }
    elsif (ref $data) {
      push @data, $data;
    }
    else {
      @data = split /\Q${\(DELIMITER_DATA)}/, $data;
    }

    my @parsed_data;

    my $nct = $self->nct();

    ## If we're doing a digital signature, don't change the data segment, because
    ## older entries could have all sorts of wackiness going on and we don't want
    ## to make something different than what was actually written to the chart
    if ($self->{'for_signing'}) {
      chomp $data[-1] if @data; ## remove the newline from the row
      @parsed_data = @data;
    }
    ## Flowsheet and Flowsheet Attributes don't have proper data entries, so handle them here
    elsif ($nct == IBEX::EMR::NCT_FLOWSHEET() || $nct == IBEX::EMR::NCT_FLOWSHEET_VS()) {
      push @parsed_data, $self->_handle_vs_entry(@data);
    }
    else {
      foreach my $data_segment (@data) {
        push @parsed_data, $self->_make_data_segment($data_segment);
      }
    }
    $self->{ DATA() } = \@parsed_data;
  }

  return $self->{ DATA() };
}

## Method: emr_line
##
## Purpose: Returns a hash reference with this line's info; this should be the same output as IBEX::EMR->emr_line
##          (with the addition of "hidden" parameters like 'line_number', which is set in IBEX::ERM->_load_emr after
##          that routine calls IBEX::EMR->emr_line)
##
## Parameters: None
##
## Returns: a reference to a hash containing the information for the chart entry
##
## Note: Here's a listing of what each location maps to:
##
##    0       1       2        3      4
##  header | nct | section | part | data
##
##  The header maps as follows:
##
##     0         1       2       3        4        5        6           7                8             9          10        11           12
##  sys_time : user : losecs : level : status : doc_id : no_link : inactive_time : inactive_user : table_xref : audio : chart_xref : user_time
##
sub emr_line {
  my $self = shift;

  my %fields;
  foreach my $param (@{HEADER_SEGMENTS()}, @{PART_SEGMENTS()}) {
    $fields{$param} = $self->$param();
  }
  foreach my $param (@{HIDDEN()}) {
    my $emr_param = substr($param, 1);
    $fields{$emr_param} = $self->$param() if defined $self->$param(); # if hidden params didn't exist in the input, leave them non-existent here
  }
  $fields{'header'} = join(DELIMITER_HEADER(), @fields{@{HEADER_SEGMENTS()}});
  $fields{DATA()} = $self->_get_data_text;

  return \%fields;
}

## Method: get_text
##
## Purpose: Get the text display for the line
##
## Parameters: None
##
## Returns: A delimited string of the data for the line, suitable for writing to a chart file
sub get_text {
  my $self = shift;

  ## Make sure we have a system time, which may not be set if writing the line
  unless ($self->{'sys_time'} =~ /\S/) {
    require IBEX::Time;
    $self->{'sys_time'} = IBEX::Time::timestamp();
  }

  my $header = join DELIMITER_HEADER(), @{$self}{ @{HEADER_SEGMENTS()} };

  # Only the part _needs_ to be escaped, but for nct and section it shouldn't hurt
  my @parts = map {IBEX::Escape::chart_escape($_);} @{$self}{ @{PART_SEGMENTS()} };

  return join DELIMITER_LINE(), $header, @parts, $self->_get_data_text();
}

## Method: _get_data_text
##
## Purpose: Gets the text of the 'data' section of the line
##
## Parameters: None
##
## Returns: A delimited string of the data segments of the line
##
## Note: If the 'data' section contains non-IBEX::EMR::Line::DataSegment segments,
##       a delimited string of the segments' text will be returned
sub _get_data_text {
  my $self = shift;

  my $nct = $self->nct();
  if ($nct == IBEX::EMR::NCT_FLOWSHEET() || $nct == IBEX::EMR::NCT_FLOWSHEET_VS()) {
    return join IBEX::EMR::Line::DataSegment::DELIMITER(), map {IBEX::Escape::chart_escape($_)} @{$self->data()}; # in case flow sheet attributes contain "&"
  }

  my @text;
  foreach my $data_segment (@{$self->data()}) {
    ## in case we don't have a DataSegment (Flowsheet, e.g.), just give the data back
    if (ref $data_segment eq 'IBEX::EMR::Line::DataSegment') {
      push @text, $data_segment->get_text();
    }
    else {
      push @text, $data_segment;
    }
  }

  return join DELIMITER_DATA(), @text;
}

## Method: user_time
##
## Purpose: Get/Set the user-defined time for a line
##
## Parameters: The new user-defined time for the line
##
## Returns: The user-defined time for a line, falling back to the sys_time if there
##          is no user-defined time made
sub user_time {
  my $self = shift;
  my $time = shift;

  if (defined $time) {
    $self->{'user_time'} = $time;
  }

  ## if we don't have a user_time, return the sys_time, so we have something
  return $self->{'user_time'} || $self->{'sys_time'};
}

## Method: _handle_vs_entry
##
## Purpose: Handle the FLOWSHEET chart entries, which don't use proper 'data' sections
##
## Parameters: The 'data' section for the line
##
## Returns: A delimited string of the 'data' segment
sub _handle_vs_entry {
  my $self = shift;
  my @data = @_;

  my @stored_data;
  foreach my $data (@data) {
    # split on undef or '' would return (), which would then be dropped from the final list.  But we want each element in the
    # list to preserve its position: order is important, so for example the attribute "on room air" needs to be kept at $data[5],
    # corresponding to 02 saturation.  So for undef or '' elements of the list we push '' instead of ().
    if (!defined($data) || $data eq '') {
      push @stored_data, '';
    } else {
        push @stored_data, map {IBEX::Escape::chart_unescape($_)} # ibex4c currently does a chart escape of posted flowsheet data (in case attributes contain things like "&")
          split(/\Q${\(IBEX::EMR::Line::DataSegment::DELIMITER)}/, $data, -1); # -1 means trailing delimiter will yield empty field ('' rather than undef)
    }
  }

  return @stored_data;
}

## Method: _make_data_segment
##
## Purpose: Convert a data segment to an IBEX::EMR::Line::DataSegment object, if necessary
##
## Parameters: 0: a segment of a chart line's 'data' section, OR
##                a hash ref suitable for creating a new IBEX::EMR::Line::DataSegment object, OR
##                an IBEX::EMR::Line::DataSegment object
##
## Returns: An IBEX::EMR::Line::DataSegment object
sub _make_data_segment {
  my $self = shift;
  my $data = shift;

  return $data if ref $data eq 'IBEX::EMR::Line::DataSegment';

  return IBEX::EMR::Line::DataSegment->new($data);
}

## Method: match_data_segments
##
## Purpose: Find sequences of DataSegments that match a particular pattern.
##          The pattern is an array of hash references, each of which specifies a DataSegment field and regex that the field's value should match;
##          for example, [{'chart_writer' => qr/^G1?$/, 'value' => /^$/}] finds the elements that start results table rows.  Use '*?' instead of such
##          a hash ref to specify wildcard matching between two other hashref patterns; currently only non-greedy matching is supported, and it is assumed that
##          matching patterns do not overlap within the target (after a successful match, searching continues after the end of the curreent match).
##
## Parameters: 0: an array reference to the list of DataSegment objects (usually obtained from IBEX::EMR::Line->data())
##             1: an array reference to the list of pattern elements
##
## Returns:    An array of array references, each of which is a sequence of structures of the form:
##                   {'val'   => a DataSegment matching part of the supplied pattern,
##                    'index' => that DataSegment's location in the original target list
##                   }
##
## TODO: Promote to an actual method if this proves useful

sub match_data_segments {
  my @targets  = @{$_[0]};
  my @patterns = @{$_[1]};

  my $target  = _make_target_for_search(@targets);
  my $pattern = _make_pattern_for_search(@patterns);
  my @matches;

  while ($target->{'next'}->()) {
    if ($pattern->{'cond'}->($target)) {
      $pattern->{'match'}->($target);
    } else {
      $pattern->{'fail'}->($target);
      next;
    }
    if (!$pattern->{'next'}->()) {
      $target->{'skip'}->();
      push @matches, [$pattern->{'list'}->()];
      $pattern->{'reset'}->();
    }
  }

  return @matches;
}

sub _make_target_for_search {
  my @targets = @_;
  my $target = _construct_list('val', @targets);

  my $current = $target;
  my $redo    = $target;
  # 'advance' is for a failed match, moves the start-of-search pointer ahead one spot
  # 'skip' is for a successful match, moves the start-of-search pointer to the end of the current match
  my $target_wrap = {'val'     => sub {return $current->{'val'};},
                     'index'   => sub {return $current->{'index'};},
                     'next'    => sub {$current = $current->{'next'};
                                       if ($current) {
                                         return $current->{'val'};
                                       } else {
                                         return;
                                       }
                                     },
                     'advance' => sub {$redo = $redo->{'next'};
                                       $current = $redo;
                                       if ($current) {
                                         return $current->{'val'};
                                       } else {
                                         return;
                                       }
                                     },
                     'skip'    => sub {$redo = $current; # assumes patterns do not overlap within target
                                       if ($current) {
                                         return $current->{'val'};
                                       } else {
                                         return;
                                       }
                                     },
                    };
  return $target_wrap;
}

sub _make_pattern_for_search {
  my @patterns = @_;
  my $pattern = _construct_list('cond', @patterns);
  $pattern = $pattern->{'next'}; # Cut off initial null element, to make resetting the pattern a bit easier

  my $current = $pattern;
  my @current_matches = ();
  my @star_matches = ();
  # 'cond' performs the actual test of the current pattern element against the current target element (collecting non-matching target elements
  #        if a wildcard was specified)
  # 'match' appends whatever just matched to the current subset of the pattern that has matched so far
  # 'fail' clears the lists of what had currently matched, resets the pattern to its start point, and advances the target pointer (to start a
  #        new match attempt)
  my $pattern_wrap = {'next'  => sub {$current = $current->{'next'};
                                      if ($current) {
                                        return $current->{'cond'};
                                      } else {
                                        return;
                                      }
                                    },
                      'reset' => sub {@current_matches = ();
                                      @star_matches = ();
                                      $current = $pattern;
                                    },
                      'cond'  => sub {my $target = $_[0];
                                      if ($current->{'cond'} eq '*?') {
                                        $current = $current->{'next'};
                                        my $goal_cond = $current->{'cond'}; # what comes after the star
                                        @star_matches = ();
                                        my $matched;
                                        {do {
                                          my $target_val = $target->{'val'}->();
                                          push @star_matches, {'val' => $target_val, 'index' => $target->{'index'}->()};
                                          if (!grep {$target_val->$_() !~ $goal_cond->{$_}} keys %$goal_cond) {
                                            $matched = 1;
                                            last;
                                          }
                                        } while ($target->{'next'}->());}
                                        return $matched;
                                      } else {
                                        my $target_val = $target->{'val'}->();
                                        my $cond = $current->{'cond'};
                                        return !grep {$target_val->$_() !~ $cond->{$_}} keys %$cond;
                                      }
                                    },
                      'match' => sub {my $target = $_[0];
                                      if (@star_matches) {
                                        push @current_matches, @star_matches;
                                        @star_matches = ();
                                      } else {
                                        push @current_matches, {'val' => $target->{'val'}->(), 'index' => $target->{'index'}->()};
                                      }
                                    },
                      'fail'  => sub {my $target = $_[0];
                                      @current_matches = ();
                                      @star_matches = ();
                                      $current = $pattern;
                                      $target->{'advance'}->();
                                    },
                      'list'  => sub {return @current_matches;},
                     };
  return $pattern_wrap;
}

sub _construct_list {
  my $key_name = shift;
  my @elements = @_;

  my $list = {$key_name => undef, 'index' => undef};
  my $list_curr = $list;
  my $index = 0;
  foreach my $element (@elements) {
    $list_curr->{'next'} = {$key_name => $element, 'index' => $index};
    $list_curr = $list_curr->{'next'};
    $index++;
  }
  $list_curr->{'next'} = undef;
  return $list;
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
  $function =~ s/.*:://;## Remove the IBEX::EMR::Line:: that would appear at the start

  unless (exists PARAMS_LOOKUP()->{$function}) {
    die $AUTOLOAD . ' is not a known subroutine';
  }

  if ( defined $value && ($function !~ /^_/ || !exists $self->{$function}) ) { # allow initialization of read-only (leading underscore) but not later modification
    $self->{$function} = $value;
  }

  return $self->{$function};
}

# To appease AUTOLOAD.
sub DESTROY {
}

1;
