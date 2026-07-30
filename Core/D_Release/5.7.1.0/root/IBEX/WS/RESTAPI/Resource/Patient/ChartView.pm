## Package: IBEX::WS::RESTAPI::Resource::Patient::ChartView
##
## Purpose: Returns the patient's chart based on chartview sequence.
##
## Methods: handler
##          _call_emr_print
##          _create_chart
##          _get_settings
##          _output_chart
##
## Tests: IBEX_WS_RESTAPI_Resource_Patient_ChartView.t

package IBEX::WS::RESTAPI::Resource::Patient::ChartView;

use strict;

use Apache2::Const
    qw(:methods OK HTTP_METHOD_NOT_ALLOWED HTTP_UNSUPPORTED_MEDIA_TYPE NOT_FOUND HTTP_BAD_REQUEST);
use Apache2::RequestRec ();
use Apache2::RequestIO  ();
use IO::Scalar;

use base 'IBEX::WS::RESTAPI::Resource';
use File::Spec;
use IBEX::DB;
use IBEX::Org;
use IBEX::Utils;
use IBEX::EMR;
use IBEX::EMR::Print;
use IBEX::Print_settings;
use IBEX::WS::RESTAPI::HTTPErrors qw(http_error);
use IBEX::WS::RESTAPI::Constants qw(:all);

# Default argument
use constant DEFAULT_ARGUMENTS =>
    { %{ __PACKAGE__->SUPER::DEFAULT_ARGUMENTS() } };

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
  ERROR_UNSUPPORTED_FORMAT =>
      'Unable to create chartview. The format %s is unsupported.',
  ERROR_INVALID_CHARTVIEW =>
      'Unable to create chartview. Invalid chart view sequence (%s).',
  ERROR_MISSING_SETTING =>
      'Unable to create chartview. Chart setting %s is undefined.',

  ERROR_FAILED_TO_DELETE_FILE => 'Unable to delete file: ( %s ) - %s',
  ERROR_DIRECTORY_CREATION_FAILED => 'Failed to create directory ( %s ) - %s',
  ERROR_POSTSCRIPT_FILE_CREATION_FAILED => 'Failed to create postscript file ( %s ) - %s',
  ERROR_GSWIN32C_EXECUTE_FAILED => 'Failed gswin32c.exe execution - ( %s )',

  # IBEX::EMR::Print output type codes
  DESTINATION_PRINTER_OR_INTERFACE => 'B',
  DESTINATION_FAX                  => 'X',

  # gswin32c.exe command line options
  GSWIN32C_CMD_FORMAT => '%s\utils\gs\bin\gswin32c.exe -dNOPAUSE -dBATCH -sDEVICE=%s -sOutputFile=%s %s',

  # ibex temporary directory for files, \\host\ibex\temp
  IBEX_TEMP_DIRECTORY => '%s\temp',

  # IBEX::EMR::Print format codes
  POSTSCRIPT => 'P',
  PCL        => 'C',

  # file extension for postscript file
  POSTSCRIPT_FILE_EXTENSION => 'ps',

  # temporary file name, params - dir, filename, random val, extension
  TEMP_FILENAME => '%s\%s_%s.%s',

  # ascii chart formatting 
  FORM_FEED           => chr(12),
  PAGE_BREAK          => '%%PAGE',
  PAGE_END            => '%%END',
  END_OF_PAGE_PCL_TAG => '*p1x',
  LINES_PER_PAGE      => 60, 
  NEW_LINE            => "\n"
};

# PCL format codes to be removed for ascii format
use constant REMOVE_PCL_FORMATTING => {
  'HEADER_PCL'          => '&l1O(8U(s0p14h0s0b4099T',
  'TOP_OF_PAGE_PCL'     => '&a-1R&a+25V*p+0X*c2400A*c152B*c15G*c2P*p-0X&a-25V&a+1R',
  'ADDITIONAL_PCL_FMT1' => '&a-1R&a+25V*p+0X*c2400A*c202B*c15G*c2P*p-0X&a-25V&a+1R',
  'ESCAPE'              => chr(27),
};

# Support formats formats
# Keys represent acceptable 'Accept' header values
# and their values are the corresponding 'Content-type' header value
use constant SUPPORTED_FORMATS => {
  APPLICATION_PCL() => APPLICATION_PCL(),
  APPLICATION_PDF() => APPLICATION_PDF(),
  APPLICATION_POSTSCRIPT() => APPLICATION_POSTSCRIPT(),
  ASCII_TEXT() => ASCII_TEXT(),
  IMAGE_TIFF() => IMAGE_TIFF(),
};

# Available Interface chartview sequences
use constant INTERFACE_SEQUENCES => {
  1 => IBEX::EMR::INTERFACE_1_SEQ(),
  2 => IBEX::EMR::INTERFACE_2_SEQ(),
  3 => IBEX::EMR::INTERFACE_3_SEQ(),
  4 => IBEX::EMR::INTERFACE_4_SEQ(),
};

# Interface chartview print settings
use constant PRINT_SETTINGS => {
  IBEX::EMR::INTERFACE_1_SEQ() => IBEX::Print_settings::INF1(),
  IBEX::EMR::INTERFACE_2_SEQ() => IBEX::Print_settings::INF2(),
  IBEX::EMR::INTERFACE_3_SEQ() => IBEX::Print_settings::INF3(),
  IBEX::EMR::INTERFACE_4_SEQ() => IBEX::Print_settings::INF4(),
};

# Default values for IBEX::EMR::Print::send_chart settings's hash
use constant DEFAULT_SEND_CHART_SETTINGS => {
  'file_handle'  => undef,
  'format_type'  => undef,
  'postscript'   => undef,
  'interface'    => 1,
  'no_flowsheet' => 0,
  'title'        => 'EMERGENCY RECORD',
  'line_length'  => 72,
  'output_type'  => DESTINATION_PRINTER_OR_INTERFACE(),
  'sequence'     => undef,
  'settings'     => undef,

};

# Settings that are configurable via the requests query string.
# Keys represent query parameter names and their values are the corresponding
# IBEX::EMR::Print::send_chart settings's hash key
use constant USER_CONFIGURABLE_SETTINGS => {
  'flowsheet'   => 'no_flowsheet',
  'title'       => 'title',
  'line_length' => 'line_length',
};

# Map MIME types for creating postscript content
use constant MAP_FORMAT_TO_EMR_CODE => {
  APPLICATION_POSTSCRIPT() => POSTSCRIPT(),
  APPLICATION_PCL()        => PCL(),
  APPLICATION_PDF()        => POSTSCRIPT(),
  ASCII_TEXT()             => PCL(),
  IMAGE_TIFF()             => POSTSCRIPT()
};

## Method:  get_site_emr
## Purpose: Return site's IBEX::EMR::Print object.
##
## Params:  0: site ID
## Returns: IBEX::EMR::Print
sub get_site_emr {
  my ( $self, $site ) = @_;

  # Get site information
  my $org = IBEX::Org->new($site);

  # Load site's EMR if not defined or site options have changed
  if ( ( !defined $self->{ sites }->{ $site } )
    || ( $org->get_field('datechg') > $self->{ sites_timestamp }->{ $site } )
      )
  {
    
    # Create new IBEX::EMR::Print object
    $self->{ sites }->{ $site } = IBEX::EMR::Print->new(
      IBEX::DB->create(), $site,
      { num            => INTERFACE_USER_ID() },
      { 'patient_site' => $site }
    );
    unless ( defined $self->{ sites }->{ $site } ) {
      $self->_add_error( IBEX::EMR::Print::get_last_error() );
      return;
    }
    
    # Update timestamp
    $self->{ sites_timestamp }->{ $site } = $org->get_field('datechg');
  }
  
  # If defined verify database handler is still valid, if not reset
  if (defined $self->{ sites }->{ $site } && !$self->{ sites }->{ $site }->{ idb }->{ db }->ping()) {
    $self->{ sites }->{ $site }->{ idb } = IBEX::DB->create();  
  }

  return $self->{ sites }->{ $site };

}

## Method:  handler
## Purpose: Handle the inbound request and route according
##          by method type
##
## Params:  0: Apache2::RequestRec
##          1: ibex
##          2: chart view sequence number
## Returns: HTTP status code
sub handler {
  my ( $self, $r, $ibex, $chartview ) = @_;

  my $status_code;
  if ( $r->method() eq 'GET' ) {
    $status_code = $self->_output_chart( $r, $ibex, $chartview );
  }
  else {
    $status_code = http_error( $r, HTTP_METHOD_NOT_ALLOWED );
  }

  return $status_code;
}

## Method:  _call_emr_print
## Purpose: Calls IBEX::EMR::Print and creates
##          patient's chart
##
## Params:  0: Apache2::RequestRec
##          1: IBEX::Patient
##          2: IBEX::EMR::Print::send_chart settings
## Returns: chartview
sub _call_emr_print {
  my ( $self, $r, $patient, $settings ) = @_;

  my $print = $self->get_site_emr($patient->get_field('site'));
  unless ( defined $print ) {
    return;
  }

  # Load patient chart
  unless ( $print->load_pat( $patient->ibex() ) ) {
    $self->_add_error( $print->get_last_error() );
    return;
  }

  # Create scalar filehandle and call
  # IBEX::EMR::Print::send_chart
  my $data;
  $settings->{ 'file_handle' } = new IO::Scalar \$data;
  unless ( $print->send_chart($settings) ) {
    $self->_add_error( $print->get_last_error() );
    return;
  }

  return $data;

}

## Method:  _call_gswin32c
## Purpose: External program used to create TIFF, PDF content
##
## Params:  0: IBEX::WS::RESTAPI::Resource::Patient::ChartView object
##          1: Apache2::RequestRec
##          2: IBEX::Patient
##          3: hash ref - IBEX::EMR::Print chartview settings
## Returns: 
##          3: Output Type i.e. TIFF or PDF
##
sub _call_gswin32c {
  my ( $self, $r, $patient, $settings ) = @_;

  # get postscript chart
  my $postscript_chart = $self->_call_emr_print( $r, $patient, $settings );

  # if no postscript chart data return
  unless( defined $postscript_chart ) {
    return $postscript_chart;
  }

  # patients site value
  my $patient_site = $patient->get_field( 'site' );

  # Get org values for patient site
  my $org = IBEX::Org->new( $patient_site );

  # Get ibex root
  my $ibex_root = $org->get_field( 'root' );

  # temp directory path 
  my $temp_directory = File::Spec->canonpath( sprintf( IBEX_TEMP_DIRECTORY(), $ibex_root ) );

  # check directory existance/creation
  unless( IBEX::Utils::create_directory( $temp_directory ) ) {
    $self->_add_error( sprintf( ERROR_DIRECTORY_CREATION_FAILED(), $temp_directory ) );
    return;
  }

  # get patients ibex for file naming
  my $patient_ibex = $patient->ibex();

  # Create temporary filename with directory, filename and extension 
  my $postscript_file = sprintf( TEMP_FILENAME(), $temp_directory, $patient_ibex, IBEX::Utils::crand(), POSTSCRIPT_FILE_EXTENSION() );

  # write postscript file to temp directory
  my $fo;
  unless( open( $fo, '>', $postscript_file ) ) {
    $self->_add_error( sprintf( ERROR_POSTSCRIPT_FILE_CREATION_FAILED(), $postscript_file ) );
    return;
  }
  print $fo $postscript_chart;
  close $fo;

  # mime type i.e. image/tiff, application/pdf 
  my $request_format = $self->get_format($r);
  
  # type of conversion to create i.e. tiff, pdf
  my $device_format = GSWIN32C_DEVICE_FORMATS->{ $request_format };
 
  # create file to store converted postscript file 
  my $output_file = sprintf( TEMP_FILENAME(), $temp_directory, $patient_ibex, IBEX::Utils::crand(), GSWIN32C_OUTPUTFILE_EXTENSIONS->{ $request_format } );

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
    my $temp = $self->_delete_file( $output_file );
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

## Method:  _create_chart
## Purpose: Return patient's chart based on format and settings
##
## Params:  0: Apache2::RequestRec
##          1: IBEX::Patient
##          2: IBEX::EMR::Print::send_chart settings
## Returns: chartview
sub _create_chart {
  my ( $self, $r, $patient, $settings ) = @_;

  my $format_type = $self->get_format($r);
  if ( $format_type eq APPLICATION_POSTSCRIPT() || $format_type eq APPLICATION_PCL() ) {
    return $self->_call_emr_print( $r, $patient, $settings );
  } elsif ( $format_type eq IMAGE_TIFF()  ||  $format_type eq APPLICATION_PDF() ) {
      return $self->_call_gswin32c( $r, $patient, $settings );
  } elsif ( $format_type eq ASCII_TEXT() ) {
      my $chart = $self->_call_emr_print( $r, $patient, $settings );
      unless( defined $chart ) {
        return $chart;
      }
      return $self->_format_ascii_chart( $chart, $patient );
  }

  # Unsupported format
  $self->_add_error(
    sprintf( ERROR_UNSUPPORTED_FORMAT(), $self->get_format($r) ) );
  return;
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

## Method:  _format_ascii_chart
## Purpose: Removes PCL format codes retricts # of lines per page and adds page break and page end tags
##
## Params:  0: IBEX::WS::RESTAPI::Resource::Patient::ChartView object
##          1: String - Patient chart in PCL format
##          2: IBEX::Patient
##
## Returns: string
##
sub _format_ascii_chart {
  my ( $self, $pclchart, $patient ) = @_;

  # get org object 
  my $org = IBEX::Org->new( $patient->get_field( 'site' ) );

  # Y/N boolean flag from org table column prtset
  my $exclude_headers_footer = ( substr( $org->get_field( 'prtset' ), 30, 1 ) eq 'Y' ? 1 : 0 );

  # return string to caller
  my $ascii_chart = "";

  # use flag to initialize index
  my $index = $exclude_headers_footer;

  for my $line ( split/\n/, $pclchart ) {
    # remove PCL format codes for line
    for my $remove_code ( keys % { +REMOVE_PCL_FORMATTING() } ) {
      $line =~ s/\Q${\(REMOVE_PCL_FORMATTING->{ $remove_code })}\E//g;
    }

    next if ( substr( $line, 0, 4 ) eq END_OF_PAGE_PCL_TAG() );

    if ( $exclude_headers_footer  ) {
      $index++;
      if ( $index == LINES_PER_PAGE() ) { 
        $ascii_chart .= $line . NEW_LINE();
        $index = 0;
        $line = PAGE_BREAK();
      }
    } else {
        if ( $line =~ /${\(FORM_FEED)}/ ) {
          $line = PAGE_BREAK();
        }
    }
    $ascii_chart .= $line . NEW_LINE();
  }
  # add page end tag
  $ascii_chart .= PAGE_END();

  return $ascii_chart;
}

## Method:  _get_settings
## Purpose: Creates settings hash that will be sent to
##          IBEX::EMR::Print::send_chart to create patient's chart.
##
## Params:  0: Apache2::RequestRec
##          1: Chart View Sequence Number
## Returns: chartview
sub _get_settings {
  my ( $self, $r, $chartview ) = @_;

  # Load default settings
  my $settings = {%{ DEFAULT_SEND_CHART_SETTINGS() }};

  # Process query string and set any
  # user configurable settings
  my $args = $r->args();
  foreach my $user_setting ( keys USER_CONFIGURABLE_SETTINGS() ) {
    if ( $args->{ $user_setting } ) {
      $settings->{ USER_CONFIGURABLE_SETTINGS()->{ $user_setting } } =
          $args->{ $user_setting };
    }
  }

  # Calculate settings based on request
  $settings->{ 'format_type' } =
      MAP_FORMAT_TO_EMR_CODE()->{ $self->get_format($r) };
  $settings->{ 'postscript' } =
      $settings->{ 'format_type' } eq POSTSCRIPT() ? 1 : 0;
  if ( $settings->{ 'format_type' } eq POSTSCRIPT() ) { $settings->{ 'line_length' } = undef; }
  $settings->{ 'sequence' } = INTERFACE_SEQUENCES()->{ $chartview };
  $settings->{ 'settings' } = IBEX::EMR::Print::PRINT_VIEW_SETTINGS()
      ->{ PRINT_SETTINGS()->{ $settings->{ 'sequence' } } };

# Verify all settings are defined with the exception of 'file_handle'.
# This setting is populated when the call to IBEX::EMR::Print::send_chart is made.
# PC-21577: Also ignore undefined line_length setting if output type is pdf/postscript
  foreach my $setting ( keys %{ DEFAULT_SEND_CHART_SETTINGS() } ) {
    next if $setting eq 'file_handle';
	next if (($setting eq 'line_length') && ($settings->{ 'format_type' } eq POSTSCRIPT()));

    unless ( defined $settings->{ $setting } ) {
      $self->_add_error( sprintf( ERROR_MISSING_SETTING, $setting ) );
    }
  }

  return $settings;

}

## Method:  _output_chart
## Purpose: Output patient's chart according to chartview and format
##
## Params:  0: Apache2::RequestRec
##          1: ibex
##          2: chartview sequence number
## Returns: HTTP status code
sub _output_chart {
  my ( $self, $r, $ibex, $chartview ) = @_;

  # Reset errors and sections
  $self->_reset();

  # Supported format
  unless ( exists SUPPORTED_FORMATS()->{ $self->get_format($r) } ) {
    return http_error( $r, HTTP_UNSUPPORTED_MEDIA_TYPE );
  }

  # Valid Chart View Sequence
  unless ( exists INTERFACE_SEQUENCES()->{ $chartview } ) {
    return http_error( $r, HTTP_BAD_REQUEST,
      { message => sprintf( ERROR_INVALID_CHARTVIEW(), $chartview ) } );
  }

  # Get patient information
  my $patient = $self->get_patient($ibex);
  unless ( defined $patient ) {
    return http_error( $r, NOT_FOUND,
      { message => sprintf( ERROR_INVALID_IBEX(), $ibex ) } );
  }
  my $site = $patient->get_field('site');

  # Only process active patients
  if ( $site < 1 ) {
    return http_error( $r, NOT_FOUND,
      { message => sprintf( ERROR_PATIENT_IS_INACTIVE(), $ibex ) } );
  }

  # Retrieve settings
  my $settings = $self->_get_settings( $r, $chartview );
  if ( $self->has_errors() ) {
    return http_error( $r, HTTP_BAD_REQUEST, { message => $self->errors() } );
  }

  my $data = $self->_create_chart( $r, $patient, $settings );
  unless ( defined $data ) {
    return http_error( $r, HTTP_BAD_REQUEST, { message => $self->errors() } );
  }

  # Set Content-type according to requested format
  $r->content_type( SUPPORTED_FORMATS()->{ $self->get_format($r) } );
  $r->print($data);

  return OK;

}

1;
