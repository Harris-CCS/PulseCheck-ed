use strict;

# Package: TransferTool::Config::Interface
#
# Purpose: Configuration for individual interfaces.
#
# Methods: new
#          active
#          available_options
#          available_queue_options
#          code
#          description
#          errors
#          module
#          name
#          option
#          parse
#          product
#          queue
#          triggers
#          _add_error
#          _add_option
#          _add_queue_option
#          _add_trigger
#          _init
#          _parse_option
#          _parse_queue
#          _replace_variables
#          _reset_errors
#          _variable_root
#
# Test: Configuration.t
package TransferTool::Config::Interface;

use XML::Simple;
use File::Spec qw(canonpath);

use IBEX::Utils;
use TransferTool::Util qw(is_blank);
use TransferTool::Constants qw(:all);

# Default arguments
use constant DEFAULT_ARGUMENTS => { 'name' => undef, };

use constant { DEFAULT_PRIORITY => 9000, };

# Used by _replace_variables to defined the supported
# variables and the method that is called when they are encountered.
use constant SUPPORTED_VARIABLES => {
  'ROOT' => '_variable_root',
};

# Error messages
use constant {
  ERROR_MISSING_NAME => 'Unable to parse interface. Missing name setting.',
  ERROR_MISSING_MODULE =>
      'Unable to parse interface. Missing module setting (%s).',
  ERROR_MISSING_MODULE_ACTIVE =>
      'Unable to parse interface. Missing module active setting. (%s).',
  ERROR_MISSING_MODULE_NAME =>
      'Unable to parse interface. Missing module name setting. (%s).',
  ERROR_MISSING_PRODUCT =>
      'Unable to parse interface. Missing product setting. (%s)',
  ERROR_MISSING_DESCRIPTION =>
      'Unable to parse interface. Missing description setting. (%s)',
  ERROR_MISSING_MODULE_OPTIONS =>
      'Unable to parse interface. Missing module options. (%s)',
  ERROR_MISSING_CODE =>
      'Unable to parse interface. Missing code setting. (%s)',
  ERROR_INVALID_OPTION_NO_VAL =>
      'Unable to parse interface. Missing val setting for option %s. (%s)',
  ERROR_INVALID_TRIGGER_OPTION =>
      'Unable to parse interface. Option %s is not a valid trigger. (%s)',
  ERROR_INVALID_TRIGGER_NO_FILE_REGEX =>
      'Unable to parse interface. Trigger is missing the file regular expression. (%s/file_regex)',
  ERROR_INVALID_TRIGGER_NO_MODULE =>
      'Unable to parse interface. Trigger is missing the module tag. (%s/module)',
  ERROR_INVALID_TRIGGER_PRIORITY =>
      'Unable to parse interface. Trigger priority is not a numeric value (%s). (%s/priority)',
  ERROR_INVALID_TRIGGER_REGULAR_EXPRESSION =>
      'Unable to parse interface. Invalid trigger regular expression (%s). (%s/file_regex).',
  ERROR_OPTION_DOES_NOT_EXIST =>
      "Unable to retrieve option value.  Option '%s' does not exist.",
  ERROR_INVALID_QUEUE_OPTIONS =>
      "Unable to parse interface.  Invalid queue options (%s).",
  ERROR_UNKNOWN_VARIABLE =>
      'Unable to replace variable $$%s$$.  It is not a supported variable.',
  ERROR_QUEUE_OPTION_DOES_NOT_EXIST =>
      "Unable to retrieve queue option value.  Option '%s' does not exist.",
};

## Method: new
## Purpose: Constructor
## Parameters: new object
sub new {
  my $class = shift;

  # Bless and initialize class
  my $self = bless {}, $class;
  $self->_init(@_);

  return $self;
}

# Method:  active (read-only)
# Purpose: Interface is active.  Active is populated
#          when TransferTool::Config::Interface::parse()
#          is called.
# Params:  None
# Returns: boolean
sub active {
  my ($self) = shift;

  return $self->{ active };
}

# Method:  available_options
# Purpose: Returns a list of available options
#
# Params:  none
# Returns: arrayref
sub available_options {
  my $self = shift;

  my @keys;
  if ( ref( $self->{ options } ) eq 'HASH' ) {
    @keys = sort keys %{ $self->{ options } };
  }

  return \@keys;

}

# Method:  available_queue_options
# Purpose: Returns a list of available queue options
#
# Params:  none
# Returns: arrayref
sub available_queue_options {
  my $self = shift;

  my @keys;
  if ( ref( $self->{ queue } ) eq 'HASH' ) {
    @keys = sort keys %{ $self->{ queue } };
  }

  return \@keys;

}

# Method:  code (read-only)
# Purpose: Interface code. Code is populated
#          when TransferTool::Config::Interface::parse()
#          is called.
# Params:  None
# Returns: string
sub code {
  my ($self) = shift;

  return $self->{ code };
}

# Method:  description (read-only)
# Purpose: Interface description.  Description is populated
#          when TransferTool::Config::Interface::parse()
#          is called.
# Params:  None
# Returns: string
sub description {
  my ($self) = shift;

  return $self->{ description };
}

# Method:  errors
# Purpose: List of errors that occured during the
#          the last call to load_settings or
#          create_assertion
# Params:  None
# Returns: errors
sub errors {
  my ($self) = @_;

  return defined $self->{ errors } ? $self->{ errors } : [];

}

# Method:  module (read-only)
# Purpose: Interface module name.  Module name is populated
#          when TransferTool::Config::Interface::parse()
#          is called.
# Params:  None
# Returns: string
sub module {
  my ($self) = shift;

  return $self->{ module };
}

# Method:  name
# Purpose: Interface name
# Params:  string: optional
# Returns: string
sub name {
  my ( $self, $name ) = @_;

  $self->{ name } = $name if defined($name);

  return $self->{ name };

}

# Method:  option
# Purpose: Retrieve option value
# Params:  option name
# Returns: option value
sub option {
  my ( $self, $name, $die_on_undefined ) = @_;

  $die_on_undefined = TRUE() unless defined $die_on_undefined;

  if ( ref( $self->{ options } ) ne 'HASH'
    || !exists $self->{ options }->{ $name } )
  {
    if ($die_on_undefined) {
      die sprintf( sprintf( ERROR_OPTION_DOES_NOT_EXIST(), $name ) );
    }
  }

  return $self->{ options }->{ $name };

}

## Method:  parse
## Purpose: Parse interface's configuration and verifies the required
##          values and options are populated.  If any errors occurs,
##          it will return FALSE and populate TransferTool::Config::Interface::errors
##          with any error messages.
##
## Params:  0: options hashref (generated using XML::Simple)
## Returns: boolean
sub parse {
  my ( $self, $config ) = @_;

  # Reset errors and options
  $self->_reset_errors();
  delete $self->{ options };

  # Interface must have a name defined
  if ( is_blank( $self->name() ) ) {
    $self->_add_error( ERROR_MISSING_NAME() );
    return FAILURE();
  }

  # Root XPath (used for more description error messaging)
  my $xpath_root = sprintf( '//instance/outbound/paths/%s', $self->name() );

  # Get product name
  my $product = $config->{ 'product' };
  if ( is_blank($product) ) {
    my $xpath = sprintf( '%s/@product', $xpath_root );
    $self->_add_error( sprintf( ERROR_MISSING_PRODUCT(), $xpath ) );
    return FAILURE();
  }
  $self->{ product } = $product;

  # Get description
  my $description = $config->{ 'description' };
  if ( is_blank($description) ) {
    my $xpath = sprintf( '%s/@description', $xpath_root );
    $self->_add_error( sprintf( ERROR_MISSING_DESCRIPTION(), $xpath ) );
    return FAILURE();
  }
  $self->{ description } = $description;

  # Get code
  my $code = $config->{ 'code' };
  if ( is_blank($code) ) {
    my $xpath = sprintf( '%s/@code', $xpath_root );
    $self->_add_error( sprintf( ERROR_MISSING_CODE(), $xpath ) );
    return FAILURE();
  }
  $self->{ code } = $code;

  # Get module
  my $module = $config->{ 'module' };
  if ( !defined $module || ref($module) ne 'HASH' ) {
    my $xpath = sprintf( '%s/module', $xpath_root );
    $self->_add_error( sprintf( ERROR_MISSING_MODULE(), $xpath ) );
    return FAILURE();
  }

  # Get module name
  my $name = $module->{ 'name' };
  if ( is_blank($name) ) {
    my $xpath = sprintf( '%s/module/@name', $xpath_root );
    $self->_add_error( sprintf( ERROR_MISSING_MODULE_NAME(), $xpath ) );
    return FAILURE();
  }
  $self->{ module } = $name;

  # Get active
  my $active = $self->_parse_option( $module->{ 'active' } );
  if ( !defined $active ) {
    my $xpath = sprintf( '%s/module/@active', $xpath_root );
    $self->_add_error( sprintf( ERROR_MISSING_MODULE_ACTIVE(), $xpath ) );
    return FAILURE();
  }
  $self->{ active } = $active;

  # Get options
  my $options = $module->{ 'options' };
  if ( !defined $options || ref($options) ne 'HASH' ) {
    my $xpath = sprintf( '%s/module/options', $xpath_root );
    $self->_add_error( sprintf( ERROR_MISSING_MODULE_OPTIONS(), $xpath ) );
    return FAILURE();
  }

  # Parse options
  foreach my $key ( keys %{ $module->{ 'options' } } ) {

    # Skip sort attribute
    next if $key eq 'sort';

    my $option = $module->{ 'options' }->{ $key };
    my $xpath = sprintf( '%s/module/options/%s', $xpath_root, $key );

    # Get option value
    my $value = $self->_parse_option($option);
    if ( !defined $value ) {
      $self->_add_error(
        sprintf( ERROR_INVALID_OPTION_NO_VAL(), $key, $xpath ) );
      return FAILURE();
    }
    $self->_add_option( $key, $value );

    # If option is a trigger
    if ( defined( $option->{ type } ) && $option->{ type } eq 'trigger' ) {
      unless ( $self->_add_trigger( $key, $option, $xpath ) ) {
        $self->_add_error(
          sprintf( ERROR_INVALID_TRIGGER_OPTION(), $key, $xpath ) );
        return FAILURE();
      }
    }

  }
  
  # Get queue options
  if ( $self->_parse_queue($module, $xpath_root) eq FAILURE()) {
    return FAILURE();
  }

  return SUCCESS();
}

# Method:  product (read-only)
# Purpose: Interface product.  Product is populated
#          when TransferTool::Config::Interface::parse()
#          is called.
# Params:  None
# Returns: string
sub product {
  my ($self) = shift;

  return $self->{ product };
}

# Method:  queue
# Purpose: Retrieve queue option value
# Params:  option name
# Returns: option value
sub queue {
  my ( $self, $name, $die_on_undefined ) = @_;

  $die_on_undefined = TRUE() unless defined $die_on_undefined;

  if ( ref( $self->{ queue } ) ne 'HASH'
    || !exists $self->{ queue }->{ $name } )
  {
    if ($die_on_undefined) {
      die sprintf( sprintf( ERROR_QUEUE_OPTION_DOES_NOT_EXIST(), $name ) );
    }
  }

  return $self->{ queue }->{ $name };

}

# Method:  triggers
# Purpose: Returns hashref of configured triggers.  The key
#          is the trigger name and it's value is the hashref
#          that was read when the configuration was parsed.
#
# Params:  none
# Returns: hashref
sub triggers {
  my ($self) = @_;

  return $self->{ triggers };

}

# Method:  _add_error
# Purpose: Adds error message to internal error array ($self->{ errors }).
# Params:  string
# Returns: Nothing
sub _add_error {
  my ( $self, $error ) = @_;

  if ( !defined $self->{ errors } ) {
    $self->{ errors } = [];
  }
  push @{ $self->{ errors } }, $error;
}

# Method:  _add_option
# Purpose: Add option name and value to available options
# Params:  0: option name
#          1: option value
# Returns: Nothing
sub _add_option {
  my ( $self, $name, $value ) = @_;

  # Initialize _options hashref if
  # not defined.
  if ( !defined $self->{ options } ) {
    $self->{ options } = {};
  }

  # Store option
  $self->{ options }->{ $name } = $value;

  return SUCCESS();
}

# Method:  _add_trigger
# Purpose: Add trigger to internal hash of available triggers.
#          Before a trigger is added, it will verify it has been properly
#          defined by making sure a 'file_regex' and 'module' are defined.
#          It will error if the 'file_regex' is not a valid regular expression
#
# Params:  0: trigger name
#          1: trigger option hashref
#          2: trigger xpath
# Returns: boolean
sub _add_trigger {
  my ( $self, $name, $option, $xpath ) = @_;

  # Initialize triggers hashref
  # if not defined.
  if ( !defined $self->{ triggers } ) {
    $self->{ triggers } = {};
  }

  # Verify file_regex is defined
  if ( is_blank( $option->{ file_regex } ) ) {
    $self->_add_error(
      sprintf( ERROR_INVALID_TRIGGER_NO_FILE_REGEX(), $xpath ) );
    return FAILURE();
  }
  else {
    eval { $option->{ compiled_regex } = qr/$option->{ file_regex }/ };
    if ($@) {
      $self->_add_error(
        sprintf(
          ERROR_INVALID_TRIGGER_REGULAR_EXPRESSION(),
          $option->{ file_regex }, $xpath
        )
      );
      return FAILURE();
    }
  }

  # Verify module is defined
  if ( is_blank( $option->{ module } ) ) {
    $self->_add_error( sprintf( ERROR_INVALID_TRIGGER_NO_MODULE(), $xpath ) );
    return FAILURE();
  }

  # If priority is defined, make sure its a digit
  if ( defined $option->{ priority } && $option->{ priority } !~ /^\d+$/ ) {
    $self->_add_error(
      sprintf(
        ERROR_INVALID_TRIGGER_PRIORITY(),
        $option->{ priority }, $xpath
      )
    );
    return FAILURE();
  }
  elsif ( !defined $option->{ priority } ) {
    $option->{ priority } = DEFAULT_PRIORITY();
  }
  $option->{ priority } = sprintf( '%06d', $option->{ priority } );

  # Store option
  $self->{ triggers }->{ $name } = $option;

  return SUCCESS();
}

# Method:  _add_queue_option
# Purpose: Add option name and value to available queue options
# Params:  0: option name
#          1: option value
# Returns: Nothing
sub _add_queue_option {
  my ( $self, $name, $value ) = @_;

  # Initialize queue hashref if
  # not defined.
  if ( !defined $self->{ queue } ) {
    $self->{ queue } = {};
  }
  
  # Replace any variables
  $value = $self->_replace_variables($value);

  # Store option
  $self->{ queue }->{ $name } = $value;

  return SUCCESS();
}

# Method:  _init
# Purpose: Initializes object with default values
#          which are defined in DEFAULT_ARGUMENTS constant.
# Params:  string
# Returns: none
sub _init {
  my $self = shift;
  my $args_ref = ref $_[0] eq 'HASH' ? shift : { @_ };

  # Unpack optional arguments and set defaults ...
  %{ $self } = ( %{ $self->DEFAULT_ARGUMENTS() }, %{ $args_ref } );

}

# Method:  _parse_option
# Purpose: Retrieve option's value and perform any additional formatting
#
# Params:  0: option name
#          1: option's hashref
# Returns: option value
sub _parse_option {
  my ( $self, $option ) = @_;

  # Return undef if $option is not a hashref or
  # no key val exists
  if ( ref($option) ne 'HASH' || !defined $option->{ val } ) {
    return;
  }

  # Convert Yes/No to constants
  my $value = $option->{ val };
  if ( defined( $option->{ select } ) && $option->{ select } =~ /^YES\|NO$/i )
  {
    if ( $value =~ /^YES$/i ) {
      $value = YES();
    }
    else {
      $value = NO();
    }

  }
  # If option is of type 'path', normalize file path
  elsif ( defined( $option->{ type } ) && $option->{ type } eq 'path' ) {
    $value = File::Spec->canonpath($value);
  }
  return $value;
}

# Method:  _parse_queue
# Purpose: Retrieve queue option's value.
#          NOTE: Not all interfaces have a queue setting
#
# Params:  0: option name
#          1: option's hashref
# Returns: option value
sub _parse_queue {
  my ( $self, $module, $xpath_root) = @_;
  
  # Get queue options (Not all interfaces have a queue)
  my $queue = $module->{ 'queue' };
  return SUCCESS() unless defined $queue;
  
  if ( ref($queue) ne 'HASH' ) {
    my $xpath = sprintf( '%s/module/queue', $xpath_root );
    $self->_add_error( sprintf( ERROR_INVALID_QUEUE_OPTIONS(), $xpath ) );
    return FAILURE();
  }
  
  # Parse queue options
  foreach my $key ( keys %{ $queue } ) {
    $self->_add_queue_option($key, $queue->{ $key }); 
  }
  
  # Check to see if any error occured while
  # adding queue options
  if (scalar(@{ $self->errors() })) {
    return FAILURE();
  }

  return SUCCESS();
}

# Method:  _reset_errors
# Purpose: Resets the array Configuration::errors
# Params:  none
# Returns: none
sub _reset_errors {
  my $self = shift;

  $self->{ errors } = [];
}

# Method:  _replace_variables
# Purpose: Replaces all variables (ie $$VARIABLE$$) with their
#          value.  The variable must be defined in the
#          constant SUPPORTED_VARIABLES.
# Params:  string
# Returns: string
sub _replace_variables {
  my ($self, $string) = @_;
  
  # Seach for variables (ie $$VARIABLE$$)
  while ($string =~ /\$\$(.*?)\$\$/gi) {
    
    # Make sure variable is a supported variable
    my $variable = $1;
    if (! defined SUPPORTED_VARIABLES()->{ uc($variable) }) {
        $self->_add_error(
          sprintf( ERROR_UNKNOWN_VARIABLE(), $variable ) );
        next;
    }
    
    # Call method and replace variable with result
    my $method = SUPPORTED_VARIABLES()->{ uc($variable) };
    my $replace = $self->$method();
    $string =~ s/\$\$$variable\$\$/$replace/;
  }
  
  return $string;
  
}

# Method:  _variable_root
# Purpose: Returns PulseCheck's root directory. This is called by
#           _replace_variables to replace the variable $$ROOT$$       
#
# Params:  none
# Returns: none
sub _variable_root {
    my $self = shift;
    
    return File::Spec->canonpath( IBEX::Utils::get_root() );
}

1;
