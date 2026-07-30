#does a bad SQL statement hang IBEX::DB::select_rows in an endless loop?
#I am seeing strange behavior here though, it seems that at times DBI->prepare() will return a statement handle even if the SQL statement is bogus
#Of course, the statement handle won't execute or fetch, but still strange.

use Test::More tests => 7;
use_ok('IBEX::DB');

my @bad_sql = ('SELECT num,init FROM drs WHERE site= AND num IN()','jjjjjjj');
my $db;
my $count=0;

foreach my $bad_sql (@bad_sql){
	ok(1,"SQL statement: $bad_sql");
	$db = IBEX::DB->allocate(IBEX::DB::opendb_DBI());
	ok($db,'got DBI database connection');
	$count=0;
	while(my $res = $db->select_rows($bad_sql)){
		if($count++ > 1){ last; }
	}
	ok($count == 0, "DBI a bad SQL statement in a while loop quits and does not stick in endless loop");
}