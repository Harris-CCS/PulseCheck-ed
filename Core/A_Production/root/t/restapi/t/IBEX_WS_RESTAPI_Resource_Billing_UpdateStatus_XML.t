#!/usr/bin/perl
use strict;

use Test::More tests => 31;
use Test::Exception;
use File::Temp qw/ tempfile /;

BEGIN {
  use_ok('IBEX::DB');
  use_ok('IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML');
}

my $xml;
lives_ok { $xml = IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML->new() }
'Constructor - No Arguments';
isa_ok( $xml, 'IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML' );
is_deeply(
  [],
  $xml->errors(),
  'Check errors returns an empty array.'
);

# -- Verify lazy instantiation
lives_ok{ $xml->_add_error( 'SOMETHING BAD' ) } 'Verify _add_error lazy instantiation';
is_deeply(
  [ 'SOMETHING BAD' ],
  $xml->errors(),
  'Check errors returns error message.'
);

# --- parse with no arguments ---
my $result = IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::SUCCESS();
lives_ok { $result = $xml->parse(); }
'Calling IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::parse with no arguments';
is(
  $result,
  IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::FAILURE(),
  'Verifying call resulted in IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::FAILURE()'
);
is_deeply(
  [ IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::ERROR_MISSING_XML() ],
  $xml->errors(),
  'Check error returned.'
);

# --- parse with empty string ---
$result = IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::SUCCESS();
lives_ok { $result = $xml->parse('   '); }
'Calling IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::parse with empty string';
is(
  $result,
  IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::FAILURE(),
  'Verifying call resulted in IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::FAILURE()'
);
is_deeply(
  [ IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::ERROR_MISSING_XML() ],
  $xml->errors(),
  'Check error returned.'
);

# --- parse with invalid xml ---
$result = IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::SUCCESS();
lives_ok { $result = $xml->parse('<Root><blah>value</blah>'); }
'Calling IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::parse with invalid XML';
is(
  $result,
  IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::FAILURE(),
  'Verifying call resulted in IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::FAILURE()'
);
my $message_length = length(IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::ERROR_INVALID_XML()) - 2;
my $expected = substr(IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::ERROR_INVALID_XML(), 0, $message_length);
my $got =  substr($xml->errors()->[0], 0, $message_length);
is($expected, $got, 'Check error returned');

# --- parse with invalid xml (missing BillingUpdateStatus) ---
$result = IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::SUCCESS();
lives_ok { $result = $xml->parse('<Root></Root>'); }
'Calling IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::parse with invalid XML (missing BillingUpdateStatus)';
is(
  $result,
  IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::FAILURE(),
  'Verifying call resulted in IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::FAILURE()'
);
is_deeply([ sprintf(IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::ERROR_MISSING_REQUIRED_FIELD(), '//BillingUpdateStatus') ], $xml->errors(),'Check error returned.');

# --- parse with invalid xml (no Status elements) ---
$result = IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::SUCCESS();
lives_ok { $result = $xml->parse('<BillingUpdateStatus><Element>Value</Element></BillingUpdateStatus>'); }
'Calling IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::parse with invalid XML (no status elements)';
is(
  $result,
  IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::FAILURE(),
  'Verifying call resulted in IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::FAILURE()'
);
is_deeply([ IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::ERROR_NO_STATUS_ELEMENTS() ], $xml->errors(),'Check error returned.');

# --- parse with valid xml ---
$result = IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::FAILURE();
lives_ok { $result = $xml->parse(valid_billing_update_status()); }
'Calling IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::parse with valid XML';
is(
  $result,
  IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::SUCCESS(),
  'Verifying call resulted in IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::SUCCESS()'
);
is_deeply([ ], $xml->errors(),'Check error returned.');
is_deeply(status_elements(), $xml->status_elements(),'Check status_elements.');

# --- update ---
my $dbh = IBEX::DB->allocate();
$result = IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::FAILURE();
lives_ok { $result = $xml->update($dbh); }
'Calling IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::update';
is(
  $result,
  IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::SUCCESS(),
  'Verifying call resulted in IBEX::WS::RESTAPI::Resource::Billing::UpdateStatus::XML::SUCCESS()'
);
is_deeply([ ], $xml->errors(),'Check error returned.');
is_deeply(successful_updates(), $xml->successful_updates(),'Check successful_updates.');
is_deeply(unsuccessful_updates(), $xml->unsuccessful_updates(),'Check unsuccessful_updates.');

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
	<Status IBEX="12345678901234" Losecs="-12312" Code="S" Description="SENT" />
	<Status IBEX="12345678901234" Losecs="12313" Code="S" Description="SENT" />
        <Status IBEX="12345678901234" Losecs="12313" Code="" Description="SENT" />
        <Status IBEX="12345678901234" Losecs="" Code="S" Description="SENT" />
        <Status IBEX="12345678901234" Losecs="NOTNUMBER" Code="S" Description="SENT" />
        <Status IBEX="1234567890112" Losecs="12313" Code="S" Description="SENT" />
</BillingUpdateStatus>
XML

}

sub status_elements {
    return  [
                                               {
                                                 'IBEX' => '12345678901234',
                                                 'Code' => 'S',
                                                 'Losecs' => '1235',
                                                 'Description' => 'SENT'
                                               },
                                               {
                                                 'IBEX' => '12345678901234',
                                                 'Code' => 'S',
                                                 'Losecs' => '1236',
                                                 'Description' => 'SENT'
                                               },
                                               {
                                                 'IBEX' => '12345678901234',
                                                 'Code' => 'S',
                                                 'Losecs' => '1237',
                                                 'Description' => 'SENT'
                                               },
                                               {
                                                 'IBEX' => '12345678901234',
                                                 'Code' => 'S',
                                                 'Losecs' => '1238',
                                                 'Description' => 'SENT'
                                               },
                                               {
                                                 'IBEX' => '12345678901234',
                                                 'Code' => 'S',
                                                 'Losecs' => '1239',
                                                 'Description' => 'SENT'
                                               },
                                               {
                                                 'IBEX' => '12345678901234',
                                                 'Code' => 'S',
                                                 'Losecs' => '12310',
                                                 'Description' => 'SENT'
                                               },
                                               {
                                                 'IBEX' => '12345678901234',
                                                 'Code' => 'S',
                                                 'Losecs' => '12311',
                                                 'Description' => 'SENT'
                                               },
                                               {
                                                 'IBEX' => '12345678901234',
                                                 'Code' => 'S',
                                                 'Losecs' => '-12312',
                                                 'Description' => 'SENT'
                                               },
                                               {
                                                 'IBEX' => '12345678901234',
                                                 'Code' => 'S',
                                                 'Losecs' => '12313',
                                                 'Description' => 'SENT'
                                               },
                                                {
                                                 'IBEX' => '12345678901234',
                                                 'Code' => '',
                                                 'Losecs' => '12313',
                                                 'Description' => 'SENT'
                                               },
                                                {
                                                 'IBEX' => '12345678901234',
                                                 'Code' => 'S',
                                                 'Losecs' => '',
                                                 'Description' => 'SENT'
                                               },
                                                {
                                                 'IBEX' => '12345678901234',
                                                 'Code' => 'S',
                                                 'Losecs' => 'NOTNUMBER',
                                                 'Description' => 'SENT'
                                               },
                                                {
                                                 'IBEX' => '1234567890112',
                                                 'Code' => 'S',
                                                 'Losecs' => '12313',
                                                 'Description' => 'SENT'
                                               }
                                             ];
}

sub unsuccessful_updates {
    return  [
                                                {
                                                 'IBEX' => '12345678901234',
                                                 'Code' => '',
                                                 'Losecs' => '12313',
                                                 'Description' => 'SENT'
                                               },
                                                {
                                                 'IBEX' => '12345678901234',
                                                 'Code' => 'S',
                                                 'Losecs' => '',
                                                 'Description' => 'SENT'
                                               },
                                                {
                                                 'IBEX' => '12345678901234',
                                                 'Code' => 'S',
                                                 'Losecs' => 'NOTNUMBER',
                                                 'Description' => 'SENT'
                                               },
                                                {
                                                 'IBEX' => '1234567890112',
                                                 'Code' => 'S',
                                                 'Losecs' => '12313',
                                                 'Description' => 'SENT'
                                               }
                                             ];
}


sub successful_updates {
    return  [
                                               {
                                                 'IBEX' => '12345678901234',
                                                 'Code' => 'S',
                                                 'Losecs' => '1235',
                                                 'Description' => 'SENT'
                                               },
                                               {
                                                 'IBEX' => '12345678901234',
                                                 'Code' => 'S',
                                                 'Losecs' => '1236',
                                                 'Description' => 'SENT'
                                               },
                                               {
                                                 'IBEX' => '12345678901234',
                                                 'Code' => 'S',
                                                 'Losecs' => '1237',
                                                 'Description' => 'SENT'
                                               },
                                               {
                                                 'IBEX' => '12345678901234',
                                                 'Code' => 'S',
                                                 'Losecs' => '1238',
                                                 'Description' => 'SENT'
                                               },
                                               {
                                                 'IBEX' => '12345678901234',
                                                 'Code' => 'S',
                                                 'Losecs' => '1239',
                                                 'Description' => 'SENT'
                                               },
                                               {
                                                 'IBEX' => '12345678901234',
                                                 'Code' => 'S',
                                                 'Losecs' => '12310',
                                                 'Description' => 'SENT'
                                               },
                                               {
                                                 'IBEX' => '12345678901234',
                                                 'Code' => 'S',
                                                 'Losecs' => '12311',
                                                 'Description' => 'SENT'
                                               },
                                               {
                                                 'IBEX' => '12345678901234',
                                                 'Code' => 'S',
                                                 'Losecs' => '-12312',
                                                 'Description' => 'SENT'
                                               },
                                               {
                                                 'IBEX' => '12345678901234',
                                                 'Code' => 'S',
                                                 'Losecs' => '12313',
                                                 'Description' => 'SENT'
                                               }
                                             ];
}

