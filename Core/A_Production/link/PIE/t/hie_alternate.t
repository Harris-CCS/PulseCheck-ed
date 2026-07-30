# verify access to the program and all modules for hie_alternate.pm

use strict; 
use POESIM;
use TPED::DB;
use Test::More 'no_plan';
use IOS::Document;
use corelib;
use libcore02;

my ($site,$instance,$type,$path) = (4,8,'outbound','ccd');

my $dbh    = TPED::DB->new();
my $alias  = 'outbound_ccd';
my $kernel = POESIM->new($type,$path);  
my $paths  = $kernel->{'paths'};

$kernel->cleanup();

my $ibex = POESIM::PATIBEX();

eval{$kernel->set_pat();};
eval{$kernel->set_address();};

if ($@) {
	ok(0,"FAILED to set test patient for ibex: $ibex");
	$kernel->cleanup();
	exit;
}

my $heap = $kernel->create_heap('',$path,$site,$instance,$type);
$heap->{'message_id'} = 50000;

my @args = $kernel->get_poe_args();
my $module = 'hie_alternate';

use_ok($module);
my $obj = $module->new(@args);
isa_ok($obj,$module);
ok( ref $obj eq 'hie_alternate', "new()");
ok( ref $obj->_init( 'heap' => $heap ) eq 'hie_alternate', "_init()");
can_ok($obj, 'process_message');    

my $patinfo = $heap->{'patient_info'} = $obj->_get_patient_info( 'dbh' => $heap->{'dbh'}, 'ibex' => $ibex );
ok( scalar(keys %{$heap->{'patient_info'}}),"_get_patient_info()");
ok( $obj->_check_patient_info( 'ibex' => $ibex, 'patient_info' => $heap->{'patient_info'} ),"_check_patient_info()");

my $delim = '___';
my $patient_trigger = $heap->{'msh_site'}.$delim;
for my $key (qw( acctnum medrec fname lname person )) {
	$patient_trigger .= $patinfo->{$key}.$delim;
}

ok( $obj->_check_trigger_values( 
      'site'     => $heap->{'msh_site'},
      'acctnum'  => $patinfo->{'acctnum'},
      'personid' => $patinfo->{'person'},
      'trigger'  => $patient_trigger ), "_check_trigger_values()" );

my ($drug_db, $ddb_site);
foreach $ddb_site ( 1, 4, 8, 9999, '' ) {
  eval {
    $drug_db = '';
    $drug_db = corelib::drug_db( $ddb_site );
  };
  if ($@) {
    ok( $@, "CALL FAILED: drug_db(ddb_site = $ddb_site): $@");
  }
  else {
    ok(!$@ && defined $drug_db,"drug_db(ddb_site = $ddb_site): '$drug_db'");
  }
}

ok( $obj->_set_event( 'patients' => [], 'alias' => $alias, 'kernel' => $kernel ), "_set_event()");

ok( $obj->_add_logging(
        'message_id'     => $heap->{'message_id'},
        'logger_handle'  => $heap->{'logger'},
        'logger_entries' => [] ),"_add_logging()");

my $results;
eval { $results = $obj->_get_documents( 
  'id'             => $heap->{'full_personid'},
  'gender'         => $heap->{'patient_info'}->{'gender'},
  'lastname'       => $heap->{'patient_info'}->{'lname'},
  'firstname'      => $heap->{'patient_info'}->{'fname'},
  'productid'      => $heap->{'product_id'},
  'dateofbirth'    => $heap->{'patient_info'}->{'dob'},
  'engineendpoint' => $heap->{'options'}->{'engineendpoint'}->{'val'} ); };

if ($@) {
  ok( defined $results,"_get_documents()");
} else {
  ok(!$@,"ERROR PROCESSING _get_documents FAILED TO RETURN ANY DOCUMENTS: $@ "); 
} 

ok( $obj->_format_person_id( 'person' => $patinfo->{'person'}, 'options' => $heap->{'options'} ) =~ /\^+.*iso/i,"_format_person_id()");

my $test_xml = '<clinicaldocument    />';
ok( $obj->_strip_xml_chars( 'xml' => $test_xml ) !~ /\s\s/,"_strip_xml()");

my $xml_simple = $obj->_set_xml_simple();
ok( ref $xml_simple eq 'XML::Simple', "_set_xml_simple()" );
ok( $obj->_check_xml( 'xml_simple' => $xml_simple, 'xml' => $test_xml ), "_check_xml()" );
ok( ref $obj->_get_xpath_parser( 'xml' => $test_xml ) eq 'XML::XPath',"_get_xpath_parser()");

ok( $obj->_get_patient_ccd( 
      'dbh'     => $heap->{'dbh'},
      'ibex'    => $ibex,
      'paths'   => $heap->{'paths'},
      'options' => $heap->{'options'} ),"_get_patient_ccd()");
 
$test_xml = &_get_test_xml();
ok( $obj->_check_ccd_restrictions( 'xml_content' => $test_xml ), "_check_ccd_restrictions()" );
ok( $obj->_get_extension( 'mime_type' => 'text/plain' ) =~ /txt/i,"_get_extension()");

my $document = IOS::Document->new( 'ID' => 255, 'MimeType' => 'text/plain', 'Content' => 'Test Program');

ok( $obj->_write_alternate_file(
              'site'      => '255',
              'acctnum'   => '255',
              'personid'  => '255',
              'document'  => $document,
              'link_path' => $heap->{'paths'}->{'pieroot'}."\\t\\" ), "_write_alternate_file()" );

ok( $obj->_write_restricted_file(
                'docid'     => '255',
                'site'      => '255',
                'acctnum'   => '255',
                'personid'  => '255',
                'link_path' => $heap->{'paths'}->{'pieroot'}."\\t\\" ), "_write_restricted_file()" );

ok( $obj->_update_ccd_confirmation_flag( 'dbh' => $dbh, 'table' => 'pat', 'acctnum' => $patinfo->{'acctnum'} ), "_update_ccd_confirmation_flag()" );

$kernel->cleanup();

sub _create_queue_file {
	my $heap = shift;
	$heap->{queuelist}->{queue} = $heap->{'paths'}->{'root'}."link\\pie\\t\\queue";
	open(FO,">$heap->{queuelist}->{queue}\\1\\$ibex");
	print FO " ";
	close FO;
}

sub _get_test_xml {
	return '<ClinicalDocument xmlns="urn:hl7-org:v3" xmlns:voc="urn:hl7-org:v3/voc" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:schemaLocation="urn:hl7-org:v3 CDA.xsd"><!-- ******************************************************** CDA Header ******************************************************** --><realmCode code="US"/><typeId root="2.16.840.1.113883.1.3" extension="POCD_HD000040"/><templateId root="2.16.840.1.113883.10.20.1"/><templateId root="2.16.840.1.113883.10.20.2"/><templateId root="2.16.840.1.113883.10.20.3"/><templateId root="1.3.6.1.4.1.19376.1.5.3.1.1.1"/><templateId root="2.16.840.1.113883.3.88.11.32.1"/><id root="3da16648-852a-478d-9e4d-7434c07bdd48"/><code code="34133-9" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC" displayName="Summarization of episode note"/><title>PulseCheck Hospital Continuity of Care Document</title><effectiveTime value="20110620144150-0500"/><confidentialityCode code="N" displayName="Normal" codeSystem="2.16.840.1.113883.5.25" codeSystemName="Confidentiality"/><languageCode code="en-US"/><recordTarget><patientRole><id extension="12345" root="1.3.6.1.4.1.21367.2010.1.2.300.2.6"/><addr nullFlavor="UNK"/><telecom nullFlavor="UNK"/><patient><name><given>Test</given><family>Ecd</family></name><administrativeGenderCode code="M" codeSystem="2.16.840.1.113883.5.1"/><birthTime value="19700129"/></patient><providerOrganization><id root="1.3.6.1.4.1.23279"/><name>PulseCheck Hospital</name><telecom nullFlavor="UNK"/><addr/></providerOrganization></patientRole></recordTarget><author><time value="20110502144150-0500"/><assignedAuthor><id root="263362cb-8ee7-4197-81b1-92925120e60f"/><addr/><telecom nullFlavor="UNK"/><assignedPerson><name><given/><family/></name></assignedPerson><representedOrganization><id root="1.3.6.1.4.1.23279"></id><name>PulseCheck Hospital</name><telecom nullFlavor="UNK"/><addr/></representedOrganization></assignedAuthor></author><informant><assignedEntity><id nullFlavor="NA"/><addr/><telecom nullFlavor="UNK"/><assignedPerson><name><given/><family/></name></assignedPerson><representedOrganization><id root="1.3.6.1.4.1.23279"></id><name>PulseCheck Hospital</name><telecom nullFlavor="UNK"/><addr/></representedOrganization></assignedEntity></informant><custodian><assignedCustodian><representedCustodianOrganization><id root="1.3.6.1.4.1.23279"/><name>PulseCheck Hospital</name><telecom nullFlavor="ASKU"/><addr nullFlavor="ASKU"/></representedCustodianOrganization></assignedCustodian></custodian><legalAuthenticator ><time value="20110502144150"/><signatureCode code="U"/><assignedEntity><id nullFlavor="NI"/><addr nullFlavor="UNK"/><telecom nullFlavor="UNK"/><assignedPerson><name><given/><family/></name></assignedPerson><representedOrganization><id root="1.3.6.1.4.1.23279"/><name></name><telecom nullFlavor="UNK"/><addr nullFlavor="UNK"/></representedOrganization></assignedEntity></legalAuthenticator ><documentationOf><serviceEvent classCode="PCPR"><effectiveTime><low value="20110303110115"/><high value="20110502144150"/></effectiveTime><performer typeCode="PRF"><assignedEntity><id root="1.3.6.1.4.1.23279"/><addr nullFlavor="UNK"/><telecom nullFlavor="UNK"/><representedOrganization><id root="1.3.6.1.4.1.23279"/><name>PulseCheck Hospital</name><telecom nullFlavor="UNK"/><addr nullFlavor="UNK"/></representedOrganization></assignedEntity></performer></serviceEvent></documentationOf><!-- ******************************************************** CDA Body ******************************************************** --><component><structuredBody><!-- ******************************************************** Purpose Section ******************************************************** --><component><section><templateId root="2.16.840.1.113883.10.20.1.13"/><code code="48764-5" displayName="PURPOSE" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC"/><title>Summary Purpose</title><text>Tranfer of care</text><entry typeCode="DRIV"><act classCode="ACT" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.30"/><code code="23745001" displayName="Documentation procedure" codeSystem="2.16.840.1.113883.6.96" codeSystemName="SNOMED CT"/><statusCode code="completed"/><entryRelationship typeCode="RSON"><act classCode="ACT" moodCode="EVN"><code code="308292007" displayName="Transfer of care" codeSystem="2.16.840.1.113883.6.96"/><statusCode code="completed"/></act></entryRelationship></act></entry></section></component><!-- ******************************************************** Advance Directives Section ******************************************************** --><component><section><templateId root="2.16.840.1.113883.10.20.1.1"/><code code="42348-3" displayName="ADVANCE DIRECTIVES" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC"/><title>Advance Directives</title><text><table border="1" width="100%"><thead><tr><th>Directives</th><th>Description</th><th>Verification</th><th>Supporting Document(s)</th></tr></thead><tbody><tr><td>No Known Directives</td><td>&#160;</td><td>&#160;</td><td>&#160;</td></tr></tbody></table></text></section></component><!-- ******************************************************** Alerts (Allergy, Adverse Reaction) Section ******************************************************** --><component><section><templateId root="2.16.840.1.113883.10.20.1.2"/><code code="48768-6" displayName="Allergies, adverse reactions, alerts" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC"/><title>Alerts (Allergy, Adverse Reaction)</title><text><table border="1" width="100%"><thead><tr><th>Substance</th><th>Reaction</th><th>Severity</th><th>Commment</th><th>Status</th></tr></thead><tbody><tr><td ID="alg-0">Aspirin</td><td ID="reac-0">ALGRXN0124</td><td ID="sev-0">MILD</td><td ID="comm-0">comment for asp</td><td ID="cstat-0">Active</td></tr><tr><td ID="alg-1">Tylenol</td><td ID="reac-1">Nausea</td><td ID="sev-1">Moderate</td><td ID="comm-1">comment</td><td ID="cstat-1">Active</td></tr></tbody></table></text><entry typeCode="DRIV"><act classCode="ACT" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.27"/><id root="ab15a3d9-0ae6-44d7-bc31-7534fb7c5978"/><code nullFlavor="NA"/><statusCode code="active"/><effectiveTime><low nullFlavor="UNK"/></effectiveTime><entryRelationship typeCode="SUBJ"><observation classCode="OBS" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.18"/><id root="17ad0901-ecb1-452a-97d4-18a7e1a3d15f"/><code code="ASSERTION" codeSystem="2.16.840.1.113883.5.4"/><statusCode code="completed"/><value xsi:type="CD" code="419199007" codeSystem="2.16.840.1.113883.6.96" displayName="Allergy to substance"/><participant typeCode="CSM"><participantRole classCode="MANU"><playingEntity classCode="MMAT"><code><originalText><reference value="#alg-0"/></originalText></code><name>Aspirin</name></playingEntity></participantRole></participant><entryRelationship typeCode="MFST"><observation classCode="OBS" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.54"/><code code="ASSERTION" codeSystem="2.16.840.1.113883.5.4"/><statusCode code="completed"/><effectiveTime><low nullFlavor="UNK"/><high nullFlavor="UNK"/></effectiveTime><value xsi:type="CD"><originalText><reference value="#reac-0"/></originalText></value></observation></entryRelationship><entryRelationship typeCode="SUBJ" inversionInd="true"><observation classCode="OBS" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.55"/><templateId root="1.3.6.1.4.1.19376.1.5.3.1.4.1"/><code code="SEV" displayName="Severity" codeSystem="2.16.840.1.113883.5.4" codeSystemName="ActCode"/><text><reference value="#sev-0"/></text><statusCode code="completed"/><value xsi:type="CD" code="M" codeSystem="2.16.840.1.113883.5.1063" codeSystemName="ObservationValue"/></observation></entryRelationship><entryRelationship typeCode="REFR" inversionInd="false"><observation classCode="OBS" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.39"/><code code="33999-4" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC" displayName="Status"/><text><reference value="cstat-0"/></text><statusCode code="completed"/><value xsi:type="CD" code="55561003" displayName="Active" codeSystem="2.16.840.1.113883.6.96" codeSystemName="SNOMED CT"/></observation></entryRelationship><entryRelationship typeCode="SUBJ" inversionInd="true"><act classCode="ACT" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.40"/><templateId root="1.3.6.1.4.1.19376.1.5.3.1.4.2"/><code code="48767-8" displayName="Annotation Comment" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC"/><text><reference value="#comm-0"/></text><statusCode code="completed"/></act></entryRelationship></observation></entryRelationship></act></entry><entry typeCode="DRIV"><act classCode="ACT" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.27"/><id root="e16026df-cbb9-4af9-91e5-4922f264c4a0"/><code nullFlavor="NA"/><statusCode code="active"/><effectiveTime><low nullFlavor="UNK"/></effectiveTime><entryRelationship typeCode="SUBJ"><observation classCode="OBS" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.18"/><id root="9ecef4d3-a1ba-4ffc-bc5c-2c225f51fb5e"/><code code="ASSERTION" codeSystem="2.16.840.1.113883.5.4"/><statusCode code="completed"/><value xsi:type="CD" code="416098002" codeSystem="2.16.840.1.113883.6.96" displayName="Drug Allergy"/><participant typeCode="CSM"><participantRole classCode="MANU"><playingEntity classCode="MMAT"><code code="161" codeSystemName="RXNORM" codeSystem="2.16.840.1.113883.6.88" displayName="Acetaminophen"><originalText>Tylenol</originalText></code><name>Acetaminophen</name></playingEntity></participantRole></participant><entryRelationship typeCode="MFST"><observation classCode="OBS" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.54"/><code code="ASSERTION" codeSystem="2.16.840.1.113883.5.4"/><statusCode code="completed"/><effectiveTime><low nullFlavor="UNK"/><high nullFlavor="UNK"/></effectiveTime><value xsi:type="CD"><originalText><reference value="#reac-1"/></originalText></value></observation></entryRelationship><entryRelationship typeCode="SUBJ" inversionInd="true"><observation classCode="OBS" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.55"/><templateId root="1.3.6.1.4.1.19376.1.5.3.1.4.1"/><code code="SEV" displayName="Severity" codeSystem="2.16.840.1.113883.5.4" codeSystemName="ActCode"/><text><reference value="#sev-1"/></text><statusCode code="completed"/><value xsi:type="CD" code="M" codeSystem="2.16.840.1.113883.5.1063" codeSystemName="ObservationValue"/></observation></entryRelationship><entryRelationship typeCode="REFR" inversionInd="false"><observation classCode="OBS" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.39"/><code code="33999-4" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC" displayName="Status"/><text><reference value="cstat-1"/></text><statusCode code="completed"/><value xsi:type="CD" code="55561003" displayName="Active" codeSystem="2.16.840.1.113883.6.96" codeSystemName="SNOMED CT"/></observation></entryRelationship><entryRelationship typeCode="SUBJ" inversionInd="true"><act classCode="ACT" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.40"/><templateId root="1.3.6.1.4.1.19376.1.5.3.1.4.2"/><code code="48767-8" displayName="Annotation Comment" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC"/><text><reference value="#comm-1"/></text><statusCode code="completed"/></act></entryRelationship></observation></entryRelationship></act></entry></section></component><!-- ******************************************************** Medications Section ******************************************************** --><component><section><templateId root="2.16.840.1.113883.10.20.1.8"/><code code="10160-0" displayName="HISTORY OF MEDICATION USE" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC"/><title>Medications</title><text><table border="1" width="100%"><thead><tr><th>Medication</th><th>Instructions</th><th>Date</th><th>Status</th></tr></thead><tbody><tr><td>No Known Medications</td><td>&#160;</td><td>&#160;</td><td>&#160;</td></tr></tbody></table></text><informant><assignedEntity><id nullFlavor="NA"/><addr/><telecom nullFlavor="UNK"/><assignedPerson><name><given/><family/></name></assignedPerson><representedOrganization><id root="1.3.6.1.4.1.23279"></id><name>PulseCheck Hospital</name><telecom nullFlavor="UNK"/><addr/></representedOrganization></assignedEntity></informant></section></component><!-- ******************************************************** Problems Section ******************************************************** --><component><section><templateId root="2.16.840.1.113883.10.20.1.11"/><code code="11450-4" displayName="PROBLEM LIST" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC"/><title>Problems</title><text><table border="1" width="100%"><thead><tr><th>Type</th><th>Description</th></tr></thead><tbody><tr><td>No Known Problems</td><td>&#160;</td></tr></tbody></table></text></section></component><!-- ******************************************************** Procedures Section ******************************************************** --><component><section><templateId root="2.16.840.1.113883.10.20.1.12"/><code code="47519-4" displayName="History of procedures" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC"/><title>Procedures</title><text><table border="1" width="100%"><thead><tr><th>Type</th><th>Description</th></tr></thead><tbody><tr><td>No Known Procedures</td><td>&#160;</td></tr></tbody></table></text></section></component></structuredBody></component></ClinicalDocument>';
}

