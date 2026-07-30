use strict;

use Test::More qw/no_plan/;
use TestMethods;

my $test_site = 255;

use_ok('IBEX::DB');

my $db = IBEX::DB->create();
my $ccd_mapping_obj = test_object('IBEX::Problem::Episode::Interface::CCDMapping', $db, $test_site);

set_field('org', "site = $test_site", 'problemlistcs', $test_site);

my $map_code = 'CCD_map_test_code';
my $map_name = 'Test status';
my $map_system_oid = '1.2.3.4.5.6.7.8';
my $map_system_name = 'Fake System';
unless (ok($db->execute('insert into idx(type, site, id, status, name, misc, misc2) Values(?, ?, ?, ?, ?, ?, ?)',
                        'CS', $test_site, $map_code, 'A', $map_name, $map_system_oid, $map_system_name),
           'Inserted test map data into idx')
) {
  diag($db->error->text); 
}

my $orig_status = 'orig_status_id';
my $orig_name = 'CCD PL test name';
unless (ok($db->execute('insert into idx(type, site, id, status, name, misc) Values(?, ?, ?, ?, ?, ?)',
                        'PL', $test_site, $orig_status, 'A', $orig_name, $map_code),
           'Inserted test original status data into idx')
) {
  diag($db->error->text); 
}

is($ccd_mapping_obj->get_ccd_status_code($orig_status), $map_code, 'get_ccd_status_code() returns the proper mapped status code');
is($ccd_mapping_obj->get_ccd_status_code_system($orig_status), $map_system_oid,  'get_ccd_status_code_system() returns the proper mapped status code system');
is($ccd_mapping_obj->get_ccd_status_code_system_name($orig_status), $map_system_name, 'get_ccd_status_code_system_name() returns the proper mapped status code system name');
is($ccd_mapping_obj->get_ccd_status_name($orig_status), $map_name, 'get_ccd_status_name() returns the proper mapped status name');

ok(!$ccd_mapping_obj->_get_ccd_status_info($orig_status, 'oid'), '_get_ccd_status_info() returns nothing when given an incorect mapping value');

ok($ccd_mapping_obj->check_if_snomed(IBEX::Problem::Episode::Interface::CCDMapping::SNOMED_OID()), 'OO method IDed SNOMED oid');
ok(IBEX::Problem::Episode::Interface::CCDMapping::check_if_snomed(IBEX::Problem::Episode::Interface::CCDMapping::SNOMED_OID()), 'non-OO method IDed SNOMED oid');

ok($ccd_mapping_obj->check_if_snomed('SNOMED'), 'OO method IDed SNOMED name');
ok(IBEX::Problem::Episode::Interface::CCDMapping::check_if_snomed('SNOMED CT'), 'non-OO method IDed SNOMED CT name');

ok($db->execute('delete from idx where type = ? and site = ? and id = ?', 'CS', $test_site, $map_code), 'deleted test mapping data');
ok($db->execute('delete from idx where type = ? and site = ? and id = ?', 'PL', $test_site, $orig_status), 'deleted test original status data');