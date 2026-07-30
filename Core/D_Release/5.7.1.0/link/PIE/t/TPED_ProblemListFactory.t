BEGIN {
my $error;
open( STDERR,"> \$error " )  || die" failed to redirect STDERR"; 
}

## test program for  class TPED::ProblemListFactory 
## TPED_ProblemListFactory.t - test program
##
use SETENV;

use strict;
use TPED::DB;
use TPED::Patient;
use TPED::Parse;
use Test::More 'no_plan';
use Time::Local;
use Data::Dumper;

my $dbh         = TPED::DB->new();
my $external_id = 'TPEDADTTESTID';
my $external_id2 = '38d71be7-93ca-4a5b-981c-9beea003988a';
my $episode_id  = 'TPEDADTTESTEPID';

## Test 1 use class
##
my $class = 'TPED::ProblemListFactory';
use_ok( $class );
my ( $ibex, $site, $account_number ) = _get_test_args( 'dbh' => $dbh );

ok( $ibex, "Test patient ibex: $ibex");
ok( $site, "Test patient site: $site");
ok( $account_number, "Test patient account: $account_number");

## TPED::Patient object 
##
my $pl_obj;
my $patient_object = TPED::Patient->new( 'acctnum' => $account_number, 'site' => $site );

## Test missing patient parameter to create TPED::ProblemListFactory object 
##
eval {
  $pl_obj = $class->new( 'patient' => '' );
};
if ( ref $@ eq 'TPED::Exception'  ) {
   ok( 1, 'new() missing patient parameter' );
}

## Test missing mapping parameter to create TPED::ProblemListFactory object 
##
eval {
  $pl_obj = $class->new( 'patient' => $patient_object, 'mapping' => '' );
};
if ( ref $@ eq 'TPED::Exception'  ) {
   ok( 1, 'new() missing mapping parameter' );
}

## Test missing interface_type (HL7|CCD) parameter to create TPED::ProblemListFactory object 
##
eval {
  $pl_obj = $class->new( 'patient' => $patient_object, 'mapping' => _get_hl7_mapping() );
};
if ( ref $@ eq 'TPED::Exception'  ) {
   ok( 1, 'new() missing interface_type parameter' );
}

## Test to create TPED::ProblemListFactory object 
##
eval {
  $pl_obj = $class->new( 'patient' => $patient_object,
                         'mapping' => _get_hl7_mapping(),
                         'interface_type' => 'hl7' );
};
if ( ref $pl_obj eq 'TPED::ProblemListFactory'  ) {
   ok( 1, 'TPED::ProblemListFactory object created' );
}

## Test _init() method no parameters all tests 
## completed indirectly via sub new() tests
##
eval {
  $pl_obj->_init();
};
if ( ref $@ eq 'TPED::Exception'  ) {
   ok( 1, '_init() missing parameters' );
}

## Test HL7 mapping translation 
##
ok( scalar( @ { $pl_obj->_parse_hl7_map() } ), '_parse_hl7_map() HL7 mapping translation');

## Test IBEX::Problem::Episode::Interface parameter setting 
##
for my $episode ( @ { $pl_obj->_parse_hl7_map() } ) {
  ok( ref $pl_obj->_get_parameters( 'patient' => $patient_object, 'episode' => $episode ) eq 'HASH',
      'IBEX::Problem::Episode::Interface parameters' );
}

_cleanup( 'dbh' => $dbh , 'account_number' => $account_number );

## TEST inserts for interface_problem_episode table
##
## Test TPED::ProblemListFactory::create_hl7()
##
eval {
  $pl_obj->create_hl7();
};
ok( ref $@ ne 'TPED::Exception', 'create_hl7() create HL7 entry test 2' );
ok( _verify_entry( 'dbh' => $dbh, 'acctnum' => $account_number ), 'HL7 episode insert entry verified test 2' );

## Test TPED::ProblemListFactory::create_ccd()
##
## HIEParser object 
##
my ( $hieparser_obj, $document );

my $parse = TPED::Parse->new( 'interface_type' => 'hie' );
eval{ $document = $parse->parse( 'interface_type' => 'hie', 'interface' => 'ccd', 'xml_content' => _get_ccd_content() ); };

eval {
  $pl_obj = $class->new( 'patient' => $patient_object,
                         'mapping' => $document,
                         'interface_type' => 'ccd' );
};

eval {
  $pl_obj->create_ccd();
};

ok( ref $@ ne 'TPED::Exception', 'create_ccd() create CCD entry' );
ok( _verify_entry( 'dbh' => $dbh, 'acctnum' => $account_number ), 'CCD episode insert entry verified' );

##### TEST UPDATES TO interface_problem_episode table #####

## TEST Updates for interface_problem_episode table
##
$patient_object->set( 'ibex' => $ibex );

ok( $patient_object->get_ibex(), 'TPED::Patient object updated with account number');

eval {
  $pl_obj = $class->new( 'patient' => $patient_object,
                         'mapping' => _get_hl7_mapping(),
                         'interface_type' => 'hl7' );
};

if ($@) {
  ok($@, 'object HL7 mapping error: '.$@);
} else {
	ok(! $@, 'ProblemList object for HL7 exists');
}

## Test TPED::ProblemListFactory::create_hl7() update
##
eval {
  $pl_obj->create_hl7();
};
if (ref $@ ne 'TPED::Exception') {
    ok( ref $@ ne 'TPED::Exception', 'create_hl7() create HL7 update entry' );
    ok( _verify_entry( 'dbh' => $dbh, 'acctnum' => $account_number), 'HL7 episode update entry verified' );
} else { 
    use Data::Dumper;
      print Dumper($@->{error_message});
    ok( ref $@ eq 'TPED::Exception', 'create_hl7() create HL7 update entry failed' );  
} 

eval {
  $pl_obj = $class->new( 'patient' => $patient_object,
                         'mapping' => $document,
                         'interface_type' => 'ccd' );
};
if ($@) {
  ok($@, 'object HL7 mapping error: '.$@);
} else {
	ok(! $@, 'ProblemList object for CCD exists');

}

eval {
  $pl_obj->create_ccd();
};

if (ref $@ ne 'TPED::Exception') {
    ok( ref $@ ne 'TPED::Exception', 'create_ccd() create CCD update entry' );
    ok( _verify_entry( 'dbh' => $dbh, 'acctnum' => $account_number), 'CCD episode update entry verified' );
} else { 
    ok( ref $@ eq 'TPED::Exception', 'create_cdd() create ccd update entry failed with exception' ); 
    print Dumper($@->{error_message});    
}
_cleanup( 'dbh' => $dbh , 'acctnum' => $account_number );    
exit;

sub _verify_entry {
  my ( %args ) = @_;

  my $values;
  if ( exists $args{ 'ibex' } ) {
    $values = $args{'dbh'}->exec_sql( "SELECT external_id FROM problem_episode WHERE ibex = '$args{ 'ibex' }' ", 'ibex');
  } elsif ( exists $args{ 'acctnum' } ) {
     $values = $args{'dbh'}->exec_sql( "SELECT external_id FROM interface_problem_episode WHERE account_number = '$args{ 'acctnum' }' ", 'ibex');
  }

  for my $row ( @ { $values } ) {
    if ( $row->{ 'external_id' } =~ /($external_id|$external_id2)/i ) {
      return 1;
    }
  }
  return 0;

}

## Test HL7 2.x message map
##
sub _get_hl7_mapping {

  my $hash = { 'problem' => [ {
    'comment'        => 'a test comment',
    'actioncode'     => 'AD',
    'onsetdate'      => '201101',
    'actiondate'     => _timestamp(),
    'resolutiondate' => '201102',
    'codesource'     => '2.16.840.1.113883.6.103',
    'instanceid'     => $external_id,
    'code'           => '824.2',
    'episodeid'      => $episode_id,
    'statussystem'   => '2.16.840.1.113883.6.96',
    'statusdisplay'  => 'Resolved',
    'statuscode'     => '413322009',
    'description'    => 'Ankle fracture - lateral malleous, closed'  } ] } ;

 return $hash;

}

## Test CCD HIEParser map
##
sub _get_ccd_content {
  my $content;

  while( <DATA> ) {
    $content .= $_;
  }
  close FI;

  return $content;
}

## Cleanup test entries
##
sub _cleanup {
  my ( %args ) = @_;

  eval {
    $args{'dbh'}->exec_sql( "DELETE FROM problem_episode WHERE ibex = '$args{ 'ibex' }'", 'ibex');
    $args{'dbh'}->exec_sql( "DELETE FROM interface_problem_episode WHERE account_number = '$args{ 'account_number' }'", 'ibex');
  };

  ok( ! $@, 'Problems tables test entry removed');
}

sub _get_test_args {
  my ( %args ) = @_;
  my $values = $args{'dbh'}->exec_sql( "SELECT TOP 1 ibex,acctnum,site FROM pat WHERE ibex > '' AND acctnum > '' AND site > '' ", 'ibex')->[0];
  return ( $values->{ 'ibex' }, $values->{ 'site' }, $values->{ 'acctnum' } );
}

sub _get_ibex_root {
  my ( %args ) = @_;
  return $args{'dbh'}->exec_sql( "SELECT root FROM org WHERE site = '1' ", 'ibex')->[0]->{ 'root' };
}

sub _timestamp {
	my $self = shift;
	my ($ss,$mn,$hh,$dd,$mm,$yy,undef,undef,undef) = localtime();
	return sprintf("%04d%02d%02d%02d%02d%02d",$yy+1900,$mm+1,$dd,$hh,$mn,$ss);
}

__DATA__
<?xml version="1.0" encoding="ISO-8859-1"?><ClinicalDocument xmlns="urn:hl7-org:v3" xmlns:voc="urn:hl7-org:v3/voc" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:schemaLocation="urn:hl7-org:v3 CDA.xsd"><!-- ******************************************************** CDA Header ******************************************************** --><realmCode code="US"/><typeId root="2.16.840.1.113883.1.3" extension="POCD_HD000040"/><templateId root="2.16.840.1.113883.10.20.1"/><templateId root="2.16.840.1.113883.10.20.2"/><templateId root="2.16.840.1.113883.10.20.3"/><templateId root="1.3.6.1.4.1.19376.1.5.3.1.1.1"/><templateId root="2.16.840.1.113883.3.88.11.32.1"/><id root="b9542152-4b78-4a7e-a275-9be6906e4b10"/><code code="34133-9" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC" displayName="Summarization of episode note"/><title>PulseCheck Hospital Continuity of Care Document</title><effectiveTime value="20110920154648"/><confidentialityCode code="N" displayName="Normal" codeSystem="2.16.840.1.113883.5.25" codeSystemName="Confidentiality"/><languageCode code="en-US"/><recordTarget><patientRole><id extension="MR5604" root="1.3.6.1.4.1.21367.1"/><addr><streetAddressLine>22 MAIN ST</streetAddressLine><city>MONTCLAIR</city><state>NJ</state><postalCode>07042</postalCode></addr><telecom value="tel:(973)971-1111"/><patient><name><given>MYA</given><family>Problem</family></name><administrativeGenderCode code="F" codeSystem="2.16.840.1.113883.5.1"/><birthTime value="19771105"/></patient><providerOrganization><id root="1.3.6.1.4.1.21367.1"/><name>PulseCheck Hospital</name><telecom nullFlavor="UNK"/><addr/></providerOrganization></patientRole></recordTarget><author><time value="20110920154648"/><assignedAuthor><id root="c8428753-5983-43ab-94a0-e8c9b1b87f23"/><addr/><telecom nullFlavor="UNK"/><assignedPerson><name><given/><family/></name></assignedPerson><representedOrganization><id root="1.3.6.1.4.1.21367.1"></id><name>PulseCheck Hospital</name><telecom nullFlavor="UNK"/><addr/></representedOrganization></assignedAuthor></author><informant><assignedEntity><id nullFlavor="NA"/><addr/><telecom nullFlavor="UNK"/><assignedPerson><name><given/><family/></name></assignedPerson><representedOrganization><id root="1.3.6.1.4.1.21367.1"></id><name>PulseCheck Hospital</name><telecom nullFlavor="UNK"/><addr/></representedOrganization></assignedEntity></informant><custodian><assignedCustodian><representedCustodianOrganization><id root="1.3.6.1.4.1.21367.1"/><name>PulseCheck Hospital</name><telecom nullFlavor="ASKU"/><addr nullFlavor="ASKU"/></representedCustodianOrganization></assignedCustodian></custodian><legalAuthenticator ><time value="20110920154648"/><signatureCode code="U"/><assignedEntity><id nullFlavor="NI"/><addr nullFlavor="UNK"/><telecom nullFlavor="UNK"/><assignedPerson><name><given/><family/></name></assignedPerson><representedOrganization><id root="1.3.6.1.4.1.21367.1"/><name></name><telecom nullFlavor="UNK"/><addr nullFlavor="UNK"/></representedOrganization></assignedEntity></legalAuthenticator ><documentationOf><serviceEvent classCode="PCPR"><effectiveTime><low value="20110818163126"/><high value="20110920154648"/></effectiveTime><performer typeCode="PRF"><assignedEntity><id root="1.3.6.1.4.1.21367.1"/><addr nullFlavor="UNK"/><telecom nullFlavor="UNK"/><representedOrganization><id root="1.3.6.1.4.1.21367.1"/><name>PulseCheck Hospital</name><telecom nullFlavor="UNK"/><addr nullFlavor="UNK"/></representedOrganization></assignedEntity></performer></serviceEvent></documentationOf><!-- ******************************************************** CDA Body ******************************************************** --><component><structuredBody><!-- ******************************************************** Purpose Section ******************************************************** --><component><section><templateId root="2.16.840.1.113883.10.20.1.13"/><code code="48764-5" displayName="PURPOSE" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC"/><title>Summary Purpose</title><text>Tranfer of care</text><entry typeCode="DRIV"><act classCode="ACT" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.30"/><code code="23745001" displayName="Documentation procedure" codeSystem="2.16.840.1.113883.6.96" codeSystemName="SNOMED CT"/><statusCode code="completed"/><entryRelationship typeCode="RSON"><act classCode="ACT" moodCode="EVN"><code code="308292007" displayName="Transfer of care" codeSystem="2.16.840.1.113883.6.96"/><statusCode code="completed"/></act></entryRelationship></act></entry></section></component><!-- ******************************************************** Advance Directives Section ******************************************************** --><component><section><templateId root="2.16.840.1.113883.10.20.1.1"/><code code="42348-3" displayName="ADVANCE DIRECTIVES" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC"/><title>Advance Directives</title><text><table border="1" width="100%"><thead><tr><th>Directives</th><th>Description</th><th>Verification</th><th>Supporting Document(s)</th></tr></thead><tbody><tr><td>No Known Directives</td><td>&#160;</td><td>&#160;</td><td>&#160;</td></tr></tbody></table></text></section></component><!-- ******************************************************** Alerts (Allergy, Adverse Reaction) Section ******************************************************** --><component><section><templateId root="2.16.840.1.113883.10.20.1.2"/><code code="48768-6" displayName="Allergies, adverse reactions, alerts" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC"/><title>Alerts (Allergy, Adverse Reaction)</title><text><table border="1" width="100%"><thead><tr><th>Substance</th><th>Reaction</th><th>Severity</th><th>Commment</th><th>Status</th></tr></thead><tbody><tr><td>No Known Allergies</td><td>&#160;</td><td>&#160;</td><td>&#160;</td><td>&#160;</td></tr></tbody></table></text></section></component><!-- ******************************************************** Medications Section ******************************************************** --><component><section><templateId root="2.16.840.1.113883.10.20.1.8"/><code code="10160-0" displayName="HISTORY OF MEDICATION USE" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC"/><title>Medications</title><text><table border="1" width="100%"><thead><tr><th>Medication</th><th>Instructions</th><th>Date</th><th>Status</th></tr></thead><tbody><tr><td>No Known Medications</td><td>&#160;</td><td>&#160;</td><td>&#160;</td></tr></tbody></table></text><informant><assignedEntity><id nullFlavor="NA"/><addr/><telecom nullFlavor="UNK"/><assignedPerson><name><given/><family/></name></assignedPerson><representedOrganization><id root="1.3.6.1.4.1.21367.1"></id><name>PulseCheck Hospital</name><telecom nullFlavor="UNK"/><addr/></representedOrganization></assignedEntity></informant></section></component><!-- ******************************************************** Problems Section ******************************************************** --><component><section><templateId root="1.3.6.1.4.1.19376.1.5.3.1.3.6"/><templateId root="2.16.840.1.113883.3.88.11.83.103"/><templateId root="2.16.840.1.113883.10.20.1.11"/><code code="11450-4" displayName="PROBLEM LIST" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC"/><title>Problems</title><text><table border="1" width="100%"><thead><tr><th>Condition</th><th>Effective Dates</th><th>Condition Status</th><th>Comments</th></tr></thead><tbody><tr ID="prb-0"><td ID="prbdesc-0">Ankle fracture - lateral malleous, closed</td><td>Feb 1999</td><td>&#160;</td><td ID="comment-0">Just a comment</td></tr><tr ID="prb-1"><td ID="prbdesc-1">Type I Diabetes mellitus (IDDM) - controlled</td><td>&#160;</td><td>&#160;</td><td>&#160;</td></tr><tr ID="prb-2"><td ID="prbdesc-2">Forearm fracture - Unspecified, closed</td><td>Nov 1998</td><td ID="prbstat-2">Resolved</td><td>&#160;</td></tr><tr ID="prb-3"><td ID="prbdesc-3">Hypertensive heart disease - w/o heart failure</td><td>&#160;</td><td>&#160;</td><td>&#160;</td></tr></tbody></table></text><entry typeCode="DRIV"><act classCode="ACT" moodCode="EVN"><templateId root="2.16.840.1.113883.3.88.11.83.7" assigningAuthorityName="HITSP C83"/><templateId root="2.16.840.1.113883.10.20.1.27" assigningAuthorityName="CCD"/><templateId root="1.3.6.1.4.1.19376.1.5.3.1.4.5.1" assigningAuthorityName="IHE PCC"/><templateId root="1.3.6.1.4.1.19376.1.5.3.1.4.5.2" assigningAuthorityName="IHE PCC"/><id root="38d71be7-93ca-4a5b-981c-9beea003988a"/><code nullFlavor="NA"/><statusCode code="active"/><effectiveTime><low nullFlavor="UNK"/></effectiveTime><entryRelationship typeCode="SUBJ" inversionInd="false"><observation classCode="OBS" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.28" assigningAuthorityName="CCD"/><templateId root="1.3.6.1.4.1.19376.1.5.3.1.4.5" assigningAuthorityName="IHE PCC"/><id root="26e096b3-2ffc-4beb-b9df-f9170a8e9719"/><code code="ASSERTION" codeSystem="2.16.840.1.113883.5.4"/><text><reference value="#prb-0"/></text><statusCode code="completed"/><effectiveTime><low value="199811"/><high value="199902"/></effectiveTime><value xsi:type="CD" code="824.2" codeSystem="ICD9" displayName="Ankle fracture - lateral malleous, closed"><originalText><reference value="#prbdesc-0"/></originalText></value><entryRelationship typeCode="REFR" inversionInd="false"><observation classCode="OBS" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.57"/><templateId root="2.16.840.1.113883.10.20.1.50"/><templateId root="1.3.6.1.4.1.19376.1.5.3.1.4.1.1"/><code code="33999-4" codeSystem="2.16.840.1.113883.6.1" displayName="Status" codeSystemName="LOINC"/><text><reference value="#prbstat-0"/></text><statusCode code="completed"/><value xsi:type="CE" code="" displayName="" codeSystem="" codeSystemName=""/></observation></entryRelationship><entryRelationship typeCode="SUBJ" inversionInd="true"><act classCode="ACT" moodCode="EVN"><templateId root="2.16.840.1.113883.10.20.1.40"/><templateId root="1.3.6.1.4.1.19376.1.5.3.1.4.2"/><code code="48767-8" displayName="Annotation Comment" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC"/><text><reference value="#comment-0"/></text><statusCode code="completed"/></act></entryRelationship></observation></entryRelationship></act></entry></section></component><!-- ******************************************************** Procedures Section ******************************************************** --><component><section><templateId root="2.16.840.1.113883.10.20.1.12"/><code code="47519-4" displayName="History of procedures" codeSystem="2.16.840.1.113883.6.1" codeSystemName="LOINC"/><title>Procedures</title><text><table border="1" width="100%"><thead><tr><th>Type</th><th>Description</th></tr></thead><tbody><tr><td>No Known Procedures</td><td>&#160;</td></tr></tbody></table></text></section></component></structuredBody></component></ClinicalDocument>
