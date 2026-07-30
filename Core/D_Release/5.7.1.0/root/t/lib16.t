#tests all classes in lib16
#
# NOTE: There are a number of areas where variables are removed using undef.
#       These are done to take all med/component objects out of scope to test
#       the caching that is used and allow the modification of the flags for
#       $show_drug_strength and $show_drug_form. This is important for mod-perl
#       operations to allow changes for idx, grp, cde, etc. changes to be used
#       immediatly after the modifications.
use strict;

# needed to allow an exit() within lib16 to not actually exit the entite test operation
# necessary for testing based on 'interface' execution
BEGIN {
#  *CORE::GLOBAL::exit = sub { if ((caller())[1] =~ /\Q$0/) { exit } };
}

use Test::More 'no_plan';
use Test::Exception;
use TestMethods;
use_ok('IBEX::DB');
use_ok('IBEX::AUTH');
use_ok('IBEX::Medication');
use_ok('IBEX::Medication::Component');
use_ok('IBEX::Patient::Meds');
use_ok('IBEX::Patient::Meds::MedSvc');
use_ok('IBEX::Patient::Meds::Rx');
use_ok('IBEX::Print');

# @print_output will always contain the latest printing results
# for this test.
my (@print_output, $last_printer);
local *IBEX::Print::make_print = sub {
  my ($printer, $file, $b) = @_;

  $last_printer = $printer;
  @print_output = ();
  open my $f, '<', $file;
  while(<$f>) {
    chomp;
    s/^\s+//;
    s/\s+$//;
    push(@print_output, $_);
  }
  close $f;
};

our $USER = 1;
our $SITE = 255;
our $CS_SITE = 254;
#our $IBEX = '20070419142345';
our $IBEX = '20070419070415';

my $db = IBEX::DB->create();
my $ROOT = get_root();
my $delimiter = ' : ';

my $dtfl = $ROOT . '\\inc\\' . $SITE . '\\dtfl.txt';

my $ORG;

END{ _cleanup(); }

my $sql = 'SELECT * FROM org WHERE site=?';
$ORG = $db->select_row($sql, $SITE);
unless ($ORG->{'opts'}) {
  $ORG = $db->select_row($sql, 1);
  $ORG->{'site'} = $SITE;
  table_insert('org', $ORG);
}
_cleanup();

my $pat = get_test_patient({'site' => $SITE, 'ibex' => $IBEX})->get_all_fields();

foreach my $fld ('tidcs', 'medschdcs', 'medunitcs', 'medroutecs', 'frmcs') {
  set_field('org', "site=$SITE", $fld, $CS_SITE);
}

# Select a drug entry to be used for testing;
my $drug = get_test_drug();

my %inserts = (
  'idx' => [
    {
      'type'   => 'AC',
      'site'   => $CS_SITE,
      'id'     => 'CS_RTE',
      'status' => 'A',
      'name'   => 'CS The Route Name',
      'misc'   => 'CS Route Desc',
      'misc2'  => '001',
      'misc3'  => 'CS IV Type',
    },
    {
      'type'   => 'BE',
      'site'   => $CS_SITE,
      'id'     => 'CS_UNIT',
      'status' => 'A',
      'name'   => 'CS Unit Desc',
      'misc'   => 'CS Unit Name',
      'misc2'  => '002',
      'misc3'  => '',
    },
    {
      'type'   => 'S',
      'site'   => $CS_SITE,
      'id'     => 'CS_SCHD',
      'status' => 'A',
      'name'   => 'CS The Schedule Name',
      'misc'   => '',
      'misc2'  => '003',
      'misc3'  => 'CS IV Type',
    },
     {
      'type'   => 'BS',
      'site'   => $CS_SITE,
      'id'     => 'CS_TIME',
      'status' => 'A',
      'name'   => 'CS The Time Name',
      'misc'   => '',
      'misc2'  => '',
      'misc3'  => '',
    },
    {
      'type'   => 'BE',
      'site'   => $SITE,
      'id'     => 'MG',
      'status' => 'A',
      'name'   => 'MG',
      'misc'   => 'miligram(s)',
      'misc2'  => '010',
    },
  ],
  'rxl' => [
    {
      'site'         => $SITE,
      'usr'          => $USER,
      'type'         => 'M',
      'brand'        => 'Dapsone',
      'doseform'     => 'Tablet',
      'strength'     => '100 mg',
      'route'        => 'BEAR',
      'multum'       => $drug->{'multum'},
      'ndc'          => $drug->{'ndc'},
      'dnum'         => $drug->{'drug'},
      'dispense'     => '',
      'qty'          => '',
      'unit'         => 'MG',
      'schedule'     => '',
      'drugcat'      => '10',
      'listcat'      => '001',
      'interactions' => '',
      'notes'        => 'test',
      'repeat'       => 1,
      'usage'        => 0,
    },
    {
      'site'         => $SITE,
      'usr'          => $USER,
      'type'         => 'M',
      'brand'        => 'FT_Dapsone',
      'doseform'     => 'Tablet',
      'strength'     => '100 mg',
      'route'        => 'BEAR',
      'multum'       => $drug->{'multum'},
      'ndc'          => 'ft',
      'dnum'         => $drug->{'drug'},
      'dispense'     => '',
      'qty'          => '',
      'unit'         => 'MG',
      'schedule'     => '',
      'drugcat'      => '10',
      'listcat'      => '001',
      'interactions' => '',
      'notes'        => 'test 2',
      'repeat'       => 1,
      'usage'        => 1,
    },
    {
      'site'         => $SITE,
      'usr'          => $USER,
      'type'         => 'M',
      'brand'        => 'NA_Dapsone',
      'doseform'     => 'Tablet',
      'strength'     => '100 mg',
      'route'        => 'BEAR',
      'multum'       => $drug->{'multum'},
      'ndc'          => 'NA',
      'dnum'         => $drug->{'drug'},
      'dispense'     => '',
      'qty'          => '',
      'unit'         => 'MG',
      'schedule'     => '',
      'drugcat'      => '10',
      'listcat'      => '001',
      'interactions' => '',
      'notes'        => 'test 3',
      'repeat'       => 1,
      'usage'        => 1,
    },
  ],
);

foreach my $tbl (keys %inserts) {
  foreach my $entry (@{$inserts{$tbl}}) {
    table_insert($tbl, $entry);
  }
}

my $failed_med;
throws_ok(sub { $failed_med = IBEX::Medication->new(undef, undef, $SITE); }, qr/Bad parms for.+new/i, 'Cannot create med object when missing required params');
throws_ok(sub { $failed_med = IBEX::Medication->new(undef, 0, $SITE); }, qr/Bad parms for.+new/i, 'Cannot create med object when missing required params');

$IBEX::AUTH::USER_SITE = undef;
throws_ok(sub { $failed_med = IBEX::Medication->new($db, $USER, undef, 1); }, qr/Unknown drug database selector/i, 'No IBEX::Medication object without any site');

$IBEX::AUTH::USER_SITE = $SITE;
$failed_med = IBEX::Medication->new($db,0,undef);
is($failed_med->{'site'}, $IBEX::AUTH::USER_SITE, 'Set failed over to $IBEX::AUTH::USER_SITE when not provided');

my $med = IBEX::Medication->new($db,0,$SITE);
is($med->{'site'}, $SITE, 'Site set correctly when provided');

my $name = 'name is set';
ok(ref($med->set_name($name)), "set name");
is($name,$med->get_name(),"get/set name");

my $route = 'route';
ok(ref $med->set_route($route), "set route");
is($route,$med->get_route(),"get/set route");

my $iv_type = 'iv_type';
ok(ref $med->set_iv_type($iv_type), "set iv type");
is($iv_type, $med->get_iv_type(), "get/set iv type");

ok(ref $med->set_stop_usr($USER), "set stop_usr");
is($USER, $med->get_stop_usr(), "get/set stop_usr");
ok(ref $med->set_stop_date('1234567890AB'), "set stop_date");
is('1234567890AB', $med->get_stop_date(), "get/set stop_date");
ok(ref $med->set_stop_sysdate('BA0987654321'), "set stop_sysdate");
is('BA0987654321', $med->get_stop_sysdate(), "get/set stop_sysdate");

my $unit = 'unit';
ok(ref $med->set_unit($unit), "set unit");
is($unit,$med->get_unit(),"get/set unit");

my $sched = 'schedule';
ok(ref $med->set_schedule($sched), "set schedule");
is($sched,$med->get_schedule(),"get/set schedule");

my $dose = 'dose';
ok(ref $med->set_dose($dose), "set dose");
is($dose,$med->get_dose(),"get/set dose");

my $med_time = 'med_time';
ok(ref $med->set_med_time($med_time), "set med_time");
is($med_time,$med->get_med_time(),"get/set med_time");

my $med_repeat = 'med_repeat';
ok(ref $med->set_med_repeat($med_repeat), "set med repeat");
is($med_repeat,$med->get_med_repeat(),"get/set med_repeat");

my $med_notes = 'med_notes';
ok(ref $med->set_med_notes($med_notes), "set med notes");
is($med_notes,$med->get_med_notes(),"get/set med_notes");

my $med_barcode = 'med_barcode';
ok(ref $med->set_med_barcode($med_barcode), "set med barcode");
is($med_barcode,$med->get_med_barcode(),"get/set med_barcode");

my $type = 'M';
ok(ref($med->set_type($type)), "set type");
is($type,$med->get_type(),"get/set type");

# Description tests
is($route, $med->get_route_description(),"ft route description");
is($unit,  $med->get_unit_description(),"ft unit description");
is($sched, $med->get_schedule_description(),"ft schedule description");

my $res = $db->select_row("SELECT id,misc,name FROM idx WHERE type='BE' AND site=$CS_SITE");
my ($unit_id,$unit_description,$unit_name) = ($res->{'id'}, $res->{'name'}, $res->{'misc'});
$med->set_unit($unit_id);
is($med->get_unit(), $unit_id,  "unit id");

# Until a name or description is set, expect the ID
is($med->get_unit_description(), $unit_description,  "unit description from id");
$unit = $med->{'unit'};
$med->{'default_unit'} = $unit;
$med->{'unit'} = undef;
is($unit_description, $med->get_unit_description(), "unit description from id w/ default_unit");
$med->{'default_unit'} = undef;
is($med->get_unit_description(), undef, "no unit description when lacking unit and default_unit");
$med->{'unit'} = $med->{'default_unit'} = $unit;

$res = $db->select_row("SELECT id,name,misc3 FROM idx WHERE type='AC' AND site=$CS_SITE");
my ($route_id, $route_description, $route_iv_type) = ($res->{'id'}, $res->{'name'}, $res->{'misc3'});
$med->set_route($route_id);
is($route_id, $med->get_route(), "route id");
is($route_description, $med->get_route_description(), "route description from id");
$route = $med->{'route'};
$med->{'default_route'} = $route;
$med->{'route'} = undef;
is($route_description, $med->get_route_description(), "route description from id w/ default_route");
$med->{'default_route'} = undef;
is($med->get_route_description(), undef, "no route description when lacking route and default_route");
$med->{'route'} = $med->{'default_route'} = $route;

$res = $db->select_row("SELECT id,name FROM idx WHERE type='S' AND site=$CS_SITE");
my ($schedule_id,$schedule_description) = ($res->{'id'}, $res->{'name'});
$med->set_schedule($schedule_id);
is($schedule_description, $med->get_schedule_description(), "schedule description from id");

$res = $db->select_row("SELECT id,name FROM idx WHERE type='BS' AND site=$CS_SITE");
my ($time_id,$time_description) = ($res->{'id'}, $res->{'name'});
$med->set_med_time($time_id);
is($time_description, $med->get_med_time_description(), "med_time description from id");

$dose = $med->{'dose'};
$med->{'dose'} = $med->{'default_dose'} = undef;
$med->{'unit'} = $med->{'default_unit'} = undef;
is($med->get_dose_unit_description(), '*', 'Empty dose unit description when lacking dose, unit, and defaults');
$med->{'dose'} = $dose;

# TODO: Possible bug...  Should this be using the dose code instead of the dose description?
is($med->get_dose_unit_description(), $dose, 'Expected dose unit description when dose is present but lacking unit');
$med->{'dose'} = undef;
$med->{'default_dose'} = $dose;

# TODO: Possible bug...  Should this be using the dose code instead of the dose description?
is($med->get_dose_unit_description(), $dose, 'Expected dose unit description when default dose is present but lacking unit');

$med->{'dose'} = $dose;
$med->{'unit'} = $unit;
is($med->get_dose_unit_description(), $dose . ' ' . $med->get_unit_description(), 'Expected dose unit description with dose and unit');

$med->{'unit'} = undef;
$med->{'default_unit'} = $unit;
is($med->get_dose_unit_description(), $dose . ' ' . $med->get_unit_description(), 'Expected dose unit description with dose and default_unit');
$med->{'unit'} = $med->{'default_unit'} = $unit;

my $FULL_MED = $med;

#status is_* tests
$med = IBEX::Medication->new($db,0,$SITE);
ok($med->is_freetext(), "a new empty IBEX::Medication will show as being freetext until components are added");
ok(!$med->{'name'}, 'Freetext med doesn\'t have a name yet');
$med->set_name('name');
is($med->get_name(), 'name', 'Freetext med returned expected name');
is($med->get_med_name(), 'name', 'Freetext med returned expected med name');
is($med->get_full_name(), "name$delimiter", 'Freetext med return expected full name');

ok($med->is_active(), "starts out being active");
ok(!$med->is_combo(), "zero components: not a combo drug");
ok(!$med->is_given(), "new med not yet given");
ok(!$med->is_deleted(), "new med not deleted");
ok(!$med->is_cancelled(), "new med not canceled");
ok(!$med->is_on_hold(), "new med not on hold");
ok(!$med->is_acknowledged(), "new med not ack'd");
ok(!$med->is_on_discontinue(), "new med not discontinue");
ok(!$med->is_discontinued(), "new med not discontinued");

$med = IBEX::Medication->new($db,0,$SITE);
my $time = IBEX::Time::timestamp();
ok($med->give($USER,$time), "give() return true");
ok($med->is_given(), "just given med is given");
my @data = $med->get_give_data();
is($time,$data[0], "give date/time");
is($USER,$data[1],"give user");
like($data[2], qr/^\d{14}$/, "give system time exists");
ok(!$med->give($USER, $time), 'medication was not given after already being given');

$med = IBEX::Medication->new($db,0,$SITE);
$time = IBEX::Time::timestamp();
ok($med->stop($USER,$time), "stop() return true");
is($med->{'stop_usr'}, $USER, 'Stop user set correctly');
is($med->{'stop_date'}, substr($time, 0, 12), 'Stop time set correctly');
my $diff = IBEX::Time::diff_seconds($med->{'stop_sysdate'} . substr($time, 12, 2), $med->{'stop_date'} . substr($time, 12, 2));
ok($diff <=2 && $diff >=0, 'Stop sysdate looks correct');

$med = IBEX::Medication->new($db,0,$SITE);
$time = IBEX::Time::timestamp();
ok($med->stop($USER), "stop() return true");
is($med->{'stop_usr'}, $USER, 'Stop user set correctly');
my $diff1 = IBEX::Time::diff_seconds($med->{'stop_sysdate'} . substr($time, 12, 2));
my $diff2 = IBEX::Time::diff_seconds($med->{'stop_date'} . substr($time, 12, 2));
ok($diff1 <=2 && $diff1 >=0, "Stop sysdate looks correct - $diff1");
is($med->{'stop_sysdate'}, $med->{'stop_date'}, 'Stop date set to stop sysdate when not provided');
$med->clear_stop();
is($med->{'stop_usr'}, 0, 'Stop user cleared correctly');
is($med->{'stop_date'}, 'NULL', 'Stop date cleared correctly');
is($med->{'stop_sysdate'}, 'NULL', 'Stop sysdate cleared correctly');

$med = IBEX::Medication->new($db,0,$SITE);
$time = IBEX::Time::timestamp();
my $stop_time = substr(IBEX::Time::subtract_minutes(10), 0, 12);
ok($med->stop($USER,$time, $stop_time), "stop() return true");
is($med->{'stop_sysdate'}, $stop_time, 'Stop system time set to provided value');

$med = IBEX::Medication->new($db,0,$SITE);
ok($med->give($USER), 'give() return true without give time');
ok(IBEX::Time::diff_seconds($med->get_give_date()) <=2, 'give time set when not provided');

$med = IBEX::Medication->new($db,0,$SITE);
ok($med->ack($USER), "ack() return true");
ok($med->is_acknowledged(), "just ack'd med is acknowledged");
@data = $med->get_ack_data();
is($data[1],$USER, "ack user");
like($data[0], qr/^\d{14}$/, "ack time exists");
ok(!$med->ack($USER), 'medication was not acknowledged after already being acknowledged');

$med = IBEX::Medication->new($db,0,$SITE);
ok($med->hold($USER), "hold() return true");
ok($med->is_on_hold(), "just hold() med is on hold");
@data = $med->get_hold_data();
is($data[1],$USER, "hold user");
like($data[0], qr/^\d{14}$/, "hold time exists");
ok(!$med->hold($USER), 'medication was not held when already being held');
$med->{'status'} = 'I';
ok(!$med->is_on_hold(), 'Inactive medication is not on hold');
$med->{'status'} = 'A';
ok($med->unhold($USER), "unhold() is true");
ok(!$med->is_on_hold(), "just unhold() of previously hold() med is no longer on hold");
ok(!$med->unhold($USER), 'medication was not unheld when not being held');

$med = IBEX::Medication->new($db,0,$SITE);
ok($med->hold($USER, $time), 'hold() return true with hold time provided');
is($med->{'hold_date'}, $time, 'hold date/time set correctly when not provided');
ok($med->unhold($USER, $time), 'unhold() return true when unhold time provided');
is($med->{'unhold_date'}, $time, 'unhold date/time set correctly when provided');

$med = IBEX::Medication->new($db,0,$SITE);
ok($med->cancel($USER), "cancel() return true");
ok($med->is_cancelled(), "just cancel() med is canceled");
ok(!$med->is_active(), "just canceled med is not active");
@data = $med->get_cancel_data();
is($data[1],$USER, "cancel user");
like($data[0], qr/^\d{14}$/, "cancel time exists");

ok(!$med->cancel($USER), 'medication that was already canceled cannot be canceled again');
$med = IBEX::Medication->new($db,0,$SITE);
ok($med->cancel($USER, $time), 'cancel() return true with cancel date/time provided');
is($med->{'cancel_date'}, $time, 'cancel date/time set correctly when provided');

$med = IBEX::Medication->new($db,0,$SITE);
$med->{'losecs'} = 'losecs';
$med->{'status'} = 'I';
ok(!$med->cancel($USER, $time), 'cancel() failed on inactive med');

$med = IBEX::Medication->new($db,0,$SITE);
$med->{'losecs'} = 'losecs';
ok(!$med->cancel(1000000000, $time), 'cancel() failed when unable to update database');

$med = IBEX::Medication->new($db,0,$SITE);
ok($med->delete($USER), "delete() return true");
ok($med->is_deleted(), "just delete() med is canceled");
ok(!$med->is_active(), "just deleted med is not active");
@data = $med->get_delete_data();
is($data[1],$USER, "delete user");
like($data[0], qr/^\d{14}$/, "delete time exists");
ok(!$med->delete($USER), 'Could not delete med when med has already been deleted');

$med = IBEX::Medication->new($db,0,$SITE);
$med->{'losecs'} = 'losecs';
ok(!$med->delete('189aasdf', $time), 'delete() failed when unable to update database');
$med->{'losecs'} = undef;

$med = IBEX::Medication->new($db,0,$SITE);
ok($med->discontinue($USER), "discontinue() return true");
ok($med->is_on_discontinue(), "just discontinue() med is on discontinue");
@data = $med->get_discontinue_data();
is($data[1],$USER, "discontinue user");
like($data[0], qr/^\d{14}$/, "discontinue time exists");
ok(!$med->discontinue($USER), 'medication was not discontinue when already being discontinue');
$med->{'status'} = 'I';
ok(!$med->is_on_discontinue(), 'Inactive medication is not on discontinue');
$med->{'status'} = 'A';
ok($med->discontinued($USER), "discontinued() is true");
ok($med->is_discontinued(), "just discontinued() of previously discontinue() med is no longer on discontinue");
ok(!$med->discontinued($USER), 'medication was not discontinued when not being discontinued');

$med = IBEX::Medication->new($db,0,$SITE);
ok($med->discontinue($USER, $time), 'discontinue() return true with discontinue time provided');
is($med->{'discontinue_date'}, $time, 'discontinue date/time set correctly when not provided');
ok($med->discontinued($USER, $time), 'discontinued() return true when discontinued time provided');
is($med->{'discontinued_date'}, $time, 'discontinued date/time set correctly when provided');

# Test autoloader
throws_ok(sub { $med->set_bs(1); }, qr/is not an auto\-set field/i, 'Got expected error when unable to set field');
throws_ok(sub { $med->get_bs(); }, qr/is not an auto\-get field/i, 'Got expected error when unable to get field');
throws_ok(sub { $med->do_something(); }, qr/is not a known subroutine/i, 'Got expected error when calling method that AUTOLOAD cannot handle');

# Test load_from_patient failure
my $failed_load;
my $losecs = $FULL_MED->save($IBEX,$SITE);

throws_ok(sub { $failed_load = IBEX::Medication::Component->load_from_patient(undef, 0, $SITE) },      qr/needs database handle/i, '_new failed without DB handle');
throws_ok(sub { $failed_load = IBEX::Medication->load_from_patient($db, 0, undef, undef, undef) },     qr/Bad parms for.+load_from_patient/i, 'load_from_patient failed without correct params');
throws_ok(sub { $failed_load = IBEX::Medication->load_from_patient($db, 0, $IBEX, undef, undef) },     qr/Bad parms for.+load_from_patient/i, 'load_from_patient failed without correct params');
throws_ok(sub { $failed_load = IBEX::Medication->load_from_patient($db, 0, undef, $SITE, undef) },     qr/Bad parms for.+load_from_patient/i, 'load_from_patient failed without correct params');
throws_ok(sub { $failed_load = IBEX::Medication->load_from_patient($db, 0, undef, undef, $losecs) },   qr/Bad parms for.+load_from_patient/i, 'load_from_patient failed without correct params');
throws_ok(sub { $failed_load = IBEX::Medication->load_from_patient($db, 0, $IBEX, $SITE, undef) },     qr/Bad parms for.+load_from_patient/i, 'load_from_patient failed without correct params');
throws_ok(sub { $failed_load = IBEX::Medication->load_from_patient($db, 0, $IBEX, undef, $losecs) },   qr/Bad parms for.+load_from_patient/i, 'load_from_patient failed without correct params');
throws_ok(sub { $failed_load = IBEX::Medication->load_from_patient($db, 0, undef, $SITE, $losecs) },   qr/Bad parms for.+load_from_patient/i, 'load_from_patient failed without correct params');
throws_ok(sub { $failed_load = IBEX::Medication->load_from_patient($db, 0, $IBEX, $SITE, 'made_up') }, qr/Medication made_up does not exist for patient/i, 'load_from_patient failed when $losecs not found in DB');

#save and update tests
chdir($ROOT.'\\root');
$IBEX::SDK::ret_xml = 1;
unlink($dtfl);
$FULL_MED->{'losecs'} = undef;
$FULL_MED->{'ibex'} = 'INVALID IBEX NUMBER';
my $out = redirect_stdout();
ok(!$FULL_MED->save(), 'Save failed with invalid SQL');

ok(-e $dtfl, 'DTFL file created for failed save');
unlink($dtfl);
chdir($ROOT.'\\root\\t');

$FULL_MED->{'losecs'} = 'a billion';
ok(!$FULL_MED->save($IBEX, $SITE), 'Could not save when SQL failed');
$FULL_MED->{'losecs'} = $losecs;

delete $FULL_MED->{'ibex'};
$losecs = $FULL_MED->save($IBEX,$SITE);
if(!ok($losecs, "save free text IBEX::Medication")){
  diag($FULL_MED->{'db'}->error());
}
my $compare_med = IBEX::Medication->load_from_patient($db,0,$IBEX,$SITE,$losecs);

$compare_med->{'losecs'} = $losecs;
is($compare_med->get_name(),$FULL_MED->get_name(), "names match");
is($compare_med->get_iv_type(), $FULL_MED->get_iv_type(), 'IV types match');

$route = $FULL_MED->{'route'};
$FULL_MED->{'default_route'} = $route;
$FULL_MED->{'route'} = undef;
$IBEX::DBSTARTTRANS = 'BEGIN TRANSACTION';
$losecs = $FULL_MED->save($IBEX,$SITE);
if(!ok($losecs, "save free text IBEX::Medication")){diag($FULL_MED->{'db'}->error());}
$compare_med = IBEX::Medication->load_from_patient($db,0,$IBEX,$SITE,$losecs);
is($compare_med->get_name(),$FULL_MED->get_name(), "names match");
is($compare_med->get_iv_type(), $FULL_MED->get_iv_type(), 'IV types match');

$FULL_MED->{'ibex'} = undef;
throws_ok(sub { $losecs = $FULL_MED->save(); }, qr/No patient for/i, 'Cannot save med when missing ibex number');

$FULL_MED->{'site'} = undef;
throws_ok(sub { $losecs = $FULL_MED->save(); }, qr/No patient for/i, 'Cannot save med when missing ibex number and site');

$FULL_MED->{'ibex'} = $IBEX;
throws_ok(sub { $losecs = $FULL_MED->save(); }, qr/No patient for/i, 'Cannot save med when missing site');

$FULL_MED->{'site'} = $SITE;
$FULL_MED->{'ibex'} = $IBEX;
lives_ok(sub { $losecs = $FULL_MED->save(); }, 'No errors when saving med with object using ibex and site without params passed');
ok($losecs, 'Medication was saved');

$compare_med = IBEX::Medication->load_from_patient($db,0,$IBEX,$SITE,$losecs);
is($compare_med->get_name(),$FULL_MED->get_name(), "names match");
is($compare_med->get_iv_type(), $FULL_MED->get_iv_type(), 'IV types match');

$losecs = $FULL_MED->save($IBEX,$SITE);
if(!ok($losecs, "save free text IBEX::Medication")){diag($FULL_MED->{'db'}->error());}
$compare_med = IBEX::Medication->load_from_patient($db,0,$IBEX,$SITE,$losecs);
is($compare_med->get_name(),$FULL_MED->get_name(), "names match");
is($compare_med->get_iv_type(), $FULL_MED->get_iv_type(), 'IV types match');

ok($FULL_MED->set_name('new name'), "set bound field name");
$compare_med = IBEX::Medication->load_from_patient($db,0,$IBEX,$SITE,$losecs);
is($compare_med->get_name(),'new name',"updated names match");

ok($FULL_MED->set_route('new route'), "set bound field route");
$compare_med = IBEX::Medication->load_from_patient($db,0,$IBEX,$SITE,$losecs);
is($compare_med->get_route(),'new route',"updated route match");
my $big_route = 'this route is too big to fit in the database';
is($compare_med->set_route($big_route), undef, 'did not set invalid route');
is($compare_med->get_route(),'new route','old route is still set');

ok($FULL_MED->set_unit('new unit'), "set bound field unit");
$compare_med = IBEX::Medication->load_from_patient($db,0,$IBEX,$SITE,$losecs);
is($compare_med->get_unit(),'new unit',"updated unit match");

ok($FULL_MED->set_schedule('newsched'), "set bound field schedule");
$compare_med = IBEX::Medication->load_from_patient($db,0,$IBEX,$SITE,$losecs);
is($compare_med->get_schedule(),'newsched',"updated schedule match");

ok($FULL_MED->set_dose('new dose'), "set bound field dose");
$compare_med = IBEX::Medication->load_from_patient($db,0,$IBEX,$SITE,$losecs);
is($compare_med->get_dose(),'new dose',"updated dose match");

ok($FULL_MED->set_med_time('newmedtime'), "set bound field med_time");
$compare_med = IBEX::Medication->load_from_patient($db,0,$IBEX,$SITE,$losecs);
is($compare_med->get_med_time(),'newmedtime',"updated med_time match");

ok($FULL_MED->set_med_repeat('newmedrepeat'), "set bound field med_repeat");
$compare_med = IBEX::Medication->load_from_patient($db,0,$IBEX,$SITE,$losecs);
is($compare_med->get_med_repeat(),'newmedrepeat',"updated med_repeat match");

ok($FULL_MED->set_med_notes('newmednotes'), "set bound field med_notes");
$compare_med = IBEX::Medication->load_from_patient($db,0,$IBEX,$SITE,$losecs);
is($compare_med->get_med_notes(),'newmednotes',"updated med_notes match");

ok($FULL_MED->set_med_barcode('newmedbc'), "set bound field med_barcode");
$compare_med = IBEX::Medication->load_from_patient($db,0,$IBEX,$SITE,$losecs);
is($compare_med->get_med_barcode(),'newmedbc',"updated med_barcode match");

ok(!$FULL_MED->set_schedule('really long schedule that is going to fail'), "set bound field schedule to fail");
is($FULL_MED->get_schedule(), 'newsched', "failed update should not update in memory");
$compare_med = IBEX::Medication->load_from_patient($db,0,$IBEX,$SITE,$losecs);
is($compare_med->get_schedule(),'newsched',"NOT updated schedule match");

# time tests
# First test existing patient, then run same tests with a patient whose ibex number
# comes after the current timestamp, so that it would appear as if actions performed
# on this med were done before the patient was triaged.  Time difference tests allow
# up to one second differences, just in case something runs slowly
$compare_med = IBEX::Medication->load_from_patient($db,0,$IBEX,$SITE,$losecs);
$time = $compare_med->get_give_time();
ok(!$time, "give time difference undefined");
$compare_med->give($USER,IBEX::Time::timestamp());
$time = $compare_med->get_give_time();
ok($time - (IBEX::Time::timestamp() - $IBEX) < 2, "give time difference valid");

$time = $compare_med->get_ack_time();
ok(!$time, "ack time difference undefined");
$compare_med->ack($USER);
$time = $compare_med->get_ack_time();
ok($time - (IBEX::Time::timestamp() - $IBEX) < 2, "ack time difference valid");

$time = $compare_med->get_hold_time();
ok(!$time, "hold time difference undefined");
$compare_med->hold($USER);
$time = $compare_med->get_hold_time();
ok($time - (IBEX::Time::timestamp() - $IBEX) < 2, "hold time difference valid");

$time = $compare_med->get_cancel_time();
ok(!$time, "cancel time difference undefined");
$compare_med->cancel($USER);
$time = $compare_med->get_cancel_time();
ok($time - (IBEX::Time::timestamp() - $IBEX) < 2, "cancel time difference valid");

$time = $compare_med->get_delete_time();
ok(!$time, "delete time difference undefined");
$compare_med->delete($USER);
$time = $compare_med->get_delete_time();
ok($time - (IBEX::Time::timestamp() - $IBEX) < 2, "delete time difference valid");

$time = $compare_med->get_discontinue_time();
ok(!$time, "discontinue time difference undefined");
$compare_med->discontinue($USER);
$time = $compare_med->get_discontinue_time();
ok($time - (IBEX::Time::timestamp() - $IBEX) < 2, "discontinue time difference valid");

$FULL_MED = $med;
$FULL_MED->{'type'} = '';
my $NEWPAT = IBEX::Time::timestamp()+10;
$losecs = $FULL_MED->save($NEWPAT,$SITE);
ok($losecs, "med created for new patient");
$compare_med = IBEX::Medication->load_from_patient($db,0,$NEWPAT,$SITE,$losecs);

$compare_med->give($USER,IBEX::Time::timestamp());
$time = $compare_med->get_give_time();
ok(!$time, "give time difference from pre-triage give action undefined");

$compare_med->ack($USER);
$time = $compare_med->get_ack_time();
ok(!$time, "ack time difference from pre-triage acknowledge action ndefined");

$compare_med->hold($USER);
$time = $compare_med->get_hold_time();
ok(!$time, "hold time difference from pre-triage hold action undefined");

$compare_med->cancel($USER);
$time = $compare_med->get_cancel_time();
ok(!$time, "cancel time difference from pre-triage cancel action undefined");

$compare_med->delete($USER);
$time = $compare_med->get_delete_time();
ok(!$time, "delete time difference from pre-triage delete action undefined");

$compare_med->discontinue($USER);
$time = $compare_med->get_discontinue_time();
ok(!$time, "discontinue time difference from pre-triage discontinue action undefined");

my $initial_iv_type = $compare_med->get_iv_type();
$iv_type = 'this iv type is too big to fit in the database';
is($compare_med->set_iv_type($iv_type), undef, 'did not set iv type');
is($compare_med->get_iv_type(), $initial_iv_type, 'med still has old iv type set');

undef $failed_med;
undef $failed_load;
undef $med;
undef $FULL_MED;
undef $compare_med;

#IBEX::Medication::Component
my ($STRONG_NDC, $MULTUM, $SECOND_NDC);
{
  my $res = get_test_drug();
  $STRONG_NDC = $res->{'ndc'};
  $MULTUM = $res->{'multum'};
  my $first_multum = $MULTUM;
  my $tries;
  while($MULTUM eq $first_multum && ++$tries < 10) {
    $MULTUM = get_test_drug()->{'multum'};
  }
  unless(ok($STRONG_NDC, "found strong ndc ($STRONG_NDC)") && ok($MULTUM, "found previously unused multum number")) {
    diag("Could not find test drugs. Cannot continue.");
    exit;
  }
  $SECOND_NDC = $STRONG_NDC;
  $tries = 0;
  while($SECOND_NDC == $STRONG_NDC && ++$tries < 10) {
    $SECOND_NDC = get_test_drug()->{'ndc'};
  }
  unless(ok($SECOND_NDC, "found second ndc ($SECOND_NDC)")) {
    diag("Could not find second test drug. Cannot continue.");
    exit;
  }
}

# Quick new_from_packaging_id->_new site failover/failure testing
{
  my $mc = IBEX::Medication::Component->new_from_packaging_id($db,'M',$STRONG_NDC,$SITE);
  is($mc->{'site'}, $SITE, 'Provided site set for component');
  $mc = IBEX::Medication::Component->new_from_packaging_id($db,undef,$STRONG_NDC);
  is($mc->{'site'}, $IBEX::AUTH::USER_SITE, 'Site failed over to $IBEX::AUTH::USER_SITE when not provided');
  $IBEX::AUTH::USER_SITE = undef;
  throws_ok(sub { $mc = IBEX::Medication::Component->new_from_packaging_id($db,'F',$STRONG_NDC); }, qr/Unknown drug database selector/i, 'No site set when site not provided and $IBEX::AUTH::USER_SITE is not set');
  $IBEX::AUTH::USER_SITE = $SITE;
}

my $strength;
my $form;
{
  show_form_strength('YY');
  my $mc = IBEX::Medication::Component->new_from_packaging_id($db,undef,$STRONG_NDC,$SITE);
  ok(ref $mc, "got blank component object");
  is($mc->{'drug_db_type'},'M', "default type works ($mc->{'drug_db_type'})");
  like($mc->get_full_name(), qr/\w/, 'full name is good ('.$mc->get_full_name().')');
  $strength = $mc->{'drug_strength'};
  $route = $mc->{'drug_route'};
  $form = $mc->{'drug_form'};
  $mc->{'drug_strength'} = $strength || 'STRENGTH';
  $mc->{'drug_form'} = $form || 'FORM';
  $mc->{'drug_route'} = $mc->{'default_route'} = $route;
}

{
  show_form_strength('YY');
  my $mc = IBEX::Medication::Component->new_from_packaging_id($db,undef,$STRONG_NDC,$SITE);
  my $name = $mc->get_full_name();
  my($name, $name_strength_form, $name_route) = split(/\Q$delimiter/, $mc->get_full_name());
  is($name, $mc->get_name(), "get_full_name: brand name is good");
  is($name_strength_form, "$strength $form", "get_full_name: strength/form is good");
  is($route, $name_route, "get_full_name: route is good");

}

{
  show_form_strength('NN');
  my $mc = IBEX::Medication::Component->new_from_packaging_id($db,undef,$STRONG_NDC,$SITE);
  my $name = $mc->get_full_name();
  like($name, qr/\w/, "full name is good " . $name);
 ($name, my $name_route) = split(/\Q$delimiter/, $mc->get_full_name());
  is($name, $mc->get_name(), "get_full_name: name is good with strength/form disabled");
  is($route, $name_route, "get_full_name: route is good with strength/form disabled");
}

{
  show_form_strength('YN');
  my $mc = IBEX::Medication::Component->new_from_packaging_id($db,undef,$STRONG_NDC,$SITE);
  my $name = $mc->get_full_name();
  like($name, qr/\w/, "full name is good " . $name);
  ($name, my $name_strength_form, my $name_route) = split(/\Q$delimiter/, $mc->get_full_name());
  is($name, $mc->get_name(), "get_full_name: brand name is good");
  is($name_strength_form, $mc->get_drug_form(), "get_full_name: strength/form is good");
  is($route, $mc->get_drug_route(), "get_full_name: route is good");
}

{
  show_form_strength('NY');
  my $mc = IBEX::Medication::Component->new_from_packaging_id($db,undef,$STRONG_NDC,$SITE);
  my $name = $mc->get_full_name();
  like($name, qr/\w/,"full name is good " . $name);
 ($name, my $name_strength_form, my $name_route) = split(/\Q$delimiter/, $mc->get_full_name());
  is($name, $mc->get_name(), "get_full_name: brand name is good");
  is($name_strength_form, $strength, "get_full_name: strength/form is good");
  is($route, $name_route, "get_full_name: route is good");
}

show_form_strength('YY');
my $mc = IBEX::Medication::Component->new_from_packaging_id($db,undef,$STRONG_NDC,$SITE);
$mc->{'drug_route'} = $mc->{'default_route'} = $route;
$mc->{'drug_form'} = $form;
$mc->{'drug_strength'} = $strength;

# Test autoloader
throws_ok(sub { $mc->set_bs(1); }, qr/is not an auto\-set field/i, 'Got expected error when unable to set field');
throws_ok(sub { $mc->get_bs(); }, qr/is not an auto\-get field/i, 'Got expected error when unable to get field');
throws_ok(sub { $mc->do_something(); }, qr/is not a known subroutine/i, 'Got expected error when calling method that AUTOLOAD cannot handle');

$dose = 'edose';
ok(ref $mc->set_entered_dose($dose), "set entered dose");
is($dose,$mc->get_entered_dose(),"get/set entered dose");

$unit = 'eunit';
ok(ref $mc->set_entered_unit($unit), "set entered unit");
is($unit,$mc->get_entered_unit(),"get/set entered unit");

like($mc->get_drug_strength(), qr/\d/, "drug strength get");
like($mc->get_drug_route(), qr/\w/, "drug route get");
like($mc->get_drug_form(), qr/\w/, "drug form get");
like($mc->get_brand_name(), qr/\w/, "drug brand name get");
like($mc->get_active_name(), qr/\w/, "drug active name get");
like($mc->get_name(), qr/\w/, "drug name get");
unlike($mc->get_parent_route(), qr/\w/, "parent route is empty");

$dose = 'edose';
ok(ref $mc->set_entered_dose($dose), "set entered dose");
is($dose,$mc->get_entered_dose(),"get/set entered dose");

$unit = 'eunit';
ok(ref $mc->set_entered_unit($unit), "set entered unit");
is($unit,$mc->get_entered_unit(),"get/set entered unit");

like($mc->get_drug_strength(), qr/\d/, "drug strength get");
like($mc->get_drug_route(), qr/\w/, "drug route get");
like($mc->get_drug_form(), qr/\w/, "drug form get");
like($mc->get_brand_name(), qr/\w/, "drug brand name get");
like($mc->get_active_name(), qr/\w/, "drug active name get");
like($mc->get_name(), qr/\w/, "drug name get");
unlike($mc->get_parent_route(), qr/\w/, "parent route is empty");
ok(int($mc->get_drug_id()) && $mc->get_drug_id() !~ /\D/, "drug_id looks good");
my $href = $db->select_row("SELECT ndc_code FROM vantagerx..ndc_denorm WHERE drug_id='".$mc->get_active_id()."'");
ok($href->{'ndc_code'}, "active_id looks good: " . $mc->get_active_id());
ok(length($mc->get_packaging_id()) == 11, "ndc looks good");


##bogus ndc
eval{
  my $mc = IBEX::Medication::Component->new_from_packaging_id($db,undef,'bogusbogus');
};
ok((!$mc->{'ndc'}), "bogus ndc causes returns empty data");

##bogus ndc
eval{
  my $mc = IBEX::Medication::Component->new_from_drug_id($db,undef,777777777);
};
ok((!$mc->{'ndc'}), "bogus multum returns empty data");

##blank ndc and multum
eval{
  my $mc = IBEX::Medication::Component->new_from_packaging_id($db);
};
ok((!$mc->{'ndc'}), "blank drug identifiers returns empty data");

$mc = IBEX::Medication::Component->new_from_drug_id($db,undef,$MULTUM);
ok(ref $mc, "got blank component object");
is($mc->{'drug_db_type'},'M', "default type works");
like($mc->get_full_name(), qr/\w/,"full name is good " . $mc->get_full_name());

$dose = 'edose';
ok(ref $mc->set_entered_dose($dose), "set entered dose");
is($dose,$mc->get_entered_dose(),"get/set entered dose");

$unit = 'eunit';
ok(ref $mc->set_entered_unit($unit), "set entered unit");
is($unit,$mc->get_entered_unit(),"get/set entered unit");

like($mc->get_drug_strength(), qr/\d/, "drug strength get");
like($mc->get_drug_route(), qr/\w/, "drug route get");
like($mc->get_drug_form(), qr/\w/, "drug form get");
like($mc->get_brand_name(), qr/\w/, "drug brand name get");
like($mc->get_active_name(), qr/\w/, "drug active name get");
like($mc->get_name(), qr/\w/, "drug name get");
unlike($mc->get_parent_route(), qr/\w/, "parent route is empty");

$mc = IBEX::Medication::Component->new_from_drug_id($db,undef,$MULTUM,'drug name');
is($mc->get_brand_name(),'drug name',"passed in drug name works");

# Test some component save failures
my $failed;
$mc->{'ibex'} = undef;
$mc->{'site'} = undef;
throws_ok(sub { $failed = $mc->save() },      qr/No patient for/i, 'Component save failed without ibex and site');
throws_ok(sub { $failed = $mc->save($IBEX) }, qr/No patient for/i, 'Component save failed without site');
$mc->{'ibex'} = undef;
throws_ok(sub { $failed = $mc->save(undef, $SITE) }, qr/No patient for/i, 'Component save failed without ibex');

$mc->{'losecs'} = undef;
my $id = $mc->save($IBEX,$SITE);
ok(!$id, "Save failed without losecs");
$id = $mc->save($IBEX, $SITE, 1000);
if(!ok($id, "Commit to disk component worked with losecs")){
  diag($mc->{'db'}->error());
}
$mc->{'packaging_id'} = undef;
$mc->{'drug_category_id'} = undef;
$mc->{'drug_db_type'} = undef;
ok($mc->save($IBEX, $SITE, 1001), "Saved component without packaging id, drug category id, and drug db type set");

ok($mc->set_entered_dose('zdose'), "component bound entered_dose");
is($mc->get_entered_dose(),'zdose', "in memory get after set component entered_dose");

ok(!$mc->set_entered_dose('NOT A VALID DOSE. THIS SHOULD FAIL MISERABLY'), 'Did not set field with invalid data');

throws_ok(sub { $failed = IBEX::Medication::Component->load_from_patient($db, undef, $SITE); },   qr/bad parms for.+load_from_patient/i, 'load_from_patient failed without correct params');
throws_ok(sub { $failed = IBEX::Medication::Component->load_from_patient($db, 'jkdfi', $SITE); }, qr/invalid character value for cast specification/i, 'load_from_patient failed without valid id');
throws_ok(sub { $failed = IBEX::Medication::Component->load_from_patient($db, 100000, $SITE); },  qr/medication component.+does not exist/i, 'load_from_patient failed without valid id');

my $ccmc = IBEX::Medication::Component->load_from_patient($db,$id);
is($ccmc->{'drug_db_type'},'M',"reloaded drug db type is correct");
is($ccmc->get_entered_dose, 'zdose',"db committed entered_dose compare static");
is($ccmc->get_entered_dose, $mc->get_entered_dose(),"db committed entered_unit compare in memory OK");

ok($mc->set_entered_unit('zunit'), "component bound entered_unit");
is($mc->get_entered_unit(),'zunit', "in memory get after set component entered_unit");
undef $ccmc;
$ccmc = IBEX::Medication::Component->load_from_patient($db,$id);
is($ccmc->get_entered_unit, 'zunit',"db committed entered_unit compare static");
is($ccmc->get_entered_unit, $mc->get_entered_unit(),"db committed entered_unit compare in memory OK");
ok($ccmc->save(), "save previously stored component");

unlink $dtfl;

#add components to IBEX::Medication
$med = IBEX::Medication->new($db,0,$SITE);
ok($med->set_name('name is set')->set_route('route')->set_unit('unit')->set_schedule('sched')->set_dose('dose')->set_med_time('medtime')->set_med_repeat('medrepeat')->set_med_notes('mednotes')->set_med_barcode('medbarcode'), "set full new IBEX::Medication obj");

ok(!$med->add_component('not a component'), 'Could not add non-component to med');
ok(!$med->add_component($med), 'Could not add non-component to med');

$mc = IBEX::Medication::Component->new_from_packaging_id($db,undef,$STRONG_NDC,$SITE);
ok($mc->set_entered_dose('ydose')->set_entered_unit('yunit'), "set new component obj");
ok($med->add_component($mc), "add component to medication object");
is($mc->get_parent_route(),$med->get_route(),"referenced parent route in component");
is($mc->get_parent_route(),'route',"referenced parent route in component static");
my @comp = $med->get_components();
ok(@comp == 1, "exactly one component");
ok(ref $comp[0], "component is object");
$comp[0]->{'brand_name'} = 'brand_name';
is($med->get_name(), 'brand_name', 'Name returned from single component med is first component brand name');
is($med->set_name('brand name 2'), undef, 'Did not set name on a single-component med');


undef $failed;
undef $ccmc;

{
  show_form_strength('NN');
  component_init();
  my @parts = split(/\Q$delimiter/, $med->get_full_name());
  is(scalar @parts, 3, 'Got correct number of parts from full name without strength or form - '.$med->get_full_name());
  like($parts[0], qr/^brand_name/, 'Name appears in full name');
  is ($parts[2], 'route', 'Route appears at end of full name');
}

{
  show_form_strength('YN');
  component_init();
  my @parts = split(/\Q$delimiter/, $med->get_full_name());
  ok(@parts == 3, 'Got correct number of parts from full name with form and without strength');
  like($parts[0], qr/^brand_name/, 'Name appears in full name');
  is($parts[1], $mc->{'drug_strength'}.' '.$mc->{'drug_form'}.' - <B>Dose:</B> dose unit' , "Form/Ordered Dose appears in full name when enabled");
  is($parts[2], 'route', 'Route appears at end of full name');
}

{
  show_form_strength('NY');
  component_init();
  my @parts = split(/\Q$delimiter/, $med->get_full_name());
  ok(@parts == 3, 'Got correct number of parts from full name with strength and without form');
  like($parts[0], qr/^brand_name/, 'Name appears in full name');
  is($parts[1], $mc->{'drug_strength'}.' '.$mc->{'drug_form'}.' - <B>Dose:</B> dose unit' , "Form/Ordered Dose appears in full name when enabled");
  is($parts[2], 'route', 'Route appears at end of full name');
}

{
  show_form_strength('YY');
  component_init();
  my @parts = split(/\Q$delimiter/, $med->get_full_name());
  ok(@parts == 3, 'Got correct number of parts from full name with strength and form');
  like($parts[0], qr/^brand_name/, 'Name appears in full name');
  is($parts[1], $mc->{'drug_strength'}.' '.$mc->{'drug_form'}.' - <B>Dose:</B> dose unit' , "Form/Ordered Dose appears in full name when enabled");
  is($parts[2], 'route', 'Route appears at end of full name');
}

{
  my $mc = $med->{'components'}->[0];
  $med->{'type'} = 'M';
  my $form_backup = $mc->{'drug_form'};
  my $strength_backup = $mc->{'drug_strength'};
  $mc->{'drug_form'} = undef;
  $mc->{'drug_strength'} = undef;
  my $full_name = $med->get_full_name(1);
  my @parts = split(/\Q$delimiter/, $med->get_full_name());
  ok(@parts == 2, 'Got correct number of parts from full name with strength and form');
  like($parts[0], qr/^brand_name/, 'Name appears in full name');
  is($parts[1], 'route', 'Route appears at end of full name');

  $med->{'components'}->[0]->{'drug_strength'} = undef;
  $full_name = $med->get_full_name(1);
  @parts = split(/\Q$delimiter/, $med->get_full_name());
  ok(@parts == 2, 'Got correct number of parts from full name with strength and form');
  like($parts[0], qr/^brand_name/, 'Name appears in full name');
  is($parts[1], 'route', 'Route appears at end of full name');

  $med->{'route'} = undef;
  $full_name = $med->get_full_name(1);
  unlike($full_name, qr/route/, 'Route does not appear in full name when not present');

  my $route_backup = $med->{'components'}->[0]->{'drug_route'};
  $med->{'components'}->[0]->{'drug_route'} = undef;
  $full_name = $med->get_full_name(1);
  unlike($full_name, qr/\Q$route_backup/, 'Route does not appear in full name when component does not have a route');

  $med->{'components'}->[0]->{'drug_route'} = $route_backup;
  $med->{'route'} = 'route';

  $med->{'components'}->[0]->{'drug_form'} = $form_backup;
  $med->{'components'}->[0]->{'drug_strength'} = $strength_backup;
}

ok($db->execute("DELETE FROM med WHERE site='" . $SITE . "'"), "cleanup med table");
ok($db->execute("DELETE FROM med_details WHERE site='" . $SITE . "'"), "cleanup med_details table");

my $full_name = $med->get_full_name(1);
my $component =($med->get_components())[0];
my $drug_form = $component->{'drug_form'};
my $drug_strength = $component->{'drug_strength'};

my @parts = split(/\Q$delimiter/, $full_name);
ok(@parts == 3, "Got correct number of parts from full name with strength and form but no dose: [$full_name]");
like($parts[0], qr/^brand_name/, "Name appears in full name: [$full_name]");
like($parts[1], qr/\Q$drug_form/, "Drug form appears in full name when enabled: [$full_name]");
like($parts[1], qr/\Q$drug_strength/, "Drug strength appears in full name when enabled: [$full_name]");
unlike($full_name, qr/dose unit$/, "Dose and unit do not appear in full name when disabled: [$full_name]");
is($parts[2], $component->{'drug_route'}, "Route appears at end of full name: [$full_name]");
unlike($full_name, qr/<B>Dose:<\/B>/i, "Bolded dose label is not present in full name when disabled: [$full_name]");
is($med->get_med_name, 'brand_name', 'Med name returned from multicomponent med is first component brand name');


$med->{'components'}->[0]->{'drug_strength'} = undef;
$full_name = $med->get_full_name(1);
  $med->{'ibex'} = $IBEX;

ok($med->save($IBEX,$SITE), "save of fresh med and component");

my $ibex = $IBEX;
is($db->select_row("SELECT COUNT(*) AS cnt FROM med WHERE ibex ='$ibex'")->{'cnt'}, 1, "one med row is in the database for ibex=$ibex");
is($db->select_row("SELECT COUNT(*) AS cnt FROM med_details WHERE ibex ='$ibex'")->{'cnt'}, 1, "one med_details row is in the database for ibex=$ibex");

my $mc2 = IBEX::Medication::Component->new_from_drug_id($db,undef,55,"multum drug");
ok(ref $mc2, "success create second comoponent");
ok($med->add_component($mc2), "success add second component to med");
ok($med->is_combo(), "med is now a combination with two drugs added");
is($med->get_name(), 'name is set', "return correct name for medication");
is($med->get_med_name(), 'name is set', 'return correct med name for medication');
is($med->set_name('new name'), $med, 'Got med back on successful set name call');
$med->set_name('name is set');

@parts = split(/\Q$delimiter/, $med->get_combo_name());
ok(@parts == 3, 'Correct number of parts for combo med name');
is($parts[0], 'name is set', 'Combo name has name');
is($parts[1], 'dose unit', 'Combo name has doese and unit');
is($parts[2], 'route', 'Combo name has route');

@parts = split(/\Q$delimiter/, $med->get_full_name());
ok(@parts == 2, 'Correct number of parts for multicomponent med full name');
like($parts[0], qr/^name is set/, 'Name appears in med full name');
like($parts[0], qr/<B>Dose:<\/B>/i, 'Bolded dose label appears in med full name when enabled');
like($parts[0], qr/dose unit$/, 'Dose and unit appear in med full name');
is($parts[1], 'route', 'Route appears in med full name');

@parts = split(/\Q$delimiter/, $med->get_full_name(1));
ok(@parts == 2, 'Correct number of parts for multicomponent med full name when not showing dose');
like($parts[0], qr/^name is set/, 'Name appears in med full name');
unlike($parts[0], qr/<B>Dose:<\B>/i, 'Bolded dose label does not appear in med full name when disabled');
unlike($parts[0], qr/dose unit$/, 'Dose and unit do not appear in med full name when disabled');
is($parts[1], 'route', 'Route appears in med full name');


#test the loading of medications from groups

#if needed, create a combo medication.
my $combo_group_type = $db->select_row("SELECT num FROM cde WHERE type='T' AND altcode='X' AND SITE=".$SITE);
if(!$combo_group_type->{'num'}) {
  $db->execute("INSERT INTO cde (type,status,site,name,dateadd,datechg,usradd,usrchg,grptype,altcode,svc) VALUES('T','A',".$SITE.",'Combo','','','','','','X','')");
  $combo_group_type = $db->select_row("SELECT num FROM cde WHERE type='T' AND altcode='X' AND SITE=".$SITE);
}
my $combo_group_sel = $db->select_row("SELECT num FROM cde WHERE type='G' AND grptype=$combo_group_type->{'num'}");
if(!$combo_group_sel->{'num'}) {
  $db->execute("INSERT INTO cde (type,status,site,name,dateadd,datechg,usradd,usrchg,grptype,altcode,svc) VALUES('G','A',".$SITE.",'Combo','','','','',$combo_group_type->{'num'},'','')");
  $combo_group_sel = $db->select_row("SELECT num FROM cde WHERE type='G' AND grptype=$combo_group_type->{'num'}");
}
#if needed, create a medication group and include the combo and one other med
my $med_group_type = $db->select_row("SELECT num FROM cde WHERE type='T' AND altcode='M' AND SITE=".$SITE);
if(!$med_group_type->{'num'}) {
  $db->execute("INSERT INTO cde (type,status,site,name,dateadd,datechg,usradd,usrchg,grptype,altcode,svc) VALUES('T','A',".$SITE.",'Meds','','','','','','M','')");
  $med_group_type = $db->select_row("SELECT num FROM cde WHERE type='T' AND altcode='M' AND SITE=".$SITE);
}
my $med_group_sel = $db->select_row("SELECT num FROM cde WHERE type='G' AND grptype=$med_group_type->{'num'}");
if(!$med_group_sel->{'num'}) {
  $db->execute("INSERT INTO cde (type,status,site,name,dateadd,datechg,usradd,usrchg,grptype,altcode,svc) VALUES('G','A',".$SITE.",'Meds','','','','',$med_group_type->{'num'},'','')");
  $med_group_sel = $db->select_row("SELECT num FROM cde WHERE type='G' AND grptype=$med_group_type->{'num'}");
}

$db->execute('DELETE FROM grp WHERE site=?', $SITE);
$inserts{'grp'} = [
  {
    'num'     => $med_group_sel->{'num'},
    'type'    => 'M',
    'code'    => '38779181908',
    'svctype' => '0',
    'site'    => $SITE,
    'name'    => 'Ephedrine Sulfate : Powder : Sulfate : Compounding',
    'face'    => '',
    'cpt'     => '',
    'route'   => 'ORAL',
    'dose'    => '5',
    'unit'    => 'MG',
  },
  {
    'num'     => $med_group_sel->{'num'},
    'type'    => 'X',
    'code'    => $combo_group_sel->{'num'},
    'svctype' => '0',
    'site'    => $SITE,
    'name'    => 'Combo Med',
    'face'    => '',
    'cpt'     => '',
    'route'   => 'IV',
    'dose'    => '1',
    'unit'    => 'L',
  },
  {
    'num'     => $combo_group_sel->{'num'},
    'type'    => 'M',
    'code'    => '38779181908',
    'svctype' => '0',
    'site'    => $SITE,
    'name'    => 'Ephedrine Sulfate : Powder : Sulfate : Compounding',
    'face'    => '',
    'cpt'     => '',
    'route'   => '',
    'dose'    => '10',
    'unit'    => 'MG',
  },
  {
    'num'     => $combo_group_sel->{'num'},
    'type'    => 'M',
    'code'    => '54569128500',
    'svctype' => '0',
    'site'    => $SITE,
    'name'    => 'Lidocaine Viscous : Solution : 2% : Mucous Membrane',
    'face'    => '',
    'cpt'     => '',
    'route'   => '',
    'dose'    => '1',
    'unit'    => 'L',
  },
];
foreach(@{$inserts{'grp'}}) {
  table_insert('grp', $_);
}

my $med_sel = $db->select_row('SELECT id FROM grp WHERE type=? AND num=? AND site=?', 'M', $med_group_sel->{'num'}, $SITE);

# Test load_from_group failures
my $failed_group;
throws_ok(sub { $failed_group = IBEX::Medication::Component->load_from_group($db, undef, undef); },           qr/Bad parms for.+/, 'load_from_group failed without required params');
throws_ok(sub { $failed_group = IBEX::Medication::Component->load_from_group($db, 1, undef); },               qr/Bad parms for.+/, 'load_from_group failed without required params');
throws_ok(sub { $failed_group = IBEX::Medication::Component->load_from_group($db, undef, $SITE); },           qr/Bad parms for.+/, 'load_from_group failed without required params');
throws_ok(sub { $failed_group = IBEX::Medication->load_from_group($db, 0, undef, undef, undef); },            qr/Bad parms for.+/, 'load_from_group failed without required params');
throws_ok(sub { $failed_group = IBEX::Medication->load_from_group($db, 0, $IBEX, undef, undef); },            qr/Bad parms for.+/, 'load_from_group failed without required params');
throws_ok(sub { $failed_group = IBEX::Medication->load_from_group($db, 0, undef, $SITE, undef); },            qr/Bad parms for.+/, 'load_from_group failed without required params');
throws_ok(sub { $failed_group = IBEX::Medication->load_from_group($db, 0, undef, undef, $med_sel->{'id'}); }, qr/Bad parms for.+/, 'load_from_group failed without required params');
throws_ok(sub { $failed_group = IBEX::Medication->load_from_group($db, 0, $IBEX, $SITE, undef); },            qr/Bad parms for.+/, 'load_from_group failed without required params');
throws_ok(sub { $failed_group = IBEX::Medication->load_from_group($db, 0, $IBEX, undef, $med_sel->{'id'}); }, qr/Bad parms for.+/, 'load_from_group failed without required params');
throws_ok(sub { $failed_group = IBEX::Medication->load_from_group($db, 0, undef, $SITE, $med_sel->{'id'}); }, qr/Bad parms for.+/, 'load_from_group failed without required params');

set_field('grp', "num=$med_group_sel->{'num'} AND id='$med_sel->{id}' AND site=$SITE", 'type', 'H');
throws_ok(sub { $failed_group = IBEX::Medication->load_from_group($db, 0, $IBEX, $SITE, $med_sel->{'id'}); }, qr/Bad 'type' parm.+/, 'load_from_group failed when loading with invalid group type');

undef $failed_group;

set_field('grp', "num=$med_group_sel->{'num'} AND id='$med_sel->{id}' AND site=$SITE", {'type' => 'M', 'dose' => ''});
my $comp_grp = IBEX::Medication::Component->load_from_group($db, $med_sel->{id}, $SITE, 'X');
is($comp_grp->get_entered_dose(), '*', 'Component grp entry without dose has "*" for entered dose');

set_field('grp', "num=$med_group_sel->{'num'} AND id='$med_sel->{id}' AND site=$SITE", 'dose', 100);
my $comp_grp = IBEX::Medication::Component->load_from_group($db, $med_sel->{id}, $SITE, 'X');
is($comp_grp->get_entered_dose(), '100', 'Component grp entry with dose has expected entered dose');

my $comp_grp = IBEX::Medication::Component->load_from_group($db, $med_sel->{id}, $SITE);
is($comp_grp->get_entered_dose(), undef, 'Component grp entry not set without type=X');

set_field('grp', "num=$med_group_sel->{'num'} AND id='$med_sel->{id}' AND site=$SITE", 'type', 'M');
my $group_med = IBEX::Medication->load_from_group($db,0,$IBEX,$SITE,$med_sel->{'id'});
ok($group_med->is_drug(), "group med: a single drug ($med_sel->{'id'})");

my $info = {'dose' => 'DOSE', 'unit' => 'UNIT', 'route' => 'ROUTE', 'time' => 'TIME', 'notes' => 'NOTES', 'repeat' => 'REPEAT'};
my $default_med = IBEX::Medication->load_from_group($db, 0, $IBEX, $SITE, $med_sel->{'id'}, $info);
is($default_med->get_dose(), $info->{'dose'}, 'Provided dose was set');
is($default_med->get_unit(), $info->{'unit'}, 'Provided unit was set');
is($default_med->get_route(), $info->{'route'}, 'Provided route was set');
is($default_med->get_med_time(), $info->{'time'}, 'Provided med time was set');
is($default_med->get_med_notes(), $info->{'notes'}, 'Provided notes were set');
is($default_med->get_med_repeat(), $info->{'repeat'}, 'Provided repeat was set');

$info->{'notes'} = 'These notes are much much to long to be stored in our database column, so hopefully lib16 substrings them to make them fit.  These notes are much much to long to be stored in our database column, so hopefully lib16 substrings them to make them fit.';
$default_med = IBEX::Medication->load_from_group($db, 0, $IBEX, $SITE, $med_sel->{'id'}, $info);
is($default_med->get_med_notes(), substr($info->{'notes'}, 0, 255), 'Notes were properly substringed to 255 characters');

my $combo_sel = $db->select_row("SELECT id FROM grp WHERE type='X' AND num=$med_group_sel->{'num'} AND site=".$SITE);
my $combo_med = IBEX::Medication->load_from_group($db,0,$IBEX,$SITE,$combo_sel->{'id'});
ok($combo_med->is_combo(), "combo med: is a combo drug ($combo_sel->{'id'})");

#test the high level classes that represent medications that are attached to patients
##diag("test high level classes for working with med on patient");
$med = IBEX::Medication->new($db,0);
$med->add_component(IBEX::Medication::Component->new_from_packaging_id($db,undef,$STRONG_NDC,$SITE));

ok($med->set_route('route')->set_unit('unit')->set_schedule('sched')->set_dose('dose')->set_med_time('medtime')->set_med_repeat('medrepeat')->set_med_notes('mednotes')->set_med_barcode('medbarcode'), "set full new IBEX::Medication obj");

# load_quick_list
# TODO: Bug in error message: Should be 'load_quick_list', not 'load_from_quick_list'
my $failed_ql;
throws_ok(sub { $failed_ql = IBEX::Medication->load_quick_list(undef, undef, undef, undef, undef); }, qr/Bad parms for.+load_from_quick_list/i, 'load_quick_list failed when missing required params');
throws_ok(sub { $failed_ql = IBEX::Medication->load_quick_list($db, undef, undef, undef, undef); },   qr/Bad parms for.+load_from_quick_list/i, 'load_quick_list failed when missing required params');
throws_ok(sub { $failed_ql = IBEX::Medication->load_quick_list($db, $USER, undef, undef, undef); },   qr/Bad parms for.+load_from_quick_list/i, 'load_quick_list failed when missing required params');
throws_ok(sub { $failed_ql = IBEX::Medication->load_quick_list($db, $USER, $IBEX, undef, undef); }, qr/Bad parms for.+load_from_quick_list/i, 'load_quick_list failed when missing required params');
throws_ok(sub { $failed_ql = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, undef); }, qr/Bad parms for.+load_from_quick_list/i, 'load_quick_list failed when missing required params');

# TODO: These need to be tested better, but it's a limitation of lib16's design.
# There's no way (that I can think of) to verify that the SQL is created properly
# based on the various site settings that affect it, other than recoding it here.

# Type M tests
my @ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', undef, 'TOP 100');
ok(@ret == 0, 'Got expected number of results back');

@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', '001', 'TOP 100');
ok(@ret == 0, 'Got expected number of results back');

# Build a small formulary to for the following tests
foreach my $tbl ('frm', 'formulary_match') {
  $db->execute("DELETE FROM $tbl WHERE site=?", $SITE);
}
my $entry = {
  'ndc'       => $drug->{'ndc'},
  'dnum'      => $drug->{'drug'},
  'svc'       => '',
  'aliencode' => '',
  'usradd'    => 0,
  'dateadd'   => '',
  'multum'    => $drug->{'multum'},
  'site'      => $SITE,
  'inpat'     => 'N',
  'outpat'    => 'N',
  'pyxis'     => 'Y',
  'brand'     => $drug->{'brand'},
  'active'    => $drug->{'active'},
  'drugcat'   => $drug->{'drugcat'},
};
push(@{$inserts{'frm'}}, $entry);
table_insert('frm', $entry);

$entry = {
  'site'   => $SITE,
  'ndc'    => $drug->{'ndc'},
  'inpat'  => 0,
  'outpat' => 0,
  'pyxis'  => 0,
};
push(@{$inserts{'formulary_match'}}, $entry);
table_insert('formulary_match', $entry);

## Type M tests
set_matches({'medexactmatch' => 'N', 'medinpat' => 'N', 'medoutpat' => 'N', 'medpyxis' => 'N'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_matches({'medexactmatch' => 'N', 'medinpat' => 'N', 'medoutpat' => 'N', 'medpyxis' => 'Y'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_matches({'medexactmatch' => 'N', 'medinpat' => 'N', 'medoutpat' => 'Y', 'medpyxis' => 'N'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_matches({'medexactmatch' => 'N', 'medinpat' => 'N', 'medoutpat' => 'Y', 'medpyxis' => 'Y'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_matches({'medexactmatch' => 'N', 'medinpat' => 'Y', 'medoutpat' => 'N', 'medpyxis' => 'N'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_matches({'medexactmatch' => 'N', 'medinpat' => 'Y', 'medoutpat' => 'N', 'medpyxis' => 'Y'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_matches({'medexactmatch' => 'N', 'medinpat' => 'Y', 'medoutpat' => 'Y', 'medpyxis' => 'N'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_matches({'medexactmatch' => 'N', 'medinpat' => 'Y', 'medoutpat' => 'Y', 'medpyxis' => 'Y'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_field('formulary_match', "site=$SITE", {'inpat' => '4', 'outpat' => '4', 'pyxis' => 0});
set_matches({'medexactmatch' => 'N', 'medinpat' => 'N', 'medoutpat' => 'N', 'medpyxis' => 'N'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_matches({'medexactmatch' => 'N', 'medinpat' => 'N', 'medoutpat' => 'N', 'medpyxis' => 'Y'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_matches({'medexactmatch' => 'N', 'medinpat' => 'N', 'medoutpat' => 'Y', 'medpyxis' => 'N'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_matches({'medexactmatch' => 'N', 'medinpat' => 'N', 'medoutpat' => 'Y', 'medpyxis' => 'Y'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_matches({'medexactmatch' => 'N', 'medinpat' => 'Y', 'medoutpat' => 'N', 'medpyxis' => 'N'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_matches({'medexactmatch' => 'N', 'medinpat' => 'Y', 'medoutpat' => 'N', 'medpyxis' => 'Y'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_matches({'medexactmatch' => 'N', 'medinpat' => 'Y', 'medoutpat' => 'Y', 'medpyxis' => 'N'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_matches({'medexactmatch' => 'N', 'medinpat' => 'Y', 'medoutpat' => 'Y', 'medpyxis' => 'Y'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_field('formulary_match', "site=$SITE", {'inpat' => '4', 'outpat' => '0', 'pyxis' => '4'});
set_matches({'medexactmatch' => 'Y', 'medinpat' => 'N', 'medoutpat' => 'N', 'medpyxis' => 'N'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M');
is(scalar @ret, 3, 'Got expected number of results back'); # free text entry always returned
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M');
is(scalar @ret, 3, 'Got expected number of results back');

set_matches({'medexactmatch' => 'Y', 'medinpat' => 'N', 'medoutpat' => 'N', 'medpyxis' => 'Y'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M');
is(scalar @ret, 3, 'Got expected number of results back'); # free text entry always returned
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M');
is(scalar @ret, 3, 'Got expected number of results back');

set_matches({'medexactmatch' => 'Y', 'medinpat' => 'N', 'medoutpat' => 'Y', 'medpyxis' => 'N'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M');
is(scalar @ret, 3, 'Got expected number of results back'); # free text entry always returned
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M');
is(scalar @ret, 3, 'Got expected number of results back');

set_matches({'medexactmatch' => 'Y', 'medinpat' => 'N', 'medoutpat' => 'Y', 'medpyxis' => 'Y'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M');
is(scalar @ret, 3, 'Got expected number of results back'); # free text entry always returned
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M');
is(scalar @ret, 3, 'Got expected number of results back');

set_matches({'medexactmatch' => 'Y', 'medinpat' => 'Y', 'medoutpat' => 'N', 'medpyxis' => 'N'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M');
is(scalar @ret, 3, 'Got expected number of results back'); # free text entry always returned
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'M');
is(scalar @ret, 3, 'Got expected number of results back');

## Type P tests
# Rx quick lists loads ignore 'ft' entries if they exist and any filters are enabled (this may need to change)
# but for now is not a problem since there is no way to create a 'ft' entry in Rx quick lists
set_field('rxl', "usr=$USER AND site=$SITE", 'type', 'P');

set_field('formulary_match', "site=$SITE", {'inpat' => '0', 'outpat' => '0', 'pyxis' => '0'});
set_matches({'rxexactmatch' => 'N', 'rxinpat' => 'N', 'rxoutpat' => 'N', 'rxpyxis' => 'N'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_matches({'rxexactmatch' => 'N', 'rxinpat' => 'N', 'rxoutpat' => 'N', 'rxpyxis' => 'Y'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_matches({'rxexactmatch' => 'N', 'rxinpat' => 'N', 'rxoutpat' => 'Y', 'rxpyxis' => 'N'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_matches({'rxexactmatch' => 'N', 'rxinpat' => 'N', 'rxoutpat' => 'Y', 'rxpyxis' => 'Y'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_matches({'rxexactmatch' => 'N', 'rxinpat' => 'Y', 'rxoutpat' => 'N', 'rxpyxis' => 'N'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_matches({'rxexactmatch' => 'N', 'rxinpat' => 'Y', 'rxoutpat' => 'N', 'rxpyxis' => 'Y'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_matches({'rxexactmatch' => 'N', 'rxinpat' => 'Y', 'rxoutpat' => 'Y', 'rxpyxis' => 'N'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_matches({'rxexactmatch' => 'N', 'rxinpat' => 'Y', 'rxoutpat' => 'Y', 'rxpyxis' => 'Y'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_field('formulary_match', "site=$SITE", {'inpat' => '4', 'outpat' => '4', 'pyxis' => '0'});
set_matches({'rxexactmatch' => 'N', 'rxinpat' => 'N', 'rxoutpat' => 'N', 'rxpyxis' => 'N'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_matches({'rxexactmatch' => 'N', 'rxinpat' => 'N', 'rxoutpat' => 'N', 'rxpyxis' => 'Y'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_matches({'rxexactmatch' => 'N', 'rxinpat' => 'N', 'rxoutpat' => 'Y', 'rxpyxis' => 'N'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_matches({'rxexactmatch' => 'N', 'rxinpat' => 'N', 'rxoutpat' => 'Y', 'rxpyxis' => 'Y'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_matches({'rxexactmatch' => 'N', 'rxinpat' => 'Y', 'rxoutpat' => 'N', 'rxpyxis' => 'N'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_matches({'rxexactmatch' => 'N', 'rxinpat' => 'Y', 'rxoutpat' => 'N', 'rxpyxis' => 'Y'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_matches({'rxexactmatch' => 'N', 'rxinpat' => 'Y', 'rxoutpat' => 'Y', 'rxpyxis' => 'N'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_matches({'rxexactmatch' => 'N', 'rxinpat' => 'Y', 'rxoutpat' => 'Y', 'rxpyxis' => 'Y'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', undef, undef);
is(scalar @ret, 3, 'Got expected number of results back');
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P', '001', 20);
is(scalar @ret, 2, 'Got expected number of results back');

set_field('formulary_match', "site=$SITE", {'inpat' => '4', 'outpat' => '0', 'pyxis' => '4'});
set_matches({'rxexactmatch' => 'Y', 'rxinpat' => 'N', 'rxoutpat' => 'N', 'rxpyxis' => 'N'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P');
is(scalar @ret, 3, 'Got expected number of results back'); # free text entry always returned
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P');
is(scalar @ret, 3, 'Got expected number of results back');

set_matches({'rxexactmatch' => 'Y', 'rxinpat' => 'N', 'rxoutpat' => 'N', 'rxpyxis' => 'Y'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P');
is(scalar @ret, 3, 'Got expected number of results back'); # free text entry always returned
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P');
is(scalar @ret, 3, 'Got expected number of results back');

set_matches({'rxexactmatch' => 'Y', 'rxinpat' => 'N', 'rxoutpat' => 'Y', 'rxpyxis' => 'N'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P');
is(scalar @ret, 3, 'Got expected number of results back'); # free text entry always returned
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P');
is(scalar @ret, 3, 'Got expected number of results back');

set_matches({'rxexactmatch' => 'Y', 'rxinpat' => 'N', 'rxoutpat' => 'Y', 'rxpyxis' => 'Y'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P');
is(scalar @ret, 3, 'Got expected number of results back'); # free text entry always returned
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P');
is(scalar @ret, 3, 'Got expected number of results back');

set_matches({'rxexactmatch' => 'Y', 'rxinpat' => 'Y', 'rxoutpat' => 'N', 'rxpyxis' => 'N'});
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P');
is(scalar @ret, 3, 'Got expected number of results back'); # free text entry always returned
@ret = IBEX::Medication->load_quick_list($db, $USER, $IBEX, $SITE, 'P');
is(scalar @ret, 3, 'Got expected number of results back');

# load_from_quick_list
throws_ok(sub { $failed_ql = IBEX::Medication->load_from_quick_list($db, 0, $IBEX, $SITE, undef); },      qr/Bad parms for.+load_from_quick_list/i, 'load_from_quick_list failed when missing rxl num');
throws_ok(sub { $failed_ql = IBEX::Medication->load_from_quick_list($db, 0, undef, $SITE, undef); },        qr/Bad parms for.+load_from_quick_list/i, 'load_from_quick_list failed when missing rxl num and ibex');
throws_ok(sub { $failed_ql = IBEX::Medication->load_from_quick_list($db, 0, $IBEX, undef, undef); },      qr/Bad parms for.+load_from_quick_list/i, 'load_from_quick_list failed when missing rxl num and site');
throws_ok(sub { $failed_ql = IBEX::Medication->load_from_quick_list($db, 0, $IBEX, $SITE, 'abillion'); }, qr/Quick list entry.+for user.+was not found/i, 'load_from_quick_list failed when given invalid rxl num');

throws_ok(sub { $failed = IBEX::Patient::Meds->new(undef, undef, undef, undef, 'M'); },   qr/Bad parms.+for.+_new/i, 'Got expected error message when lacking required params');
throws_ok(sub { $failed = IBEX::Patient::Meds->new($db, undef, undef, undef, 'M'); },     qr/Bad parms.+for.+_new/i, 'Got expected error message when lacking required params');
throws_ok(sub { $failed = IBEX::Patient::Meds->new(undef, $IBEX, undef, undef, 'M'); }, qr/Bad parms.+for.+_new/i, 'Got expected error message when lacking required params');
throws_ok(sub { $failed = IBEX::Patient::Meds->new(undef, undef, $SITE, undef, 'M'); },   qr/Bad parms.+for.+_new/i, 'Got expected error message when lacking required params');
throws_ok(sub { $failed = IBEX::Patient::Meds->new(undef, undef, undef, $USER, 'M'); },   qr/Bad parms.+for.+_new/i, 'Got expected error message when lacking required params');
throws_ok(sub { $failed = IBEX::Patient::Meds->new(undef, undef, undef, undef, undef); }, qr/Bad parms.+for.+_new/i, 'Got expected error message when lacking required params');
throws_ok(sub { $failed = IBEX::Patient::Meds->new($db, $IBEX, $SITE, undef, undef); }, qr/Bad parms.+for.+_new/i, 'Got expected error message when lacking required params');
throws_ok(sub { $failed = IBEX::Patient::Meds->new($db, $IBEX, $SITE, $USER, ''); },    qr/Bad parms.+for.+_new/i, 'Got expected error message when lacking required params');
throws_ok(sub { $failed = IBEX::Patient::Meds->new($db, $IBEX, undef, $USER, ''); },    qr/Bad parms.+for.+_new/i, 'Got expected error message when lacking required params');

foreach my $class ("IBEX::Patient::Meds::MedSvc", "IBEX::Patient::Meds::Rx") {
  foreach my $tbl ('med', 'med_details') {
    ok($db->execute("DELETE FROM $tbl WHERE site=?", $SITE), "cleanup $tbl table");
  }

  my $patmeds = $class->new($db,$IBEX,$SITE,$USER);

  ok(!$patmeds->add_order($patmeds,$USER), 'Could not add order of invalid type');
  ok(!$patmeds->add_order($med,undef), 'Could not add order without ordering user');
  ok(!$patmeds->add_order('',$USER), 'Could not add order of invalid type');

  my $l1 = $patmeds->add_order($med,$USER);
  ok($l1, "first add_order worked");
  is($db->select_row("SELECT COUNT(*) AS cnt FROM med WHERE ibex ='$ibex'")->{'cnt'}, 1, "one med row is in the database");
  is($db->select_row("SELECT COUNT(*) AS cnt FROM med_details WHERE ibex ='$ibex'")->{'cnt'}, 1, "one med_details row is in the database");
  sleep(2);

  my $med2 = IBEX::Medication->new($db,0);
  $med2->add_component(IBEX::Medication::Component->new_from_packaging_id($db,undef,$SECOND_NDC,$SITE));

  my $l2 = $patmeds->add_order($med2,2,3);
  ok($l2, "second add_order worked");
  is($med2->{'order_for_usr'}, 2, 'Order for user set');
  is($med2->{'order_usr'}, 3, 'Order user set');

  is($db->select_row("SELECT COUNT(*) AS cnt FROM med WHERE ibex ='$ibex'")->{'cnt'}, 2, "two med row is in the database");
  is($db->select_row("SELECT COUNT(*) AS cnt FROM med_details WHERE ibex ='$ibex'")->{'cnt'}, 2, "two med_details row is in the database");
  ok($l1 ne $l2, "two distinct orders have been placed");
  my $count=0;
  while(my $res = $db->select_rows("SELECT DISTINCT losecs FROM med where site=" . $SITE)){
    $count++;
  }
  is($count,2, "two distinct orders have been placed in med table");
  $count=0;
  while(my $res = $db->select_rows("SELECT DISTINCT losecs FROM med_details where site=" . $SITE)){
    $count++;
  }
  is($count,2, "two distinct orders have been placed in med_details table");

  my @orders = $patmeds->get_orders();
  ok(@orders == 2, "get_orders returned correct number of orders");

  foreach my $order (@orders) {
    my $ret_ord = $patmeds->get_order($order->{'losecs'});
    ok((ref($ret_ord) eq "IBEX::Medication"), "Retrieved specific order through get_order");
  }
  is($patmeds->get_order(''), undef, 'Got expected return from get_order when losecs not provided');

  set_field('rxl', "usr=$USER", 'type', 'M');
  my $med_num = $db->select_row('SELECT num FROM rxl WHERE site=? AND usr=? AND type=? AND brand=? AND doseform=?', $SITE, $USER, 'M', 'Dapsone', 'Tablet')->{'num'};
  my $med = IBEX::Medication->load_from_quick_list($db,$USER,$IBEX,$SITE,$med_num);
  my @component1 = $med->get_components();
  ok((ref($component1[0]) eq "IBEX::Medication::Component"), "Component object correct");
  ok($component1[0]->get_packaging_id(), "Got packaging ID");
  $med->load_component($component1[0]);
  my @component2 = $med->get_components();
  ok(@component2 == (@component1 + 1), "Component loaded");
  is($component2[1]->get_dose_unit_description(), '*', 'Blank unit/dose combo returned correctly');
  $component2[1]->{'entered_unit'} = 'MG';
  like($component2[1]->get_dose_unit_description(), qr/^\*\s+\w+/, 'Blank dose/provided unit combo returned correctly');
  $component2[1]->{'entered_dose'} = '100 MG';
  like($component2[1]->get_dose_unit_description(), qr/^100 MG\s+\w+/, 'Provided dose/unit combo returned correctly');
  like($component2[1]->get_entered_unit_description(), qr/\S/, "Got entered unit description");
  like($component2[1]->get_entered_unit_printed_description(), qr/\S/, "Got entered unit printed description");
  like($component2[1]->get_dose_unit_description(), qr/\S/, "Got dose unit description");
  like($component2[1]->get_combo_name(), qr/\S/, "Got combo name");

  my $no_component_num = $db->select_row("SELECT num FROM rxl WHERE site=" . $SITE . " AND usr=$USER AND type='M' AND brand='FT_Dapsone' AND doseform='Tablet'")->{'num'};
  $med = IBEX::Medication->load_from_quick_list($db, $USER, $IBEX, $SITE, $no_component_num);
  ok(scalar @{$med->{'components'}} == 0, 'No components for an FT med');

  my $no_component_num_2 = $db->select_row("SELECT num FROM rxl WHERE site=" . $SITE . " AND usr=$USER AND type='M' AND brand='NA_Dapsone' AND doseform='Tablet'")->{'num'};
  $med = IBEX::Medication->load_from_quick_list($db, $USER, $IBEX, $SITE, $no_component_num_2);
  ok(scalar @{$med->{'components'}} == 1, 'One component for an invalid NDC med');
  ok(!$med->{'components'}->[0]->{'packaging_id'}, 'No packaging_id in component from an invalid NDC');

  $med = IBEX::Medication->load_from_quick_list($db, $USER, $IBEX, $SITE, $no_component_num);
  unlike($med->get_full_name(), qr/Tablet/, 'Dose form not displayed in med full name when disabled');

  $med = IBEX::Medication->load_from_quick_list($db, $USER, $IBEX, $SITE, $no_component_num);
  unlike($med->get_full_name(), qr/100 mg/, 'Drug strength not displayed in med full name when disabled');
}

%IBEX::Medication::multum_denorm = ();
%IBEX::Medication::multum_ndcdnum = ();

my %brands;
while(my $res = $db->select_rows('SELECT TOP 10 * FROM vantagerx..ndc_denorm')) {
  next if exists $brands{$res->{'brand_description'}};
  $brands{$res->{'brand_description'}} = $res;
}
foreach(values %brands) {
  my $med = IBEX::Medication->new($db,0,$SITE);
  my $res = IBEX::Medication::get_drug_info_from_brand($med, $_->{'brand_description'}, $db);
  ok($res->{'brand'} eq $_->{'brand_description'} && $res->{'drug'} eq $_->{'drug_id'}, "get_drug_info_from_brand('$_->{'brand_description'}') returned expected info");
  my $second = IBEX::Medication::get_drug_info_from_brand($med, $_->{'brand_description'}, $db);
  ok($res->{'brand'} eq $second->{'brand'} && $res->{'drug'} eq $second->{'drug'}, "get_drug_info_from_brand($_->{'brand_description'}') repeat call returned expected info");
}
my $med = IBEX::Medication->new($db,0,$SITE);
is(IBEX::Medication::get_drug_info_from_brand($med, 'this is not real, I hope', $db), undef, 'expected return from bad call to get_drug_info_from_brand()');

# Test printing
{
  # Initial testing needs to be done with a non-P ptype device. Create one for us to use.
  my $prn_desc = 'Test Printer 4 lib16';
  my $dvc = {
    'ptype'     => 'C',
    'site'      => $SITE,
    'status'    => 'Y',
    'type'      => 'W',
    'address'   => get_root() . 'temp',
    'dname'     => 1,
    'descrip'   => $prn_desc,
    'tray'      => '',
    'rx'        => '',
    'form'      => '',
    'dis'       => '',
    'ord'       => '',
    'pfunction' => 'P',
    'charthem'  => '06020000',
    'formhem'   => '06020000',
    'debug'     => 'N',
    'vdevice'   => '',
    'location'  => '',
  };
  table_insert('dvc', $dvc);
  push(@{$inserts{'dvc'}}, $dvc);
  my $prn_num = $db->select_row('SELECT * FROM dvc WHERE descrip=? AND site=?', $prn_desc, $SITE)->{'num'};
  set_field('dvc', "num=$prn_num", 'ptype', 'C');
  set_field('drs', "num=$USER", 'prn', $prn_num);

  my $med = IBEX::Patient::Meds::MedSvc->new($db, $IBEX, $SITE, $USER);
  my @orders = $med->get_orders();
  my @losecs = map { $_->get_losecs() } @orders;
  is($med->print_med({'copies' => 1, 'meds' => []}), undef, 'Undef return from print_med without meds');
  ok(!@print_output, 'No print output yet');
#  throws_ok(sub { $med->print_med({'copies' => 1, 'meds' => [], 'losecs' => ['a']}) }, qr/does not exist for patient/i, 'Print with invalid losecs dies');
#  ok(!@print_output, 'No print output yet');
  delete @{$med}{'org','patient','drs'};
  $med->print_med({'copies' => 1, 'meds' => \@orders});
  ok(@print_output, 'Got print output when using orders');
  $med->print_med({'copies' => 1, 'meds' => [], 'losecs' => \@losecs});
  ok(@print_output, 'Got print output when using a losecs list');

  my $info = {'drs' => 1, 'org' => 2, 'patient' => 3};
  my $med = IBEX::Patient::Meds::MedSvc->new($db, $IBEX, $SITE, $USER, $info);
  foreach(keys %{$info}) {
    is($med->{$_}, $info->{$_}, "Property '$_' set when provided to constructor");
  }

  # First test patient header stuff
  # Start with a patient that lacks age, weight, and a location
  set_field('pat', "ibex='$IBEX'", {'gender' => 'M', 'age' => 0, 'ageunits' => '', 'weight' => 0, 'dept' => '', 'ward' => '', 'bed' => ''});
  my $med = IBEX::Patient::Meds::MedSvc->new($db, $IBEX, $SITE, $USER);
  $med->print_med({'copies' => 1, 'meds' => \@orders});
  find_in_print('Age:  Gender: M');
  find_in_print('  Wt: ', 1);
  find_in_print(' Dept: ', 1);
  find_in_print(' Ward: ', 1);
  find_in_print(' Bed: ', 1);

  # Patient with an estimated weight, and a dept, ward and bed
  set_field('pat', "ibex='$IBEX'", {'weight' => -1, 'dept' => 'ED', 'ward' => 'FT', 'bed' => '10'});
  my $med = IBEX::Patient::Meds::MedSvc->new($db, $IBEX, $SITE, $USER);
  $med->print_med({'copies' => 1, 'meds' => \@orders});
  find_in_print('  Wt: 1.0 Kg (est.)');
  find_in_print(' Dept: ');
  find_in_print(' Ward: ');
  find_in_print(' Bed: 10');

  # Patient with a normal weight
  set_field('pat', "ibex='$IBEX'", 'weight', 1);
  my $med = IBEX::Patient::Meds::MedSvc->new($db, $IBEX, $SITE, $USER);
  $med->print_med({'copies' => 1, 'meds' => \@orders});
  find_in_print('  Wt: 1.0 Kg');
  find_in_print('  Wt: 1.0 Kg (est.)', 1);

  # Patient with an age
  set_field('pat', "ibex='$IBEX'", {'age' => 10, 'ageunits' => 'Y'});
  my $med = IBEX::Patient::Meds::MedSvc->new($db, $IBEX, $SITE, $USER);
  $med->print_med({'copies' => 1, 'meds' => \@orders});
  find_in_print('Age: 10  Gender: M');

  # Patient without a medrec
  set_field('pat', "ibex='$IBEX'", 'medrec', '');
  my $med = IBEX::Patient::Meds::MedSvc->new($db, $IBEX, $SITE, $USER);
  $med->print_med({'copies' => 1, 'meds' => \@orders});
  find_in_print(' MR: ', 1);

  # Patient with a medrec
  my $medrec = '8i9asdk7a';
  set_field('pat', "ibex='$IBEX'", 'medrec', $medrec);
  my $med = IBEX::Patient::Meds::MedSvc->new($db, $IBEX, $SITE, $USER);
  $med->print_med({'copies' => 1, 'meds' => \@orders});
  find_in_print(' MR: ' . IBEX::Print::mask_medrec($medrec));

  # Patient without a DOB
  set_field('pat', "ibex='$IBEX'", 'dob', '');
  my $med = IBEX::Patient::Meds::MedSvc->new($db, $IBEX, $SITE, $USER);
  $med->print_med({'copies' => 1, 'meds' => \@orders});
  find_in_print('   DOB: ', 1);

  # Patient with a DOB
  my $dob = '19820301';
  set_field('pat', "ibex='$IBEX'", 'dob', $dob);
  my $med = IBEX::Patient::Meds::MedSvc->new($db, $IBEX, $SITE, $USER);
  $med->print_med({'copies' => 1, 'meds' => \@orders});
  find_in_print(' DOB: ' . IBEX::Time::date2str($dob, 1));

  # Patient without a complaint
  set_field('pat', "ibex='$IBEX'", 'complaint', '');
  my $med = IBEX::Patient::Meds::MedSvc->new($db, $IBEX, $SITE, $USER);
  $med->print_med({'copies' => 1, 'meds' => \@orders});
  find_in_print(' Complaint: ', 1);

  # Patient with a complaint
  my $complaint = 'Headache. Hurts real bad!';
  set_field('pat', "ibex='$IBEX'", 'complaint', $complaint);
  my $med = IBEX::Patient::Meds::MedSvc->new($db, $IBEX, $SITE, $USER);
  $med->print_med({'copies' => 1, 'meds' => \@orders});
  find_in_print(' Complaint: ' . $complaint);

  # Patient without a diagnosis
  set_field('pat', "ibex='$IBEX'", 'diagnosis', '');
  my $med = IBEX::Patient::Meds::MedSvc->new($db, $IBEX, $SITE, $USER);
  $med->print_med({'copies' => 1, 'meds' => \@orders});
  find_in_print(' Diagnosis: ', 1);

  # Patient with a diagnosis
  my $diagnosis = 'Impending death. Super sad.';
  set_field('pat', "ibex='$IBEX'", 'diagnosis', $diagnosis);
  my $med = IBEX::Patient::Meds::MedSvc->new($db, $IBEX, $SITE, $USER);
  $med->print_med({'copies' => 1, 'meds' => \@orders});
  find_in_print(' Diagnosis: ' . $diagnosis);

  # Patient without an account number
  set_field('pat', "ibex='$IBEX'", 'acctnum', '');
  my $med = IBEX::Patient::Meds::MedSvc->new($db, $IBEX, $SITE, $USER);
  $med->print_med({'copies' => 1, 'meds' => \@orders});
  find_in_print('   Acct Num: ', 1);

  # Patient with an account number
  my $acctnum = '84js78ds';
  set_field('pat', "ibex='$IBEX'", 'acctnum', $acctnum);
  my $med = IBEX::Patient::Meds::MedSvc->new($db, $IBEX, $SITE, $USER);
  $med->print_med({'copies' => 1, 'meds' => \@orders});
  find_in_print('   Acct Num: ' . $acctnum);

  # No DOB and no age. Also, no printer provided and no medprn set. Make sure
  # drs.prn is used and drs.medprn is set to drs.prn
  set_field('drs', "num=$USER", {'medprn' => 0, 'prn' => 1});
  set_field('pat', "ibex='$IBEX'", {'dob' => '', 'age' => 0, 'ageunits' => 0});
  my $med = IBEX::Patient::Meds::MedSvc->new($db, $IBEX, $SITE, $USER);
  $med->print_med({'copies' => 1, 'meds' => \@orders});
  find_in_print(' DOB: ', 1);
  find_in_print('  Age:  Gender: ');
  is($last_printer, 1, 'drs.prn used when printer not provided and drs.medprn not set');
  my $prn = $db->select_row('SELECT medprn FROM drs WHERE num=?', $USER)->{'medprn'};
  is($prn, 1, 'drs.medprn set correctly');

  # Set drs.medprn to something else and test
  set_field('drs', "num=$USER", 'medprn', 2);
  my $med = IBEX::Patient::Meds::MedSvc->new($db, $IBEX, $SITE, $USER);
  $med->print_med({'copies' => 1, 'meds' => \@orders});
  is($last_printer, 2, 'drs.medprn used when printer not provided and drs.medprn set');

  # Finally, just provide a printer and make sure it is used and sets drs.medprn.
  my $med = IBEX::Patient::Meds::MedSvc->new($db, $IBEX, $SITE, $USER);
  $med->print_med({'copies' => 1, 'meds' => \@orders, 'printer' => 3});
  is($last_printer, 3, 'provided printer used');
  my $prn = $db->select_row('SELECT medprn FROM drs WHERE num=?', $USER)->{'medprn'};
  is($prn, 3, 'drs.medprn set correctly');

  # Try it with no printers provided at all
  set_field('drs', "num=$USER", {'medprn' => 0, 'prn' => 0});
  my $med = IBEX::Patient::Meds::MedSvc->new($db, $IBEX, $SITE, $USER);
  $med->print_med({'copies' => 1, 'meds' => \@orders});
  ok(!$last_printer, 'No printer set');
  ok(print_is_pcl(), 'Printed content looks like PCL');

  # Give it a P-type printer and check to make sure we get PS-ish output.
  set_field('dvc', "num=$prn_num", 'ptype', 'P');
  set_field('drs', "num=$USER", {'medprn' => $prn_num, 'prn' => $prn_num});
  my $med = IBEX::Patient::Meds::MedSvc->new($db, $IBEX, $SITE, $USER);
  $med->print_med({'copies' => 1, 'meds' => \@orders});
  ok(print_is_pdf(), 'Printed content looks like PDF');

  # Now do med-specific testing, flipping back to PCL output.
  # First make sure we do not find an inactive med in the printout.
  set_field('dvc', "num=$prn_num", 'ptype', 'C');
  set_field('med', "losecs='$losecs[0]' AND ibex='$IBEX' AND site=$SITE", 'status', 'I');
  my @orders = $med->get_orders();
  my $med = IBEX::Patient::Meds::MedSvc->new($db, $IBEX, $SITE, $USER);
  $med->print_med({'copies' => 1, 'meds' => \@orders});
  find_in_print($orders[0]->get_printed_name(), 1);
  find_in_print($orders[1]->get_printed_name());
  find_in_print(' ** ' . $orders[1]->get_printed_name(), 1);

# TODO: Removed this test because it appears that when lib16 requires in
# IBEX::WS::DDS, test coverage for that module is lost.
#  # Add in drc results for an order, make sure they appear.
#  my $drc = {
#    'ibex'                 => $IBEX,
#    'site'                 => $SITE,
#    'num'                  => $losecs[1],
#    'type'                 => 'M',
#    'usr'                  => 843,
#    'status'               => 'failed',
#    'message'              => 'Single Dose Exceeded',
#    'percent_over'         => 100,
#    'override_description' => 'Whatever! I do what I want!',
#    'sysdate'              => IBEX::Time::timestamp(),
#  };
#  push(@{$inserts{'drc_results'}}, $drc);
#  table_insert('drc_results', $drc);
#  my $med = IBEX::Patient::Meds::MedSvc->new($db, $IBEX, $SITE, $USER);
#  $med->print_med({'copies' => 1, 'meds' => \@orders});
#  my $match = $drc->{'message'} . ' - ' . $drc->{'override_description'};
#  find_in_print($match);

  # Add another component to one of the orders and make sure the components now appear
  # as part of a combo (leading ' ** ')
  my $new_ndc = get_test_drug()->{'ndc'};
  my $add_comp = IBEX::Medication::Component->new_from_packaging_id($db,undef,$new_ndc,$SITE);
  $orders[1]->add_component($add_comp);
  my $med = IBEX::Patient::Meds::MedSvc->new($db, $IBEX, $SITE, $USER);
  $med->print_med({'copies' => 1, 'meds' => \@orders});
  foreach($orders[1]->get_components()) {
    find_in_print(' ** ' . $_->get_printed_name());
  }

  # Make the med not yet given and won't repeat. Make sure "Given:..." and
  # "Repeat:..." do not appear.
  $orders[1]->{'give_date'} = '';
  $orders[1]->{'med_repeat'} = '';
  $med->print_med({'copies' => 1, 'meds' => \@orders});
  find_in_print('Given: ', 1);
  find_in_print('Repeat: ', 1);

  # Now it's been given and repeats.
  $orders[1]->{'give_date'} = IBEX::Time::timestamp();
  $orders[1]->{'med_repeat'} = 'Twice';
  $med->print_med({'copies' => 1, 'meds' => \@orders});
  find_in_print('Given: ' . IBEX::Time::date2str($orders[1]->{'give_date'}));
  find_in_print('Repeat: ' . $orders[1]->{'med_repeat'});

  # Schedule testing. First no schedule...
  $orders[1]->{'med_time'} = '';
  $med->print_med({'copies' => 1, 'meds' => \@orders});
  find_in_print('Schedule: ', 1);

  # Now a schedule. First not coded...
  $orders[1]->{'med_time'} = 'Every single day, every other hour.';
  $med->print_med({'copies' => 1, 'meds' => \@orders});
  find_in_print('Schedule: ' . $orders[1]->{'med_time'});

  # And now it's coded.
  my ($sched) = (grep { $_->{'type'} eq 'BS' } @{$inserts{'idx'}});
  $orders[1]->{'med_time'} = $sched->{'id'};
  $med->print_med({'copies' => 1, 'meds' => \@orders});
  find_in_print('Schedule: ' . $sched->{'name'});
}

sub component_init {
  undef $med;
  undef $mc;
  @comp = ();
  $med = IBEX::Medication->new($db,0,$SITE);
  $med->{'ibex'} = $IBEX;
  $med->set_name('name is set')->set_route('route')->set_unit('unit')->set_schedule('sched')->set_dose('dose')->set_med_time('medtime')->set_med_repeat('medrepeat')->set_med_notes('mednotes')->set_med_barcode('medbarcode');
  $mc = IBEX::Medication::Component->new_from_packaging_id($db,undef,$STRONG_NDC,$SITE);
  $mc->set_entered_dose('ydose')->set_entered_unit('yunit');
  $med->add_component($mc);
  my @comp = $med->get_components();
  $comp[0]->{'brand_name'} = 'brand_name';
}

sub find_in_print {
  my ($match, $negate) = @_;

  my $start_bold = chr(27) . '(s1B';
  my $end_bold   = chr(27) . '(s0B';

  $match =~ s/<B>/$start_bold/gi;
  $match =~ s/<\/B>/$end_bold/gi;
  my $l = (caller())[2];

  my $printout = join(' ', @print_output);
  if ($negate) {
    unlike($printout, qr/\Q$match\E/, "$l: Did not find '$match' in printout");
  } else {
    like($printout, qr/\Q$match\E/, "$l: Found '$match' in printout");
  }

  return;
}

sub get_test_drug {
  my $sql = 'SELECT TOP 1 * FROM multum..multum_denorm WHERE ndc>? AND strength LIKE ? AND strength NOT LIKE ? AND LEN(strength)>1 AND multum>? ORDER BY NEWID()';
  my @params = ('', '%[0-9]%', '% : %', 0);

  return $db->select_row($sql, @params);
}

sub print_is_pcl {
  my ($found_start, $found_end);
  foreach(@print_output) {
    $found_start = 1 if /\(s0B/;
    $found_end   = 1 if /\(s1B/;
    last if ($found_start && $found_end);
  }

  return ($found_start && $found_end);
}

sub print_is_pdf {
  return grep { /\QPS-Adobe-3.0/ } @print_output;
}

sub set_matches {
  my $data = shift;

  set_field('org', "site=$SITE", $data);
}

sub show_form_strength {
  my $form_strength = shift;

  set_field('org', "site=$SITE", 'opts', $form_strength, 0);
}

sub _cleanup {
  foreach my $tbl ('med', 'med_details', 'rxl', 'idx', 'frm', 'formulary_match') {
    ok($db->execute("DELETE FROM $tbl WHERE site=?", $SITE), "cleanup $tbl table");
  }
  ok($db->execute('DELETE FROM idx WHERE site=?', $CS_SITE), "cleanup idx code share table");
  foreach my $tbl (keys %inserts) {
    foreach my $entry (@{$inserts{$tbl}}) {
      if ($tbl eq 'idx') {
        $db->execute("DELETE FROM $tbl WHERE site=? AND type=? AND id=?", @{$entry}{'site','type','id'});
      } elsif ($tbl eq 'dvc') {
        $db->execute("DELETE FROM $tbl WHERE site=? AND descrip=?", @{$entry}{'site','descrip'});
      } elsif ($tbl eq 'rxl') {
        $db->execute("DELETE FROM $tbl WHERE site=? AND type=? AND brand=?", @{$entry}{'site','type','brand'});
      } elsif ($tbl eq 'grp') {
        $db->execute("DELETE FROM $tbl WHERE site=? AND num=? AND name=?", @{$entry}{'site','num','name'});
      } else {
        $db->execute("DELETE FROM $tbl WHERE site=? AND ibex=?", @{$entry}{'site','ibex'});
      }
    }
  }
  unlink ($dtfl) if (-e $dtfl);
}
