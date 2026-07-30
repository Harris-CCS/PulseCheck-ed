use strict;

# Package: IBEX::DataItems
#
# Purpose: Object to easily find org.data_items values
#
# Methods: new
#          get
#          get_all
#          get_hash
#          page
#          _reverse_map
#          _valid_item
#          _valid_page
#
# Tests: IBEX_DataItems.t

package IBEX::DataItems;

use IBEX::DB;

# valid page titles
# must be maintained
use constant {
    AMBULANCE_TITLE           => 'AMBULANCE',
    GREET_TITLE               => 'GREET',
    CALL_IN_TITLE             => 'CALL IN',
    TRIAGE_TITLE              => 'FULL TRIAGE',
    ADMISSION_REQUEST_TITLE   => 'ADMISSION REQUEST',
    DISPOSITION_TITLE         => 'DISPOSITION',
    FLOWSHEET_TITLE           => 'FLOWSHEET',
    VITAL_ATTRIBUTES_TITLE    => 'VITAL ATTRIBUTES',
    INSTRUCTIONS_TITLE        => 'INSTRUCTIONS',
    MEDICATION_SERVICES_TITLE => 'MEDICATION SERVICES',
    TRIAGE_STEP_1_TITLE       => 'QUICK TRIAGE STEP 1',
    TRIAGE_STEP_2_TITLE       => 'QUICK TRIAGE STEP 2',
    CARE_COORDINATOR_REQUEST_TITLE => 'CARE COORDINATOR REQUEST',
    PRESCRIPTIONS_TITLE       => 'PRESCRIPTIONS',
};

# valid page names - only alphanumeric chars
# must be maintained
use constant {
    AMBULANCE           => 'Ambulance',
    GREET               => 'Greet',
    CALL_IN             => 'CallIn',
    TRIAGE              => 'Triage',
    ADMISSION_REQUEST   => 'AdmissionRequest',
    DISPOSITION         => 'Disposition',
    FLOWSHEET           => 'Flowsheet',
    VITAL_ATTRIBUTES    => 'VitalAttributes',
    INSTRUCTIONS        => 'Instructions',
    MEDICATION_SERVICES => 'MedicationServices',
    TRIAGE_STEP_1       => 'QuickTriageStep1',
    TRIAGE_STEP_2       => 'QuickTriageStep2',
    CARE_COORDINATOR_REQUEST => 'CareCoordinatorRequest',
    PRESCRIPTIONS       => 'Prescriptions',
};

# valid data items - 32 char limit (db defined)
# must be maintained
use constant {
    ACCT_NUMBER       => 'acctnum',
    ACUITY            => 'acuity',
    ADMDOC            => 'admdoc',
    ALLERGY           => 'allergy',
    ALLERGY_REASON    => 'allergy_reason',
    AMB_SERVICE       => 'amb_service',
    ATTDOC            => 'attdoc',
    BED               => 'bed',
    BIO_TERROR        => 'bio_terror',
    BP                => 'bp',
    CALLBACK          => 'callback',
    CANCEL_REASON     => 'cancel_reason',
    CAREBRIDGE        => 'carebridge',
    CARE_COORD        => 'care_coord',
    CB_OVERRIDE       => 'cb_override',
    CHARGE_NURSE      => 'chargenurse',
    CHARGES           => 'charges',
    COMMENT           => 'comment',
    COMPLAINT         => 'complaint',
    CONDITION         => 'concode',
    CS_INDICATION     => 'cs_indication',
    CUST_INSURANCE_ID => 'custom_insurance_id',
    DAILY_MED_MME     => 'daily_med_mme',
    DIAGNOSIS         => 'diagnosis',
    DISPO_TRANSPORT   => 'd_transport',
    DOB               => 'dob',
    DOCTOR            => 'doctor',
    DOSAGE            => 'dosage',
    DDS_OVERRIDE      => 'dds_override',
    DURATION_OVERRIDE => 'duration_override',
    ETHNICITY         => 'ethnicity',
    ET_CO2            => 'et_co2',
    EUN_AT_END        => 'eun_at_end',
    EXITCODE          => 'exitcode',
    EXTENDER          => 'extender',
    FOLLOWUP          => 'followup',
    GENDER            => 'gender',
	GENDER_IDENTITY   => 'gender_identity',
    HEIGHT            => 'height',
    HGT_WGT_AT_END    => 'hgt_wgt_at_end',
    INDICATION        => 'indication',
    I_AND_I           => 'i_and_i',
    LANGUAGE          => 'language',
    LVL_CHARGE_MD     => 'charge_md',
    LVL_CHARGE_RN     => 'charge_rn',
    LVL_OVERRIDE_REASON => 'lvl_override_reason',
    MAP               => 'map',
    MEDREC            => 'medrec',
    MEDRECON          => 'medrecon',
    NAME_ALERT        => 'name_alert',
    NO_CONSENT        => 'no_consent',
    NOTES             => 'notes',
    NURSE_EXTEND      => 'nurse_extend',
    ORDERS            => 'orders',
    O2_SAT            => 'o2_sat',
    PAIN              => 'pain',
    PAT_ALERT         => 'patalert',
    PAT_HIST          => 'patient_hist',
    PAYMENT           => 'payment',
    PERSON_ID         => 'person_id',
    PHONE             => 'phone',
    PRESENT_PROB      => 'present_prob',
    PRIMARY_NURSE     => 'primarynurse',
    PROB_LIST         => 'prob_list',
    PULSE             => 'pulse',
    RACE              => 'race',
	RATE              => 'rate',
    RATIONALE         => 'rationale',
    REFDOC            => 'refdoc',
    REG_READY         => 'reg_ready',
    REPEAT            => 'repeat',
    RESIDENT          => 'resident',
    RESP              => 'resp',
    ROUTE             => 'route',
    SCHEDULE          => 'schedule',
    SCRIBE            => 'scribe',
	SEXUAL_ORIENTATION => 'sexual_orientation',
    SIGNATURE_MD      => 'signature_md',
    SIGNATURE_RN      => 'signature_rn',
    SOURCE            => 'source',
    SSN               => 'ssn',
    TEMP              => 'temp',
    TRIAGE_NOTES      => 'triagenotes',
    TRIAGE_NURSE      => 'triagenurse',
    TRIAGE_TRANSPORT  => 'transcode',
    URGENCY           => 'urgency',
    VITALS            => 'vitals',
    VITALS_AT_END     => 'vitals_at_end',
    WEIGHT            => 'weight',
    ZIP               => 'zip',
};

# page name to integer map
# must be maintained
use constant PAGEMAP => {
    AMBULANCE()           => 1,
    GREET()               => 2,
    CALL_IN()             => 3,
    TRIAGE()              => 4,
    ADMISSION_REQUEST()   => 5,
    DISPOSITION()         => 6,
    FLOWSHEET()           => 7,
    VITAL_ATTRIBUTES()    => 8,
    INSTRUCTIONS()        => 9,
    MEDICATION_SERVICES() => 10,
    TRIAGE_STEP_1()       => 11,
    TRIAGE_STEP_2()       => 12,
    CARE_COORDINATOR_REQUEST() => 13,
    PRESCRIPTIONS()       => 14,
};

use constant CUSTOM_INDICATOR_PAGES => [
    2,
    3,
    4,
    5,
    6,
    11,
    12,
    13,
];

# Method:  new
# Purpose: Create a new IBEX::DataItems object
# Params:  0: hashref with optional keys data_items, site, page (must contain data_items or site)
# Returns: self
sub new {
    my $class = shift;
    my $input = (ref $_[0] eq ref {}) ? shift : '';

    die "Input data missing.\n" unless ($input && ($input->{'site'} || $input->{'data_items'}));
    my $data_items = ( exists $input->{'data_items'} ) ? $input->{'data_items'}: {};
    unless ( keys %{$data_items} ) {
        my $site = ( exists $input->{'site'} ) ? $input->{'site'}: '';
        my $DB = IBEX::DB->allocate($input->{'db'});
        my $map = _reverse_map();
        while (my $res = $DB->select_rows('SELECT * FROM data_items where site = ?',$site)) {
            $data_items->{$map->{$res->{'type'}}}->{$res->{'name'}} = $res->{'value'};
        }
        die "Data items not found.\n" unless (keys %{$data_items});
    }

    my $self = {'data_items' => $data_items};
    bless($self, $class);

    $self->page($input->{'page'});
    return $self;
}

# Method:  get
# Purpose: Gets the data item requested
# Params:  0: Data item name
#          1: One of the page constants (optional)
# Returns: Data item value
sub get {
    my $self = shift;
    my $item = shift;
    my $page = shift || $self->page;

    die "$page is not a valid page.\n" if (!$self->_valid_page($page));
    die "$item is not a valid item for $page.\n" if (!$self->_valid_item($item,$page));

    return $self->{'data_items'}->{$page}->{$item};
}

# Method:  get_all
# Purpose: Returns the data items hash
# Params:  None
# Returns: hashref of data items for all pages
sub get_all {
    my $self = shift;

    return $self->{'data_items'};
}

# Method:  get_hash
# Purpose: Creates a hash table for the requested page
# Params:  0: One of the page constants (optional if page is set)
# Returns: hashref of data items for the requested page
sub get_hash {
    my $self = shift;
    my $page = shift || $self->page;

    my $hash = {};
    if ($self->_valid_page($page)) {
        foreach my $item (keys %{$self->{'data_items'}->{$page}}) {
            $hash->{$item} = $self->get($item,$page);
        }
    }
    return $hash;
}

# Method:  page
# Purpose: Set or get the requested page constant
# Params:  0: One of the page constants (optional)
# Returns: current page constant
sub page {
    my $self = shift;
    my $page = shift;

    if ($self->_valid_page($page)) {
        $self->{'page'} = $page;
    }
    return $self->{'page'};
}

# Method:  _reverse_map
# Purpose: Creates hashref of inverse of PAGEMAP constant for data_items.type db access
# Params:  None
# Returns: hashref of integers to page names
sub _reverse_map {
    my %hash;
    while (my ($key,$value) = each %{PAGEMAP()}) {
        $hash{$value} = $key;
    }

    return \%hash;
}

# Method:  _valid_item
# Purpose: Checks if parameter is a valid item name
# Params:  0: Item name string
#          1: One of the page constants (optional)
# Returns: True or False
sub _valid_item {
    my $self = shift;
    my $item = shift;
    my $page = shift || $self->page;

    return ($item && $page && exists PAGEMAP->{$page});
}

# Method:  _valid_page
# Purpose: Checks if parameter is a valid page name
# Params:  0: Page name string
# Returns: True or False
sub _valid_page {
    my $self = shift;
    my $page = shift;

    return ($page && exists PAGEMAP->{$page});
}

1;
