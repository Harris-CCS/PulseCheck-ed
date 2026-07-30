use strict;

use Test::More qw/no_plan/;
use Test::Exception;
use TestMethods;
use IBEX::DB;

use constant CODE_SYSTEMS_OIDS => {
  '1' => '2.16.840.1.113883.6.103',
  '2' => '2.16.840.1.113883.6.3',
  '3' => '2.16.840.1.113883.6.96',
  '4' => '2.16.840.1.113883.6.104',
                             };

use constant DRUG_CODE_SYSTEMS_OIDS => {
  '1' => '2.16.840.1.113883.6.88',
  '2' => '2.16.840.1.113883.6.311',
  '3' => '2.16.840.1.113883.3.567.12.2',
                             };

use_ok('IBEX::CodeSystem');
use_ok('IBEX::CodeSystem::Drug');
use_ok('IBEX::CodeSystem::Searcher');

my $db = IBEX::DB->create();
my $searcher = test_object('IBEX::CodeSystem::Searcher');
ok( $searcher->_db(), 'Added a db attribute');
foreach my $id ( 1, 2, 3, 1) {
  my $data = $db->select_row('SELECT * FROM code_systems WHERE id=?', $id);
  my $code_system = IBEX::CodeSystem->new();
  $code_system->load($data);
  is_deeply($searcher->find_by_id($id), $code_system, "Getting the code system"
            . "by id $id returns the correct object");
  is_deeply($searcher->find_by_oid(CODE_SYSTEMS_OIDS()->{$id}), $code_system,
            "Getting the code system by oid " . CODE_SYSTEMS_OIDS()->{$id}
            . " returns the correct object");
}
my $id = 4;
ok($searcher->find_by_oid(CODE_SYSTEMS_OIDS()->{$id}), "Getting the code system"
   . "by oid " . CODE_SYSTEMS_OIDS()->{$id} . " returns the object");
ok($searcher->_db(), 'Retrieved the db attribute');

foreach my $id ( 1, 2, 3) {
    my $query = <<QUERY;
SELECT cs.*, dcs.id as drug_code_system_id, dcs.drug_column, dcs.format, dcs.interface_tag, dcs.vendor
FROM code_systems cs, drug_code_systems dcs 
WHERE cs.oid = ? and cs.id = dcs.code_system_id;
QUERY
  my $data = $db->select_row($query, DRUG_CODE_SYSTEMS_OIDS()->{$id});
  my $code_system = IBEX::CodeSystem::Drug->new();
  $code_system->load($data);
  is_deeply($searcher->find_by_drug_oid(DRUG_CODE_SYSTEMS_OIDS()->{$id}), $code_system,
            "Getting the drug code system by oid " . DRUG_CODE_SYSTEMS_OIDS()->{$id}
            . " returns the correct object");
}

my %existing;
my $query = <<QUERY;
SELECT cs.*, dcs.id as drug_code_system_id, dcs.drug_column, dcs.format, dcs.interface_tag, dcs.vendor 
FROM code_systems cs, drug_code_systems dcs 
WHERE cs.id = dcs.code_system_id;
QUERY
while( defined (my $res = $db->select_rows($query) )) {
  my $code_system = IBEX::CodeSystem::Drug->new();
  $code_system->load($res);
  $existing{ $code_system->get_oid() } = $code_system;
}

my @found;
lives_ok{ @found = $searcher->find_all_drug_oids() } "Calling IBEX::CodeSystem::Searcher::find_all_drug_oids()";
my $result = 1;
foreach my $t (@found) {
  ok( $existing{ $t->get_oid() }, "Comparing results from find_all_drug_oids()" );
  if ( $existing{ $t->get_oid() } ) {
    is_deeply($t, $existing{ $t->get_oid() },
            "Comparing results for oid: ". $t->get_oid());
  } else {
    $result = 0;
  }
}
ok( $result, "find_all_drug_oids() found all matches" );

