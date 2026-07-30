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

plan tests => 8, need_module 'mod_perl';

{
  my $response = GET '/test.html';
  ok t_cmp( $response->code, Apache2::Const::AUTH_REQUIRED,
    'Response is AUTH_REQUIRED(401)' );

  my $www_authenticate = $response->header('WWW-Authenticate');
  ok( $www_authenticate, 'Response contains WWW-Authenticate header' );

  my $realm = get_realm($www_authenticate);
  ok( $www_authenticate, 'WWW-Authenticate header contains Realm' );

  my $hash = encode_base64("ensemble:suspect1");

  $response = POST "/api/medicationservice/inbound",
      'Authorization' => "Basic $hash";
  ok t_cmp( $response->code, Apache2::Const::HTTP_METHOD_NOT_ALLOWED,
    'Response is HTTP_METHOD_NOT_ALLOWED(405). "POST" method is not allowed.'
  );

  $response = GET "/api/medicationservice/inbound",
      'Authorization' => "Basic $hash";
  ok t_cmp( $response->code, Apache2::Const::HTTP_METHOD_NOT_ALLOWED,
    'Response is HTTP_METHOD_NOT_ALLOWED(405). "GET" method is not allowed.'
  );

  $response = PUT "/api/medicationservice/inbound",
      'Authorization' => "Basic $hash";
  ok t_cmp( $response->code, Apache2::Const::HTTP_UNSUPPORTED_MEDIA_TYPE,
'Response is HTTP_UNSUPPORTED_MEDIA_TYPE(415). No "Accept" header is present'
  );

  $response = PUT "/api/medicationservice/inbound",
      'Authorization' => "Basic $hash",
      'Accept'        => 'application/json';
  ok t_cmp( $response->code, Apache2::Const::HTTP_UNSUPPORTED_MEDIA_TYPE,
'Response is HTTP_UNSUPPORTED_MEDIA_TYPE(415). Patient xml does not support "application/json"'
  );

  $response = PUT "/api/medicationservice/inbound",
      'Authorization' => "Basic $hash",
      'Accept'        => 'application/xml';
  ok t_cmp( $response->code, Apache2::Const::HTTP_OK,
    'Response is (OK)' );
}

sub get_realm {
  my $header = shift;

  if ( $header =~ /Basic realm="([^\"].*?)"/ ) {
    return $1;
  }
  return;
}


