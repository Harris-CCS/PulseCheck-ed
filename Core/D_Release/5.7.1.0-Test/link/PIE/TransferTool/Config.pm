use strict;

## Package: TransferTool::Config
##
## Purpose: Configuration for TransferTool instance. An instance contains one
##          or more interfaces.  Each interface configuration is stored as
##          a TransferTool::Config::Interface object
##
## Methods: new
##          _add_error
##          _add_interface
##          _parse_instance_info
##          _parse_interfaces
##          _reset
##          _reset_errors
##          description
##          errors
##          filename
##          interface
##          interfaces
##          parse
##          raw
##          title
##          updated
package TransferTool::Config;

use XML::Simple;
use Scalar::Util qw(blessed);

use TransferTool::Config::Interface;

use TransferTool::Util qw(is_blank);
use TransferTool::Constants qw(:all);

# These properties will be reset before every call
# to TransferTool::Config::parse
use constant RESET_PROPERTIES =>
    [ 'description', 'filename', 'interfaces', 'raw', 'title', ];

# Error messages
use constant {
  ERROR_NO_INTERFACES =>
      'Unable to retrieve list of interfaces.  The instance does not have any interfaces defined.',
  ERROR_MISSING_FILENAME =>
      'Unable to parse configuration file. No filename provided.',
  ERROR_UPDATED_INVALID_FILE =>
      'Unable to check file has been updated. The file that was parsed no longer exists (%s).',
  ERROR_UPDATED_MISSING_FILENAME =>
      'Unable to check file has been updated. No file has been parsed.',
  ERROR_INVALID_FILE =>
      'Unable to parse configuration file. Invalid file path (%s).',
  ERROR_MISSING_REQUIRED_FIELD =>
      'Unable to parse configuration file. Missing required field: %s.',
  INVALID_XML_FILE =>
      'Unable to parse configuration file. File (%s) is not valid XML: %s',
  ERROR_INTERFACE_DOES_NOT_EXIST =>
      "Unable to retrieve interface configuration. Interface '%s' does not exist.",
  ERROR_CANNOT_ADD_INTERFACE_NO_NAME =>
    "Unable to add interface. Interface has no name.",
  ERROR_CANNOT_ADD_INTERFACE_INVALID_OBJECT =>
    "Unable to add interface %s. The object passed is not a valid TransferTool::Config::Interface object.", 
};

## Method: new
## Purpose: Constructor
## Parameters: new object
sub new {
  my $class = shift;

  # Bless class
  my $self = bless {}, $class;

  return $self;
}

## Method:  description (read only)
## Purpose: Instance description.  The description is populated
##          when TransferTool::Config::parse is called successfully.
##
## Params:  none
## Returns: description
sub description {
  my ($self) = shift;

  return $self->{ description };
}

## Method:  errors
## Purpose: List of errors that occured during the
##          the last call to TransferTool::Config::parse.
##
## Params:  None
## Returns: arrayref
sub errors {
  my ($self) = @_;

  return defined $self->{ errors } ? $self->{ errors } : [];

}

## Method:  filename (read only)
## Purpose: XML configuration filename. The filename is populated
##          when TransferTool::Config::parse is called successfully.
##
## Params: none
## Returns: string
sub filename {
  my $self = shift;

  return $self->{ 'filename' };
}

## Method:  interface
## Purpose: Retrieve interface configuration by name.  If
##          the interface is defined, it will return it's
##          configuration.  It will die if the interface is not
##          defined.
##
## Params:  0: interface name
## Returns: 0: TransferTool::Config::Interface
sub interface {
  my ( $self, $name ) = @_;

  if ( ref( $self->{ interfaces } ) ne 'HASH'
    || !exists $self->{ interfaces }->{ $name } )
  {
    die sprintf( sprintf( ERROR_INTERFACE_DOES_NOT_EXIST(), $name ) );
  }

  return $self->{ interfaces }->{ $name };

}

## Method:  interfaces
## Purpose: Retrieve array of instance's interfaces. It will die
##          if no interfaces are defined.
##
## Params:  none
## Returns: array containing TransferTool::Config::Interface
sub interfaces {
  my $self = shift;

  ## No interfaces are defined
  if ( ref( $self->{ interfaces } ) ne 'HASH' ) {
    die ERROR_NO_INTERFACES();
  }

  # Create array containing interfaces
  my @array;
  foreach my $key ( sort keys %{ $self->{ interfaces } } ) {
    push @array, $self->{ interfaces }->{ $key };
  }

  return @array;
}

## Method:  parse
## Purpose: Parses XML configuration file and verifies required
##          settings are defined correctly.  If any errors occurs,
##          it will return FALSE and populate TransferTool::Config::errors
##          with any error messages.
##
## Params:  0: XML configuration filename
## Returns: boolean
sub parse {
  my ( $self, $filename ) = @_;

  # Reset
  $self->_reset();

  # Check for valid filename
  if ( is_blank($filename) ) {
    $self->_add_error( ERROR_MISSING_FILENAME() );
    return FAILURE();
  }
  elsif ( !-e $filename ) {
    $self->_add_error( sprintf( ERROR_INVALID_FILE(), $filename ) );
    return FAILURE();
  }

  # Create parser
  my $parser = new XML::Simple(
    'KeyAttr'       => '',
    'KeepRoot'      => TRUE(),
    'ForceArray'    => ['rule'],
    'SuppressEmpty' => TRUE()
  );

  # Parse XML and return hashref
  my $raw;
  eval { $raw = $parser->XMLin($filename); };
  if ($@) {
    $self->_add_error( sprintf( INVALID_XML_FILE(), $filename, $@ ) );
    return FAILURE();
  }
  
  # Get instance
  my $instance = $raw->{ 'instance' };
  if ( !defined $instance ) {
    $self->_add_error(
      sprintf( ERROR_MISSING_REQUIRED_FIELD(), '//instance' ) );
    return FAILURE();
  }

  # Parse instance information (title, description)
  if ( $self->_parse_instance_info($instance) == FAILURE() ) {
    return FAILURE();
  }

  # Parse interfaces
  if ( $self->_parse_interfaces($instance) == FAILURE() ) {
    return FAILURE();
  }

  # Save filename and timestamp
  $self->{ 'raw' }       = $raw;
  $self->{ 'filename' }  = $filename;
  $self->{ 'timestamp' } = ( stat($filename) )[9];

  return SUCCESS();

}

# Method: raw
# Purpose: Stores the unaltered hashref results
#          from XML::Simple
#
# Params: none
# Returns: hashref
sub raw {
  my $self = shift;

  return $self->{ 'raw' };
}

# Method:  title
# Purpose: Instance title
# Params:  None
# Returns: string
sub title {
  my ($self) = shift;

  return $self->{ title };

}

## Method:  updated
## Purpose: Returns true if the XML configuration file has been
##          updated since the last call to TransferTool::Config::updated.
##          If file has not been defined or does not exist, it will return
##          TRUE and populate the TransferTool::Config::errors with any
##          error messages
##
## Params:  None
## Returns: boolean
sub updated {
  my $self = shift;
  
  # Reset errors
  $self->_reset_errors();
  
  # Check for valid filename and timestamp as defined
  if ( is_blank($self->filename() ) ) {
    $self->_add_error( ERROR_UPDATED_MISSING_FILENAME() );
    return TRUE;
  } 
  elsif ( !-e $self->filename() ) {
    $self->_add_error( sprintf (ERROR_UPDATED_INVALID_FILE(), $self->filename()) );
    return TRUE;
  }

  # Get current timestamp and compare to timestamp when
  # file was parsed.
  my $time = ( stat( $self->filename() ) )[9];
  if ( $time > $self->{ timestamp } ) {
    return TRUE();
  }

  return FALSE();
}

# Method:  _add_error
# Purpose: Adds error message to Configuration::errors
# Params:  string
# Returns: Nothing
sub _add_error {
  my ( $self, $error ) = @_;

  if ( !defined $self->{ errors } ) {
    $self->{ errors } = [];
  }
  
  if (ref($error) eq 'ARRAY') {
    push @{ $self->{ errors } }, @{ $error };  
  } else {
    push @{ $self->{ errors } }, $error;  
  }

}

# Method:  _add_interface
# Purpose: Add interface to internal hash of
#          interfaces.
# Params:  0: Interface Name
#          1: Interface options (TransferTool::Config::Interface)
# Returns: Nothing
sub _add_interface {
  my ( $self, $name, $options ) = @_;
  
  # Die on invalid $name or $options
  if ( is_blank($name) ) {
    die ERROR_CANNOT_ADD_INTERFACE_NO_NAME();
  } elsif ( blessed($options) ne 'TransferTool::Config::Interface' ) {
    die sprintf (ERROR_CANNOT_ADD_INTERFACE_INVALID_OBJECT(), $name);
  }

  # Initialize interfaces
  if ( !defined $self->{ interfaces } ) {
    $self->{ interfaces } = {};
  }

  # Store interface
  $self->{ interfaces }->{ $name } = $options;

}

# Method:  _parse_instance_info
# Purpose: Parse instance information
# Params:  0: <instance> hashref
# Returns: boolean
sub _parse_instance_info {
  my ($self, $instance) = @_;
  
  if ( is_blank( $instance->{ 'title' } ) ) {
    $self->_add_error(
      sprintf( ERROR_MISSING_REQUIRED_FIELD(), '//instance/@title' ) );
    return FAILURE();
  }
  $self->{ title } = $instance->{ 'title' };

  if ( is_blank( $instance->{ 'description' } ) ) {
    $self->_add_error(
      sprintf( ERROR_MISSING_REQUIRED_FIELD(), '//instance/@description' ) );
    return FAILURE();
  }
  $self->{ description } = $instance->{ 'description' };

  return SUCCESS();
}

# Method:  _parse_interfaces
# Purpose: Parse instance information
# Params:  0: <instance> hashref
# Returns: boolean
sub _parse_interfaces {
  my ($self, $instance) = @_;

  # Get instance
  my $outbound = $instance->{ 'outbound' };
  if ( !defined $outbound || ref($outbound) ne 'HASH' ) {
    $self->_add_error(
      sprintf( ERROR_MISSING_REQUIRED_FIELD(), '//instance/outbound' ) );
    return FAILURE();
  }

  # Get paths
  my $paths = $outbound->{ 'paths' };
  if ( !defined $paths || ref($paths) ne 'HASH' ) {
    $self->_add_error(
      sprintf( ERROR_MISSING_REQUIRED_FIELD(), '//instance/outbound/paths' )
    );
    return FAILURE();
  }

  foreach my $key ( keys %{ $paths } ) {
    my $interface = TransferTool::Config::Interface->new( { name => $key } );
    if ( $interface->parse( $paths->{ $key } ) == FAILURE() ) {
      $self->_add_error( $interface->errors() );
      return FAILURE();
    }
    $self->_add_interface( $key, $interface );

  }

  return SUCCESS();
}

## Method:  _reset
## Purpose: Resets the errors array and any properties
##          that would be populated as part of a
##          call to TransferTool::Config::Parse()
## Params:  none
## Returns: none
sub _reset {
  my $self = shift;

  # Reset errors array
  $self->_reset_errors();

  foreach my $property ( @{ RESET_PROPERTIES() } ) {
    delete $self->{ $property };
  }

}

## Method:  _reset_errors
## Purpose: Resets the errors array 
##
## Params:  none
## Returns: none
sub _reset_errors {
  my $self = shift;

  # Reset errors array
  $self->{ errors } = [];

}

1;

