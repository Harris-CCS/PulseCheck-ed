use strict;
use Test::More 'no_plan';
use Test::Exception;

use constant {
  'TEST_SITE' => 1,
  'TEST_ACCT' => 9999,
  'TEST_MEDREC' => 9999,
};

use_ok('IBEX::DB');
use_ok('IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Update');
use_ok('IBEX::WS::RESTAPI::Interfaces::XML::ADT');

my $DB = IBEX::DB->create();
my $xml_string = get_xml_string( TEST_ACCT(),TEST_MEDREC() );
clear_test_data('First','Last');

# create objects 
my $xml_object = IBEX::WS::RESTAPI::Interfaces::XML::ADT->new();
$xml_object->parse( $xml_string );
my $adt_object = IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Update->new( $xml_object );

diag('Test process_hl7 method');
ok( $adt_object->process_hl7(),"Method process_hl7()" );
my $hie_trigger = $adt_object->ibex_root() . "link\\pie\\link\\hiequeue\\outbound\\ccd\\hieadt\\1___9999___9999___Last___First___PID123456";
ok( -e $hie_trigger, "HIE Trigger file created" );
ok( -e $hie_trigger && unlink($hie_trigger), "HIE Trigger file deleted" );


# get tracking board hash of current key/values
sub get_tracking_board_patient {
  return $DB->select_row( "select top 1 * from ibex.dbo.pat where ibex > 20150000000000 and acctnum > ' ' and site = " . TEST_SITE() );
}

# get archive patient hash of current key/values
sub get_archive_patient {
  return $DB->select_row( "select top 1 * from ibex.dbo.hst where ibex > 20150000000000 and acctnum > ' ' and site = " . TEST_SITE() );
}

# clear test data in tables
sub clear_test_data {
  my ( $first, $last ) = @_;
  my $tmp = $DB->execute( "delete from ibex.dbo.adt where first = '$first' and last = '$last'" );
  my $tmp = $DB->execute( "delete from ibex.dbo.pat where fname = '$first' and lname = '$last'" );
  my $tmp = $DB->execute( "delete from ibex.dbo.hst where fname = '$first' and lname = '$last'" );

}

# xml test data string
sub get_xml_string {
  my $acctnum = shift;
  my $medrec  = shift;

my $xml =<<"EOH"; 
<?xml version="1.0" ?>
<Request Action='UPDATE_PATIENT_INFO' Timestamp='20160429095118+0500'>
<Guarantor>
<Guaranteer>
<Name>for</Name>
<Address>en</Address>
<HomePhone>tor</HomePhone>
<SSN>123456789</SSN>
<Employer/>
<EmployerAddress/>
<EmployerPhone/>
<Relation>b</Relation>
</Guaranteer>
</Guarantor>
<Allergies>
<Allergy>
<Comment/>
<EnteredDrugId>d00962</EnteredDrugId>
<EnteredName>Chlorzoxazone</EnteredName>
<EnteredParentId/>
<EnteredParentName/>
<ParentVendor/>
<ReactionName>SWELL</ReactionName>
<Severity>MODERATE</Severity>
<Vendor/>
<Action/>
</Allergy>
<Allergy>
<Comment/>
<EnteredDrugId>d03849</EnteredDrugId>
<EnteredName>Alendronate</EnteredName>
<EnteredParentId/>
<EnteredParentName/>
<ParentVendor/>
<ReactionName>RASH</ReactionName>
<Severity>MILD</Severity>
<Vendor/>
<Action/>
</Allergy>
<Allergy>
<Comment/>
<EnteredDrugId>d03205</EnteredDrugId>
<EnteredName>Recort Plus</EnteredName>
<EnteredParentId/>
<EnteredParentName/>
<ParentVendor/>
<ReactionName>HEADACHE</ReactionName>
<Severity>MILD</Severity>
<Vendor/>
<Action/>
</Allergy>
<Allergy>
<Comment/>
<EnteredDrugId>d01246</EnteredDrugId>
<EnteredName>Benzoyl Peroxide Wash</EnteredName>
<EnteredParentId/>
<EnteredParentName/>
<ParentVendor/>
<ReactionName>HEADACHE</ReactionName>
<Severity>s</Severity>
<Vendor/>
<Action/>
</Allergy>
<Allergy>
<Comment/>
<EnteredDrugId>d01246</EnteredDrugId>
<EnteredName>Benzoyl Peroxide Wash</EnteredName>
<EnteredParentId/>
<EnteredParentName/>
<ParentVendor/>
<ReactionName>SWELL</ReactionName>
<Severity>S</Severity>
<Vendor/>
<Action/>
</Allergy>
<Allergy>
<Comment/>
<EnteredDrugId>d03660</EnteredDrugId>
<EnteredName>Tri Vites with Fluoride and Iron</EnteredName>
<EnteredParentId/>
<EnteredParentName/>
<ParentVendor/>
<ReactionName>HEADACHE</ReactionName>
<Severity>SICK</Severity>
<Vendor/>
<Action/>
</Allergy>
</Allergies>
<CustomCodes>
<anycode1>AC1</anycode1>
<anycode2>AC2</anycode2>
<anycode3>AC3</anycode3>
<anycode4>AC4</anycode4>
<anycode5>AC5</anycode5>
<anycode6>AC6</anycode6>
<anycode7>AC7</anycode7>
<anycode8>AC8</anycode8>
<Anotes>Anote</Anotes>
<PastHistoryCode>PHC</PastHistoryCode>
<PastHistoryDescription>PHC Description</PastHistoryDescription>
<PastHistoryType>PHC Type</PastHistoryType>
<TransCode>TC</TransCode>
<WithDraw>N</WithDraw>
<CustomInsuranceId>CII</CustomInsuranceId>
</CustomCodes>
<Directives>
<TreatA08AsA04>1</TreatA08AsA04>j
</Directives>
<Identification>
<FirstName>First</FirstName>
<MiddleName>Middle</MiddleName>
<LastName>Last</LastName>
<SocialSecurityNumber>123456789</SocialSecurityNumber>
<Suffix>SR</Suffix>
<StreetAddress>9550 W Higgins Road</StreetAddress>
<StreetAddress2>Suite 1100</StreetAddress2>
<City>Rosemont</City>
<State>IL</State>
<ZipCode>60018</ZipCode>
<Gender>M</Gender>
<Height>6ft</Height>
<Weight>170</Weight>
<HomePhone>3121112222</HomePhone>
<WorkPhone>3121113333</WorkPhone>
<CountryCode>US</CountryCode>
<Language>EN</Language>
<PersonIdentifier>PID123456</PersonIdentifier>
<MaritalStatus>M</MaritalStatus>
<DateOfBirth>
<Year>1988</Year>
<Month>1</Month>
<Day>1</Day>
</DateOfBirth>
<Race>Caucasion</Race>
<Ethnicity>Spanish</Ethnicity>
<Religion>Catholic</Religion>
<AccountNumber>##ACCTNUM##</AccountNumber>
<MedicalRecordNumber>##MEDREC##</MedicalRecordNumber>
<Site>
<ID>1</ID>
</Site>
</Identification>
<Insurance>
<Insurer>
<PlanId>STANDARD</PlanId>
<CompanyName>MEDICARE</CompanyName>
<CompanyAddress>^^^^^</CompanyAddress>
<CompanyPhone/>
<GroupNumber/>
<PlanEffective/>
<PlanExpiration/>
<Authorization/>
<Name>CHALIFOUX^LINDA^A</Name>
<Relation>1</Relation>
<PolicyNumber>018401835A</PolicyNumber>
</Insurer>
</Insurance>
<Medications>
<Medication>
<Comment>MILD</Comment>
<Dose/>
<EnteredDrugId/>
<EnteredName>DA</EnteredName>
<LastTaken/>
<Unit>RASH</Unit>
<Route/>
<Schedule/>
<Vendor>d03849^Alendronate</Vendor>
</Medication>
<Medication>
<Comment>MILD</Comment>
<Dose/>
<EnteredDrugId/>
<EnteredName>DA</EnteredName>
<LastTaken/>
<Unit>RASH</Unit>
<Route/>
<Schedule/>
<Vendor>d03849^Alendronate</Vendor>
</Medication>
<Medication>
<Comment>MILD</Comment>
<Dose/>
<EnteredDrugId/>
<EnteredName>DA</EnteredName>
<LastTaken/>
<Unit>RASH</Unit>
<Route/>
<Schedule/>
<Vendor>d03849^Alendronate</Vendor>
</Medication>
</Medications>
<Merge>
<MergeMedicalRecord/>
<MergeAccountNumber/>
</Merge>
<Message>
<Type>ADT</Type>
<Event>A08</Event>
<Source>EDPC</Source>
<Facility>EDPC</Facility>
<VersionId>2.5.1</VersionId>
<ControlId/>
<Timestamp>20160429095118+0500</Timestamp>
</Message>
<NextOfKin>
<Relative>
<Name/>
<Address>235235</Address>
<HomePhone>Carter^Carl</HomePhone>
<WorkPhone/>
<Relation>M20141210g</Relation>
</Relative>
</NextOfKin>
<Visit>
<AdmitArea>AR</AdmitArea>
<AdmitCode>AC</AdmitCode>
<AdmitRoom>A123</AdmitRoom>
<AdmittingDoctor>
<IDNumber>38679</IDNumber>
<FamilyName>GOTKOWITZ</FamilyName>
<GivenName>CARRIE JEAN KAY</GivenName>
<Prefix/>
<Suffix/>
</AdmittingDoctor>
<AttendingDoctor>
<IDNumber>18705</IDNumber>
<FamilyName>USTRYSKI</FamilyName>
<GivenName>LAURA</GivenName>
</AttendingDoctor>
<Class/>
<Complaint>Cardiac Dysrhythmias</Complaint>
<ReferringDoctor>
<IDNumber>27214</IDNumber>
<FamilyName>BROOKS</FamilyName>
<GivenName>HARLEY C</GivenName>
</ReferringDoctor>
<Unit>U1</Unit>
<Paycode>paycode</Paycode>
<VisitNumber/>
</Visit>
<RawMessage>TVNIfF5+XCZ8RURQQ3xFRFBDfEVEUEN8fDIwMTQwNjA0MTAxMXx8QURUXkEwNHwyNDk2MzN8RHwy
LjUuMXwNRVZOfEEwNHwNUElEfHx8TTIwMTQxMjEwZ3wyMzUyMzV8Q2FydGVyMV5DYXJsXl58fDIw
MDIwOTE0fE18fHw5NTUwIFcgSGlnZ2lucyBSb2FkXl4gUm9zZW1vbnReIEleNjAwMTh8fHx8fHx8
MTQxNy9hMjAxNGd8fHx8fA1QRDF8fHxNMjAxNDEyMTBnfDIzNTIzNXxDYXJ0ZXJeQ2FybHx8MjAw
MjA5MTR8TXx8fDk1NTAgVyBIaWdnaW5zIFJvYWReXiBSb3NlbW9udF4gSUxeNjAwMTh8fHx8fHx8
MTQxNy9hMjAxNGd8fHx8fA1OSzF8fHxNMjAxNDEyMTBnfDIzNTIzNXxDYXJ0ZXJeQ2FybHx8MjAw
MjA5MTR8TXx8fDk1NTAgVyBIaWdnaW5zIFJvYWReXiBSb3NlbW9udF4gSUxeNjAwMTh8fHx8fHx8
MTQxNy9hMjAxNGd8fHx8fA1QVjF8fHxefHx8fDE4NzA1XlVTVFJZU0tJXkxBVVJBfDI3MjE0XkJS
T09LU15IQVJMRVkgQ3x8fHx8fHx8fDM4Njc5XkdPVEtPV0lUWl5DQVJSSUUgSkVBTiBLQVl8fHx8
DVBWMnx8fENhcmRpYWMgRHlzcmh5dGhtaWFzfA1EQjF8QXxCfENhcmRpYWMgRHlzcmh5dGhtaWFz
fA1PQlh8MXxGVHxDSDFQT15HRFR8fHx8fHx8fFANT0JYfDJ8RlR8Q0gxUE9eR0RUfHxDTElOSUNB
TCBISVNUT1JZOk1hbGUsIDUxIHllYXJzIG9sZCwgd2l0aCBzaG9ydG5lc3Mgb2YgYnJlYXRoLCB8
fHx8fHxQDU9CWHwzfEZUfENIMVBPXkdEVHx8ZmV2ZXIgYW5kIHRhY2h5Y2FyZGlhLnx8fHx8fFAN
QUwxfHxEQXxkMDA5NjJeQ2hsb3J6b3hhem9uZXxNT0RFUkFURXxTV0VMTHx8fHx8fHx8fHxQQVRJ
RU5UfA1BTDF8fERBfGQwMzg0OV5BbGVuZHJvbmF0ZXxNSUxEfFJBU0h8fHx8fHx8fHx8QUxHU1JD
MDEwMnwNQUwxfHxEQXxkMDMyMDVeUmVjb3J0IFBsdXN8TUlMRHxIRUFEQUNIRXx8fHx8fHx8fHxB
TEdTUkMwMTAyfA1BTDF8fERBfGQwMTI0Nl5CZW56b3lsIFBlcm94aWRlIFdhc2h8c3xIRUFEQUNI
RXx8fHx8fHx8fHxQQVJFTlR8DUFMMXx8REF8ZDAxMjQ2XkJlbnpveWwgUGVyb3hpZGUgV2FzaHxT
fFNXRUxMfHx8fHx8fHx8fFBBUkVOVHwNQUwxfHxEQXxkMDM2NjBeVHJpIFZpdGVzIHdpdGggRmx1
b3JpZGUgYW5kIElyb258U0lDS3xIRUFEQUNIRXx8fHx8fHx8fHxDQ0R8DURHMXx8REF8ZDAzNjYw
XlRyaSBWaXRlcyB3aXRoIEZsdW9yaWRlIGFuZCBJcm9ufFNJQ0t8SEVBREFDSEV8fHx8fHx8fHx8
Q0NEfA1EUkd8fERBfGQwMzY2MF5UcmkgVml0ZXMgd2l0aCBGbHVvcmlkZSBhbmQgSXJvbnxTSUNL
fEhFQURBQ0hFfHx8fHx8fHx8fENDRHwNUFIxfHxEQXxkMDM2NjBeVHJpIFZpdGVzIHdpdGggRmx1
b3JpZGUgYW5kIElyb258U0lDS3xIRUFEQUNIRXx8fHx8fHx8fHxDQ0R8DVJPTHwzfEZUfENIMVBP
XkdEVHx8ZmV2ZXIgYW5kIHRhY2h5Y2FyZGlhLnx8fHx8fFANR1QxfHNvbWV8dmFsdWVzfGZvcnxn
YXVyfGVufHRvcnxhfGJ8YnxifGJ8YnxifGJ8fHx8fA1JTjF8MXxTVEFOREFSRHw0fE1FRElDQVJF
fF5eXl5efHx8fHx8fHx8fDR8Q0hBTElGT1VYXkxJTkRBXkF8MXwxOTUxMTAyNXw1MSBJU0xBTkQg
VklFVyBQTF5CT1gjOTFeRE9SQ0hFU1RFUl5NQV4wMjEyNTAwMDBefHx8fHx8fHx8fHx8fHx8fHww
MTg0MDE4MzVBfHx8fHx8MTF8Rnx8NDYwMzYNSU4yfDF8U1RBTkRBUkR8NHxNRURJQ0FSRXxeXl5e
Xnx8fHx8fHx8fHw0fENIQUxJRk9VWF5MSU5EQV5BfDF8MTk1MTEwMjV8NTEgSVNMQU5EIFZJRVcg
UExeQk9YIzkxXkRPUkNIRVNURVJeTUFeMDIxMjUwMDAwXnx8fHx8fHx8fHx8fHx8fHx8MDE4NDAx
ODM1QXx8fHx8fDExfEZ8fDQ2MDM2DUlOM3wxfFNUQU5EQVJEfDR8TUVESUNBUkV8Xl5eXl58fHx8
fHx8fHx8NHxDSEFMSUZPVVheTElOREFeQXwxfDE5NTExMDI1fDUxIElTTEFORCBWSUVXIFBMXkJP
WCM5MV5ET1JDSEVTVEVSXk1BXjAyMTI1MDAwMF58fHx8fHx8fHx8fHx8fHx8fDAxODQwMTgzNUF8
fHx8fHwxMXxGfHw0NjAzNg1aMDF8fHx8fHx8fHx8DVowM3x8REF8ZDAzODQ5XkFsZW5kcm9uYXRl
fE1JTER8UkFTSHx8fHx8fHx8fHxBTEdTUkMwMTAyfA1aMDN8fERBfGQwMzg0OV5BbGVuZHJvbmF0
ZXxNSUxEfFJBU0h8fHx8fHx8fHx8QUxHU1JDMDEwMnwNWjAzfHxEQXxkMDM4NDleQWxlbmRyb25h
dGV8TUlMRHxSQVNIfHx8fHx8fHx8fEFMR1NSQzAxMDJ8DQ==</RawMessage>
</Request>
EOH

  $xml =~ s/\#\#ACCTNUM\#\#/$acctnum/ if ( defined $acctnum );
  $xml =~ s/\#\#MEDREC\#\#/$medrec/ if ( defined $medrec );
  $xml =~ s/\x0A//gm;
  $xml =~ s/\x0D//gm;

  return $xml;
}
