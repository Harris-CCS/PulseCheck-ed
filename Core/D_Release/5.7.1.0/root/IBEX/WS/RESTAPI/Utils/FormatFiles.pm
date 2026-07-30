use strict;

## Package: IBEX::WS::RESTAPI::Utils::FormatFiles 
##
## Purpose: 
##
## Methods: new
##          _add_error
##          _call_gswin32c
##          _delete_file

package IBEX::WS::RESTAPI::Utils::FormatFiles;

use Apache2::Const
    qw(:methods OK HTTP_METHOD_NOT_ALLOWED HTTP_UNSUPPORTED_MEDIA_TYPE NOT_FOUND HTTP_BAD_REQUEST);
use Apache2::RequestRec ();
use Apache2::RequestIO  ();
use IO::Scalar;

use base 'IBEX::WS::RESTAPI::Resource';
use File::Spec;
use IBEX::Utils;
use IBEX::WS::RESTAPI::HTTPErrors qw(http_error);
use IBEX::WS::RESTAPI::Constants qw(:all);

# create constant for gswin32c conversion type
use constant GSWIN32C_DEVICE_FORMATS => {
  IMAGE_TIFF()      => 'tiffg4',
  APPLICATION_PDF() => 'pdfwrite'
};

# file extensions for gswin32c device types
use constant GSWIN32C_OUTPUTFILE_EXTENSIONS => {
  IMAGE_TIFF()      => 'tiff',
  APPLICATION_PDF() => 'pdf'
};

use constant {
  ERROR_FAILED_TO_DELETE_FILE => 'Unable to delete file: ( %s ) - %s',
  ERROR_DIRECTORY_CREATION_FAILED => 'Failed to create directory ( %s ) - %s',
  ERROR_POSTSCRIPT_FILE_CREATION_FAILED => 'Failed to create postscript file ( %s ) - %s',
  ERROR_GSWIN32C_EXECUTE_FAILED => 'Failed gswin32c.exe execution - ( %s )',
  ERROR_FORMAT_NOT_SUPPORTED => 'Format ( %s ) is not supported',

  # gswin32c.exe command line options
  GSWIN32C_CMD_FORMAT => '%s\utils\gs\bin\gswin32c -dNOPAUSE -dBATCH -q -sDEVICE=%s -sOutputFile=%s %s',

  # ibex temporary directory for files, \\host\ibex\temp
  IBEX_TEMP_DIRECTORY => '%s\temp',

  # file extension for postscript file
  POSTSCRIPT_FILE_EXTENSION => 'ps',

  # temporary file name, params - dir, filename, random val, extension
  TEMP_FILENAME => '%s\%s_%s.%s',
};

## Method: new
## Purpose: Constructor
## Parameters: new object
sub new {

    my ( $class ) = @_;

    my $self = bless {}, $class;
    return $self;
}

## Method:  _call_gswin32c
## Purpose: External program used to create TIFF, PDF content
##
## Params:  0: Postscript data 
##          1: Request format 
##          2: An ID for temp files (e.g. IBEX)
##          3: Ibex Root
## Returns: 
##          3: Output Type i.e. TIFF or PDF
##
sub _call_gswin32c {

  my ( $self, $postscript, $request_format, $identifier, $ibex_root ) = @_;

  # temp directory path 
  my $temp_directory = File::Spec->canonpath( sprintf( IBEX_TEMP_DIRECTORY(), $ibex_root ) );

  # check directory existance/creation
  unless( IBEX::Utils::create_directory( $temp_directory ) ) {
    $self->_add_error( sprintf( ERROR_DIRECTORY_CREATION_FAILED(), $temp_directory ) );
    return;
  }

  # Create temporary filename with directory, filename and extension 
  my $postscript_file = sprintf( TEMP_FILENAME(), $temp_directory, $identifier, IBEX::Utils::crand(), POSTSCRIPT_FILE_EXTENSION() );

  # write postscript file to temp directory
  my $fo;
  unless( open( $fo, '>', $postscript_file ) ) {
    $self->_add_error( sprintf( ERROR_POSTSCRIPT_FILE_CREATION_FAILED(), $postscript_file ) );
    return;
  }
  print $fo $postscript;
  close $fo;

  # type of conversion to create i.e. tiff, pdf
  my $device_format = GSWIN32C_DEVICE_FORMATS->{ $request_format };

  unless( $device_format ){
    $self->_add_error( sprintf( ERROR_FORMAT_NOT_SUPPORTED(), $request_format ) );
    return;
  }

  # create file to store converted postscript file 
  my $output_file = sprintf( TEMP_FILENAME(), $temp_directory, $identifier, IBEX::Utils::crand(), GSWIN32C_OUTPUTFILE_EXTENSIONS->{ $request_format } );

  # gswin32c executable path and options ibex root, device, output file and source postscript file 
  my $gswin32c_execute_cmd = sprintf( GSWIN32C_CMD_FORMAT(), $ibex_root, $device_format, $output_file, $postscript_file );

  # return code is zero(0) for success
  my $return_code = system( $gswin32c_execute_cmd );

  # make sure temp file is deleted
  unless( $self->_delete_file( $postscript_file ) ) {
    return;
  }

  unless ( $return_code == 0 ) {
    $self->_add_error(
      sprintf( ERROR_GSWIN32C_EXECUTE_FAILED(), $gswin32c_execute_cmd ) );
    return;
  }

  # open new device file "output_file" i.e. tiff, pdf
  my $fi;
  unless( open( $fi, '<', $output_file ) ) {
    $self->_add_error( sprintf( ERROR_CANNOT_OPEN_DEVICE_FILE(), $output_file, $! ) );
    $self->_delete_file( $output_file );
    return;
  }

  # slurp file content
  binmode $fi;
  my $binary_content = do { local $/; <$fi> };
  close $fi;

  # make sure temp output_file is deleted i.e tiff, pdf
  unless( $self->_delete_file( $output_file ) ) {
    return;
  }

  # send back binary stream
  return $binary_content;
}

## Method:  _delete_file
## Purpose: Deletes file from system
##
## Params:  0: IBEX::WS::RESTAPI::Resource::Patient::ChartView object
##          1: String, full file path i.e. c:\temp\file.txt
##
## Returns: boolean
##
sub _delete_file {
  my ( $self, $file ) = @_;

  unless( -e $file ) {
    return 1;
  }

  my $return_code = unlink( $file );
  unless( $return_code ) {
    $self->_add_error(
      sprintf( ERROR_FAILED_TO_DELETE_FILE(), $file, $! ) );
  }
  return $return_code;
}


# Method:  _add_error
# Purpose: Adds error message
# Params:  string
# Returns: Nothing
sub _add_error {
  my ( $self, $error ) = @_;

  if ( !defined $self->{ 'errors' } ) {
    $self->{ 'errors' } = [];
  }
  
  if (ref($error) eq 'ARRAY') {
    push @{ $self->{ 'errors' } }, @{ $error };  
  } else {
    push @{ $self->{ 'errors' } }, $error;  
  }

}

1;
