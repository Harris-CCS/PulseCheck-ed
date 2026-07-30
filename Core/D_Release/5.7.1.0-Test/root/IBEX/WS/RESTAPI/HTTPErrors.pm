## Package: IBEX::WS::RESTAPI::HTTPErrors
##
## Purpose: Formats http errors as either a XML or JSON message
##
## Methods: http_error
##          to_xml
##
package IBEX::WS::RESTAPI::HTTPErrors;

use strict;

use JSON;
use XML::Writer;

require Exporter;
our @ISA       = qw(Exporter);
our @EXPORT_OK = qw(http_error);

use constant {
  XML  => 'XML',
  JSON => 'JSON',
};

# Default responses
use Apache2::Const
    qw(HTTP_UNSUPPORTED_MEDIA_TYPE HTTP_METHOD_NOT_ALLOWED NOT_FOUND HTTP_UNAUTHORIZED);
use constant DEFAULT_RESPONSES => {
  HTTP_METHOD_NOT_ALLOWED() => join( ' ',
    'A request was made of a resource using a request method',
    'not supported by that resource' ),
  HTTP_UNSUPPORTED_MEDIA_TYPE() => join( ' ',
    'The server is refusing to service the request because the entity',
    'of the request is in a format not supported by the requested resource',
    'for the requested method.' ),
  NOT_FOUND() => join( ' ',
    'The requested resource could not be found but may be available',
    'again in the future.' ),
  HTTP_UNAUTHORIZED() => 'The request requires user authentication.',
};

# Default arguments for IBEX::WS::RESTAPI::HTTPErrors::http_error
use constant DEFAULT_HTTP_ERROR => {
  'format'         => XML(),
  'message'        => undef,
};

## Method:  http_error
## Purpose: Create a custom http response
##
## Params:  0: Apache2::RequestRec
##          1: status code
##          2: options
## Returns: HTTP status code
sub http_error {
  my ( $r, $status_code, $options_ref ) = @_;
  
  # Unpack arguments and set defaults
  my %options = ref $options_ref eq 'HASH' ?
    ( %{ DEFAULT_HTTP_ERROR() }, %{ $options_ref }) : %{ DEFAULT_HTTP_ERROR() };  
    
  # Display error message according to format
  my $response = {
    'status_code' => $status_code,
  };
    
  # Send default message if not defined
  if (! defined $options{ message } && defined DEFAULT_RESPONSES()->{ $status_code }) {
    $response->{ message } = DEFAULT_RESPONSES()->{ $status_code };
  } elsif (! defined $options{ message } ) {
    $response->{ message } = 'Unknown Status';
  } else {
      $response->{ message } = $options{ message };    
  }

  # Create Custom Response
  my $custom_response;
  if ( $options{format} eq XML() ) {
    $custom_response = to_xml($response);
  }
  elsif ( $options{format} eq JSON() ) {
    $custom_response = to_json($response);
  }

  # Set custom response if defined
  if ( defined $custom_response ) {
    $r->custom_response( $status_code, $custom_response );
  }

  return $status_code;
}

## Method:  to_xml
## Purpose: Exports the response hashref as 
##          and XML file
## Params:  0: Response (hashref)
## Returns: XML string
sub to_xml {
  my ($response) = shift;

  my $xml;
  my $writer = XML::Writer->new( OUTPUT => \$xml );
  
  # //status
  $writer->startTag('status');
  $writer->dataElement('status_code', $response->{ status_code });
  
  if (ref($response->{ message }) eq 'ARRAY') {
    foreach my $message (@{ $response->{ message } }) {
      $writer->dataElement('message', $message );   
    }
  } else {
    $writer->dataElement('message', $response->{ message }); 
  }
  $writer->endTag('status');
  
  return $xml;

}

1;
