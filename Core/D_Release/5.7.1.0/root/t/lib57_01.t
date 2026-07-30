# tests for IBEX::LYNXCODES class
use Test::More 'no_plan';
use TestMethods;

END{ cleanup(); }
$SIG{INT} = sub { exit; };
$SIG{BREAK} = sub { exit; };
$SIG{TERM} = sub { exit; };

use_ok('IBEX::DB');
use_ok('IBEX::LynxAPI');
use_ok('IBEX::OrgOptions');
use_ok('IBEX::Utils');
require_ok('lib34.ibx');
require_ok('lib57.ibx');

my $db = IBEX::DB->create();

my $patibex = '19761114103113';
my $patsite = 255;
my $org = $db->select_row('SELECT * FROM org WHERE site=?', $patsite);
my $root = get_root();

my $arrival_code = '54101';
my $disposition_code = '54503';
my $svc_code_1 = 'CCM105';
my $svc_code_2 = '3105055';
my $user_num = 1685;

is(IBEX::LYNXCODES->new(undef, undef), 0, 'No object from bad parameters');
is(IBEX::LYNXCODES->new('', ''), 0, 'No object from bad parameters');
is(IBEX::LYNXCODES->new('A', 'B'), 0, 'No object from bad parameters');
is(IBEX::LYNXCODES->new($patibex . '00', 1), 0, 'No object from bad parameters');
is(IBEX::LYNXCODES->new($patibex . 'A', 1), 0, 'No object from bad parameters');
is(IBEX::LYNXCODES->new(undef, 1), 0, 'No object from bad parameters');
is(IBEX::LYNXCODES->new('', 1), 0, 'No object from bad parameters');
is(IBEX::LYNXCODES->new($patibex,$patsite), 0, 'No object from good params w/o existing ibex');

my $hst = get_test_patient({'site' => $patsite}, 1)->get_all_fields();
isa_ok(IBEX::LYNXCODES->new($hst->{'ibex'},$patsite), 'IBEX::LYNXCODES', 'IBEX::LYNXCODES object returned for hst patient');

$db->execute("CREATE TABLE #idx (
            [type] [char] (2) NOT NULL ,
            [site] [tinyint] NOT NULL ,
            [id] [char] (20) NOT NULL ,
            [status] [char] (1) NOT NULL ,
            [name] [char] (40) NOT NULL ,
            [misc] [char] (160) NULL ,
            [misc2] [varchar] (80) NULL,
            [misc3] [varchar] (25) NULL,
          ) ON [PRIMARY]");

$db->execute("insert into #idx values ('L6',$patsite,'54110','A','Routine',1,'','')");
$db->execute("insert into #idx values ('L6',$patsite,'$arrival_code','A','BLS/Police',2,'','')");
$db->execute("insert into #idx values ('L6',$patsite,'54102','A','ALS',3,'','')");

$db->execute("insert into #idx values ('LE',$patsite,'54510','A','Routine',1,'','')");
$db->execute("insert into #idx values ('LE',$patsite,'54501','A','Immediate Referral',2,'','')");
$db->execute("insert into #idx values ('LE',$patsite,'54502','A','Transfer',3,'','')");
$db->execute("insert into #idx values ('LE',$patsite,'54502','A','Skilled Nursing Facility',3,'','')");
$db->execute("insert into #idx values ('LE',$patsite,'54502','A','Return to Hospital',3,'','')");
$db->execute("insert into #idx values ('LE',$patsite,'$disposition_code','A','Admit Observation',4,'','')");
$db->execute("insert into #idx values ('LE',$patsite,'$disposition_code','A','Admit Inpatient',4,'','')");
$db->execute("insert into #idx values ('LE',$patsite,'$disposition_code','A','Admit Outpatient',4,'','')");
$db->execute("insert into #idx values ('LE',$patsite,'54504','A','Admit ICU',5,'','')");
$db->execute("insert into #idx values ('LE',$patsite,'54504','A','Admit Air Transport',5,'','')");
$db->execute("insert into #idx values ('LE',$patsite,'54504','A','Admit ALS',5,'','')");
$db->execute("insert into #idx values ('LE',$patsite,'54505','A','Patient Expired',6,'','')");

$db->execute("insert into #idx values ('LP',$patsite,'54301','A','Consult MD',1,'','')");
$db->execute("insert into #idx values ('LP',$patsite,'54302','A','Consult Social Services',2,'','')");
$db->execute("insert into #idx values ('LP',$patsite,'54302','A','Consult Ancillary Services',2,'','')");
$db->execute("insert into #idx values ('LP',$patsite,'54303','A','Psychiatric Crisis',3,'','')");
$db->execute("insert into #idx values ('LP',$patsite,'54303','A','Social Crisis',3,'','')");
$db->execute("insert into #idx values ('LP',$patsite,'54304','A','Restraints',4,'','')");

$db->execute("insert into #idx values ('LO',$patsite,'54201','A','Lab tests',1,'','')");
$db->execute("insert into #idx values ('LO',$patsite,'54202','A','Plain Film x-rays',2,'','')");
$db->execute("insert into #idx values ('LO',$patsite,'54203','A','EKG/RT/Ancillary Services',3,'','')");
$db->execute("insert into #idx values ('LO',$patsite,'54204','A','CT/MRI/Ultrasound',4,'','')");
$db->execute("insert into #idx values ('LO',$patsite,'54205','A','Access Old Records',5,'','')");

$db->execute("insert into #idx values ('LC',$patsite,'54601','A','30 min Critical Care Management',1,'','')");
$db->execute("insert into #idx values ('LC',$patsite,'54404','A','Critical Care notes',2,'','')");

$db->execute("insert into #idx values ('LA',$patsite,'54410','A','Triage Only',1,'0|0','')");
$db->execute("insert into #idx values ('LA',$patsite,'54401','A','1-2 Assessments',2,'1|2','')");
$db->execute("insert into #idx values ('LA',$patsite,'54402','A','3-5 Assessments',3,'3|5','')");
$db->execute("insert into #idx values ('LA',$patsite,'54403','A','6 or more Assessments',4,'6|111111','')");

my $visitsvc = $db->select_row("SELECT visitsvc FROM org WHERE site=1")->{'visitsvc'};
$db->execute("UPDATE org SET nctcs=$patsite,ttrancs=$patsite,exitcs=$patsite,svccs=$patsite,visitsvc=$visitsvc WHERE site=$patsite");

# TEST1
my $code = IBEX::LYNXCODES->ARRIVAL_TYPE;
is(IBEX::LYNXCODES->LYNXPREFIX.$code, 'L6', "TEST1: Looking for lynx type for triage transport");
check_codes($code,'Triage Transport');

# TEST2
my $code = IBEX::LYNXCODES->DISPO_TYPE;
is(IBEX::LYNXCODES->LYNXPREFIX.$code, 'LE', "TEST2: Looking for lynx type for Disposition");
check_codes($code,'Disposition');

# TEST3
my $code = IBEX::LYNXCODES->ORDER_TYPE;
is(IBEX::LYNXCODES->LYNXPREFIX.$code, 'LO', "TEST3: Looking for lynx type for Order Management");
check_codes($code,'Order Management');

# TEST4
my $code = IBEX::LYNXCODES->PROCESS_TYPE;
is(IBEX::LYNXCODES->LYNXPREFIX.$code, 'LP', "TEST4: Looking for lynx type for Process Management");
check_codes($code,'Process Management');

# TEST5
my $code = IBEX::LYNXCODES->CRITICAL_TYPE;
is(IBEX::LYNXCODES->LYNXPREFIX.$code, 'LC', "TEST5: Looking for lynx type for Critical Care");
check_codes($code,'Critical Care');

# TEST6
my $code = IBEX::LYNXCODES->RNASSESS_TYPE;
is(IBEX::LYNXCODES->LYNXPREFIX.$code, 'LA', "TEST6: Looking for lynx type for Nursing Assessment");
check_codes($code,'Nursing Assessment');

my %table_inserts = (
  'idx' => [
    {
      'type'   => '6',
      'site'   => $patsite,
      'id'     => 'FD',
      'status' => 'A',
      'name'   => 'Fire Dept Amb',
      'misc'   => '',
      'misc2'  => $arrival_code,
    },
    {
      'type'   => 'E',
      'site'   => $patsite,
      'id'     => 'ADM',
      'status' => 'A',
      'name'   => 'Admission',
      'misc'   => '',
      'misc2'  => $disposition_code,
    },
  ],
  'pat' => [
    {
      'fname' => 'Test',
      'lname' => 'Lynx',
      'medrec' => '',
      'acctnum' => '',
      'mname' => '',
      'ward' => 'WAIT',
      'exitcode' => 'ADM',
      'weight' => '.0',
      'dept' => 'ED',
      'bed'  => '',
      'rntimer' => '1195057873',
      'withdraw' => 'N',
      'person' => '',
      'resident' => 0,
      'doctor'   => 0,
      'primarynurse' => 0,
      'triagenurse' => 0,
      'chargenurse' => 0,
      'language' => '',
      'race'     => '',
      'ssn'      => '',
      'acuity'   => 0,
      'readytogo' => 'N',
      'concode'  => '',
      'admitarea' => 'ED',
      'admitroom' => '1',
      'eun' => 'NEW',
      'ttranscode' => 'FD',
      'gender' => '',
      'ibex' => $patibex,
      'site' => $patsite,
      'dob' => '',
      'admitday' => '3',
      'age' => '1',
      'ageunits' => 'Y',
    },
  ],
  'trx' => [
    {
      'bed'        => '',
      'nurse'      => '0',
      'dept'       => 'ED',
      'ward'       => 'WAIT',
      'extender'   => '0',
      'doctor'     => '0',
      'resident'   => '0',
      'drextender' => '0',
      'sysdate'    => '20071114110818',
      'trxdate'    => '200711141108',
      'status'     => 'A',
      'lmrp'       => 'N',
      'tid'        => '',
      'face'       => 'S',
      'mins'       => '0',
      'cr'         => 'N',
      'thrudate'   => '',
      'rvu'        => '0',
      'cpt'        => '99292',
      'usr'        => $user_num,
      'alienkey'   => $svc_code_1,
      'usrchg'     => '0',
      'svctype'    => '1741',
      'amt'        => '.00',
      'trxday'     => '3',
      'apc'        => '',
      'ibex'       => $patibex,
      'lvlpts'     => '0',
      'name'       => '105 - Above',
      'dispense'   => '',
      'service'    => '210',
      'qty'        => '1',
      'datechg'    => '',
      'riskgreen'  => '',
      'losecslink' => '0',
      'riskred'    => '',
      'site'       => $patsite,
      'type'       => 'Q',
      'losecs'     => '2622',
    },
    {
      'bed'        => '',
      'nurse'      => '0',
      'dept'       => 'ED',
      'ward'       => 'WAIT',
      'extender'   => '0',
      'doctor'     => '0',
      'resident'   => '0',
      'drextender' => '0',
      'sysdate'    => '20071114111250',
      'trxdate'    => '200711141112',
      'status'     => 'A',
      'lmrp'       => 'N',
      'tid'        => '',
      'face'       => 'N',
      'mins'       => '0',
      'cr'         => 'N',
      'thrudate'   => '',
      'rvu'        => '0',
      'cpt'        => '',
      'usr'        => $user_num,
      'alienkey'   => $svc_code_2,
      'usrchg'     => '0',
      'svctype'    => '47',
      'amt'        => '.00',
      'trxday'     => '3',
      'apc'        => '',
      'ibex'       => $patibex,
      'lvlpts'     => '0',
      'name'       => 'Abr -- Audiologic',
      'dispense'   => '',
      'service'    => '210',
      'qty'        => '1',
      'datechg'    => '',
      'riskgreen'  => '',
      'losecslink' => '0',
      'riskred'    => '',
      'site'       => $patsite,
      'type'       => 'Q',
      'losecs'     => '3165',
    },
  ],
  'svc' => [
    {
      'code'          => $svc_code_1,
      'status'        => 'A',
      'site'          => $patsite,
      'name'          => '105 - Above',
      'usrchg'        => $user_num,
      'usradd'        => $user_num,
      'datechg'       => '200711121324',
      'dateadd'       => '200711121324',
      'Lynx_Category' => '54601',
    },
    {
      'code'          => $svc_code_2,
      'status'        => 'A',
      'site'          => $patsite,
      'name'          => 'Abr -- Audiologic',
      'usrchg'        => $user_num,
      'usradd'        => $user_num,
      'datechg'       => '200711121324',
      'dateadd'       => '200711121324',
      'Lynx_Category' => '54203',
    },
  ],
);
foreach my $tbl (keys %table_inserts) {
  foreach my $data (@{$table_inserts{$tbl}}) {
    table_insert($tbl, $data);
  }
}

my $obj = IBEX::LYNXCODES->new($patibex,$patsite);
isa_ok($obj, "IBEX::LYNXCODES", 'Return from constructor w/ good parameters');

$db->execute('UPDATE org SET svccs=? WHERE site=?', 1, $patsite);

# TEST7
my $tcode = $obj->get_arrivalcode();
is($tcode, $arrival_code, "TEST7: Got the mapped lynx code from triage transport code");

# TEST8
my $dcode = $obj->get_dispositioncode();
is($dcode, $disposition_code, "TEST8: Got the mapped lynx code from disposition code");

# TEST9
my %svccodes = map { $_ => 1 } $obj->get_servicecode();
my @codes;
my $sql = 'SELECT alienkey FROM trx WHERE ibex=? AND site=? AND type=? AND status<>? AND cr<>?';
while (my $ak = $db->select_rows($sql, $patibex, $patsite, 'Q', 'I', 'Y')) {
  push @codes, $ak->{'alienkey'};
}
my %exp_svccodes;
foreach my $code (@codes) {
  my $sql = 'SELECT Lynx_Category FROM svc WHERE code=? AND site=?';
   $exp_svccodes{$db->select_row($sql, $code, $patsite)->{'Lynx_Category'}} = 1;
}
is_deeply(\%svccodes, \%exp_svccodes, "TEST9: Got the mapped service codes for the patient.");

# TEST10
my ($pat_rnassess_code, $pat_rnassess_cnt) = $obj->get_rnassess();
unless(is($pat_rnassess_code, 54402, "TEST10: Got the mapped lynx code from rn assessment code")) {
  diag("Patient has $pat_rnassess_cnt assessments");
}

# TEST11
# Now change the chart file to have more assessments, and expect a different code.
my $EMR = IBEX::EMR->new($patsite, $patibex);
my $chart = $EMR->{'emr_file'};
my $dir = $chart;
$dir =~ s/\d{14}\.txt$//;
IBEX::Utils::create_directory($dir);
open my $f, '<', $chart;
my @chart_lines = <$f>;
close $f;

my %ncts;
open my $f, '>', $chart;
while(<DATA>) {
  my $line = $EMR->emr_line($_);
  if ($line->{'nct'} >= IBEX::LYNXCODES::RNASSESS_MIN() && 
      $line->{'nct'} <= IBEX::LYNXCODES::RNASSESS_MAX()) {
    $ncts{$line->{'nct'}}->{$line->{'part'}} = 1;
  }
  print $f $_;
}
close $f;

my $default_nct = $db->select_row('SELECT TOP 1 * FROM nct');
delete $default_nct->{'id'};
$default_nct->{'site'} = $patsite;
$default_nct->{'status'} = 'A';
my (@ncts_orig, @ncts_remove);
foreach my $num (keys %ncts) {
  my $sql = 'SELECT lynxnote,id FROM nct WHERE num=? AND hname=? AND site=?';
  foreach my $part (keys %{$ncts{$num}}) {
    my $cur = $db->select_row($sql, $num, $part, $patsite);
    if ($cur->{'id'}) {
      push(@ncts_orig, $cur);
    } else {
      my %new_nct = %{$default_nct};
      $new_nct{'num'} = $num;;
      $new_nct{'hname'} = $part;
      table_insert('nct', \%new_nct);
      push(@ncts_remove, \%new_nct);
    }    
    $db->execute('UPDATE nct SET lynxnote=? WHERE num=? AND hname=? AND site=?', 'Y', $num, $part, $patsite);
  }
}

my ($pat_rnassess_code, $pat_rnassess_cnt) = $obj->get_rnassess();
is($pat_rnassess_code, 54402, "TEST11: Got the mapped lynx code from rn assessment code");

# IBEX::CODING
is(IBEX::Coding->new(undef, $patibex), undef, "No IBEX::Coding object with undef site");
is(IBEX::Coding->new(0, $patibex), undef, "No IBEX::Coding object with 0 site");

my $visit_sql = 'UPDATE org SET mdvisitsvc=?, visitsvc=?, gotord=?, gotrad=? WHERE site=?';
$db->execute($visit_sql, 0, 0, 'N', 'N', $patsite);
my $chtobj = IBEX::Coding->new($patsite);
ok(!$chtobj->{'mdvisitname'}, 'No MD visit name information');
$db->execute($visit_sql, 0, $visitsvc, $org->{'gotord'}, $org->{'gotrad'}, $patsite);

$chtobj->set_patient($patibex);
is($chtobj->get_patient()->{'ibex'}, $patibex, "Patient set with valid ibex");

my $sql = "SELECT DISTINCT num,site FROM grp WHERE type IN(?,?) AND num IN(SELECT DISTINCT num FROM cde WHERE status='A') ORDER BY site";
my $res = $db->select_row($sql, 'S', 'S');
if ($res->{'num'}) {
  my $update_sql = 'UPDATE org SET svccs=?, mdvisitsvc=?, gotord=?, gotrad=? WHERE site=?';
  $db->execute($update_sql, $res->{'site'}, $res->{'num'}, 'N', 'S', $patsite);
  my $chtobj = IBEX::Coding->new($patsite);
  ok($chtobj->{'mdvisitname'}, 'Found MD visit name information');
  
  $chtobj->set_patient($patibex);
  is($chtobj->get_patient()->{'ibex'}, $patibex, "Patient set with valid ibex");

  my $res = $db->select_row($sql, 'I', 'C');
  if ($res->{'num'}) {
    $db->execute($update_sql, $res->{'site'}, $res->{'num'}, 'S', 'N', $patsite); 
    my $chtobj = IBEX::Coding->new($patsite);
    ok($chtobj->{'mdvisitname'}, 'Found MD visit name information');
  }

  $db->execute($update_sql, 1, $org->{'mdvisitsvc'}, $org->{'gotord'}, $org->{'gotrad'}, $patsite);
}

my $opts = $org->{'opts'};
substr($opts, IBEX::OrgOptions::EM_LEVEL_CALC_ALL(), 1, IBEX::OrgOptions::NO());
my $chtobj = IBEX::Coding->new($patsite);
$chtobj->{'org_opts'} = IBEX::OrgOptions->new($opts);
is($chtobj->get_patient(), undef, "No patient set without ibex");
is($chtobj->get_tiptext(), undef, 'No tiptext without EM_LEVEL_CALC_ALL set');

$chtobj->set_suggested_level(1);
is($chtobj->{'patient'}{'lvlsuggest'}, undef, 'Did not set the suggested level w/o patient');
delete $chtobj->{'patient'};

is($chtobj->hide_md_level_buttons(), undef, 'Expected return from hide_md_level_buttons()');
is($chtobj->hide_md_level_buttons(1), 1, 'Expected return from hide_md_level_buttons(1)');
is($chtobj->hide_md_level_buttons(0), 0, 'Expected return from hide_md_level_buttons(0)');

substr($opts, IBEX::OrgOptions::EM_LEVEL_CALC_ALL(), 1, IBEX::OrgOptions::YES());
$chtobj->{'org_opts'} = IBEX::OrgOptions->new($opts);

my $sql = 'SELECT DISTINCT misc2, misc FROM idx WHERE type = ? AND site = ?';
my %levels = (IBEX::OrgOptions::POINT_ADDITION() => 'Point-based');
while (my $res = $db->select_rows($sql, 'LV', 1)) {
  $levels{$res->{'misc2'}} = $res->{'misc'};
}
$chtobj->{'tiptext'} = \%levels;
my $tiptext = $chtobj->get_tiptext();
foreach my $tt (split(/\n/, $tiptext)) {
  next if ($tt =~ /Facility Level Model/);
  my $name = $tt;
  $name =~ s/:\s*$//;
  like($tt, qr/:\s*$/, 'No suggested level displayed');
  ok((grep { $_ eq $name } values %levels), 'Name exists in levels information');
}
$chtobj->{'tiptext'}->{'foobar'} = '';
my $tiptext = $chtobj->get_tiptext();
like($tiptext, qr/^\s*:\s*No Level Suggested/im, 'Found "No Level Suggested" tiptext');

$chtobj->set_patient('A');
is($chtobj->get_patient(), undef, "No patient set without valid ibex");
$chtobj->set_patient('20101208');
is($chtobj->get_patient(), undef, "No patient set without valid ibex");
$chtobj->set_patient('20101208A');
is($chtobj->get_patient(), undef, "No patient set without valid ibex");
is($chtobj->get_level_pts(), undef, "No level points without patient");

$chtobj->set_patient($patibex);
is($chtobj->get_patient()->{'ibex'}, $patibex, "Patient set with valid ibex");

my $chtobj = IBEX::Coding->new($patsite, $patibex);
is($chtobj->{'site'}, $patsite, 'Site set correctly in chart object');
is($chtobj->{'patient'}{'ibex'}, $patibex, 'IBEX set correctly in chart object');
is($chtobj->get_patient()->{'ibex'}, $patibex, 'IBEX retrieved correctly from chart object');

# what to do with get_level_pts()?
my $lvl_pts = $chtobj->get_level_pts();
ok((($lvl_pts eq undef) or ($lvl_pts == 0)), 'Level pts retrieved correctly from chart object');
isa_ok($chtobj->get_level_pts('ICD9'), ref {}, "get_level_pts returns hash ref when types are provided");
is($chtobj->get_sorted_rn_levels()->{'display_rn_levels'}, 1, 'Sorted rn levels retrieved correctly from chart object');
is($chtobj->get_sorted_md_levels()->{'display_md_levels'}, 1, 'Sorted md levels retrieved correctly from chart object');

my $sql = 'SELECT code FROM svc WHERE site=? AND status in(?,?) AND svctype=? AND code>?';
my $lvl = 'S' . $db->select_row($sql, 1, 'A', 'H', $visitsvc, ' ')->{'code'};
$chtobj->set_suggested_level($lvl);
is($chtobj->{'patient'}{'lvlsuggest'}, $lvl, 'Successfully set the suggested level');

is($chtobj->get_visitsvc(), $visitsvc, 'visitsvc retrieved correctly from chart object');

# what to do with visit_lvl_sent()?
is($chtobj->visit_lvl_sent(), undef, 'visit level sent retrieved correctly from chart object');
my $pat = $db->select_row('SELECT resident,doctor,primarynurse,extender,drextender,ward,dept,bed FROM pat WHERE ibex=? AND site=?', $patibex, $patsite);
$chtobj->store_diff_level($lvl, $user_num, $pat);

# IBEX::LynxAPI
my $test_org = $db->select_row('SELECT * FROM org WHERE site=?', 1);
$test_org->{'gender_map'} = substr($test_org->{'opts'}, 93, 1);
my $pat = $db->select_row('SELECT TOP 1 ibex,gender,age FROM pat WHERE site=? AND LEN(gender)=? AND age>?', 1, 1, 0);

is(IBEX::LynxAPI->new(undef, $pat->{'ibex'}), undef, "No IBEX::LynxAPI object without site");
is(IBEX::LynxAPI->new(), undef, "No IBEX::LynxAPI object without site and patient");
is(IBEX::LynxAPI->new(1), undef, "No IBEX::LynxAPI object without patient");
is(IBEX::LynxAPI->new('A', $pat->{'ibex'}), undef, "No IBEX::LynxAPI object with non-numeric site");
is(IBEX::LynxAPI->new(1, 'A'), undef, "No IBEX::LynxAPI object with non-numeric patient");
is(IBEX::LynxAPI->new(1, 20101208), undef, "No IBEX::LynxAPI object without valid ibex length");
is(IBEX::LynxAPI->new(1, 99999999999999), undef, "No IBEX::LynxAPI object when patient cannot be found");

my $no_gender = $db->select_row('SELECT TOP 1 ibex,site FROM pat WHERE LEN(gender)=? AND age>?', 0, 0);
is(IBEX::LynxAPI->new($no_gender->{'site'}, $no_gender->{'ibex'}), undef, "No IBEX::LynxAPI object when patient has no gender");
my @errors = IBEX::LynxAPI::get_errors();
like($errors[0], qr/patient gender is required/i, 'Gender required error message set');

my $no_age = $db->select_row('SELECT TOP 1 ibex,site FROM pat WHERE LEN(gender)>? AND age=?', 0, 0);
is(IBEX::LynxAPI->new($no_age->{'site'}, $no_age->{'ibex'}), undef, "No IBEX::LynxAPI object when patient has no age");
my @errors = IBEX::LynxAPI::get_errors();
like($errors[0], qr/patient age is required/i, 'Age required error message set');

my $gender_sql = "UPDATE pat SET gender=? WHERE ibex=? AND site=?";
$db->execute($gender_sql, 'U', $no_gender->{'ibex'}, $no_gender->{'site'});
$lynx_api = IBEX::LynxAPI->new($no_gender->{'site'}, $no_gender->{'ibex'});
is($lynx_api->{'gender'}, $test_org->{'gender_map'}, "Unknown gender patient received mapped gender");

$db->execute($gender_sql, 'O', $no_gender->{'ibex'}, $no_gender->{'site'});
$lynx_api = IBEX::LynxAPI->new($no_gender->{'site'}, $no_gender->{'ibex'});
is($lynx_api->{'gender'}, $test_org->{'gender_map'}, "Other gender patient received mapped gender");

$db->execute($gender_sql, '', $no_gender->{'ibex'}, $no_gender->{'site'});

my $hst = $db->select_row('SELECT TOP 1 ibex,gender,age FROM hst WHERE site=? AND gender>? AND age>?', 1, ' ', 0);
$lynx_api = IBEX::LynxAPI->new(1, $hst->{'ibex'});
isa_ok($lynx_api, 'IBEX::LynxAPI', 'Got IBEX::LynxAPI object back w/ proper (hst) params');

$lynx_api = IBEX::LynxAPI->new(1, $pat->{'ibex'});
isa_ok($lynx_api, 'IBEX::LynxAPI', 'Got IBEX::LynxAPI object back w/ proper (pat) params');

delete $lynx_api->{'ibex'};
is($lynx_api->calculate_level(), undef, 'calculate_level returns undef without ibex');
$lynx_api->{'errors'} = ['An error'];
my @errors = $lynx_api->get_errors();
is($errors[-1], 'An error', 'Error added to object');
delete $lynx_api->{'errors'};
my @errors = $lynx_api->get_errors();
is($errors[0], undef, 'Got errors back, but no errors are present');

$lynx_api->{'ibex'} = $pat->{'ibex'};

# what to do with get_status()?
is($lynx_api->get_status(), undef, 'Got the status from the LynxAPI object');
is($lynx_api->get_timeout_cpt(), IBEX::Coding::TIMEOUT_CPT(), 'Successfully returned the timeout cpt from the LynxAPI object');
my $error = IBEX::LynxAPI->TRANSPORT_ERROR_TYPE;
$lynx_api->_add_error( $error );
is(($lynx_api->get_errors())[0], $error, 'Got errors from the LynxAPI object');
$error = 'Error';
@IBEX::LynxAPI::errors = ($error);
is((IBEX::LynxAPI::get_errors())[0], $error, 'Got errors from the LynxAPI package when an object was not provided');

my $error_log = $root . '\\inc\\' . $patsite . '\\lynxerror.log';
my $error_log_backup = $error_log . '.bak';
my $error_msg = "Error_Msg";
my $error_type = "Error_Type";

rename($error_log, $error_log_backup) if (-e $error_log);
ok(!-e $error_log, "Error log does not exist");
ok(IBEX::LynxAPI::lynx_error($root, $patsite, $error_msg, $error_type), 'Called lynx_error() successfully');
ok((-e $error_log && -s $error_log), "Error log exists and has content");

open my $f, '<', $error_log;
my $lines = join('', <$f>);
close $f;

like($lines, qr/<error type="$error_type">/i, "Found error type element in error log XML");
like($lines, qr/\s+$error_msg/i, "Found error message element in error log XML");

sub check_codes {
  my ($code,$desc) = @_;
  
  my $lcode = IBEX::LYNXCODES->LYNXPREFIX.$code;
  my @CODES = IBEX::LYNXCODES::get_codes($code);
  my @res_codes;
  my $prev_id = '';
  my $prev_desc = '';
  my $prev_ord = '';
  my $sql = "SELECT id,name,misc FROM #idx WHERE type='$lcode' AND site=$patsite ORDER BY id";
  while (my $idx = $db->select_rows($sql)) {
    my $id = $idx->{'id'};
    my $desc = $idx->{'name'};
    my $ord = $idx->{'misc'};
    if ($prev_id && $prev_id ne $id) {
      push @res_codes, {code_val => $prev_id, code_desc => $prev_desc, code_order => $prev_ord};
    } elsif ($prev_id eq $id) {
      $desc = $prev_desc."/".$desc;
    }
    $prev_id = $id;
    $prev_desc = $desc;
    $prev_ord = $ord;
  }
  push @res_codes, {code_val => $prev_id, code_desc => $prev_desc, code_order => $prev_ord};
  foreach(@CODES, @res_codes) {
    $_->{'code_desc'} = join('/',sort{$a cmp $b} split(/\//, $_->{'code_desc'}));
  }
  is_deeply(\@CODES, \@res_codes, "$desc codes received correctly");
  
  return;
}

sub cleanup {
  if ($db) {
    my $sql = "DELETE from idx WHERE site=? AND misc2=?";
    $db->execute($sql, $patsite, $arrival_code);
    $db->execute($sql, $patsite, $disposition_code);
    $db->execute('DELETE pat WHERE site=? AND ibex=?', $patsite, $patibex);
    $db->execute('DELETE trx WHERE site=? AND ibex=?', $patsite, $patibex);
    $db->execute('DELETE svc WHERE site=? AND code IN (?,?)', $patsite, $svc_code_1, $svc_code_2);
    $db->execute("UPDATE org SET " . join(',', map { "$_='$org->{$_}'" } keys(%{$org})) . " WHERE site=?", $patsite);

    foreach(@ncts_orig) {
      $db->execute('UPDATE nct SET lynxnote=? WHERE id=?', $_->{'lynxnote'}, $_->{'id'}); 
    }
    foreach(@ncts_remove) {
      $db->execute('DELETE FROM nct WHERE num=? AND hname=? AND site=?', @{$_}{'num','hname','site'});
    }
  }
  if ($error_log) {
    unlink($error_log);
    rename($error_log_backup, $error_log) if (-e $error_log_backup);
  }
  if (@chart_lines) {
    open my $f, '>', $chart_file;
    print $f @chart_lines;
    close $f;
  }
}

__DATA__
20100511092410:2542:|1|TRIAGE|ADMISSION|^sTRANSPORT:^TRIAGEHEADER5=Carried&^sDEPT:^TRIAGEHEADER10=Emergency&^sBED:^TRIAGEHEADER11=WAIT
20100511092410:2542:|1|TRIAGE|PATIENT|^sNAME:=Test, Vitals&^sTIME OF GREET:=&^sTIME OF CALL IN:=&^sLANGUAGE:=English&^sProtocols:=Kidney Stone Protocol&^sMedications:=No meds&^sLatex allergy:=Maybe&^sDomestic Violence:=Other&^sLanguage Barrier:=Blind&^sIsolation:=TB&^sAdmissions:=Bed Acknowledged&^sCash:=Not Applicable&^sMEDICAL RECORD NUMBER:=234523452901237198y&^sPATIENT HAS WITHDRAWN CONSENT:=Y
20100511092410:2542:::I|1|TRIAGE|PATIENT|^sIBEX NUMBER:=20100511092410
20100511092410:2542|10|FLOWSHEET|VITAL SIGNS|BP^PULSE^RESP^TEMP^PAIN^O2 SAT^TIME
20100604192316:2542|5|ADMIN|CHART VIEW|
20100604193152:2542|5|ADMIN|CHART VIEW|
20100622103009:2542:|215|AMBULANCE|AMBULANCE|^sAmbulance:=Tue Jun 22, 2010 10:30&^sComment:=Test
20110127103759:2542:::::::::::20110127103638|406|HPI ABDOMINAL PAIN|SEVERITY|^SMaximum severity is=moderate^^U^&^SCurrently=symptoms are moderate^^U^
20110128131813:2542::::37e2d200::::::22654443:20110128131805|11|FLOWSHEET||^^^^^^M01-D28-Y11 13:18
20110128131813:2542::::37e2d200::::::22654443:20110128131805|11|FLOWSHEET ATTRIBUTES||(Sitting Down)^^^^^
20110127104138:2542:::::::::::20110127103638|212|ATTENDING|NOTES|^D=I have personally seen and examined this patient.  I have fully participated in the care of this patient.  I have reviewed all pertinent clinical information, including history, physical exam and plan.
20110127150243:2542|5|ADMIN|CHART VIEW|
20110127150300:2542:::::::::::20110127150254|406|HPI ABDOMINAL PAIN|MODIFYING FACTORS FEMALE|^S^hysterec^^32=No history of hysterectomy^^U&^S^menopause=Patient has not experienced menopause^^U&^S^pregnant^^196=Pregnancy unknown at this time^^U^261665006
20110127150618:2542:::::::::::20110127150526|489|HPI LACERATION- FINGER|WOUND HEALING|^D=No wound healing impairment
20110131090115:2542:22898833|15|PRESCRIPTION|A & D|^s=Ointment : - : Topical : Quantity: *** 1 *** Unit: milliliter(s) Route: Topical Schedule: Weekly, every Monday Dispense: *** 1 ***
20110131090115:2542:22898833|15|PRESCRIPTION|NOTES|^s=">These are some notes for A and D ointment. <LF><LF>And they will break stuff. <LF><LF><LF><LT>BOOOO>a<LF>  Some<LT>LF>  <LT>LF>  <LT>LF>  <LT>LF>  more<LT>LF>  <LT>LF>  <LT>LF>  <LT>LF>  notes<LF>  No refills<LF>  May substitute<LF>  Dispense as Written
20110131090200:2542:22898833|15|PRESCRIPTION|A & D (REPRINT)|^s=Ointment : - : Topical : Quantity: *** 1 *** Unit: milliliter(s) Route: Topical Schedule: Weekly, every Monday Dispense: *** 1 ***
20110201105709:3249:22991579|210|MEDICATION SERVICE|Acetaminophen|^s=Order: Acetaminophen - <LT>B>Dose:<LT>/B> 1 milliliter(s) : Into the pooper<LF>Schedule: This <AMP> That<LF>Notes: This is an entry from the physician.<LF>Ordered by: Ray Rarey (Phys 2)<LF>Entered by: Ray Rarey (Phys 2) 2011, February 01 - A Tuesday 10:57 
20120707114317:2542:::::::::::20120707114311|1309|NURSING PROCEDURE: BLOOD TRANSFUSION|TIME|^D=Indications for procedure: low hemoglobin noted&^D^^QX1455=Consent for blood transfusion signed and witnessed&^D=Emergency consent implied
20120707114330:2543:::::::::::20120707114324|1008|NURSING PROCEDURE: SOCIAL WORK|TIME|^D=Patient has difficulty coping with Acute Illness/Hospitalization&^D=Lack of family/social supports&^D^susp=Suspicion of abuse/neglect
20120707114346:2542:::::::::::20120707114338|1223|NURSING PROCEDURE: GARDNER WELLS TONGS|TIME|^D^Identity=Patient's identity verified by&^D=Indications for procedure: spinal fracture stabilization
20120707114346:2542:::::::::::20120707114338|1223|NURSING PROCEDURE: GARDNER WELLS TONGS|SAFETY|^D^saftey1^QX1545=Side rails up&^D^saftey2^QX1544=Cart in lowest position&^D^saftey3^QX606=Family at bedside&^D^saftey4^QX1925=Call light within reach
20120707114410:2542:::::::::::20120707114406|1135|NURSING ASSESSMENT: TUBES AND PORTS|SAFETY|^D^saftey1^QX1545=Side rails up&^D^saftey2^QX1544=Cart in lowest position&^D^saftey3^QX606=Family at bedside&^D^saftey4^QX1925=Call light within reach
20110127103814:2542:::::::::::20110127103638|4006|HPI ABDOMINAL PAIN|RELIEVED BY|^h=Patient's condition relieved by&^D=remaining still^^^162483007
20110127103814:2542:::::::::::20110127103638|4006|HPI ABDOMINAL PAIN|TIME COURSE MALE|^D^^^238=Onset of symptoms reported as gradual^^U&^UOnset was=1 days ago &^D=Complaint is worse^^U&^D=Complaint is persistent^^U
