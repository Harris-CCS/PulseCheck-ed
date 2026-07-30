#!/usr/bin/perl -w
use strict;

use Apache::Test qw(-withtestmore);
use Apache::TestRequest;
use Apache::TestUtil;
use Apache2::Const -compile => qw(HTTP_OK AUTH_REQUIRED HTTP_UNAUTHORIZED);
use MIME::Base64;

plan tests => 7, need_module 'mod_perl';

{
    my $response = GET '/api/test.html';
    ok t_cmp($response->code, Apache2::Const::AUTH_REQUIRED, 'Response is AUTH_REQUIRED(401)');
    
    my $www_authenticate = $response->header( 'WWW-Authenticate' );
    ok ($www_authenticate, 'Response contains WWW-Authenticate header' );
    
    my $realm = get_realm($www_authenticate);
    ok ($www_authenticate, 'WWW-Authenticate header contains Realm' );
    
    my $hash = encode_base64(":password");
    $response = GET '/api/test.html', 'Authorization' => "Basic $hash";
    ok t_cmp($response->code, Apache2::Const::AUTH_REQUIRED, 'Response is AUTH_REQUIRED(401). Unable to Authenticate (username missing)');
    
    $hash = encode_base64("username:");
    $response = GET '/api/test.html', 'Authorization' => "Basic $hash";
    ok t_cmp($response->code, Apache2::Const::AUTH_REQUIRED, 'Response is AUTH_REQUIRED(401). Unable to Authenticate (password missing)');
    
    $hash = encode_base64("username:password");
    $response = GET '/api/test.html', 'Authorization' => "Basic $hash";
    ok t_cmp($response->code, Apache2::Const::AUTH_REQUIRED, 'Response is AUTH_REQUIRED(401). Unable to Authenticate (invalid credentials)');
    
    $hash = encode_base64("ensemble:suspect1");
    $response = GET '/api/test.html', 'Authorization' => "Basic $hash";
    ok t_cmp($response->code, Apache2::Const::HTTP_OK, 'Response is OK (200). Successful Authentication.');

}

sub get_realm {
    my $header = shift;
    
    if ($header =~ /Basic realm="([^\"].*?)"/) {
        return $1;
    }
    return;
}



