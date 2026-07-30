use strict;
use Test::More 'no_plan';
use Test::Exception;

use constant {
  'TEST_SITE' => 1,
};

use_ok('IBEX::DB');
use_ok('IBEX::WS::RESTAPI::Interfaces::HL7::ADT');
use_ok('IBEX::WS::RESTAPI::Interfaces::XML::ADT');

my $DB = IBEX::DB->create();
my $tb_patient = get_tracking_board_patient();
my $xml_string = get_xml_string( $tb_patient->{acctnum}, $tb_patient->{medrec} );

# create objects 
my $xml_object = IBEX::WS::RESTAPI::Interfaces::XML::ADT->new();
$xml_object->parse( $xml_string );
my $adt_object = IBEX::WS::RESTAPI::Interfaces::HL7::ADT->new( $xml_object );

diag('Test history');
ok( defined $adt_object->history(),"Method history()" );
ok( defined $adt_object->add_past_history_to_chart(),"Method add_past_history_to_chart()" );

diag('Test HSF Session Id Link');
ok( defined $adt_object->create_hsf_session_id_link(),"Method create_hsf_session_id_link()" );
ok( $adt_object->create_hsf_session_id_link() =~ /javascript/ig, "Method create_hsf_session_id_link() contains JavaScript" );

diag('Test patient address');
clear_test_data( $tb_patient->{acctnum}, $tb_patient->{medrec}, TEST_SITE() );
ok( $adt_object->update_patient_address(),"Method update_patient_address() new insert" );
ok( $adt_object->update_patient_address(),"Method update_patient_address() update" );

diag('Test create HIE trigger');
ok( $adt_object->create_hie_triage_trigger(),"Method create_hie_triage_trigger()" );
my $hie_trigger = $adt_object->ibex_root() . "link\\pie\\link\\hiequeue\\outbound\\ccd\\hieadt\\1___" . $tb_patient->{medrec} . "___" . $tb_patient->{acctnum} . "___Last___First___PID123456";
ok( -e $hie_trigger && unlink($hie_trigger), "HIE Trigger file deleted" );

diag('Test site property');
ok( $adt_object->site( $xml_object->site() ) =~ /\d+/ , "Property site()" );

diag('Test middle_name property');
ok( $adt_object->middle_name() =~ /\S/, "Property middle_name()" );

diag('Test site_settings property');
ok( ref $adt_object->site_settings( TEST_SITE() ) eq 'HASH' && scalar(keys %{$adt_object->site_settings()}) > 1 , "Property site_settings" );

diag('Test ibex_root property');
ok( -d $adt_object->ibex_root(), "Property ibex_root" );

isa_ok( $adt_object, 'IBEX::WS::RESTAPI::Interfaces::HL7' );
isa_ok( $adt_object, 'IBEX::WS::RESTAPI::Interfaces::HL7::ADT' );
isa_ok( $xml_object, 'IBEX::WS::RESTAPI::Interfaces::XML' );
isa_ok( $xml_object, 'IBEX::WS::RESTAPI::Interfaces::XML::ADT' );

ok( $adt_object->xml( $xml_object ) && ref $adt_object->xml() eq 'IBEX::WS::RESTAPI::Interfaces::XML::ADT', 'xml() property set via new()');
ok( $adt_object->does_patient_exist(), "Property does_patient_exist()");
ok( $adt_object->patient_state() eq 'trackingboard', "Property patient_state()" );
ok( $adt_object->is_on_tracking_board(), "Property is_on_tracking_board() " );
ok( $adt_object->ibex(), "Property ibex() " );

# create patient/xml data
my $archive_patient = get_archive_patient();
my $xml_string = get_xml_string( $archive_patient->{acctnum}, $archive_patient->{medrec} );

# create objects 
my $xml_object = IBEX::WS::RESTAPI::Interfaces::XML::ADT->new();
$xml_object->parse( $xml_string );
my $adt_object = IBEX::WS::RESTAPI::Interfaces::HL7::ADT->new( $xml_object );

ok( ref $adt_object->xml( $xml_object ) eq ref $xml_object, 'xml() property set');
ok( $adt_object->does_patient_exist(), "Property does_patient_exist()");
ok( $adt_object->patient_state() eq 'archive', "Property patient_state()" );
ok( $adt_object->is_in_archive(), "Property is_in_archive() " );
ok( $adt_object->ibex(), "Property ibex() " );

ok( -d $adt_object->ibex_root(), "Property ibex_root() set to " . $adt_object->ibex_root() );

diag('Test patient data lookup acctnum');
ok( $adt_object->set_patient_data( 'ibex.dbo.hst', 'acctnum', $adt_object->xml()->account_number() ), "Setter set_patient_data() - acctnum: " . $adt_object->xml()->account_number() );
ok( ref $adt_object->current_patient_data() eq 'HASH' && scalar(keys %{$adt_object->current_patient_data()}) > 1, "Property current_patient_data()" );
ok( ref $adt_object->new_patient_data() eq 'HASH' && scalar(keys %{$adt_object->new_patient_data()}) > 1, "Property new_patient_data()" );

diag('Test patient data lookup medrec');
ok( $adt_object->set_patient_data( 'ibex.dbo.hst', 'medrec', $adt_object->xml()->medical_record_number() ), "Setter set_patient_data() - medrec: " . $adt_object->xml()->medical_record_number() );
ok( ref $adt_object->current_patient_data() eq 'HASH' && scalar(keys %{$adt_object->current_patient_data()}) > 1, "Property current_patient_data()" );
ok( ref $adt_object->new_patient_data() eq 'HASH' && scalar(keys %{$adt_object->new_patient_data()}) > 1, "Property new_patient_data()" );

diag('Test patient data lookup ibex');
ok( $adt_object->set_patient_data( 'ibex.dbo.hst', 'ibex', $adt_object->ibex() ), "Setter set_patient_data() - ibex: " . $adt_object->ibex() );
ok( ref $adt_object->current_patient_data() eq 'HASH' && scalar(keys %{$adt_object->current_patient_data()}) > 1, "Property current_patient_data()" );
ok( ref $adt_object->new_patient_data() eq 'HASH' && scalar(keys %{$adt_object->new_patient_data()}) > 1, "Property new_patient_data()" );

diag('Test site_settings property');
ok( ref $adt_object->site_settings(1) eq 'HASH' && scalar(keys %{$adt_object->site_settings()}) > 1 , "Property site_settings" );

diag('Test map xml to local property and XML class property method');
my $column_list = join( ',' , $adt_object->ADT_COLUMNS() );
ok( ref $adt_object->build_sql( $column_list, {} ) eq 'HASH', "Method build_sql()");

diag('Test patient demographics update');
ok( $adt_object->update_patient_demographics(), "update_patient_demographics()");
clear_demographic_test_data( $adt_object->ibex() );

if ( tb_multi() > 1 ) {
  # duplicate patient test create patient/xml data
  my $xml_string = get_xml_string( '','' );

  # create objects 
  my $xml_object = IBEX::WS::RESTAPI::Interfaces::XML::ADT->new();
  $xml_object->parse( $xml_string );
  my $adt_object = IBEX::WS::RESTAPI::Interfaces::HL7::ADT->new( $xml_object );

  ok( ref $adt_object->xml( $xml_object ) eq ref $xml_object, 'xml() property set');
  ok( $adt_object->does_patient_exist(), "Property does_patient_exist()");
  ok( $adt_object->multiple_patients(), "Property multiple_patients()");
  ok( $adt_object->patient_state() eq 'trackingboard', "Property patient_state set to trackingboard");
}

# clear demographic test data
sub clear_demographic_test_data {
  my $ibex = shift;
  $DB->execute( "DELETE FROM ibex.dbo.demographics WHERE id IN ('B','C') AND ibex = '$ibex'" );
  return;
}


# clear test data
sub clear_test_data {
  my ( $acct, $medrec, $site ) = @_;
  return $DB->execute( "delete from ibex.dbo.adr where medrec = '$medrec' and site = $site");
}

# get tracking board hash of current key/values
sub get_tracking_board_patient {
    return $DB->select_row( "select top 1 * from ibex.dbo.pat where ibex > 20100000000000 and acctnum > ' ' and site = " . TEST_SITE() . 
  " and ibex NOT IN ( select ibex from ibex.dbo.hst ) and acctnum NOT IN ( select acctnum from ibex.dbo.hst) order by ibex desc");
}

# get archive patient hash of current key/values
sub get_archive_patient {
  return $DB->select_row( "select top 1 * from ibex.dbo.hst where ibex > 20150000000000 and acctnum > ' ' and site = " . TEST_SITE() );
}

# get tracking board count
sub tb_multi {
  return $DB->select_row( "select count(*) as count from ibex.dbo.pat where fname='First' and lname='Last' and dob=19880101 and gender = 'M' and site=1 " )->{count};
}

# xml test data string
sub get_xml_string {
  my $acctnum = shift;
  my $medrec  = shift;

my $xml =<<"EOH"; 
<?xml version="1.0" ?>
<Request Action='TRIAGE' Timestamp='20160429095118+0500' HSFSessionId='12345' 
SourcePort='5555' SourceHost='ross-intdev' SourceNameSpace='PICIS'>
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
<anycode9>AC9</anycode9>
<anycode10>AC10</anycode10>
<anycode11>AC11</anycode11>
<anycode12>AC12</anycode12>
<anycode13>AC13</anycode13>
<anycode14>AC14</anycode14>
<anycode15>AC15</anycode15>
<anycode16>AC16</anycode16>
<anycode17>AC17</anycode17>
<anycode18>AC18</anycode18>
<anycode19>AC19</anycode19>
<anycode20>AC20</anycode20>
<Anotes>Anote</Anotes>
<PastHistory>
  <History>
   <Code>PHC</Code>
   <Description>PHCDescription</Description>
   <Type>PHCType</Type>
  </History>
  <History>
   <Code>ABC</Code>
   <Description>ABCDescription</Description>
   <Type>ABCType</Type>
  </History>
</PastHistory>
<TransCode>TC</TransCode>
<WithDraw>N</WithDraw>
<CustomInsuranceId>CII</CustomInsuranceId>
</CustomCodes>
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
<County>Cook</County>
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
<Races>
<Race><Code>C</Code><Description>White</Description><CodeSystem></CodeSystem></Race>
<Race><Code>B</Code><Description>Black</Description><CodeSystem></CodeSystem></Race>
</Races>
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
<Event>A04</Event>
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
