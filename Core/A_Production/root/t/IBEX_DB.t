#test to IBEX::DB package
use Test::More no_plan;
use Test::Exception;
use_ok('IBEX::DB');

{
my $db = IBEX::DB::opendb_DBI();
ok($db,"got database DBI");
isa_ok($db, 'DBI::db', "DBI db is right kind");
$db->disconnect();
}

throws_ok( sub { IBEX::DB::try_to_create(); }, qr/must be called as an object instance/i, 'Cannot call try_to_create() without object');
throws_ok( sub { IBEX::DB::create(); }, qr/must be called as an object instance/i, 'Cannot call create() without object');
is(IBEX::DB::get_dbhandle(), undef, 'Cannot get DB handle without instance');

{
my $db = IBEX::DB::opendb_DBI();
ok(IBEX::DB::execute($db,'CREATE TABLE #lib40_ibex_db_t (col1 CHAR(2) NOT NULL)'),"create table");
ok(IBEX::DB::execute($db,"INSERT INTO #lib40_ibex_db_t (col1) VALUES ('Q2')"),"put row in table");
my $res = IBEX::DB::select_row($db,"SELECT col1 FROM #lib40_ibex_db_t");
ok($res,"got result from select");
isa_ok($res,'HASH',"result is hash ref");
is('Q2',$res->{'col1'},"correct value in table");
IBEX::DB::close($db);
}

{
my $db = IBEX::DB->allocate();
ok(! $db->using_cached(),'not a cached connection');
ok($db->execute('CREATE TABLE #lib40_ibex_db_t (col1 CHAR(2) NOT NULL)'),"create table");
ok($db->execute("INSERT INTO #lib40_ibex_db_t (col1) VALUES ('Q6')"),"put row in table");
my $res = $db->select_row("SELECT col1 FROM #lib40_ibex_db_t");
ok($res,"got result from select");
isa_ok($res,'HASH',"result is hash ref");
is('Q6',$res->{'col1'},"correct value in table");

my $db2 = $db->opendb_DBI();
ok($db2, 'got database DBI when called from object instance');
isa_ok($db2, 'DBI::db', 'DBI db is right kind');
$db2->disconnect();

$db->close();
}

{
IBEX::DB::opendb_DBI();
my $db = IBEX::DB->allocate();
isa_ok($db->get_dbhandle(), 'DBI::db', 'Got DB handle');
ok($db->using_cached(),'IS a cached connection');
is($IBEX::DB::DB,$db->{'db'},"opened cached object using OO");
ok($db->execute('CREATE TABLE #lib40_ibex_db_t (col1 CHAR(2) NOT NULL)'),"create table");
ok($db->execute("INSERT INTO #lib40_ibex_db_t (col1) VALUES ('Q7')"),"put row in table");
my $res = $db->select_row("SELECT col1 FROM #lib40_ibex_db_t");
ok($res,"got result from select");
isa_ok($res,'HASH',"result is hash ref");
is('Q7',$res->{'col1'},"correct value in table");
$db->close();
ok(IBEX::DB::_db_connected($IBEX::DB::DB),"global handle NOT cleared. Instance should never clear global handle");
IBEX::DB::close();
ok(! IBEX::DB::_db_connected($IBEX::DB::DB),"global handle now cleared");
}

{
IBEX::DB::opendb_DBI();
{
my $db = IBEX::DB->allocate();
is($IBEX::DB::DB,$db->{'db'},"opened cached object using OO");
ok($db->execute('CREATE TABLE #lib40_ibex_db_t (col1 CHAR(2) NOT NULL)'),"create table");
ok($db->execute("INSERT INTO #lib40_ibex_db_t (col1) VALUES ('Q8')"),"put row in table");
my $res = $db->select_row("SELECT col1 FROM #lib40_ibex_db_t");
ok($res,"got result from select");
is(ref($res),'HASH',"result is hash ref");
is('Q8',$res->{'col1'},"correct value in table");
my ($res, @flds) = $db->select_row("SELECT col1 FROM #lib40_ibex_db_t");
ok($res,"got result from select");
is(ref($res),'HASH',"result is hash ref");
ok(@flds == 1, 'received list of field names that is the correct size');
is($flds[0], 'col1', 'field name in list is correct');
is('Q8',$res->{'col1'},"correct value in table");
}
ok($IBEX::DB::DB,"global handle still alive on DESTROY");
}

{
IBEX::DB::opendb_DBI();
my $db = IBEX::DB->allocate();
ok($db->using_cached(),"using cached connection");
}

{
my $global = IBEX::DB::opendb_DBI();
my $db1 = IBEX::DB->create();
ok($global ne $db1->{'db'},"new connection 1");
my $db2 = IBEX::DB->create();
ok($db2->{'db'} ne $db1->{'db'},"new connection 2");
my $db3 = IBEX::DB->create();
ok($db3->{'db'} ne $db1->{'db'},"new connection 3");
ok($db3->{'db'} ne $db2->{'db'},"new connection 3b");
ok($db2->{'db'} ne global,"new connection 3_global");
ok($db3->{'db'} ne global,"new connection 3_global");
}

{
  my $db = IBEX::DB->allocate();
  my @data;
  while( my $row = $db->select_rows('SELECT last,first,num FROM drs WHERE site =1') ){
    push(@data, $row->{'first'} . ' ' . $row->{'last'} . ' ' . $row->{'num'});
  }
  for my $idx (1..@data - 1){
    ok($data[$idx] ne $data[$idx - 1], "DBI select_rows() select individual rows $data[$idx]");
  }
  is($db->select_row('SELECT count(*) as cnt FROM drs WHERE site = 1')->{'cnt'},@data, "DBI select_rows proper row count");
}

{
  my $db = IBEX::DB->allocate();
  my @data;
  my $quit_early=5;

  ok($db->execute('CREATE TABLE #lib40_ibex_db_t (col1 CHAR(2) NOT NULL)'),"create table");
  ok($db->execute("INSERT INTO #lib40_ibex_db_t (col1) VALUES ('Q0')"),"put row1 in table");
  ok($db->execute("INSERT INTO #lib40_ibex_db_t (col1) VALUES ('Q1')"),"put row2 in table");
  ok($db->execute("INSERT INTO #lib40_ibex_db_t (col1) VALUES ('Q2')"),"put row3 in table");

  while( my $row = $db->select_rows('SELECT last,first,num FROM drs WHERE site =1') ){
    push(@data, $row->{'first'} . ' ' . $row->{'last'} . ' ' . $row->{'num'});
    if(! $quit_early--){ last; }
  }
  for my $idx (1..@data - 1){
    ok($data[$idx] ne $data[$idx - 1], "DBI select_rows() select individual rows $data[$idx]");
  }

  my $counter;
  while( my $row = $db->select_rows('SELECT * FROM #lib40_ibex_db_t') ){
    is($row->{'col1'},'Q' . int($counter++), "DBI switching to another fetch loop without finishing first");
  }
}

{
  my $db = IBEX::DB->create();
  ok($db->execute('CREATE TABLE #lib40_ibex_db_t (col1 CHAR(2) NOT NULL)'),"create table");
  my $counter = 0;
  while( my $row = $db->select_rows('SELECT col1 FROM #lib40_ibex_db_t') ){
    $counter++;
  }
  ok($counter == 0, "sql returned zero rows in select_rows");

}


{
  my $global = IBEX::DB::opendb_DBI();
  my $ibex = IBEX::DB->allocate();
  ok($global eq $ibex->{'db'}, "global is ->allocate()");
  ok($ibex->execute('CREATE TABLE #lib40_ibex_db_t2 (col1 CHAR(2))'),"create table");
  ok($ibex->execute("INSERT INTO #lib40_ibex_db_t2 (col1) VALUES ('Z4')"),"create table");
  {
  my $multum = IBEX::DB->allocate(undef,'multum');
  ok($ibex->{'db'} ne $multum->{'db'}, "different DSN creates new connection even with cache possiblity");
  }
  ok(IBEX::DB::_db_connected($ibex->{'db'}),"ibex connection is still alive");
  is($ibex->select_row('SELECT col1 FROM #lib40_ibex_db_t2')->{'col1'},'Z4',"ibex table is still available");
}

my $DB = IBEX::DB->allocate(IBEX::DB::opendb_DBI());
ok(ref($DB) eq 'IBEX::DB', "Got DB");

my $SQL = "SELECT * FROM pat WHERE site=1";
my ($count, $count2, $count3);
$count++ while ($DB->select_rows($SQL));
unless(ok($count > 0, "Found some patients")) {
  diag("Could not retrieve any patients from pat.  Cannot continue");
  exit;
}

$count2 = $DB->select_row("SELECT count(*) as cnt FROM pat WHERE site=1")->{'cnt'};
ok($count2 == $count, "Select counts match");

$count3++ while ($DB->select_rows($SQL));
ok($count3 == $count, "Select counts match");

my $sql = "SELECT * FROM pat WHERE ibex=? AND site=?";
my $res = $DB->select_row($sql, '20100628054440');
my $err = $DB->error();
like($err->text(), qr/called with 1 bind variables when 2 are needed/i, 'Error returned from failed prepare/execute');

# Make sure a statement can be executed again after stopping a multi-row
# fetch prematurely with finish().
my $count;
$sql = 'SELECT * FROM pat WHERE site=?';
while(my $res = $DB->select_rows($sql, 1)) {
  if (++$count == 3) {
    $DB->finish;
    last;
  }
}
$count = 0;
while(my $res = $DB->select_rows($sql, 1)) {
  $count++;
}
ok($count, 'Was able to fetch results after calling finish() on an IBEX::DB object');
ok($DB->finish, 'Can call finish without an active statement handle');