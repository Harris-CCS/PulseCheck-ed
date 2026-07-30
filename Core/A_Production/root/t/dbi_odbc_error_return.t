#tests that the error return from a legitimate error from DBIODBC contains useful information
use Test::More tests=>4;

close(STDERR);	#DBI->{'PrintErrors'} must be turned on, so to shutup the purposful fail below, close STDERR. Make sure any other useful info goes to STDOUT

use_ok('Win32::DBIODBC');
my $DB = new Win32::ODBC('goofy');

my $errmsg = Win32::ODBC::Error();
ok($errmsg =~ /connection/ || $errmsg =~ /data source/i, "can not connect message is useful: $errmsg");

$DB = new Win32::ODBC('ibex');
$DB->Sql('SELECT mickey from minny');
my ($ERN,$ERT,$ERC) = $DB->Error();

if(! ok($ERN && $ERN > 1, "error code is useful")){ diag("did not return useful error code: $ERN"); }
if(! ok($ERT =~ /invalid object/i, "error text is useful")){ diag("did not return useful error text: $ERT"); }
