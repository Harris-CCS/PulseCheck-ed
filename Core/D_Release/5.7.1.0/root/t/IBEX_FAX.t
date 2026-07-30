use Test::More 'no_plan';
use Test::Exception;
use TestMethods;

require_ok('lib21.ibx');
use_ok('IBEX::AUTH');
use_ok('IBEX::DB');

my $SITE = 1;
my $DB = IBEX::DB->create();
my $faxroot = $DB->select_row('SELECT faxroot FROM org WHERE site=?', $SITE)->{'faxroot'};

unless($faxroot && -d $faxroot) {
  diag("Valid faxroot not set for site $SITE. Cannot continue.");
  exit;
}

lives_ok(sub {IBEX::FAX::vfx()}, 'vfx() can  be called without parameters');
lives_ok(sub {IBEX::FAX::vfx('test', '127.0.0.1')}, 'vfx() can be called with parameters');
lives_ok(sub {IBEX::FAX::vfx('test', '0.0.0.0')}, 'vfx() can be called with parameters');

lives_ok(sub {IBEX::FAX::vfxstat()}, 'vfxstat() can be called without parameters');
lives_ok(sub {IBEX::FAX::vfxsched()}, 'vfxsched() can be called without parameters');
lives_ok(sub {IBEX::FAX::vfxcancel()}, 'vfxcancel() can be called without parameters');

lives_ok(sub {IBEX::FAX::vfxolog()}, 'vfxolog() can be called without parameters');
my ($ret, $proxyerror) = IBEX::FAX::vfxolog('test', '127.0.0.1', '20120424000000', '20120424235959');
ok(!$ret, 'Got failed response back from vfxolog');
like($proxyerror, qr/UNABLE TO GET REPORT/i, 'Got expected proxy error message');

my ($ret, $proxyerror) = IBEX::FAX::vfxolog('test', '254.254.254.254', '20120424000000', '20120424235959');
ok(!$ret, 'Got failed response back from vfxolog');
like($proxyerror, qr/Connect fail to:/i, 'Got expected proxy error message');

my $user = $DB->select_row('SELECT TOP 1 * FROM drs WHERE site=? AND type=? AND status=?', $SITE, 'A', 'A');
$ENV{'HTTP_COOKIE'} = IBEX::AUTH::setcookie('u', $user->{'num'}, 'Y');
$ENV{'REQUEST_METHOD'} = 'GET';
my ($ret, $proxyerror) = IBEX::FAX::vfxolog('vfxolog', '127.0.0.1', '20120424000000', '20120424235959');
unless(ok(!$proxyerror, 'Did not receive an error from vfxolog')) {
  diag("Error: $proxyerror");
}