# Automated tests for some routines in IBEX::Utils
#
# Feel free to add more IBEX::Utils tests.
#
# R. Rarey 03/26/09

use strict;
use Test::More 'no_plan';
use_ok('IBEX::die_handler');
use_ok('IBEX::Utils');
use_ok('IBEX::DB');
use_ok('TestMethods');
use_ok('File::Path');

my $exit_count;
our $LOC;
my $DB = IBEX::DB->create();
my ($prog)= ($0 =~ /(\w+\..+)$/);

# Redefine exit so the script doesn't exit and we can keep track of exits
BEGIN {
  *CORE::GLOBAL::exit = sub { $exit_count++; };
}

# Test exiting from wlr.
$IBEX::AUTH::GLPAGE = 'ibex00';
eval { IBEX::Utils::wlr(); };
is($exit_count, 2,  "Calling wlr from ibex00 exited correctly");
is($IBEX::AUTH::USER, 0, "IBEX::AUTH::USER was set to 0 correctly");
is($IBEX::AUTH::USER_SITE, 0, "IBEX::AUTH::USER_SITE was set to 0 correctly");

my @errs = qw(A B C D E F G H I J K L N P T U);

foreach my $err (@errs) {
  my $out = redirect_stdout();
  my $current_exit = $exit_count;
  eval { IBEX::Utils::wlr($err); };

  like($$out, qr/^Status: 302 Moved Temporarily/m, "302 redirect thrown");
  like($$out, qr/^Content\-type: text\/html/m, "Content-type header thrown");
  like($$out, qr/^Location: ibex00\.ibx\?r=\Q$prog\E&t=$err/m, "Location looks correct");
  ok($exit_count == ($current_exit + 2), "Exited appropriately when called from ibex00");
}

$IBEX::AUTH::GLPAGE = 'ibex01';
foreach my $params (['A'], ['B'], ['C'], ['D'], ['E'], ['F'], ['G'], ['H'], ['I'], ['J'], ['K'], ['L'], ['N'], ['P'], ['T'], ['U'], ['2'], ['8'], ['O',''], ['', '']) {
  my $out = redirect_stdout();
  my $current_exit = $exit_count;
  my @args = @{$params};
  $LOC = (@args > 1 || $args[0] !~ /^[A-Z]$/) ? "UNKNOWN$args[0]" : $args[0];
  eval { IBEX::Utils::wlr(@args); };

  like($$out, qr/^Status: 302 Moved Temporarily/m, "302 redirect thrown");
  like($$out, qr/^Content\-type: text\/html/m, "text/html Content-type header thrown");
  like($$out, qr/^Location: ibex00\.ibx\?r=\Q$prog\E&t=$LOC/m, "Location looks correct, even when using caller_variable() \$LOC on unsupported error types");
  ok($exit_count == ($current_exit + 1), "Did not exit when not called from ibex00");
}

our %descriptions; # Populated by ibex00

my $ROOT = $DB->select_row("SELECT root FROM org WHERE site=1")->{'root'};
chdir($ROOT . '\\root\\');
require 'ibex00.ibx';

# Test XML return
foreach my $err (@errs) {
  $IBEX::SDK::ret_xml = 1;
  my $out = redirect_stdout();
  my $current_exit = $exit_count;
  eval { IBEX::Utils::wlr($err); };

  like($$out, qr/^Content\-type: text\/xml/m, "text/xml Content-type header thrown");
  like($$out, qr/^\s*<error\s+type="\Q$err\E"\s+msg="\Q$descriptions{$err}\E">/m, "Error type and message written correctly as XML");
  like($$out, qr/^\s*<error\s+type="ibex00\.ibx\?r=\Q$prog\E&t=\Q$err\E.*"/m, "Error type redirect written correctly as XML");
  ok($exit_count == ($current_exit + 4), "Exited when expecting XML return");
  like($ENV{'QUERY_STRING'}, qr/^t=\Q$err&sdk=1&r=$prog\E.*$/, "QUERY_STRING environment variable set");
}

# Test JavaScript redirect
foreach my $err (@errs) {
  $IBEX::AUTH::MasterPage->called(1);
  my $out  = redirect_stdout();
  my $current_exit = $exit_count;
  eval { IBEX::Utils::wlr($err); };

  like($$out, qr/^<script.+javascript.*>document\.location\s*=\s*(['"])\/ibex00\.ibx\?r=\Q$prog\E&t=\Q$err\E.*\1;?<\/script>/mi, "JavaScript redirect looks correct");
}

# Test calls to IBEX::Utils::loc
$IBEX::AUTH::MasterPage->{'_params'}->{'called'} = $IBEX::SDK::ret_xml = undef;
foreach my $args (['LOC1'], ['LOC2asaskjfh'], ['', 'LOC3'], ['', 'LOC98ausdkh']) {
  my @params = @{$args};
  $LOC = (@params > 1) ? $params[1] : undef;
  my $loc = defined $LOC  ? $LOC : $params[0];

  $ENV{'SERVER_SOFTWARE'} = 'Apache';
  my $out = redirect_stdout();
  eval { IBEX::Utils::wlr(@params); };

  unlike($$out, qr/^Status: 302 Moved Temporarily/m, "302 redirect not thrown when using Apache");
  unlike($$out, qr/^Content\-type: text\/html/m, "text/html Content-type header not thrown when using Apache");
  like($$out, qr/^Location: ibex00\.ibx\?r=\Q$prog\E&t=$LOC/m, "Location looks correct, even when using caller_variable() \$LOC on unsupported error types");

  $ENV{'SERVER_SOFTWARE'} = 'IIS';
  my $out = redirect_stdout();
  eval { IBEX::Utils::wlr(@params); };

  like($$out, qr/^Status: 302 Moved Temporarily/m, "302 redirect thrown");
  like($$out, qr/^Content\-type: text\/html/m, "text/html Content-type header thrown");
  like($$out, qr/^Location: ibex00\.ibx\?r=\Q$prog\E&t=$LOC/m, "Location looks correct, even when using caller_variable() \$LOC on unsupported error types");
}

$DB->execute("DELETE FROM logg WHERE ref='$prog'");

# Test get_user_data
foreach(undef, 0, '') {
  my $user = IBEX::Utils::get_user_data($_);
  ok(! defined $user, "Got undefined user data back when user is not provided");
}

my $user_expect = $DB->select_row("SELECT TOP 1 site,num,first,last,init FROM drs WHERE site=1 AND num>100");
my $user_got = IBEX::Utils::get_user_data($user_expect->{'num'});
delete $user_expect->{'num'};
isa_ok($user_got, ref {}, 'Got user data back');
foreach(keys(%{$user_expect})) {
  is($user_got->{$_}, $user_expect->{$_}, 'Returned expected user information');
  delete $user_got->{$_};
}
ok(!keys %{$user_got}, 'No extra information returned by get_user_data');

# Test interface_params (basic testing only - requires full testing of IBEX::Utils::parse_params())
$ENV{'QUERY_STRING'} = '';
my @test_params = (
  {'name' => 'a', 'val' => '1'},
  {'name' => 'b', 'val' => '2'},
);
my $params = join('&', map { $_->{'name'} . '=' . $_->{'val'} } @test_params);
is(IBEX::Utils::interface_params($params), $params, 'Params that do not match query string are returned');
my @params = IBEX::Utils::interface_params($params);
isa_ok(\@params, ref [], 'Got params back as array when requested');
foreach my $p (@params) {
  isa_ok($p, ref {}, 'Param item is expected type');
  ok((grep { $_->{'name'} eq $p->{'name'} && $_->{'val'} eq $p->{'val'} } @test_params), 'Parameter return was expected');
}

$ENV{'QUERY_STRING'} = $params;
is(IBEX::Utils::interface_params(), $params, 'Params that match query string are returned when params are not provided');
is(IBEX::Utils::interface_params($params), $params, 'Params that match query string are returned when params are provided');

# Test grid_params
# Potential bug in IBEX::Utils::grid_params: If the final parameter in a query
# string is an empty grid param, it may not be stripped because it won't end
# with an '&' after the value.
my @grid_tests = (
  ['a=1&ig_a=1&ig_b=', 'a=1&ig_a=1&ig_b='],
  ['ig_a=1',           'ig_a=1'],
  ['a=1&ig_a=&ig_b=1', 'a=1&ig_b=1'],
  ['ig_a=',            'ig_a='],
  ['ig_a=1&ig_ba=2',   'ig_a=1&ig_ba=2'],
);

foreach(@grid_tests) {
  is(IBEX::Utils::grid_params($_->[0]), $_->[1], 'grid_params returned expected result');
}

# Test file_params
my $fname = $ROOT . '\\root\\t\\file_params.txt';
unlink($fname) if -e $fname;

# Not sure how to test the results of this call...  It should technically
# do nothing at all to the file system, and return what it was passed.
my $ret = IBEX::Utils::file_params($params);
is($ret, $params, 'Got expected return value from file_params');

# Pass params and file - params should write to file
$ret = IBEX::Utils::file_params($params, $fname);
ok(-e $fname, 'Params file was created');
is($ret, $params, 'Got expected return value from file_params');

# Pass just the file - should open it and return the params
$ret = IBEX::Utils::file_params(undef, $fname);
is($ret, $params, 'Got expected return value from file_params');

# Pass an invalid file - should return undef
my $invalid_fname = 'DNE';
$ret = IBEX::Utils::file_params(undef, $invalid_fname);
ok(!defined $ret, 'Got expected return value from file_params');
ok(!-e $invalid_fname, 'File with invalid name was not created');

unlink($fname);

ok(-e $ROOT, '$ROOT exists');
ok(IBEX::Utils::create_directory($ROOT), 'create_directory on $ROOT returns true');
my $base_test_dir = $ROOT . 'root\\t';
if(ok(-e $base_test_dir, "test directory $base_test_dir exists")) {
  my $test_dir = $base_test_dir . '\\IBEX_Utils_create_directory_test';
  ok(IBEX::Utils::create_directory($test_dir), 'create_directory on a test directory returns true');
  ok(-e $test_dir, "test dir $test_dir actually exists");

  my $multi_level_test_dir = $test_dir . '\\test\\aa\\bb\\';
  ok(IBEX::Utils::create_directory($multi_level_test_dir), 'create_directory on a multi-level test directory returns true');
  ok(-e $multi_level_test_dir, "multi-level test dir $multi_level_test_dir actually exists");

  ok(File::Path::rmtree($test_dir), "deleted the test directory $test_dir");
}
else {
  diag('not testing directory creation without test dir');
}

# Test numeric_value
my @tests = (
  {'input' => '0', 'expected' => '0'},
  {'input' => '0.', 'expected' => '0'},
  {'input' => '-1', 'expected' => '-1'},
  {'input' => '-1.1', 'expected' => '-1.1'},
  {'input' => '0.1cm', 'expected' => '0.1'},
  {'input' => 'abc', 'expected' => ''},
  {'input' => '+2.5', 'expected' => '2.5'},
  {'input' => '2.5', 'expected' => '2.5'},
  {'input' => '.5', 'expected' => '.5'},
  {'input' => 'a.9b4', 'expected' => '.94'},
);

foreach my $test (@tests) {
  is(IBEX::Utils::numeric_value($test->{'input'}), $test->{'expected'}, 'Got expected return from numeric_value');
}

# Test capture_stdout
my $message = 'Hello, world! This is our test';
sub stdout_print {
  print $message;
}
my $output = IBEX::Utils::capture_stdout(\&stdout_print);
is($output, $message, 'Got expected output after call to capture_stdout');

# Test copy_struct
foreach my $struct (
  'a', {'a' => 'b'}, {'a' => {'b' => ['c','d','e']}, 'b' => 1},
  [1,2,3,4], [{'a' => 1}, {'b' => 2}],
  $DB,
) {
  my $copy = IBEX::Utils::copy_struct($struct);
  if (ref $struct eq ref [] || ref $struct eq ref {}) {
    isnt($copy, $struct, 'Copy and original of ref have different addresses');
  } else {
    is($copy, $struct, 'Non-ref copy and original are the same');
  }
  is_deeply($copy, $struct, 'Copy and original structures match');
}