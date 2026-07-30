use strict;

## Package: IBEX::SOAP
##
## Purpose: Create an object capable of making SOAP-based calls
##          to a web service.
##
## Methods: new
##          call
##          create_xml_string
##          get_errors
##          get_last_error
##          get_last_message
##          set_retries
##          set_service
##          set_timeout
##          set_uri
##          timed_out
##          _add_error
##          _build_soap_request_xml
##          _last_request_xml
##          _last_response_xml
##          _process_soap_response_xml
##          _reset
##
## Tests: IBEX_SOAP.t
package IBEX::SOAP;

use HTTP::Request;
use LWP;
use XML::Simple;

use constant HTTP_OK => 200;

## Method: new
##
## Purpose: Create a new IBEX::SOAP object
##
## Parameters: 0 - a hash of different SOAP parameters:
##                 retries - the number of times to retry connecting
##                 service - the url of the web service
##                 timeout - the length of time (in seconds) for the timeout
##                 uri     - the uri for the namespace
##                 
##
## Returns: a new IBEX::SOAP object;
sub new {
  my $class = shift;
  my %inputs = @_;

  my $self = {};

  my @fields = qw(uri retries timeout service);
  @{$self}{@fields} = @inputs{@fields};

  bless $self, $class;
  $self->_reset();
  return $self;
}

## Method: call
##
## Purpose: Call a function of the web service and parse its return.
##
## Parameters: 0 - the function getting called
##             1 - the parameters which are passed to the function
##
## Returns: If calling a Lynx web service, a hash ref of the result in the <$function . 'response'> tag.
##          If there is no such tag, a hash ref of the result is returned
##          If uri or service have not been defined, undef is returned, with an error set.
##          If an invalid response is returned from the web service, undef is returned with an error set.
sub call {
  my $self = shift;
  my ($function, $params) = @_;
  
  ##reset the errors for each call made
  $self->_reset();
  
  ##we need to make sure we have the address and namespace for the web service
  foreach (qw(service uri)) {
    unless ($self->{$_}) {
      $self->_add_error(ucfirst($_) . ' is required');
    }
  }
  
  return if $self->get_last_error;
  
  ##building the SOAP message
  my $request_xml = $self->_build_soap_request_xml($function, $params);

  my $useragent = LWP::UserAgent->new();
  $useragent->timeout( $self->{ 'timeout' } );

  my $request = HTTP::Request->new(POST => $self->{'service'});
  $request->header(SOAPAction => "$self->{'uri'}$function");
  $request->content( $request_xml );
  $request->content_type( "text/xml; charset=utf-8" );

  my $response_xml;
  for (1 .. ($self->{'retries'} || 1)) {
    my $response = $useragent->request( $request );
    if ( $response->code == HTTP_OK ) {
      ##we got a valid (HTML) response
      $response_xml = $response->content;
      last;
    }
    else {
      ##something went wrong, so save the error
      my $error = XMLin($response->error_as_HTML);      
      $self->_add_error($error->{'BODY'}->{'content'});
    }
  }

  if (!$response_xml) {
    ##if we didn't get a result, we timed out
    $self->{'timed_out'} = 1;
    return;
  }
  return $self->_process_soap_response_xml($function, $response_xml);
}

## Method: create_xml_string
##
## Purpose: Create an xml string of a hash reference
##
## Parameters: 0 - the hash reference which is converted to xml
##
## Returns: xml of the hash reference
##
## Note: This can be called as either an OO method or just a regular method call
sub create_xml_string {
  shift if ref $_[0] eq __PACKAGE__;
  my $params = shift;
  my $xml_string = XMLout($params,
                          NoAttr => 1,
                          RootName => undef);
  return $xml_string;
}

## Method: get_errors
##
## Purpose: Get all of the errors the object has
##
## Parameters: None
##
## Returns: An array ref of all of the object's errors.
##
## Note: This would be most useful when developing or debugging, 
##         not in the final code.
sub get_errors {
  my $self = shift;
  return wantarray ? @{$self->{'errors'}} : $self->{'errors'};
}

## Method: get_last_error
##
## Purpose: Get the last error the object had.
##
## Parameters: None
##
## Returns: The string of the last error encountered.
sub get_last_error {
  my $self = shift;
  return $self->{'errors'}->[-1];
}

## Method: get_last_message
##
## Purpose: Get the last message the object had.
##
## Parameters: None
##
## Returns: The xml string of the last message encountered.
sub get_last_message {
    my $self = shift;
    my @xml = ('<soapMessage><sent>',$self->_last_request_xml,'</sent><received>',$self->_last_response_xml,'</received>');
    if ($self->get_last_error) {
        push @xml, '<errors>';
        foreach my $error ($self->get_errors) {
            push @xml, '<error>',$error,'</error>';
        }
        push @xml, '</errors>';
    }
    push @xml, '</soapMessage>';
    return join '', @xml;
}

## Method: set_retries
##
## Purpose: Set the number of times to retry to connect to the web service
##
## Parameters: 0 - the new number of retries
##
## Returns: None
sub set_retries {
  my $self = shift;
  $self->{'retries'} = shift;
  return;
}

## Method: set_service
##
## Purpose: Set the address of the web service
##
## Parameters: 0 - the address for the web service
##
## Returns: None
sub set_service {
  my $self = shift;
  $self->{'service'} = shift;
  return;
}

## Method: set_timeout
##
## Purpose: Set the number of seconds to try before a timeout.
##
## Parameters: 0 - the timeout length (in seconds)
##
## Returns: None
sub set_timeout {
  my $self = shift;
  $self->{'timeout'} = shift;
  return;
}

## Method: set_uri
##
## Purpose: Set the uri (namespace) for the web service
##
## Parameters: The web service's uri.
##
## Returns: None
sub set_uri {
  my $self = shift;
  $self->{'uri'} = shift;
  return;
}

## Method: timed_out
##
## Purpose: Determine if a timeout occured.
##
## Parameters: None
##
## Returns: A flag indicating a timeout occured.
sub timed_out {
  my $self = shift;
  return $self->{'timed_out'};
}

## Method: _add_error
##
## Purpose: "Internal" routine to add errors to the object.
##
## Parameters: 0 - a new error to add to the object.
##
## Returns: None
sub _add_error {
  my $self = shift;
  my $error = shift;
  push @{$self->{'errors'}}, $error;
  return;
}

## Method: _build_soap_request_xml
##
## Purpose: "Internal" routine to build the SOAP request xml as a string.
##
## Parameters: 0 - the function getting called
##             1 - the parameters which are passed to the function (hashref)
##
## Returns: SOAP request xml as a string
sub _build_soap_request_xml {
    my $self = shift;
    my $function = shift;
    my $params = shift;
    my $xml_string = $self->create_xml_string($params);

    $self->_last_request_xml($xml_string);
    if (keys %{$params} == 1) {
        my $value = (values %{$params})[0];
        if (!ref $value) {
            $self->_last_request_xml($value);
        }
    }
    my $request_xml = <<"END";
<?xml version="1.0" encoding="UTF-8"?>
<soap:Envelope xmlns:xsi="http://www.w3.org/1999/XMLSchema-instance" xmlns:SOAP-ENC="http://schemas.xmlsoap.org/soap/encoding/" xmlns:xsd="http://www.w3.org/1999/XMLSchema" soap:encodingStyle="http://schemas.xmlsoap.org/soap/encoding/" xmlns:soap="http://schemas.xmlsoap.org/soap/envelope/">
  <soap:Body>
    <$function xmlns="$self->{'uri'}">
      $xml_string
    </$function>
  </soap:Body>
</soap:Envelope>
END
    return $request_xml;
}

## Method: _last_request_xml
##
## Purpose: "Internal" routine to store/retrieve the last request xml string.
##
## Parameters: 0 - the xml string to store (optional)
##
## Returns: the last stored request xml string
sub _last_request_xml {
    my $self = shift;
    my $xml = shift;
    if ($xml) {
        $self->{'last_request'} = $xml;
    }
    return $self->{'last_request'};
}

## Method: _last_response_xml
##
## Purpose: "Internal" routine to store/retrieve the last response xml string.
##
## Parameters: 0 - the xml string to store (optional)
##
## Returns: the last stored response xml string
sub _last_response_xml {
    my $self = shift;
    my $xml = shift;
    if ($xml) {
        $self->{'last_response'} = $xml;
    }
    return $self->{'last_response'};
}

## Method: _process_soap_response_xml
##
## Purpose: "Internal" routine to convert the response xml string into a perl hashref.
##
## Parameters: 0 - the function getting called
##             1 - the response xml string
##
## Returns: hashref of the xml string
##          - nothing is returned if the xml is invalid
##          - LYNX responses return the Rexponse.Result body rather than the soap:Body
sub _process_soap_response_xml {
    my $self = shift;
    my $function = shift;
    my $response = shift;

    # For generic SOAP calls, store the whole response.
    $self->_last_response_xml($response);

    my $response_hash;
    if (! eval { $response_hash = XMLin($response); 1; } ) {
        $self->_add_error( 'Invalid XML returned from web service.' );
        return;
    }
    my $result_hash;
    ##The Lynx web services return their responses in a <$function. 'Response'> tag with
    ## a <$function . 'Result'> tag containing the response.
    if (eval { $result_hash = XMLin($response_hash->{'soap:Body'}->{$function.'Response'}->{$function.'Result'}, SuppressEmpty => 1); 1; }) {
        # For LYNX SOAP calls, store the Response.Result.
        $self->_last_response_xml($response_hash->{'soap:Body'}->{$function.'Response'}->{$function.'Result'});
    }
    else {
        # Return the soap body for non-LYNX soap calls;
        $result_hash = $response_hash->{'soap:Body'};
    }
    return $result_hash;
}

## Method: _reset
##
## Purpose: "Internal" routine to reset data from the last call
##
## Parameters: None
##
## Returns: None
sub _reset {
    my $self = shift;
    $self->{'errors'} = [];
    $self->{'timed_out'} = 0;
    $self->{'last_request'} = '';
    $self->{'last_response'} = '';
    return;
}

1;
