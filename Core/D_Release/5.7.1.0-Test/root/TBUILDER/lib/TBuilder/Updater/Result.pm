use strict;

# Package: TBuilder::Updater::Result
#
# Purpose: Store result, conflict, and notification data for Status object
#
# Methods: new
#          finished
#          columns
#          titles
#          get_selected
#          message
#          options
#          resolution
#          response

package TBuilder::Updater::Result;

use constant {
  FORCE     => 0,
  WAIT      => -1,
  STOP      => -2,
  SKIP      => -3,
  SKIP_ALL  => -4,
  TIMED_OUT => -5,
};

use constant RESPONSE_WORDING => {
  WAIT()      => 'Wait',
  STOP()      => 'Stop',
  SKIP()      => 'Skip',
  SKIP_ALL()  => 'Skip All',
  TIMED_OUT() => 'Timed Out',
};

# Method:  new
# Purpose: Create new Result object
# Params:  none
# Returns: self
sub new {
  my $class = shift;

  my $self = bless {
    'columns'  => [],
    'finished' => '',
    'message'  => '',
    'options'  => [],
    'response' => '',
    'titles'   => {},
  }, $class;
  return $self;
}

# Method:  finished
# Purpose: Set and get finished flag
# Params:  0: flag for finished (optional)
# Returns: flag for finished
sub finished {
  my $self = shift;
  my $finished = shift;

  if (defined $finished) {
    $self->{'finished'} = $finished;
  }
  return $self->{'finished'};
}

# Method:  columns
# Purpose: Set and get columns for display
# Params:  0: array or arrayref of columns
# Returns: arrayref of columns
sub columns {
  my $self = shift;
  my $columns = ref $_[0] eq ref [] ? shift : [@_];

  foreach my $column (@{$columns}) {
    if (!ref $column) {
      push @{$self->{'columns'}}, $column;
    }
    elsif (ref $column eq ref {}) {
      $self->titles($column);
      push @{$self->{'columns'}}, keys %{$column};
    }
  }

  return $self->{'columns'};
}

# Method:  titles
# Purpose: Set and get fields for titles
# Params:  0: hash or hashref of fields
# Returns: flag for finished
sub titles {
  my $self = shift;
  my $fields = ref $_[0] eq ref {} ? shift : {@_};

  if (%{$fields}) {
    @{$self->{'titles'}}{keys %{$fields}} = values %{$fields};
  }

  return $self->{'titles'};
}

# Method:  get_selected
# Purpose: Get the selected option
# Params:  none
# Returns: selected option
sub get_selected {
  my $self = shift;

  my $selected;
  my $response = $self->response();
  if ($response >= FORCE()) {
    my $options = $self->options();
    if (defined $options->[$response]) {
      $selected = $options->[$response];
    }
  }
  return $selected;
}

# Method:  message
# Purpose: Set and get the message to display
# Params:  0: message string (optional)
# Returns: message string
sub message {
  my $self = shift;
  my $message = shift;

  if (defined $message) {
    $self->{'message'} = $message;
  }
  return $self->{'message'};
}

# Method:  options
# Purpose: Set and get the options
# Params:  0: array or arrayref of options (optional)
# Returns: arrayref of options
sub options {
  my $self = shift;
  my $options = ref $_[0] eq ref [] ? shift : [@_];

  push @{$self->{'options'}}, @{$options} if @{$options};

  return $self->{'options'};
}

# Method:  resolution
# Purpose: Get the resolution for the conflict
# Params:  0: field to display
# Returns: resolution string
sub resolution {
  my $self = shift;
  my $field = shift;

  my $resolution;
  if (my $message = $self->message()) {
    $resolution = $message;
    if (my $selected = $self->get_selected()) {
      $resolution .= ' (Selected: '.$selected->{'data'}->{$field}.')';
    }
    else {
      my $response = $self->response();
      if ($response <= WAIT()) {
        $resolution .= ' ('.RESPONSE_WORDING()->{$response}.')';
      }
    }
  }
  return $resolution;
}

# Method:  response
# Purpose: Set and get the response
# Params:  0: response (optional)
# Returns: response
sub response {
  my $self = shift;
  my $response = shift;

  if (defined $response) {
    $self->{'response'} = $response;
  }
  return $self->{'response'};
}

1;
