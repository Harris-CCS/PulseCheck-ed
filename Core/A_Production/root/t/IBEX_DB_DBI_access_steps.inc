# Common test steps used to test the ODBC and DBIODBC modules

use Test::More  tests => 12;
use_ok('IBEX::DB');


my $DBI_db = IBEX::DB::opendb_DBI('ibex');

ok ( $DBI_db, "DBI handle created" );

ok ( IBEX::DB::is_DBI($DBI_db), "Proper identification of a DBI handle" );
ok ( ! IBEX::DB::is_DBI(undef), "Proper identification of an empty handle" );

my $cmd = "SELECT count(site) as cnt FROM org";
ok ( exists IBEX::DB::select_row($DBI_db,$cmd)->{'cnt'}, "DBI select" );
ok ( exists IBEX::DB::select_row(undef,$cmd)->{'cnt'}, "CACHED $DB select" );
ok ( ! IBEX::DB::select_row(1,$cmd), "No-DB select" );

$cmd = "INSERT INTO idx (site,name,status,id,type) VALUES (255,'xxxx','Y','XX','AA')";
$cmd1 = "DELETE FROM idx WHERE site=255";
ok ( IBEX::DB::execute($DBI_db,$cmd), "DBI execute/insert" );
ok ( IBEX::DB::execute($DBI_db,$cmd1), "DBI execute/delete" );
ok ( IBEX::DB::execute(undef,$cmd), "CACHED $DB execute/insert" ); 
ok ( ! IBEX::DB::execute(1,$cmd), "No-DB execute/insert" );

ok ( IBEX::DB::close($DBI_db), "DBI close" );