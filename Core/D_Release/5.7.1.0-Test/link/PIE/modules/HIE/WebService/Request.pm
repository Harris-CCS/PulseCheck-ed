## HIE::WebService::Request -- A class for initiating connection 
## to the XDS endpoint.  Creates the TLS context for the
## connection over HTTPS
##
## Public Methods
##
## new()          - constructor creates singleton object
## send_request() - executes XDS endpoint request
## DESTROY        - undefines current singleton and object reference
##
## AUTOLOADER access public methods
##
## get_status_error_message - returns errors
## get_status_xca_errors - returns XCA query errors
## get_status_query_errors - returns XDS registry or repository query errors
## get_status_error_message - returns error message from WS query
## get_status_response_code - returns WS response code
## get_status_response_content - returns WS response content
## get_status_response_envelope_status - returns boolean from envelope status attribute
## 
##
## NOTE: $ENV{PERL_LWP_USE_HTTP_10} = 1 - This can be set at the OS level for http 1.0 compatability
##
package HIE::WebService::Request;

our $AUTOLOAD;

my $singleton;

## Global $status hash stores values that
## are set via the AUTOLOADER and also accessed
## publicly and private from the AUTOLOADER
##
my $status = {
  'xca_errors'         => '',
  'query_errors'       => '',
  'error_message'      => '',
  'response_code'      => '',
  'response_errors'    => '',
  'response_content'   => '',
  'response_envelope_status'  => '',
};

use strict;
use LWP;
use XML::XPath;

use constant {
  'FAIL'     => 0,
  'SUCCESS'  => 1,
  'HTTP_OK'  => 200,
  'XPATH_QUERY_STATUS'        => '/Envelope/Body/AdhocQueryResponse/@status',
  'XPATH_REGISTRY_ERROR'      => '/Envelope/Body/RegistryResponse/RegistryError/',
  'XPATH_REGISTRY_STATUS'     => '/Envelope/Body/RegistryResponse/@status',
  'XPATH_REGISTRY_ERROR_LIST' => '/Envelope/Body/RegistryResponse/RegistryErrorList/RegistryError',
  'XPATH_ADHOC_REGISTRY_ERROR_LIST' => '/Envelope/Body/AdhocQueryResponse/RegistryErrorList/RegistryError',
  'XPATH_RETRIEVE_ERROR_LIST' => '/Envelope/Body/RetrieveDocumentSetResponse/RegistryResponse/RegistryErrorList/RegistryError',
};

## Constructor - creates singleton object
##
## Parameters 2
## 1. class
## 2. path ( \perl\site\lib directory )
##
sub new {
  my ( $class, $path ) = @_;

  unless ( ref $singleton eq 'HIE::WebService::Request' ) {
    $singleton  = {};
    bless( $singleton, $class );
  }

  $singleton->{'xmlparser'} = $singleton->_set_xml_parser();

  unless( exists $ENV{'NO_IOSSL'} ) {
    require "$path\\IO\\Socket\\SSL.pm";
  }

  return $singleton;
}

sub send_request {
  my ( $self, $args ) = @_;

  ## reset values for the global $status hash
  ##
  $self->_reset_status();

  my $useragent = LWP::UserAgent->new();
  $useragent->timeout( $args->{'timeout'} );

  my $request = HTTP::Request->new( POST => $args->{'endpoint'} );
  $request->header( SOAPAction => $args->{'soapaction'} );

  $request->content_type( $args->{'content_type'} );
  $request->content( $args->{'xdsquery'} );

  for ( 0 .. $args->{'request_attempts'} ) {
    my $response = $useragent->request($request);
    $self->_set_status_response_code( 'value' => $response->code);

    my $soap_envelope = $self->_get_envelope( 'content' => $response->content );
    $self->_set_status_response_content( 'value' => $soap_envelope);

    if ( $response->code == HTTP_OK ) {
      unless ( $args->{'soapaction'} =~ /RetrieveDocumentSet/i ) {
        $self->_parse_response_status( $args->{'soapaction'}, $soap_envelope );

        if ( ! $self->get_status_response_envelope_status() ) {
          $self->_handle_response_error($soap_envelope,$response->code,$response->content,$args->{'xcaquery'});
          next;
        }

        last;
      }

      ## retrieve is handled by caller
      ##
      $self->_set_status_response_content( 'value' => $response->content);
      last;
    } else {
      $self->_set_status_response_code( 'value' => FAIL);
      $status->{'response_errors'} .= $response->code.'::'.$response->content."\n";

      if ( $args->{'protocol'} =~ /https/i ) {
        if ( ! exists $ENV{'NO_IOSSL'} ) {
          HIE::WebService::_set_tls_error(__PACKAGE__." -- TLS socket error ".IO::Socket::SSL::errstr());
        } else {
          HIE::WebService::_set_tls_error(__PACKAGE__." -- TLS request error");
          }
      }

      $self->_handle_response_error($soap_envelope,$response->code,$response->content,$args->{'xcaquery'});
      }
  }

  ## Return the content to caller or undef for failure
  ##
  return ( $self->get_status_response_code() ? $self->get_status_response_content() : undef );
}

## Used with Adhoc Queries like find documents and submission sets
## this will set a hash key 'response_status' to 1 | 0 - boolean
##
## Parameters 2
##
## 1. object
## 2. XML soap envelope
##
## $status - globally defined hash
## sets $status->{'response_code'} to True or False
## 
sub _parse_response_status {
  my ( $self, $soapaction, $xml ) = @_;

  my $parser_obj;

  my $xpath = ( $soapaction =~ /query/i ? XPATH_QUERY_STATUS : XPATH_REGISTRY_STATUS );

  eval {  
    $parser_obj = $self->_get_xpath_parser($xml);

    unless(defined $parser_obj) {
      $self->_set_error_message( 'error_message' => "_parse_response_status() xpath object request failed" );
      $self->_set_status_response_envelope_status( 'value' => FAIL);
      return;
    }
  };

  $self->_set_status_response_envelope_status(  'value' => ( $parser_obj->find($xpath)->string_value =~ /success/i && ! $@ ? SUCCESS :  FAIL ) );
}

## Parameters 2
##  1. object
##  2. xml
##
## returns XML::Xpath object or undef 
##
sub _get_xpath_parser {
  my ( $self, $xml ) = @_;

  my $parser;

  eval{
    $parser = XML::XPath->new(xml => $xml);
  };

  if ($@) {
    $self->_set_error_message( 'error_message' => "_get_xpath_parser() failed to create xpath object $@" );
    return undef;  
  }

  return $parser;
}

## parameters 4
##  1. object
##  2. xml soap envelope
##  3. $response LWP object
##  4. xcaquery boolean ( 1 | 0 )
##
## no return
##  - adds error messages to arrays for adhoc query or xca
##
sub _handle_response_error {
  my ( $self, $results, $resp_code, $resp_cont, $xcaquery ) = @_;

  $self->_set_error_message( 'error_message' => "_handle_response_error() Error content response error code: ".$resp_code );
  $self->_set_error_message( 'error_message' => "_handle_response_error() Error content response contained errors: ".$resp_cont );

  unless(defined $results && $self->_check_xml($results)) {
    $self->_set_error_message( 'error_message' => "_handle_response_error() response content not xml format $results" );
    return;
  }

  if ($xcaquery) {
    ## Handle XCA errors
    ##
    if ( $results =~ /registryerrorlist/img ) {
      $self->_parse_xca_error($results);
    }
  } else {
    ## Handle AdHoc registry query errors
    ##
    $self->_parse_registry_error($results);
    }

  return;
}

## parameters 2
##   1. object
##   2. xml content
##
## no return 
##  adds all error messages to the global $status->{'xca_errors'}
##
sub _parse_xca_error {
  my ( $self, $xml ) = @_;

  my $parse_obj = $self->_get_xpath_parser($xml);

  unless(defined $parse_obj) {
    $self->_set_error_message( 'error_message' => "_parse_xca_error() xpath object request failed" );
    return;
  }

  for my $node ($parse_obj->find(XPATH_REGISTRY_ERROR_LIST)->get_nodelist) {
    my $error_context = $node->find('@codeContext')->string_value;
    $status->{'xca_errors'} .= $error_context.'::';
  }

  return;
}

## parameters 2
##   1. object
##   2. xml content
##
## no return 
##  parses xml soap envelope and adds all error
##  codes and messages to $status->{'query_errors'}
##  message is double :: delimited field[0] is code
##  and field[1] is message and each entry is separated
##  by a new line \n
##
sub _parse_registry_error {
  my ( $self, $xml ) = @_;

  my $parser_obj = $self->_get_xpath_parser($xml);

  unless(defined $parser_obj) {
    $self->_set_error_message( 'error_message' => "_parse_registry_error() xpath object request failed" );
    return;
  }

  ## Loop through paths if value detected populate 
  ## error reference hash stop and return
  ##
  for my $path ( XPATH_REGISTRY_ERROR, XPATH_REGISTRY_ERROR_LIST, XPATH_ADHOC_REGISTRY_ERROR_LIST, XPATH_RETRIEVE_ERROR_LIST ) {
    my $error_code   = $parser_obj->find("$path/\@errorCode")->string_value;
    my $code_context = $parser_obj->find("$path/\@codeContext")->string_value;

    if ($error_code && $code_context) {
      ## Clear out CRLF's
      ##
      $error_code   =~ s/(\x0A|\x0D)//g;
      $code_context =~ s/(\x0A|\x0D)//g;

      $status->{'query_errors'} .= $error_code.'::'.$code_context."\n";
      last;
    }
  }

  return;
}

## _check_xml() - Checks to see if xml can be parsed
##
## parameters 2
##  1. object
##  2. xml content
##
##  returns boolean
##
sub _check_xml {
  my ( $self, $xml ) = @_;

  eval{
    my $obj = $self->{'xmlparser'}->XMLin($xml);
  };

  if ($@) {
    $self->_set_error_message( 'error_message' => "_check_xml() xml failed check $@" );
    return FAIL;  
  }

  return SUCCESS;  
}

## parameters 1
##  1. object
##
## returns XML::Simple object
##
sub _set_xml_parser {
  my ($self) = @_;

  my $parser;

  eval{
    $parser  = new XML::Simple(
      'KeyAttr'  => '',
      'KeepRoot'      => 1,
      'ForceArray'    => 1,
      'SuppressEmpty' => 1

    ) || undef;
  };

  if ($@) {
    $self->_set_error_message( 'error_message' => "_set_xml_parser() failed to set xml parse object $@" );
    return undef;
  }

  return $parser;
}

## Parameter
##   $AUTOLOAD - global
##
## Global $status hash keys are public values
##
sub AUTOLOAD {
  my ( $self, %args ) = @_;
  
  if ( $AUTOLOAD eq 'HIE::WebService::Request::_set_error_message' ) {
    my $error_time = localtime();
    print STDERR '['.$error_time.']'.__PACKAGE__.'::'.$args{'error_message'}."\r\n";
    $status->{'error_message'} .= $args{'error_message'};
  } elsif ( $AUTOLOAD =~ /^HIE\:+WebService\:+Request\:+get_status_(.*)/i ) {
    return $status->{$1};
  } elsif ( $AUTOLOAD =~ /^HIE\:+WebService\:+Request\:+get_response/i ) {
    return $status->{ $args{'request'} };
  } elsif ( $AUTOLOAD =~ /^HIE\:+WebService\:+Request\:+_get_envelope/i ) {
    ## What type of name space with or without special characters
    ##
    my ( $soap_ns ) = $args{'content'} =~ /xmlns:\s*([^:]+?)\s*=\s*['"]http:\/\/www.w3.org\/2003\/05\/soap-envelope['"]/s or 
                      $args{'content'} =~ /xmlns:\s*([^:]+?)\s*=\s*['"]http:\/\/schemas.xmlsoap.org\/soap\/envelope\/['"]/s;

    my ( $soap_envelope ) = $args{'content'} =~ m/(<$soap_ns:envelope.*?envelope>)/is;

    return $self->_strip_namespace( 'content' => $soap_envelope, 'soap_ns' => $soap_ns );

  } elsif ( $AUTOLOAD =~ /^HIE\:+WebService\:+Request\:+_set_status_(.*)/i ) {
    $status->{$1} = $args{'value'};
  } elsif ( $AUTOLOAD eq 'HIE::WebService::Request::_reset_status' ) {
    map {$status->{$_} = '';}  keys %{$status};
  } elsif ( $AUTOLOAD eq 'HIE::WebService::Request::_strip_namespace' ) {
    ## account for special character name spaces
    ##
    $args{'content'} =~ s/<$args{'soap_ns'}:(.*?)>/<$1>/g;
    $args{'content'} =~ s/<$args{'soap_ns'}:(.*?)>/<\/$1>/g;

    return $args{'content'};

  } else {
     die "$AUTOLOAD is undefined";
    }
}

## Destroys current global singleton and object
##
## Parameters 1
## 1. object
##
sub DESTROY {
  my ($self) = @_;
  $self      = undef;
  $singleton = undef;
}

1;
