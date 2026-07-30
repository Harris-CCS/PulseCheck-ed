## cookie test program - cookie_sets_parse.t
##
## Written by: Brad Harum
##
## Will test setting cookies, checking ATH table in DB.  Will also test the
## setting over HTTP protocol
##

use Test::More 'no_plan';

use strict;
use_ok('IBEX::AUTH');
use_ok('IBEX::DB');
use_ok('LWP');
use_ok('LWP::UserAgent');
use_ok('HTTP::Cookies');

my $user = 9999;
my $type = 'u';
my $db   = IBEX::DB::opendb_DBI();

_clean_ath($user);

my ($cookie, $glhawk) = IBEX::AUTH::setcookie($type, $user, 'Y');

ok($cookie, "Success cookie retrieved for type: $type");
my $athkey = _get_athkey($user);
ok($athkey,  "Cookie value set in ath for $user type: $type");
my ($name, $value) = split(/=/, $cookie, 2);
ok(length($value) == 33, "Cookie data length correct");
ok(substr($value, 0, 1) eq $type, "Cookie type correct type:$type");

_clean_ath($user);

$type = 'c';
my ($cookie, $glhawk) = IBEX::AUTH::setcookie($type, $user, 'Y');
my $athkey = _get_athkey($user);
ok($athkey, "Cookie value set in ath for $user type: $type");
my ($name, $value) = split(/=/, $cookie, 2);
ok(substr($value, 0, 1) eq $type, "Cookie type correct type:$type");

_clean_ath($user);

$ENV{'HTTP_COOKIE'} = 'default_site=1';

ok(! scalar(IBEX::AUTH::cookietype()), "Successful wantarray() returned scalar");

$ENV{'HTTP_COOKIE'} .= ';seedG77a=uc4e6fd2eeb2a5aa2017a183ff638e50c';
ok(scalar(IBEX::AUTH::cookietype()), "Success wantarray() returned list");

$ENV{'REMOTE_ADDR'} = '192.168.224.7';

my $host = '127.0.0.1' || '192.168.224.7';

_clean_ath($user);

my $file = '.\\cookies.txt';
my $ua   = LWP::UserAgent->new;
$ua->cookie_jar(HTTP::Cookies->new(file => $file, autosave => 1, ignore_discard => 1));
my $res = $ua->request(HTTP::Request->new(GET => "http://$host/ibex23.mpex?n=1"));

if (ok($res->status_line == 200, "Got a valid response from the web server")) {
  like($res->header('Set-Cookie'), qr/default_site/, "Default cookie retrieved over HTTP");
} else {
  diag("Did not receive a valid response from the web server");
}

$ua = undef;
ok(unlink($file), "Removed cookie file");;
_clean_ath($user);

sub _clean_ath {
	my ($user) = @_;
	my $sqlclean = 'delete from ath where usr = '.$user;
	my $sth = $db->prepare($sqlclean);
	$sth->execute();
	$sth->finish();
}

sub _get_athkey {
	my ($user) = @_;
	my $sql    = 'select athkey from ath where usr ='.$user;
	my $rowref = $db->selectrow_hashref($sql);
	return $rowref->{'athkey'};
}
