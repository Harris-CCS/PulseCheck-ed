use strict;

# Package: IBEX::Patient::Constants
#
# Purpose: Constants shared in IBEX::Patient modules
#
# Usage:   The constants will be in the IBEX::Patient::Constants namespace by default
#          If it is safe to export all constants to the calling namespace, do:
#              use IBEX::Patient::Constants qw(:all);

package IBEX::Patient::Constants;

use base 'IBEX::Constants';

use constant {
  # tables
  ORG => 'org',
  PAT => 'pat',
  HST => 'hst',
  DRS => 'drs',
  DEMO => 'demographics',

	# pat/hst common fields
	ACCTNUM               => 'acctnum',
	ACUITY                => 'acuity',
	ADMDOC                => 'admdoc',
	ADMID                 => 'admid',
	ADMITAREA             => 'admitarea',
	ADMITCODE             => 'admitcode',
	ADMITDAY              => 'admitday',
	ADMITROOM             => 'admitroom',
	AGE                   => 'age',
	AGEUNITS              => 'ageunits',
	ATTDOC                => 'attdoc',
	ATTID                 => 'attid',
	BILSTATUS             => 'bilstatus',
	BILSTATUS2            => 'bilstatus2',
	BILSTATUSNOTES        => 'bilstatusnotes',
	BILSTATUSNOTES2       => 'bilstatusnotes2',
	CAREBRIDGE            => 'carebridge',
	CAREBRIDGE_DOC_CHANGE => 'carebridge_doc_change',
	CBREASON              => 'cbreason',
	CCD_CONFIRMATION      => 'ccd_confirmation',
	CHARGENURSE           => 'chargenurse',
	CMS                   => 'cms',
	COMPLAINT             => 'complaint',
	CONCODE               => 'concode',
	CUSTINSID             => 'custom_insurance_id',
	DEPT                  => 'dept',
	DIAGNOSIS             => 'diagnosis',
	DOB                   => 'dob',
	DOCTOR                => 'doctor',
	DREXTENDER            => 'drextender',
	DTRANSCODE            => 'dtranscode',
	ETHNICITY             => 'ethnicity',
	EUN                   => 'eun',
	EXITCODE              => 'exitcode',
	EXITTYPE              => 'exittype',
	EXTENDER              => 'extender',
	FACILITYCODER         => 'facilitycoder',
	FIRSTDOCTOR           => 'firstdoctor',
	FLAG                  => 'flag',
	FNAME                 => 'fname',
	FOLLOW                => 'follow',
        GENDER                => 'gender',
        GENDER_SYSTEM         => 'gender_system',
	HEIGHT                => 'height',
	IBEX                  => 'ibex',
	ID_IMAGE              => 'id_image',
	LANGUAGE              => 'language',
	LNAME                 => 'lname',
	MEDREC                => 'medrec',
	MEDRECON_NEEDED       => 'medrecon_needed',
	MNAME                 => 'mname',
	PAYCODE               => 'paycode',
	PERSON                => 'person',
	PHONE                 => 'phone',
	PRESENT_PROB_1        => 'present_prob_1',
	PRESENT_PROB_2        => 'present_prob_2',
	PRESENT_PROB_3        => 'present_prob_3',
	PRESENT_PROB_4        => 'present_prob_4',
	PRESENT_PROB_5        => 'present_prob_5',
	PRIMARYNURSE          => 'primarynurse',
	PROFEECODER           => 'profeecoder',
	RACE                  => 'race',
	REFDOC                => 'refdoc',
	REFID                 => 'refid',
	REGPERSON             => 'regperson',
	RESIDENT              => 'resident',
	SITE                  => 'site',
	SSN                   => 'ssn',
	SUFFIX                => 'suffix',
	SURVEY                => 'survey',
	TRIAGENURSE           => 'triagenurse',
	TTRANSCODE            => 'ttranscode',
	UNIT                  => 'unit',
	WARD                  => 'ward',
	WEIGHT                => 'weight',
	WITHDRAW              => 'withdraw',
	ZIP                   => 'zip',

	# pat only fields
	BED          => 'bed',
	BROSELOW     => 'broselow',
	CMT1         => 'cmt1',
	CMT2         => 'cmt2',
	CMT3         => 'cmt3',
	COMMENT      => 'comment',
	DEPTDATE     => 'deptdate',
	DISPO        => 'dispo',
	GREET_TIME   => 'greet_time',
	NAALERT      => 'naalert',
	ORD0         => 'ord0',
	ORD1         => 'ord1',
	ORD2         => 'ord2',
	ORD3         => 'ord3',
	ORD4         => 'ord4',
	ORD5         => 'ord5',
	ORD6         => 'ord6',
	ORD7         => 'ord7',
	ORD8         => 'ord8',
	ORD9         => 'ord9',
	ORD10        => 'ord10',
	ORD11        => 'ord11',
	ORD12        => 'ord12',
	ORD13        => 'ord13',
	ORD14        => 'ord14',
	ORD15        => 'ord15',
	ORD16        => 'ord16',
	ORD17        => 'ord17',
	ORD18        => 'ord18',
	ORD19        => 'ord19',
	ORD20        => 'ord20',
	ORD21        => 'ord21',
	ORD22        => 'ord22',
	ORD23        => 'ord23',
	ORD24        => 'ord24',
	ORD25        => 'ord25',
	ORD26        => 'ord26',
	ORD27        => 'ord27',
	ORD28        => 'ord28',
	ORD29        => 'ord29',
	ORD30        => 'ord30',
	ORD31        => 'ord31',
	ORD32        => 'ord32',
	ORD33        => 'ord33',
	ORD42        => 'ord42',
	ORD43        => 'ord43',
	ORD44        => 'ord44',
	ORD45        => 'ord45',
	ORD46        => 'ord46',
	ORD47        => 'ord47',
	ORD48        => 'ord48',
	ORD49        => 'ord49',
	ORD50        => 'ord50',
	ORD51        => 'ord51',
	ORD52        => 'ord52',
	ORD53        => 'ord53',
	ORD54        => 'ord54',
	ORD55        => 'ord55',
	ORD56        => 'ord56',
	PREVCBREASON => 'prevcbreason',
	PREVCBSTATUS => 'prevcbstatus',
	PTRACK       => 'ptrack',
	READMIT      => 'readmit',
	READYTOGO    => 'readytogo',
	RNTIMER      => 'rntimer',
	RNTIMERSET   => 'rntimerset',
	RNTIMERUSR   => 'rntimerusr',
	ROOMTIMER    => 'roomtimer',
	TSTATUS      => 'tstatus',
	VSDATE       => 'vsdate',
	VSDIA        => 'vsdia',
	VSO2         => 'vso2',
	VSPAIN       => 'vspain',
	VSPULSE      => 'vspulse',
	VSRESP       => 'vsresp',
	VSSYS        => 'vssys',
	VSTEMP       => 'vstemp',
	VSUSER       => 'vsuser',
	VSMAP        => 'vsmap',
	VSMAP_LEVEL  => 'vsmaplevel',
	VSEND_TIDAL  => 'vsendtidal',
	VSEND_TIDAL_LEVEL => 'vsendtidallevel',
	WARD2        => 'ward2',

	# hst only fields
	BILL            => 'bill',
	ETLFLAG         => 'etlflag',
	EXITDATE        => 'exitdate',
	EXITDAY         => 'exitday',
	EXTRANET        => 'extranet',
	FEUN            => 'feun',
	FIRSTDREXTENDER => 'firstdrextender',
	FIRSTRESIDENT   => 'firstresident',
	GTIME           => 'gtime',
	HSTRESULT       => 'hstresult',
	LOSMINS         => 'losmins',
	PATNOTES        => 'patnotes',
	SOUNDEX         => 'soundex',

	# demographics only fields
	GENDER_IDENTITY => 'gender_identity',
	SEXUAL_ORIENTATION => 'sexual_orientation',

  # calculated "fields"
  NAME          => 'name',
  MD            => 'md',
  RN            => 'rn',
  COMMENTS      => 'comments',
  ORDERS        => 'orders',
  DONE          => 'done',
  CALLBACK      => 'callback',
  PMD           => 'pmd',
  EXITSTATUS    => 'exitstatus',
  GENDERAGEDOB  => 'genderagedob',
  WEIGHTHEIGHT  => 'weightheight',
  VSBP          => 'vsbp',
  LOS           => 'los',
  CUSTOM        => 'custom',
  LOOKUP        => 'lookup',
  TRIAGE        => 'ibex',
  EMPTY         => 'empty',

  # some org fields
  CUSTIDLABEL => 'custom_insurance_id_label',
  CUSTSHORTLABEL => 'custom_insurance_short_label',
  DATA_ITEMS => 'data_items',
  EXITCS     => 'exitcs',
  GOTHIE     => 'gothie',
  MAXDEPTS   => 'maxdepts',
  OPTS       => 'opts',
  RESIDENTS  => 'residents',
  STAYLONG   => 'staylong',
  STAYMED    => 'staymed',
  URGCS      => 'urgcs',
  ROOT       => 'root',
  VSCS       => 'vscs',
  JOHNDOE    => 'johndoe',
  JOHNDOEID  => 'johndoeid',
  URGLABEL   => 'urglabel',
  FAXSITE    => 'faxsite',
  TIMERCS    => 'timercs',
  GOTTRIADT  => 'gottriadt',
  COMPLAINTCS => 'complaintcs',
  TRIAGEALERT => 'triagealert',
  MAILROOT   => 'mailroot',
  SMTPSERVER => 'smtpserver',
  SMTPPORT   => 'smtpport',
  MDTPLSITE  => 'mdtplsite',
  SVCCS      => 'svccs',

  # some idx fields
  MISC => 'misc',

  # some idx types
  URGENCY    => 'Z',
  DISPO_TYPE => 'ET',
  DISPO_CODE => 'E',
  RACE_TYPE  => 'R',
  ETHNICITY_TYPE => 'EC',
  GENDER_IDENTITY_TYPE => 'GI',
  SEXUAL_ORIENTATION_TYPE => 'SX',

  # some drs fields
  NUM      => 'num',
  INITIALS => 'init',
  GRID     => 'grid',

  # header bar input parameters
  AERIAL     => 'aerial',
  NO_LINK    => 'no_link',
  CHART_LOCK => 'chart_lock',

  # Constants for Field and Value objects
  #  Input parameters
  CLASS     => 'class',
  PARAMS    => 'params',
  #   Field only
  CELL      => 'cell',
  LABEL     => 'label',
  NOT_TABLE => 'not_table',
  VALUES    => 'values',
  VALUE_TAG => 'value_tag',
  WRAP      => 'wrap',
  #   Value only
  TITLE     => 'title',
  IMAGE     => 'image',
  TEXT      => 'text',
  #  Output types
  HTML  => 'html',
  JSON  => 'json',
  ELEM  => 'IBEX::RenderObject::Element',

  # used for return data keys
  FIELD     => 'field',
  VALUE     => 'value',

  # make some of the constant arrays hash like
  KEY     => 0,
  VAL     => 1,
  DISP    => 2,

  # keys for get_rntimer
  SECONDS => 'seconds',
  DISPLAY => 'display',
  TIMER   => 'timer',

  # keys for get_name
  REVERSE    => 'reverse',
  TRUNCATE   => 'truncate',
  MINI_LABEL => 'for_mini_label',

  # name lengths
  SHORT_LENGTH => 30,
  MINI_LENGTH  => 19,

  # keys for get_comments
  NOTE => 'note',

  # VS related
  VS_SEVERE       => qr/[246]/,
  VS_WARN         => qr/[135]/,
  VS_CLASS_NORM   => 'VSNORM',
  VS_CLASS_WARN   => 'VSWARN',
  VS_CLASS_SEVERE => 'VSSEVERE',

  # used for MD and RN display
  BRACKET   => 'bracket',
  ROUND     => '(init)',
  SQUARE    => '[init]',

  # Results
  ABNORMAL => 'R',

  # Characters
  SPACE     => ' ',
  NULL      => '',
  NEG       => '-',
  YES       => 'Y',
  NO        => 'N',
  YEARS     => 'Y',
  NEWLINE   => 'br',

  # CCD indicators
  CCD_ALLERGY => 'A',  
  CCD_EXTERNAL => 'O',
  CCD_MEDICATION => 'M',
  CCD_PROBLEM_LIST => 'P',
};

use constant ADMIT_FIELDS => [
    ADMITROOM(),
    ADMITAREA(),
];

use constant EXIT_FIELDS => [
    EXITTYPE(),
    EXITCODE(),
];

use constant DISPO_FIELDS => [
    @{EXIT_FIELDS()},
    @{ADMIT_FIELDS()},
];

use constant EXIT_MAP => {
    EXITTYPE() => DISPO_TYPE(),
    EXITCODE() => DISPO_CODE(),
};

use constant NAME_FIELDS => [
    LNAME(),
    FNAME(),
    MNAME(),
    SUFFIX(),
];

use constant MD_FIELDS => [
    DOCTOR(),
    RESIDENT(),
    DREXTENDER(),
    FIRSTDOCTOR(),
];

use constant RN_FIELDS => [
    PRIMARYNURSE(),
    EXTENDER(),
    TRIAGENURSE(),
    CHARGENURSE(),
];

use constant DRS_FIELDS => [
    @{MD_FIELDS()},
    @{RN_FIELDS()},
    VSUSER(),
];

use constant DRS_LOOKUP => {
    DOCTOR()       => { TITLE() => FIRSTDOCTOR() },
    RESIDENT()     => { ORG()   => RESIDENTS(),  BRACKET() => ROUND() },
    DREXTENDER()   => { ORG()   => DREXTENDER(), BRACKET() => SQUARE() },
    PRIMARYNURSE() => {},
    EXTENDER()     => { ORG()   => EXTENDER(),   BRACKET() => ROUND()},
};

use constant PMD_FIELDS => [
    ADMDOC(),
    ATTDOC(),
    REFDOC(),
];

use constant VS_FIELDS => [
    VSBP(),
    VSDIA(),
    VSSYS(),
    VSPULSE(),
    VSRESP(),
    VSTEMP(),
    VSO2(),
    VSPAIN(),
    VSMAP(),
    VSEND_TIDAL(),
];

use constant VS_LEVELS => {
    VSBP()    => ORD11(),
    VSO2()    => ORD23(),
    VSPAIN()  => ORD15(),
    VSPULSE() => ORD12(),
    VSRESP()  => ORD13(),
    VSTEMP()  => ORD14(),
    VSMAP()   => VSMAP_LEVEL(),
    VSEND_TIDAL() => VSEND_TIDAL_LEVEL(),
};

use constant VS_DONE_CLASS => {
    VS_CLASS_NORM()   => 'done_vs_norm',
    VS_CLASS_WARN()   => 'done_vs_outofrange',
    VS_CLASS_SEVERE() => 'done_vs_soutofrange',
};

use constant CALLBACK_FIELDS => [
    { PREVCBSTATUS() => 'Status' }, 
    { PREVCBREASON() => 'Reason' }, 
];

use constant ORDERS_CLASS => {
    'O' => 'order_place',
    'I' => 'order_queue',
    'S' => 'order_sent',
    'D' => 'results_rec',
    'N' => 'work_not_complete',
    'A' => 'specimen_rec',
    'C' => 'order_cancel',
    'Y' => 'order_held',
};

use constant ORDERS_FIELDS => [
    [ ORD0(),  'X' ],
    [ ORD1(),  'L' ],
    [ ORD2(),  'R' ],
    [ ORD3(),  'E' ],
    [ ORD4(),  'N' ],
    [ ORD20(), 'C' ],
    [ ORD22(), 'G' ],
    [ ORD25(), 'D' ],
    [ ORD26(), 'P' ],
    [ ORD30(), 'M' ],
    [ ORD56(), 'A' ],
    [ ORD46(), 'Z' ],
    ORD48(), ORD49(),
    ORD50(), ORD51(),
    ORD52(), ORD53(),
    ORD54(), ORD55(),
];

use constant RULE_LEVEL_MAP => {
    'Y' => 'high',
    'A' => 'low',
};

use constant DONE_FIELDS => [
    # KEY      VAL
    [ ORD5(),  'hpi' ],
    [ ORD6(),  'xray' ],
    [ ORD7(),  'lab' ],
    [ ORD8(),  'ekg' ],
    [ ORD16(), 'flowsheet' ],
    [ ORD17(), 'assessments' ],
    [ ORD18(), 'reassessments' ],
    [ ORD19(), 'procedure' ],
    [ ORD28(), 'final_diagnosis' ],
];

use constant REGISTERED_CLASS => [
    'patient_not_registered',
    'patient_registered1',
    'patient_registered2',
];

use constant DISPLAY_TEXT =>{
    EXITCODE() => 'Disposition',
    EXITTYPE() => 'Disposition Type',
};

use constant RCOPIA_ID_FIELDS => {
  'fname' => 1,
  'lname' => 1,
  'gender' => 1,
  'dob' => 1,
  'zip' => 1,
};

use constant RCOPIA_INFO_FIELDS => {
  %{RCOPIA_ID_FIELDS()},  
  'mname' => 1,
  'suffix' => 1,
  'addr1' => 1,
  'addr2' => 1,
  'city' => 1,
  'state' => 1,
};

use constant RCOPIA_COLS => [
  'rcopia',
  'insurance',
  'rcopia_drug_history',
];

use constant DEMOGRAPHICS_MAP => {
  RACE_TYPE() => RACE(),
  ETHNICITY_TYPE() => ETHNICITY(),
  GENDER_IDENTITY_TYPE() => GENDER_IDENTITY(),
  SEXUAL_ORIENTATION_TYPE() => SEXUAL_ORIENTATION(),
};

use constant DEMOGRAPHICS_LIST => {
  map { $_ => 1 } values %{DEMOGRAPHICS_MAP()}
};

use constant PROVIDERS_DATA => [
  {'triagenurse'      => 'TRIAGE NURSE'},
  {'primarynurse'     => 'PRIMARY NURSE'},
  {'chargenurse'      => 'CHARGE NURSE'},
  {'extender'         => 'EXTENDER'},
  {'resident'         => 'RESIDENT'},
  {'doctor'           => 'ATTENDING PHYSICIAN'},
  {'drextender'       => 'DR. EXTENDER'},
  {'scribe'           => 'SCRIBE'},
  {'care_coordinator' => 'CARE COORDINATOR'},
];

use constant {
  PROVIDERS  => (map {keys %{$_}} @{PROVIDERS_DATA()}),
};

use constant MAX_FIELD_LENGTH => {
  'lname'               => 35,
  'fname'               => 35,
  'mname'               => 20,
  'suffix'              => 4,
  'zip'                 => 10,
  'phone'               => 20,
  'ssn'                 => 9,
  'medrec'              => 20,
  'acctnum'             => 14,
  'person'              => 20,
  'custom_insurance_id' => 25,
  'complaint'           => 80,
  'comment'             => 60,
  'admdoc'              => 30,
  'attdoc'              => 30,
  'refdoc'              => 30,
  'mtamt'               => 5,
  'mtdec'               => 2,
  'ftamt'               => 3,
  'ftdec'               => 2,
  'wtamt'               => 3,
  'wtdec'               => 2,
  'lbamt'               => 3,
  'lbdec'               => 1,
};

BEGIN {
    IBEX::Constants::setup_export();
}

1;
