## NAME
##     MIME::Base64 - Encoding and decoding of base64 strings
## DESCRIPTION
##     This module provides functions to encode and decode strings into and
##     from the base64 encoding specified in RFC 2045 - *MIME (Multipurpose
##     Internet Mail Extensions)*. The base64 encoding is designed to represent
##     arbitrary sequences of octets in a form that need not be humanly
##     readable. A 65-character subset ([A-Za-z0-9+/=]) of US-ASCII is used,
##     enabling 6 bits to be represented per printable character.
## 
##
##---------------------------------------------------------------------------##
##
##  This program will run 4 tests.  It will take a string value "hello picis"
##  and encrypt this value with the encode class and then check to make sure
##  it is encrypted and then decrypt the value.
##
##
## MIME::Base64 Module Test CPAN
## Written by: Brad Harum
##
##


use Test::Simple tests => 4;
use MIME::Base64 ();

my $value = "hello picis";

ok($encoded = MIME::Base64::encode($value),'ENCODE STRING Value-> hello picis');
ok($encoded ne 'hello picis',"ENCODED STRING $encoded");
ok($decoded = MIME::Base64::decode($encoded),'DECODE STRING');
ok($decoded eq 'hello picis',"DECODE STRING Value -> $decoded");
