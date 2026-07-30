#!/usr/bin/perl
use strict;

use Apache::Test qw(-withtestmore);
use Apache::TestRequest;
use Apache::TestUtil;
use Apache2::Const
    qw(HTTP_OK AUTH_REQUIRED HTTP_UNAUTHORIZED NOT_FOUND HTTP_UNSUPPORTED_MEDIA_TYPE HTTP_METHOD_NOT_ALLOWED HTTP_BAD_REQUEST);
use MIME::Base64;
use DBI;
use XML::Simple;

use TestMethods;

plan tests => 7, need_module 'mod_perl';

{
  my $hash = encode_base64("ensemble:suspect1");
  
  # --- UNSUPPORTED METHODS ----
  # POST
  my $response = POST "/api/billing/updatestatus", 'Authorization' => "Basic $hash";
  ok t_cmp( $response->code, Apache2::Const::HTTP_METHOD_NOT_ALLOWED,
    'Response is HTTP_METHOD_NOT_ALLOWED(415). "POST" method is not allowed.'
  );

  # PUT
  $response = GET "/api/billing/updatestatus", 'Authorization' => "Basic $hash";
  ok t_cmp( $response->code, Apache2::Const::HTTP_METHOD_NOT_ALLOWED,
    'Response is HTTP_METHOD_NOT_ALLOWED(415). "GET" method is not allowed.'
  );

  # --- UNSUPPORTED FORMATS ----
  # No Accept header
  $response = PUT "/api/billing/updatestatus",
      'Authorization' => "Basic $hash";
  ok t_cmp( $response->code, Apache2::Const::HTTP_UNSUPPORTED_MEDIA_TYPE,
    'Response is HTTP_UNSUPPORTED_MEDIA_TYPE(415). No "Accept" header is present'
  );

  # Accept header: application/json
  $response = PUT "/api/billing/updatestatus",
      'Authorization' => "Basic $hash",
      'Accept'        => 'application/json';
  ok t_cmp( $response->code, Apache2::Const::HTTP_UNSUPPORTED_MEDIA_TYPE,
    'Response is HTTP_UNSUPPORTED_MEDIA_TYPE(415). Patient xml does not support "application/json"'
  );
  
  # --- MISSING CONTENT/BODY ----
  $response = PUT "/api/billing/updatestatus",
      'Authorization' => "Basic $hash",
      'Accept'        => 'application/xml';
  ok t_cmp( $response->code, Apache2::Const::HTTP_BAD_REQUEST,
    'Response is (OK). UpdateStatusResponse XML is returned' );
  ok( is_valid_xml( $response->content() ), 'UpdateStatusResponse XML is well formed.' ); 
  
  # --- VALID REQUEST ----
  $response = PUT "/api/billing/updatestatus",
      'Authorization' => "Basic $hash",
      'Accept'        => 'application/xml',
      'content'       => valid_billing_update_status();
  ok t_cmp( $response->code, Apache2::Const::HTTP_OK,
    'Response is (OK). UpdateStatusResponse XML is returned' );
  #ok( is_valid_xml( $response->content() ), 'UpdateStatusResponse XML is well formed.' ); 
  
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

sub valid_billing_update_status {

return <<XML;
<BillingUpdateStatus>
	<Status IBEX="12345678901234" Losecs="1235" Code="S" Description="SENT" />
	<Status IBEX="12345678901234" Losecs="1236" Code="S" Description="SENT" />
	<Status IBEX="12345678901234" Losecs="1237" Code="S" Description="SENT" />
	<Status IBEX="12345678901234" Losecs="1238" Code="S" Description="SENT" />
	<Status IBEX="12345678901234" Losecs="1239" Code="S" Description="SENT" />
	<Status IBEX="12345678901234" Losecs="12310" Code="S" Description="SENT" />
	<Status IBEX="12345678901234" Losecs="12311" Code="S" Description="SENT" />
	<Status IBEX="12345678901234" Losecs="12312" Code="S" Description="SENT" />
	<Status IBEX="12345678901234" Losecs="12313" Code="S" Description="SENT" />
        <Status IBEX="12345678901234" Losecs="12313" Code="" Description="SENT" />
        <Status IBEX="12345678901234" Losecs="" Code="S" Description="SENT" />
        <Status IBEX="12345678901234" Losecs="NOTNUMBER" Code="S" Description="SENT" />
        <Status IBEX="1234567890112" Losecs="12313" Code="S" Description="SENT" />
</BillingUpdateStatus>
XML

}

