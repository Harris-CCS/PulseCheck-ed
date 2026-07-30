#!/usr/bin/perl
use strict;

use Test::More tests => 36;
use Test::Exception;
use File::Temp qw/ tempfile /;

# Add ibex\root to program
use lib '..\..\..\root';
use lib '..\..\..\root\t';

use IBEX::DB;
use IBEX::Patient;

use XML::Simple;
use TestMethods;
use TransferTool::Constants qw(:all);

use constant DEFAULT_ARGUMENTS => {
  alias    => undef,
  instance => undef,
  logger   => undef,
  'type'   => undef,
  'db'     => undef
};

use constant TEST_ARGUMENTS => {
  'type' => 'ALLERGIES_HOME_MEDICATIONS',
  'db'   => undef,
  alias    => 'test',
  instance => 255,
  logger   => undef,
};

use_ok('TransferTool::Trigger::AllergyHomeMedication');
use_ok('TransferTool::Logger');

my $site = get_test_site();

my $allergy_homemedication;
lives_ok {
  $allergy_homemedication =
      TransferTool::Trigger::AllergyHomeMedication->new();
}
'Constructor - No Arguments';
isa_ok( $allergy_homemedication,
  'TransferTool::Trigger::AllergyHomeMedication' );

# --- Verify default arguments are populated
my %defaults = %{ DEFAULT_ARGUMENTS() };
foreach my $key ( keys %defaults ) {
  is(
    $allergy_homemedication->$key(),
    $defaults{ $key },
    "Verifying default value of $key is correct"
  );
}

# --- Verify getters/setters
my %arguments = %{ TEST_ARGUMENTS() };
$arguments{ db } = IBEX::DB->create();
lives_ok {
  $arguments{ logger } =
      TransferTool::Logger->new( 'db', IBEX::DB->create('touchpoint') );
};
foreach my $key ( keys %arguments ) {
  lives_ok { $allergy_homemedication->$key( $arguments{ $key } ) }
  "Verifying AllergyHomeMedication::$key setter";
  is(
    $allergy_homemedication->$key(),
    $arguments{ $key },
    "Verifying AllergyHomeMedication::$key getter"
  );
}

# --- Verify fails when trigger does not contain any valid entries
my $patient = get_test_patient( site => $site );
my $hashref = {
  patient    => $patient,
  message_id => 9999,
  pulsecheck_trigger    => bad_trigger_file(),
};
my $xml = '<root></root>';
lives_ok { $xml = $allergy_homemedication->convert($hashref) }
'Calling Generic::convert with valid arguments (hashref)';
is( $xml, undef, "covert returned undef because of errors");
is_deeply( [ TransferTool::Trigger::AllergyHomeMedication::ERROR_TRIGGER_NO_VALID_ENTRIES() ], $allergy_homemedication->errors(), 'Checking error returned.' );
is_deeply( [ sprintf ( TransferTool::Trigger::AllergyHomeMedication::ERROR_INVALID_XML_SEGEMENT(), 1 ),
sprintf ( TransferTool::Trigger::AllergyHomeMedication::ERROR_INVALID_XML_SEGEMENT(), 2 ),
sprintf ( TransferTool::Trigger::AllergyHomeMedication::ERROR_INVALID_XML_SEGEMENT(), 3 ),
sprintf ( TransferTool::Trigger::AllergyHomeMedication::ERROR_INVALID_XML_ELEMENT(), 4 ), ], $allergy_homemedication->warnings(), 'Checking warnings returned.' );

# --- Verify convert is successful when valid arguments are passed
$patient = get_test_patient( site => $site );
$hashref = {
  patient    => $patient,
  message_id => 9999,
  pulsecheck_trigger     => trigger_file(),
};
$xml = '<root></root>';
lives_ok { $xml = $allergy_homemedication->convert($hashref) }
'Calling Generic::convert with valid arguments (hashref)';
is_deeply( [], $allergy_homemedication->errors(), 'Checking no error returned.' );
is( ref($xml), 'HASH', "AllergyHomeMedication::convert returned hashref" );
is( keys %{ $xml },
  1, "AllergyHomeMedication::convert returned a hashref contain 1 key" );

# --- Verify convert fails when valid arguments are passed
my $xml_simple;
lives_ok { $xml_simple = XMLin( $xml->{ 9999 }, ForceArray => 1 ) } 'Verify results are valid XML';
is( $xml_simple->{ ID }, 9999, 'Checking ID');
is( $xml_simple->{ Type }, TEST_ARGUMENTS()->{ type }, 'Checking Type');
is( $xml_simple->{ Site }, $patient->get_field('site'), 'Checking Site');
is( $xml_simple->{ Patient }->[0]->{IBEX}->[0], $patient->ibex(), 'Checking Patient IBEX');
is( scalar( @{ $xml_simple->{ Data }->[0]->{Allergies}->[ 0 ]->{allergy} }), 9, 'Checking allergy count');
is( scalar( @{ $xml_simple->{ Data }->[0]->{HomeMedications}->[ 0 ]->{medication} }), 4, 'Checking medication count');
#use Data::Dumper;
#print STDERR Dumper $xml;

sub trigger_file {
  my ( $filehandler, $trigger_filename ) = tempfile();

  print $filehandler valid_entries();
  close($filehandler);

  return $trigger_filename;
}

sub bad_trigger_file {
  my ( $filehandler, $trigger_filename ) = tempfile();

  print $filehandler invalid_entries();
  close($filehandler);

  return $trigger_filename;
}

sub invalid_entries {
  return <<VALID;
23957|A|C|3610|20130502222118|
23956|A|R|3610|20130502222118|<allergy multum_class_id="0" action="REJECTED" multum_drug_id="" id="23956" is_inactive="" multum_category_id="0"><name>Phenylhistine DH</name><entry_timestamp>201305022217</entry_timestamp><entry_user medical_license="" npi="" first="" hospid="" num="0" last="" init="">, </entry_user><comment></comment><reaction code="HIVE">HIVE</reaction><severity code=""></severity><source code=""></source><previous_visit_number></previous_visit_number><rxcui>466568</rxcui><rxcui_description>Chlorpheniramine / Codeine / Pseudoephedrine</rxcui_description><ndc></ndc><alg_drug_id>L000484</alg_drug_id><entered_name>Phenylhistine DH</entered_name><entered_drug_id>4</entered_drug_id><vendor>99DNID</vendor><vendor_oid>2.16.840.1.113883.3.567.12.2</vendor_oid><actionstatus>R</actionstatus><actionstatus_description>Rejected</actionstatus_description><alt_name></alt_name><med_name>Phenylhistine DH</med_name><med_drug_id>G00000004</med_drug_id><provider>ADT</provider><parent_name></parent_name><parent_id></parent_id><parent_vendor></parent_vendor><parent_rxcui>0</parent_rxcui><entered_parent_name></entered_parent_name><entered_parent_id></entered_parent_id>

3969|M|C|3610|20130502225409|<unknown action="CONFIRMED" multum_drug_id="R01050442" id="23969" is_inactive=""><name>Tylenol</name><entry_timestamp>201305022254</entry_timestamp><entry_user medical_license="" npi="" first="Sean" hospid="dsmith" num="3610" last="Phelan" init="SRP">Phelan, Sean</entry_user><is_multidrug_component></is_multidrug_component><comment>this is a commen &lt;br&gt; hey now</comment><dose>100</dose><unit>CDU</unit><route>CDR</route><schedule>Q6HR</schedule><last_taken>yesterday</last_taken><reconciliation_status></reconciliation_status><reconciliation_note></reconciliation_note><rxcui>313782</rxcui><rxcui_description></rxcui_description><ndc>00045049659</ndc><entered_name></entered_name><entered_drug_id></entered_drug_id><vendor></vendor><vendor_oid></vendor_oid><doseform> : TABLET : 325 mg : ORAL</doseform><actionstatus>C</actionstatus><actionstatus_description>Confirmed</actionstatus_description><alt_name></alt_name><med_name>Tylenol</med_name><med_drug_id>G00006808</med_drug_id><provider>PC</provider><unit_description>Code Sharing Unit</unit_description><route_description>Code Sharing Route</route_description><schedule_description>Every 6 hours</schedule_description></unknown>
VALID

}

sub valid_entries {
  return <<VALID;
23957|A|C|3610|20130502222118|<allergy multum_class_id="0" action="CONFIRMED" multum_drug_id="" id="23957" is_inactive="" multum_category_id="0"><name>Ibuprofen</name><entry_timestamp>201305022221</entry_timestamp><entry_user medical_license="" npi="" first="Sean" hospid="dsmith" num="3610" last="Phelan" init="SRP">Phelan, Sean</entry_user><comment></comment><reaction code="ED">ED</reaction><severity code=""></severity><source code=""></source><previous_visit_number></previous_visit_number><rxcui>5640</rxcui><rxcui_description>Ibuprofen</rxcui_description><ndc></ndc><alg_drug_id>002377</alg_drug_id><entered_name>Ibuprofen</entered_name><entered_drug_id>2377</entered_drug_id><vendor>99HIC</vendor><vendor_oid>2.16.840.1.113883.4.65</vendor_oid><actionstatus>C</actionstatus><actionstatus_description>Confirmed</actionstatus_description><alt_name></alt_name><med_name></med_name><med_drug_id></med_drug_id><provider>ADT</provider><parent_name></parent_name><parent_id></parent_id><parent_vendor></parent_vendor><parent_rxcui>0</parent_rxcui><entered_parent_name></entered_parent_name><entered_parent_id></entered_parent_id></allergy>
23956|A|R|3610|20130502222118|<allergy multum_class_id="0" action="REJECTED" multum_drug_id="" id="23956" is_inactive="" multum_category_id="0"><name>Phenylhistine DH</name><entry_timestamp>201305022217</entry_timestamp><entry_user medical_license="" npi="" first="" hospid="" num="0" last="" init="">, </entry_user><comment></comment><reaction code="HIVE">HIVE</reaction><severity code=""></severity><source code=""></source><previous_visit_number></previous_visit_number><rxcui>466568</rxcui><rxcui_description>Chlorpheniramine / Codeine / Pseudoephedrine</rxcui_description><ndc></ndc><alg_drug_id>L000484</alg_drug_id><entered_name>Phenylhistine DH</entered_name><entered_drug_id>4</entered_drug_id><vendor>99DNID</vendor><vendor_oid>2.16.840.1.113883.3.567.12.2</vendor_oid><actionstatus>R</actionstatus><actionstatus_description>Rejected</actionstatus_description><alt_name></alt_name><med_name>Phenylhistine DH</med_name><med_drug_id>G00000004</med_drug_id><provider>ADT</provider><parent_name></parent_name><parent_id></parent_id><parent_vendor></parent_vendor><parent_rxcui>0</parent_rxcui><entered_parent_name></entered_parent_name><entered_parent_id></entered_parent_id></allergy>
23960|A|C|3610|20130502222327|<allergy multum_class_id="0" action="CONFIRMED" multum_drug_id="" id="23960" is_inactive="" multum_category_id="0"><name>pyrimethamine</name><entry_timestamp>201305022223</entry_timestamp><entry_user medical_license="" npi="" first="Sean" hospid="dsmith" num="3610" last="Phelan" init="SRP">Phelan, Sean</entry_user><comment>this is a comment</comment><reaction code="ANA">Anaphylaxis</reaction><severity code="MI">Mild</severity><source code="FA">Father</source><previous_visit_number></previous_visit_number><rxcui>9010</rxcui><rxcui_description>Pyrimethamine</rxcui_description><ndc></ndc><alg_drug_id>002948</alg_drug_id><entered_name></entered_name><entered_drug_id></entered_drug_id><vendor></vendor><vendor_oid></vendor_oid><actionstatus>C</actionstatus><actionstatus_description>Confirmed</actionstatus_description><alt_name></alt_name><med_name></med_name><med_drug_id></med_drug_id><provider>PC</provider><parent_name>Fansidar</parent_name><parent_id>L004149</parent_id><parent_vendor></parent_vendor><parent_rxcui></parent_rxcui><entered_parent_name></entered_parent_name><entered_parent_id></entered_parent_id></allergy>
23961|A|C|3610|20130502222327|<allergy multum_class_id="0" action="CONFIRMED" multum_drug_id="" id="23961" is_inactive="" multum_category_id="0"><name>Sulfadoxine</name><entry_timestamp>201305022223</entry_timestamp><entry_user medical_license="" npi="" first="Sean" hospid="dsmith" num="3610" last="Phelan" init="SRP">Phelan, Sean</entry_user><comment>this is a comment</comment><reaction code="ANA">Anaphylaxis</reaction><severity code="MI">Mild</severity><source code="FA">Father</source><previous_visit_number></previous_visit_number><rxcui>10173</rxcui><rxcui_description>Sulfadoxine</rxcui_description><ndc></ndc><alg_drug_id>002835</alg_drug_id><entered_name></entered_name><entered_drug_id></entered_drug_id><vendor></vendor><vendor_oid></vendor_oid><actionstatus>C</actionstatus><actionstatus_description>Confirmed</actionstatus_description><alt_name></alt_name><med_name></med_name><med_drug_id></med_drug_id><provider>PC</provider><parent_name>Fansidar</parent_name><parent_id>L004149</parent_id><parent_vendor></parent_vendor><parent_rxcui></parent_rxcui><entered_parent_name></entered_parent_name><entered_parent_id></entered_parent_id></allergy>
23957|A|E|3610|20130502222419|<allergy multum_class_id="0" action="EDITED" multum_drug_id="" id="23957" is_inactive="" multum_category_id="0"><name>Ibuprofen</name><entry_timestamp>201305022221</entry_timestamp><entry_user medical_license="" npi="" first="Sean" hospid="dsmith" num="3610" last="Phelan" init="SRP">Phelan, Sean</entry_user><comment></comment><reaction code="ED">ED</reaction><severity code="MI">Mild</severity><source code=""></source><previous_visit_number></previous_visit_number><rxcui>5640</rxcui><rxcui_description>Ibuprofen</rxcui_description><ndc></ndc><alg_drug_id>002377</alg_drug_id><entered_name>Ibuprofen</entered_name><entered_drug_id>2377</entered_drug_id><vendor>99HIC</vendor><vendor_oid>2.16.840.1.113883.4.65</vendor_oid><actionstatus>C</actionstatus><actionstatus_description>Confirmed</actionstatus_description><alt_name></alt_name><med_name></med_name><med_drug_id></med_drug_id><provider>ADT</provider><parent_name></parent_name><parent_id></parent_id><parent_vendor></parent_vendor><parent_rxcui>0</parent_rxcui><entered_parent_name></entered_parent_name><entered_parent_id></entered_parent_id></allergy>
23960|A|I|3610|20130502222610|<allergy multum_class_id="0" action="REMOVE" multum_drug_id="" id="23960" is_inactive="1" multum_category_id="0"><name>pyrimethamine</name><entry_timestamp>201305022223</entry_timestamp><entry_user medical_license="" npi="" first="Sean" hospid="dsmith" num="3610" last="Phelan" init="SRP">Phelan, Sean</entry_user><inactive_timestamp>201305022226</inactive_timestamp><inactive_user medical_license="" npi="" first="Sean" hospid="dsmith" num="3610" last="Phelan" init="SRP">Phelan, Sean</inactive_user><comment>this is a comment</comment><reaction code="ANA">Anaphylaxis</reaction><severity code="MI">Mild</severity><source code="FA">Father</source><inactivation_reason>testing comments</inactivation_reason><previous_visit_number></previous_visit_number><rxcui>9010</rxcui><rxcui_description>Pyrimethamine</rxcui_description><ndc></ndc><alg_drug_id>002948</alg_drug_id><entered_name></entered_name><entered_drug_id></entered_drug_id><vendor></vendor><vendor_oid></vendor_oid><actionstatus>C</actionstatus><actionstatus_description>Confirmed</actionstatus_description><alt_name></alt_name><med_name></med_name><med_drug_id></med_drug_id><provider>PC</provider><parent_name>Fansidar</parent_name><parent_id>L004149</parent_id><parent_vendor></parent_vendor><parent_rxcui></parent_rxcui><entered_parent_name></entered_parent_name><entered_parent_id></entered_parent_id></allergy>
23961|A|I|3610|20130502222610|<allergy multum_class_id="0" action="REMOVE" multum_drug_id="" id="23961" is_inactive="1" multum_category_id="0"><name>Sulfadoxine</name><entry_timestamp>201305022223</entry_timestamp><entry_user medical_license="" npi="" first="Sean" hospid="dsmith" num="3610" last="Phelan" init="SRP">Phelan, Sean</entry_user><inactive_timestamp>201305022226</inactive_timestamp><inactive_user medical_license="" npi="" first="Sean" hospid="dsmith" num="3610" last="Phelan" init="SRP">Phelan, Sean</inactive_user><comment>this is a comment</comment><reaction code="ANA">Anaphylaxis</reaction><severity code="MI">Mild</severity><source code="FA">Father</source><inactivation_reason>testing comments</inactivation_reason><previous_visit_number></previous_visit_number><rxcui>10173</rxcui><rxcui_description>Sulfadoxine</rxcui_description><ndc></ndc><alg_drug_id>002835</alg_drug_id><entered_name></entered_name><entered_drug_id></entered_drug_id><vendor></vendor><vendor_oid></vendor_oid><actionstatus>C</actionstatus><actionstatus_description>Confirmed</actionstatus_description><alt_name></alt_name><med_name></med_name><med_drug_id></med_drug_id><provider>PC</provider><parent_name>Fansidar</parent_name><parent_id>L004149</parent_id><parent_vendor></parent_vendor><parent_rxcui></parent_rxcui><entered_parent_name></entered_parent_name><entered_parent_id></entered_parent_id></allergy>
23960|A|A|3610|20130502232004|<allergy multum_class_id="0" action="ADD" multum_drug_id="" id="23960" is_inactive="" multum_category_id="0"><name>pyrimethamine</name><entry_timestamp>201305022223</entry_timestamp><entry_user medical_license="" npi="" first="Sean" hospid="dsmith" num="3610" last="Phelan" init="SRP">Phelan, Sean</entry_user><comment>this is a comment</comment><reaction code="ANA">Anaphylaxis</reaction><severity code="MI">Mild</severity><source code="FA">Father</source><previous_visit_number></previous_visit_number><rxcui>9010</rxcui><rxcui_description>Pyrimethamine</rxcui_description><ndc></ndc><alg_drug_id>002948</alg_drug_id><entered_name></entered_name><entered_drug_id></entered_drug_id><vendor></vendor><vendor_oid></vendor_oid><actionstatus>C</actionstatus><actionstatus_description>Confirmed</actionstatus_description><alt_name></alt_name><med_name></med_name><med_drug_id></med_drug_id><provider>PC</provider><parent_name>Fansidar</parent_name><parent_id>L004149</parent_id><parent_vendor></parent_vendor><parent_rxcui></parent_rxcui><entered_parent_name></entered_parent_name><entered_parent_id></entered_parent_id></allergy>
23961|A|A|3610|20130502232004|<allergy multum_class_id="0" action="ADD" multum_drug_id="" id="23961" is_inactive="" multum_category_id="0"><name>Sulfadoxine</name><entry_timestamp>201305022223</entry_timestamp><entry_user medical_license="" npi="" first="Sean" hospid="dsmith" num="3610" last="Phelan" init="SRP">Phelan, Sean</entry_user><comment>this is a comment</comment><reaction code="ANA">Anaphylaxis</reaction><severity code="MI">Mild</severity><source code="FA">Father</source><previous_visit_number></previous_visit_number><rxcui>10173</rxcui><rxcui_description>Sulfadoxine</rxcui_description><ndc></ndc><alg_drug_id>002835</alg_drug_id><entered_name></entered_name><entered_drug_id></entered_drug_id><vendor></vendor><vendor_oid></vendor_oid><actionstatus>C</actionstatus><actionstatus_description>Confirmed</actionstatus_description><alt_name></alt_name><med_name></med_name><med_drug_id></med_drug_id><provider>PC</provider><parent_name>Fansidar</parent_name><parent_id>L004149</parent_id><parent_vendor></parent_vendor><parent_rxcui></parent_rxcui><entered_parent_name></entered_parent_name><entered_parent_id></entered_parent_id></allergy>
23965|M|I|3610|20130502225316|<medication action="REMOVE" multum_drug_id="R01055920" id="23965" is_inactive="1"><name>Paxil</name><entry_timestamp>201305022236</entry_timestamp><entry_user medical_license="" npi="" first="" hospid="" num="0" last="" init="">, </entry_user><inactive_timestamp>201305022253</inactive_timestamp><inactive_user medical_license="" npi="" first="Sean" hospid="dsmith" num="3610" last="Phelan" init="SRP">Phelan, Sean</inactive_user><is_multidrug_component></is_multidrug_component><comment>This is a comment created at Sun Sep  2 22:29:23 2012</comment><dose>40</dose><unit>MG</unit><route>ORAL</route><schedule>daily</schedule><last_taken>yesterday</last_taken><reconciliation_status></reconciliation_status><reconciliation_note></reconciliation_note><rxcui>32937</rxcui><rxcui_description></rxcui_description><ndc></ndc><entered_name>Paxil</entered_name><entered_drug_id>46225</entered_drug_id><vendor>GCN</vendor><vendor_oid>2.16.840.1.113883.4.64</vendor_oid><doseform> : TABLET : 40 mg : ORAL</doseform><actionstatus>C</actionstatus><actionstatus_description>Confirmed</actionstatus_description><alt_name></alt_name><med_name>Paxil</med_name><med_drug_id>G00006708</med_drug_id><provider>ADT</provider><unit_description>mg</unit_description><route_description>PO</route_description><schedule_description>daily</schedule_description></medication>
23969|M|C|3610|20130502225409|<medication action="CONFIRMED" multum_drug_id="R01050442" id="23969" is_inactive=""><name>Tylenol</name><entry_timestamp>201305022254</entry_timestamp><entry_user medical_license="" npi="" first="Sean" hospid="dsmith" num="3610" last="Phelan" init="SRP">Phelan, Sean</entry_user><is_multidrug_component></is_multidrug_component><comment>this is a commen &lt;br&gt; hey now</comment><dose>100</dose><unit>CDU</unit><route>CDR</route><schedule>Q6HR</schedule><last_taken>yesterday</last_taken><reconciliation_status></reconciliation_status><reconciliation_note></reconciliation_note><rxcui>313782</rxcui><rxcui_description></rxcui_description><ndc>00045049659</ndc><entered_name></entered_name><entered_drug_id></entered_drug_id><vendor></vendor><vendor_oid></vendor_oid><doseform> : TABLET : 325 mg : ORAL</doseform><actionstatus>C</actionstatus><actionstatus_description>Confirmed</actionstatus_description><alt_name></alt_name><med_name>Tylenol</med_name><med_drug_id>G00006808</med_drug_id><provider>PC</provider><unit_description>Code Sharing Unit</unit_description><route_description>Code Sharing Route</route_description><schedule_description>Every 6 hours</schedule_description></medication>
23966|M|I|3610|20130502225415|<medication action="REMOVE" multum_drug_id="R01072598" id="23966" is_inactive="1"><name>Lexapro</name><entry_timestamp>201305022236</entry_timestamp><entry_user medical_license="" npi="" first="" hospid="" num="0" last="" init="">, </entry_user><inactive_timestamp>201305022254</inactive_timestamp><inactive_user medical_license="" npi="" first="Sean" hospid="dsmith" num="3610" last="Phelan" init="SRP">Phelan, Sean</inactive_user><is_multidrug_component></is_multidrug_component><comment>This is a comment created at Sun Sep  2 22:29:23 2012</comment><dose>5</dose><unit>ML</unit><route>ORAL</route><schedule>daily</schedule><last_taken>yesterday</last_taken><reconciliation_status></reconciliation_status><reconciliation_note></reconciliation_note><rxcui>351250</rxcui><rxcui_description></rxcui_description><ndc>00456202063</ndc><entered_name>LexAPRO 5 mg/5 mL Oral Soln</entered_name><entered_drug_id>00456202063</entered_drug_id><vendor>NDC</vendor><vendor_oid>2.16.840.1.113883.6.69</vendor_oid><doseform> : TABLET : 20 mg : ORAL</doseform><actionstatus>C</actionstatus><actionstatus_description>Confirmed</actionstatus_description><alt_name></alt_name><med_name>Lexapro</med_name><med_drug_id>G00056750</med_drug_id><provider>ADT</provider><unit_description>mL</unit_description><route_description>PO</route_description><schedule_description>daily</schedule_description></medication>
23969|M|E|3610|20130502225425|<medication action="EDITED" multum_drug_id="R01050442" id="23969" is_inactive=""><name>Tylenol</name><entry_timestamp>201305022254</entry_timestamp><entry_user medical_license="" npi="" first="Sean" hospid="dsmith" num="3610" last="Phelan" init="SRP">Phelan, Sean</entry_user><is_multidrug_component></is_multidrug_component><comment>this is a commen &lt;br&gt; hey now</comment><dose>100</dose><unit>CDU</unit><route>IVPU</route><schedule>Q6HR</schedule><last_taken>yesterday</last_taken><reconciliation_status></reconciliation_status><reconciliation_note></reconciliation_note><rxcui>313782</rxcui><rxcui_description></rxcui_description><ndc>00045049659</ndc><entered_name></entered_name><entered_drug_id></entered_drug_id><vendor></vendor><vendor_oid></vendor_oid><doseform> : TABLET : 325 mg : ORAL</doseform><actionstatus>C</actionstatus><actionstatus_description>Confirmed</actionstatus_description><alt_name></alt_name><med_name>Tylenol</med_name><med_drug_id>G00006808</med_drug_id><provider>PC</provider><unit_description>Code Sharing Unit</unit_description><route_description>IV Push</route_description><schedule_description>Every 6 hours</schedule_description></medication>

VALID

}

sub xml_simple {
  
}

my $VAR1 = {
          'ID' => '9999',
          'Type' => 'ALLERGIES_HOME_MEDICATIONS',
          'Timestamp' => '2013-04-30T11:20:13-05:00',
          'Site' => '1',
          'Data' => {
                    'UserID' => {}
                  },
          'Patient' => {
                       'MedicalRecordNumber' => {},
                       'IBEX' => '20100719043643',
                       'EMPI' => {},
                       'AccountNumber' => {}
                     }
        };


