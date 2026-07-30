#!/usr/bin/perl
use strict;

use Test::More tests => 5;

use Test::Exception;
use File::Temp qw/ tempfile :mktemp/;

# Add link\pie\modules and ibex\root\t to program
use lib '..\..\..\root\t';
use lib '..\..\..\root';

use IBEX::DB; 
use IBEX::Patient;

use XML::Simple;
use XML::Writer;
use TestMethods;
use TransferTool::Constants qw(:all);

use_ok('TransferTool::Trigger::MedicationServices');

my $medsvc;

lives_ok {
  $medsvc = TransferTool::Trigger::MedicationServices->new();
}
'Constructor - No Arguments';
isa_ok( $medsvc, 'TransferTool::Trigger::MedicationServices' );

# Create XML
my $xml;
my $writer = XML::Writer->new( OUTPUT => \$xml, UNSAFE => 1 );
$writer->xmlDecl('ISO-8859-1');

my $valid_xml = $medsvc->_add_data( $writer, get_arguments_hashref( valid_xml() ) );

is( $valid_xml, 1, 'Checking Return Status of _add_data with valid_xml' );

my $invalid_xml = $medsvc->_add_data( $writer, get_arguments_hashref( invalid_xml() ) );

is( $invalid_xml, 0, 'Checking Return Status of _add_data with invalid_xml' );


sub invalid_xml {

  return <<INVALID;
<flowsheet>
	<entry num="10">
		<timestamp>20130415102745</timestamp>
		<user npi="" first="Shirley" hospid="" num="5699" last="Corpus Rn" medical_license="" init="SCOR">Corpus Rn, Shirley</user>
		<entry_timestamp>20130415102717</entry_timestamp>
INVALID

}

sub valid_xml {

      return <<VALID;

<?xml version="1.0" encoding="UTF-8"?>
<Trigger ID="9999" Timestamp="2014-03-18T14:54:18-05:00" Site="1" Type="MEDICATION_SERVICES_IMAGE">
  <DrugDB>
    <Name>FDB</Name>
  </DrugDB>
  <Patient>
    <AccountNumber>111111</AccountNumber>
    <IBEX>22222222222222</IBEX>
    <EMPI />
    <MedicalRecordNumber>33333</MedicalRecordNumber>
  </Patient>
  <Data>
    <medication_services>
      <medication_service>
      </medication_service>
    </medication_services>
  </Data>
</Trigger>

VALID

}

sub get_arguments_hashref {

    my $xml = shift;

     return {
          'entry' => $xml,
          'message_id' => '2129570',
          'patient' => bless( {
                                'ibex' => '20130410111158',
                                '_params' => {
                                               'idb' => bless( {
                                                                 'sth' => undef,
                                                                 'db' => bless( {}, 'DBI::db' ),
                                                                 'err_num' => \0,
                                                                 'err_text' => \''
                                                               }, 'IBEX::DB' )
                                             },
                                '_fields' => {
                                               'vsresp' => '50',
                                               'deptdate' => '201304101111',
                                               'complaint' => 'Chills',
                                               'ord14' => '0',
                                               'ord12' => '1',
                                               'fname' => 'Jenni',
                                               'ethnicity' => '',
                                               'ord34' => undef,
                                               'ord23' => '2',
                                               'ord10' => '',
                                               'dtranscode' => '',
                                               'suffix' => '',
                                               'cmt3' => '',
                                               'ord47' => '',
                                               'prevcbstatus' => '',
                                               'vssys' => '130',
                                               'ord45' => '',
                                               'erx_med_hst_consent' => 'N',
                                               'carebridge' => undef,
                                               'present_prob_2' => undef,
                                               'ord35' => undef,
                                               'lname' => 'Aller',
                                               'admitcode' => '',
                                               'ord43' => '',
                                               'readmit' => 'Y',
                                               'follow' => '',
                                               'cmt_class_2' => undef,
                                               'medrec' => '78931159',
                                               'ward' => 'ADMIT',
                                               'mname' => 'D',
                                               'exitcode' => 'CATH',
                                               'rcopia' => undef,
                                               'ord56' => 'O',
                                               'ord5' => 'C',
                                               'admdoc' => '',
                                               'ord1' => '',
                                               'adr_zip' => '60018',
                                               'admitarea' => '',
                                               'cmt1' => '',
                                               'ord30' => 'O',
                                               'db_results_failure' => undef,
                                               'readytogo' => 'Y',
                                               'present_prob_4' => undef,
                                               'ord27' => '',
                                               'ord18' => '',
                                               'height' => '99.00',
                                               'tstatus' => '22',
                                               'doctor' => 141,
                                               'resident_seen' => undef,
                                               'ord37' => undef,
                                               'roomtimer' => 1365610318,
                                               'present_prob_1' => undef,
                                               'naalert' => '',
                                               'medrecon_needed' => 'Y',
                                               'flag' => '',
                                               'anycode4' => '',
                                               'ccd_confirmation' => 'POM',
                                               'broselow' => '',
                                               'paycode' => '',
                                               'vstemp' => '100',
                                               'ord16' => 'F',
                                               'doctor_seen' => undef,
                                               'ord50' => '',
                                               'present_prob_5' => undef,
                                               'ord32' => 'Y',
                                               'ord25' => '',
                                               'weight' => '101.00',
                                               'ord4' => '',
                                               'ord52' => '',
                                               'ord11' => '0',
                                               'triagenurse' => 0,
                                               'admitroom' => '',
                                               'ptrack' => '',
                                               'zip' => '60018',
                                               'ord49' => '',
                                               'greet_time' => '201304101111',
                                               'facilitycoder' => 0,
                                               'dispo' => 1387464789,
                                               'dept' => 'ED',
                                               'rntimer' => 1376327591,
                                               'withdraw' => 'N',
                                               'anycode3' => '',
                                               'regperson' => 0,
                                               'city' => 'Rosemont',
                                               'person' => 'PID1312205878',
                                               'ssn' => '',
                                               'eun' => 'ET',
                                               'addr1' => '123 Main St',
                                               'ord40' => undef,
                                               'ttranscode' => 'WALK',
                                               'ord9' => '',
                                               'diagnosis' => '',
                                               'phone' => '',
                                               'vspain' => '2',
                                               'prevcbreason' => '',
                                               'ord29' => '',
                                               'ord48' => '',
                                               'acuity' => '',
                                               'anycode1' => '',
                                               'acctnum' => '6544791',
                                               'ord0' => '',
                                               'ord44' => 'YYYY',
                                               'extender' => 0,
                                               'ord2' => '',
                                               'rcopia_drug_history' => undef,
                                               'vspulse' => '40',
                                               'exittype' => 'ADM',
                                               'profeecoder' => 0,
                                               'ord42' => 'Z',
                                               'race' => '',
                                               'ord24' => 'Y',
                                               'rntimerusr' => 921,
                                               'rntimerset' => '60',
                                               'anycode8' => '',
                                               'ord19' => 'P',
                                               'last_visit' => 19,
                                               'ord20' => '',
                                               'admid' => '',
                                               'ord46' => '',
                                               'attdoc' => '',
                                               'vsuser' => 921,
                                               'vsdia' => '90',
                                               'ord38' => undef,
                                               'present_prob_3' => undef,
                                               'ord7' => '',
                                               'cmt_class_3' => undef,
                                               'concode' => '',
                                               'w_phone' => '773-123-9876',
                                               'vsdate' => '201305241321',
                                               'bmi' => '103.04',
                                               'refdoc' => '',
                                               'anycode6' => '',
                                               'attid' => '',
                                               'addr2' => '',
                                               'gender' => 'F',
                                               'ord17' => 'A',
                                               'ord31' => '',
                                               'cmt2' => '',
                                               'ibex' => '20130410111158',
                                               'ord13' => '4',
                                               'language' => 'CMB',
                                               'ord36' => undef,
                                               'carebridge_doc_change' => 'Y',
                                               'cmt_class_1' => undef,
                                               'ord54' => '',
                                               'unit' => '',
                                               'primarynurse' => 19869,
                                               'site' => '1',
                                               'ord6' => 'X',
                                               'ord39' => undef,
                                               'scribe' => 921,
                                               'ord22' => '',
                                               'ord28' => '',
                                               'drextender' => 0,
                                               'firstdoctor' => 141,
                                               'ward2' => '',
                                               'ord55' => '',
                                               'ord26' => '',
                                               'cbreason' => '',
                                               'bed' => '',
                                               'bilstatus' => '',
                                               'anycode5' => '',
                                               'state' => 'Il',
                                               'drextender_seen' => undef,
                                               'h_phone' => '847-720-2200',
                                               'refid' => '',
                                               'ord33' => '',
                                               'ord53' => '',
                                               'insurance' => undef,
                                               'dob' => '19971125',
                                               'vso2' => '2 on Oxygen',
                                               'anycode7' => '',
                                               'resident' => 0,
                                               'ord21' => '',
                                               'chargenurse' => 0,
                                               'admitday' => '3',
                                               'anycode2' => '',
                                               'cms' => '1',
                                               'id_image' => '',
                                               'bilstatusnotes' => '',
                                               'age' => '15',
                                               'ord8' => 'E',
                                               'survey' => '',
                                               'ord3' => '',
                                               'scribe_status' => 'E',
                                               'ageunits' => 'Y',
                                               'ord15' => '0',
                                               'ord41' => undef,
                                               'pharmacy' => '161731',
                                               'bilstatusnotes2' => '',
                                               'ord51' => '',
                                               'comment' => undef,
                                               'bilstatus2' => ''
                                             }
                              }, 'IBEX::Patient' ),
          'trigger_id' => '2129570',
          'pulsecheck_trigger' => 'C:\\IBEX\\link\\pie\\link\\triggers\\013_medication_services_image\\20130410111158.xml'
        };

}

