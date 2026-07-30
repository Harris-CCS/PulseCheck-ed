use strict;

use Test::More qw/no_plan/;
use Test::Exception;
use TestMethods;
use IBEX::DB;

use constant CODE_SYSTEMS => (
  { 'name' => 'RxNorm', 'oid' => '2.16.840.1.113883.6.88', 'display' => 'rxNorm', 'drug_code_system_id' => '12', 'drug_column' => 'rxcui', 'format' => undef, 'drug_column' => 'rxcui', 	'interface_tag' => 'rxnorm', 'vendor' => 'RXNORM' },
  { 'name' => 'Multum Main Drug Code - multum code', 'oid' => '2.16.840.1.113883.6.311', 'display' => 'multum-main-drug-code', 'format' => undef, 'drug_column' => 'form_id', 'interface_tag' => 'multummaindrugcode', 'vendor' => 'MULTUM' },
  { 'name' => 'fdb Medication Name ID', 'oid' => '2.16.840.1.113883.3.567.12.2', 'display' => 'fdbMedNameID', 'drug_column' => 'alg_drug_id','format' =>'G%08d','interface_tag' => 'fdbDNID', 'vendor' => 'FDB' },
  { 'name' => 'National Drug Codes System', 'oid' => '2.16.840.1.113883.6.69', 'display' => 'ndc', 'drug_column' => 'ndc','format' => undef, 'interface_tag' => 'ndc', 'vendor' => 'NDC' },
  { 'name' => 'PulseCheck Mnemonic', 'oid' => '1.3.6.1.4.1.23279.1.9999', 'display' => 'PulseCheck Mnemonic', 'drug_column' => 'mnemonic','format' => undef, 'interface_tag' => 'mnemonic', 'vendor' => 'MNEMONIC' },
);

use constant VENDORS => [qw(RXNORM MULTUM FDB NDC)];

use_ok('IBEX::CodeSystem::Drug');
use_ok('IBEX::CodeSystem::Searcher');

my $code_system = test_object('IBEX::CodeSystem::Drug');
ok(!$code_system->get_interface_tag(), 'interface_tag does not return on an empty object');
ok(!$code_system->get_vendor(), 'vendor does not return on an empty object');
ok(!$code_system->get_format(), 'format does not return on an empty object');
foreach my $vendor (@{VENDORS()}) {
  my $is_check = 'is_' . lc($vendor);
  ok(!$code_system->$is_check(), "emtpy object does not think it is $vendor")
}

my $oid = '2.16.840.1.113883.4.296';
my $data = get_data('2.16.840.1.113883.4.296');
lives_ok { $code_system->load($data) } "Loading date for $oid ...";
is($code_system->get_oid(), $oid, 'Data was loaded properly');

foreach my $test ( CODE_SYSTEMS ) {
  my $data = get_data($test->{oid});
  my $id = $data->{id};
  my $code_system;
  lives_ok { $code_system = IBEX::CodeSystem::Searcher::find_by_drug_oid($data->{oid}) } "Getting IBEX::CodeSystem::Searcher::find_by_drug_oid($data->{oid})";
  is($code_system->get_display(), $test->{'display'}, "Getting the display returns the correct value for id $id");
  is($code_system->get_id(), $id, "Getting the id returns the correct value for id $id");
  is($code_system->get_name(), $test->{'name'}, "Getting the name returns the correct value for id $id");
  is($code_system->get_oid(), $test->{'oid'}, "Getting the oid returns the correct value for id $id");
  
  is($code_system->get_drug_code_system_id(), $data->{'drug_code_system_id'}, "Getting the drug_code_system_id returns the correct value for id $id");
  is($code_system->get_drug_column(), $test->{'drug_column'}, "Getting the drug_column returns the correct value for id $id");
  is($code_system->get_format(), $test->{'format'}, "Getting the format returns the correct value for id $id");
  is($code_system->get_interface_tag(), $test->{'interface_tag'}, "Getting the oid returns the correct value for id $id");
  
  my $vendor = $code_system->get_vendor();
  is($vendor, $test->{'vendor'}, "Getting the vendor returns the correct value for id $id");
  my $is_vendor = 'is_' . lc($vendor);
  ok($code_system->$is_vendor(), "code_system is $vendor");
  foreach my $vendor_system (@{VENDORS()}) {
    if ($vendor ne $vendor_system) {
      my $wrong_vendor = 'is_' . lc($vendor_system);
      ok(!$code_system->$wrong_vendor(), "code_system is not $vendor_system");
    }
  }
}

sub get_data {
  my $oid = shift;
  my $db = IBEX::DB->create();
  my $query = <<QUERY;
SELECT cs.*, dcs.id as drug_code_system_id, dcs.drug_column, dcs.format, dcs.interface_tag 
FROM code_systems cs, drug_code_systems dcs 
WHERE cs.oid = ? and cs.id = dcs.code_system_id;
QUERY

  my $data = $db->select_row($query, $oid);
  
  return $data;
}


