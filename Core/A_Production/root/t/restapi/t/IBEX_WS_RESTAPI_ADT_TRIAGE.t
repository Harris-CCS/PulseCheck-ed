use strict;
use Time::Local;
use Test::More 'no_plan';
use Test::Exception;

use constant {
  'TEST_SITE'   => 1,
  'TEST_ACCT'   => 9999,
  'TEST_MEDREC' => 9999,
  'TEST_ACCT_DEMOGRAPHICS' => 'ACCT987654321',
  'TRUE'        => 1,
  'FALSE'       => 0,
  'UNDERSCORE_FILE' => "%s%s_%s.txt",
  'INS_FILE_DIRECTORY'      => "%slink\\ins\\",
};

use_ok('IBEX::DB');
use_ok('IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Triage');
use_ok('IBEX::WS::RESTAPI::Interfaces::XML::ADT');

my $DB = IBEX::DB->create();
my $xml_string = get_xml_string( TEST_ACCT(),TEST_MEDREC() );
clear_test_data('First','Last');

# create objects 
my $xml_object = IBEX::WS::RESTAPI::Interfaces::XML::ADT->new();
$xml_object->parse( $xml_string );
my $adt_object = IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Triage->new( $xml_object );

diag('Test process_hl7 method');
ok( $adt_object->process_hl7(),"Method process_hl7()" );
my $hie_trigger = $adt_object->ibex_root() . "link\\pie\\link\\hiequeue\\outbound\\ccd\\hieadt\\1___9999___9999___Last___First___PID123456";
ok( -e $hie_trigger, "HIE Trigger file created" );
ok( -e $hie_trigger && unlink($hie_trigger), "HIE Trigger file deleted" );

diag('Test process_hl7 method history flag directive <DoNotProcessTriageMessageForArchivePatient>');
# create patient/xml data
my $archive_patient = get_archive_patient();
my $xml_string = get_xml_string( $archive_patient->{acctnum}, $archive_patient->{medrec}, { 'DoNotProcessTriageMessageForArchivePatient' => 1 } );

# create objects 
my $xml_object = IBEX::WS::RESTAPI::Interfaces::XML::ADT->new();
$xml_object->parse( $xml_string );
my $adt_object = IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Triage->new( $xml_object );
ok( $adt_object->process_hl7(),"Method process_hl7()" );
ok( get_message_code( $adt_object->logger()->message_id(), 'PM_23' ) eq 'PM_23', "History check directive <DoNotProcessTriageMessageForArchivePatient>");

my $xml_string = get_xml_string( $archive_patient->{acctnum}, $archive_patient->{medrec}, { 'DoNotProcessTriageMessageForArchivePatient' => 0 } );
$xml_object->parse( $xml_string );

diag('Test process_hl7 method verify property settings <current_patient_data> and <new_patient_data>');
my $adt_object = IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Triage->new( $xml_object );
ok( $adt_object->process_hl7(),"Method process_hl7()" );
ok( ref $adt_object->current_patient_data() eq 'HASH' && scalar(keys %{$adt_object->current_patient_data()}) > 1, "Property current_patient_data()" );
ok( ref $adt_object->new_patient_data() eq 'HASH' && scalar(keys %{$adt_object->new_patient_data()}) > 1, "Property new_patient_data()" );

# Check Tracking Board Race Demographics Update
# create 'pat' tracking board patient/xml data
diag("Test process_hl7 method, ensure race demographics get updated for 'pat' patients");
my $tracking_board_patient = get_tracking_board_patient();
$xml_string = get_xml_string( $tracking_board_patient->{acctnum}, $tracking_board_patient->{medrec} );

# create objects 
$xml_object = IBEX::WS::RESTAPI::Interfaces::XML::ADT->new();
$xml_object->parse( $xml_string );
$adt_object = IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Triage->new( $xml_object );

ok ($adt_object->is_on_tracking_board(), "Patient is on tracking board");

ok( $adt_object->process_hl7(),"Method process_hl7()" );
my $patient_id = $adt_object->ibex();
ok( check_demographics_update( $patient_id ), "Race demographics update for tracking board patient" );
clear_demographic_test_data( $patient_id );

# Check Triage Race Demographics Update
# create 'adt' triage patient/xml data
diag("Test process_hl7 method, ensure race demographics get updated in triage 'adt' table");
create_triage_patient( TEST_ACCT_DEMOGRAPHICS(), TEST_SITE() );
$xml_string = get_xml_string( TEST_ACCT_DEMOGRAPHICS() );

# create objects 
$xml_object = IBEX::WS::RESTAPI::Interfaces::XML::ADT->new();
$xml_object->parse( $xml_string );
$adt_object = IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Triage->new( $xml_object );

$patient_id = TEST_ACCT_DEMOGRAPHICS();

ok ($adt_object->is_in_triage(), "Patient is in triage");
ok( $adt_object->process_hl7(),"Method process_hl7()" );
ok( check_demographics_update( $patient_id ), "Race demographics update for triage patient" );
clear_demographic_test_data( $patient_id );
clear_triage_test_data( $patient_id );

diag('Test process_hl7 a04_time() and greet_time() property settings');
my $tb_patient = get_tracking_board_patient();
my $regtime = calc_regtime( $tb_patient->{ibex} );

my $xml_string = get_xml_string( $tb_patient->{acctnum}, $tb_patient->{medrec}, 
                                 { 'RegistrationDateTimeSource' => 'RegistrationTime', 
                                   'RegistrationTime' => $regtime } );
# create objects 
my $xml_object = IBEX::WS::RESTAPI::Interfaces::XML::ADT->new();
$xml_object->parse( $xml_string );

my $adt_object = IBEX::WS::RESTAPI::Interfaces::HL7::ADT::Triage->new( $xml_object );
ok( $adt_object->is_on_tracking_board(),"Method is_on_tracking_board()" );
ok( $adt_object->process_hl7(),"Method process_hl7()" );
ok( length($adt_object->a04_time()) > 2,"a04_time() property set" );
ok( $adt_object->greet_time(),"greet_time() property set" );

diag('Test tracking board update');
my $pat_info = get_triage_patient_info( $adt_object->ibex() );
ok( compare_hashes( $pat_info, $adt_object->new_patient_data() ),"Tracking board table patient updated");

diag('Test LIB06::time_to_reg()');
ok( ! get_message_code( $adt_object->logger()->message_id(), 'PE_61' ), "LIB06::time_to_reg() call successful ");

diag('Test Update Insurance');
my $file_directory = sprintf( INS_FILE_DIRECTORY(), $adt_object->ibex_root() );
my $us_file = sprintf( UNDERSCORE_FILE(), $file_directory, $adt_object->site(), $adt_object->xml()->account_number() ); 
ok( $adt_object->update_insurance(), "Update patient insurance ");
ok( -e $us_file, "Patients insurance file created");

diag('Test Update Follow up Doctors');
ok( $adt_object->update_followup_doctors(), "Update patient followup doctors");

sub compare_hashes {
  my ( $pat_info, $new_info ) = @_;

  for my $key ( keys %{$pat_info} ) {
    unless( exists $pat_info->{ $key } && ( $pat_info->{ $key } eq $new_info->{ $key } ) ) {
      return 0;
    } 
  }
  return 1;
}

# clear out adt test patient data
sub clear_triage_test_data {
  my $patient_id = shift;
  unless( ok( $DB->execute( "DELETE FROM adt WHERE acctnum = '$patient_id'" ), 'Deleted test patient from adt table' ) ){
    diag($DB->error->text); 
  }
}

# check if race demographics get updated correctly
sub check_demographics_update {
  my $patient_id = shift;

  my $result = $DB->select_row( "SELECT count(*) AS count FROM ibex.dbo.demographics WHERE ibex = '$patient_id' AND id IN ('C','B')" );
  my $update_count = $result->{ 'count' };

  if($update_count == 2){
    return TRUE();
  }
  else{
    return FALSE();
  }
}

sub create_triage_patient {

  my ( $account_number, $site ) = @_;
  ## Finding all of the columns in adt so I don't need to manually set them
  my $adt_info;
  while (my $res = $DB->select_rows('select COLUMN_NAME, DATA_TYPE from INFORMATION_SCHEMA.COLUMNS where TABLE_NAME = ? and IS_NULLABLE = ? ', 'adt', 'NO')) {
    $adt_info->{$res->{'COLUMN_NAME'}} = $res->{'DATA_TYPE'} =~ /int/ ? 0 : ''; 
  }

  ## set the columns used for identifying the patient
  $adt_info->{'acctnum'} = $account_number;
  $adt_info->{'site'} = $site;
  unless(ok($DB->execute('insert into adt (' . (join ',', keys %{$adt_info}) . ') Values(' . (join ',', ('?') x values %{$adt_info}) . ')', values %{$adt_info}), 'Added patient to adt table')) {
    diag($DB->error->text); 
  }
}

# clear demographic test data
sub clear_demographic_test_data {
  my $ibex = shift;
  unless( ok( $DB->execute( "DELETE FROM demographics WHERE id IN ('B','C') AND ibex = '$ibex'" ), 'Deleted test data from demographics table' ) ){
    diag($DB->error->text); 
  }
}


# get message code from pie_info_log
sub get_message_code {
  my ( $message_id, $code ) = @_;
  return $DB->select_row( "select message_code from touchpoint.dbo.pie_info_log where message_id = $message_id AND message_code = '$code' " )->{'message_code'};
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

# get archive patient hash of current key/values
sub get_triage_patient_info {
  my $ibex = shift;
  return $DB->select_row( "select * from ibex.dbo.pat where ibex = " . $ibex );
}

sub calc_regtime {
  my $ibex = shift;
  my $year_mon_day = substr($ibex,0,8);
  return $year_mon_day . "000000";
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
  my $directives = shift; # hash ref

my $xml =<<"EOH"; 
<?xml version="1.0" ?>
<Request Action='TRIAGE' Timestamp='20160429095118+0500'>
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
<DoNotProcessTriageMessageForArchivePatient>##DoNotProcessTriageMessageForArchivePatient##</DoNotProcessTriageMessageForArchivePatient>
<RegistrationDateTimeSource>##RegistrationDateTimeSource##</RegistrationDateTimeSource>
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
<RegistrationTime>##RegistrationTime##</RegistrationTime>
<Races>
<Race><Code>C</Code><Description>White</Description><CodeSystem></CodeSystem></Race>
<Race><Code>B</Code><Description>Black</Description><CodeSystem></CodeSystem></Race>
</Races>
<Ethnicity>SP</Ethnicity>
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

  if ( ref $directives eq 'HASH' ) {
    for my $key ( keys %{$directives} ) {
     $xml =~ s/\#\#$key\#\#/$directives->{ $key }/;
    }
  }

  $xml =~ s/\x0A//gm;
  $xml =~ s/\x0D//gm;

  return $xml;
}
