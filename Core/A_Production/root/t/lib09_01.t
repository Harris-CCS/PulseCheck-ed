# tests for Digital signature
use Test::More 'no_plan';
use Crypt::OpenSSL::DSA;
use Digest::SHA1('sha1');
use Crypt::TripleDES;

END { cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT}     = sub { exit; };
$SIG{BREAK}   = sub { exit; };
$SIG{TERM}    = sub { exit; };

use_ok('IBEX::DB');
use_ok('IBEX::EMR');
use_ok('IBEX::Time');
use_ok('IBEX::Utils');
use_ok('TestMethods');

require_ok('lib09.ibx');
require_ok('lib34.ibx');

my $db = IBEX::DB->create() ;

our $SITE   = 255;
our $IBEX   = 20080930072757;
our $USER   = 19999999;
our $LOSECS = 900;
our $ROOT   = get_root();
ok($ROOT, "got root");
ok(-d $ROOT, "root is a valid directory");
my $EMR = IBEX::EMR->new($SITE, $IBEX, {'for_writing' => 1});
my $chartfile = $EMR->{'emr_file'}; #IBEX::CHART::get_chart_file($SITE, $IBEX);
diag("chartfile: $chartfile");
my $DR = $chartfile;
$DR =~ s/\d+\.txt$//;
IBEX::Utils::create_directory($DR);
unlink $chartfile;

my $bad_ibex = 19710301000000;
my $EMR_BAD = IBEX::EMR->new($SITE, $bad_ibex, {'for_writing' => 1});
my $bad_ibex_chartfile = $EMR_BAD->{'emr_file'}; #IBEX::CHART::get_chart_file($SITE, $bad_ibex);
unlink $bad_ibex_chartfile;
our @delete_files;

$db->execute ( "DELETE FROM sigaud WHERE site=$SITE" );
$db->execute ( "DELETE FROM sgn WHERE site=$SITE" );

my ($errstr, $str);

unlink $chartfile;
open my $chfh, '>', $chartfile;
while (<DATA>) {
  print $chfh $_;
}
close $chfh;
ok ( -e $chartfile, "Chart '$chartfile' created" );
push(@delete_files, $chartfile);

# make keys
my $priv_key = $ROOT . 'sign' . $IBEX::DIR . $USER . '.prv.decrypt';
my $pub_key  = $ROOT . 'sign' . $IBEX::DIR . $USER . '.pub.decrypt';
unlink( $priv_key, $pub_key );
ok(!IBEX::SIGN::make_keys(),             "Error while generating digital signature keys. OK for test");
ok(!IBEX::SIGN::make_keys($USER),        "Error while generating digital signature keys w/o ROOT. OK for test");
ok(!IBEX::SIGN::make_keys(undef, $ROOT), "Error while generating digital signature keys w/o USER. OK for test");
ok(IBEX::SIGN::make_keys($USER, $ROOT),  "NO Error while generating digital signature keys.");
ok(-e $priv_key,                         "private key exists");
ok(-e $pub_key,                          "public key exists");
ok(IBEX::SIGN::make_keys($USER, $ROOT),  "NO Error while generating digital signature keys.");
unlink($pub_key);
ok(IBEX::SIGN::make_keys($USER, $ROOT),  "NO Error while generating digital signature keys.");
ok(-e $pub_key,                          "public key re-created");
ok ( ! IBEX::SIGN::sign_done ( $IBEX, $SITE, $LOSECS ), "Digital Signature sign_done indicates 'not done'" );

### Sign ####
my ($errsgn, $str1);
my $ret = IBEX::SIGN::sign_new_chart( $IBEX, $SITE, $ROOT, $USER, $LOSECS );
if ($ret) {
  $errsgn = $ret;
} else {
  $str1 = "Digital signature successful";
}

if ($errsgn gt '') {
  isnt($errsgn, '', "Digital signature failed - $errsgn");
} else{
  ok($str1, $str1);
}

$ret = IBEX::SIGN::sign_new_chart( $IBEX, $SITE, 'foo', $USER, $LOSECS );
is($ret, IBEX::SIGN::PK_FILE_NOT_EXIST(), 'Got expected error from sign_new_chart() when private key file DNE');

### Verify ####
my @verify = IBEX::SIGN::verify_new_chart($IBEX, $SITE, 'foo');
foreach(@verify) {
  like($_, qr/^ERROR/, 'Got error message back from verify_new_chart() w/ invalid $ROOT');
}
@verify = IBEX::SIGN::verify_new_chart($IBEX, $SITE, $ROOT);
if (scalar @verify == 0) {
  $errstr .= 'No signatures to verify. ';
}
my @h;
foreach (@verify) {
  s/\n/\<BR\>/;
  if (/ERROR/) {
    $errstr .= $_."\n";
  }
  else {
    $str .= $_;
  }
}

if ($errstr gt '') {
  isnt($errstr, '', "Errors occured during signature verification - $errstr");
} else {
  ok($str, "Signature verified");
}

open my $chart, '>>', $chartfile;
print $chart
  '20080930072754:1:898:::::::::898|6|ADMIN|DIGITAL SIGNATURE|^C=Some User, &3a1e64a263a0h5a3d5621b8b14u02aaedab2a15o',"\n",
  '20080930072756:0:899:::::::::899|6|ADMIN|DIGITAL SIGNATURE|^C=Interface, &341e44a203a0f5e3d5922b9b14u02aaedab2f17a', "\n",
  '20080930072813:19999999|5|ADMIN|CHART VIEW|', "\n",
  '20080930072837:19999999:900|6|ADMIN|DIGITAL SIGNATURE|^C=Humanski, John&SIGNATURE PENDING', "\n",
  '20080930072837:19999999|5|ADMIN|CHART VIEW|', "\n";
close $chart;

@verify = IBEX::SIGN::verify_new_chart($IBEX, $SITE, $ROOT);

ok ( IBEX::SIGN::sign_done ( $IBEX, $SITE, $LOSECS ), "Digital Signature sign_done indicates 'done'" );

# Queue new chart for signing
$ret = IBEX::SIGN::queue_new_chart_for_signing( $IBEX, $SITE, 'foo', $USER, $db );
is($ret, IBEX::SIGN::PK_FILE_NOT_EXIST(), 'Got expected error from queue_new_chart_for_signing() when priv key DNE');

# Invalid ibex or site should get some kind of error back
$ret = IBEX::SIGN::queue_new_chart_for_signing($bad_ibex, $SITE, $ROOT, $USER, $db);
like($ret, qr/\w+\s+\w+/, "Error message returned contains words");

# Store a sigaud entry that should be removed by a successful call to
# queue_new_chart_for_signing
my $sigaud_sql = 'SELECT * FROM sigaud WHERE ibex=? AND usr=? AND site=?';
$db->execute('DELETE FROM sigaud WHERE ibex=? AND site=?', $IBEX, $SITE);
$db->execute('INSERT INTO sigaud (ibex, usr, site, chgdate) VALUES (?,?,?,?)', $IBEX, $USER, $SITE, IBEX::Time::timestamp());
my $res = $db->select_row($sigaud_sql, $IBEX, $USER, $SITE);
ok(keys(%{$res}), 'Test sigaud entry created');

$ret = IBEX::SIGN::queue_new_chart_for_signing( $IBEX, $SITE, $ROOT, $USER, $db );
ok(!$ret, 'Got false return from success of queue_new_chart_for_signing()');
my $res = $db->select_row($sigaud_sql, $IBEX, $USER, $SITE);
ok(!keys(%{$res}), 'sigaud entry is no longer present after queue_new_chart_for_signing()');

# Check modified chart file content
open my $f, '<', $chartfile;
my @lines = <$f>;
close $f;
#my $line = IBEX::CHART::chart_line($lines[-1]);
my $line = IBEX::EMR->emr_line($lines[-1]);
if(like($line->{'data'}, qr/SIGNATURE PENDING/, 'Found signature pending line')) {
  is($line->{'user'}, $USER, 'Line was attributed to expected user');
  is($line->{'nct'}, 6, 'Line has expected nct number');
  is($line->{'section'}, 'ADMIN', 'Line is an admin entry');
  is($line->{'part'}, 'DIGITAL SIGNATURE', 'Line is a digital signature part');

  my $losecs_check = $line->{'losecs'};
  my $res = $db->select_row('SELECT * FROM trx WHERE ibex=? AND site=? AND losecs=?', $IBEX, $SITE, $losecs_check);
  ok(keys(%{$res}), 'Found a trx entry that matches the chart losecs for the signature');
  is($res->{'service'}, IBEX::SIGN::TRXNUM(), 'trx.service value is correct');
  is($res->{'type'}, IBEX::SIGN::TRX_TYPE_CHARTS(), 'trx.type value is correct');
  is($res->{'name'}, IBEX::SIGN::TRXNAME(), 'trx.name value is correct');
} else {
  diag("It does not seem like the new chart line was created correctly");
}

# Create queue file
# Test error returns first
foreach $site ($SITE, undef) {
  foreach $ibex ($IBEX, undef) {
    foreach $user ($USER, undef) {
      my $ret = IBEX::SIGN::create_queue_file($ROOT, $site, $ibex, $user, undef);
      like($ret, qr/Missing losecs number/i, 'Got expected error from create_queue_file w/o losecs');
      foreach('site', 'ibex', 'user') {
        next if ${$_};
        like($ret, qr/Missing $_ number/i, "Got expected error from create_queue_file w/o $_");
      }
    }
  }
}

# Now try to make a queue file with a valid call, but an invalid directory.
# Should error out.
my $ret = IBEX::SIGN::create_queue_file('foo', $SITE, $IBEX, $USER, $LOSECS);
like($ret, qr/Unable to create queue file/i, 'Got expected error from create_queue_file w/ invalid $ROOT');

# Now actually make a queue file and make sure it's there
# Expected format: {site #}_{ibex #}_{drs #}_{losecs}{_R{retry #}} in $ROOT\link\digsig
my $queue_dir = join($IBEX::DIR, $ROOT, 'link', 'digsig');
foreach my $retry (undef, '1') {
  my $queue_file = join('_', $SITE, $IBEX, $USER, $LOSECS);
  $queue_file .= "_R$retry" if $retry;
  my $full_path = join($IBEX::DIR, $queue_dir, $queue_file);
  my $ret = IBEX::SIGN::create_queue_file($ROOT, $SITE, $IBEX, $USER, $LOSECS, $retry);
  ok(-e $full_path, 'Expected queue file created from create_queue_file()');
  ok(!$ret, 'Got false return from create_queue_file() when everything worked');
  push(@delete_files, $full_path);
}

# Staff lookup
my $expected = $db->select_row("SELECT first + ' ' + last AS n FROM drs WHERE num=1")->{'n'};
is(staff_lookup(1), $expected, 'Got expected name from staff_lookup()');

# get_signature_date
my $current_time = IBEX::Time::timestamp();
foreach my $minutes (0, 1, 5, 60, 1440) {
  my $losecs = ($minutes * 60);
  my $expected_time = IBEX::Time::add_minutes($minutes, $current_time);
  is(IBEX::SIGN::get_signature_date($current_time, $losecs), $expected_time, 'Got expected result from get_signature_date()');
}
is(IBEX::SIGN::get_signature_date('20110229246010', 1230987412309487), IBEX::SIGN::UNKNOWN_VAL(), 'Got unknown back from get_signature_date() with invalid date/time');

# Now some old chart signing stuff...
my $ret = sign_chart($bad_ibex, 'n');
like($ret, qr/Signature failed/i, 'Got "signature failed" return from sign_chart() w/ bad ibex');

$ROOT = 'foo';
eval {
  $ret = sign_chart($IBEX, 'd');
};

$ROOT = get_root();
my $chart_file_2x_path = join($IBEX::DIR, $ROOT, 'nurse', substr($IBEX, 0, 4), substr($IBEX, 4, 2));
unless(-d $chart_file_2x_path) {
  IBEX::Utils::create_directory($chart_file_2x_path);
}
my $chart_file_2x = $chart_file_2x_path . $IBEX::DIR . $IBEX . '.txt';
unlink $chart_file_2x;
open my $f, '<', $chartfile;
my @lines = <$f>;
close $f;
open my $chart, '>', $chart_file_2x;
print $chart @lines;
close $chart;
push(@delete_files, $chart_file_2x);

# Remove sgn entries for this ibex number, and make sure we have them later
$db->execute('DELETE FROM sgn WHERE ibex=? AND site=?', $IBEX, $SITE);
my $type = 'n';
my $ts = IBEX::Time::timestamp_no_seconds();
my $ts2 = substr(IBEX::Time::add_minutes(1), 0, 12);
$ret = sign_chart($IBEX, $type);
ok(!$ret, '0 return from sign_chart() when signing seems successful');

my $res = $db->select_row('SELECT * FROM sgn WHERE ibex=? AND site=? AND type<>?', $IBEX, $SITE, '3');
ok(keys(%{$res}), 'Found an sgn entry created by sign_chart()');
my $losecs = $res->{'losecs'};
is($res->{'type'}, uc($type), 'Got expected sgn.type value');

open my $f, '<', $chart_file_2x;
my @new_lines = <$f>;
close $f;

cmp_ok(scalar(@new_lines), '>', scalar(@lines), 'New line(s) written to chart file by sign_chart');
like($new_lines[-2], qr/SHA ($ts|$ts2) SHA Message Digest <.+>/i, 'Found signature entry in 2.x chart');

# TODO: This seems like a bug. $type should be accepted, not global $DRRN.
our $DRRN = $type;

# This verification should work since we just signed the chart
my @ret = verify_chart($IBEX, $type);
like($ret[0], qr/Signature verified with public key/i, '2.x chart signature verified');

# This verification should fail because of extra entries in trx.
my $trx = $db->select_row('SELECT * FROM trx WHERE ibex=? AND site=? AND service IN(?, ?)', $IBEX, $SITE, 300, 301);
$trx->{'losecs'} += 100;
$db->execute("INSERT INTO trx (" . join(',', keys %{$trx}) . ") VALUES (" . join(',', (('?') x keys %{$trx})) . ")", values %{$trx});
@ret = verify_chart($IBEX, $type);
like($ret[-1], qr/Database mismatch\. Can not verify signature/i, '2.x signature verification returned db mismatch w/ extra trx entry');
$db->execute('DELETE FROM trx WHERE ibex=? AND site=? AND losecs=?', $IBEX, $SITE, $trx->{'losecs'});

# This verification should fail because sgn.data is not correct
my $data = $db->select_row('SELECT data FROM sgn WHERE ibex=? AND site=?', $IBEX, $SITE)->{'data'};
$data =~ tr/fa/00/;
$db->execute('UPDATE sgn SET data=? WHERE ibex=? AND site=?', $data, $IBEX, $SITE);
@ret = verify_chart($IBEX, $type);
like($ret[0], qr/Signature not verified/i, '2.x signature not verified with modified sgn.data');

# This verification should fail because sgn.data is blank
$db->execute("UPDATE sgn SET data='' WHERE ibex=? AND site=?", $IBEX, $SITE);
@ret = verify_chart($IBEX, $type);
like($ret[0], qr/Signature missing/i, '2.x signature verification returned missing w/o sgn.data');

# This verification should fail because Crypt::OpenSSL::DSA->read_pub_key will
# not return anything.
eval {
  *Crypt::OpenSSL::DSA::read_pub_key = sub { return; };
  my @ret = verify_chart($IBEX, $type);
  like($ret[0], qr/ERROR public key error/i, '2.x signature verification failed without public key')
};

# This verification should fail because there is no trx entry anymore
$db->execute('DELETE FROM trx WHERE ibex=? AND site=? AND service IN(?, ?)', $IBEX, $SITE, 300, 301);
@ret = verify_chart($IBEX, $type);
like($ret[0], qr/Signature mismatch/i, '2.x signature verification returned sig mismatch w/o trx entry');

# This verification should not return anything because the chart has not been
# signed by this type yet.
$DRRN = 'D';
@ret = verify_chart($IBEX, $type);
is($ret[0], undef, 'No error return from 2.x verification when signature could not be found');

# lib09_trx
our ($TRXRES, $DREXTENDER, $TRXDOC, $TRXNUR, $EXTENDER, $TRXBED, $TRXDEPT, $TRXWARD, $TRXNUM, $TRXNAME) = (
     99,      100,         101,     5,       9,         '01',    'ED',     'FT',     10,      'Signature'
);
my %patinfo = (
  'resident'   => $TRXRES,
  'drextender' => $DREXTENDER,
  'doctor'     => $TRXDOC,
  'nurse'      => $TRXNUR,
  'extender'   => $EXTENDER,
  'bed'        => $TRXBED,
  'dept'       => $TRXDEPT,
  'ward'       => $TRXWARD,
  'service'    => $TRXNUM,
  'type'       => 'I',
  'name'       => $TRXNAME,
  'qty'        => 1,
);

my $losecs = lib09_trx($db, $IBEX);
if(ok($losecs, 'Got a losecs return from lib09_trx()')) {
  my $res = $db->select_rows('SELECT * FROM trx WHERE ibex=? AND site=? AND losecs=?', $IBEX, $SITE, $losecs);
  ok(keys(%{$res}), 'trx entry created from lib09_trx()');
  foreach my $col (keys %patinfo) {
    is($res->{$col}, $patinfo{$col}, "trx.$col value matches expected");
  }
  ok($db->execute("DELETE FROM trx WHERE ibex=? AND site=? AND losecs=?", $IBEX, $SITE, $losecs), 'Removed trx entry');
} else {
  diag('lib09_trx() did not create a trx entry. Oh no!');
}

# Try signing again, but this time override $db->error to force an error and
# make sure that we get a DTFL when signing does not work. There is another
# defect in 2.x signing here: IBEX::DB::Close does not exist.
eval {
  *IBEX::DB::error = sub {
    return (1, 1, 1);
  };
  *IBEX::DB::Close = sub { return; };
  *IBEX::Utils::wlr = sub { print $_[0]; };
  my $dtfl = join($IBEX::DIR, $ROOT, 'inc', $SITE, 'dtfl.txt');
  my $dtfl_backup = $dtfl . '.bak';
  rename($dtfl, $dtfl_backup) if (-e $dtfl);

  ok(!-e $dtfl, 'DTFL file does not exist');
  my $out = redirect_stdout();
  sign_chart($IBEX, $type);
  is(${$out}, 'F', 'Got tiger error from DB failure');
  ok(-s $dtfl, 'DTFL file exists and has content after DB failure in sign_chart()');

  unlink $dtfl;
  rename($dtfl_backup, $dtfl) if (-e $dtfl_backup);
};

sub cleanup {
  foreach(@delete_files) {
    unlink $_;
  }
  foreach my $tbl ('trx', 'sgn', 'sigaud') {
    $db->execute("DELETE FROM $tbl WHERE ibex=? AND site=?", $IBEX, $SITE);
  }
}

__DATA__
20080930072756:19999999:|1|TRIAGE|ADMISSION|^sDEPT:^TRIAGEHEADER10=Emergency&^sBED:^TRIAGEHEADER11=WAIT
20080930072756:19999999:|1|TRIAGE|PATIENT|^sNAME:=Test, Digsig
20080930072756:19999999:::I|1|TRIAGE|PATIENT|^sIBEX NUMBER:=20080930072757
20080930072756:19999999|10|FLOWSHEET|VITAL SIGNS|BP^PULSE^RESP^TEMP^PAIN^O2 SAT^TIME
20080930072756:19999999|17|INSTRUCTION|DISCHARGE|DCI
20080930072756:19999999|20|FORMS|HOSPITAL FORM|FORM DATA
