#tests the IBEX::DB::error routine in IBEX::DB
use Test::More 'no_plan';
use Devel::Peek

use_ok('IBEX::DB');
use_ok('IBEX::AUTH');

foreach my $db (IBEX::DB->create(), IBEX::DB->allocate()) {##check doing both create() and allocate()
  $db->select_row('select 1');
  ok(! $db->error(), "DBI good SQL statement does not return error");
  $db->select_row('select yours from theirs');
  my $err = $db->error();
  unlike($err, qr/prepared/i, "Make sure the DBI error is not the generic DBI error, but the platform specific error: $err");
  ok($db->error(), "DBI bad SQL DOES return an error");
  is($db->error(), $err, "DBI third call to IBEX::DB::error returned same error");

  {
    my $errnum = $err->num();
    my $errtext = $err->text();
    like($err, qr/$errnum/, "DBI getting just the number from the error is ok");
    ok(index($err,$errtext) > -1, "DBI getting just the text from the error is ok");
    like($err->text(), qr/microsoft/i, "DBI error text contains the word Microsoft")
  }

  $db->select_rows('select 2');
  ok(! $db->error(), "DBI select_rows() called on successful SQL called after bad SQL clears the error");
  $db->select_row('seleasjdklasjdkl');
  $db->execute('select 3');
  ok(! $db->error(), "DBI execute called on successful SQL called after bad SQL clears the error");

  $db->select_row('select TOP 0 1 AS col');
  ok(! $db->error(), "DBI zero rows in select_row does not return error");
  $db->select_rows('select TOP 0 1 AS col');
  ok(! $db->error(), "DBI zero rows in select_rows does not return error");

  $db->select_row('select 1');
  ok(! $db->error(), "DBI good SQL statement does not return error");
  $db->select_row('select yours from theirs');
  my $err = $db->error();
  unlike($err, qr/prepared/i, "Make sure the DBI error is not the generic DBI error, but the platform specific error: $err");

  ok($db->error(), "DBI bad SQL DOES return an error");
  is($db->error(), $err, "DBI third call to IBEX::DB::error returned same error");

  # We discovered that the IBEX::DB object returned from IBEX::AUTH::ibexinit
  # when using DBI would lose its error-handling capabilities (awesome!)  This
  # made it very difficult (read: impossible) to catch errors usually thrown
  # during multi-statement transactions and handle them properly.  Test to make
  # sure this never happens again.
  my $athkey = $db->select_row("SELECT top 1 athkey FROM ath ORDER BY timestamp DESC")->{'athkey'};
  $ENV{'HTTP_COOKIE'} = IBEX::AUTH::get_cookie_name() . '=u' . $athkey;
  my ($user, undef, $idb) = IBEX::AUTH::ibexinit('test', undef, undef, undef, {'use_dbi' => 1});
  my $res = $idb->select_row("select yours from theirs");
  my $err = $idb->error();
  my $errtext = $idb->error()->text();
  my $errnum = $idb->error()->num();
  like($err, qr/Invalid object name/, "Returned correct error using IBEX::DB object from ibexinit");
  like($err, qr/\Q$errtext\E$/, "Error text retrieval works correctly when using IBEX::DB object from ibexinit");
  ok($errnum > 0, "Error number retrieval seems to work correctly when using IBEX::DB object from ibexinit");

  my %res = %{$idb->select_row("SELECT top 1 * FROM pat ORDER BY ibex DESC")};
  my $sql = "INSERT INTO pat (" . join(',', keys(%res)) . ") VALUES (" . join(',', map { "'$_'" } values (%res)) . ")";
  $idb->execute($sql);
  $err = $idb->error();
  $errtext = $idb->error()->text();
  $errnum = $idb->error()->num();
  like($err, qr/Cannot insert duplicate key row/, "Returned correct error using IBEX::DB object from ibexinit");
  like($err, qr/\Q$errtext\E$/, "Error text retrieval works correctly when using IBEX::DB object from ibexinit");
  ok($errnum > 0, "Error number retrieval seems to work correctly when using IBEX::DB object from ibexinit");

  $idb->close();
  $db->close();
}

## check what happens when we create (and do not close) multiple IBEX::DB objects
my $should_make_global_db = IBEX::DB->allocate();
## test doing a select from an invalid table
$should_make_global_db->select_row('select restaurant from yelp where stars = 4');
my $orig_error;
ok($orig_error = $should_make_global_db->error, 'Got an error with the invalid table selection');
#diag($orig_error);

## allocate a second one
my $should_use_global_db = IBEX::DB->allocate();
is($orig_error, $should_use_global_db->error, 'A newly allocated handle has the error from the global db');
#diag($should_use_global_db->error);

my $should_be_local_db = IBEX::DB->create('multum');
$should_be_local_db->select_row('select the thing where it is wrong');
isnt($should_be_local_db->error, $should_use_global_db->error, 'The non-global DB has a different error');

is($should_make_global_db->error, $orig_error, 'The original global DB did not have its error change');

my $should_also_use_global_db = IBEX::DB->allocate();
is($should_also_use_global_db->error, $orig_error, 'The new allocated handle has the error of the global one after a non-global was made');

#test to make sure that create() calls destroy when it goes out of scope
#we had a circular reference (DBI DBD::ODBC error handler) in there that was causing DESTROY to NOT be called
{
  #redirect STDERR to string
  close STDERR;
  my $string_stderr;
  open(STDERR, '>', \$string_stderr);
  
  my $db = IBEX::DB->create();
  
  Dump $db;
  $string_stderr =~ /    REFCNT = (\d)/; #second REFCNT in file is the refcount to the IBEX::DB hash... should be 1, not 2
  is($1,1, "only one refcnt to \$db after create()");
}

#DO NOT ADD ANY MORE TESTS HERE, because STDERR HAS BEEN REDIRECTED