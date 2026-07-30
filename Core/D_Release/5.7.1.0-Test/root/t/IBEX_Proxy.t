# Automated tests for IBEX::Proxy
#
# J. Toth 2/5/2010

BEGIN {
  *CORE::GLOBAL::exit = sub {
    if((caller())[1] eq $0) {
      exit;
    } else {
      die;
    }
  };
}

use strict;
use Test::More 'no_plan';
use_ok('IBEX::Proxy');
use_ok('TestMethods');

if ($ENV{'IBEX_INTERFACE'}) {
  diag("Cannot test on a non-standalone server");
  exit;
}

ok ( ! IBEX::Proxy::execute ( 't\IBEX_Proxy.ibx', 'Proxy Test' ), 'Proxy returns 0' );

$ENV{'IBEX_INTERFACE'} = '127.0.0.0';
my $ERR;
eval { $ERR = IBEX::Proxy::execute ( 't\IBEX_Proxy.ibx', 'Proxy Test' ); };
ok ( $ERR eq "Connect for Proxy Test Server @ '$ENV{'IBEX_INTERFACE'}' failed<BR>", 'Proxy returns Connect Failure' );

#
$ENV{'IBEX_INTERFACE'} = '127.0.0.1';
my $out = redirect_stdout();
my $ERR;
eval { $ERR = IBEX::Proxy::execute ( 't\IBEX_Proxy.ibx', 'Proxy Test' ); };
ok ( ! $ERR, "no error returned" );
like(${$out}, qr/on Interface server/, 'Output looks correct');
