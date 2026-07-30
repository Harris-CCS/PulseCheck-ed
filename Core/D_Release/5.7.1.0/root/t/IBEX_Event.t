#################################################################
#                                                               #
#                       IBEX_Event.t                            #
#                                                               #
#   This program uses the Test::More module to test the         #
#   functionality in the IBEX::Event module                     #
#                                                               #
#   The log subroutine will be tested using various values      #
#      for the status and reason parameters.                    #
#                                                               #
#   Program Flow:                                               #
#      Call log subroutine with various parameter values        #
#      Fail on a test when subroutine output and expected       #
#        output do not match.                                   #
#                                                               #
#   J. Hoos        03/30/2009                                   #
#                                                               #
#################################################################

use strict;
use warnings;

use Test::More qw/no_plan/;

use_ok('IBEX::Event');
use_ok('IBEX::Time');
use_ok('TestMethods');

my $db = IBEX::DB->create( );

# Create some variables with which to test the IBEX::Event objects' methods
# Note: give these some reasonable values.  Then try unreasonable values :)
my $site   = 255;
my $user   = $db->select_row("SELECT TOP 1 num FROM drs WHERE site=$site ORDER BY num DESC")->{'num'};
my $ref    = 'IBEX_Event.t';
my $status = 'A';
my $faxjob = 0;
my $faxkey = 0;
my $reason = 'User Login';
my $logdate = IBEX::Time::timestamp();
my $tstmp_no_mins  = substr $logdate, 0, 10;

# And now to test the methods/subroutines.
ok( !defined(IBEX::Event::log( $user, $site, $ref, $status, $faxjob, $faxkey, $reason )),
    'can call log() with status "A"' );

ok(
    $db->select_row("SELECT count(usr) AS 'count' FROM logg WHERE site=$site AND usr=$user AND SUBSTRING(logdate,1,10)='".$tstmp_no_mins."' AND status='".$status."'")->{'count'} == 1,
    'log() inserted record with status of "A"'
);

$status = 'M';
$reason = 'User Logout';
ok( !defined(IBEX::Event::log( $user, $site, $ref, $status, $faxjob, $faxkey, $reason )),
    'can call log() with status "M"' );

ok(
    $db->select_row("SELECT count(usr) AS 'count' FROM logg WHERE site=$site AND usr=$user AND SUBSTRING(logdate,1,10)='".$tstmp_no_mins."' AND status='".$status."'")->{'count'} == 1,
    'log() inserted record with status of "M"'
);
ok( !defined(IBEX::Event::log()), 'can call log() without params' );

$status = 'Q';
$ENV{'REDIRECT_HTTP_REFERER'} = 'localhost';
IBEX::Event::log( $user, $site, $ref, $status, $faxjob, $faxkey, $reason );
my $result = $db->select_row("SELECT * FROM logg WHERE site=$site AND usr=$user AND SUBSTRING(logdate,1,10)='".$tstmp_no_mins."' AND status='".$status."'");
is($result->{'usr'}, $user, 'log() inserted record with status of "Q"');
is($result->{'refer'}, $ENV{'REDIRECT_HTTP_REFERER'}, 'Referer set properly');

$status = 'Y';
$ENV{'REDIRECT_HTTP_REFERER'} = '';
$ENV{'HTTP_REFERER'} = '127.0.0.1';
IBEX::Event::log( $user, $site, $ref, $status, $faxjob, $faxkey, $reason );
$result = $db->select_row("SELECT * FROM logg WHERE site=$site AND usr=$user AND SUBSTRING(logdate,1,10)='".$tstmp_no_mins."' AND status='".$status."'");
is($result->{'usr'}, $user, 'log() inserted record with status of "Y"');
is($result->{'refer'}, $ENV{'HTTP_REFERER'}, 'Referer set properly');

$status = 'Z';
$ENV{'HTTP_REFERER'} = 'THIS IS A REFERER THAT IS MUCH TOO LONG FOR OUR DATABASE TO HANDLE, SO IT SHOULD BE SUBSTRINGED.  THIS IS A REFERER THAT IS MUCH TOO LONG FOR OUR DATABASE TO HANDLE, SO IT SHOULD BE SUBSTRINGED.  THIS IS A REFERER THAT IS MUCH TOO LONG FOR OUR DATABASE TO HANDLE, SO IT SHOULD BE SUBSTRINGED.  THIS IS A REFERER THAT IS MUCH TOO LONG FOR OUR DATABASE TO HANDLE, SO IT SHOULD BE SUBSTRINGED.  THIS IS A REFERER THAT IS MUCH TOO LONG FOR OUR DATABASE TO HANDLE, SO IT SHOULD BE SUBSTRINGED.  ';
IBEX::Event::log( $user, $site, $ref, $status, $faxjob, $faxkey, $reason );
$result = $db->select_row("SELECT * FROM logg WHERE site=$site AND usr=$user AND SUBSTRING(logdate,1,10)='".$tstmp_no_mins."' AND status='".$status."'");
is($result->{'usr'}, $user, 'log() inserted record with status of "Z"');
is($result->{'refer'}, substr($ENV{'HTTP_REFERER'}, 0, 255), 'Referer substringed and set properly');

# clean up after inserts
$db->execute("DELETE FROM logg WHERE site=$site AND SUBSTRING(logdate,1,10)='".$tstmp_no_mins."' AND usr=$user AND ref='".$ref."'");

my $action = 'testing';
my $losecs = 123456789;
my %med_svc_data = (
  'ibex'   => $logdate,
  'losecs' => $losecs,
  'action' => $action,
  'user'   => $user,
  'site'   => $site,
  'type'   => 'medsvc',
);

my %rx_data = %med_svc_data;
$rx_data{'type'} = 'rx';

# med svc check first
if (ok(IBEX::Event::authentication_failure($db, \%med_svc_data), 'Logged a failure')) {
  is($db->select_row('select ibex from auth_failures where losecs = ? and ibex = ? and type = ?', $losecs, $logdate, 'medsvc')->{'ibex'}, $logdate, 'auth_failures table has the entry');
}

if (ok(IBEX::Event::authentication_success($db, \%med_svc_data), 'Cleared a failure')) {
  ok(!$db->select_row('select ibex from auth_failures where losecs = ? and ibex = ? and type = ?', $losecs, $logdate, 'medsvc')->{'ibex'}, 'auth_failures table no longer has the entry');
}

# rx check second
if (ok(IBEX::Event::authentication_failure($db, \%rx_data), 'Logged a rx failure')) {
  is($db->select_row('select ibex from auth_failures where losecs = ? and ibex = ? and type = ?', $losecs, $logdate, 'rx')->{'ibex'}, $logdate, 'auth_failures table has the rx entry');
}

if (ok(IBEX::Event::authentication_success($db, \%rx_data), 'Cleared a rx failure')) {
  ok(!$db->select_row('select ibex from auth_failures where losecs = ? and ibex = ? and type = ?', $losecs, $logdate, 'rx')->{'ibex'}, 'auth_failures table no longer has the rx entry');
}

ok(IBEX::Event::authentication_failure($db, \%med_svc_data), 'Logged another failure');

$med_svc_data{'action'} = 'faker';
if (ok(IBEX::Event::authentication_success($db, \%med_svc_data), 'Cleared a failure')) {
  ok($db->select_row('select ibex from auth_failures where losecs = ? and ibex = ? and type = ?', $losecs, $logdate, 'medsvc')->{'ibex'}, 'auth_failures table still has the entry');
}

my $root = get_root();
my $dtfl = $root . '\\inc\\' . $site . '\\dtfl.txt';
my $dtfl_test_file = $dtfl . '.IBEX_Event.t';
if (-e $dtfl) {
  ok(rename($dtfl, $dtfl_test_file), 'Renamed dtfl');
}

$med_svc_data{'user'} = 'bad';
if (ok(!IBEX::Event::authentication_success($db, \%med_svc_data), 'data that causes invalid sql fails')) {
  ok(-s $dtfl, 'dtfl has an entry after authentication_success failed');
  ok(unlink($dtfl), 'deleted dtfl');
}

$med_svc_data{'action'} = 'testing a really long action name that is too big for the column';
if (ok(!IBEX::Event::authentication_failure($db, \%med_svc_data), 'Invalid data causes a failure')) {
  ok(-s $dtfl, 'dtfl has an entry after authentication_failure failed');
  ok(unlink($dtfl), 'deleted dtfl');
}

if (-e $dtfl_test_file) {
  ok(rename($dtfl_test_file, $dtfl), 'restored original dtfl');
}

$med_svc_data{'user'} = $user;
$med_svc_data{'action'} = $action;
if (ok(IBEX::Event::authentication_success($db, \%med_svc_data), 'Cleared a failure')) {
  ok(!$db->select_row('select ibex from auth_failures where losecs = ? and ibex = ? and type = ?', $losecs, $logdate, 'medsvc')->{'ibex'}, 'auth_failures table no longer has the entry');
}

# clean up after inserts
$db->execute("DELETE FROM auth_failures WHERE site=$site");
