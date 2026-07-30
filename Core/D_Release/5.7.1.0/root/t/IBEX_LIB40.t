# Simple tests for old routines kept in lib40, just to make sure the new
# routines can still be accessed through old calls in lib40 for backwards
# compatibility.
#
# R. Rarey 10/05/10

BEGIN {
  *CORE::GLOBAL::exit = sub { };
}

END { cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT}     = sub { exit; };
$SIG{BREAK}   = sub { exit; };
$SIG{TERM}    = sub { exit; };

use Test::More 'no_plan';
use Test::Exception;

use_ok('lib40');
use_ok('IBEX::AUTH');
use_ok('IBEX::DB');
use_ok('Data::Dumper');
use_ok('TestMethods');
use Time::HiRes qw(tv_interval gettimeofday);

use constant DB_TIMEOUT_MINIMUM_SECONDS => 30;

# gettext testing
dies_ok(sub { gettext(); }, "Simple gettext() call dies");
dies_ok(sub { IBEX::STRING_LOCALE::gettext() }, "Fully-qualified gettext() call dies");

# lib40_ibexinit testing
my $IDB = IBEX::DB->create();
my $user = 1;
my $type = 'u';

my $status = $IDB->select_row("SELECT status FROM drs WHERE num=?", $user)->{'status'};
if ($status ne 'A') {
  $IDB->execute("UPDATE drs SET status='A' WHERE num=?", $user);
}

$IDB->execute('DELETE FROM ath WHERE usr=?', $user);
$ENV{'REMOTE_ADDR'} = '127.0.0.1';

my $ath_sql = 'SELECT * FROM ath WHERE usr=?';
my $out = redirect_stdout();
IBEX::AUTH::setcookie($type, $user, 'Y');
my $ath_info = $IDB->select_row($ath_sql, $user);
unless(keys(%{$ath_info})) {
  diag("Ath info not set for user $user. Cannot continue.");
  diag("Output: ${$out}");
  die;
}
$ENV{'HTTP_COOKIE'} = IBEX::AUTH::COOKIE_NAME() . '=' . $type . $ath_info->{'athkey'};

my ($USER, $DB) = lib40_ibexinit('lib40');
is($USER, $ath_info->{'usr'}, "Got expected user number");
isa_ok($DB, 'Win32::ODBC', 'DB handle received from ibexinit');

$out = redirect_stdout();
$USER = lib40_ibexinit('lib40');
unless(is($USER, $ath_info->{'usr'}, "Got expected user number w/out DB handle")) {
  my @ath;
  while(my $res = $IDB->select_rows($ath_sql, $user)) {
    push(@ath, $res);
  }
  diag("User cookie: $ENV{'HTTP_COOKIE'}");
  diag("STDOUT: " . ${$out});
  diag("Current ath table entries for user $user:\n" . Dumper(\@ath));
}

my $dtfl = get_root() . '\\inc\\1\\dtfl.txt';
my $dtfl_backup = $dtfl . '.bak';

rename($dtfl, $dtfl_backup) if -e $dtfl;

# Override get_dsn() to force a failure and test wlr
*IBEX::DB::get_dsn = sub { return (caller())[1] =~ /lib40/? 'this_does_not_exist' : 'ibex' };

# It should take a while for lib40_ibexinit to fail in this case
my $t0 = [gettimeofday];
my (undef, $DB) = lib40_ibexinit('lib40');
cmp_ok(tv_interval($t0, [gettimeofday]), '>=', DB_TIMEOUT_MINIMUM_SECONDS, 'lib40_ibexinit() spent some time on finding a DB handle');

# Just check for a return - there are other tests that test this functionality
foreach my $r (qw(crand dtfl get_root get_user_data multi_part_params interface_params get_params file_params grid_params parse_params)) {
  isnt(&{*{"IBEX::" . 'LIB40::' . $r}}, '', "Got return from IBEX::LIB40::$r");
}

# Test again, simulating a web request, and make sure we get the wlr redirect
my $out = redirect_stdout();
eval {
  my $t0 = [gettimeofday];
  $ENV{'REQUEST_METHOD'} = 'GET';
  my (undef, $DB) = lib40_ibexinit('lib40');
  cmp_ok(tv_interval($t0, [gettimeofday]), '>=', DB_TIMEOUT_MINIMUM_SECONDS, 'lib40_ibexinit() spent some time on finding a DB handle');
};

like(${$out}, qr/ibex00.+t=D/i, "Received wlr redirect for database connection issues");

sub cleanup {
  unlink($dtfl);
  rename($dtfl_backup, $dtfl) if (-e $dtfl_backup);

  if ($ath_info) {
    $IDB->execute("DELETE FROM ath WHERE usr=? AND timestamp=?", $user, $ath_info->{'timestamp'});
  }
  if ($status) {
    $IDB->execute("UPDATE drs SET status=? WHERE num=?", $status, $user);
  }
}