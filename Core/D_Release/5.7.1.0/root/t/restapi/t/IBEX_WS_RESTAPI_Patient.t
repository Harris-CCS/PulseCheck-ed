#!/usr/bin/perl
use strict;

use Apache::Test qw(-withtestmore);
use Apache::TestRequest;
use Apache::TestUtil;
use Apache2::Const
    qw(HTTP_OK AUTH_REQUIRED HTTP_UNAUTHORIZED NOT_FOUND HTTP_UNSUPPORTED_MEDIA_TYPE HTTP_METHOD_NOT_ALLOWED);
use MIME::Base64;
use DBI;
use XML::Simple;

use TestMethods;

plan tests => 13, need_module 'mod_perl';

{
  my $response = GET '/test.html';
  ok t_cmp( $response->code, Apache2::Const::AUTH_REQUIRED,
    'Response is AUTH_REQUIRED(401)' );

  my $www_authenticate = $response->header('WWW-Authenticate');
  ok( $www_authenticate, 'Response contains WWW-Authenticate header' );

  my $realm = get_realm($www_authenticate);
  ok( $www_authenticate, 'WWW-Authenticate header contains Realm' );

  my $hash = encode_base64("ensemble:suspect1");
  $response = GET '/api/patient/INVALIDRESOURCE',
      'Authorization' => "Basic $hash";
  ok t_cmp( $response->code, Apache2::Const::NOT_FOUND,
    'Response is NOT_FOUND (404). Invalid Resource.' );

  my $patient = get_test_patient();
  my $ibex = $patient->ibex();
  $response = POST "/api/patient/$ibex/patientxml",
      'Authorization' => "Basic $hash";
  ok t_cmp( $response->code, Apache2::Const::HTTP_METHOD_NOT_ALLOWED,
    'Response is HTTP_METHOD_NOT_ALLOWED(415). "POST" method is not allowed.'
  );

  $response = PUT "/api/patient/$ibex/patientxml",
      'Authorization' => "Basic $hash";
  ok t_cmp( $response->code, Apache2::Const::HTTP_METHOD_NOT_ALLOWED,
    'Response is HTTP_METHOD_NOT_ALLOWED(415). "PUT" method is not allowed.'
  );

  $response = GET "/api/patient/$ibex/patientxml",
      'Authorization' => "Basic $hash";
  ok t_cmp( $response->code, Apache2::Const::HTTP_UNSUPPORTED_MEDIA_TYPE,
'Response is HTTP_UNSUPPORTED_MEDIA_TYPE(415). No "Accept" header is present'
  );

  $response = GET "/api/patient/$ibex/patientxml",
      'Authorization' => "Basic $hash",
      'Accept'        => 'application/json';
  ok t_cmp( $response->code, Apache2::Const::HTTP_UNSUPPORTED_MEDIA_TYPE,
'Response is HTTP_UNSUPPORTED_MEDIA_TYPE(415). Patient xml does not support "application/json"'
  );

  $response = GET "/api/patient/$ibex/patientxml",
      'Authorization' => "Basic $hash",
      'Accept'        => 'application/xml';
  ok t_cmp( $response->code, Apache2::Const::HTTP_OK,
    'Response is (OK). Patient XML is returned' );
  ok( is_valid_xml($response->content()), 'Patient XML is well formed.');
  
  my $archived_patient = get_test_patient(1);
  $ibex = $archived_patient->ibex();
  $response = GET "/api/patient/$ibex/patientxml",
      'Authorization' => "Basic $hash",
      'Accept'        => 'application/xml';
  ok t_cmp( $response->code, Apache2::Const::HTTP_OK,
    'Response is (OK). Archived Patient XML is returned' );
  ok( is_valid_xml($response->content()), 'Archive Patient XML is well formed.');
  
  # inactive test patient
  inactive_patient( $archived_patient );
  $response = GET "/api/patient/$ibex/patientxml",
      'Authorization' => "Basic $hash",
      'Accept'        => 'application/xml';
  ok t_cmp( $response->code, Apache2::Const::NOT_FOUND,
    'Response is NOT_FOUND (404). Patient is inactive' );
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

sub inactive_patient {
  my $patient = shift;
  
  my $dbh = DBI->connect('dbi:ODBC:IBEX')
      || die "Unable to connect to IBEX database: $DBI::errstr";
      
  $dbh->do('UPDATE hst set site = ? where ibex = ?', {}, "-".$patient->get_field('site'), $patient->ibex())
    || die "cannot execute query: " . $dbh->errstr;
}

sub get_realm {
  my $header = shift;

  if ( $header =~ /Basic realm="([^\"].*?)"/ ) {
    return $1;
  }
  return;
}

