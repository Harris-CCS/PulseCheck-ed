#a call to IBEX::DB::select_row SHOULD return a hashref even if the SQL fails

use Test::More tests => 3;

use lib('..');

use_ok('IBEX::DB');

{
my $dbi = IBEX::DB->allocate(IBEX::DB::opendb_DBI());
my $res = $dbi->select_row('select garbage from thing');
ok(ref($res) eq 'HASH', "DBI IBEX::DB::select_row returns hash reference on bad SQL 1");
$res = $dbi->select_row('select * from org where site=');
ok(ref($res) eq 'HASH', "DBI IBEX::DB::select_row returns hash reference on bad SQL 2");
$dbi->close();
}