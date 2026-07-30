use strict;

use IBEX::DB;

use constant TRIGGER_DB_COLUMNS =>
    [ 'status', 'ibex',
      'site', 'interface_type',
      'event_action', 'event_type',
      'complete_trigger', 'mime_type',
      'event_user', 'tped_message_id'
    ];

my $db = IBEX::DB->allocate();

my $insert = sprintf(
	"INSERT INTO ibex.dbo.interface_events (%s) VALUES (%s)",
	join( ',', @{ TRIGGER_DB_COLUMNS() } ),
	join(',', (('?') x @{ TRIGGER_DB_COLUMNS() }))
);

#QUEUED,20180723113014,1,MEDSERVICES,MANUAL,MEDICATION_SERVICES

my $args = {
	'status' => 'QUEUED',
	'ibex' => '20991231245959',
	'site' => 1,
	'interface_type' => 'MEDSERVICES',
	'event_action' => 'MANUAL',
	'event_type' => 'MEDICATION_SERVICES',
	'mime_type' => 'text/xml',
	'event_user' => 0,
	'tped_message_id' => 999999,
	'complete_trigger' =>
		'<Trigger ID="999999" Timestamp="2018-08-02T13:59:24-07:00" Site="1" Type="MEDICATION_SERVICES_HL7"><DrugDB><Name>MEDISPAN</Name></DrugDB>
		<Patient><AccountNumber>PC-ACCT</AccountNumber><IBEX>20991231245959</IBEX><EMPI></EMPI><MedicalRecordNumber>PC_MRN</MedicalRecordNumber></Patient><Data><medication_services><medication_service id="866989" is_inactive=""><name>Amitriptyline HCl</name>
		<entry_timestamp>20180802133543</entry_timestamp>
		<entry_user first="Pulsecheck" num="2" ordonly="N" last="Support" init="PICS" medical_license="" npi="" hospid="7496" Second_ID="" dea="" type="A">Support, Pulsecheck</entry_user>
		<entry_user_first>Pulsecheck</entry_user_first>
		<entry_user_num>2</entry_user_num>
		<entry_user_ordonly>N</entry_user_ordonly>
		<entry_user_last>Support</entry_user_last>
		<entry_user_init>PICS</entry_user_init>
		<entry_user_medical_license></entry_user_medical_license>
		<entry_user_npi></entry_user_npi>
		<entry_user_hospid>7496</entry_user_hospid>
		<entry_user_Second_ID></entry_user_Second_ID>
		<entry_user_dea></entry_user_dea>
		<entry_user_type>A</entry_user_type>
		<order_for_user first="James" num="64" ordonly="N" last="Nelson, MD" init="JN1" medical_license="" npi="" hospid="000764" Second_ID="" dea="" type="D">Nelson, MD, James</order_for_user>
		<order_for_user_first>James</order_for_user_first>
		<order_for_user_num>64</order_for_user_num>
		<order_for_user_ordonly>N</order_for_user_ordonly>
		<order_for_user_last>Nelson, MD</order_for_user_last>
		<order_for_user_init>JN1</order_for_user_init>
		<order_for_user_medical_license></order_for_user_medical_license>
		<order_for_user_npi></order_for_user_npi>
		<order_for_user_hospid>000764</order_for_user_hospid>
		<order_for_user_Second_ID></order_for_user_Second_ID>
		<order_for_user_dea></order_for_user_dea>
		<order_for_user_type>D</order_for_user_type>
		<order_number></order_number>
		<med_status>Given</med_status>
		<ack_user first="" num="" ordonly="" last="" init="" medical_license="" npi="" hospid="" Second_ID="" dea="" type=""></ack_user>
		<ack_user_first></ack_user_first>
		<ack_user_num></ack_user_num>
		<ack_user_ordonly></ack_user_ordonly>
		<ack_user_last></ack_user_last>
		<ack_user_init></ack_user_init>
		<ack_user_medical_license></ack_user_medical_license>
		<ack_user_npi></ack_user_npi>
		<ack_user_hospid></ack_user_hospid>
		<ack_user_Second_ID></ack_user_Second_ID>
		<ack_user_dea></ack_user_dea>
		<ack_user_type></ack_user_type>
		<ack_date></ack_date>
		<ack_sysdate></ack_sysdate>
		<hold_user first="" num="" ordonly="" last="" init="" medical_license="" npi="" hospid="" Second_ID="" dea="" type=""></hold_user>
		<hold_user_first></hold_user_first>
		<hold_user_num></hold_user_num>
		<hold_user_ordonly></hold_user_ordonly>
		<hold_user_last></hold_user_last>
		<hold_user_init></hold_user_init>
		<hold_user_medical_license></hold_user_medical_license>
		<hold_user_npi></hold_user_npi>
		<hold_user_hospid></hold_user_hospid>
		<hold_user_Second_ID></hold_user_Second_ID>
		<hold_user_dea></hold_user_dea>
		<hold_user_type></hold_user_type>
		<hold_date></hold_date>
		<hold_sysdate></hold_sysdate>
		<unhold_user first="" num="" ordonly="" last="" init="" medical_license="" npi="" hospid="" Second_ID="" dea="" type=""></unhold_user>
		<unhold_user_first></unhold_user_first>
		<unhold_user_num></unhold_user_num>
		<unhold_user_ordonly></unhold_user_ordonly>
		<unhold_user_last></unhold_user_last>
		<unhold_user_init></unhold_user_init>
		<unhold_user_medical_license></unhold_user_medical_license>
		<unhold_user_npi></unhold_user_npi>
		<unhold_user_hospid></unhold_user_hospid>
		<unhold_user_Second_ID></unhold_user_Second_ID>
		<unhold_user_dea></unhold_user_dea>
		<unhold_user_type></unhold_user_type>
		<unhold_date></unhold_date>
		<unhold_sysdate></unhold_sysdate>
		<give_user first="Pulsecheck" num="2" ordonly="N" last="Support" init="PICS" medical_license="" npi="" hospid="7496" Second_ID="" dea="" type="A">Support, Pulsecheck</give_user>
		<give_user_first>Pulsecheck</give_user_first>
		<give_user_num>2</give_user_num>
		<give_user_ordonly>N</give_user_ordonly>
		<give_user_last>Support</give_user_last>
		<give_user_init>PICS</give_user_init>
		<give_user_medical_license></give_user_medical_license>
		<give_user_npi></give_user_npi>
		<give_user_hospid>7496</give_user_hospid>
		<give_user_Second_ID></give_user_Second_ID>
		<give_user_dea></give_user_dea>
		<give_user_type>A</give_user_type>
		<give_date>201808021359</give_date>
		<give_sysdate>20180802135923</give_sysdate>
		<discontinue_user first="" num="" ordonly="" last="" init="" medical_license="" npi="" hospid="" Second_ID="" dea="" type=""></discontinue_user>
		<discontinue_user_first></discontinue_user_first>
		<discontinue_user_num></discontinue_user_num>
		<discontinue_user_ordonly></discontinue_user_ordonly>
		<discontinue_user_last></discontinue_user_last>
		<discontinue_user_init></discontinue_user_init>
		<discontinue_user_medical_license></discontinue_user_medical_license>
		<discontinue_user_npi></discontinue_user_npi>
		<discontinue_user_hospid></discontinue_user_hospid>
		<discontinue_user_Second_ID></discontinue_user_Second_ID>
		<discontinue_user_dea></discontinue_user_dea>
		<discontinue_user_type></discontinue_user_type>
		<discontinue_date></discontinue_date>
		<discontinue_sysdate></discontinue_sysdate>
		<discontinued_user first="" num="" ordonly="" last="" init="" medical_license="" npi="" hospid="" Second_ID="" dea="" type=""></discontinued_user>
		<discontinued_user_first></discontinued_user_first>
		<discontinued_user_num></discontinued_user_num>
		<discontinued_user_ordonly></discontinued_user_ordonly>
		<discontinued_user_last></discontinued_user_last>
		<discontinued_user_init></discontinued_user_init>
		<discontinued_user_medical_license></discontinued_user_medical_license>
		<discontinued_user_npi></discontinued_user_npi>
		<discontinued_user_hospid></discontinued_user_hospid>
		<discontinued_user_Second_ID></discontinued_user_Second_ID>
		<discontinued_user_dea></discontinued_user_dea>
		<discontinued_user_type></discontinued_user_type>
		<discontinued_date></discontinued_date>
		<discontinued_sysdate></discontinued_sysdate>
		<actions count="0"></actions>
		<dosage>10 mg</dosage>
		<dose>10</dose>
		<unit>MG</unit>
		<route>PO</route>
		<time></time>
		<repeat></repeat>
		<notes></notes>
		<rate></rate>
		<rate_unit></rate_unit>
		<schedule code=""></schedule>
		<type>M</type>
		<product_code></product_code>
		<procedure_code></procedure_code>
		<indication></indication>
		<indication_description></indication_description>
		<route_description>by mouth</route_description>
		<time_description></time_description>
		<unit_description>MG</unit_description>
		<component id="29"><name>Amitriptyline HCl (AMITRIPTYLINE HYDROCHLORIDE 10 MG / FD&amp;C BLUE #1 ALUMINUM LAKE) : 10 MG Tablet : Oral</name>
		<dosage>*</dosage>
		<dose>*</dose>
		<dose_form>Tablet</dose_form>
		<dose_form_code>TABS</dose_form_code>
		<unit></unit>
		<ndc>1127</ndc>
		<drug_cat id="764505">ANTIDEPRESSANTS</drug_cat>
		<drug_subcat id="764033">Tricyclic agents</drug_subcat>
		<active_ingredient_id>10407</active_ingredient_id>
		<frmcode></frmcode>
		<formulation_id>58-20-00-10-10-03-05</formulation_id>
		<unit_description></unit_description>
		<product_code>3362</product_code>
		<procedure_code>3021</procedure_code>
		<service></service>
		<type>D</type>
		</component>
		<formularies><formulary code="i">inpatient</formulary>
		<formulary code="o">outpatient</formulary>
		<formulary code="m">machine</formulary>
		</formularies>
		</medication_service>
		</medication_services></Data></Trigger>',
};

my @vals;
map { push(@vals,$args->{$_}) } @{ TRIGGER_DB_COLUMNS() } ;
my $result = $db->execute( $insert, @vals );

if ( $db->error() ) {
	return sprintf(
	  ERROR_LOG_MESSAGE_SQL_ERROR(),
	  $insert, join( ',', @vals ), $db->error()
	);
}
else {
	print "It worked!\n";
}