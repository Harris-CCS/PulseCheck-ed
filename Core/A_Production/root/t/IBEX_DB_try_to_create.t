use Test::More tests => 4;
use lib '..';
use_ok('IBEX::DB');

$ENV{"REQUEST_METHOD"} = 'GET';

{
my $db = IBEX::DB->try_to_create();
ok($db, "got normal database connection");
}

my $now = time();
{
my $db = IBEX::DB->try_to_create('garbage_database');
ok(! $db, "returned undef on bad DSN");
ok(time() - $now > 10, "database open retry occurred");
}