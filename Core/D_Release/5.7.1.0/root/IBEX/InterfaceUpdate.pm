## package InterfaceUpdates - applys service packs to interface engine
##
## public methods
##
## verify_update_file() - verifies the patch file is for a interface
##             update() - public method used to apply interface patch
##                new() - constructor creates instance of InterfaceUpdate class
##
## private methods
##
## _decrypt_and_verify_update_code() - decrypts the update XML content, verifies
##                                     with checksum and creates the decrypted patch file
##  _set_engine_install_properties() - sets properties via the interface registry entry
##   _is_this_the_interface_server() - checks the environment and registry
##          _validate_version_info() - verify file version with version value from database
##           _validate_update_file() - verify file naming and set property values from file name
##           _run_external_command() - executes a external program 
##             _restart_production() - restarts the interface production from an external call  
##                 _update_version() - updates both the metric version and db table interface_updates version information   
##                  _extract_files() - extracts files from .bin file and stores files in same
##                                     directory for .bin file
##                   _apply_update() - uses external calls to a third party executable  
##                                     import the XML file containing program code updates
##                           _init() - initializes object properties and sets error properties
##
## AUTOLOAD - Used for setting and getting object property values
##
## Test Programs
##   ibex_interfaceupdates.t 
##
package IBEX::InterfaceUpdate;

use strict;
use Cwd;
use IBEX::DB;
use File::Path;
use IBEX::Time;
use Digest::MD5;
use XML::Simple;
use Crypt::TripleDES;
use Archive::Zip qw( :ERROR_CODES :CONSTANTS );
use Win32::TieRegistry( Delimiter=>"/", ArrayValues=>0 );

## Boolean values and TripleDES encryption key
##
use constant {
  'NO'          => 0,
  'YES'         => 1,
  'KEY'         => '15f73da35d30e15e82d957595593236b98bb9da9406e275a',
  'CACHE'       => 'cache.exe',
  'FAILURE'     => 0,
  'SUCCESS'     => 1,
  'DELIMITER'   => ( exists $ENV{ 'REQUEST_METHOD' } ? '<BR>' : "\n" )
};

## namespace values for production
##
use constant NAMESPACE => {
  'picis'      => 'PICIS',
  'hsregistry' => 'HSREGISTRY'
};

our $AUTOLOAD;

## new() - constructor creates instance of InterfaceUpdate class
##
## parameters - 2
##  1. classname - InterfaceUpdate
##  2. hash - 1 key/value pair ( optional )
##    a. user - user id value - default 1
##
## returns object
##
sub new {
  my ( $class, %args ) = @_;
  my $self = bless( {}, $class );

  return $self->_init();
}

## _init() - initializes object properties and sets error properties
##
## parameters - 2
##  1. object - InterfaceUpdate object
##  2. hash - 1 key/value pair
##    a. user - user numeric id
##
## returns - InterfaceUpdate object 
##
sub _init {
  my ( $self, %args ) = @_;

  ## Check to see if update is being called from Interface Server
  ##
  unless ( $self->_is_this_the_interface_server() ) {
    ## Stop here if not the interface server
    ##
    return $self;
  }
  $self->_update_status_message( 'message' => 'Interface server validated' );

  ## Set user property defaults to 1
  ##
  if ( exists $args{ 'user' } && $args{ 'user' } =~ /\d+/ ) {
    $self->set( 'user' => $args{ 'user' } );
  } else {
      $self->set( 'user' => 1 );
    }

  ## Intialize 'is_error' property to boolean 0 or constant NO
  ##
  $self->set( 'is_error' => NO );

  ## Add Archive::Zip object as property name "zip_object"
  ##
  $self->set( 'zip_object' => Archive::Zip->new() );

  ## Verify Archive::Zip instance was set
  ##
  unless ( $self->get_zip_object->isa( 'Archive::Zip' ) ) {
    $self->set( 'is_error' => YES );
    $self->_update_error_message( 'message' => 'Failed to create zip handle' );
  }

  ## Create IBEX::DB object set as property
  ##
  $self->set( 'dbh' => IBEX::DB->allocate() );

  ## Verify IBEX::DB instance was set
  ##
  unless ( $self->get_dbh()->isa( 'IBEX::DB' ) ) {
    $self->set( 'is_error' => YES );
    $self->_update_error_message( 'message' => 'Failed to create database handle' );
  }

  ## Query ibex root using site 1 and set as property
  ##
  $self->set( 'ibex_root' =>  $self->get_dbh()->select_row( "SELECT root FROM org WHERE site = '1'" )->{ 'root' } );

  ## Verify ibex_root property is a directory 
  ##
  unless ( -d $self->ibex_root() ) {
    $self->set( 'is_error' => YES );
    $self->_update_error_message( 'message' => 'IBEX $ROOT cannot be set' );
  }

  ## Set engine install properties 'bin_directory', 'mgr_directory' and 'namespace'
  ##
  $self->_set_engine_install_properties();

  ## Verify the mgr_directory and bin_directory was found and set
  ##
  unless ( -d $self->get_mgr_directory() && -d $self->get_bin_directory() ) {
    $self->set( 'is_error' => YES );
    $self->_update_error_message( 'message' => 'Failed to find interface engine install directories' );
  }

  ## verify that the production namespace was found and set
  ##
  unless ( defined $self->namespace() ) {
    $self->set( 'is_error' => YES );
    $self->_update_error_message( 'message' => 'Failed to find production namespace' );
  }

  return $self;
}

## update() - public method used to apply interface patch
##
## parameters - 2
##  1. object - InterfaceUpdate instance
##  2. hash   - 1 key/value pair
##    a. file - full path to update file
##
## return - boolean
##  1. success - 1
##  2. failure - 0
##
sub update {
  my ( $self, %args ) = @_;

  ## Check file format and add properties
  ##
  unless ( $self->_validate_update_file( %args ) ) {
    return FAILURE;
  }
  $self->_update_status_message( 'message' => 'Patch file format verified' );

  ## Validate patch file version against db table current version 
  ##
  unless ( $self->_validate_version_info() ) {
    return FAILURE;
  }
  $self->_update_status_message( 'message' => 'Patch file version: ' . $self->new_version() . ' verified' );

  ## Extract files from bin file add to properties
  ##
  unless( $self->_extract_files() ) {
    return FAILURE;
  }

  ## Decrypt and verify update code
  ##
  unless( $self->_decrypt_and_verify_update_code() ) {
    return FAILURE;
  }
  $self->_update_status_message( 'message' => 'Patch file contents verified' );
  
  ## Apply update and restart production
  ##
  unless( $self->_apply_update ) {
    return FAILURE;
  }
  $self->_update_status_message( 'message' => 'Patch applied successfully to production namespace ' . $self->namespace() );

  ## Restart production
  ##
  unless( $self->_restart_production ) {
    return FAILURE;
  }

  ## Update version information
  ##
  unless( $self->_update_version ) {
    $self->_update_error_message( 'message' => 'Error ~ Patch version information not updated, please contact support' );
    return FAILURE;
  }
  $self->_update_status_message( 'message' => 'Version updated to: ' . $self->new_version() );

  return SUCCESS;
}

## verify_update_file() - verifies the patch file is for a interface
##                        update checks to see if it is a zip file
##
## parameters - 1
##  1. hash   - 1 key/value pair
##    a. file - full path to update file
##
## return - boolean
##  1. success - 1
##  2. failure - 0
##
sub verify_update_file {
  my ( %args ) = @_;
  return ( Archive::Zip->new()->read( $args{ 'file' } ) == AZ_OK ? SUCCESS : FAILURE );
}

## _update_version() - This will update both the metric version and db table interface_updates version information   
##
## parameters - 1
##  1. object - InterfaceUpdate object
##
## return - boolean
##  failure - 0
##  success - 1
##
sub _update_version {
  my ( $self ) = @_;

  my $cache_exe = $self->get_bin_directory() . "\\" . CACHE;

  ## Update metric version
  ## 
  my $update_metric_version = $cache_exe . ' -s' . $self->mgr_directory() . ' -U' . $self->namespace() . ' ##class(PICIS.Utils.Installer).UpdateVersion(\"' . $self->new_version() .'\")';
  unless( $self->_run_external_command( 'command' => $update_metric_version ) ) {
    $self->set( 'error_message' => 'Interface engine metrics version not updated' );
    return FAILURE;
  }

  my $sql;

  ## If production_id exists and is valid then update otherwise insert new row
  ##
  if ( $self->production_id() =~ /\S/ ) {
    $sql = "UPDATE interface_updates set production_id=?, version=?, date=?, previous_version=?, update_file=?, userid=?
            WHERE production_id=?";
    $self->get_dbh()->execute( $sql, $self->get_interface(), $self->new_version(), $self->file_timestamp(), $self->current_version(), $self->filename(), $self->user(), $self->interface() ); 
  } else {
      $sql = "INSERT INTO interface_updates (production_id, version, date, update_file, userid) VALUES (?,?,?,?,?)";
      $self->get_dbh()->execute( $sql, $self->get_interface(), $self->new_version(), $self->file_timestamp(), $self->filename(), $self->user() ); 
    }

  if ( $self->dbh()->error() ) {
    $self->set( 'error_message' => 'Database table interface_updates error '. $self->dbh()->error() );
    return FAILURE;
  }

  return SUCCESS;
}

## _restart_production() - This will restart the interface production from an external call  
##
## parameters - 1
##  1. object - InterfaceUpdate object
##
## return - boolean
##  failure - 0
##  success - 1
##
sub _restart_production {
  my ( $self ) = @_;

  my $cache_exe = $self->get_bin_directory() . "\\" . CACHE;

  ## Restart production command
  ##
  my $restart_command = $cache_exe . ' -s' . $self->mgr_directory() . ' -U' . $self->namespace() . ' ##class(PICIS.Utils.Installer).RestartProduction()';
  unless( $self->_run_external_command( 'command' => $restart_command ) ) {
    return FAILURE;
  }

  return SUCCESS;
}

## _apply_update() - This will use external calls to a third party executable  
##                   that will import the XML file containing program code updates
##
## parameters - 1
##  1. object - InterfaceUpdate object
##
## return - boolean
##  failure - 0
##  success - 1
##
sub _apply_update {
  my ( $self ) = @_;

  my $cache_exe  = $self->get_bin_directory() . "\\" . CACHE;
  my $patch_file = $self->get_patch_file();

  ## Execute import command
  ##
  my $import_command = $cache_exe . ' -s' . $self->mgr_directory() . ' -U' . $self->namespace() . ' ##class(%SYSTEM.OBJ).Load(\"' . $patch_file . '\",\"c\")';
  unless( $self->_run_external_command( 'command' => $import_command ) ) {
    return FAILURE;
  }

  return SUCCESS;
}

## _run_external_command() - This will execute a external program 
##
## parameters - 2
##  1. object - InterfaceUpdate object
##  2. hash
##     a. command - command string to be executed
##
## return - boolean
##  failure - 0
##  success - 1 
##
sub _run_external_command {
  my ( $self, %args ) = @_;
  my $results;

  if ( open( my $fe, "$args{ 'command' } |" ) ) {
    while( <$fe> ) {
      chomp;
      if ( $_ =~ /\S/ ) {
        $results .= $_ . DELIMITER;
      }
    }
    close $fe;

    if ( $results =~ /successful/i ) {
      $self->_update_status_message( 'message' => $results );
      return SUCCESS;
    } else {
      $self->set( 'error_message' => "$args{ 'command' } **FAILED** $results" );
      return FAILURE;
      }
  } else {
      $self->set( 'error_message' => "Cannot execute $args{ 'command' } $!" );
      return FAILURE;
    }
}

## _decrypt_and_verify_update_code() - This will decrypt the update XML content and verify
##                                     with checksum and create the decrypted patch file
##
## parameters - 1
##  1. object - InterfaceUpdate object
##
## return - boolean
##  failure - 0
##  success - 1
##
sub _decrypt_and_verify_update_code {
  my ( $self ) = @_;

  my $data;
  my $des = new Crypt::TripleDES;

  if ( open( my $fi, $self->encrypted_update_file() ) ) {
    while( <$fi> ) {
      $data .= $_;
    }
    close $fi;
  }  else {
       $self->set( 'error_message' => 'Failed to open encrypted patch file' . $self->encrypted_update_file() . $! );
       return FAILURE;
     }

  ## Decrypt content and compute the checksum of the decrypted XML file contents
  ##
  my $decrypted_content = $des->decrypt3( $data, KEY );
  my $compute_checksum  = Digest::MD5->new()->add( substr( $decrypted_content, 0, $self->content_length() ) )->hexdigest;

  ## Compare checksum values
  ##
  unless ( $self->update_checksum() eq $compute_checksum ) {
    $self->set( 'error_message' => 'Failed checksum verification for ' . $self->update_file_name() );
    return FAILURE;
  }

  ## Set patch_directory and patch_file properties, patch files will be in the following format
  ## interface_version_currentTimeStamp.xml i.e. HIE_5.0.2_20111202101111.xml
  ##
  $self->set( 'file_timestamp' => IBEX::Time::timestamp() );
  my $patch_file_name = $self->get_interface() . '_' . $self->get_version() . '_' . $self->file_timestamp() . '.xml';
  $self->set( 'patch_directory'  => $self->get_ibex_root() . "link\\interface_update");
  $self->set( 'patch_file' => $self->get_patch_directory() . "\\" . $patch_file_name  );

  ## create patch_directory it doesn't exist
  ##
  unless( -d $self->get_patch_directory() ) {
    eval {
      mkpath( $self->get_patch_directory() );
    };
    if ( $@ ) {
      $self->set( 'error_message' => 'Failed to create patch directory' . $self->get_patch_directory() . $@ );
      return FAILURE;
    }
  }

  ## Create raw update file to be imported
  ##
  if ( open( my $fo, '>' . $self->get_patch_file() ) ) {
    print $fo substr( $decrypted_content, 0, $self->content_length() );
  } else {
      $self->set( 'error_message' => 'Failed to create updated code file for import' . $self->update_file_name() . $! );
      return FAILURE;
    }

  return SUCCESS;
}

## _extract_files() - extracts files from .bin file and stores files in same
##                    directory for .bin file
##
## parameters - 1
##  1. object - InterfaceUpdate object
##
## return - boolean
##  1. success - 1
##  2. failure - 0
##
sub _extract_files {
  my ( $self ) = @_;

  if ( $self->get_zip_object()->read( $self->get_update_file() ) == AZ_OK ) {

    for my $extract_file ( $self->get_zip_object()->memberNames() ) {
      my $filepath = $self->get_directory() . "\\" . $extract_file;

      unless ( -e "$filepath" ) {
        $self->get_zip_object()->extractMember( "$extract_file", "$filepath" );
      }

      if ( $extract_file =~ /\.checksum$/i ) {
        my ( $checksum, $content_length, undef ) = split/\./, $extract_file, 3;
        $self->set( 'found_checksum' => YES );
        $self->set( 'content_length'  => $content_length );
        $self->set( 'update_checksum' => $checksum );
      }
      if ( $extract_file =~ /\.xml$/i ) {
        $self->set( 'found_update_file' => YES );
        $self->set( 'update_file_name' => $extract_file );
        $self->set( 'encrypted_update_file' => $filepath );
      }
    }
  } else {
    $self->set( 'error_message' => 'Failed to read ' . $self->get_update_file() );
    return FAILURE;
    }

  ## Make sure both files are in .bin patch otherwise error
  ##
  unless( $self->found_checksum() && $self->found_update_file() ) {
    $self->set( 'error_message' => 'Update patch is missing files' );
    return FAILURE;
  }

  return SUCCESS;
}

## _validate_update_file() - verify file naming and set property values from file name
##
## parameters - 2
##  1. object - InterfaceUpdate object
##  2. hash
##    a. file - full file path to patch update file
##
## return - boolean
##  1. success - 1
##  2. failure - 0
##
sub _validate_update_file {
  my ( $self, %args ) = @_;

  unless( exists $args{ 'file' } && $args{ 'file' } =~ /\S/ && -e $args{ 'file' } ) {
    $self->set( 'error_message' => "File parameter invalid $args{ 'file' }" );
    return FAILURE;
  }

  my ( $directory, $filename ) = $args{ 'file' } =~ m/(.*\\)(.*)$/;

  ## Verify directory path
  ##
  unless( -d "$directory" ) {
    $self->set( 'error_message' => "Invalid directory path $directory $!" );
    return FAILURE;
  }

  unless ( scalar( split/\_/, $filename ) == 5 
        || scalar( split/\_/, $filename ) == 7 ) {
          $self->set( 'error_message' => "File is not correctly named $args{ 'file' }" );
          return FAILURE;
  }

  my ( $interface, $version ) = ( split/\_/, $filename )[1,-1];
  $version =~ s/\.bin$//i;
 
  ## Make sure version value has 3 numeric values separated by decimals
  ## 
  unless ( scalar( split/\./, $version ) == 3 ) { 
    $self->set( 'error_message' => "Version: ( $version ) value not formatted correctly in patch file name" );
    return FAILURE;
  }

  ## Set property key/values 
  ##
  $self->set(
              'update_file'     => $args{ 'file' },
              'new_version'     => $version,
              'interface'       => $interface,
              'directory'       => $directory,
              'filename'        => $filename
            );

  return SUCCESS;
}

## _validate_version_info() - verify file version with version value from ibex database table inteface_updates
##
## parameters - 1
##  1. object - InterfaceUpdate object
##
## return - boolean
##  1. success - 1
##  2. failure - 0
##
sub _validate_version_info {
  my ( $self ) = @_;

  ## Select production_id and version for production or interface, i.e. ADT, MFU, HIE, ...
  ##
  my $results = $self->get_dbh()->select_row("SELECT production_id, version FROM interface_updates WHERE production_id = '" . $self->interface() . "'" );

  my $current_version = $results->{ 'version' };
  my $new_version     = $self->new_version();

  ## Modify TPED versions to 1 decimal place, go from x.y.z to xy.z or 5.2.0 becomes 52.0
  ##
  $current_version =~ s/^?\.//;
  $new_version     =~ s/^?\.//;

  my $new_patch_mversion = ( split/\./, $new_version )[0];

  ## Check to see if current patch version is greater than current production version
  ##
  unless( $new_version > $current_version ) {
    $self->set( 'error_message' => 'Patch version: ' . $self->new_version() . ' is not a greater version than the current version: ' . $results->{ 'version' } );
    return FAILURE;
  }

  ## Set property key/values from DB query
  ##
  $self->set(
              'current_version' => $results->{ 'version' },
              'production_id'   => $results->{ 'production_id' },
            );

  return SUCCESS;
}

## _is_this_the_interface_server() - checks the environment and registry
##
## parameters - 1
##  1. environment variable "IBEX_INTERFACE"
## 
## return - boolean
##  failure - 0
##  success - 1
##
sub _is_this_the_interface_server {
  my ( $self ) = @_;

  ## If IBEX_INTERFACE exists then it is not the interface server
  ##
  if ( exists $ENV{ 'IBEX_INTERFACE' } && $ENV{ 'IBEX_INTERFACE' } =~ /\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}/ ) {
    $self->set( 'is_error' => YES, 'error_message' => 'This is not the interface server, please login to http://' . $ENV{ 'IBEX_INTERFACE' } . ' directly to run update' );
  } else {
      my $regkey = $Registry->{"LMachine/System/CurrentControlSet/Services"};
      for my $key ( keys % { $regkey } ) {
        if ( $key =~ /^cache/i ) {
          return SUCCESS;
        }
      }
      $self->set( 'is_error' => YES, 'error_message' => 'This is the interface server but the interface engine is not installed' );
  }

  return FAILURE;
}

## _set_engine_install_properties() - this will set properties ( mgr_directory, bin_directory and namespace ) from the interface registry entry
##
## parameters - 1
##  1. object - InterfaceUpdate object
##
## no return
##
sub _set_engine_install_properties {
  my ( $self ) = @_;

  my $regkey = $Registry->{"LMachine/System/CurrentControlSet/Services"};

  for my $key ( keys % { $regkey } ) {
    if ( $key =~ /^cache/i && $key =~ /hsfoundation/i ) {
      my ( $bin_directory ) = $regkey->{ $key }->{ 'ImagePath' } =~ /(^.*bin)/i;
      my ( $hsf_directory ) = $regkey->{ $key }->{ 'ImagePath' } =~ /(^.*hsfoundation)/i;
      my $mgr_directory     = $hsf_directory . "\\mgr";

      $self->set( 'bin_directory' => $bin_directory );
      $self->set( 'mgr_directory' => $mgr_directory  );

      ## Set production namespace
      ## 
      if ( -d $mgr_directory . "\\" . 'picis' ) {
        $self->set( 'namespace' => NAMESPACE->{ 'picis' } );
      } elsif ( -d $mgr_directory . "\\" . 'hsregistry' ) {
          $self->set( 'namespace' => NAMESPACE->{ 'hsregistry' } );
      } else {
          $self->set( 'namespace' => undef );
          $self->set( 'error_message' => 'Failed locate production namespace directory for ( picis or hsregistry ) under - ' . $mgr_directory );
      }
      last;
    }
  }
}

## AUTOLOAD - Used for setting and getting object property values.  Properties
##            can be added via the set() function call or with the %args parameter
##
## parameters - 2
##  1. object - InterfaceUpdate
##  2. hash   - key/value pairs for setting properties
##
## returns 
##   1. get_* -> returns object property value 
##
sub AUTOLOAD {
  my ( $self, %args ) = @_;

  if ( $AUTOLOAD =~ /${\__PACKAGE__}\:+set/i ) {
    for my $property ( keys %args ) {
      $self->{ $property } = $args{ $property };
    }
  } elsif ( my ( $property ) = $AUTOLOAD =~ /${\__PACKAGE__}\:+_update_(.*)/i ) {
      $self->{ $property } .= DELIMITER . $args{ 'message' };
  } elsif ( my ( $property ) = $AUTOLOAD =~ /${\__PACKAGE__}\:+get_(.*)/i ) {
     return ( $self->{ $property } =~ /\S/ ? $self->{ $property } : undef );
  } elsif ( $AUTOLOAD =~ /DESTROY/i ) {
     return undef;
  } else {
     my ( $property ) = $AUTOLOAD =~ /${\__PACKAGE__}\:+(.*)/i;
     if ( exists $self->{ $property } ) {
       return $self->{ $property };
     } else {
       $self->{ 'is_error' }      = YES;
       $self->{ 'error_message' } = $AUTOLOAD . ' is not defined';
       return;
     }
  }
}

1;
