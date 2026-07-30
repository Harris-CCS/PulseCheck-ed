package IOS::ErrorCode;

use strict;
use Exporter qw(import);

our @EXPORT = qw(
    IOSERR_INVALID_ARGUMENT
    IOSERR_WIN32_OLE
    IOSERR_PROVIDER
    IOSERR_SERVICE
    IOSERR_CLIENT
    IOSERR_NETWORK
);

use constant {
    IOSERR_INVALID_ARGUMENT  => 500,
    IOSERR_WIN32_OLE         => 501,
    IOSERR_PROVIDER          => 1000,
    IOSERR_SERVICE           => 1001,
    IOSERR_CLIENT            => 1002,
    IOSERR_NETWORK           => 1003,
};

1;