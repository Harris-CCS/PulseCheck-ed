use strict;

## Package: Builder::Config
##
## Purpose: Configuration for building ensemble builds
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
package Builder::Config;

use XML::Simple;
use Scalar::Util qw(blessed);

use Builder::Config::Build;

use constant {
  
  SUCCESS => 1,
  FAILURE => 0,
  
  TRUE    => 1,
  FALSE   => 0,
  
};

# Error messages
use constant {
  ERROR_NO_BUILDS =>
      'Unable to retrieve list of builds.  The configuration does not have any builds defined.',
  ERROR_MISSING_FILENAME =>
      'Unable to parse configuration file. No filename provided.',
  ERROR_INVALID_FILE =>
      'Unable to parse configuration file. Invalid file path (%s).',
  INVALID_XML_FILE =>
      'Unable to parse configuration file. File (%s) is not valid XML: %s',
  ERROR_MISSING_REQUIRED_FIELD =>
      'Unable to parse configuration file. Missing required field: %s.',
  ERROR_CANNOT_ADD_BUILD_INVALID_OBJECT =>
    "Unable to add interface %s. The object passed is not a valid Builder::Config::Build object.",
  INVALID_BUILD_NO_NAME =>
      'Unable to parse configuration file. Build (%s) does not have a name.',
  ERROR_BUILD_DOES_NOT_EXIST =>
      "Unable to retrieve build configuration. Build '%s' does not exist.",
};

# These properties will be reset before every call
# to Builder::Config::parse
use constant RESET_PROPERTIES =>
    [ 'filename' ];

sub new {
    my $class = shift;
    my $self = bless {}, $class;
    return $self;
}

## Method:  build
## Purpose: Retrieve build by name.  If
##          the build is defined, it will return it's
##          configuration.  It will die if the build is not
##          defined.
##
## Params:  0: build name
## Returns: 0: Builder::Config::Build
sub build {
  my ( $self, $name ) = @_;

  if ( ref( $self->{ builds } ) ne 'HASH'
    || !exists $self->{ builds }->{ $name } )
  {
    die sprintf( sprintf( ERROR_BUILD_DOES_NOT_EXIST(), $name ) );
  }

  return $self->{ builds }->{ $name };
}


## Method:  builds
## Purpose: Retrieve array of builds. It will die
##          if no interfaces are defined.
##
## Params:  none
## Returns: array containing TransferTool::Config::Interface
sub builds {
  my $self = shift;

  ## No builds are defined
  if ( ref( $self->{ builds } ) ne 'HASH' ) {
    die ERROR_NO_BUILDS();
  }

  # Create array containing interfaces
  my @array;
  foreach my $key ( sort keys %{ $self->{ builds } } ) {
    push @array, $self->{ builds }->{ $key };
  }

  return @array;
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

# Method:  is_blank
# Purpose: Return true if a scalar is not defined or
#          contains only non-whitespace
#
# Params:  string
# Returns: boolean
sub is_blank {
  my $value = shift;

  return TRUE() unless defined $value;
  return TRUE() unless $value =~ /\S/;

  return FALSE();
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
  my $config = $raw->{ 'Config' };
  if ( !defined $config ) {
    $self->_add_error(
      sprintf( ERROR_MISSING_REQUIRED_FIELD(), '//Config' ) );
    return FAILURE();
  }
  
  # Get instance
  my $builds = $config->{ 'Builds' };
  if ( !defined $builds) {
    $self->_add_error(
      sprintf( ERROR_MISSING_REQUIRED_FIELD(), '//Config/Builds' ) );
    return FAILURE();
  }
  
  # Parse instance information (title, description)
  if ( $self->_parse_builds($builds) == FAILURE() ) {
    return FAILURE();
  }

  # Save filename and timestamp
  $self->{ 'raw' }       = $raw;
  
  # Save filename and timestamp
  $self->{ 'filename' }  = $filename;
  $self->{ 'timestamp' } = ( stat($filename) )[9];

  return SUCCESS();

}

# Method:  _add_build
# Purpose: Add interface to internal hash of
#          interfaces.
# Params:  0: Build Name
#          1: Build Object (Builder::Config::Build)
# Returns: Nothing
sub _add_build {
  my ( $self, $name, $build ) = @_;
  
  # Die on invalid $name or $options
  if ( is_blank($name) ) {
    die ERROR_CANNOT_ADD_INTERFACE_NO_NAME();
  } elsif ( blessed($build) ne 'Builder::Config::Build' ) {
    die sprintf (ERROR_CANNOT_ADD_BUILD_INVALID_OBJECT(), $name);
  }

  # Initialize interfaces
  if ( !defined $self->{ builds } ) {
    $self->{ builds } = {};
  }

  # Store build
  $self->{ builds }->{ $name } = $build;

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

# Method:  _parse_builds
# Purpose: Parse instance information
# Params:  0: <instance> hashref
# Returns: boolean
sub _parse_builds {
  my ($self, $builds) = @_;

  my $index = 0;
  foreach my $build_hashref ( @{ $builds->{ 'Build' } } ) {
    $index++;
    
    # Determine Name
    my $name = $build_hashref->{ 'Name' };
    if ( is_blank($name) ) {
        my $xpath = sprintf( '//Config/Builds/Build[%d]', $index);
        $self->_add_error(
            sprintf( INVALID_BUILD_NO_NAME (), $xpath ) );
        return FAILURE();
    }
    
    my $build = Builder::Config::Build->new( name => $name);
    if ( $build->parse( $build_hashref ) == FAILURE() ) {
      $self->_add_error( $build->errors() );
      return FAILURE();
    }
    $self->_add_build( $name, $build );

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

## Method:  _reset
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
