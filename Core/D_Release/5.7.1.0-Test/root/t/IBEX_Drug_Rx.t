#===============================================================================
#
#         FILE:  IBEX_Drug_Rx.t
#
#  DESCRIPTION:  This code tests the IBEX::Drug::Rx.pm module.
#
#       AUTHOR:  Jim Hoos (JH), <jim_hoos@picis.com>
#      COMPANY:  PICIS, Inc.
#      VERSION:  1.0
#      CREATED:  05/05/2009 01:55:59 PM Central Daylight Time
#===============================================================================
use strict;

use Test::More qw/no_plan/;

use_ok('IBEX::DB');
use_ok('TestMethods');
use_ok('IBEX::Drug::Rx');

my $SITE  = 255;
my $IDB = IBEX::DB->create();

my @patients;
my $sql = "SELECT DISTINCT TOP 5 ibex FROM trx WHERE site = ? AND type = 'P' AND status <> 'I'";
while(my $res = $IDB->select_rows($sql, $SITE)) {
  push(@patients, $res->{'ibex'});
}

set_field('org', "site=$SITE", 'tidcs', $SITE);
set_field('org', "site=$SITE", 'medunitcs', $SITE);


my ($obj, $rxlist, $orgval, $unit, $sched);
# repeat the basic tests for each ibex in the array
foreach my $IBEX (@patients) {
  ok( $obj = IBEX::Drug::Rx->new({'db' => $IDB, 'site' => $SITE, 'ibex' => $IBEX}), 'can create object IBEX::Drug::Rx' );
  isa_ok( $obj, 'IBEX::Drug::Rx', 'object $obj' );
  can_ok( $obj, '_get_org_value', '_get_rx', '_get_schedule', '_get_unit',
      'get_rx_print_out', 'get_schedule_from_ids' );
  ok( $rxlist = $obj->get_rx_print_out(),
      'can call $obj->get_rx_print_out() without params' );
}

# Test constructor failures
my $IBEX = $patients[0];
ok(!IBEX::Drug::Rx->new({'db' => $IDB, 'site' =>'A', 'ibex' => $IBEX}), 'cannot create object without valid site');
ok(!IBEX::Drug::Rx->new({'db' => $IDB, 'site' => $SITE, 'ibex' => 'A'}), 'cannot create object without valid ibex');
ok(!IBEX::Drug::Rx->new({'site' =>$SITE, 'ibex' => $IBEX}), 'cannot create object without db handle');

# Create some variables with which to test the IBEX::Drug::Rx objects' methods
# Note: give these some reasonable values.  Then try unreasonable values :)
my $value_to_get = 'site';
my $unit_id      = 'EA';
my $tidcs_site   = $SITE;
my $id           = 'QY';
my $sched_name   = 'IDR_Test';

my $sql = 'SELECT * FROM idx WHERE type=? AND site=? AND id=?';

my $res = $IDB->select_row($sql, 'S', $tidcs_site, $id);
unless($res->{'id'}) {
  my $idx = {
    'type' => 'S', 'site' => $tidcs_site, 'id' => $id, 'status' => 'A', 'name' => $sched_name,
    'misc' => '',  'misc2' => '', 'misc3' => '', 'misc4' => '',
  };
  table_insert('idx', $idx);
} 

my $res = $IDB->select_row($sql, 'BE', $tidcs_site, $id);
if ($res->{'id'}) {
$IDB->execute("UPDATE idx SET misc='peach', name='ea.' WHERE type=? AND site=? AND id=?", 'BE', $tidcs_site, $unit_id);
}
else {
  my $idx = {
    'type' => 'BE', 'site' => $tidcs_site, 'id' => $unit_id, 'status' => 'A', 'name' => 'ea.',
    'misc' => 'each',  'misc2' => '', 'misc3' => '', 'misc4' => '',
  };
  table_insert('idx', $idx);
}

# And now to test the methods/subroutines.
ok( ( $orgval = $obj->_get_org_value($value_to_get) ) == $SITE, 'can call $obj->_get_org_value()' );

ok( !$obj->_get_org_value(), 'can call $obj->_get_org_value() without params' );

ok( !defined($obj->_get_org_value( 'pizza' ) ), 'call to $obj->_get_org_value with invalid value returns undef' );

ok( $obj->_get_rx(), 'can call $obj->_get_rx() without params' );

ok( $obj->_get_schedule(), 'can call $obj->_get_schedule() without params' );

ok( $unit = $obj->_get_unit($unit_id), 'can call $obj->_get_unit() with misc, name and ID having values' );
is($unit, 'each', 'successful return value from _get_unit' );

$IDB->execute("UPDATE idx SET misc='' WHERE type=? AND site=? AND id=?", 'BE', $tidcs_site, $unit_id);
ok( $unit = $obj->_get_unit($unit_id), 'can call $obj->_get_unit() after clear of misc' );
is($unit, 'ea.', 'successful return value from _get_unit' );

$IDB->execute("UPDATE idx SET name='' WHERE type=? AND site=? AND id=?", 'BE', $tidcs_site, $unit_id);
ok( $unit = $obj->_get_unit($unit_id), 'can call $obj->_get_unit() with clear of name' );
is($unit, 'EA', 'successful return value from _get_unit' );

ok( !$obj->_get_unit(), 'can call $obj->_get_unit() without params' );

ok( $sched = IBEX::Drug::Rx::get_schedule_from_ids( $IDB, $tidcs_site, [$id] ), 'can call get_schedule_from_ids()' );
is($sched->{$id}, $sched_name, 'successful return value from get_schedule_from_ids' );

ok($sched = IBEX::Drug::Rx::get_schedule_from_ids($IDB, $tidcs_site, {$id => 1}), 'can call get_schedule_from_ids() with invalid id list');
is($sched->{$id}, $sched_name, 'successful return value from get_schedule_from_ids' );

ok($sched = IBEX::Drug::Rx::get_schedule_from_ids($IDB, $tidcs_site, []), 'can call get_schedule_from ids() with empty id list');
is($sched->{$id}, $sched_name, 'successful return value from get_schedule_from_ids' );

ok(!IBEX::Drug::Rx::get_schedule_from_ids(), 'can call get_schedule_from_ids() without params');

ok(!IBEX::Drug::Rx::get_schedule_from_ids($IDB, 'A'), 'can call get_schedule_from_ids() with bad tidcs site');

$IDB->execute('DELETE FROM idx WHERE site=?', $tidcs_site);