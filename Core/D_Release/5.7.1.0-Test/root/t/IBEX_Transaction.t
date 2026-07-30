##  Test program for IBEX::Transaction
##  Written By: Bradford Harum
use IBEX::die_handler;

use Test::More 'no_plan';

use_ok('IBEX::AUTH');
use_ok('IBEX::DB');
use_ok('IBEX::Transaction');
use_ok('File::Copy');
use_ok('IBEX::die_handler');
use_ok('IBEX::Utils');

my $db = IBEX::DB->create();

IBEX::AUTH::ibexinit('ibex00');

$site = 255;
$user = 1;
$ibex = 19801208230700;
$options{'nowlr'} = 1;
$options{'testing'} = 1;

my %trxhash = (service=>7,type=>'S',name=>'Patient being registered',alienkey=>'',mins=>0);
$ROOT = IBEX::Utils::get_root();
my $DR = $ROOT . 'inc' . $IBEX::DIR . $site . $IBEX::DIR;
mkdir $DR unless -e $DR;

my $DF = $ROOT . 'inc' . $IBEX::DIR . $site . $IBEX::DIR . 'dtfl.txt';
if (-s $DF) {
  ok(move($DF, $DF . IBEX::Time::timestamp()), "Moved existing dtfl file to temp dtfl file");
}
  
## test 2 INSERTION SUCCESS TEST
ok($los = IBEX::Transaction::add_transaction($db, $site, $ibex, $user, \%pat, \%trxhash,\%options),'ADD TRANSACTION');

## test 3 DB KEY COLLISION TEST
$options{'losecs'} = $los; ## should cause key collide ##
$options{'keycollide'} = 0;

my $losCollide = IBEX::Transaction::add_transaction($db, $site, $ibex, $user, \%pat, \%trxhash,\%options);
ok($losCollide == 0, 'DB INDEX FAILURE');
## test 4 DB EMPTY HANDLE FAIL TEST 
ok(! IBEX::Transaction::add_transaction('',$site,$ibex,$user,\%pat,\%trxhash,\%options),'DB EMPTY HANDLE FAIL');

(undef,undef,undef,undef,undef,undef,undef,undef,$atime,$mtime,$ctime,undef,undef) = stat($DF);
my $match = '';
open(FH, '<', $DF);
  while(<FH>) {
    $match = 1 if ($_ =~ /duplicate key/i);
  }
close FH;
## test 5 DTFL VERIFICATION 
ok($match && ((time() - $mtime) < 10),'DTFL TEST ENTRY');

## test 6 SITE FAIL TEST 1
ok(! IBEX::Transaction::add_transaction($db,'',$ibex,$user,\%pat,\%trxhash,\%options),'SITE FAIL NO VALUE FAIL');
## test 7 SITE BAD DATA FAIL TEST 2
ok(! IBEX::Transaction::add_transaction($db,'5gg',$ibex,$user,\%pat,\%trxhash,\%options),'SITE FAIL INVALID DATA TYPE');

## test 8 IBEX NUMBER FAIL TEST 1
ok(! IBEX::Transaction::add_transaction($db,$site,'',$user,\%pat,\%trxhash,\%options),'IBEX NUMBER NO VALUE FAIL');
## test 9 IBEX NUMBER LENGTH FAIL TEST 2
ok(! IBEX::Transaction::add_transaction($db,$site,'123456789',$user,\%pat,\%trxhash,\%options),'IBEX NUMBER LENGTH FAIL');
## test 10 IBEX NUMBER BAD DATA FAIL TEST 2
ok(! IBEX::Transaction::add_transaction($db,$site,'bb7788',$user,\%pat,\%trxhash,\%options),'IBEX NUMBER DATA TYPE FAIL');

## test 11 USER ID FAIL TEST
ok(! IBEX::Transaction::add_transaction($db,$site,$ibex,'',\%pat,\%trxhash,\%options),'USER ID NO VALUE FAILURE');
## test 12 USER ID BAD DATA FAIL TEST
ok(! IBEX::Transaction::add_transaction($db,$site,$ibex,'3b8',\%pat,\%trxhash,\%options),'USER ID INVALID DATA FAILURE');

## test 13 TRX{SERVICE} NO DATA FAIL TEST 
$trxhash{'service'}='';
ok(! IBEX::Transaction::add_transaction($db,$site,$ibex,$user,\%pat,\%trxhash,\%options),'TRX->{SERVICE} NO VALUE FAILURE');
## test 14 TRX FAIL TEST INVALID DATA TYPE
$trxhash{'service'}='aab';
ok(! IBEX::Transaction::add_transaction($db,$site,$ibex,$user,\%pat,\%trxhash,\%options),'TRX->{SERVICE} INVALID DATA TYPE FAILURE');

## test 15 TRX{SERVICE} INVALID DATA FAIL TEST
$trxhash{'service'}='3yy';
ok(! IBEX::Transaction::add_transaction($db,$site,$ibex,$user,\%pat,\%trxhash,\%options),'TRX BAD DATA VALUE FAILURE');

## test 16 NOWLR FAIL TEST
ok(! IBEX::Transaction::add_transaction($db,$site,$ibex,$user,\%pat,\%trxhash,\%options),'NOWLR OPTION FAILURE');

$options{'name'} = '';
## test 17 TRX VALUE FAIL TEST OPTIONS{NAME} EMPTY VALUE
ok(! IBEX::Transaction::add_transaction($db,$site,$ibex,$user,\%pat,\%trxhash,\%options),'TRX OPTIONS{NAME} EMPTY VALUE');

$options{'type'} = 'JJJJJJJ';
## test insert fail
ok(! IBEX::Transaction::add_transaction($db,$site,$ibex,$user,\%pat,\%trxhash,\%options),'overflow column length on purpose to fail insert');

$options{'type'} = '';
## test 18 TRX VALUE FAIL TEST OPTIONS{TYPE} EMPTY VALUE
ok(! IBEX::Transaction::add_transaction($db,$site,$ibex,$user,\%pat,\%trxhash,\%options),'TRX OPTIONS{TYPE} EMPTY VALUE');

## test key collisions

my $patibex = '19830331223800';##PulseCheck wasn't around in '83, so having an ibex number of that time is fine.
my $sql = qq[INSERT INTO pat(ibex,medrec,unit,age,ageunits,gender,admitcode,lname,fname,mname,
      bed,resident,drextender,doctor,firstdoctor,dob,complaint,cmt1,cmt2,cmt3,
      primarynurse,extender,triagenurse,chargenurse,
      eun,site,admitday,paycode,zip,language,race,ssn,acctnum,
      acuity,exitcode,concode,readytogo,admitarea,admitroom,weight,height,readmit,phone,
      vsuser,vsdate,vssys,vsdia,vspulse,vsresp,vstemp,vspain,
      rntimer,rntimerusr,roomtimer,admdoc,attdoc,refdoc,ward,ptrack,
      ord0,ord1,ord2,ord3,ord4,ord5,ord6,ord7,ord8,ord9,ord10,ord11,ord12,ord13,ord14,ord15,ord16,ord17,ord18,ord19,ord20,ord21,ord22,ord23,ord24,ord25,ord26,ord27,ord28,ord29,ord30,ord31,ord32,ord33,ord34,ord35,ord36,ord37,ord38,ord39,ord40,ord41,ord42,ord43,ord44,ord45,ord46,ord47,ord48,ord49,ord50,ord51,ord52,ord53,ord54,ord55,
      vso2,admid,attid,refid,flag,ttranscode,dtranscode,
      survey,person,withdraw,ward2,rntimerset,dept,broselow,
      anycode1,anycode2,anycode3,anycode4,anycode5,anycode6,anycode7,anycode8,
      bilstatus,deptdate,dispo,naalert,follow,cbreason,prevcbstatus,prevcbreason,
      diagnosis,cms,tstatus,regperson,bilstatus2,facilitycoder,profeecoder,id_image)
     VALUES('$patibex','','',0,'','','','Keycollide','Testing','A',
      'testbed1',0,0,0,0,'','','','','',
      0,0,0,0,
      '',$site,4,'','','E','','','',
      '','','','N','','','0','0','N','',
      0,'','','','','','','',
      1171549119,'',1171549119,'','','','testward','',
      '','','','','','','','','','',
      '','','','','','','','','','',
      '','','','','','','',
      '','','','','','','', '','','','','','','','','','',
      '','','','','','','','','','','','',
      '','','','','','','',
      '','','N','',0,'test','',
      '','','','','','','','',
      '','200702150818',0,'','','','','',
      '','','22',0,'',0,0,'')];
      
$db->execute($sql);

my $pathash = $db->select_row("select * from pat where ibex = '$patibex'");

my @losecslist;
## The best way for a key collision to happen (without passing in the losecs value) is to insert
##  a whole lotta trx entries in succession.  
my $name = "Testing for Key Collision";
my $old_time = IBEX::Time::subtract_minutes(10);
for (1 .. 75){
  my $details = {'name' => "$name $_", 'service' => '0', 'type' => 'S'};
  if ($_ > 40) {
    $details->{'trxdate'} = $_ > 50 ? $patibex : $old_time;
    $details->{'sysdate'} = $old_time;
    $details->{'thrudate'} = IBEX::Time::timestamp_no_seconds();
  }
  my $losecs;
  if ($_ > 50) {
    $details->{'sysdate'} = 0;
    local *IBEX::Time::timestamp = sub {
      return 0;
    };
    $losecs = IBEX::Transaction::add_transaction($db, $site, $patibex, 0, $pathash, $details, {'testing' => 1, 'nowlr' => 1});    
  } else {
    $losecs = IBEX::Transaction::add_transaction($db, $site, $patibex, 0, $pathash, $details, {'testing' => 1, 'nowlr' => 1});
  }
  push @losecslist, $losecs;
  ok($losecs, 'Successfully insert multiple trx entries');
  if ($_ > 40) {
    my $res = $db->select_row('SELECT * FROM trx WHERE ibex=? AND site=? AND losecs=?', $patibex, $site, $losecs);
    is($res->{'sysdate'}, $details->{'sysdate'}, 'Entry used provided system time');
    is($res->{'trxdate'}, substr($details->{'trxdate'}, 0, 12), 'Entry used provided trxdate');
    is($res->{'thrudate'}, $details->{'thrudate'}, 'Entry used provided thrudate');
      
  }
}

foreach my $usedlosecs (@losecslist){
  my %optionshash;
  $optionshash{'losecs'}  = $usedlosecs;
  $optionshash{'testing'} = 1;
  $optionshash{'nowlr'}   = 1;
  $optionshash{'keycollide'} = 0;
  $optionshash{'yesroll'} = 1;
  my $newlosecs = IBEX::Transaction::add_transaction($db, $site, $patibex, 0, $pathash, {'name' => "Testing for Key Collision losecs:$_", 'service' => '0', 'type' => 'S'}, \%optionshash);
  ok( $newlosecs == 0, "Successfully reports adding transaction failure");
}

## test 19 DTFL DELETED TEST
$deldtfl = 1 if unlink $DF;
ok($deldtfl,'DTFL DELETED TEST'); 

$options{'nowlr'} = 0;
$options{'testing'} = 1;
$trxhash{'service'} = 7;
my $db_empty = '';
## test nowlr error cases - no database
ok(!IBEX::Transaction::add_transaction($db_empty, $site, $ibex, $user, \%pat, \%trxhash,\%options),'Failure on invalid db handle');
my $data = read_dtfl($DF);
like($data, qr/The database handle has not been passed into the Transaction routine/, 'Proper error message used');
unlink $DF;

my $site_bad = 'xyz';
my $df_temp_dir = $ROOT . 'inc' . $IBEX::DIR . $site_bad;
IBEX::Utils::create_directory($df_temp_dir);
## test nowlr error cases - bad site
ok(!IBEX::Transaction::add_transaction($db, $site_bad, $ibex, $user, \%pat, \%trxhash,\%options),'Failure on invalid site');
my $DF_TEMP = $df_temp_dir . $IBEX::DIR . 'dtfl.txt';
my $data = read_dtfl($DF_TEMP);
like($data, qr/An invalid site number has been passed into the Transaction routine/, 'Proper error message used');
unlink $DF_TEMP;
rmdir($df_temp_dir);

my $ibex_bad = '9999999999';
## test nowlr error cases - bad ibex
ok(!IBEX::Transaction::add_transaction($db, $site, $ibex_bad, $user, \%pat, \%trxhash,\%options),'Failure on invalid ibex');
my $data = read_dtfl($DF);
like($data, qr/An invalid Ibex number has been passed into the Transaction routine/, 'Proper error message used');
unlink $DF;

my $ibex_bad = 'a';
## test nowlr error cases - bad ibex
ok(!IBEX::Transaction::add_transaction($db, $site, $ibex_bad, $user, \%pat, \%trxhash,\%options),'Failure on invalid ibex');
my $data = read_dtfl($DF);
like($data, qr/An invalid Ibex number has been passed into the Transaction routine/, 'Proper error message used');
unlink $DF;

my $user_bad = 'A1';
## test nowlr error cases - bad user
ok(!IBEX::Transaction::add_transaction($db, $site, $ibex, $user_bad, \%pat, \%trxhash,\%options),'Failure on invalid user');
my $data = read_dtfl($DF);
like($data, qr/An invalid user number has been passed into the Transaction routine/, 'Proper error message used');
unlink $DF;

{
  my $wlr;
  local *IBEX::Utils::wlr = sub {
    $wlr = shift;
    return;
  };
    
  $options{'nowlr'} = 0;
  $options{'testing'} = 0;
  
  ok(!IBEX::Transaction::add_transaction($db, $site, $ibex, $user_bad, \%pat, \%trxhash,\%options),'Failure on invalid user');
  my $data = read_dtfl($DF);
  like($data, qr/An invalid user number has been passed into the Transaction routine/, 'Proper error message used');
  unlink $DF;
  is($wlr, 'F', 'Tiger error triggered on failure');  
  $options{'nowlr'} = 0;
  $options{'testing'} = 1;
}

$trxhash{'name'} = '';
## test nowlr error cases - no name
ok(!IBEX::Transaction::add_transaction($db, $site, $ibex, $user, \%pat, \%trxhash,\%options),'Failure on invalid name');
my $data = read_dtfl($DF);
like($data, qr/Name has not been passed into the Transaction routine/, 'Proper error message used');
unlink $DF;

$trxhash{'service'} = 'B4';
$trxhash{'name'} ='Patient being registered';
## test nowlr error cases - invalid service
ok(!IBEX::Transaction::add_transaction($db, $site, $ibex, $user, \%pat, \%trxhash,\%options),'Failure on invalid service');
my $data = read_dtfl($DF);
like($data, qr/An invalid service has been passed into the Transaction routine/, 'Proper error message used');
unlink $DF;

$trxhash{'service'} = 7;
$trxhash{'type'} ='';
## test nowlr error cases - no type
ok(!IBEX::Transaction::add_transaction($db, $site, $ibex, $user, \%pat, \%trxhash,\%options),'Failure on invalid type');
my $data = read_dtfl($DF);
like($data, qr/Type has not been passed into the Transaction routine/, 'Proper error message used');
unlink $DF;

#$trxhash{'type'} = 'S';
$trxhash{'trxdate'} = 'trxdate';
## test nowlr error cases - invalid trx date
## this error can only be seen when another error simultaneously occurs
ok(!IBEX::Transaction::add_transaction($db, $site, $ibex, $user, \%pat, \%trxhash,\%options),'Failure on invalid trx date');
my $data = read_dtfl($DF);
like($data, qr/An invalid trxdate/, 'Proper error message used');
unlink $DF;

$trxhash{'thrudate'} = 'thrudate';
$trxhash{'trxdate'} = '';
## test nowlr error cases - invalid thru date
## this error can only be seen when another error simultaneously occurs
ok(!IBEX::Transaction::add_transaction($db, $site, $ibex, $user, \%pat, \%trxhash,\%options),'Failure on invalid thru date');
my $data = read_dtfl($DF);
like($data, qr/An invalid thrudate/, 'Proper error message used');
unlink $DF;

$trxhash{'type'} = 'F';
$trxhash{'thrudate'} = '0';
## test nowlr error cases - invalid thru date
## this error can only be seen when another error simultaneously occurs
ok(!IBEX::Transaction::add_transaction($db, $site, $ibex, $user, \%pat, \%trxhash,\%options),'Failure on invalid thru date');
my $data = read_dtfl($DF);
like($data, qr/\S/, 'Failure stored');
unlink $DF;

{
  my $wlr;
  local *IBEX::Utils::wlr = sub {
    $wlr = shift;
    return;
  };
    
  $options{'nowlr'} = 0;
  $options{'testing'} = 0;
  
  ok(!IBEX::Transaction::add_transaction($db, $site, $ibex, $user, \%pat, \%trxhash,\%options),'Failure on invalid thru date');
  my $data = read_dtfl($DF);
  like($data, qr/\S/, 'Failure stored');
  unlink $DF;
  is($wlr, 'F', 'Tiger error triggered on failure');  
}

foreach my $tbl ('trx', 'pat') {
  my $sql = "DELETE FROM $tbl WHERE site=? AND ibex IN (?,?)";
  $db->execute($sql, $site, $patibex, $ibex);
}

sub read_dtfl { 
  my $dtfl = shift;
  
  my $data;
  open my $dtfl_fh, '<', $dtfl;
  read $dtfl_fh, $data, 100;
  close $dtfl_fh;
  
  return $data;
}