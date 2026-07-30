#tests IBEX::Utils::dtfl
use Test::More tests => 14;
use constant DIE1_MESSAGE => 'testing directory (%s) does not exist, can not continue';
use constant PARENT_TEST_FILE => '../dtfl.txt';
use constant TEST_SITE => 255;

push(@INC, '..');
use_ok('IBEX::Utils');
use_ok('IBEX::Time');
use_ok('File::Copy');
use_ok('Win32::ODBC');

$ROOT = IBEX::Utils::get_root();

ok($ROOT,"got root");

$DIR = $ROOT . 'inc' . $IBEX::DIR . TEST_SITE;
$TEST_FILE = $DIR . $IBEX::DIR . 'dtfl.txt';
mkdir($DIR);

if(! ok(-d $DIR,"$DIR is a directory")){
  my $m = sprintf(DIE1_MESSAGE, $DIR);
  diag($m);
  die($m);
}

if(! ok(! -e PARENT_TEST_FILE, "dtfl does not exist in parent directory")){ unlink(PARENT_TEST_FILE); }
if(! ok(! -e $TEST_FILE, "dtfl does not exist in testing area")){
  ok(move($TEST_FILE, $TEST_FILE . IBEX::Time::timestamp()), "Moved existing dtfl file to temp dtfl file");
}

IBEX::Utils::dtfl('IBEX_Utils_dtfl.t SQL statement 1', 'IBEX_Utils_dtfl.t error statement 1', $ROOT , TEST_SITE); #pass root
ok(-e $TEST_FILE && -s $TEST_FILE, "test dtfl does now exist 1");
ok(unlink($TEST_FILE), "clean up test dtfl 1");

IBEX::Utils::dtfl('IBEX_Utils_dtfl.t SQL statement 2', 'IBEX_Utils_dtfl.t error statement 2', undef , TEST_SITE);   #get root from $main::ROOT
ok(-e $TEST_FILE && -s $TEST_FILE, "test dtfl does now exist 2");
ok(unlink($TEST_FILE), "clean up test dtfl 2");

$ROOT=undef;

IBEX::Utils::dtfl('IBEX_Utils_dtfl.t SQL statement 3', 'IBEX_Utils_dtfl.t error statement 3', undef , TEST_SITE);   #get root from lib40_get_root()
ok(-e $TEST_FILE && -s $TEST_FILE, "test dtfl does now exist 3");
ok(unlink($TEST_FILE), "clean up test dtfl 3");

#can not test dumping of dtfl in parent directory because there's no way to get lib40_get_root() to 
#NOT return root without doing something destructive