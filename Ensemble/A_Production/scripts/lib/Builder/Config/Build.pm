use strict;
# Package: Builder::Config::Build
#
# Purpose: Configuration for individual interfaces.
#
# Methods: new
package Builder::Config::Build;

use File::Basename;

use constant {
  
  SUCCESS => 1,
  FAILURE => 0,
  
  TRUE    => 1,
  FALSE   => 0,
};

# Error messages
use constant {
  ERROR_CANNOT_OPEN_DIRECTORY =>  'Cannot open directory (%s): %s',
  ERROR_MISSING_NAME => 'Unable to parse build. Missing name setting.',
  ERROR_DIRECTORY_NOT_DEFINED  =>  'Unable to retrieve last build. Build directory is not defined.',
};

# Default arguments
use constant DEFAULT_ARGUMENTS => { 'name' => undef, };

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

# Method:  directory (read-only)
# Purpose: Build Directory.  Directory is populated
#          when Builder::Config::Build::parse()
#          is called.
# Params:  None
# Returns: string
sub directory {
  my ($self) = shift;

  return $self->{ directory };
}

sub get_last_build {
    my ( $self, $version ) = @_;
    
    # Verify directory is defined
    if (is_blank($self->directory())) {
        $self->_add_error( ERROR_DIRECTORY_NOT_DEFINED() );
        return;
    }

    unless (opendir( DIR, $self->directory() )) {
        $self->_add_error( sprintf(ERROR_CANNOT_OPEN_DIRECTORY(), $self->directory(), $! ));
        return;
    }

    my $major_minor_version = get_major_minor_version( $version ); 

    my %builds;

    while (defined (my $file = readdir(DIR))) {

        next if $file =~ /^\.\.?$/;

        my $name = $self->name();

        if ( $file =~ /^Patch_([A-Z])+$/ ){

          my $patch_dir = sprintf ('%s\%s', $self->directory(), $file);

          next unless -d $patch_dir;

          unless (opendir( PATCHDIR, $patch_dir )) {

            $self->_add_error( sprintf(ERROR_CANNOT_OPEN_DIRECTORY(), $patch_dir, $! ));
            return;
          }

          while (defined (my $patch_file = readdir(PATCHDIR))) {

            # Skip if not a match on major / minor version
            next if $patch_file !~ /^${name}${major_minor_version}/;

            next unless substr($patch_file,0,length($name)) eq $name;
        
            my $patch_directory = sprintf ('%s\%s', $self->directory(), $patch_file);
            next unless -d $patch_directory;
            my $patch_build = sprintf ('%s\%s.xml', $patch_directory, $patch_file);
            next unless -e $patch_build;

            $builds{ (stat($patch_build))[9] } = $patch_directory;

          }
        }

        # Skip if not a match on major / minor version
        next if $file !~ /^${name}${major_minor_version}/;

        next unless substr($file,0,length($name)) eq $name;
        
        my $directory = sprintf ('%s\%s', $self->directory(), $file);
        next unless -d $directory;
        my $build = sprintf ('%s\%s.xml', $directory, $file);
        next unless -e $build;

        $builds{ (stat($build))[9] } = $directory;
    }

    my @keys = sort {$a <=> $b} keys %builds;
    
    my $latest_build = pop @keys;
    return {
      timestamp => $latest_build,
      path => $builds{ $latest_build },
      name => basename($builds{ $latest_build }),
    }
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

sub get_major_minor_version {

  my $version = shift;

  my %map = ( 
    'Fairmont' => '020300',
    'Edelweiss' => '020200',
    'Durango' => '020100',
    'Copper' => '020000',
    'Breckenridge' => '010000',
    'Aspen' => '000000',
  );

  my $major_minor_version = $map{ $version };

  return $major_minor_version;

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

# Method:  name
# Purpose: Interface name
# Params:  string: optional
# Returns: string
sub name {
  my ( $self, $name ) = @_;

  $self->{ name } = $name if defined($name);

  return $self->{ name };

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
  my ( $self, $build) = @_;

  # Reset errors and options
  $self->_reset_errors();
  
  # Interface must have a name defined
  if ( is_blank( $self->name() ) ) {
    $self->_add_error( ERROR_MISSING_NAME() );
    return FAILURE();
  }
  
  # Root XPath (used for more description error messaging)
  my $xpath_root = sprintf( '/Config/Builds/Build[@Name="%s"]', $self->name() );
  
  # Get directory
  my $directory = $build->{ 'Directory' };
  if ( is_blank($directory) ) {
    my $xpath = sprintf( '%s/@Directory', $xpath_root );
    $self->_add_error( sprintf( ERROR_MISSING_DIRECTORY(), $xpath ) );
    return FAILURE();
  }
  $self->{ directory } = $directory;

  
   return SUCCESS();
  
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


# Method:  _reset_errors
# Purpose: Resets the array Configuration::errors
# Params:  none
# Returns: none
sub _reset_errors {
  my $self = shift;

  $self->{ errors } = [];
}


1;
