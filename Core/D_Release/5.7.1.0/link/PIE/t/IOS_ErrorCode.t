############################################################################
## TEST FIXTURE IOS_ErrorCode.t
## - a black box test fixture for IOS::ErrorCode
############################################################################
use strict; 
use warnings;

use Test::More tests => 7;
use Test::Exception;

require_ok('IOS::ErrorCode');

use IOS::ErrorCode;

ok (IOSERR_INVALID_ARGUMENT == 500, 'IOSERR_INVALID_ARGUMENT');
ok (IOSERR_WIN32_OLE == 501, 'IOSERR_WIN32_OLE');
ok (IOSERR_PROVIDER == 1000, 'IOSERR_PROVIDER');
ok (IOSERR_SERVICE == 1001, 'IOSERR_SERVICE');
ok (IOSERR_CLIENT == 1002, 'IOSERR_CLIENT');
ok (IOSERR_NETWORK == 1003, 'IOSERR_NETWORK');
