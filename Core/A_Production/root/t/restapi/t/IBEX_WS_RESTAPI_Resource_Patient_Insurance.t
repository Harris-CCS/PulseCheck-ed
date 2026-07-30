#!/usr/bin/perl
use strict;

use Apache::Test qw(-withtestmore);
use Apache::TestRequest;
use Apache::TestUtil;
use Apache2::Const
    qw(HTTP_OK AUTH_REQUIRED HTTP_UNAUTHORIZED NOT_FOUND HTTP_UNSUPPORTED_MEDIA_TYPE HTTP_METHOD_NOT_ALLOWED HTTP_INTERNAL_SERVER_ERROR HTTP_BAD_REQUEST);
use MIME::Base64;
use DBI;
use XML::Simple;
use File::Spec;
use Fcntl qw(:flock SEEK_END);

use TestMethods;

plan tests => 22, need_module 'mod_perl';


{
  use_ok('IBEX::WS::RESTAPI::Resource::Patient::Insurance');

  my $response = GET '/test.html';
  ok t_cmp( $response->code, Apache2::Const::AUTH_REQUIRED,
    'Response is AUTH_REQUIRED(401)' );

  my $www_authenticate = $response->header('WWW-Authenticate');
  ok( $www_authenticate, 'Response contains WWW-Authenticate header' );

  my $realm = get_realm($www_authenticate);
  ok( $www_authenticate, 'WWW-Authenticate header contains Realm' );

  my $hash = encode_base64("ensemble:suspect1");

  my $patient = get_test_patient();
  my $ibex    = $patient->ibex();
  $response = POST "/api/patient/$ibex/insurance",
      'Authorization' => "Basic $hash";
  ok t_cmp( $response->code, Apache2::Const::HTTP_METHOD_NOT_ALLOWED,
    'Response is HTTP_METHOD_NOT_ALLOWED(405). "POST" method is not allowed.'
  );

  $response = PUT "/api/patient/$ibex/insurance",
      'Authorization' => "Basic $hash";
  ok t_cmp( $response->code, Apache2::Const::HTTP_METHOD_NOT_ALLOWED,
    'Response is HTTP_METHOD_NOT_ALLOWED(405). "PUT" method is not allowed.'
  );

  $response = GET "/api/patient/$ibex/insurance",
      'Authorization' => "Basic $hash";
  ok t_cmp( $response->code, Apache2::Const::HTTP_UNSUPPORTED_MEDIA_TYPE,
'Response is HTTP_UNSUPPORTED_MEDIA_TYPE(415). No "Accept" header is present'
  );

  $response = GET "/api/patient/$ibex/insurance",
      'Authorization' => "Basic $hash",
      'Accept'        => 'application/json';
  ok t_cmp( $response->code, Apache2::Const::HTTP_UNSUPPORTED_MEDIA_TYPE,
'Response is HTTP_UNSUPPORTED_MEDIA_TYPE(415). Patient xml does not support "application/json"'
  );

  # ---- Invalid request: invalid patient IBEX ----
  $response = GET "/api/patient/00000000000000/insurance",
      'Authorization' => "Basic $hash",
      'Accept' =>
      IBEX::WS::RESTAPI::Resource::Patient::Insurance::APPLICATION_HL7();
  ok t_cmp( $response->code, Apache2::Const::HTTP_BAD_REQUEST,
    'Response is BAD_REQUEST (400). Invalid Patient IBEX' );
  ok t_cmp( $response->content(), patient_not_found('00000000000000'),
    'Checking content for Invalid Patient IBEX error message' );

  # ---- Invalid request: missing account number ----
  $response = GET "/api/patient/$ibex/insurance",
      'Authorization' => "Basic $hash",
      'Accept' =>
      IBEX::WS::RESTAPI::Resource::Patient::Insurance::APPLICATION_HL7();
  ok t_cmp( $response->code, Apache2::Const::NOT_FOUND,
    'Response is NOT_FOUND (404). Patient missing account number' );
  ok t_cmp( $response->content(), patient_missing_account_number($ibex),
    'Checking content for missing account number error message' );

  $patient->set_fields( { acctnum => 'TESTINSRESTAPI' } );

  # ---- Invalid request: missing insurance file ----
  # Only create filename, if file alreay exists delete it
  my $filename = create_filename($patient);
  if ( -e $filename ) {
    unlink $filename || die "Cannot delete file: $filename";
  }
  $response = GET "/api/patient/$ibex/insurance",
      'Authorization' => "Basic $hash",
      'Accept' =>
      IBEX::WS::RESTAPI::Resource::Patient::Insurance::APPLICATION_HL7();
  ok t_cmp( $response->code, Apache2::Const::NOT_FOUND,
    'Response is NOT_FOUND (404). Patient missing insurance file' );
  ok t_cmp( $response->content(), patient_missing_insurance_file($ibex, $filename),
    'Checking content for patient missing insurance file error message' );

  # ---- Invalid request: insurance file locked ----
  create_test_file($filename);
  my $fh;
  open ($fh, "<", $filename);
  flock($fh, LOCK_EX);
  $response = GET "/api/patient/$ibex/insurance",
      'Authorization' => "Basic $hash",
      'Accept' =>
      IBEX::WS::RESTAPI::Resource::Patient::Insurance::APPLICATION_HL7();
  ok t_cmp( $response->code, Apache2::Const::HTTP_INTERNAL_SERVER_ERROR,
    'Response is HTTP_INTERNAL_SERVER_ERROR (500). File locked' );
  ok t_cmp( $response->content(), patient_unable_to_open_file($ibex, $filename),
    'Checking content for patient missing insurance file error message' );
  flock($fh, LOCK_UN);
  close($fh);
  
  # ---- Valid request ----
  $response = GET "/api/patient/$ibex/insurance",
      'Authorization' => "Basic $hash",
      'Accept' =>
      IBEX::WS::RESTAPI::Resource::Patient::Insurance::APPLICATION_HL7();
  ok t_cmp( $response->code, Apache2::Const::HTTP_OK,
    'Response is OK (200). Patient Insurance is returned' );
  ok t_cmp( $response->content(), test_insurance(),
    'Patient Insurance matches correctly' );
  
  # ---- Invalid request - Empty File ----
  empty_file($filename);
  $response = GET "/api/patient/$ibex/insurance",
      'Authorization' => "Basic $hash",
      'Accept' =>
      IBEX::WS::RESTAPI::Resource::Patient::Insurance::APPLICATION_HL7();
  ok t_cmp( $response->code, Apache2::Const::NOT_FOUND,
    'Response is NOT_FOUND (404). Patient Insurance file has zero length.' );
  ok t_cmp( $response->content(), patient_missing_insurance_file($ibex, $filename),
    'Checking content for patient missing insurance file error message' );
  
  if ( -e $filename ) {
    unlink $filename || die "Cannot delete file: $filename";
  }
  
  # ---- Valid request - Archived Patient  ----
  $patient = get_test_patient( { acctnum => 'TESTINSRESTARC' }, 1 );
  $ibex    = $patient->ibex();
  $filename = create_filename($patient);
  create_test_file($filename);
  
  $response = GET "/api/patient/$ibex/insurance",
      'Authorization' => "Basic $hash",
      'Accept' =>
      IBEX::WS::RESTAPI::Resource::Patient::Insurance::APPLICATION_HL7();
  ok t_cmp( $response->code, Apache2::Const::HTTP_OK,
    'Response is OK (200). Archived patient Insurance is returned' );
  ok t_cmp( $response->content(), test_insurance(),
    'Patient Insurance matches correctly' );

  if ( -e $filename ) {
    unlink $filename || die "Cannot delete file: $filename";
  }

}

sub empty_file {
    my ($filename) = shift;
    
    open (FH, ">", $filename)  || die "Cannot create file: $filename";
    close (FH);
    
}

sub is_valid_xml {
  my $response = shift;

  my $xml_parser = XML::Simple->new();

  my $is_valid = 1;
  eval { my $xml = $xml_parser->XMLin($response); };

  if ($@) {
    $is_valid = 0;
  }

  return $is_valid;
}

sub get_realm {
  my $header = shift;

  if ( $header =~ /Basic realm="([^\"].*?)"/ ) {
    return $1;
  }
  return;
}

sub create_filename {
  my $patient  = shift;
  my $root     = File::Spec->canonpath(get_root());
  my $filename = sprintf '%s\link\ins\%s_%s.txt', $root,
      $patient->get_field('site'), $patient->get_field('acctnum');

  return $filename;

}

sub create_test_file {
  my $filename = shift;

  open( OUT, ">", $filename ) || die "Cannot create file: $filename";
  print OUT test_insurance();
  close(OUT);

  return $filename;

}

sub test_insurance {

  my $test_insurance = <<INSURANCE;
C01TSHxeflwmfFREU3x8QURUfHwyMDA2MDEyNTEyMTl8fEFEVF5BMDR8SFVCSUYwMjUwICAgIHxE
fDIuM3xRT0hBRE18CkVWTnxBMDR8MjAwNjAxMjUxMjE5fHx8ClBJRHx8fE1SNTQzMjF8fEtMSU5H
XkxPUkleIiJ8fDE5MTAxMDEwfEZ8fHw0MjEgWU9SSyBSRF5eUEhJTEFeUEFeMTkyMjh8fDIxNS01
NTUtNTU1NXx8fHx8MDYyNDAyMTAzMApOSzF8fCIiXiIiXiIifHx8ClBWMXx8SXxFVEM0XjQwMi1F
RHx8fHxeIiJeIiJeIiJ8NDE3N15QQUNLTUFOXkJBUlJZXiIifHx8fHx8fEFNfHx8fDAwMDAxfHx8
fHx8fHx8fHx8fHx8fHx8RVRDNCwgLi58fHx8fHx8MjAwNjAxMjUxMjE2CkFMMXx8fF4KREcxfDF8
fHxQQUlOIEFCRApERzF8Nnx8fFBBSU4gQUJECkdUMXx8MDYyNDAyMTAzMHxLTElOR15MT1JJXiIi
fHw0MjEgWU9SSyBSRF5eUEhJTEFeUEFeMTkyMjh8KDIxNSk1NTUtNTU1NXx8fHx8MDF8fHx8fFVO
S05PV058Xl5eXnwoMjE1KXx8OXx8fHx8fHx8fHx8fHx8fHx8fHx8fHx8fHx8fHx8CklOMXwxfEM5
MTF8fEFNRVJJSEVBTFRILUFNSCBFTVB8Xl5eXnx8fDEyMDAwfHx8fHx8fCIifEtMSU5HXkxPUkle
IiJ8MDF8MTkxMDEwMTB8fHx8fHx8fHx8fHx8fHx8fHw1NTU1NXwKSU4xfDJ8QzAwNHx8QUVUTkEg
SU5ERU1OSVR8Xl5eXnx8fDE5MDAwfHx8fHx8fCIifEtMSU5HXkJPQl4iInwwMnwxOTUxMDgwOXx8
fHx8fHx8fHx8fHx8fHx8fDE1NTU1fApBQ0N8ChwK
INSURANCE

  return MIME::Base64::decode($test_insurance);

}

sub patient_not_found {
    my $ibex = shift;
    
    my $message = sprintf (IBEX::WS::RESTAPI::Resource::Patient::Insurance::ERROR_INVALID_IBEX(), $ibex);
    my $response = "<status><status_code>400</status_code><message>$message</message></status>";

    return $response;
}

sub patient_missing_account_number {
    my $ibex = shift;
    
    my $message = sprintf (IBEX::WS::RESTAPI::Resource::Patient::Insurance::ERROR_MISSING_ACCOUNT_NUMBER(), $ibex);
    my $response = "<status><status_code>404</status_code><message>$message</message></status>";

    return $response;
}

sub patient_missing_insurance_file {
    my ($ibex, $filename) = @_;
    
    my $message = sprintf (IBEX::WS::RESTAPI::Resource::Patient::Insurance::ERROR_NO_INSURANCE_FILE(), $ibex, $filename);
    my $response = "<status><status_code>404</status_code><message>$message</message></status>";

    return $response;
}

sub patient_unable_to_open_file {
    my ($ibex, $filename) = @_;
    
    my $message = sprintf (IBEX::WS::RESTAPI::Resource::Patient::Insurance::ERROR_UNABLE_TO_OPEN_FILE(), $ibex, $filename);
    my $response = "<status><status_code>500</status_code><message>$message</message></status>";

    return $response;
}

