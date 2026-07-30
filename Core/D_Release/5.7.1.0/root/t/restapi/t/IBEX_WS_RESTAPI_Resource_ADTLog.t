#!/usr/bin/perl

# TODO: Replace duplicate code with subs

use strict;

use Data::Dumper;
use Apache::Test qw(-withtestmore);
use Apache::TestRequest;
use Apache::TestUtil;
use Apache2::Const qw(HTTP_OK AUTH_REQUIRED HTTP_UNAUTHORIZED NOT_FOUND HTTP_UNSUPPORTED_MEDIA_TYPE HTTP_METHOD_NOT_ALLOWED HTTP_INTERNAL_SERVER_ERROR HTTP_BAD_REQUEST);
use MIME::Base64;
use DBI;
use XML::Simple;
use CGI;
use TestMethods;
use XML::Simple; 


my $start_date = '20130801000000';
my $end_date = '20131201235959';

my $sql1 = "SELECT site, raw_message
            FROM pie_hl7_log
            WHERE received_datetime > $start_date 
            AND received_datetime < $end_date 
            AND site > 0 
            AND message_event IN ( 'A08', 'A04' )";

my $dbh = IBEX::DB->allocate( undef, 'touchpoint' );

my %db_results1;

my $db_count1 = 0;

while ( my $row1 = $dbh->select_rows( $sql1 ) ){

   my $unescape1 = CGI::unescape( $row1->{ 'raw_message' } );
   my $base64_encoded1 = encode_base64( $unescape1 );

   $db_results1{ $base64_encoded1 } = 1;
   $db_count1++;
}

my $sql2 = "SELECT site, raw_message
            FROM pie_hl7_log
            WHERE received_datetime > $start_date 
            AND received_datetime < $end_date
            AND site > 0 
            AND message_event = 'A04'";

my %db_results2;

my $db_count2 = 0;

while ( my $row2 = $dbh->select_rows( $sql2 ) ){

   my $unescape2 = CGI::unescape( $row2->{ 'raw_message' } );
   my $base64_encoded2 = encode_base64( $unescape2 );

   $db_results2{ $base64_encoded2 } = 1;
   $db_count2++;
}

my $db_result_num2 = keys %db_results2;

my $sql3 = "SELECT site, raw_message
            FROM pie_hl7_log
            WHERE received_datetime > $start_date
            AND received_datetime < $end_date 
            AND site > 0 
            AND message_event = 'A08'";

my %db_results3;

my $db_count3 = 0;

while ( my $row3 = $dbh->select_rows( $sql3 ) ){

   my $unescape3 = CGI::unescape( $row3->{ 'raw_message' } );
   my $base64_encoded3 = encode_base64( $unescape3 );

   $db_results3{ $base64_encoded3 } = 1;
   $db_count3++;
}


$dbh->close;


# Requests to Restful service
my $request1 = ('msgtypes=A04&msgtypes=A08'); 
my $request2 = ('msgtypes=A04'); 
my $request3 = ('msgtypes=A08'); 

my $hash = encode_base64("ensemble:suspect1");

plan tests => 10, need_module 'mod_perl';
{

    use_ok('IBEX::WS::RESTAPI::Resource::ADTLog');

    # REQUEST 1

    my @response1 = ();
    my %response_hash1;

    my $response1 = GET "api/logfiles/adtlog/$start_date/$end_date?$request1",
    'Authorization' => "Basic $hash",
    'Accept'        => 'application/xml';

    ok t_cmp( $response1->code, Apache2::Const::HTTP_OK, 'Response is (OK). xml text is returned (A04,A08)' );

    my $xml_content1 = XMLin( $response1->content() );

    my $response_count1 = @{ $xml_content1->{'Message'} };

    my $status1 = 0;

    foreach my $element1 ( @{ $xml_content1->{'Message'} } ){

        $response_hash1{ $element1->{'content'} } = 1;
    }

    ok t_cmp( $response_count1, $db_count1, 'Amount of DB results equals Restful service results (A04,A08)' );

    foreach my $element1 (keys %db_results1){

        if(! defined $response_hash1{$element1}){

            $status1++;
        }
    }

    ok t_cmp( $status1, 0, 'HL7 messages match (A04,A08)' );

    # REQUEST 2

    my @response2 = ();
    my %response_hash2;

    my $response2 = GET "api/logfiles/adtlog/$start_date/$end_date?$request2",
    'Authorization' => "Basic $hash",
    'Accept'        => 'application/xml';

    ok t_cmp( $response2->code, Apache2::Const::HTTP_OK, 'Response is (OK). xml is returned (A04)' );

    my $xml_content2 = XMLin( $response2->content() );

    my $response_count2 = @{ $xml_content2->{'Message'} };

    my $status2 = 0;

    foreach my $element2 ( @{ $xml_content2->{'Message'} } ){
      
        $response_hash2{ $element2->{'content'} } = 1;
    }

    ok t_cmp( $response_count2, $db_count2, 'Amount of DB results equals Restful service results (A04)');

    foreach my $element2 (keys %db_results2){

        if(! defined $response_hash2{$element2}){

            $status2++;
        }
    }

    ok t_cmp( $status2, 0, 'HL7 messages match' );

    # REQUEST 3

    my @response3 = ();
    my %response_hash3;

    my $response3 = GET "api/logfiles/adtlog/$start_date/$end_date?$request3",
    'Authorization' => "Basic $hash",
    'Accept'        => 'application/xml';

    ok t_cmp( $response3->code, Apache2::Const::HTTP_OK, 'Response is (OK). xml is returned (A08)' );

    my $xml_content3 = XMLin( $response3->content() );

    my $response_count3 = @{ $xml_content3->{'Message'} };

    my $status3 = 0;

    foreach my $element3 ( @{ $xml_content3->{'Message'} } ){
    
        $response_hash3{ $element3->{'content'} } = 1; 
    }

    ok t_cmp( $response_count3, $db_count3, 'Amount of DB results equals Restful service results (A08)' );

    my $status3 = 0;
    my $response_count3 = 0;

    foreach my $element3 (keys %db_results3){
       
        if(! defined $response_hash3{$element3}){

            $status3++;
        }
    }

    ok t_cmp( $status3, 0, 'HL7 messages match (A08)' );

}

