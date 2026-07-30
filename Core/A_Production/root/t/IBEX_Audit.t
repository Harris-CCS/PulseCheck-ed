#################################################################
#                                                               #
#                       IBEX_Audit.t                            #
#                                                               #
#   This program uses the Test::More module to test the         #
#   functionality in the IBEX::Audit module                     #
#                                                               #
#   The audit subroutine will be tested using various values    #
#      for the force and parms parameters.                      #
#                                                               #
#   Program Flow:                                               #
#      Call audit subroutine with various parameter values      #
#      Fail on a test when subroutine output and expected       #
#        output do not match.                                   #
#                                                               #
#   J. Hoos        03/30/2009                                   #
#                                                               #
#################################################################

use strict;
use warnings;

use Test::More qw/no_plan/;

use lib '..';

BEGIN { use_ok('IBEX::Audit'); }
BEGIN { use_ok('IBEX::Time'); }

my $db = IBEX::DB->create( );
my $maxnum = $db->select_row("SELECT TOP 1 num FROM aud ORDER BY num DESC")->{'num'};

# Create some variables with which to test the IBEX::Audit objects' methods
# Note: give these some reasonable values.  Then try unreasonable values :)
my $site  = 255;
my $date  = IBEX::Time::timestamp();;
my $user  = $db->select_row("SELECT TOP 1 num FROM drs ORDER BY num DESC")->{'num'};
my $addr  = '192.168.224.7';
my $prog  = 'Audit.t';
my $key   = $site;
my $parms = 'password=AABBCCDDEEFFG|name=CPK';
my $force = '';

# And now to test the methods/subroutines.
ok(
    !defined(IBEX::Audit::audit( $db, $site, $date, $user, $addr, $prog, $key, $parms, $force )),
    'audit() without force value returns no value first time'
);

ok(
    $db->select_row("SELECT count(num) AS 'count' FROM aud WHERE site=$site AND dte='0' AND num>$maxnum AND prog='".$prog."'")->{'count'} == 1,
    'audit() inserted record with dte of 0 first time'
);

$force = 'password=AABBCCDDEEFFG|name=CPK';
ok(
    !defined(IBEX::Audit::audit( $db, $site, $date, $user, $addr, $prog, $key, $parms, $force )),
    'audit() with parms equal to force returns no value'
);

$force = 'name=BNP';
ok(
    IBEX::Audit::audit( $db, $site, $date, $user, $addr, $prog, $key, $parms, $force ),
    'audit() with different force value inserts new record'
);

ok(
    $db->select_row("SELECT count(num) AS 'count' FROM aud WHERE site=$site AND dte='".$date."' AND num>$maxnum AND prog='".$prog."' AND parms='name=CPK'")->{'count'} == 1,
    'audit() properly inserted the new record'
);

$parms = 'opts184=Y';
ok(
    IBEX::Audit::audit( $db, $site, $date, $user, $addr, $prog, $key, $parms, $force ),
    'audit() with different parms value inserts record'
);

ok(
    $db->select_row("SELECT count(num) AS 'count' FROM aud WHERE site=$site AND dte='".$date."' AND num>$maxnum AND prog='".$prog."' AND parms='".$parms."'")->{'count'} == 1,
    'audit() properly inserted the new record'
);

ok( !defined(IBEX::Audit::audit()), 'audit() without arguments returns no value' );

# clean up after insert(s)
$db->execute("DELETE FROM aud WHERE num > $maxnum AND site=$site AND prog='".$prog."' AND usr=$user");
