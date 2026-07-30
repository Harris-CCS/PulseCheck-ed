use strict;

## Package: IBEX::OrgOptions
##
## Purpose: Create an object for easy access to find and/or update org.opts
##
## Methods: new
##          get_option - Returns an org.opt substring value
##          AUTOLOAD
##
## Tests:
package IBEX::OrgOptions;
use base 'IBEX::Grid_field';
use vars qw($AUTOLOAD);

# All possible option values - note that some values are specific for certain options
use constant {
               YES                   => 'Y',
               NO                    => 'N',

               ADMIN                 => 'A',
               MASK                  => 'M',

               PRESENT               => 'P',
               ABSENT                => 'A',
               REQUIRED              => 'R',
               DEFAULT_ON            => 'D',
               READ_ONLY             => 'R',
               OPTIONAL              => 'O',

               ##Fax chart on Dispo
               NO_FAX                => 'X',
               DOCTOR                => 'D',
               NURSE                 => 'R',
               BOTH                  => 'B',

               ##Report extractions
               EXCEL                 => 'X',
               CSV                   => 'C',
               TAB_DELIMITED         => 'T',

               ##Printout logo
               TOP_RIGHT             => 'T',
               BOTTOM_CENTER         => 'B',

               ##Greet page sort
               SORT_BY_DATE          => 'D',
               SORT_BY_NAME          => 'A',

               ##Billing interface
               INTERNAL              => 'I',
               EXTERNAL              => 'E',

               ##Print Summary
               COST                  => 'C',
               SERVICE_CODE          => 'S',

               ##ED level
               BYPASS                => 9,
               FIRST_LEVEL           => 1,
               SECOND_LEVEL          => 2,
               THIRD_LEVEL           => 3,
               FOURTH_LEVEL          => 0,

               ##Visit History ID
               MEDREC                => 'M',
               PERSON_ID             => 'P',

               ##Set Orders code to blue
               PAYCODE               => 'P',
               ZIPCODE               => 'Z',

               ##Default Nurse templates
               ASSESSMENTS           => 'A',
               PROCEDURES            => 'P',

               ##Rules
               CHARGE_RULES                 => 'A',
               DEPARTMENT_AND_CHARGE_RULES  => 'C',
               DEPARTMENT_AND_PATIENT_RULES => 'B',
               DEPARTMENT_RULES             => 'D',
               PATIENT_RULES                => 'P',

               ##e-Rx Options
               ERX_HX                => 'H',
               ERX_ORDER             => 'O',
               ERX_BOTH              => 'Y',

               ##HIS
               MEDITECH              => 'M',

               ##Patient History
               ADT_INTERFACE         => 'A',
               PULSECHECK            => 'P',
               DEBUG                 => 'D',

               ##DCI treated by
               NONE                  => 'N',
               ATTENDING_DOC         => 'A',
               PRIMARY_NURSE         => 'P',
               ATTENDING_AND_PRIMARY => 'Q',
               ALL_DOCTORS           => 'D',
               ALL_NURSES            => 'R',
               ALL_STAFF             => 'Y',

               ##Med Svc barcode scan
               PATIENT_AND_DRUG      => 'P',
               DRUG_ONLY             => 'D',

               ##Call in sort
               NAME                  => 'A',
               DATE                  => 'D',

               ##Med Svc barcode match
               MULTUM_NUM            => 'M',
               DNUM                  => 'A',

               ##Lynx gender mapping
               LYNX_MALE             => 'M',
               LYNX_FEMALE           => 'F',

               ##Gender codes in nct table
               NCT_MALE              => 'M',
               NCT_FEMALE            => 'F',

               ##DCI Font
               VARIABLE_FONT         => 'V',
               FIXED_FONT            => 'F',

               ##DCI
               HOSTA_MAD_SCIENTIST   => 'B',
               PATIENT_CARE_PS       => 'C',
               MEDQUEST_PS           => 'D',
               EPIC                  => 'E',
               MEDQUEST              => 'F',
               CALLIBRA              => 'G',
               MICROMEDEX            => 'H',
               EXITWRITER            => 'I',
               EXITWRITER_PS         => 'J',
               EXITWRITER_WEB        => 'M',
               CALLIBRA_PS           => 'K',
               DCI_OFF               => 'Z',

               ##Admission Request
               CUSTOM         => 'Y',
               CORE           => 'C',
               CORE_INTERFACE => 'I',

               ##CareBridge debugging
               TRUE  => 'T',
               FALSE => 'F',

               ##Template Builder
               PROD_SERVER => 'P',
               TEST_SERVER => 'Y',
               PICIS_ADMIN => 'A',

               ##E & M Level Calculation Type
               POINT_ADDITION => 'P',
               HIGHEST_INTERVENTIONAL_LEVEL => 'H',

               ##DDS Dose Range Checking Setting
               CHECK_ALL       => 'A',
               CHECK_PEDIATRIC => 'P',
               CHECK_MANUALLY  => 'M',
               CHECK_OFF       => 'N',

               # Show confirmed problems on chart
               CONFIRMED_PROBLEMS => 'C',
               ALL_PROBLEMS       => 'A',

               AUTO_CONFIRM   => 'Y',
               AUTO_UNCONFIRM => 'N',
               KEEP_CONFIRM   => 'K',

               # Triage day timestamp
               TIMESTAMP_NEVER          => 'N',
               TIMESTAMP_SIGNATURE_ONLY => 'S',
               TIMESTAMP_ALWAYS         => 'A',

               # Procedure printing options
               PRINT_PROC_CPT  => 'N',  # Outbound CPT procedure
               PRINT_PROC_DOC  => 'D',  # Doctor's procedure
               PRINT_PROC_BOTH => 'B',  # Both

               # Med Svc and prescription authentication
               BIO_AUTH         => 'B',
               BIO_AND_PWD_AUTH => 'A',
               BIO_OR_PWD_AUTH  => 'O',
               PWD_AUTH         => 'P',

               # DOB Entry
               PICK_LIST => 'P',
               KEY_IN    => 'K',

               # ICD 9/10
               ICD9 => 'N',
               ICD10_TRANSITION => 'R',
               ICD10 => 'T',
               ICD_NONE => 'O',


               # Allergy Filtering
               MED_IDS_ONLY => 'M',
               ALG_IDS_ONLY => 'A',
               ALL_IDS      => 'X',

               # Drug/Component entry
               ENTERED_DRUG      => 'D',
               ENTERED_COMPONENT => 'C',

               # Vital Signs Numeric
               ANY          => 'A',
               NUMERIC_ONLY => 'N',

               # Vital Signs Units for temp
               FAHRENHEIT => 'F',
               CELSIUS    => 'C',

               # Complaint as diagnosis
               ADDITIONAL_DX => 'Y',

               # Scanner driver systems
               SCANNER_DRIVER_WIA   => 'W',
               SCANNER_DRIVER_TWAIN => 'T',

               # Resolution for scanning and image conversion
               SCAN_CONVERT_DPI_LOW => 'L',
               SCAN_CONVERT_DPI_MED => 'M',
               SCAN_CONVERT_DPI_HI  => 'H',

               # Drug database vendors
               MULTUM  => 'M',
               FDB     => 'F',
               CAN_FDB => '1',
               MEDISPAN => '2',

               # Trigger Types
               TRIGGER_TEXT   => 'T',
               TRIGGER_XML    => 'X',
               TRIGGER_DB     => 'D',
               TRIGGER_BOTH   => 'B',

               # Medication Services Trigger
               TRIGGER_MED_SVC_HL7   => 'H',
               TRIGGER_MED_SVC_IMAGE => 'I',
               TRIGGER_MED_SVC_BOTH  => 'B',
               TRIGGER_MED_SVC_NONE  => 'N',

               # Weight Display(KG/KG-POUNDS)
               KG_POUND => 'P',
               KG => 'K',

               # IE render modes
               IE_DEFAULT => 'X',
               IE_EDGE    => 'E',
               IE_QUIRKS  => '5',
               
               # Charge Calculator selections
               LYNX       => 'Y',
               I_AND_I    => 'I',

               # Vitals entered with a time prior to most recent
               TRIGGER_VITALS_MOST_RECENT => 'R',
               TRIGGER_VITALS_ALL         => 'A',

               # Insight External email
               INSIGHT_NO_PATNAME_MRN => 'N',
               INSIGHT_PATNAME_MRN    => 'Y',
               INSIGHT_PATNAME_ONLY   => 'P',
               INSIGHT_MRN_ONLY       => 'M',
};

use constant {
               ON   =>  YES,
               OFF  =>  NO,
};

use constant OPTS_GRID_SIZE    => 255;
use constant DEFAULT_OPTS_GRID => IBEX::Grid_field::DEFAULT_VALUE x OPTS_GRID_SIZE;

# Options and their position in the grid string
use constant {
               MED_SVC_DOSE            =>   0, # Medication Services - show 'Dose Form'
               MED_SVC_STRENGTH        =>   1, # Medication Services - show 'Strength'
               CAREBRIDGE              =>   2, # CareBridge
               CB_SHOW_EXT_DEBUG       =>   3, # Show extended debugging for CareBridge
               CB_HIDE_UNMAP_DIAGS     =>   4, # Hide the warning about unmapped diagnoses in CareBridge
               CB_HIDE_UNMAP_PROMPT    =>   5, # Hide the warning about unmapped prompts (clinical ids) in CareBridge
               ERX                     =>   6, # SureScripts eRx
               PC_CONFIRMED_HX_ALG     =>   7, # Treat HX Allergies from PulseCheck as confirmed
               ADT_CONFIRMED_HX_ALG    =>   8, # Treat HX Allergies from ADT as confirmed
               ACCEPT_CODED_ALG        =>   9, # Accept Coded Allergies
               EM_LEVEL_CALC           =>  10, # E & M Level Calculation Type - 'P' - Point Addition, 'H' - Highest Interventional Level
               EM_LEVEL_CALC_ALL       =>  11, # E & M Level Calculation Type all setting for user to see all level options
               EPOINT_DEBUG            =>  12, # Show E/Point debugging mode
               DOSING_DECISION_SUPPORT =>  13, # Dosing Decision Support Y=Yes and N=No
               DDS_DEBUG               =>  14, # Dosing Decision Support Debug Y=Yes and N=No
               MED_SVC_DDS_DOSE_RANGE_CHECK =>  15, # DDS automatically dose range checking A='All', P='Pediatric and M='Manual'
               MASK_MEDREC             =>  16, # Mask medical record number in printouts
               RX_DDS_DOSE_RANGE_CHECK =>  17, # RX DDS automatically dose range checking A='All', P='Pediatric and M='Manual'
               PROBLEM_LIST            =>  18, # Problem List
               PROB_LIST_CONFIRM_PULSECHECK =>  19, # PulseCheck auto confirm
               PROB_LIST_CONFIRM_INTERFACE  =>  20, # Interface auto confirm
               DATABASE_RESULTS        =>  21, # Reading DB Results - 'Y' or 'N' (default)
               PROB_LIST_CHART_CONFIRM =>  22, # Show problem list chart confirmed
               TRIAGE_DAY_TIMESTAMP    =>  23, # Triage day timestamp
               MED_SVC_AUTHENTICATION  =>  24, # Med Svc authentication method
               THIRTY_DAY_RETURN_IND   =>  25, # 30-Day Return Indicator
               ICD_REVISION            =>  26, # ICD9, ICD10 transition, or ICD10
               PROB_LIST_OUTBOUND      =>  27, # Send outbound problems, either confirmed, all, or none
               ALG_PICK_LIST           =>  28, # Allergies pick list off/optional/required
               CURRENT_MEDS_PICK_LIST  =>  29, # Current Medications pick list off/optional/required
               AUTO_CONFIRM_EXT_CM     =>  30, # Auto confirm current meds from external sources
               MED_SVC_AUTH_ACTION_ORDER  =>  31, # Med Svc authentication action order
               MED_SVC_AUTH_ACTION_HOLD   =>  32, # Med Svc authentication action hold/unhold
               MED_SVC_AUTH_ACTION_CANCEL =>  33, # Med Svc authentication action cancel
               MED_SVC_AUTH_ACTION_DELETE =>  34, # Med Svc authentication action delete
               INSTRUCTION_RECEIPT  =>  35, # Print Instruction Receipt
               MED_SVC_AUTH_ACTION_GIVE   =>  36, # Med Svc authentication action give
               ANONYMOUS_LOGIN      =>  37, # Anonymous Login
               MED_SVC_AUTH_ACTION_COSIGN =>  38, # Med Svc authentication action co-sign
               MED_SVC_NOTIFY_ORD_PHYS    =>  39, # mail the ordering physician when different from the enterer
               VITAL_SIGNS_NUMERIC        =>  40, # Vital signs values - allow all characters or numeric only
               SIGNATURE_PIN        =>  41, # Password required on chart signature
               COMPLEX_PASSWORD     =>  42, # Require Complex Password
               ADV_ADM_MD_CHART     =>  43, # MD Charting
               ADV_ADM_RN_CHART     =>  44, # RN Charting
               ADV_ADM_RISK_CHART   =>  45, # Risk Charting
               ADV_ADM_TRACKING     =>  46, # Tracking (PulseCheck Lite)
               VITAL_TEMP_UNIT      =>  47, # Unit of measurement for temperature vital sign
               IE_MODE              =>  48, # Force IE to render in a specific mode
               PRIOR_VITALS_TRIGGERS =>  49, # Ability to create triggers for vitals entered with a time prior to most recent
               FAX_CHART_ON_DISPO   =>  50, # Fax chart on dispo
               ALG_COMPONENT_ENTRY  =>  51, # Known Allergied are entered as the drug or split into components on entry
               LIMIT_ALLERGY_SEARCH =>  52, # Limit Known Allergy searched to Med Name/Code pr Alg Name/Code selections
               LIMIT_PICKLIST_SEARCH => 53, # Filter the Allergy Picklist add selections for Med Codes, Alg Codes or no filtering.
               DRUG_DB_VENDOR       =>  54, # Drug database vendor (Multum or FDB)
               DIRECT_MESSAGING     =>  55, # Direct Messaging
               DRUG_RESTRICTED_ORDER => 56, # Restricted ordering (Order Knowledge) of drugs
               MASK_CIN             =>  57, # Mask Canadian Custom Insurance Number in printouts
               RPT_EXTRACT_FORMAT   =>  58, # Report Extraction file format
               CARE_COORD_AUTO_PRINT =>  59, # Autoprint Care Coordinator (0-5 0=off)
               CARE_COORD_PRINT_VIEW =>  60, # Chart print view to print (1-8)
               CANADIAN             =>  61, # To enable canadian features
               LDAP_AUTHENTICATION  =>  62, # Require LDAP authentication
               PS_HEADER_LOC        =>  63, # PostScript Headers Location
               PRINT_LOGO           =>  64, # Print Logo on Forms,Instructions,Prescriptions
               GREETER_PAGE_SORT    =>  65, # Greeter Page sort
               RX_AUTHENTICATION     =>  66, # Printed prescription authentication
               RX_CS_AUTHENTICATION  =>  67, # Printed controlled substance prescription authentication
               ERX_AUTHENTICATION    =>  68, # Electronic prescription authentication
               ERX_CS_AUTHENTICATION =>  69, # Electronic controlled substance prescription authentication
               MED_SVC_AUTH_ACTION_DISCONTINUE =>  70, # Display option 'Discontinue/Discontinued' in Admin->Sites
               INSIGHT_EXT_EMAIL    =>  71, # Insight external email
               #####                =>  72, # AVAILABLE OPTION
               TRIGGER_MED_CUSTOM   =>  73, # Enable Custom/Text Medication Service Trigger
               TRIGGER_MED_HSF      =>  74, # Enable Healtshare Medication Service Trigger
               TRIGGER_BIL          =>  75, # Enable Healtshare Billing Trigger
               TRIGGER_CHG          =>  76, # Enable Healtshare Charge Trigger
               TRIGGER_CLN          =>  77, # Enable Healtshare Discrete Trigger
               TRIGGER_ECD          =>  78, # Enable Healtshare Ecode Trigger
               TRIGGER_TXT          =>  79, # Enable Healtshare Text Trigger
               PS_BARCODE           =>  80, # PostScript Barcode
               AMBULANCE_PAGE       =>  81, # Ambulance Page
               #####                =>  82, # AVAILABLE OPTION
               MOBILE               =>  83, # Mobile
               #SHORT_LIST_DIS      =>  84, # Short List Instructions - NO LONGER USED!
               SUPPRESS_INDENT      =>  85, # Suppress indentation on chart print
               LABEL_BARCODES       =>  86, # Label Barcodes
               #####                =>  87, # AVAILABLE OPTION
               #####                =>  88, # AVAILABLE OPTION
               #####                =>  89, # AVAILABLE OPTION
               TEXT_INF_REMOVE_ED   =>  90, # Txt interface que - remove from ED
               TEXT_INF_BUTTON      =>  91, # Txt interface que - Button
               TEXT_INF_SIGN        =>  92, # Txt interface que - Sign
               LYNX_GENDER          =>  93, # Lynx Unknown/Other Gender Mapping
               INLINE_CHARGING      =>  94, # Advanced admin inline charging switch
               DCI_VENDOR           =>  95, # Discharge Instruction Vendor
               DCI_FONT             =>  96, # Discharge Instruction Font Type
               PRINT_TRIAGE_ORD     =>  97, # Print Triage Order Sheet
               #FLOWSHEET_VS        =>  98, # Flowsheet Vitals
               BILLING_INTERFACE    =>  99, # Billing Interface
               #####                => 100, # AVAILABLE OPTION
               #####                => 101, # AVAILABLE OPTION
               #####                => 102, # AVAILABLE OPTION
               #####                => 103, # AVAILABLE OPTION
               CHG_INF_REMOVE_ED    => 104, # CHG interface que - remove from ED
               CHG_INF_BUTTON       => 105, # CHG interface que - Button
               CHG_INF_ARCHIVE_CHT  => 106, # CHG interface que - ARCHIVE CHART CODING
               CHIEF_CMPL_FINAL_DX  => 107, # Chief Complaint as Diagnosis
               CHG_INF_ORDERS       => 108, # CHG interface que - orders
               #####                => 109, # AVAILABLE OPTION
               #####                => 110, # AVAILABLE OPTION
               ED_STATES            => 111, # Emergency department states
               #####                => 112, # AVAILABLE OPTION
               BIL_INF_REMOVE_ED    => 113, # BIL interface que - remove from ED
               BIL_INF_BUTTON       => 114, # BIL interface que - Button
               #####                => 115, # AVAILABLE OPTION
               CCOW_AVAIL_DEBUG     => 116, # CCOW Available/Debug
               FINAL_DX_WITH_DCI    => 117, # Final Diagnosis to print with discharge instruction
               PRINT_QUEUE          => 118, # Use print queue
               USE_VIEWER_FOR_IMG   => 119, # Imaging uses applet viewer
               SCANNER_DRIVER       => 120, # Scanner driver system (currently WIA and TWAIN are supported)
               SCAN_CONVERT_DPI     => 121, # Resolution in dpi for scanning and image conversion (currently 72, 150, 300)
               #####                => 122, # AVAILABLE OPTION
               #####                => 123, # AVAILABLE OPTION
               #####                => 124, # AVAILABLE OPTION
               #####                => 125, # AVAILABLE OPTION
               #####                => 126, # AVAILABLE OPTION
               #####                => 127, # AVAILABLE OPTION
               #####                => 128, # AVAILABLE OPTION
               SWAP_BARCODES        => 129, # Barcode Swap
               #####                => 130, # AVAILABLE OPTION
               #####                => 131, # AVAILABLE OPTION
               UAT_MODULE           => 132, # Unit assessment tool module
               PHYSICIAN_PORTAL     => 133, # Physician portal
               #####                => 134, # AVAILABLE OPTION
               #####                => 135, # AVAILABLE OPTION
               TEXT_INDEX           => 136, # Text index
               #####                => 137, # AVAILABLE OPTION
               #####                => 138, # AVAILABLE OPTION
               #####                => 139, # AVAILABLE OPTION
               #####                => 140, # AVAILABLE OPTION
               #####                => 141, # AVAILABLE OPTION
               FLAG_FOR_CHT_ADMIN   => 142, # Chart Admin
               #####                => 143, # AVAILABLE OPTION
               FIRE_CPT_CODES       => 144, # Fire CPT codes in 3.0 templates
               NUM_COPIES_FORMS     => 145, # Form Copies Default
               #####                => 146, # AVAILABLE OPTION
               GREET_TIME_IN_LOS    => 147, # Greet time in LOS
               #####                => 148, # AVAILABLE OPTION
               #####                => 149, # AVAILABLE OPTION
               #####                => 150, # AVAILABLE OPTION
               #####                => 151, # AVAILABLE OPTION
               #####                => 152, # AVAILABLE OPTION
               #####                => 153, # AVAILABLE OPTION
               #####                => 154, # AVAILABLE OPTION
               #####                => 155, # AVAILABLE OPTION
               #####                => 156, # AVAILABLE OPTION
               #####                => 157, # AVAILABLE OPTION
               TEXT_INF_MD_SIGN     => 158, # Txt interface que - MD Sign
               #####                => 159, # AVAILABLE OPTION
               PROCEDURES_AND_TESTS => 160, # Procedures and Tests on or off
               PROCEDURE_OPTS       => 161, # Procedures options for printing
               RESULTS_IN_PANDT     => 162, # Include Test Results in Procedures & Tests
               PRINT_SUMMARY        => 163, # Print Summary (Cost/SvcCode)
               #SCHEDULER_TIME_DIV  => 164, # Scheduler Time Division / Hr.
               #####                => 165, # AVAILABLE OPTION
               #####                => 166, # AVAILABLE OPTION
               #####                => 167, # AVAILABLE OPTION
               #####                => 168, # AVAILABLE OPTION
               #####                => 169, # AVAILABLE OPTION
               #####                => 170, # AVAILABLE OPTION
               #####                => 171, # AVAILABLE OPTION
               #####                => 172, # AVAILABLE OPTION
               #####                => 173, # AVAILABLE OPTION
               FORCE_CCOW_ON        => 174, # CCOW
               VISIT_HIST_ID        => 175, #  Use Person ID or Medrec as primary criteria for selecting patient across visits/sites for visit history M=medrec, P=person ID
               #####                => 176, #** NOT USED ** Hide drop down names on login screen (woudl have to login with initials or biometrics)
               #####                => 177, # AVAILABLE OPTION
               #####                => 178, # AVAILABLE OPTION
               #####                => 179, # AVAILABLE OPTION
               ORDERS_BLUE_CODE     => 180, # Orders (bluecode)
               DCI_TREATED_BY       => 181, # DCI  N=None, A=Attending Doctor, P=Primary Nurse, Q=Attending Doctor and Primary Nurse, D=All Assigned Doctors, R=All Assigned Nurses, Y=All Assigned Staff
               DOB_TYPING           => 182, # DOB typing (on triage,Patient Data & Greet screens)   P=Pick List,K=Key In
               PULSECHECK_LITE      => 183, # PulseCheck Lite Y=yes, N=no   (you will probably want to switch MANY of the other modules to 'N' for this to work properly)
               RX_INSTRUCTIONS      => 184, # Pharmacy Instructions      On/Off
               CLINICAL_INF         => 185, # Clinical Interface      Y=Yes,N=No
               RESULTS_IN_CHART     => 186, # Display My Results in chart frame Y=Yes,N=No
               DISPLAY_BMI          => 187, # Display BMI in chart Y=Yes, N=No
               DISPLAY_WEIGHT       => 188, # Display Weight Options(Kilograms/Kilograms and Pounds)
               #####                => 189, # AVAILABLE OPTION
               #####                => 190, # AVAILABLE OPTION
               TWO_STEP_TRIAGE      => 191, # 2-step traige       Y=Yes,N=No
               AUTOPRINT_MED_SVC    => 192, # Autoprint Med Services      0 - 5 (0 = off)
               MED_INF              => 193, # Medication Interface      Y=Yes,N=No
               MTB_COMMENTS         => 194, # Tracking Board Comments     1, 2 or 3
               PWD_REUSE            => 195, # Password reuse        1-9
               CCD_QUE_REMOVAL      => 196, # CCD queue - remove from ED
               CCD_QUE_MANUAL       => 197, # CCD queue - Manual
               CCD_QUE_CPT_CODING   => 198, # CCD queue - Archive CPT Coding
               CCD_QUE_MD_SIGN      => 199, # CCD queue - MD signature
               #####                => 200, # AVAILABLE OPTION
               DEFAULT_NURSE_TMPL   => 201, # Default Nurse Templates     A=Assessments,P=Procedures
               TRANSCRIPTION_INF    => 202, # Transcription Interface     Y=Yes,N=No
               RESULTS_CONFIG       => 203, # Results Configurable?     Y=Yes,N=No
               ADMISSION_REQ        => 204, # Admission(Bedboard) Links    Y=Custom, N=No, C=Core Only, I=Core with Interface
               #####                => 205, # AVAILABLE OPTION
               #####                => 206, # AVAILABLE OPTION
               #####                => 207, # AVAILABLE OPTION
               #####                => 208, # AVAILABLE OPTION
               DEFAULT_STYLE_SHEET  => 209, # Default style sheet     1-9
               TXT_INF_QUE_CHART     => 210, # Txt interface que - Chart Entry     Y=Yes,N=No
               BILL_INF_QUE_CODING   => 211, # Billing interface que - Archive Chart Coding  Y=Yes,N=No
               BILL_INF_QUE_SIGN     => 212, # Billing interface que - Chart Signature   Y=Yes,N=No
               BILL_INF_QUE_MD_SIGN  => 213, # Billing interface que - MD Signature    Y=Yes,N=No
               RULES_ENGINE          => 214, #     Rules Engine                            X=Off, P=Patient, D=Dept, B=Both
               BROSELOW              => 215, # Broselow color coding     Y=Yes,N=No
               HL7_INF_QUE_VITALS    => 216, # Discrete HL7 interface que - Vital Signs entry  Y=Yes,N=No
               INBOUND_ORDERS        => 217, # Inbound Order Entry     Y=Yes,N=No
               HX_LOOKUP             => 218, # Historical Lookup (Discharge Inst/ RX)  Y=Yes, N=No
               HIDE_ATB_FIELD        => 219, # Hide field in anonymous tracking board  M=pat.medrec
               HIS                   => 220, # Main HIS integration      M=Meditech
               LOG_CHART_VIEWS       => 221, # Log chart views       Y=Yes
               #####                 => 222, # Not needed in Apache  Browser bug style sheet workaround  C = use CGI loading, I = use inline loading
               MDM_SCORE             => 223, # MDM Score       Y=On,N=Off
               PROFEE_BILLING        => 224, # Profee Billing        Y=On,N=Off
               PATIENT_HX            => 225, # Patient History       A=ADT Interface P=Pulsecheck
               AUDIO_TRANSCRIPTION   => 226, # Audio (Recording/Transcription)   Y=On, N=Off
               HL7_INF_QUE_DISCHARGE => 227, # Discrete HL7 interface que - Discharge  Y=Yes,N=No
               HL7_INF_QUE_CHART     => 228, # Discrete HL7 interface que - Chart Entry  Y=Yes,N=No
               DISABLE_CUSTOM_ORD    => 229, # Disable Custom Nursing Orders Y=Yes N=No
               RISK_VENDOR_STYLE     => 230, # Risk vendor stylesheet setting    0-2, X=defaults to 1
               HL7_QUE_SIGN          => 231, # Discrete HL7 interface que - Chart Signature  Y=Yes,N=No
               HL7_QUE_MD_SIGN       => 232, # Discrete HL7 interface que - MD Signature Y=Yes,N=No
               HTML_NO_CACHE         => 233, # Force HTML to be No-Cache for the site. Y=Yes,N=No
               AERIAL                => 234, # Aerial View Option        X=Off,Y=On
               MED_SVC_BARCODE_SCAN  => 235, # Medication Services - Barcode Scanning    N=None, P=Patient & Drug, D=Drug Only
               MED_SVC_CONFIRM_ALERT => 236, # Medication Services - Confirmation Popup  Y=Yes, N=No
               MED_SVC_BARCODE_MATCH => 237, # Medication Services - Barcode Matching      M='Multum #', A='Active Ingredient(dnum)'
               FULL_MIDDLE_NAMES     => 238, # Store/Display Patient Full Middle Names   Y=Yes,N=No
               MED_SVC_CONFIRM_DOCUMENT => 239, # Medication Services - Confirmation Documentation  Y=Yes, N=No
               TEMPLATE_BUILDER         => 240, # Template builder      N=Off, P=Prod Server, Y=Test Server, A=Picis Admin
               PERFORMANCE_MON          => 241, # Performance Monitoring  Y=Yes, N=No
               CHARGE_CALCULATOR        => 242, # N=No - Y=Lynx integration (display problemator/presenting problem picker) - I=Injections and Infusione CPT calculator
               CALL_IN_SORT             => 243, # Call In Screen Site Settings    Off, By Name, By Date
               DISABLE_MASS_SIGN        => 244, # Disable Mass Signature  N=No,Y=Yes
               SIGN_FORMS_INSTR         => 245, # Sign Forms and Instructions  N=No, Y=Yes,
               ECODE_INF_QUE_REMOVAL    => 246, # E/Code interface queue - remove from ED
               ECODE_INF_QUE_MANUAL     => 247, # E/Code interface queue - Manual
               ECODE_INF_QUE_MD_SIGN    => 248, # E/Code interface queue - MD Signature
               ECODE_INF_QUE_SIGN       => 249, # E/Code interface queue - Chart Signature
               ECODE_INF_QUE_CODING     => 250, # E/Code interface queue - Archive Chart Coding
               CASE_SENSITIVE_PWD       => 251, # Use case-sensitive passwords
               CURR_MEDS_DOSE           => 252, # Control the Print/Display of the Dose form for Current Medications
               CURR_MEDS_STRENGTH       => 253, # Control the Print/Display of the Strength for Current Medications

             };

# multi-select constant names
use constant MED_SVC_AUTH_ACTION_NAME => 'med_svc_auth_action';

## Method: new
##
## Purpose: Create a new IBEX::OrgOptions object
##
## Parameters: 0 (optional) - the org.opts grid for a site
##
## Returns: a new IBEX::OrgOptions object
sub new{
  my ($class, $current_opts_grid) = @_;
  return $class->SUPER::new($current_opts_grid || DEFAULT_OPTS_GRID, OPTS_GRID_SIZE);
}

## Method: get_option
##
## Purpose: get a specific option's current setting
##
## Parameters: 0 - the option whose setting you want
##
## Returns: The option's setting or an empty string on an invalid
##          option
sub get_option {
  my $self = shift;
  my $idx  = shift;
  return $self->get_index($idx);
}


# Method:  AUTOLOAD
# Purpose: Check option against requested setting
#          usage: $opts->is_VALUE(IBEX::OrgOptions::OPTION())
#                 where VALUE is a setting constant
# Params:  0: index of option
# Returns: boolean
sub AUTOLOAD {
  my $self = shift;
  my $index = shift;

  my $check = $AUTOLOAD;
  $check =~ s/.*:://;

  if ($check =~ /^is_(\w+)$/) {
    my $value = uc $1;
    die 'Object constant "'.__PACKAGE__.'::'.$value.'" does not exist.'."\n" if !defined &{$value};
    return $self->get_option($index) eq __PACKAGE__->$value();
  }
  return;
}

1;
