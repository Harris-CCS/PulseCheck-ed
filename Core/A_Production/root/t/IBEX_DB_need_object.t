use Test::More tests=>5;
use lib('..');

use_ok('IBEX::DB');

my $db;
eval{
	$db = IBEX::DB::allocate();
};
ok($@ && ! $db, "call allocate not like an object... failed correctly");
eval{
	$db = IBEX::DB::allocate(undef,'multum');
};
ok($@ && ! $db, "call allocate not like an object with paramters... failed correctly");
eval{
	$db = IBEX::DB::create();
};
ok($@ && ! $db, "call create not like an object... failed correctly");
eval{
	$db = IBEX::DB::create('multum');
};
ok($@ && ! $db, "call create not like an object with paramters... failed correctly");