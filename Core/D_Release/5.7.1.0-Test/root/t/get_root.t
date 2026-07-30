#tests connecting to 'ibex' DSN, connecting to database, and looking up $ROOT from the database
use Test::More tests => 4;

use_ok('Win32::ODBC');
	$DB = new Win32::ODBC('ibex');
ok($DB,"got database");
	$DB->Sql('SELECT root FROM org WHERE site=1');
	$DB->FetchRow();
	$ROOT = $DB->Data('root');
ok($ROOT,"got root");
ok(-d $ROOT,"root is a valid directory");