## Package: IBEX::WS::RESTAPI::Resource::Patient::Insurance
##
## Purpose: Returns the patient's insurance file
##
## Methods: get_insurance
##          get_site_ibex_root
##          handler
##
## Tests: IBEX_WS_RESTAPI_Resource_Patient_Insurance.t

package IBEX::WS::RESTAPI::Resource::Patient::Insurance;

use strict;

use Apache2::Const
    qw(:methods HTTP_BAD_REQUEST HTTP_INTERNAL_SERVER_ERROR HTTP_METHOD_NOT_ALLOWED HTTP_UNSUPPORTED_MEDIA_TYPE NOT_FOUND OK);
use Apache2::RequestRec ();
use Apache2::RequestIO  ();
use Fcntl qw(:flock);

use base 'IBEX::WS::RESTAPI::Resource';
use IBEX::WS::RESTAPI::HTTPErrors qw(http_error);

use constant {

  # Amount of time in seconds to wait for
  # a file lock
  LOCK_TIMEOUT => 5,

  # MIME Type for HL7
  APPLICATION_HL7 => 'application/hl7-v2',

};

# Error messages
use constant {
  ERROR_INVALID_IBEX => 'Invalid IBEX number (%s).',
  ERROR_MISSING_ACCOUNT_NUMBER =>
      'Patient (IBEX: %s) does not have an account number.',
  ERROR_MISSING_IBEX_ROOT => 'Site %s does not have a configured IBEX root.',
  ERROR_NO_INSURANCE_FILE =>
      'Patient (IBEX: %s) does not have an insurance file (%s).',
  ERROR_UNABLE_TO_OPEN_FILE =>
      'Unable to open the patient\'s (IBEX: %s) insurance file (%s).',
};

# Default argument
use constant DEFAULT_ARGUMENTS =>
    { %{ __PACKAGE__->SUPER::DEFAULT_ARGUMENTS() }, 'ibex_root' => undef };

## Method:  get_insurance
## Purpose: Retrieves patient's insurance file
##
## Params:  0: Apache2::RequestRec
##          1: ibex
## Returns: HTTP status code
sub get_insurance {
  my ( $self, $r, $ibex ) = @_;

  # Only process 'application/hl7-v2' requests
  if ( $self->get_format($r) ne APPLICATION_HL7() ) {
    return http_error( $r, HTTP_UNSUPPORTED_MEDIA_TYPE );
  }

  # Get patient information
  my $patient = $self->get_patient($ibex);
  unless ( defined $patient ) {
    return http_error( $r, HTTP_BAD_REQUEST,
      { message => sprintf( ERROR_INVALID_IBEX(), $ibex ) } );
  }

  # Get patient's site and account number
  my $site           = $patient->get_field('site');
  my $account_number = $patient->get_field('acctnum');
  unless ( $site && $account_number ) {
    return http_error( $r, NOT_FOUND,
      { message => sprintf( ERROR_MISSING_ACCOUNT_NUMBER(), $ibex ) } );
  }

  # Get ibex root
  my $root = $self->get_site_ibex_root($site);
  my $rlog = $r->log;
  $rlog->warn( "ROOT: " . $root );
  if ( !defined $root ) {
    return http_error( $r, HTTP_INTERNAL_SERVER_ERROR,
      { message => sprintf( ERROR_MISSING_IBEX_ROOT(), $site ) } );
  }

  # Verify file exists and has content
  my $filename =
      sprintf( '%s\link\ins\%s_%s.txt', $root, $site, $account_number );
  if ( !-e $filename || -z $filename ) {
    return http_error( $r, NOT_FOUND,
      { message => sprintf( ERROR_NO_INSURANCE_FILE(), $ibex, $filename ) } );
  }

  # Create filehandle for insurance file
  my $fh;
  unless ( open( $fh, "<", $filename ) ) {
    return http_error( $r, HTTP_INTERNAL_SERVER_ERROR,
      { message => sprintf( ERROR_UNABLE_TO_OPEN_FILE(), $ibex, $filename ) }
    );
  }

  # Wait for file lock
  my $timeout = 0;
  while ( !flock( $fh, LOCK_EX() | LOCK_NB() ) ) {
    sleep 1;
    if ( ++$timeout >= LOCK_TIMEOUT() ) {
      close($fh);
      return http_error(
        $r,
        HTTP_INTERNAL_SERVER_ERROR,
        { message => sprintf( ERROR_UNABLE_TO_OPEN_FILE(), $ibex, $filename )
        }
      );
    }
  }

  # Set Content-type to xml
  $r->content_type( APPLICATION_HL7() );

  # Return contents of insurance file
  my $buffer;
  while ( read( $fh, $buffer, 1024 ) ) {
    $r->print($buffer);
  }

  # Unlock and close filehandle
  flock( $fh, LOCK_UN );
  close($fh);

  return OK;

}

# Method:  get_site_ibex_root
# Purpose: Retrieve the site's ibex root location from the database
#
# Params:  0: site
# Returns: ibex root path
sub get_site_ibex_root {
  my ( $self, $site ) = @_;

  # Check cached results
  if ( ref( $self->{ ibex_root } ) eq "HASH"
    && defined $self->{ ibex_root }->{ $site } )
  {
    return $self->{ ibex_root }->{ $site };
  }

  my $query = 'SELECT site, root FROM org WHERE site = ?';
  my $result = $self->db()->select_row( $query, $site );
  if ( $result->{ root } ) {

    # Store results for future queries
    my $root = File::Spec->canonpath( $result->{ root } );
    if ( ref( $self->{ ibex_root } ) ne "HASH" ) {
      $self->{ ibex_root } = { $site => $root };
    }
    else {
      $self->{ ibex_root }->{ $site } = $root;
    }

    return $self->{ ibex_root }->{ $site };
  }

  # No results
  return;

}

## Method:  handler
## Purpose: Handle the inbound request and route according
##          to method type
##
## Params:  0: Apache2::RequestRec
##          1: ibex
## Returns: HTTP status code
sub handler {
  my ( $self, $r, $ibex ) = @_;

  my $status_code;
  if ( $r->method() eq 'GET' ) {
    $status_code = $self->get_insurance( $r, $ibex );
  }
  else {
    $status_code = http_error( $r, HTTP_METHOD_NOT_ALLOWED );
  }

  return $status_code;
}

1;
