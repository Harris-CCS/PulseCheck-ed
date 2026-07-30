use strict;

use Test::More qw/no_plan/;
use Test::Exception;
use TestMethods;
use IBEX::DB;

use constant CODE_SYSTEMS => {
  '1' => { 'display' => 'ICD-9', 'oid' => '2.16.840.1.113883.6.103', 'name' => 'ICD-9 (diagnosis codes)' },
  '2' => { 'display' => 'ICD-10', 'oid' => '2.16.840.1.113883.6.3', 'name' => 'ICD-10 (diagnosis codes)' },
  '3' => { 'display' => 'SNOMED', 'oid' => '2.16.840.1.113883.6.96', 'name' => 'SNOMED' },
                             };

use_ok('IBEX::CodeSystem');

foreach my $id ( undef, 1, 2, 3) {
  my $code_system = test_object('IBEX::CodeSystem', $id);
  next if ( $id eq undef );
  is($code_system->get_display(), CODE_SYSTEMS()->{$id}->{'display'}, "Getting the display returns the correct value for id $id");
  is($code_system->get_id(), $id, "Getting the id returns the correct value for id $id");
  is($code_system->get_name(), CODE_SYSTEMS()->{$id}->{'name'}, "Getting the name returns the correct value for id $id");
  is($code_system->get_oid(), CODE_SYSTEMS()->{$id}->{'oid'}, "Getting the oid returns the correct value for id $id");
}

my $id = 4;
my $db = IBEX::DB->create();
my $data = $db->select_row('SELECT * FROM code_systems WHERE id=?', $id);
my $code_system = IBEX::CodeSystem->new();
$code_system->load($data);
is($code_system->get_id(), $id, 'Data was loaded properly');
