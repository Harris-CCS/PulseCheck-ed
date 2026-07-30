####################################################################
#                                                                  #
#                            lib49.t                               #
#                                                                  #
#   This program uses the Test::More module to test the            #
#   functionality of lib49, which is used to create ordering       #
#   only physicians.                                               #
#                                                                  #
#   R. Rarey  07/24/2007                                           #
#                                                                  #
####################################################################


*CORE::GLOBAL::exit = sub { $exitcount++; };

use strict;
use Test::More 'no_plan';
use_ok('IBEX::AUTH');
use_ok('IBEX::DB');
use_ok('IBEX::Time');
use_ok('TestMethods');

require_ok('lib49.ibx');

my $SITE = 255;
my $USER = 1;
my $hospid = 'L49T';

our $exitcount;
$IBEX::AUTH::USER_SITE = $SITE;

# Get the 'ROOT' information from the database
my $DB = IBEX::DB->create();
ok($DB,"got database");

our $ROOT = get_root();
ok($ROOT,'$ROOT has value');
ok(-e $ROOT, '$ROOT exists');
ok(chdir(get_root_root()), "chdir to '..'");

$ENV{'HTTP_REFERER'} = "http://localhost/t";

my $DTFL = $ROOT . 'inc' . $SITE . '\\dtfl.txt';
my $DTFL_BAK = $DTFL . IBEX::Time::timestamp();

if (-s $DTFL) {
  ok(move($DTFL, $DTFL_BAK), "Moved existing dtfl file to temp dtfl file");
}

my $select_sql = "SELECT * FROM drs WHERE site=? AND init=?";
my $res = $DB->select_row($select_sql, $SITE, $hospid);
if (!$res->{'num'}) {
  my %user_data = %{$DB->select_row("SELECT * FROM drs WHERE site=? AND status=? and type=?", 1, 'A', 'D')};
  delete $user_data{'num'};
  $user_data{'site'} = 255;
  $user_data{'last'} = 'Test';
  $user_data{'first'} = 'Lib49';
  $user_data{'init'}  = $hospid;
  $user_data{'loginid'} = 'Lib49';
  $user_data{'hospid'} = $hospid;
  $DB->execute( "INSERT INTO drs (".join ( ',', keys %user_data ).") VALUES ('".join ( "','", values %user_data )."')" );
  $res = $DB->select_row($select_sql, $SITE, $hospid);
}

my %lib49hash = %{$res};
my $original_hospid = $lib49hash{'hospid'};
$DB->execute("UPDATE drs SET ordonly=? WHERE hospid=? AND site=?", '', $original_hospid, $SITE);

# Make sure it exits on empty hospid
$lib49hash{'hospid'} = "";
my $ret = lib49_CreateOrdOnly(\%lib49hash,$SITE,$USER,$ROOT);
ok($exitcount == 1, "Exited because hospital id is blank");

# Test single hospital id match being updated to ordering-only
@IBEX::LIB49::ED_MESSAGES = ();
$lib49hash{'hospid'} = $original_hospid;
$ret = lib49_CreateOrdOnly(\%lib49hash,$SITE,$USER,$ROOT);
ok($ret, "Successful return when single hospital id exists");
my $ordonly = $DB->select_row("SELECT ordonly FROM drs WHERE hospid=? AND site=?", $original_hospid, $SITE)->{'ordonly'};
is($ordonly, 'Y', "Single hospital ID match updated to ordering-only");

my %hcopy = %lib49hash;
$hcopy{'init'} = 'L49U';
$hcopy{'loginid'} = 'Lib492';
delete $hcopy{num};
$DB->execute( "INSERT INTO drs (".join ( ',', keys %hcopy ).") VALUES ('".join ( "','", values %hcopy )."')" );

# Make sure it throws an error on repeated hospital id
@IBEX::LIB49::ED_MESSAGES = ();
$lib49hash{'hospid'} = $original_hospid;
$ret = lib49_CreateOrdOnly(\%lib49hash,$SITE,$USER,$ROOT);
ok(!$ret, "Error thrown because of repeated hospital id");
my $out = redirect_stdout();
my $message = "That hospital id is used multiple times.  Please select a new one";
unless ($ret) {
  lib49err($USER,$SITE);
  ok(${$out} =~ /\S/, "Error message was thrown when hospital id was repeated");
  my @lines = split(/\n/, ${$out});
  unless (ok((grep{$_ =~ /$message/} @lines), "Error message seems correct")) {
    diag("Error message test assumes that it can find '$message' somewhere in the output");
  }
}

# Test error return again, without HTTP_REFERER
delete $ENV{'HTTP_REFERER'};
@IBEX::LIB49::ED_MESSAGES = ();
$lib49hash{'hospid'} = $original_hospid;
$ret = lib49_CreateOrdOnly(\%lib49hash,$SITE,$USER,$ROOT);
ok(!$ret, "Error thrown because of repeated hospital id");
unless ($ret) {
  my $ret = lib49err($USER, $SITE);
  like($ret, qr/\Q$message/, "Error message was returned when hospital id was repeated");
}

# Now make sure the insert actually works
@IBEX::LIB49::ED_MESSAGES = ();
$lib49hash{'hospid'} = "ZAZAZAZAZAZAZAZAZA";
$ret = lib49_CreateOrdOnly(\%lib49hash,$SITE,$USER,$ROOT);
ok($ret, "Insert worked");

unlink $DTFL;
@IBEX::LIB49::ED_MESSAGES = ();
{
  local *IBEX::_smart_error::num = sub {
    return 1000;
  };
  my $DB = IBEX::DB->create();
  local *IBEX::DB::allocate = sub {
    return $DB;
  };
  
  $lib49hash{'hospid'} = reverse($lib49hash{'hospid'});
  $ret = lib49_CreateOrdOnly(\%lib49hash,$SITE,$USER,$ROOT);
  ok(!$ret, "Insert failed");
  ok(@IBEX::LIB49::ED_MESSAGES, 'Error message set');
}

unlink $DTFL;
if (-s $DTFL_BAK) {
  ok(move($DTFL_BAK, $DTFL), "Moved temp dtfl file back to original dtfl location");
}
$DB->execute("DELETE FROM drs WHERE site=$SITE AND (loginid like 'Lib49%' OR loginid like 'ordonly-%')");
