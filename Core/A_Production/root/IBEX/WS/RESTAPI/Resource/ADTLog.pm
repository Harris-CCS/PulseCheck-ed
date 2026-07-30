## Package: IBEX::WS::RESTAPI::Resource::ADTLog
##
## Purpose: Returns the patient's insurance file
##
## Methods: _get_adtlog
##          _get_params
##          handler
##
## Tests: IBEX_WS_RESTAPI_Resource_ADTLog.t

package IBEX::WS::RESTAPI::Resource::ADTLog;

use strict;

use Apache2::Const
    qw(:methods HTTP_BAD_REQUEST HTTP_INTERNAL_SERVER_ERROR HTTP_METHOD_NOT_ALLOWED HTTP_UNSUPPORTED_MEDIA_TYPE NOT_FOUND OK);
use Apache2::RequestRec ();
use Apache2::RequestIO  ();
use Apache2::Request;
use MIME::Base64;

use CGI;
use IBEX::WS::RESTAPI::Constants qw(:all);

use base 'IBEX::WS::RESTAPI::Resource';
use IBEX::WS::RESTAPI::HTTPErrors qw(http_error);

use constant {
  ADT_MSG_START_TAG => '<ADTMessages>',
  ADT_MSG_END_TAG => '</ADTMessages>', 
  MSG_START_TAG =>  '<Message SiteID="%d">',
  MSG_END_TAG =>  '</Message>',
};

# Error messages
use constant {
  ERROR_DATABASE_ERROR => 'Database error occured',
  ERROR_DATES_INCORRECTLY_FORMATTED => 'Dates incorrectly formatted: start_date = %s, end_date = %s',
  ERROR_DATES_INVALID => 'Start date ( %s ) the same or after the end date ( %s )',
  ERROR_NO_MESSAGES_CONFIGURED => 'No HL7 messages configured',
  ERROR_INVALID_HL7_MESSAGE => 'HL7 message type ( %s ) is invalid',
};

# Default argument
use constant DEFAULT_ARGUMENTS => { %{ __PACKAGE__->SUPER::DEFAULT_ARGUMENTS() } };

## Method:  _get_params
## Purpose: Retrieves URL parameters and validates them
##
## Params:  0: Apache2::RequestRec
##
## Returns: 4
##          1: Start date
##          2. End date
##          3: HL7 message types
##          4: HTTP status code
sub _get_params {

  my ( $self, $r ) = @_;

  # Get a request object
  my $req = Apache2::Request->new( $r );

  my @msg_types  = $req->param('msgtypes');

  my $status = OK;

  # Ensure we have hl7 messages to search for
  unless( @msg_types ){

    $status = http_error( $r, NOT_FOUND(), 
      { message => ERROR_NO_MESSAGES_CONFIGURED() } );

    return ( \@msg_types, $status ); 
  }

  # Ensure we have valid hl7 message types
  foreach my $type ( @msg_types ){

    unless( $type =~/^A\d{2}$/ ){

      $status = http_error( $r, NOT_FOUND(), 
        { message => sprintf( ERROR_INVALID_HL7_MESSAGE(), $type ) } );

        return ( \@msg_types, $status ); 
    }

  }

  return ( \@msg_types, $status ); 
}

## Method:  _get_adtlog
## Purpose: Retrieves adtlog file 
##
## Params:  0: Apache2::RequestRec
##          1: Start date ( 14 digits )
##          2: End date ( 14 digits )
##
## Returns: HTTP status code
sub _get_adtlog {

  my ( $self, $r, $start_date, $end_date ) = @_;

  # Only process 'application/xml' requests
  if ( $self->get_format($r) ne APPLICATION_XML() ) {

    return http_error( $r, HTTP_UNSUPPORTED_MEDIA_TYPE() );
  }

  my ( $msg_types, $status ) = $self->_get_params( $r );

  if( $status ne OK() ){

      return $status;
  }

  # Pass in appropriate number of placeholders for query
  my $msg_type_placeholders = join(', ', ('?') x @{ $msg_types } );

  my $sql = <<QUERY;
  SELECT site, raw_message
  FROM pie_hl7_log
  WHERE received_datetime > ? 
  AND received_datetime < ? 
  AND site > 0 
  AND message_event IN ( $msg_type_placeholders ) 
QUERY

  my $dbh = IBEX::DB->allocate( undef, 'touchpoint' );

  # Build SQL parameters array
  my @sql_params = ( $start_date, $end_date );

  # Add msg types to params 
  foreach my $type ( @{ $msg_types } ){
      push(@sql_params, $type);
  }

  my @results;
  my @sites;

  # Run query and save rows
  while ( my $row = $dbh->select_rows( $sql, @sql_params ) ){

    push( @sites, $row->{ 'site' } );
    my $unescaped_msg =  CGI::unescape( $row->{ 'raw_message' } );
    my $base64_encoded_msg = encode_base64( $unescaped_msg );
    push( @results, $base64_encoded_msg );
  }

  # HTTP_INTERNAL_SERVER_ERROR
  if( $dbh->error() ){
    return http_error( $r, HTTP_INTERNAL_SERVER_ERROR(), { message =>  ERROR_DATABASE_ERROR() } );
  }

  $dbh->close;

  # Set Content-type
  $r->content_type( APPLICATION_XML() );

  my $count = 0;

  # Print Starting ADT tag
  print $r->print( ADT_MSG_START_TAG() );

  # Iterate over results and print HL7 message tags and contents
  foreach my $hl7_msg ( @results ){

      $r->print( sprintf( MSG_START_TAG(), $sites[ $count ] ) );
      $r->print( $hl7_msg );
      $r->print( MSG_END_TAG() );
      $count++;
  }

  # Print Ending ADT tag 
  print $r->print( ADT_MSG_END_TAG() );

  return OK;
}


## Method:  handler
## Purpose: Handle the inbound request and route according
##          to method type
##
## Params:  0: Apache2::RequestRec
##          1: Start date ( 14 digits )
##          2: End data ( 14 digits )
##
## Returns: HTTP status code
sub handler {

  my ( $self, $r, $start_date, $end_date ) = @_;

  my $status_code;

  if ( $r->method() ne 'GET' ) {

    $status_code = http_error( $r, HTTP_METHOD_NOT_ALLOWED() );

    return $status_code;
  }

  # Check start date not after or equal to end date
  if ( $start_date >= $end_date ){

    $status_code = http_error( $r, NOT_FOUND(), 
      { message => sprintf( ERROR_DATES_INVALID(), $start_date, $end_date ) } );

    return $status_code;
  }

  # Check dates are numeric
  unless ( $start_date =~m/\d{14}/ && $end_date =~m/\d{14}/ ){

    $status_code = http_error( $r, NOT_FOUND(),
      { message => sprintf( ERROR_DATES_INCORRECTLY_FORMATTED(), $start_date, $end_date ) } );

    return $status_code;
  }

  $status_code = $self->_get_adtlog( $r, $start_date, $end_date );

  return $status_code;
}

1;
