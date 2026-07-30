use strict;

## Package: IBEX::OrgOptions::Admin
##
## Purpose: Administer changes to org.opts
##
## Methods: new
##          build_dropdown
##          build_multi_dropdown
##          save_options
##          set_option
##          _check_valid_opt
##
## Tests: OrgOptions_Admin.t
package IBEX::OrgOptions::Admin;
use base 'IBEX::OrgOptions';
use IBEX::DB;
use IBEX::Constants;
use IBEX::Escape;

use constant {
  OPT_YES   => { 'value' => IBEX::OrgOptions::YES,   'description' => 'Yes' },
  OPT_NO    => { 'value' => IBEX::OrgOptions::NO,    'description' => 'No' },
  OPT_ADMIN => { 'value' => IBEX::OrgOptions::ADMIN, 'description' => 'Admin' },
  OPT_MASK  => { 'value' => IBEX::OrgOptions::MASK,  'description' => 'All except last 4' },

  OPT_PRESENT    => { 'value' => IBEX::OrgOptions::PRESENT,    'description' => 'Present' },
  OPT_ABSENT     => { 'value' => IBEX::OrgOptions::ABSENT,     'description' => 'Absent' },
  OPT_REQUIRED   => { 'value' => IBEX::OrgOptions::REQUIRED,   'description' => 'Required' },
  OPT_DEFAULT_ON => { 'value' => IBEX::OrgOptions::DEFAULT_ON, 'description' => 'Default On' },
  OPT_READ_ONLY  => { 'value' => IBEX::OrgOptions::READ_ONLY,  'description' => 'Read Only' },
  OPT_OPTIONAL   => { 'value' => IBEX::OrgOptions::OPTIONAL,   'description' => 'Optional' },

  OPT_DOCTOR => { 'value' => IBEX::OrgOptions::DOCTOR, 'description' => 'Doctor' },
  OPT_NURSE  => { 'value' => IBEX::OrgOptions::NURSE,  'description' => 'Nurse' },
  OPT_BOTH   => { 'value' => IBEX::OrgOptions::BOTH,   'description' => 'Both' },

  OPT_EXCEL         => { 'value' => IBEX::OrgOptions::EXCEL,         'description' => 'Microsoft Excel' },
  OPT_CSV           => { 'value' => IBEX::OrgOptions::CSV,           'description' => 'Comma Separated' },
  OPT_TAB_DELIMITED => { 'value' => IBEX::OrgOptions::TAB_DELIMITED, 'description' => 'Tab Delimited'},

  OPT_TOP_RIGHT     => { 'value' => IBEX::OrgOptions::TOP_RIGHT,     'description' => 'Top' },
  OPT_BOTTOM_CENTER => { 'value' => IBEX::OrgOptions::BOTTOM_CENTER, 'description' => 'Bottom' },

  OPT_SORT_BY_DATE => { 'value' => IBEX::OrgOptions::SORT_BY_DATE, 'description' => 'By Date' },
  OPT_SORT_BY_NAME => { 'value' => IBEX::OrgOptions::SORT_BY_NAME, 'description' => 'By Name' },

  OPT_INTERNAL => { 'value' => IBEX::OrgOptions::INTERNAL, 'description' => 'Internal' },
  OPT_EXTERNAL => { 'value' => IBEX::OrgOptions::EXTERNAL, 'description' => 'External' },

  OPT_BYPASS       => { 'value' => IBEX::OrgOptions::BYPASS,       'description' => 'Bypass' },
  OPT_FIRST_LEVEL  => { 'value' => IBEX::OrgOptions::FIRST_LEVEL,  'description' => 'Level 1' },
  OPT_SECOND_LEVEL => { 'value' => IBEX::OrgOptions::SECOND_LEVEL, 'description' => 'Level 2' },
  OPT_THIRD_LEVEL  => { 'value' => IBEX::OrgOptions::THIRD_LEVEL,  'description' => 'Level 3' },
  OPT_FOURTH_LEVEL  => { 'value' => IBEX::OrgOptions::FOURTH_LEVEL,  'description' => 'Level 4' },

  OPT_COST         => { 'value' => IBEX::OrgOptions::COST,         'description' => 'Cost' },
  OPT_SERVICE_CODE => { 'value' => IBEX::OrgOptions::SERVICE_CODE, 'description' => 'Code' },

  OPT_MEDREC    => { 'value' => IBEX::OrgOptions::MEDREC,    'description' => 'Medrec' },
  OPT_PERSON_ID => { 'value' => IBEX::OrgOptions::PERSON_ID, 'description' => 'Person ID' },

  OPT_ASSESSMENTS => { 'value' => IBEX::OrgOptions::ASSESSMENTS, 'description' => 'Assessments' },
  OPT_PROCEDURES  => { 'value' => IBEX::OrgOptions::PROCEDURES,  'description' => 'Procedures' },

  OPT_PATIENT_RULES    => { 'value' => IBEX::OrgOptions::PATIENT_RULES, 'description' => 'Patient Rules' },
  OPT_DEPARTMENT_RULES => { 'value' => IBEX::OrgOptions::DEPARTMENT_RULES, 'description' => 'Department Rules' },

  OPT_MEDITECH => { 'value' => IBEX::OrgOptions::MEDITECH, 'description' => 'Meditech' },

  OPT_ADT_INTERFACE => { 'value' => IBEX::OrgOptions::ADT_INTERFACE, 'description' => 'ADT Only' },
  OPT_PULSECHECK    => { 'value' => IBEX::OrgOptions::PULSECHECK,    'description' => 'ADT Preferred' },

  OPT_DEBUG => { 'value' => IBEX::OrgOptions::DEBUG, 'description' => 'Debug' },

  OPT_PAYCODE => { 'value' => IBEX::OrgOptions::PAYCODE, 'description' => 'Paycode' },
  OPT_ZIPCODE => { 'value' => IBEX::OrgOptions::ZIPCODE, 'description' => 'Zipcode' },
  OPT_NONE    => { 'value' => IBEX::OrgOptions::NONE,    'description' => 'None' },

  OPT_ADDITIONAL => { 'value' => IBEX::OrgOptions::ADDITIONAL_DX, 'description' => 'Additional' },

  OPT_ATTENDING_DOC         => { 'value' => IBEX::OrgOptions::ATTENDING_DOC,         'description' => 'Attending Doctor' },
  OPT_PRIMARY_NURSE         => { 'value' => IBEX::OrgOptions::PRIMARY_NURSE,         'description' => 'Primary Nurse' },
  OPT_ATTENDING_AND_PRIMARY => { 'value' => IBEX::OrgOptions::ATTENDING_AND_PRIMARY, 'description' => 'Attending Doctor and Primary Nurse' },
  OPT_ALL_DOCTORS           => { 'value' => IBEX::OrgOptions::ALL_DOCTORS,           'description' => 'All Assigned Doctors' },
  OPT_ALL_NURSES            => { 'value' => IBEX::OrgOptions::ALL_NURSES,            'description' => 'All Assigned Nurses' },
  OPT_ALL_STAFF             => { 'value' => IBEX::OrgOptions::ALL_STAFF,             'description' => 'All Assigned Staff' },

  OPT_PATIENT_AND_DRUG => { 'value' => IBEX::OrgOptions::PATIENT_AND_DRUG, 'description' => 'Patient & Drug' },
  OPT_DRUG_ONLY        => { 'value' => IBEX::OrgOptions::DRUG_ONLY,        'description' => 'Drug Only' },

  OPT_NAME => { 'value' => IBEX::OrgOptions::NAME, 'description' => 'Name' },
  OPT_DATE => { 'value' => IBEX::OrgOptions::DATE, 'description' => 'Date' },

  OPT_MULTUM_NUM => { 'value' => IBEX::OrgOptions::MULTUM_NUM, 'description' => 'Formulation' },
  OPT_DNUM       => { 'value' => IBEX::OrgOptions::DNUM,       'description' => 'Active Ingredient(s)' },

  OPT_LYNX_MALE   => { 'value' => IBEX::OrgOptions::LYNX_MALE,   'description' => 'Male' },
  OPT_LYNX_FEMALE => { 'value' => IBEX::OrgOptions::LYNX_FEMALE, 'description' => 'Female' },

  OPT_VARIABLE_FONT => { 'value' => IBEX::OrgOptions::VARIABLE_FONT, 'description' => 'Variable' },
  OPT_FIXED_FONT    => { 'value' => IBEX::OrgOptions::FIXED_FONT,    'description' => 'Fixed' },

  OPT_HOSTA_MAD_SCIENTIST => { 'value' => IBEX::OrgOptions::HOSTA_MAD_SCIENTIST, 'description' => 'B-hosta/Mad Scientist' },
  OPT_PATIENT_CARE_PS     => { 'value' => IBEX::OrgOptions::PATIENT_CARE_PS,     'description' => 'C-Patient Care (ps)' },
  OPT_MEDQUEST_PS         => { 'value' => IBEX::OrgOptions::MEDQUEST_PS,         'description' => 'D-MedQuest (ps)' },
  OPT_EPIC                => { 'value' => IBEX::OrgOptions::EPIC,                'description' => 'E-Epic' },
  OPT_MEDQUEST            => { 'value' => IBEX::OrgOptions::MEDQUEST,            'description' => 'F-MedQuest' },
  OPT_CALLIBRA            => { 'value' => IBEX::OrgOptions::CALLIBRA,            'description' => 'G-Callibra' },
  OPT_MICROMEDEX          => { 'value' => IBEX::OrgOptions::MICROMEDEX,          'description' => 'H-Micromedex' },
  OPT_EXITWRITER          => { 'value' => IBEX::OrgOptions::EXITWRITER,          'description' => 'I-ExitWriter' },
  OPT_EXITWRITER_PS       => { 'value' => IBEX::OrgOptions::EXITWRITER_PS,       'description' => 'J-ExitWriter (ps)' },
  OPT_DCI_OFF             => { 'value' => IBEX::OrgOptions::DCI_OFF,             'description' => 'Off' },

  OPT_OFF => { 'value' => IBEX::OrgOptions::OFF, 'description' => 'Off' },
  OPT_ON  => { 'value' => IBEX::OrgOptions::ON, 'description' => 'On' },

  OPT_ZERO  => {'value' => 0, 'description' => 0 },
  OPT_ONE   => {'value' => 1, 'description' => 1 },
  OPT_TWO   => {'value' => 2, 'description' => 2 },
  OPT_THREE => {'value' => 3, 'description' => 3 },
  OPT_FOUR  => {'value' => 4, 'description' => 4 },
  OPT_FIVE  => {'value' => 5, 'description' => 5 },
  OPT_SIX   => {'value' => 6, 'description' => 6 },
  OPT_SEVEN => {'value' => 7, 'description' => 7 },
  OPT_EIGHT => {'value' => 8, 'description' => 8 },
  OPT_NINE  => {'value' => 9, 'description' => 9 },

  OPT_CUSTOM         => {'value' => IBEX::OrgOptions::CUSTOM,         'description' => 'Custom'},
  OPT_CORE           => {'value' => IBEX::OrgOptions::CORE,           'description' => 'Core Only'},
  OPT_CORE_INTERFACE => {'value' => IBEX::OrgOptions::CORE_INTERFACE, 'description' => 'Core with Interface'},

  OPT_TRUE  => {'value' => IBEX::OrgOptions::TRUE,  'description' => 'True'},
  OPT_FALSE => {'value' => IBEX::OrgOptions::FALSE, 'description' => 'False'},

  OPT_POINT_ADDITION => { 'value' => IBEX::OrgOptions::POINT_ADDITION, 'description' => 'Point-based' },
  OPT_HIGHEST_INTERVENTIONAL_LEVEL => { 'value' => IBEX::OrgOptions::HIGHEST_INTERVENTIONAL_LEVEL, 'description' => 'Highest Intervention Level' },
  OPT_DOSING_DECISION_SUPPORT => { 'value' => IBEX::OrgOptions::DOSING_DECISION_SUPPORT, 'description' => 'Dosing Decision Support' },
  OPT_DDS_DEBUG => { 'value' => IBEX::OrgOptions::DDS_DEBUG, 'description' => 'Dosing Decision Support Debug' },
  OPT_DRC_ALL => {'value' => IBEX::OrgOptions::CHECK_ALL, 'description' => 'All Orders' },
  OPT_DRC_PED => {'value' => IBEX::OrgOptions::CHECK_PEDIATRIC, 'description' => 'Pediatric Orders'},
  OPT_DRC_MAN => {'value' => IBEX::OrgOptions::CHECK_MANUALLY, 'description' => 'Manual Only'},
  OPT_DRC_OFF => {'value' => IBEX::OrgOptions::CHECK_OFF, 'description' => 'Off'},

  OPT_PROB_LIST_ALL     => {'value' => IBEX::OrgOptions::ALL_PROBLEMS, 'description' => 'All Problems' },
  OPT_PROB_LIST_CONFIRM => {'value' => IBEX::OrgOptions::CONFIRMED_PROBLEMS, 'description' => 'Confirmed Only' },

  OPT_AUTO_CONFIRM   => {'value' => IBEX::OrgOptions::AUTO_CONFIRM(),   'description' => 'Confirmed'},
  OPT_AUTO_UNCONFIRM => {'value' => IBEX::OrgOptions::AUTO_UNCONFIRM(), 'description' => 'Unconfirmed'},
  OPT_KEEP_CONFIRM   => {'value' => IBEX::OrgOptions::KEEP_CONFIRM(),   'description' => 'Last Known Status'},

  OPT_TIMESTAMP_NEVER =>          {'value' => IBEX::OrgOptions::TIMESTAMP_NEVER, 'description' => 'Never'},
  OPT_TIMESTAMP_SIGNATURE_ONLY => {'value' => IBEX::OrgOptions::TIMESTAMP_SIGNATURE_ONLY, 'description' => 'Signature Only'},
  OPT_TIMESTAMP_ALWAYS =>         {'value' => IBEX::OrgOptions::TIMESTAMP_ALWAYS, 'description' => 'Always'},

  OPT_PRINT_PROC_CPT  => { 'value' => IBEX::OrgOptions::PRINT_PROC_CPT, 'description' => 'Outbound CPTs' },     # Outbound CPT procedure
  OPT_PRINT_PROC_DOC  => { 'value' => IBEX::OrgOptions::PRINT_PROC_DOC, 'description' => 'Physician Procedures' },  # Doctor's procedure
  OPT_PRINT_PROC_BOTH => { 'value' => IBEX::OrgOptions::PRINT_PROC_BOTH, 'description' => 'Both' },    # Both

  OPT_BIO_AUTH         => { 'value' => IBEX::OrgOptions::BIO_AUTH,         'description' => 'Biometrics' },
  OPT_BIO_AND_PWD_AUTH => { 'value' => IBEX::OrgOptions::BIO_AND_PWD_AUTH, 'description' => 'Biometrics and Password' },
  OPT_BIO_OR_PWD_AUTH  => { 'value' => IBEX::OrgOptions::BIO_OR_PWD_AUTH,  'description' => 'Biometrics or Password' },
  OPT_PWD_AUTH         => { 'value' => IBEX::OrgOptions::PWD_AUTH,         'description' => 'Password' },

  OPT_PICK_LIST => { 'value' => IBEX::OrgOptions::PICK_LIST,   'description' => 'Pick List' },
  OPT_KEY_IN    => { 'value' => IBEX::OrgOptions::KEY_IN, 'description' => 'Key In' },

  OPT_ICD9    => { 'value' => IBEX::OrgOptions::ICD9, 'description' => 'ICD-9' },
  OPT_ICD10_TRANS    => { 'value' => IBEX::OrgOptions::ICD10_TRANSITION, 'description' => 'ICD-10 Transition' },
  OPT_ICD10    => { 'value' => IBEX::OrgOptions::ICD10, 'description' => 'ICD-10' },
  OPT_ICD_NONE => { 'value' => IBEX::OrgOptions::ICD_NONE, 'description' => 'None' },

  OPT_ACTION_ORDER  => { 'value' => IBEX::OrgOptions::MED_SVC_AUTH_ACTION_ORDER, 'description' => 'Order' },
  OPT_ACTION_HOLD   => { 'value' => IBEX::OrgOptions::MED_SVC_AUTH_ACTION_HOLD, 'description' => 'Hold/Unhold' },
  OPT_ACTION_CANCEL => { 'value' => IBEX::OrgOptions::MED_SVC_AUTH_ACTION_CANCEL, 'description' => 'Cancel' },
  OPT_ACTION_DELETE => { 'value' => IBEX::OrgOptions::MED_SVC_AUTH_ACTION_DELETE, 'description' => 'Delete' },
  OPT_ACTION_GIVE   => { 'value' => IBEX::OrgOptions::MED_SVC_AUTH_ACTION_GIVE, 'description' => 'Give' },
  OPT_ACTION_COSIGN => { 'value' => IBEX::OrgOptions::MED_SVC_AUTH_ACTION_COSIGN, 'description' => 'Co-sign' },
  OPT_ACTION_DISCONTINUE => { 'value' => IBEX::OrgOptions::MED_SVC_AUTH_ACTION_DISCONTINUE, 'description' => 'Discontinue/Discontinued' },

  OPT_ENTERED_DRUG      => { 'value' => IBEX::OrgOptions::ENTERED_DRUG, 'description' => "Drug" },
  OPT_ENTERED_COMPONENT => { 'value' => IBEX::OrgOptions::ENTERED_COMPONENT, 'description' => "Component" },

  OPT_MED_ID_ONLY       => { 'value' => IBEX::OrgOptions::MED_IDS_ONLY, 'description' => "Med ID's Only" },
  OPT_ALG_ID_ONLY       => { 'value' => IBEX::OrgOptions::ALG_IDS_ONLY, 'description' => "Alg ID's Only" },
  OPT_ALL_IDS           => { 'value' => IBEX::OrgOptions::ALL_IDS,      'description' => "All ID's" },

  OPT_VS_NUMERIC => { 'value' => IBEX::OrgOptions::NUMERIC_ONLY, 'description' => 'Numeric Only' },
  OPT_VS_ANY     => { 'value' => IBEX::OrgOptions::ANY, 'description' => 'All' },

  OPT_TEMP_FAHRENHEIT => { 'value' => IBEX::OrgOptions::FAHRENHEIT(), 'description' => 'F' },
  OPT_TEMP_CELSIUS    => { 'value' => IBEX::OrgOptions::CELSIUS(),    'description' => 'C' },

  OPT_ERX_HX        => { 'value' => IBEX::OrgOptions::ERX_HX(),    'description' => 'H' },
  OPT_ERX_ORDER     => { 'value' => IBEX::OrgOptions::ERX_ORDER(), 'description' => 'O' },
  OPT_ERX_BOTH      => { 'value' => IBEX::OrgOptions::ERX_BOTH(),  'description' => 'Y' },

  OPT_SCANNER_DRIVER_WIA   => { 'value' => IBEX::OrgOptions::SCANNER_DRIVER_WIA(),   'description' => 'WIA'   },
  OPT_SCANNER_DRIVER_TWAIN => { 'value' => IBEX::OrgOptions::SCANNER_DRIVER_TWAIN(), 'description' => 'TWAIN' },

  OPT_SCAN_CONVERT_DPI_LOW => { 'value' => IBEX::OrgOptions::SCAN_CONVERT_DPI_LOW(), 'description' =>  '75' }, # Resolution in dpi (dots per inch)
  OPT_SCAN_CONVERT_DPI_MED => { 'value' => IBEX::OrgOptions::SCAN_CONVERT_DPI_MED(), 'description' => '150' },
  OPT_SCAN_CONVERT_DPI_HI  => { 'value' => IBEX::OrgOptions::SCAN_CONVERT_DPI_HI(),  'description' => '300' },

  OPT_DRUG_DB_MULTUM => { 'value' => IBEX::OrgOptions::MULTUM(), 'description' => 'Multum' },
  OPT_DRUG_DB_FDB    => { 'value' => IBEX::OrgOptions::FDB(),    'description' => 'FDB' },
  OPT_DRUG_DB_CAN_FDB => { 'value' => IBEX::OrgOptions::CAN_FDB(), 'description' => 'Canadian FDB' },

  OPT_TRIGGER_TEXT   => { 'value' => IBEX::OrgOptions::TRIGGER_TEXT(),   'description' => 'Text (Custom)' },
  OPT_TRIGGER_XML    => { 'value' => IBEX::OrgOptions::TRIGGER_XML(),    'description' => 'XML (HSF)' },
  OPT_TRIGGER_DB     => { 'value' => IBEX::OrgOptions::TRIGGER_DB(),    'description' => 'Database (HSF)' },
  OPT_TRIGGER_BOTH   => { 'value' => IBEX::OrgOptions::TRIGGER_BOTH(),   'description' => 'Both' },

  OPT_TRIGGER_MED_SVC_HL7   => { 'value' => IBEX::OrgOptions::TRIGGER_MED_SVC_HL7,   'description' => 'Database HL7' },
  OPT_TRIGGER_MED_SVC_IMAGE => { 'value' => IBEX::OrgOptions::TRIGGER_MED_SVC_IMAGE, 'description' => 'Database Image' },
  OPT_TRIGGER_MED_SVC_BOTH  => { 'value' => IBEX::OrgOptions::TRIGGER_MED_SVC_BOTH,  'description' => 'Both' },
  OPT_TRIGGER_MED_SVC_NONE  => { 'value' => IBEX::OrgOptions::TRIGGER_MED_SVC_NONE,  'description' => 'None'  },

  OPT_KG_POUND => { 'value' => IBEX::OrgOptions::KG_POUND, 'description' => 'Kilograms and Pounds' },
  OPT_KG       => { 'value' => IBEX::OrgOptions::KG,       'description' => 'Kilograms' },

  OPT_IE_EDGE    => { 'value' => IBEX::OrgOptions::IE_EDGE,    'description' => 'Edge mode' },
  OPT_IE_DEFAULT => { 'value' => IBEX::OrgOptions::IE_DEFAULT, 'description' => 'IE default' },
  OPT_IE_QUIRKS  => { 'value' => IBEX::OrgOptions::IE_QUIRKS,  'description' => 'Quirks mode' },
  
  OPT_LYNX       => { 'value' => IBEX::OrgOptions::LYNX,    'description' => 'Lynx' },
  OPT_I_AND_I    => { 'value' => IBEX::OrgOptions::I_AND_I, 'description' => 'Injections and Infusions' },

  OPT_TRIGGER_VITALS_MOST_RECENT => { 'value' => IBEX::OrgOptions::TRIGGER_VITALS_MOST_RECENT, 'description' => 'Most Recent Only' },
  OPT_TRIGGER_VITALS_ALL         => { 'value' => IBEX::OrgOptions::TRIGGER_VITALS_ALL,         'description' => 'All' },

  OPT_INSIGHT_NO_PATNAME_MRN => { 'value' => IBEX::OrgOptions::INSIGHT_NO_PATNAME_MRN, 'description' => 'Do NOT include patient name and MRN' },
  OPT_INSIGHT_PATNAME_MRN    => { 'value' => IBEX::OrgOptions::INSIGHT_PATNAME_MRN,    'description' => 'Include patient name and MRN' },
  OPT_INSIGHT_PATNAME_ONLY   => { 'value' => IBEX::OrgOptions::INSIGHT_PATNAME_ONLY,   'description' => 'Include patient name' },
  OPT_INSIGHT_MRN_ONLY       => { 'value' => IBEX::OrgOptions::INSIGHT_MRN_ONLY,       'description' => 'Include patient MRN' },

};

use constant VALID_OPTS => {
  IBEX::OrgOptions::MED_SVC_DOSE()             => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::MED_SVC_STRENGTH()         => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::CB_SHOW_EXT_DEBUG          => [ OPT_TRUE, OPT_FALSE ],
  IBEX::OrgOptions::CB_HIDE_UNMAP_DIAGS        => [ OPT_TRUE, OPT_FALSE ],
  IBEX::OrgOptions::CB_HIDE_UNMAP_PROMPT       => [ OPT_TRUE, OPT_FALSE ],
  IBEX::OrgOptions::CAREBRIDGE()               => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::INSTRUCTION_RECEIPT()      => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::ANONYMOUS_LOGIN()          => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::SIGNATURE_PIN()            => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::COMPLEX_PASSWORD()         => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::ADV_ADM_MD_CHART()         => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::ADV_ADM_RN_CHART()         => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::ADV_ADM_RISK_CHART()       => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::ADV_ADM_TRACKING()         => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::FAX_CHART_ON_DISPO()       => [ OPT_DOCTOR, OPT_NURSE, OPT_BOTH ],
  IBEX::OrgOptions::RPT_EXTRACT_FORMAT()       => [ OPT_EXCEL, OPT_TAB_DELIMITED, OPT_CSV ],
  IBEX::OrgOptions::LDAP_AUTHENTICATION()      => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::PS_HEADER_LOC()            => [ OPT_TOP_RIGHT, OPT_BOTTOM_CENTER ],
  IBEX::OrgOptions::PRINT_LOGO()               => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::GREETER_PAGE_SORT()        => [ OPT_OFF, OPT_SORT_BY_DATE, OPT_SORT_BY_NAME ],
  IBEX::OrgOptions::PS_BARCODE()               => [ OPT_NO,   OPT_YES ],
  IBEX::OrgOptions::AMBULANCE_PAGE()           => [ OPT_NO,   OPT_YES ],
  IBEX::OrgOptions::MOBILE()                   => [ OPT_NO,   OPT_YES ],
  IBEX::OrgOptions::SUPPRESS_INDENT()          => [ OPT_NO,   OPT_YES ],
  IBEX::OrgOptions::LABEL_BARCODES()           => [ OPT_NO,   OPT_YES ],
  IBEX::OrgOptions::TEXT_INF_REMOVE_ED()       => [ OPT_NO,   OPT_YES ],
  IBEX::OrgOptions::TEXT_INF_BUTTON()          => [ OPT_NO,   OPT_YES ],
  IBEX::OrgOptions::TEXT_INF_SIGN()            => [ OPT_NO,   OPT_YES ],
  IBEX::OrgOptions::LYNX_GENDER()              => [ OPT_LYNX_MALE, OPT_LYNX_FEMALE ],
  IBEX::OrgOptions::INLINE_CHARGING()          => [ OPT_NO,   OPT_YES ],
  IBEX::OrgOptions::DCI_VENDOR()               => [
                                                    OPT_DCI_OFF,         OPT_HOSTA_MAD_SCIENTIST,
                                                    OPT_PATIENT_CARE_PS, OPT_MEDQUEST_PS,
                                                    OPT_EPIC,            OPT_MEDQUEST,
                                                    OPT_CALLIBRA,        OPT_MICROMEDEX,
                                                    OPT_EXITWRITER,      OPT_EXITWRITER_PS
                                                  ],
  IBEX::OrgOptions::DCI_FONT                   => [ OPT_VARIABLE_FONT, OPT_FIXED_FONT ],
  IBEX::OrgOptions::PRINT_TRIAGE_ORD()         => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::BILLING_INTERFACE()        => [ OPT_INTERNAL, OPT_EXTERNAL ],
  IBEX::OrgOptions::CHG_INF_REMOVE_ED()        => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::CHG_INF_BUTTON()           => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::CHG_INF_ARCHIVE_CHT()      => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::CHIEF_CMPL_FINAL_DX()      => [ OPT_ADDITIONAL, OPT_NONE ],
  IBEX::OrgOptions::CHG_INF_ORDERS()           => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::ED_STATES()                => [ OPT_BYPASS, OPT_FIRST_LEVEL, OPT_SECOND_LEVEL, OPT_THIRD_LEVEL, OPT_FOURTH_LEVEL ],
  IBEX::OrgOptions::BIL_INF_REMOVE_ED()        => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::BIL_INF_BUTTON()           => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::CCOW_AVAIL_DEBUG()         => [ OPT_NO, OPT_YES, OPT_DEBUG ],
  IBEX::OrgOptions::FINAL_DX_WITH_DCI()        => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::PRINT_QUEUE()              => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::USE_VIEWER_FOR_IMG()       => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::SCANNER_DRIVER()           => [ OPT_SCANNER_DRIVER_TWAIN, OPT_SCANNER_DRIVER_WIA ],
  IBEX::OrgOptions::SCAN_CONVERT_DPI()         => [ OPT_SCAN_CONVERT_DPI_LOW, OPT_SCAN_CONVERT_DPI_MED, OPT_SCAN_CONVERT_DPI_HI ],
  IBEX::OrgOptions::SWAP_BARCODES()            => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::UAT_MODULE()               => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::PHYSICIAN_PORTAL()         => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::TEXT_INDEX()               => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::FLAG_FOR_CHT_ADMIN()       => [ OPT_YES, OPT_NO, OPT_READ_ONLY ],
  IBEX::OrgOptions::FIRE_CPT_CODES()           => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::NUM_COPIES_FORMS()         => [
                                                    OPT_ZERO,
                                                    OPT_ONE,
                                                    OPT_TWO,
                                                    OPT_THREE,
                                                    OPT_FOUR,
                                                    OPT_FIVE,
                                                    OPT_SIX
                                                  ],
  IBEX::OrgOptions::GREET_TIME_IN_LOS()        => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::TEXT_INF_MD_SIGN()         => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::RESULTS_IN_PANDT()         => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::PROCEDURES_AND_TESTS()     => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::PROCEDURE_OPTS()           => [ OPT_PRINT_PROC_CPT, OPT_PRINT_PROC_DOC, OPT_PRINT_PROC_BOTH ],
  IBEX::OrgOptions::PRINT_SUMMARY()            => [ OPT_SERVICE_CODE, OPT_COST ],
  IBEX::OrgOptions::FORCE_CCOW_ON()            => [ OPT_NO,     OPT_YES ],
  IBEX::OrgOptions::VISIT_HIST_ID()            => [ OPT_MEDREC, OPT_PERSON_ID ],
  IBEX::OrgOptions::ORDERS_BLUE_CODE()         => [ OPT_OFF, OPT_PAYCODE, OPT_ZIPCODE ],
  IBEX::OrgOptions::DCI_TREATED_BY()           => [
                                                    OPT_NONE,          OPT_ATTENDING_DOC,
                                                    OPT_PRIMARY_NURSE, OPT_ATTENDING_AND_PRIMARY,
                                                    OPT_ALL_DOCTORS,   OPT_ALL_NURSES,
                                                    OPT_ALL_STAFF
                                                  ],
  IBEX::OrgOptions::DOB_TYPING()               => [ OPT_PICK_LIST, OPT_KEY_IN ],
  IBEX::OrgOptions::PULSECHECK_LITE()          => [ OPT_NO,  OPT_YES ],
  IBEX::OrgOptions::RX_INSTRUCTIONS()          => [ OPT_OFF, OPT_ON ],
  IBEX::OrgOptions::CLINICAL_INF()             => [ OPT_NO,  OPT_YES ],
  IBEX::OrgOptions::RESULTS_IN_CHART()         => [ OPT_NO,  OPT_YES ],
  IBEX::OrgOptions::TWO_STEP_TRIAGE()          => [ OPT_NO,  OPT_YES ],
  IBEX::OrgOptions::AUTOPRINT_MED_SVC()        => [
                                                    OPT_ZERO,
                                                    OPT_ONE,
                                                    OPT_TWO,
                                                    OPT_THREE,
                                                    OPT_FOUR,
                                                    OPT_FIVE,
                                                  ],
  IBEX::OrgOptions::MED_INF()                  => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::MTB_COMMENTS()             => [
                                                    OPT_ONE,
                                                    OPT_TWO,
                                                    OPT_THREE,
                                                  ],
  IBEX::OrgOptions::PWD_REUSE()                => [
                                                    OPT_ONE,
                                                    OPT_TWO,
                                                    OPT_THREE,
                                                    OPT_FOUR,
                                                    OPT_FIVE,
                                                    OPT_SIX,
                                                    OPT_SEVEN,
                                                    OPT_EIGHT,
                                                  ],
  IBEX::OrgOptions::CCD_QUE_REMOVAL()          => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::CCD_QUE_MANUAL()           => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::CCD_QUE_CPT_CODING()       => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::CCD_QUE_MD_SIGN()          => [ OPT_NO, OPT_YES ],

  IBEX::OrgOptions::DEFAULT_NURSE_TMPL()       => [ OPT_ASSESSMENTS, OPT_PROCEDURES ],
  IBEX::OrgOptions::TRANSCRIPTION_INF()        => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::RESULTS_CONFIG()           => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::ADMISSION_REQ()            => [ OPT_NO, OPT_CUSTOM, OPT_CORE, OPT_CORE_INTERFACE ],
  IBEX::OrgOptions::DEFAULT_STYLE_SHEET()      => [
                                                    OPT_ONE,   OPT_TWO,
                                                    OPT_THREE, OPT_FOUR,
                                                    OPT_FIVE,  OPT_SIX,
                                                    OPT_SEVEN, OPT_EIGHT,
                                                    OPT_NINE,
                                                  ],
  IBEX::OrgOptions::TXT_INF_QUE_CHART()        => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::BILL_INF_QUE_CODING()      => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::BILL_INF_QUE_SIGN()        => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::BILL_INF_QUE_MD_SIGN()     => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::RULES_ENGINE()             => [ OPT_OFF, OPT_PATIENT_RULES, OPT_DEPARTMENT_RULES ],
  IBEX::OrgOptions::BROSELOW()                 => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::HL7_INF_QUE_VITALS()       => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::INBOUND_ORDERS()           => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::HX_LOOKUP()                => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::HIDE_ATB_FIELD()           => [ OPT_MEDREC ],
  IBEX::OrgOptions::HIS()                      => [ OPT_MEDITECH ],
  IBEX::OrgOptions::LOG_CHART_VIEWS()          => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::MDM_SCORE()                => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::PROFEE_BILLING()           => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::PATIENT_HX()               => [ OPT_ADT_INTERFACE, OPT_PULSECHECK ],
  IBEX::OrgOptions::AUDIO_TRANSCRIPTION()      => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::HL7_INF_QUE_DISCHARGE()    => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::HL7_INF_QUE_CHART()        => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::DISABLE_CUSTOM_ORD()       => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::RISK_VENDOR_STYLE()        => [ OPT_ONE, OPT_TWO, OPT_ZERO ],
  IBEX::OrgOptions::HL7_QUE_SIGN()             => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::HL7_QUE_MD_SIGN()          => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::HTML_NO_CACHE()            => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::AERIAL()                   => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::MED_SVC_BARCODE_SCAN()     => [ OPT_NONE, OPT_PATIENT_AND_DRUG, OPT_DRUG_ONLY ],
  IBEX::OrgOptions::MED_SVC_CONFIRM_ALERT()    => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::MED_SVC_BARCODE_MATCH()    => [ OPT_MULTUM_NUM, OPT_DNUM ],
  IBEX::OrgOptions::FULL_MIDDLE_NAMES()        => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::MED_SVC_CONFIRM_DOCUMENT() => [ OPT_YES, OPT_NO ],
  IBEX::OrgOptions::TEMPLATE_BUILDER()         => [ OPT_NO, OPT_YES, OPT_ADMIN ],
  IBEX::OrgOptions::PERFORMANCE_MON()          => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::CHARGE_CALCULATOR()        => [ OPT_NO, OPT_LYNX, OPT_I_AND_I ],
  IBEX::OrgOptions::CALL_IN_SORT()             => [ OPT_OFF, OPT_SORT_BY_DATE, OPT_SORT_BY_NAME ],
  IBEX::OrgOptions::DISABLE_MASS_SIGN()        => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::SIGN_FORMS_INSTR()         => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::ECODE_INF_QUE_REMOVAL      => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::ECODE_INF_QUE_MANUAL       => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::ECODE_INF_QUE_MD_SIGN      => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::ECODE_INF_QUE_SIGN         => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::ECODE_INF_QUE_CODING       => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::CASE_SENSITIVE_PWD         => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::ERX()                      => [ OPT_NO, OPT_ERX_HX, OPT_ERX_ORDER, OPT_ERX_BOTH ],
  IBEX::OrgOptions::PC_CONFIRMED_HX_ALG()      => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::ADT_CONFIRMED_HX_ALG()     => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::ACCEPT_CODED_ALG()         => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::AUTO_CONFIRM_EXT_CM()      => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::EM_LEVEL_CALC()            => [ OPT_HIGHEST_INTERVENTIONAL_LEVEL, OPT_POINT_ADDITION ],
  IBEX::OrgOptions::EM_LEVEL_CALC_ALL()        => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::EPOINT_DEBUG()             => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::DOSING_DECISION_SUPPORT()  => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::DDS_DEBUG()                => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::MED_SVC_DDS_DOSE_RANGE_CHECK => [ OPT_DRC_ALL, OPT_DRC_PED, OPT_DRC_MAN ],
  IBEX::OrgOptions::RX_DDS_DOSE_RANGE_CHECK    => [ OPT_DRC_ALL, OPT_DRC_PED, OPT_DRC_MAN, OPT_DRC_OFF ],
  IBEX::OrgOptions::MASK_MEDREC()              => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::MASK_CIN()                 => [ OPT_NO, OPT_YES, OPT_MASK ],
  IBEX::OrgOptions::PROBLEM_LIST()             => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::PROB_LIST_CONFIRM_PULSECHECK() => [ OPT_AUTO_UNCONFIRM, OPT_KEEP_CONFIRM ],
  IBEX::OrgOptions::PROB_LIST_CONFIRM_INTERFACE()  => [ OPT_AUTO_UNCONFIRM, OPT_AUTO_CONFIRM ],
  IBEX::OrgOptions::DATABASE_RESULTS()         => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::PROB_LIST_CHART_CONFIRM()  => [ OPT_PROB_LIST_CONFIRM, OPT_PROB_LIST_ALL ],
  IBEX::OrgOptions::TRIAGE_DAY_TIMESTAMP()     => [ OPT_TIMESTAMP_NEVER, OPT_TIMESTAMP_SIGNATURE_ONLY, OPT_TIMESTAMP_ALWAYS ],
  IBEX::OrgOptions::MED_SVC_AUTHENTICATION()   => { 'check'   => IBEX::Constants::BIOMETRICS_ON(),
                                                    'ternary' => [ [ OPT_NONE, OPT_BIO_AUTH, OPT_BIO_AND_PWD_AUTH, OPT_BIO_OR_PWD_AUTH ],
                                                                   [ OPT_NONE, OPT_PWD_AUTH ],
                                                    ],
                                                  },
  IBEX::OrgOptions::RX_AUTHENTICATION()        => { 'check'   => IBEX::Constants::BIOMETRICS_ON(),
                                                    'ternary' => [ [ OPT_NONE, OPT_BIO_AUTH, OPT_BIO_AND_PWD_AUTH, OPT_BIO_OR_PWD_AUTH ],
                                                                   [ OPT_NONE, OPT_PWD_AUTH ],
                                                    ],
                                                  },
  IBEX::OrgOptions::RX_CS_AUTHENTICATION()     => { 'check'   => IBEX::Constants::BIOMETRICS_ON(),
                                                    'ternary' => [ [ OPT_NONE, OPT_BIO_AUTH, OPT_BIO_AND_PWD_AUTH, OPT_BIO_OR_PWD_AUTH ],
                                                                   [ OPT_NONE, OPT_PWD_AUTH ],
                                                    ],
                                                  },
  IBEX::OrgOptions::ERX_AUTHENTICATION()       => { 'check'   => IBEX::Constants::BIOMETRICS_ON(),
                                                    'ternary' => [ [ OPT_NONE, OPT_BIO_AUTH, OPT_BIO_AND_PWD_AUTH, OPT_BIO_OR_PWD_AUTH ],
                                                                   [ OPT_NONE, OPT_PWD_AUTH ],
                                                    ],
                                                  },
  IBEX::OrgOptions::ERX_CS_AUTHENTICATION()    => { 'check'   => IBEX::Constants::BIOMETRICS_ON(),
                                                    'ternary' => [ [ OPT_NONE, OPT_BIO_AUTH, OPT_BIO_AND_PWD_AUTH, OPT_BIO_OR_PWD_AUTH ],
                                                                   [ OPT_NONE, OPT_PWD_AUTH ],
                                                    ],
                                                  },
  IBEX::OrgOptions::THIRTY_DAY_RETURN_IND()      => [ OPT_OFF, OPT_ON ],
  IBEX::OrgOptions::ICD_REVISION()               => { 'check'   => IBEX::OrgOptions::YES(),
                                                      'ternary' => [
                                                                     [ OPT_ICD9, OPT_ICD10_TRANS, OPT_ICD10, OPT_ICD_NONE],
                                                                     [ OPT_ICD9, OPT_ICD10_TRANS, OPT_ICD10],
                                                                   ]
                                                    },
  IBEX::OrgOptions::DISPLAY_BMI()                => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::DISPLAY_WEIGHT()             => [ OPT_KG_POUND, OPT_KG ],
  IBEX::OrgOptions::PROB_LIST_OUTBOUND()         => [ OPT_PROB_LIST_CONFIRM, OPT_PROB_LIST_ALL ],
  IBEX::OrgOptions::ALG_PICK_LIST()              => [ OPT_OFF, OPT_OPTIONAL, OPT_REQUIRED ],
  IBEX::OrgOptions::CURRENT_MEDS_PICK_LIST()     => [ OPT_OFF, OPT_OPTIONAL, OPT_REQUIRED ],
  IBEX::OrgOptions::CURR_MEDS_DOSE()             => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::CURR_MEDS_STRENGTH()         => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::MED_SVC_AUTH_ACTION_ORDER()  => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::MED_SVC_AUTH_ACTION_HOLD()   => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::MED_SVC_AUTH_ACTION_CANCEL() => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::MED_SVC_AUTH_ACTION_DELETE() => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::MED_SVC_AUTH_ACTION_GIVE()   => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::MED_SVC_AUTH_ACTION_COSIGN() => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::MED_SVC_AUTH_ACTION_DISCONTINUE() => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::MED_SVC_NOTIFY_ORD_PHYS()    => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::ALG_COMPONENT_ENTRY()          => [ OPT_ENTERED_DRUG, OPT_ENTERED_COMPONENT ],
  IBEX::OrgOptions::LIMIT_ALLERGY_SEARCH()         => [ OPT_MED_ID_ONLY, OPT_ALG_ID_ONLY ],
  IBEX::OrgOptions::LIMIT_PICKLIST_SEARCH()        => [ OPT_MED_ID_ONLY, OPT_ALG_ID_ONLY ,OPT_ALL_IDS ],
  IBEX::OrgOptions::VITAL_SIGNS_NUMERIC()        => [ OPT_VS_ANY, OPT_VS_NUMERIC ],
  IBEX::OrgOptions::VITAL_TEMP_UNIT()            => [ OPT_TEMP_FAHRENHEIT, OPT_TEMP_CELSIUS ],
  IBEX::OrgOptions::DRUG_DB_VENDOR()             => [ OPT_DRUG_DB_CAN_FDB, OPT_DRUG_DB_FDB, OPT_DRUG_DB_MULTUM ],
  IBEX::OrgOptions::DRUG_RESTRICTED_ORDER()      => [ OPT_OFF, OPT_ON ],

  IBEX::OrgOptions::TRIGGER_BIL()             => [ OPT_TRIGGER_TEXT, OPT_TRIGGER_DB, OPT_TRIGGER_BOTH ],
  IBEX::OrgOptions::TRIGGER_CHG()             => [ OPT_TRIGGER_TEXT, OPT_TRIGGER_DB, OPT_TRIGGER_BOTH ],
  IBEX::OrgOptions::TRIGGER_CLN()             => [ OPT_TRIGGER_TEXT, OPT_TRIGGER_XML, OPT_TRIGGER_BOTH ],
  IBEX::OrgOptions::TRIGGER_ECD()             => [ OPT_TRIGGER_TEXT, OPT_TRIGGER_XML, OPT_TRIGGER_BOTH ],
  IBEX::OrgOptions::TRIGGER_TXT()             => [ OPT_TRIGGER_TEXT, OPT_TRIGGER_DB, OPT_TRIGGER_BOTH ],
  IBEX::OrgOptions::TRIGGER_MED_CUSTOM()      => [ OPT_OFF, OPT_ON ],
  IBEX::OrgOptions::TRIGGER_MED_HSF()         => [ OPT_TRIGGER_MED_SVC_HL7 , OPT_TRIGGER_MED_SVC_IMAGE, OPT_TRIGGER_MED_SVC_BOTH, OPT_TRIGGER_MED_SVC_NONE  ],
  IBEX::OrgOptions::DIRECT_MESSAGING()        => [ OPT_OFF, OPT_ON ],
  IBEX::OrgOptions::CARE_COORD_AUTO_PRINT()   => [
                                                    OPT_ZERO,
                                                    OPT_ONE,
                                                    OPT_TWO,
                                                    OPT_THREE,
                                                    OPT_FOUR,
                                                    OPT_FIVE,
                                                  ],
  IBEX::OrgOptions::CARE_COORD_PRINT_VIEW()   => [
                                                    OPT_ONE,
                                                    OPT_TWO,
                                                    OPT_THREE,
                                                    OPT_FOUR,
                                                    OPT_FIVE,
                                                    OPT_SIX,
                                                    OPT_SEVEN,
                                                    OPT_EIGHT,
                                                  ],

  IBEX::OrgOptions::IE_MODE()                 => [ OPT_IE_DEFAULT, OPT_IE_EDGE, OPT_IE_QUIRKS ],
  IBEX::OrgOptions::CANADIAN()                => [ OPT_NO, OPT_YES ],
  IBEX::OrgOptions::PRIOR_VITALS_TRIGGERS()   => [ OPT_TRIGGER_VITALS_MOST_RECENT, OPT_TRIGGER_VITALS_ALL ],
  IBEX::OrgOptions::INSIGHT_EXT_EMAIL()       => [ OPT_INSIGHT_NO_PATNAME_MRN, OPT_INSIGHT_PATNAME_MRN, OPT_INSIGHT_PATNAME_ONLY, OPT_INSIGHT_MRN_ONLY ],

};

use constant VALID_MULTI_OPTS => {
  IBEX::OrgOptions::MED_SVC_AUTH_ACTION_NAME() => [ OPT_ACTION_ORDER, OPT_ACTION_HOLD,
                                                    OPT_ACTION_CANCEL, OPT_ACTION_DELETE,
                                                    OPT_ACTION_GIVE, OPT_ACTION_COSIGN,
													OPT_ACTION_DISCONTINUE
                                                  ],
};

## Method: new
##
## Purpose: Create a new IBEX::OrgOptions::Admin object
##
## Parameters: 0: (optional - defaults to DEFAULT_OPTS_GRID)
##                site's org.opts grid
##                 or
##                IBEX::OrgOptions object
##
## Returns: an IBEX::OrgOptions::Admin object
sub new {
  my $class = shift;
  my $param = shift;

  my $self;
  if (ref $param eq 'IBEX::OrgOptions') {
    $self = bless $param, $class;
  }
  else {
    $self = $class->SUPER::new($param);
  }
  return $self;
}

# Method:  build_dropdown
# Purpose: build select dropdown for option
# Params:  0: option number (use a constant)
#          1: option value check
# Returns: html select dropdown
sub build_dropdown {
  my $self = shift;
  my $opt = shift;
  my $check_val = shift;

  return unless exists VALID_OPTS()->{$opt};
  my $options;
  if (ref VALID_OPTS->{$opt} eq ref {}) {
    $options = VALID_OPTS->{$opt}->{'check'} eq $check_val
             ? VALID_OPTS->{$opt}->{'ternary'}->[0]
             : VALID_OPTS->{$opt}->{'ternary'}->[1];
  }
  else {
    $options = VALID_OPTS()->{$opt};
  }

  my $selected = $self->get_option($opt);
  my @html;


  for my $option (@{$options}) {

    push @html, { 'value' => $option->{'value'},
                  'text' => IBEX::Escape::html_escape($option->{'description'}),
                  'selected' => $option->{'value'} eq $selected
                };

  }


  my $output = "<select name='opt_$opt'>";

  for my $option (@html) {
    my $selected = "";
    if ($option->{'selected'}) {
      $selected = "selected='selected'";
    }
    $output .= "<option value='$option->{'value'}' $selected >$option->{'text'}</option>";
  }

  $output .= '</select>';

  return $output;
}



# Method:  build_multi_dropdown
# Purpose: build multi select dropdown for options
# Params:  0: option name (use a constant)
# Returns: html select dropdown
sub build_multi_dropdown {
  my $self = shift;
  my $name = shift;

  return unless $name && exists VALID_MULTI_OPTS()->{$name};
  my $options = VALID_MULTI_OPTS()->{$name};

  my $html = '<select name="opt_'.$name.'" multiple style="vertical-align:middle">';
  foreach my $option (@{$options}) {
    my $value = $option->{'value'};
    $html .= '<option value="'.$value.'"';
    $html .= ' selected' if $self->get_option($value) eq IBEX::OrgOptions::YES;
    $html .= '>'.IBEX::Escape::html_escape($option->{'description'}).'</option>';
  }
  $html .= '</select>';
  return $html;
}

## Method: save_options
##
## Purpose: save the changed site org.opts
##
## Parameters: 0 - an IBEX::DB handle
##             1 - the site whose org.opts is getting changed
##
## Returns: undef on invalid params, otherwise the result of the
##          SQL update
sub save_options {
  my $self = shift;
  my $db   = shift;
  my $site = shift;

  return unless $site && $site =~ /^\d{1,3}$/ && $site < 256;

  $db = IBEX::DB->allocate($db);

  return $db->execute('update org set opts = ? where site = ?',
                      $self->get_string, $site );
}

## Method: set_option
##
## Purpose: Set the value of an org.opts index
##
## Parameters: 0 - the index whose value is to be set
##             1 - the new value of the index
##
## Returns: a boolean indicating whether the index was set or not
sub set_option {
  my $self  = shift;
  my $idx   = shift;
  my $value = shift;
  return _check_valid_opt( $idx, $value )
         ? $self->set_index( $idx, $value )
         : 0;
}

## Method: _check_valid_opt
##
## Purpose: check the validity of the value for the specific index
##
## Parameters: 0 - the index whose value is getting checked
##             1 - the value which should be checked
##
## Returns: a boolean indicating whether or not the value is valid
sub _check_valid_opt {
  my $idx   = shift;
  my $value = shift;

  if (exists VALID_OPTS->{$idx}) {
    my @check_opts = ref VALID_OPTS->{$idx} eq ref [] ?
       @{VALID_OPTS->{$idx}} :
      (@{VALID_OPTS->{$idx}->{'ternary'}->[0]},
       @{VALID_OPTS->{$idx}->{'ternary'}->[1]});

    return grep { $_->{'value'} eq $value } @check_opts;
  }
}


1;
