#!/usr/bin/perl -w
use strict;

use Test::More tests => 27;
use Test::Exception;

use lib '..\..\..\root';

use_ok('TransferTool::HSF::StatusXML');

my $status_xml;
lives_ok { $status_xml = TransferTool::HSF::StatusXML->new() }
'Constructor - No Arguments';
isa_ok( $status_xml, 'TransferTool::HSF::StatusXML' );
is_deeply( [], $status_xml->errors(), 'Check errors returns an empty array.' );

# -- Check default values
lives_ok { $status_xml->_add_error('SOMETHING BAD') }
'Verify _add_error lazy instantiation';
is_deeply( ['SOMETHING BAD'], $status_xml->errors(),
    'Check errors returns error message.' );

my $result = TransferTool::HSF::StatusXML::SUCCESS();
lives_ok { $result = $status_xml->parse( invalid_xml() ); }
"Calling TransferTool::HSF::StatusXML with invalid XML";
is(
    $result,
    TransferTool::HSF::StatusXML::FAILURE(),
    'Verifying call resulted in TransferTool::HSF::StatusXML::FAILURE()'
);
is(
    substr(
        $status_xml->errors()->[0], 0,
        length( TransferTool::HSF::StatusXML::INVALID_XML_STRING() ) - 3
    ),
    substr(
        TransferTool::HSF::StatusXML::INVALID_XML_STRING(), 0,
        length( TransferTool::HSF::StatusXML::INVALID_XML_STRING() ) - 3
    ),
   
    'Check error returned.'
);

$result = TransferTool::HSF::StatusXML::SUCCESS();
lives_ok { $result = $status_xml->parse( invalid_xml_missing_status() ); }
"Calling TransferTool::HSF::StatusXML with invalid XML (Missing <Status>";
is(
    $result,
    TransferTool::HSF::StatusXML::FAILURE(),
    'Verifying call resulted in TransferTool::HSF::StatusXML::FAILURE()'
);
is_deeply(
    $status_xml->errors(),
    [
        sprintf(
            TransferTool::HSF::StatusXML::ERROR_MISSING_REQUIRED_FIELD(),
            '//Status'
        )
    ],
    'Check error returned.'
);

$result = TransferTool::HSF::StatusXML::SUCCESS();
lives_ok { $result = $status_xml->parse( invalid_xml_missing_status_code() ); }
"Calling TransferTool::HSF::StatusXML with invalid XML (Missing <StatusCode>";
is(
    $result,
    TransferTool::HSF::StatusXML::FAILURE(),
    'Verifying call resulted in TransferTool::HSF::StatusXML::FAILURE()'
);
is_deeply(
    $status_xml->errors(),
    [
        sprintf(
            TransferTool::HSF::StatusXML::ERROR_MISSING_REQUIRED_FIELD(),
            '//Status/StatusCode'
        )
    ],
    'Check error returned.'
);

$result = TransferTool::HSF::StatusXML::SUCCESS();
lives_ok { $result = $status_xml->parse( invalid_xml_missing_message_id() ); }
"Calling TransferTool::HSF::StatusXML with invalid XML (Missing MessageID";
is(
    $result,
    TransferTool::HSF::StatusXML::FAILURE(),
    'Verifying call resulted in TransferTool::HSF::StatusXML::FAILURE()'
);
is_deeply(
    $status_xml->errors(),
    [
        sprintf(
            TransferTool::HSF::StatusXML::ERROR_MISSING_REQUIRED_FIELD(),
            '//Status/@MessageID'
        )
    ],
    'Check error returned.'
);

$result = TransferTool::HSF::StatusXML::SUCCESS();
lives_ok { $result = $status_xml->parse( invalid_xml_missing_session_id() ); }
"Calling TransferTool::HSF::StatusXML with invalid XML (Missing SessionID)";
is(
    $result,
    TransferTool::HSF::StatusXML::FAILURE(),
    'Verifying call resulted in TransferTool::HSF::StatusXML::FAILURE()'
);
is_deeply(
    $status_xml->errors(),
    [
        sprintf(
            TransferTool::HSF::StatusXML::ERROR_MISSING_REQUIRED_FIELD(),
            '//Status/@SessionID'
        )
    ],
    'Check error returned.'
);


$result = TransferTool::HSF::StatusXML::FAILURE();
lives_ok { $result = $status_xml->parse( valid_xml() ); }
"Calling TransferTool::HSF::StatusXML with valid XML";
is(
    $result,
    TransferTool::HSF::StatusXML::SUCCESS(),
    'Verifying call resulted in TransferTool::HSF::StatusXML::SUCCESS()'
);
is_deeply( [], $status_xml->errors(), 'Check error returned.' );
is( 673, $status_xml->session_id(),  'Checking session_id is 673' );
is( 163, $status_xml->message_id(),  'Checking message_id is 163' );
is( 201, $status_xml->status_code(), 'Checking status_code is 201' );

sub invalid_xml {
    return
      '<Status SessionID="673" MessageID="163"><StatusCode>201</StatusCode>';
}

sub invalid_xml_missing_status {
    return
'<MissingStatus SessionID="673" MessageID="163"><StatusCode>201</StatusCode></MissingStatus>';
}

sub invalid_xml_missing_status_code {
    return
'<Status SessionID="673" MessageID="163"><StatusCodeX>201</StatusCodeX></Status>';
}

sub invalid_xml_missing_message_id {
    return
'<Status SessionID="673"><StatusCode>201</StatusCode></Status>';
}

sub invalid_xml_missing_session_id {
    return
'<Status MessageID="673"><StatusCode>201</StatusCode></Status>';
}

sub valid_xml {
    return
'<Status SessionID="673" MessageID="163"><StatusCode>201</StatusCode></Status>';
}

