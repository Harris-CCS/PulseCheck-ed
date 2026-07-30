## Package: IBEX::WS::RESTAPI::Resource::MedicationService::Outbound::Image::HeaderFooter; 
##
## Purpose: Add header and footer onto Med Services Images (PDF,TIFF,PS) 
##
## Methods: handler
##          _add_header_footer
##          _complete_image
##          _format_image
##          _get_patient_details
##          _get_postscript
##          _get_prepared_by
##          _process_xml
##          _reset
##          _xml
## Tests:

package IBEX::WS::RESTAPI::Resource::MedicationService::Outbound::Image::HeaderFooter;

use strict;

use XML::Writer;
use Apache2::Const
    qw(:methods OK HTTP_METHOD_NOT_ALLOWED HTTP_UNSUPPORTED_MEDIA_TYPE HTTP_BAD_REQUEST);
use Apache2::RequestRec ();
use Apache2::RequestIO  ();
use Apache2::Request;

use base 'IBEX::WS::RESTAPI::Resource';

use IBEX::WS::RESTAPI::Resource::MedicationService::Outbound::Image::XML;
use IBEX::WS::RESTAPI::HTTPErrors qw(http_error);
use IBEX::WS::RESTAPI::Constants qw(:all);

use IBEX::Patient;
use IBEX::Print;
use IBEX::Org;

# Default argument
use constant DEFAULT_ARGUMENTS =>
    { %{ __PACKAGE__->SUPER::DEFAULT_ARGUMENTS() } };

# Error messages
use constant { ERROR_MISSING_REQUEST_BODY =>
        "Request body is either empty or undefined.",
};

# Support formats formats
# Keys represent acceptable 'Accept' header values
# and their values are the corresponding 'Content-type' header value
use constant SUPPORTED_FORMATS => { APPLICATION_PDF()        => APPLICATION_PDF(),
                                    IMAGE_TIFF()             => IMAGE_TIFF(),
                                    APPLICATION_POSTSCRIPT() => APPLICATION_POSTSCRIPT(),
                                  };
# Other contants                                
use constant {
    DEFAULT_BARCODE => 1,
    STAT => '*STAT*',
};

## Method:  handler
## Purpose: Handle the inbound request and route according
##          to method type
##
## Params:  0: Apache2::RequestRec
##
## Returns: HTTP status code
sub handler {
    my ( $self, $r, $ibex ) = @_;

    my $status_code;
    if ( $r->method() eq 'PUT' ) {
        $status_code = $self->_add_header_footer($r,$ibex);
    }
    else {
        $status_code = http_error( $r, HTTP_METHOD_NOT_ALLOWED );
    }

    return $status_code;
}

## Method:  _add_header_footer
## Purpose: Check supported formats, process_xml, 
##          output stored formatted image with header and footer 
##
## Params:  0: Apache2::RequestRec
##          1: Ibex
##
## Returns: HTTP status code
sub _add_header_footer {
    my ( $self, $r, $ibex ) = @_;

    # Reset errors
    $self->_reset();

    # Supported format
    unless ( exists SUPPORTED_FORMATS()->{ $self->get_format($r) } ) {
        return http_error( $r, HTTP_UNSUPPORTED_MEDIA_TYPE );
    }

    # Process XML
    if ( $self->process_xml($r,$ibex) == FAILURE() ) {
        return http_error( $r, HTTP_BAD_REQUEST,
            { message => $self->errors() } );
    }

    my $complete_image = $self->_complete_image();

    # Send response to client
    $r->content_type( $self->get_format($r) ); 
    $r->print( $complete_image );

    return OK;
}

## Method: complete_image
## Purpose: Return complete image 
##
## Params:  0: 
##
## Returns: Text 
sub _complete_image {

  my $self = shift;

  return defined $self->{ 'complete_image' } ? $self->{ 'complete_image' } : '';
}

## Method: _format_image 
## Purpose: Format image depending on request type (ps,tiff,pdf)
##
## Params:  0: Request format (ps,tiff,pdf) 
##          1: Ibex
##
## Returns: boolean
sub _format_image {

  my ($self, $request_format, $ibex) = @_;

    # Get Patient object
    my $patient = IBEX::Patient->new( $ibex );

    my $all_patient_fields  = $patient->get_all_fields();
    my $site = $all_patient_fields->{ 'site' };

    # Get Org object
    my $org = IBEX::Org->new( $site  );

    my $PSBC   = substr($org->get_field('opts'), 80,  1) eq 'Y';

    my $all_org_fields = $org->get_all_fields(); 

    #use Data::Dumper;

    #print STDERR Dumper $all_org_fields;

    # Get perpared by and patient details
    my $prepared_by = _get_prepared_by();
    my $patient_details = _get_patient_details( $all_patient_fields );

    # Generate postscript
    my $post_script = $self->_get_postscript( $site, $patient_details, $prepared_by, $all_patient_fields );

    # If we only need postscript return
    if ( $request_format eq APPLICATION_POSTSCRIPT() ){

        $self->{ 'complete_image' } = $post_script;

        return SUCCESS();
    }

    my $format_obj = IBEX::WS::RESTAPI::Utils::FormatFiles->new();

    my $ibex_root = $org->get_field('root');

    # Convert to specified request format
    my $image_data = $format_obj->_call_gswin32c( $post_script, $request_format, $ibex, $ibex_root );

    my $errors_array = $format_obj->errors();

    # Add errors if any encountered from gswin32c
    if( @{$errors_array} ){

       $self->_add_error( $format_obj->errors() );

        return FAILURE();
    }

    my $test_filename = 'c:\temp\test.pdf';
    open (OUT, ">", $test_filename) || die "Cannot open $test_filename $!";
    binmode(OUT);
    print OUT $image_data;   
    close OUT;

    $self->{ 'complete_image' } = $image_data;

    return SUCCESS();
}

## Method: _get_patient_details 
## Purpose: Get patient details line for header 
##
## Params:  0: Hashref of patient data fields 
##
## Returns: Text 
sub _get_patient_details {

    my $all_patient_fields = shift;

    my $patient_details = 'Name: ' . $all_patient_fields->{'fname'} . 
                          ' ' . $all_patient_fields->{'lname'} .
                          '  Medrec: ' . $all_patient_fields->{'medrec'} . 
                          ' Acctnum: ' . $all_patient_fields->{'acctnum'};

    $patient_details = ' ' x ( ( 80 - length( $patient_details ) ) / 2 ) . $patient_details;

    return $patient_details;
}

## Method: _get_postscript 
## Purpose: Generate postscript
##
## Params:  0: Site
##          1: Text containing patient details for header 
##          2: Text containing who prepared the image
##          3: Hashref of patient data
##
## Returns: Postscript 
sub _get_postscript {

    my ( $self, $site, $patient_details, $prepared_by, $all_patient_fields ) = @_;

    my $org = IBEX::Org->new( $site );
    my $all_org_fields = $org->get_all_fields();

    # Check barcode option
    if ( $self->_xml()->get_image_barcode_option() ){

        $all_patient_fields->{ 'medrec' } =  STAT();
    }

    # Get hospital name from org
    my $hospital = $org->get_field( 'name' );

    # Call core code to get postscript
    my @postscript = IBEX::Print::text2ps( $self->_xml()->get_image_content(), $patient_details, 
                                           $prepared_by, $hospital, $self->_xml()->get_image_title(), 
                                           $all_org_fields, $all_patient_fields, DEFAULT_BARCODE() );

    my $post_script = join('', @postscript);

    return $post_script;
}

## Method: _get_prepared_by 
## Purpose: Return text of who prepared the image
##
## Params:  0: 
##
## Returns: Text 
sub _get_prepared_by {

    my $current_time = localtime( time() );
    my $prepared_by = "  Prepared: $current_time by Interface";

    $prepared_by = ' ' x ( ( 80 - length($prepared_by) ) / 2 ) . $prepared_by;

    return $prepared_by;
}

## Method:  process_xml
## Purpose: Parse the incoming XML document
##
## Params:  0: Apache2::RequestRec
##          1: Ibex
##
## Returns: boolean
sub process_xml {
    my ( $self, $r, $ibex ) = @_;

    # Retrieve request body
    my $body = $self->body($r);
    unless ( defined $body ) {
        $self->_add_error( ERROR_MISSING_REQUEST_BODY() );
        return FAILURE();
    }

    # mime type i.e. image/tiff, application/pdf 
    my $request_format = $self->get_format($r);

    # Parse inbound XML
    $self->{'xml'} = IBEX::WS::RESTAPI::Resource::MedicationService::Outbound::Image::XML->new();
    if ( $self->_xml()->parse($body) == FAILURE() ) {
        $self->_add_error( $self->_xml()->errors() );
        return FAILURE();
    }

    # Process input and format image 
    if ( $self->_format_image( $request_format, $ibex ) == FAILURE() ) {
        $self->_add_error( $self->_xml()->errors() );
        return FAILURE();
    }

    return SUCCESS();
}

## Method:  _reset
## Purpose: Reset the object
## Params:  0: Apache2::RequestRec
##
## Returns: HTTP status code
sub _reset {
    my $self = shift;

    # Clear out previous XML object
    $self->{'xml'} = undef;

    $self->SUPER::_reset();
}

## Method:  xml
## Purpose: Return xml 
##          IBEX::WS::RESTAPI::Resource::MedicationService::Outbound::Image::XML object
## Params:  None
##
## Returns: HTTP status code
sub _xml {
    my $self = shift;

    return $self->{'xml'};
}

1;


