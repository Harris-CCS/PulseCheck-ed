## Package: IBEX::WS::RESTAPI::Resource::TwentyFourHrLog
##
## Purpose: Returns the 24 hour log (ibexbil.ibx)
##
## Methods:
##  enddate
##  handler
##  output
##  populate
##  results
##  startdate
##  _add_results
##  _get_twenty_four_hour_log
##  _reset
##
## Tests: IBEX_WS_RESTAPI_TwentyFourHrLog.t

package IBEX::WS::RESTAPI::Resource::TwentyFourHrLog;

use strict;

use XML::Writer;
use Apache2::Const
    qw(:methods OK HTTP_METHOD_NOT_ALLOWED HTTP_UNSUPPORTED_MEDIA_TYPE NOT_FOUND FORBIDDEN HTTP_BAD_REQUEST);
use Apache2::RequestRec ();
use Apache2::RequestIO  ();

use base 'IBEX::WS::RESTAPI::Resource';
use IBEX::WS::RESTAPI::HTTPErrors qw(http_error);

use constant {
  IBEX_NUM          => '\d{14}',  # on left side of regex: escape constant
                                  # and enclose it in ${} eg. ${\IBEX_NUM}
                                  # on rt side of regex: use constant 
                                  # unmodified but add /e flag to regex
                                  # eg. s/1234/IBEX_NUM/e
  ERROR_INVALID_DATE_RANGE => 'invalid start date (%s) invalid end date (%s)',
};

# Default argument
use constant DEFAULT_ARGUMENTS =>
    { %{ __PACKAGE__->SUPER::DEFAULT_ARGUMENTS() } };


use IBEX::WS::RESTAPI::Constants qw(:all);

## Method:  enddate
## Purpose: get/set enddate value
##
## Params:  0: enddate
## Returns: enddate
sub enddate {
  my ($self, $enddate) = @_;
  
  $self->{ enddate } = $enddate if defined $enddate;
  
  return $self->{ enddate };
}

## Method:  handler
## Purpose: Handle the inbound request and route according
##          to method type
##
## Params:  0: Apache2::RequestRec
##          1: start date
##          2: end date
## Returns: HTTP status code
sub handler {
    my ( $self, $r, $whichpatients, $startdate, $enddate ) = @_;
  
  # Save parameters
  $self->whichpatients( $whichpatients );
  $self->startdate( $startdate );
  $self->enddate( $enddate );
  
  my $status_code;
  if ( $r->method() eq 'GET' ) {
    $status_code = $self->_get_twenty_four_hour_log( $r );
  } else {
    $status_code = http_error($r, HTTP_METHOD_NOT_ALLOWED);
  }

  return $status_code;
}

## Method:  output
## Purpose: Handle the inbound request and route according
##          to method type
##
## Params:  0: Apache2::RequestRec
##          1: XML::Writer object
## Returns: HTTP status code
sub output {
  my ( $self, $r, $writer ) = @_;

  $writer->startTag('TwentyFourHrLog');

  my $results = $self->results();
  foreach my $result (@{ $results } ) {
     
    $writer->startTag('Patient');
    $writer->dataElement( 'IBEX', $result->{ ibex } );
    $writer->dataElement( 'SiteID', $result->{ site } );
    $writer->dataElement( 'Medrec', $result->{ medrec } );
    $writer->dataElement( 'AcctNum', $result->{ acctnum } );
    $writer->dataElement( 'SSN', $result->{ ssn } );
    $writer->dataElement( 'FirstName', $result->{ fname } );
    $writer->dataElement( 'LastName', $result->{ lname } );
    $writer->endTag('Patient');
    
  }
 
  $writer->endTag('TwentyFourHrLog');

  return $writer;

}

## Method:  populate
## Purpose: Handle the inbound request and route according
##          to method type
##
## Params:  0: Apache2::RequestRec
## Returns: HTTP status code
sub populate {
  my ( $self, $r ) = @_;
	my @query_parameters;
	
  # Reset errors
  $self->_reset();
  
  my $query = qq^
    SELECT h.ibex,h.site,h.medrec,h.acctnum,h.ssn,h.fname,h.lname  
    FROM hst h
    WHERE 
      h.ibex BETWEEN ? AND ? 
      AND h.site > 0
  ^;

  push @query_parameters, $self->startdate(), $self->enddate();
  
  # if user requested all patients, search pat table as well
  if ($self->{ whichpatients } =~ /All/) {
    $query .= qq^
    UNION
    SELECT p.ibex,p.site,p.medrec,p.acctnum,p.ssn,p.fname,p.lname  
    FROM pat p
    WHERE 
      p.ibex BETWEEN ? AND ? 
      AND p.site > 0
  ^;
  
  # now have two more parameters to pass when executing the query
  # (start and end dates for the pat part of the query)
  
  push @query_parameters, $self->startdate(), $self->enddate();
 }
  
  my $dbh = $self->db();
  while ( my $row = $dbh->select_rows($query, @query_parameters  )) {
    $self->_add_results($row);
  }
  
  if ($dbh->error() ne "") {
    $self->_add_error($dbh->error());
    return FAILURE();
  }
  
  return SUCCESS();
}

## Method:  results
## Purpose: return list of results or empty list if results undefined
##
## Params:  N/A
## Returns: see Purpose
sub results {
    my $self = shift;
    
    return exists $self->{ 'results' } ? $self->{ 'results' } : [];
    
}

## Method:  startdate
## Purpose: get/set startdate value
##
## Params:  0: startdate
## Returns: startdate
sub startdate {
  my ($self, $startdate) = @_;
  
  $self->{ startdate } = $startdate if defined $startdate;
  
  return $self->{ startdate };
}

## Method:  whichpatients
## Purpose: get/set whichpatients value
##
## Params:  0: whichpatients
## Returns: whichpatients
sub whichpatients {
  my ($self, $whichpatients) = @_;
  
  $self->{ whichpatients } = $whichpatients if defined $whichpatients;
  
  return $self->{ whichpatients };
}

## Method:  _add_results
## Purpose: add result to the list of results
##
## Params:  0: result
## Returns: Nothing explicitly; pushes result onto results array
sub _add_results {
   my ($self, $result) = @_; 

   if ( !defined $self->{ 'results' } ) {
     $self->{ 'results' } = [];
   }
   
   push @{ $self->{ 'results' } }, $result;
    
}

## Method:  _get_twenty_four_hour_log
## Purpose: Call REST service to return 
##          24 Hour Log
##
## Params:  0: Apache2::RequestRec
## Returns: HTTP status code
sub _get_twenty_four_hour_log {
  my ( $self, $r ) = @_;
  
  # Only process 'application/xml' requests
  if ( $self->get_format($r) ne APPLICATION_XML() ) {
    return http_error($r, HTTP_UNSUPPORTED_MEDIA_TYPE);
  }
  
  # return HTTP_BAD_REQUEST if enddate is before startdate
  unless ( $self->startdate() < $self->enddate() ) {
    my $error_str = sprintf( ERROR_INVALID_DATE_RANGE, $self->startdate(), $self->enddate() );
    $r->log_error($error_str);
    return http_error($r, HTTP_BAD_REQUEST, {'message' =>  $error_str  } );
  }

  if ( $self->populate( $r ) == FAILURE() ) {
    return http_error($r, HTTP_BAD_REQUEST, $self->errors() );  
  }
  
  # Output response
  my $xml;
  my $writer = XML::Writer->new( OUTPUT => \$xml );
  $writer->xmlDecl('ISO-8859-1');
  $self->output($r, $writer);
  
  $r->content_type('text/xml');
  $r->print( $xml );
  
  return OK;
}

## Method: _reset
# Purpose: Reset errors
# Params:  None
# Returns: Nothing
sub _reset {
  my ( $self ) = shift;

  $self->SUPER::_reset();
  $self->{ results } = [];
}

1;

