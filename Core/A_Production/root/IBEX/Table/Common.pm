use strict;

# Package: IBEX::Table::Common
#
# Purpose: Holds the common methods for IBEX::Table::* objects
#          It's  like an abstract class or interface,
#          so an IBEX::Table::Common object should not be created.
#
# Methods: new
#          AUTOLOAD
#          init
#          _use_package
#
# Tests:

package IBEX::Table::Common;

use IBEX::die_handler;
use vars qw($AUTOLOAD);

# add to PARAMS in child package
use constant PARAMS => {
  'type' => '',
};

# Method:  new
# Purpose: Create a new IBEX::Table::* object
# Params:  0: parameters hash or hashref
#             keys: fields in PARAMS
# Returns: self
sub new {
  my $class = shift;
  my $params = ref $_[0] eq ref {} ? shift : {@_};

  die __PACKAGE__." is an abstract class\n" if $class eq __PACKAGE__;

  if (exists $class->PARAMS()->{'type'}) {
    # make the object class into the child type if it exists
    if (my $type = $params->{'type'}) {
      if (_use_package($class.'::'.$type)) {
        $class .= '::'.$type;
      }
    }
    else {
      # store the child class as type
      my @package = split '::', $class;
      if (@package == 4) {
        $params->{'type'} = $package[3];
      }
    }
  }

  my $self = bless {}, $class;
  $self->init($params);
  return $self;
}

# Method:  AUTOLOAD
# Purpose: set and get fields in PARAMS
# Params:  0: parameter value (optional)
# Returns: parameter value
sub AUTOLOAD {
  my $self = shift;
  my @values = ref $_[0] eq ref [] ? @{$_[0]} :
               defined $_[0]       ? @_ : ();

  my $param = $AUTOLOAD;
  $param =~ s/.*:://;

  if (!exists $self->PARAMS()->{$param}) {
    die 'Object method "'.$AUTOLOAD.'" does not exist.'."\n";
  }
  if (@values) {
    my $value = $values[0];
    my $param_type = $self->PARAMS()->{$param};
    if (!ref $param_type) {
      if ($param_type =~ /^IBEX::/ && !UNIVERSAL::isa($value, $param_type) && _use_package($param_type)) {
        $value = $param_type->new(@values);
      }
    }
    elsif (ref $param_type eq ref []) {
      if (ref $value ne ref []) {
        $value = [@values];
      }
      if (my $class = $param_type->[0]) {
        for my $i (0 .. $#{$value}) {
          my $item = $value->[$i];
          if (!UNIVERSAL::isa($item, $class) && _use_package($class)) {
            $value->[$i] = $class->new($item);
          }
        }
      }
    }
    elsif (ref $param_type eq ref {}) {
      if (ref $value ne ref {}) {
        $value = {@values};
      }
    }

    $self->{$param} = $value;
  }
  return $self->{$param};
}

# Method:  init
# Purpose: default initialization of parameters
# Params:  0: hashref of parameters
# Returns: none
sub init {
  my $self = shift;
  my $params = shift;

  foreach my $param (keys %{$self->PARAMS()}) {
    my $default = $self->PARAMS()->{$param};
    if (!ref $default && $default !~ /^IBEX::/) {
      $self->{$param} = $default;
    }
    elsif (ref $default eq ref []) {
      $self->{$param} = [];
    }
    elsif (ref $default eq ref {}) {
      $self->{$param} = {};
    }
    if (exists $params->{$param}) {
      $self->$param($params->{$param});
    }
  }
  return;
}

# Method:  _use_package
# Purpose: require package
# Params:  0: package name
# Returns: true if found
sub _use_package {
  my $package = shift;
  
  return eval "require $package;";
}

1;
