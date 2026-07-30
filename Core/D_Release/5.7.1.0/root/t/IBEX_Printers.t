# Tests the IBEX::Printers package functions
use strict;
use Test::More 'no_plan';
use TestMethods;

use_ok('IBEX::DB');
use_ok('IBEX::Printers');

my $DB = IBEX::DB->create();
ok($DB, "Database handle created");

my $site = 255;
my $dname = 'lib03test';
my $user = get_test_user($site);

my $res = $DB->select_row("SELECT num,dname FROM dvc WHERE site=$site AND dname='$dname'");
if (!$res->{'num'}) {
  $res = $DB->select_row("SELECT * FROM dvc WHERE site=1");
  $res->{'dname'} = $dname;
  delete $res->{'num'};
  delete $res->{'location'};
  $res->{'site'} = $site;
  $res->{'type'} = 'D';
  $res->{'status'} = 'Y';
  table_insert('dvc', $res);
  $res = $DB->select_row('SELECT num,dname FROM dvc WHERE site=? AND dname=?', $site, $dname);
}
my %prt_data = %{$res};

unless(ok($res->{'num'}, "Printer found")) {
  diag("Could not find/create test printer $dname on site $site. Cannot continue.");
  exit;
}

$DB->execute('DELETE FROM dvc WHERE site=? AND dname<>?', $site, $dname);

my $dept = {
  'dept'   => 'ED',
  'site'   => $site,
  'status' => 'A',  
  'name'   => 'Emergency',
  'user'   => 0,
  'date'   => '',
};

my $dept_sql = 'SELECT * FROM dept WHERE site=? AND dept=?';
$res = $DB->select_row($dept_sql, $site, $dept->{'dept'});
if (!$res->{'site'}) {
  table_insert('dept', $dept);
  $res = $DB->select_row($dept_sql, $site, $dept->{'dept'});
}

my %dept_data = %{$res};

my $area = {
  'dept'   => 'ED',
  'type'   => 'A',
  'name'   => 'Intensive Care Unit',
  'ward'   => 'ICU',
  'site'   => $site,
  'status' => 'A',
  'user'   => 0,
  'date'   => '',
};

my $ward_sql = 'SELECT * FROM ward WHERE site=? AND dept=? AND ward=?';
$res = $DB->select_row($ward_sql, $site, @{$area}{'dept','ward'});
if (!$res->{'site'}) {
  table_insert('ward', $area);
  $res = $DB->select_row($ward_sql, $site, @{$area}{'dept','ward'});
}
my %area_data = %{$res};

my %PINFO = IBEX::Printers::printer_info($DB, $site);

ok(scalar @{ $PINFO{'order'} } == 8, 'printer area count = 8');

ok($PINFO{'order'}->[0] eq 'X', "order[0]='X'");
ok($PINFO{'order'}->[1] eq 'P', "order[1]='P'");
ok($PINFO{'order'}->[2] eq 'F', "order[2]='F'");
ok($PINFO{'order'}->[3] eq 'D', "order[3]='D'");
ok($PINFO{'order'}->[4] eq 'O', "order[4]='O'");
ok($PINFO{'order'}->[5] eq 'M', "order[5]='M'");
ok($PINFO{'order'}->[6] eq 'R', "order[6]='R'");
ok($PINFO{'order'}->[7] eq 'A', "order[7]='A'");

ok($PINFO{'dbcol'}->{'X'} eq 'prn', "printer_info dbcol - X='prn'");
delete $PINFO{'dbcol'}->{'X'};
ok($PINFO{'dbcol'}->{'P'} eq 'rxprn', "printer_info dbcol - P='rxprn'");
delete $PINFO{'dbcol'}->{'P'};
ok($PINFO{'dbcol'}->{'F'} eq 'frmprn', "printer_info dbcol - F='frmprn'");
delete $PINFO{'dbcol'}->{'F'};
ok($PINFO{'dbcol'}->{'D'} eq 'disprn', "printer_info dbcol - D='disprn'");
delete $PINFO{'dbcol'}->{'D'};
ok($PINFO{'dbcol'}->{'O'} eq 'ordprn', "printer_info dbcol - O='ordprn'");
delete $PINFO{'dbcol'}->{'O'};
ok($PINFO{'dbcol'}->{'M'} eq 'medprn', "printer_info dbcol - M='medprn'");
delete $PINFO{'dbcol'}->{'M'};
ok($PINFO{'dbcol'}->{'R'} eq 'resprn', "printer_info dbcol - R='resprn'");
delete $PINFO{'dbcol'}->{'R'};
ok($PINFO{'dbcol'}->{'A'} eq 'admprn', "printer_info dbcol - A='admprn'");
delete $PINFO{'dbcol'}->{'A'};
ok(!keys %{ $PINFO{'dbcol'} }, "printer_info dbcol - no extra types");

ok($PINFO{'colname'}->{'X'} eq 'Default', "printer_info colname - X='Default'");
delete $PINFO{'colname'}->{'X'};
ok($PINFO{'colname'}->{'P'} eq 'Rx', "printer_info colname - P='Rx'");
delete $PINFO{'colname'}->{'P'};
ok($PINFO{'colname'}->{'F'} eq 'Form', "printer_info colname - F='Form'");
delete $PINFO{'colname'}->{'F'};
ok($PINFO{'colname'}->{'D'} eq 'Instruction', "printer_info colname - D='Instruction'");
delete $PINFO{'colname'}->{'D'};
ok($PINFO{'colname'}->{'O'} eq 'Orders', "printer_info colname - O='Orders'");
delete $PINFO{'colname'}->{'O'};
ok($PINFO{'colname'}->{'M'} eq 'Medication', "printer_info colname - M='Medication'");
delete $PINFO{'colname'}->{'M'};
ok($PINFO{'colname'}->{'R'} eq 'Results', "printer_info colname - R='Results'");
delete $PINFO{'colname'}->{'R'};
ok($PINFO{'colname'}->{'A'} eq 'Admission Request', "printer_info colname - A='Admission Request'");
delete $PINFO{'colname'}->{'A'};
ok(!keys %{ $PINFO{'colname'} }, "printer_info colname - no extra types");

$DB->execute('UPDATE dvc SET status=?, pfunction=? WHERE site=? AND dname=?', 'Y', 'X', $site, $dname);
%PINFO = IBEX::Printers::printer_info($DB, $site);

ok($PINFO{'pcnt'}->{'X'} == 1, "printer count X=1");
ok($PINFO{'pcnt'}->{'P'} == 0, "printer count P=0");
ok($PINFO{'pcnt'}->{'F'} == 0, "printer count F=0");
ok($PINFO{'pcnt'}->{'D'} == 0, "printer count D=0");
ok($PINFO{'pcnt'}->{'O'} == 0, "printer count O=0");
ok($PINFO{'pcnt'}->{'M'} == 0, "printer count M=0");
ok($PINFO{'pcnt'}->{'R'} == 0, "printer count R=0");
ok($PINFO{'pcnt'}->{'A'} == 0, "printer count A=0");

my @pfs = ('P', 'F', 'D', 'O', 'M', 'R', 'A');
foreach my $pf (@pfs) {
  pfunction($pf);
  %PINFO = IBEX::Printers::printer_info($DB, $site);
  foreach my $check_pf (@pfs) {
    my $expected = ($pf eq $check_pf) ? 1 : 0;
    is(int($PINFO{'pcnt'}->{$check_pf}), $expected, "printer count $check_pf = $expected"); 
  }
}

pfunction('X');
%PINFO = IBEX::Printers::printer_info($DB, $site);
ok(@{ $PINFO{'pfunc'}->{'X'}{'num'} }[0] == $prt_data{'num'},           "Selected Printer num");
ok(@{ $PINFO{'pfunc'}->{'X'}{'descrip'} }[0] == $prt_data{'descrip'},   "Selected Printer description");
ok(@{ $PINFO{'pfunc'}->{'X'}{'location'} }[0] == $prt_data{'location'}, "Selected Printer location");
ok(!$PINFO{'pfunc'}->{'P'}{'num'},                                      "Selected Printer num");
ok(!$PINFO{'pfunc'}->{'P'}{'descrip'},                                  "Selected Printer description");
ok(!$PINFO{'pfunc'}->{'P'}{'location'},                                 "Selected Printer location");

IBEX::Printers::sel_printers($DB, $user, $site, { prn => 1, rxprn => 2, frmprn => 3, disprn => 4, ordprn => 5, medprn => 6, resprn => 7, admprn => 8 });
$res = $DB->select_row('SELECT prn,rxprn,frmprn,disprn,ordprn,medprn,resprn,admprn FROM drs WHERE num=?', $user);

ok($res->{'prn'} == 1,    "select_printers - prn");
ok($res->{'rxprn'} == 2,  "select_printers - rxprn");
ok($res->{'frmprn'} == 3, "select_printers - frmprn");
ok($res->{'disprn'} == 4, "select_printers - disprn");
ok($res->{'ordprn'} == 5, "select_printers - ordprn");
ok($res->{'medprn'} == 6, "select_printers - medprn");
ok($res->{'resprn'} == 7, "select_printers - resprn");
ok($res->{'admprn'} == 8, "select_printers - admprn");

IBEX::Printers::sel_printers($DB, $user, $site, { prn => $prt_data{'num'}, rxprn => 0, frmprn => 0, disprn => 0, ordprn => 0, medprn => 0, resprn => 0, admprn => 0 });
$res = $DB->select_row('SELECT prn,rxprn,frmprn,disprn,ordprn,medprn,resprn,admprn FROM drs WHERE num=?', $user);
ok($res->{'prn'} == $prt_data{'num'}, "select_printers - prn");
ok($res->{'rxprn'} == 0,              "select_printers - rxprn");
ok($res->{'frmprn'} == 0,             "select_printers - frmprn");
ok($res->{'disprn'} == 0,             "select_printers - disprn");
ok($res->{'ordprn'} == 0,             "select_printers - ordprn");
ok($res->{'medprn'} == 0,             "select_printers - medprn");
ok($res->{'resprn'} == 0,             "select_printers - resprn");
ok($res->{'admprn'} == 0,             "select_printers - admprn");

my %area_info;
$DB->execute("UPDATE drs set prn=0,rxprn=0,frmprn=0,disprn=0,ordprn=0,medprn=0,resprn=0,admprn=0 WHERE num=?", $user);
$DB->execute('UPDATE dvc SET pfunction=?,location=? WHERE site=? AND dname=?', 'X', 'ED/ICU', $site, $dname);
IBEX::Printers::sel_area_printers($DB, $user, $site, 'ED/ICU');
$res = $DB->select_row("SELECT prn,rxprn,frmprn,disprn,ordprn,medprn,resprn,admprn FROM drs WHERE num=?", $user);
ok($res->{'prn'} == $prt_data{'num'}, "select_area_printers - prn");
ok($res->{'rxprn'} == 0,              "select_area_printers - rxprn");
ok($res->{'frmprn'} == 0,             "select_area_printers - frmprn");
ok($res->{'disprn'} == 0,             "select_area_printers - disprn");
ok($res->{'ordprn'} == 0,             "select_area_printers - ordprn");
ok($res->{'medprn'} == 0,             "select_area_printers - medprn");
ok($res->{'resprn'} == 0,             "select_area_printers - resprn");
ok($res->{'admprn'} == 0,             "select_area_printers - admprn");

$DB->execute("UPDATE drs set prn=0,rxprn=0,frmprn=0,disprn=0,ordprn=0,medprn=0,resprn=0,admprn=0 WHERE num=?", $user);
pfunction('P');
IBEX::Printers::sel_area_printers($DB, $user, $site, 'ED/ICU');
$res = $DB->select_row("SELECT prn,rxprn,frmprn,disprn,ordprn,medprn,resprn,admprn FROM drs WHERE num=?", $user);
ok($res->{'prn'} == 0,                  "select_area_printers - prn");
ok($res->{'rxprn'} == $prt_data{'num'}, "select_area_printers - rxprn");
ok($res->{'frmprn'} == 0,               "select_area_printers - frmprn");
ok($res->{'disprn'} == 0,               "select_area_printers - disprn");
ok($res->{'ordprn'} == 0,               "select_area_printers - ordprn");
ok($res->{'medprn'} == 0,               "select_area_printers - medprn");
ok($res->{'resprn'} == 0,               "select_area_printers - resprn");
ok($res->{'admprn'} == 0,               "select_area_printers - admprn");

sub pfunction {
  my $pfunction = shift;
  $DB->execute('UPDATE dvc SET pfunction=? WHERE site=? AND dname=?', $pfunction, $site, $dname);
}