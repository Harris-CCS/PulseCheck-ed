############################################################################
## TEST FIXTURE IOS_Exception.t
## - a black box test fixture for IOS::Exception
############################################################################
use strict; 
use warnings;

use Test::More tests => 16;
use Test::Exception;

use IOS::ErrorCode;
use_ok('IOS::Exception');

my $error_code = IOSERR_INVALID_ARGUMENT;
my $error_message = 'A bad message';
my $error_details = 'Error details';
my $stacktrace = 'a()->b()->c()';

my $exception = IOS::Exception->new();
isa_ok($exception, 'IOS::Exception');
ok ($exception->set_error_code($error_code), 'set error code');
ok ($exception->error_code() == $error_code, 'get error code');
ok ($exception->set_error_message($error_message), 'set error message');
ok ($exception->error_message() eq $error_message, 'get error message');
ok ($exception->set_error_details($error_details), 'set error details ');
ok ($exception->error_details() eq $error_details, 'get error details');
ok ($exception->set_stacktrace($stacktrace), 'set stacktrace');
ok ($exception->stacktrace() eq $stacktrace, 'get stacktrace');

my $exception2 = IOS::Exception->new($error_code, $error_message, $error_details, $stacktrace);
isa_ok($exception2, 'IOS::Exception');
ok ($exception2->error_code() == $error_code, 'error code set in constructor');
ok ($exception2->error_message() eq $error_message, 'error message set in constructor');
ok ($exception2->error_details() eq $error_details, 'error details set in constructor');
ok ($exception2->stacktrace() eq $stacktrace, 'stacktrace set in constructor');

ok("$exception2" eq sprintf ("%d: %s\n", $error_code, $error_message), 'operator == overload test');
