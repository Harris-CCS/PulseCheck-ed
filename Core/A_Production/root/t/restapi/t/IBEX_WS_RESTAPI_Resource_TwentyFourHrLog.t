#!/usr/bin/perl

# TODO: Replace duplicate code with subs

use strict;

use Data::Dumper;
use Apache::Test qw(-withtestmore);
use Apache::TestRequest;
use Apache::TestUtil;
use Apache2::Const
  qw(HTTP_OK AUTH_REQUIRED HTTP_UNAUTHORIZED NOT_FOUND HTTP_UNSUPPORTED_MEDIA_TYPE HTTP_METHOD_NOT_ALLOWED HTTP_INTERNAL_SERVER_ERROR HTTP_BAD_REQUEST);
use MIME::Base64;
use XML::Simple;

use TestMethods;

plan tests => 11, need_module 'mod_perl';
{

    my $site          = TestMethods->get_test_site();
    my $fake_patients = [
        {
            'acctnum' => 'ACCT12345',
            'ibex'    => '18710104102544',
            'site'    => $site,
            'medrec'  => 'MR111111',
            'lname'   => 'Harroun',
            'ssn'     => '111456789',
            'fname'   => 'Ray'
        },
        {
            'acctnum' => 'ACCT23456',
            'ibex'    => '18710106001759',
            'site'    => $site,
            'medrec'  => 'MR222222',
            'lname'   => 'Dawson',
            'ssn'     => '222372941',
            'fname'   => 'Joe'
        },
        {
            'acctnum' => 'ACCT34567',
            'ibex'    => '18710101194716',
            'site'    => $site,
            'medrec'  => 'MR333333',
            'lname'   => 'Goux',
            'ssn'     => '333382011',
            'fname'   => 'Jules'
        },
        {
            'acctnum' => 'ACCT45678',
            'ibex'    => '18710110073512',
            'site'    => $site,
            'medrec'  => 'MR444444',
            'lname'   => 'Thomas',
            'ssn'     => '444456789',
            'fname'   => 'Rene'
        },
        {
            'ibex'    => '18701231131313',
            'acctnum' => 'ACCT56789',
            'site'    => $site,
            'medrec'  => 'MR555555',
            'lname'   => 'DePalma',
            'ssn'     => '555456789',
            'fname'   => 'Ralph'
        },
    ];

    foreach my $fake ( @{$fake_patients} ) {
        my $patient = get_test_patient( $fake, 1 );
    }

    # Requests to Restful service
    my $request1 = ('/18701201000000/18710131235959');
    my $request2 = ('/18710101000000/18710131235959');
    my $request3 = ('/18701231000000/18710106235959');
    my $request4 = ('/18710201000000/18711231235959');
    my $request5 = ('/18710131235959/18701201000000');

    my $hash = encode_base64("ensemble:suspect1");

    # Test 1
    use_ok('IBEX::WS::RESTAPI::Resource::TwentyFourHrLog');

    # REQUEST 1 - Return all fake_patients
    my @response1 = ();
    my %response_hash1;

    my $response1 = GET "api/logfiles/twentyfourhrlog$request1",
      'Authorization' => "Basic $hash",
      'Accept'        => 'application/xml';

    # Test 2
    ok t_cmp( $response1->code, Apache2::Const::HTTP_OK,
        'Response is (OK). XML text is returned' );

    # Test 3
    confirm_results( $response1->content(), request1_expected_results($site),
        $request1 );

    # REQUEST 2 - Return all but Ralph DePalma

    my @response2 = ();
    my %response_hash2;

    my $response2 = GET "api/logfiles/twentyfourhrlog$request2",
      'Authorization' => "Basic $hash",
      'Accept'        => 'application/xml';

    # Test 4
    ok t_cmp( $response2->code, Apache2::Const::HTTP_OK,
        'Response is (OK). XML text is returned' );

    # Test 5
    confirm_results( $response2->content(), request2_expected_results($site),
        $request2 );

    # REQUEST 3 - Return all but Rene Thomas

    my @response3 = ();
    my %response_hash3;

    my $response3 = GET "api/logfiles/twentyfourhrlog$request3",
      'Authorization' => "Basic $hash",
      'Accept'        => 'application/xml';

    # Test 6
    ok t_cmp( $response3->code, Apache2::Const::HTTP_OK,
        'Response is (OK). XML text is returned' );

    # Test 7
    confirm_results( $response3->content(), request3_expected_results($site),
        $request3 );

    # REQUEST 4 - Start Date < End Date but no records match; return nothing

    my @response4 = ();
    my %response_hash4;

    my $response4 = GET "api/logfiles/twentyfourhrlog$request4",
      'Authorization' => "Basic $hash",
      'Accept'        => 'application/xml';

    # Test 8
    ok t_cmp( $response4->code, Apache2::Const::HTTP_OK,
        'Response is (OK). XML text is returned' );

    # Test 9
    confirm_results( $response4->content(), request4_expected_results($site),
        $request4 );

    # REQUEST 5 - Start Date > End Date; return HTTP Bad Request

    my @response5 = ();
    my %response_hash5;

    my $response5 = GET "api/logfiles/twentyfourhrlog$request5",
      'Authorization' => "Basic $hash",
      'Accept'        => 'application/xml';

    # Test 10
    ok t_cmp(
        $response5->code,
        Apache2::Const::HTTP_BAD_REQUEST,
        'Response is (BAD_REQUEST) as expected'
    );
}

#
# confirm_results - see if data returned from REST call is what we expect
#
# Arguments:
#   0: hash reference to REST call results
#   1: hash reference to expected results
#   2: string to describe test result
#
sub confirm_results {
    my $content          = shift;
    my $expected_results = shift;
    my $request          = shift;

    my $xs             = new XML::Simple();
    my $actual_results = $xs->XMLin($content);

    is_deeply( $expected_results, $actual_results,
        "Returned expected XML values for $request" );
}

sub request1_expected_results {
    my $site = shift;
    
    return {
        'Patient' => [
            {
                'AcctNum'   => 'ACCT56789',
                'IBEX'      => '18701231131313',
                'FirstName' => 'Ralph',
                'SSN'       => '555456789',
                'SiteID'    => $site,
                'Medrec'    => 'MR555555',
                'LastName'  => 'DePalma'
            },
            {
                'AcctNum'   => 'ACCT34567',
                'IBEX'      => '18710101194716',
                'FirstName' => 'Jules',
                'SSN'       => '333382011',
                'SiteID'    => $site,
                'Medrec'    => 'MR333333',
                'LastName'  => 'Goux'
            },
            {
                'AcctNum'   => 'ACCT12345',
                'IBEX'      => '18710104102544',
                'FirstName' => 'Ray',
                'SSN'       => '111456789',
                'SiteID'    => $site,
                'Medrec'    => 'MR111111',
                'LastName'  => 'Harroun'
            },
            {
                'AcctNum'   => 'ACCT23456',
                'IBEX'      => '18710106001759',
                'FirstName' => 'Joe',
                'SSN'       => '222372941',
                'SiteID'    => $site,
                'Medrec'    => 'MR222222',
                'LastName'  => 'Dawson'
            },
            {
                'AcctNum'   => 'ACCT45678',
                'IBEX'      => '18710110073512',
                'FirstName' => 'Rene',
                'SSN'       => '444456789',
                'SiteID'    => $site,
                'Medrec'    => 'MR444444',
                'LastName'  => 'Thomas'
            }
        ]
    };
}

sub request2_expected_results {
    my $site = shift;
    
    return {
        'Patient' => [
            {
                'AcctNum'   => 'ACCT34567',
                'IBEX'      => '18710101194716',
                'FirstName' => 'Jules',
                'SiteID'    => $site,
                'SSN'       => '333382011',
                'Medrec'    => 'MR333333',
                'LastName'  => 'Goux'
            },
            {
                'AcctNum'   => 'ACCT12345',
                'IBEX'      => '18710104102544',
                'FirstName' => 'Ray',
                'SiteID'    => $site,
                'SSN'       => '111456789',
                'Medrec'    => 'MR111111',
                'LastName'  => 'Harroun'
            },
            {
                'AcctNum'   => 'ACCT23456',
                'IBEX'      => '18710106001759',
                'FirstName' => 'Joe',
                'SiteID'    => $site,
                'SSN'       => '222372941',
                'Medrec'    => 'MR222222',
                'LastName'  => 'Dawson'
            },
            {
                'AcctNum'   => 'ACCT45678',
                'IBEX'      => '18710110073512',
                'FirstName' => 'Rene',
                'SiteID'    => $site,
                'SSN'       => '444456789',
                'Medrec'    => 'MR444444',
                'LastName'  => 'Thomas'
            }
        ]
    };
}

sub request3_expected_results {
    my $site = shift;
    
    return {
        'Patient' => [
            {
                'AcctNum'   => 'ACCT56789',
                'IBEX'      => '18701231131313',
                'FirstName' => 'Ralph',
                'SiteID'    => $site,
                'SSN'       => '555456789',
                'Medrec'    => 'MR555555',
                'LastName'  => 'DePalma'
            },
            {
                'AcctNum'   => 'ACCT34567',
                'IBEX'      => '18710101194716',
                'FirstName' => 'Jules',
                'SiteID'    => $site,
                'SSN'       => '333382011',
                'Medrec'    => 'MR333333',
                'LastName'  => 'Goux'
            },
            {
                'AcctNum'   => 'ACCT12345',
                'IBEX'      => '18710104102544',
                'FirstName' => 'Ray',
                'SiteID'    => $site,
                'SSN'       => '111456789',
                'Medrec'    => 'MR111111',
                'LastName'  => 'Harroun'
            },
            {
                'AcctNum'   => 'ACCT23456',
                'IBEX'      => '18710106001759',
                'FirstName' => 'Joe',
                'SiteID'    => $site,
                'SSN'       => '222372941',
                'Medrec'    => 'MR222222',
                'LastName'  => 'Dawson'
            }
        ]
    };
}

sub request4_expected_results {
    my $site = shift;
    
    return {}

}
