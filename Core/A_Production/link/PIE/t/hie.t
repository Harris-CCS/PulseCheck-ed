# verify access to the program and all modules for HIE.pm

use strict; 
use Config;
use Test::More tests => 20;

use Win32::TieRegistry( Delimiter=>"/", ArrayValues=>0 );
	my ($root,$ibexroot,$modroot);
	my $regkey = $Registry->{"LMachine/System/CurrentControlSet/Services"};
	for my $key (keys %$regkey) {
		if ($key =~ /ibex pie/i) {
			$regkey->{$key}->{Parameters}->{AppParameters} =~ /(^.*)?(\\|\/)link/i;
			$root = $1;
			$ibexroot = $root."\\root";
			$modroot  = $root."\\link\\pie\\modules";
			last;
		}
	}
	
	print STDERR "Unable to add ibex root to @INC\r\n" unless(-d "$ibexroot");
	print STDERR "Unable to add pie root to @INC\r\n" unless(-d "$modroot");
	push @INC,$ibexroot,$modroot;

my $paths = {
	'perlsitelib' => format_path( $Config{ 'sitelib' } ),
	'perllib' => format_path( $Config{ 'privlib' } ),
};

require_ok('HIE.pm');
         
my $mod;               
eval{$mod = HIE->new( { 'paths' => $paths } )};

if ($@) {
	ok(0,"FAILED to get new HIE object - $@");
	exit;
}
isa_ok($mod,'HIE');

eval{$mod->_check_xml(_bad_xml_data())};

if ( $@ ) {
	ok(0,"xml check from _check_xml() failed");
}

ok($mod->_check_xml(_bad_xml_data()),"_check_xml() Valid XML detected");
ok(! $mod->_check_xml(),"_check_xml() Invalid XML detected");
can_ok($mod, 'new');
can_ok($mod, 'request');  
can_ok($mod, '_init');
can_ok($mod, '_get_doc_time');
can_ok($mod, '_get_objectrefs');    
can_ok($mod, '_parse_unique_doc_ids');  
can_ok($mod, 'send_request');  
can_ok($mod, '_set_xml_parser'); 
can_ok($mod, '_get_xpath_parser');    
can_ok($mod, '_get_xpath_value');       
can_ok($mod, '_get_schema_list');
can_ok($mod, '_check_xml');
can_ok($mod, '_http_request');  
can_ok($mod, '_build_pnr_meta');
can_ok($mod, '_set_error'); 
can_ok($mod, '_set_namespace_hash');   

exit;

sub _bad_xml_data {
	return <<"	EOH";
	<?xml version="1.0" encoding="ISO-8859-1"?><ClinicalDocument xmlns="urn:hl7-org:v3'&*()" xmlns:voc="urn:hl7-org:v3/voc" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:schemaLocation="urn:hl7-org:v3 CDA.xsd"><!-- ******************************************************** CDA Header ******************************************************** --><realmCode code="US"/><typeId root="2.16.840.1.113883.1.3" extension="POCD_HD000040"/><templateId root="2.16.840.1.113883.10.20.1"/><templateId root="2.16.840.1.113883.10.20.2"/><templateId root="2.16.840.1.113883.10.20.3"/><templateId root="1.3.6.1.4.1.19376.1.5.3.1.1.1"/><templateId root="2.16.840.1.113883.3.88.11.32.1"/><id root="78164a9e-2d1b-493f-9d77-27cef6a2c793"/><code code="34133-9" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC" displayName="Summarization of episode note"/><title>PulseCheck Hospital Continuity of Care Document</title><effectiveTime value="20110418094430-0500"/><confidentialityCode code="N" displayName="Normal" codeSystem="2.16.840.1.113883.5.25" codeSystemName="Confidentiality"/><languageCode code="en-US"/><recordTarget><patientRole><id extension="ecd0001" root="1.3.6.1.4.1.21367.13.2285"/><addr nullFlavor="UNK"/><telecom nullFlavor="UNK"/><patient><name><given>Test</given><family>Ecd</family></name><administrativeGenderCode code="M" codeSystem="2.16.840.1.113883.5.1"/><birthTime value="19700129"/></patient><providerOrganization><id root="1.3.6.1.4.1.21367.13.2285"/><name>PulseCheck Hospital</name><telecom nullFlavor="UNK"/><addr/></providerOrganization></patientRole></recordTarget><author><time value="20110418094430-0500"/><assignedAuthor><id root="c2e860a8-b242-4c4b-ab3a-8429d38814fe"/><addr/><telecom nullFlavor="UNK"/><assignedPerson><name><given/><family/></name></assignedPerson><representedOrganization><id root="1.3.6.1.4.1.21367.13.2285"></id><name>PulseCheck Hospital</name><telecom nullFlavor="UNK"/><addr/></representedOrganization></assignedAuthor></author><informant><assignedEntity><id nullFlavor="NA"/><addr/><telecom nullFlavor="UNK"/><assignedPerson><name><given/><family/></name></assignedPerson><representedOrganization><id root="1.3.6.1.4.1.21367.13.2285"></id><name>PulseCheck Hospital</name><telecom nullFlavor="UNK"/><addr/></representedOrganization></assignedEntity></informant><custodian><assignedCustodian><representedCustodianOrganization><id root="1.3.6.1.4.1.21367.13.2285"/><name>PulseCheck Hospital</name><telecom nullFlavor="ASKU"/><addr nullFlavor="ASKU"/></representedCustodianOrganization></assignedCustodian></custodian><legalAuthenticator ><time value="20110418094430"/><signatureCode code="U"/><assignedEntity><id nullFlavor="NI"/><addr nullFlavor="UNK"/><telecom nullFlavor="UNK"/><assignedPerson><name><given/><family/></name></assignedPerson><representedOrganization><id root="1.3.6.1.4.1.21367.13.2285"/><name></name><telecom nullFlavor="UNK"/><addr nullFlavor="UNK"/></representedOrganization></assignedEntity></legalAuthenticator ><documentationOf><serviceEvent classCode="PCPR"><effectiveTime><low value="20110303110115"/><high value="20110418094430"/></effectiveTime><performer typeCode="PRF"><assignedEntity><id root="1.3.6.1.4.1.21367.13.2285"/><addr nullFlavor="UNK"/><telecom nullFlavor="UNK"/><representedOrganization><id root="1.3.6.1.4.1.21367.13.2285"/><name>PulseCheck Hospital</name><telecom nullFlavor="UNK"/><addr nullFlavor="UNK"/></representedOrganization></assignedEntity></performer></serviceEvent></documentationOf><!-- ******************************************************** CDA Body ******************************************************** --><component><structuredBody><!-- ******************************************************** Purpose Section ******************************************************** --><component><section><templateId root="2.16.840.1.113883.10.20.1.13"/><code code="48764-5" displayName="PURPOSE" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC"/><title>Summary Purpose</title><text>Tranfer of care</text><entry typeCode="DRIV"><act classCode="ACT" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.30"/><code code="23745001" displayName="Documentation procedure" codeSystem="2.16.840.1.113883.6.96" codeSystemName="SNOMED CT"/><statusCode code="completed"/><entryRelationship typeCode="RSON"><act classCode="ACT" moodCode="EVN"><code code="308292007" displayName="Transfer of care" codeSystem="2.16.840.1.113883.6.96"/><statusCode code="completed"/></act></entryRelationship></act></entry></section></component><!-- ******************************************************** Advance Directives Section ******************************************************** --><component><section><templateId root="2.16.840.1.113883.10.20.1.1"/><code code="42348-3" displayName="ADVANCE DIRECTIVES" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC"/><title>Advance Directives</title><text><table border="1" width="100%"><thead><tr><th>Directives</th><th>Description</th><th>Verification</th><th>Supporting Document(s)</th></tr></thead><tbody><tr><td>No Known Directives</td><td>&#160;</td><td>&#160;</td><td>&#160;</td></tr></tbody></table></text></section></component><!-- ******************************************************** Alerts (Allergy, Adverse Reaction) Section ******************************************************** --><component><section><templateId root="2.16.840.1.113883.10.20.1.2"/><code code="48768-6" displayName="Allergies, adverse reactions, alerts" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC"/><title>Alerts (Allergy, Adverse Reaction)</title><text><table border="1" width="100%"><thead><tr><th>Substance</th><th>Reaction</th><th>Severity</th><th>Commment</th><th>Status</th></tr></thead><tbody><tr><td ID="alg-0">Aspirin</td><td ID="reac-0">ALGRXN0124</td><td ID="sev-0">MILD</td><td ID="comm-0">comment for asp</td><td ID="cstat-0">Active</td></tr><tr><td ID="alg-1">Tylenol</td><td ID="reac-1">Nausea</td><td ID="sev-1">Moderate</td><td ID="comm-1">comment</td><td ID="cstat-1">Active</td></tr></tbody></table></text><entry typeCode="DRIV"><act classCode="ACT" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.27"/><id root="e295f794-9351-4ba8-a09a-a3aeab4c3f84"/><code nullFlavor="NA"/><statusCode code="active"/><effectiveTime><low nullFlavor="UNK"/></effectiveTime><entryRelationship typeCode="SUBJ"><observation classCode="OBS" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.18"/><id root="18c57237-29cc-48b7-9606-ed2f7c244d5a"/><code code="ASSERTION" codeSystem="2.16.840.1.113883.5.4"/><statusCode code="completed"/><value xsi:type="CD" code="419199007" codeSystem="2.16.840.1.113883.6.96" displayName="Allergy to substance"/><participant typeCode="CSM"><participantRole classCode="MANU"><playingEntity classCode="MMAT"><code><originalText><reference value="#alg-0"/></originalText></code><name>Aspirin</name></playingEntity></participantRole></participant><entryRelationship typeCode="MFST"><observation classCode="OBS" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.54"/><code code="ASSERTION" codeSystem="2.16.840.1.113883.5.4"/><statusCode code="completed"/><effectiveTime><low nullFlavor="UNK"/><high nullFlavor="UNK"/></effectiveTime><value xsi:type="CD"><originalText><reference value="#reac-0"/></originalText></value></observation></entryRelationship><entryRelationship typeCode="SUBJ" inversionInd="true"><observation classCode="OBS" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.55"/><templateId root="1.3.6.1.4.1.19376.1.5.3.1.4.1"/><code code="SEV" displayName="Severity" codeSystem="2.16.840.1.113883.5.4" codeSystemName="ActCode"/><text><reference value="#sev-0"/></text><statusCode code="completed"/><value xsi:type="CD" code="M" codeSystem="2.16.840.1.113883.5.1063" codeSystemName="ObservationValue"/></observation></entryRelationship><entryRelationship typeCode="REFR" inversionInd="false"><observation classCode="OBS" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.39"/><code code="33999-4" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC" displayName="Status"/><text><reference value="cstat-0"/></text><statusCode code="completed"/><value xsi:type="CD" code="55561003" displayName="Active" codeSystem="2.16.840.1.113883.6.96" codeSystemName="SNOMED CT"/></observation></entryRelationship><entryRelationship typeCode="SUBJ" inversionInd="true"><act classCode="ACT" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.40"/><templateId root="1.3.6.1.4.1.19376.1.5.3.1.4.2"/><code code="48767-8" displayName="Annotation Comment" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC"/><text><reference value="#comm-0"/></text><statusCode code="completed"/></act></entryRelationship></observation></entryRelationship></act></entry><entry typeCode="DRIV"><act classCode="ACT" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.27"/><id root="82590e73-3f4a-4764-8473-8c79e8ed883c"/><code nullFlavor="NA"/><statusCode code="active"/><effectiveTime><low nullFlavor="UNK"/></effectiveTime><entryRelationship typeCode="SUBJ"><observation classCode="OBS" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.18"/><id root="47820f5d-f2c9-4cab-9ed2-932c50e00c8f"/><code code="ASSERTION" codeSystem="2.16.840.1.113883.5.4"/><statusCode code="completed"/><value xsi:type="CD" code="416098002" codeSystem="2.16.840.1.113883.6.96" displayName="Drug Allergy"/><participant typeCode="CSM"><participantRole classCode="MANU"><playingEntity classCode="MMAT"><code code="161" codeSystemName="RXNORM" codeSystem="2.16.840.1.113883.6.88" displayName="Acetaminophen"><originalText>Tylenol</originalText></code><name>Acetaminophen</name></playingEntity></participantRole></participant><entryRelationship typeCode="MFST"><observation classCode="OBS" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.54"/><code code="ASSERTION" codeSystem="2.16.840.1.113883.5.4"/><statusCode code="completed"/><effectiveTime><low nullFlavor="UNK"/><high nullFlavor="UNK"/></effectiveTime><value xsi:type="CD"><originalText><reference value="#reac-1"/></originalText></value></observation></entryRelationship><entryRelationship typeCode="SUBJ" inversionInd="true"><observation classCode="OBS" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.55"/><templateId root="1.3.6.1.4.1.19376.1.5.3.1.4.1"/><code code="SEV" displayName="Severity" codeSystem="2.16.840.1.113883.5.4" codeSystemName="ActCode"/><text><reference value="#sev-1"/></text><statusCode code="completed"/><value xsi:type="CD" code="M" codeSystem="2.16.840.1.113883.5.1063" codeSystemName="ObservationValue"/></observation></entryRelationship><entryRelationship typeCode="REFR" inversionInd="false"><observation classCode="OBS" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.39"/><code code="33999-4" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC" displayName="Status"/><text><reference value="cstat-1"/></text><statusCode code="completed"/><value xsi:type="CD" code="55561003" displayName="Active" codeSystem="2.16.840.1.113883.6.96" codeSystemName="SNOMED CT"/></observation></entryRelationship><entryRelationship typeCode="SUBJ" inversionInd="true"><act classCode="ACT" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.40"/><templateId root="1.3.6.1.4.1.19376.1.5.3.1.4.2"/><code code="48767-8" displayName="Annotation Comment" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC"/><text><reference value="#comm-1"/></text><statusCode code="completed"/></act></entryRelationship></observation></entryRelationship></act></entry></section></component><!-- ******************************************************** Medications Section ******************************************************** --><component><section><templateId root="2.16.840.1.113883.10.20.1.8"/><code code="10160-0" displayName="HISTORY OF MEDICATION USE" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC"/><title>Medications</title><text><table border="1" width="100%"><thead><tr><th>Medication</th><th>Instructions</th><th>Date</th><th>Status</th></tr></thead><tbody><tr><td>No Known Medications</td><td>&#160;</td><td>&#160;</td><td>&#160;</td></tr></tbody></table></text><informant><assignedEntity><id nullFlavor="NA"/><addr/><telecom nullFlavor="UNK"/><assignedPerson><name><given/><family/></name></assignedPerson><representedOrganization><id root="1.3.6.1.4.1.21367.13.2285"></id><name>PulseCheck Hospital</name><telecom nullFlavor="UNK"/><addr/></representedOrganization></assignedEntity></informant></section></component><!-- ******************************************************** Problems Section ******************************************************** --><component><section><templateId root="2.16.840.1.113883.10.20.1.11"/><code code="11450-4" displayName="PROBLEM LIST" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC"/><title>Problems</title><text><table border="1" width="100%"><thead><tr><th>Type</th><th>Description</th></tr></thead><tbody><tr><td>No Known Problems</td><td>&#160;</td></tr></tbody></table></text></section></component><!-- ******************************************************** Procedures Section ******************************************************** --><component><section><templateId root="2.16.840.1.113883.10.20.1.12"/><code code="47519-4" displayName="History of procedures" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC"/><title>Procedures</title><text><table border="1" width="100%"><thead><tr><th>Type</th><th>Description</th></tr></thead><tbody><tr><td>No Known Procedures</td><td>&#160;</td></tr></tbody></table></text></section></component></structuredBody></component></ClinicalDocument>
	EOH
}

sub format_path {
	my $path = shift;

	$path =~ s/\/+/\\/g;
	$path =~ s/\\+/\\/g;
	$path =~ s/\\/\\\\/g;

	if ($path =~ /^\\+/) { # unc
		$path =~ s/^\\+//;
		$path = '\\\\'.$path;
	}

	return $path; 
}

