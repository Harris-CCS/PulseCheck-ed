use strict;

# Package: IBEX::EMR::XML
#
# Purpose: Generate an XML view of the Chart
#
# Methods: new
#          add_to_patient_list
#          make_one_med_svc
#          output
#          process_patients
#
#          _address_lookup
#          _build_medication_service_content
#          _close_tag
#          _escape
#          _generate_vital_sign_attribute_xml
#          _get_nct_sequences
#          _get_proper_vital_sign_type
#          _get_vital_sign_attribute_info
#          _idx_alt_dispo_lookup
#          _idx_id_lookup
#          _idx_info
#          _idx_lookup
#          _idx_misc_lookup
#          _idx_name_lookup
#          _idx_with_other_info
#          _make_abnormal
#          _make_allergies_and_meds
#          _make_block_and_attribs
#          _make_diagnoses
#          _make_documents_and_forms
#          _make_flowsheet
#          _make_header
#          _make_images
#          _make_med_svc
#          _make_orders
#          _make_order_results
#          _make_patient_info
#          _make_prescription
#          _make_problem_list
#          _make_signatures
#          _make_site_info
#          _make_tag
#          _make_tag_and_attribs
#          _make_timers
#          _make_user
#          _pat_demographics
#          _pat_id_lookup
#          _pat_indicators_lookup
#          _pat_info
#          _process_markup
#          _race_info
#          _reset
#          _rxcui_description_lookup
#          _setup_caches
#          _setup_org
#          _staff_lookup
#          _strip_markup
#          _username
#          _write_chart_view
#
# Tests: IBEX_EMR_XML.t
#        ibex5l_xml_schema.t

package IBEX::EMR::XML;

use parent 'IBEX::EMR';


use IBEX::AlgMed;
use IBEX::DB;
use IBEX::DrugDB;
use IBEX::Escape;
use IBEX::Time;
use IBEX::EMR qw(_add_error _is_invalid_db _is_invalid_site get_errors get_last_error);
use IBEX::EMR::Line;
use IBEX::FinalDiagnosis;
use IBEX::Formulary;
use IBEX::Medication;
use IBEX::Patient::Meds::MedSvc;
use IBEX::ProblemList;
use IBEX::Results;
use IBEX::CustomIndicators;
use IBEX::Indication::Actions;
use IBEX::DurationOverride::Actions;

use MIME::Base64;
use XML::Simple;

require 'lib31.ibx';
require 'lib34.ibx';

use constant {

  # Constants defining pat/hst table columns for types of codes
  ADMIT     => 'admitcode',
  CONDITION => 'concode',
  DTRANS    => 'dtranscode',
  EXIT      => 'exitcode',
  EXIT_TYPE => 'exittype',
  FOLLOW    => 'follow',
  LANGUAGE  => 'language',
  PROBLEM_LIST  => 'problemlist',
  PROBLEM_LIST_TYPE  => 'PL',
  PAY       => 'paycode',
  RACE      => 'race',
  TTRANS    => 'ttranscode',
  URGENCY   => 'eun',
  ETHNICITY => 'ethnicity',

  # demographics only fields
  GENDER_IDENTITY => 'gender_identity',
  SEXUAL_ORIENTATION => 'sexual_orientation',
  DEMO_OTHER_CODE => 'OTH',

  # Columns to pull from pat/hst
  # (gender_system is probably not necessary; the XML seems to only be interested in the gender,
  # but just in case someone ends up running the result through IBEX::Patient)
  COLUMNS => 'site,medrec,acctnum,lname,fname,mname,suffix,person,ibex,gender,gender_system,
              dob,zip,complaint,weight,height,ssn,admitarea,follow,admitroom,
              phone,ttranscode,admdoc,attdoc,refdoc,admid,attid,refid,eun,
              extender,primarynurse,chargenurse,triagenurse,doctor,resident,
              concode,exitcode,exittype,admitcode,language,paycode,dtranscode,acuity,
              drextender,withdraw,dept,ward,bmi,age,ageunits,unit,
              custom_insurance_id',

  # Escape flags
  NOESCAPE => 1,
  ESCAPE   => 0,

  # Constants defining idx types for vitals attributes
  VITALS_BP    => 'VB',
  VITALS_O2    => 'VO',
  VITALS_PAIN  => 'VS',
  VITALS_PULSE => 'VP',
  VITALS_RESP  => 'VR',
  VITALS_TEMP  => 'VT',
  VITALS_MAP   => 'VM',
  VITALS_END_TIDAL => 'END_TIDAL',

  # Database entry status flags
  DB_INACTIVE => 'I',
  DB_ACTIVE   => 'A',

  # Order status
  ORDER_CANCELED => 'I',
  TASK_DONE      => 'Z',

  # XML output version
  IVERSION => '1',

  # XML tags used in output.  Tags only, not attributes.
  ATTRIBUTE_ID   => 'attribute_id',
  ATTRIBUTE_NAME => 'attribute_name',
  CHART          => 'chart',
  DATA           => 'data',
  DESC           => 'desc',
  ENTRY          => 'entry',
  ENTRY_TEXT     => 'entry_text',
  ERROR          => 'error',
  FIELD          => 'field',
  FIELD_GROUP    => 'field_group',
  FLOWSHEET      => 'flowsheet',
  IMAGE          => 'image',
  IMAGES         => 'images',
  INACTIVE_ENTRY => 'inactive_entry',
  MEDICAL_CHART  => 'ibex_medical_chart',
  MEDICAL_CHARTS => 'ibex_medical_charts',
  NAME           => 'name',
  TEXT           => 'text',
  UNIT           => 'unit',
  VALUE          => 'value',
  SIGNATURES     => 'signatures',
  SIGNED         => 'signed_entries',
  SIGNED_ENTRY   => 'signed_entry',
  UNSIGNED       => 'unsigned_entries',
  UNSIGNED_ENTRY => 'unsigned_entry',

  # Document type constants
  PATIENT_DOC => 'D',
  PDF_FORM    => 'I',

  # idx column names for lookups
  NAME => 'name',
  ID   => 'id',
  ALT_CODE => 'misc',

  # trx services
  SERVICE_ADM_DIAG        => 203,
  SERVICE_CPT             => 220,
  SERVICE_DOCS_AND_FORMS  => 5000,
  SERVICE_FINAL_DIAG      => 201,
  SERVICE_ICD             => 200,
  SERVICE_PRO_FINAL_DIAG  => 301,
  SERVICE_PRO_ICD         => 300,
  SERVICE_RN_ORDER        => 230,
  SERVICE_RN_TIMER_CHARTS => 100,
  SERVICE_RN_TIMER_FS     => 400,
  SERVICE_RN_TIMER_NOTES  => 200,
  SERVICE_RN_TIMER_REMOVE => 210,
  SERVICE_SVC             => 210,
  SERVICE_TIMERS_LIMIT    => 1000,
  SERVICE_DIG_SIG         => 302,

  # trx types
  TRX_AUTO_TIMERS   => 'S',
  TRX_CHARGE_CODES  => 'Q',
  TRX_IMAGES        => 'K',
  TRX_MANUAL_TIMERS => 'T',
  TRX_RN_TIMERS     => 'R',
  TRX_DIG_SIG       => 'I',

  # alg types
  ALG_ALLERGY_TYPE    => 'A',
  ALG_MEDICATION_TYPE => 'M',

  # Chart markup constants for data within chart lines
  # Name side markup positions
  NAME_CHARGE_BY_DOC => 2,
  NAME_CHART_WRITER  => 0,
  NAME_CLINICAL_ID   => 4,
  NAME_JAVASCRIPT    => 1,
  NAME_MDM           => 5,
  NAME_RISK          => 3,

  # Value side markup positions
  VALUE_ABNORMAL      => 2,
  VALUE_CHARGE_BY_DOC => 1,
  VALUE_CLINICAL_ID   => 3,
  VALUE_LMRP          => 5,
  VALUE_MDM           => 6,
  VALUE_RISK          => 4,
  VALUE_VERBAGE       => 0,

  # Error messages
  ERR_ERROR_FILE_CONVERT      => 'error converting file',
  ERR_FAILED_CHART_LINES      => 'failed to retrieve chart lines',
  ERR_FAILED_SOURCE_FILE_OPEN => 'failed to open source file',
  ERR_FAILED_DOC_FILE_OPEN    => 'failed to open temp file',
  ERR_FAILED_DOC_FILE_CREATE  => 'failed to create temp file',
  ERR_FAILED_FILE_CONVERT     => 'failed to convert file',

  # Images
  IMAGE_TITLE => 'image_title',
};

# Hash table that defines the idx type for each code and the org table column
# that specifies the code sharing site for each code.
use constant CODES => {
  ADMIT()        => { 'type' => 'A',          'share' => 'admitcs' },
  CONDITION()    => { 'type' => 'D',          'share' => 'concs' },
  DTRANS()       => { 'type' => '5',          'share' => 'dtrancs' },
  EXIT()         => { 'type' => 'E',          'share' => 'exitcs' },
  EXIT_TYPE()    => { 'type' => 'ET',         'share' => 'exitcs' },
  FOLLOW()       => { 'type' => 'AQ',         'share' => 'callbackcs' },
  IMAGE_TITLE()  => { 'type' => 'AJ',         'share' => 'imgtlcs' },
  LANGUAGE()     => { 'type' => 'L',          'share' => 'langcs' },
  PROBLEM_LIST() => { 'type' => 'PL',         'share' => 'problemlistcs' },
  PAY()          => { 'type' => 'F',          'share' => 'paycs' },
  RACE()         => { 'type' => 'R',          'share' => 'racecs' },
  ETHNICITY()    => { 'type' => 'EC',         'share' => 'ethnicitycs' },
  GENDER_IDENTITY() => { 'type' => 'GI',      'share' => GENDER_IDENTITY() }, # share not used
  SEXUAL_ORIENTATION() => { 'type' => 'SX',   'share' => SEXUAL_ORIENTATION() }, # share not used
  TTRANS()       => { 'type' => '6',          'share' => 'ttrancs' },
  URGENCY()      => { 'type' => 'Z',          'share' => 'urgcs' },
  VITALS_BP()    => { 'type' => VITALS_BP,    'share' => 'vscs' },
  VITALS_O2()    => { 'type' => VITALS_O2,    'share' => 'vscs' },
  VITALS_PAIN()  => { 'type' => VITALS_PAIN,  'share' => 'vscs' },
  VITALS_PULSE() => { 'type' => VITALS_PULSE, 'share' => 'vscs' },
  VITALS_RESP()  => { 'type' => VITALS_RESP,  'share' => 'vscs' },
  VITALS_TEMP()  => { 'type' => VITALS_TEMP,  'share' => 'vscs' },
  VITALS_MAP()   => { 'type' => VITALS_MAP,   'share' => 'vscs' },
  VITALS_END_TIDAL() => { 'type' => VITALS_END_TIDAL, 'share' => 'vscs'},
};

# Defines valid lookup types for idx, and is also used to define the lookup
# key column and lookup value column to use for idx info caches
use constant IDX_LOOKUPS => {
  ID()   => NAME(),
  NAME() => ID(),
  ALT_CODE() => ID(),
};

# The order of these is important.  It corresponds to the order in which
# vitals will appear in a Flowsheet line in the chart.  Changing the order
# will break things, but it won't be obvious until a client finds it.
#  --- IGNORE Time, placeholder b/c our chart sucks -> new vital sign types will be appended after Time
use constant ATTRIBUTE_ID_MAP => [
  VITALS_BP, VITALS_PULSE, VITALS_RESP, VITALS_TEMP, VITALS_PAIN, VITALS_O2, 'Time', VITALS_MAP, VITALS_END_TIDAL,
];

# TODO: stop the madness
use constant VS_INFO => {
  'BP'       => {'db' => 'BP',            'xml' => 'BP',            'desc' => 'Blood Pressure (Systolic/Diastolic)', 'unit' => 'mmHg'},
  'O2'       => {'db' => 'O2 Sat',        'xml' => 'O2',            'desc' => 'O2 Saturation',                       'unit' => '%'},
  'Pain'     => {'db' => 'Pain',          'xml' => 'PAIN',          'desc' => 'Pain',                                'unit' => ''},
  'Pulse'    => {'db' => 'Pulse',         'xml' => 'PULSE',         'desc' => 'Pulse',                               'unit' => 'BPM'},
  'Resp'     => {'db' => 'Resp',          'xml' => 'RESP',          'desc' => 'Respiration',                         'unit' => 'breaths per minute'},
  'Temp'     => {'db' => 'Temp',          'xml' => 'TEMP',          'desc' => 'Temperature',                         'unit' => 'F'},
  'MAP'      => {'db' => 'MAP',           'xml' => 'MAP',           'desc' => 'MAP',                                 'unit' => 'mmHg'},
  'EndTidal' => {'db' => 'End-Tidal CO2', 'xml' => 'END-TIDAL CO2', 'desc' => 'End-Tidal CO2',                       'unit' => 'mmHg'},
};

my %triage_from_db;
for my $vs_key (keys %{VS_INFO()}) {
  $triage_from_db{uc VS_INFO()->{$vs_key}->{'db'}} = $vs_key;
}

# Map chart line elements to XML attribute values in header lines
use constant HEADER_DEF => [
  { 'element_name' => 'timestamp',       'emr_field' => 'sys_time' },
  { 'element_name' => 'user',            'emr_field' => 'user' },
  { 'element_name' => 'entry_timestamp', 'emr_field' => 'user_time' },
  { 'element_name' => 'losecs',          'emr_field' => 'losecs' },
];

# Field definitions for chart entries.  These are built as a list to maintain
# order in case it is important
use constant FIELD_DEF => [
  { 'tag_name' => 'entry_id',    'emr_field' => 'nct' },
  { 'tag_name' => 'section',     'emr_field' => 'section' },
  { 'tag_name' => 'sub_section', 'emr_field' => 'part' },
];

# Chart entry markup that can be skipped
use constant SKIPMARKUP => {
  'M' => 1,
  'N' => 1,
  'G' => 1,
  'g' => 1,
  'L' => 1,
  'm' => 1,
};

# Chart nct nums that can be skipped
use constant SKIPNUMS => {
  IBEX::EMR::NCT_FLOWSHEET_VS() => 1,
  IBEX::EMR::NCT_FLOWSHEET()    => 1,
};

# Timer service names
use constant TIMER_SERVICES => {
  SERVICE_RN_TIMER_CHARTS() => 'charts',
  SERVICE_RN_TIMER_NOTES()  => 'notes',
  SERVICE_RN_TIMER_REMOVE() => 'remove from ER',
  SERVICE_RN_TIMER_FS()     => 'flowsheet',
};

# Billing types
use constant BILLTYPE => {
  'C' => 'CPT',
  'P' => 'ICD9 Primary',
  'I' => 'ICD9 Secondary',
  'S' => 'SVC',
  'X' => 'GRP',
};

# Order types
use constant OTYPE => {
  SERVICE_ICD()            => 'ICD',
  SERVICE_FINAL_DIAG()     => 'Final Diagnosis',
  SERVICE_ADM_DIAG()       => 'Admitting Diagnosis',
  SERVICE_SVC()            => 'SVC',
  SERVICE_CPT()            => 'CPT',
  SERVICE_RN_ORDER()       => 'Custom Nurse Order',
  SERVICE_PRO_ICD()        => 'Profee ICD',
  SERVICE_PRO_FINAL_DIAG() => 'Profee Final Diagnosis',
};

# nct table sequence fields to read and display
use constant NCT_SEQ => [
  'dseq',  'nseq',  'sseq',  'aseq', 'fseq',  'pseq',  'p2seq',
  'p3seq', 'p4seq', 'p5seq', 'p6seq', 'p7seq', 'p8seq',
  'iseq', 'i2seq', 'i3seq', 'i4seq', 'hseq',
];

# drs table fields to read and display (drs.column => display)
use constant DRS_FIELDS => {
  'last' => 'last',
  'first' => 'first',
  'num' => 'num',
  'hospid' => 'hospid',
  'npi' => 'npi',
  'init' => 'init',
  'mln' => 'medical_license',
  'dea' => 'dea',
  'hospid2' => 'Second_ID',
  'type' => 'type',
  'ordonly' => 'ordonly',
};

# Default values for staff
use constant DEFAULT_STAFF => {
  'num'   => 0,
  'first' => 'System',
  'last'  => 'System',
  'init'  => 'System',
};

# Default values for medication service status descriptions
use constant MEDSVC_STATUS => {
  'give'          => 'Given',
  'ack'           => 'Acknowlegement',
  'hold'          => 'Held',
  'unhold'        => 'Unheld',
  'discontinued'  => 'DiscontinuedOrdered',
  'discontinue'   => 'Discontinue',
};
# Demographic Code sets with code sharing not residing in org table
use constant DEMO_CODE_SHARE => [
  GENDER_IDENTITY,
  SEXUAL_ORIENTATION,
];

# Lazy lookups (with caching) are performed on drs entries.  Values are cached
# in this hash table.  Include values for an empty entry and drs.num 0
our %STAFF = (
  0  => DEFAULT_STAFF,
  '' => DEFAULT_STAFF,
);

# Cache results of certain routines that are called repeatedly
our (%STAFF_TAGS, %TAGS, %ESCAPED_VALUES, %MARKUPS) = ();

# Method:  new
#
# Purpose: Create a new IBEX::EMR::XML object
#
# Params:  0: User number
#          1: Site number
#          2: Database handle
#          3: Options hash ref
#             Keys supported:
#               'patient_list': Reference to a list of ibex numbers to process
#               'org':          Reference to a hash of org table information
#               'sdk':          Flag set when object is being used by the SDK
#
# Returns: A new IBEX::EMR::XML object
sub new {
  my $class = shift;

  my ($user, $site, $db, $options) = @_;

  # Make sure we were given valid-looking site, user number, and options hash ref
  if (_is_invalid_site($site) ||
      $user !~ /^\d+$/ ||
      (defined $options && ref($options) ne ref {})) {
    _add_error(IBEX::EMR::INVALID_PARAMS());
    return;
  }

  if (_is_invalid_db($db)) {
    $db = IBEX::DB->create();
  }

  my $self = { 'user' => $user,
               'site' => $site,
               'db'   => $db,
  };

  bless $self, $class;

  # Set patient list if provided and in the proper form (list ref)
  if (exists $options->{'patient_list'} &&
      ref $options->{'patient_list'} eq ref []) {
    $self->add_to_patient_list(@{ $options->{'patient_list'} });
  }

  # Setup org table information
  $self->_setup_org($options, $site);

  # SDK
  $self->{'sdk'} = $options->{'sdk'};

  my $drugdb = IBEX::DrugDB->new($self->{'org'}->{$site}, $db);
  $self->{'drugdb'}->{$site} = $drugdb;
  ( $self->{'main_drug_code_mnemonic'}, $self->{'main_drug_code_tag'} ) = lc $drugdb->main_drug_code_mnemonic();
  $self->{'main_drug_code_mnemonic'} = $self->{'main_drug_code_tag'} if $self->{'main_drug_code_tag'};

  # Get drug categories and subcategories for meds
  my @categories = @{$drugdb->get_categories()};
  foreach my $category (@categories) {
    $self->{'drug_categories'}{ $category->{'sub_cat'} || $category->{'cat'} } = [$category->{'name'}, $category->{'cat'}];
  }

  # Initial setup of some caches
  $self->_setup_caches();

  $self->_reset();

  return $self;
}

# Method:  add_to_patient_list
#
# Purpose: Add one or more ibex numbers to the list of patients to process
#          and generate XML output.  Any list value that is not 14 digits
#          will not be added to the patient list.
#
# Params:  0+: List of ibex numbers
#
# Returns: None
sub add_to_patient_list {
  my ($self, @patient_ibex_nums) = @_;

  push(@{ $self->{'patient_list'} }, (grep { /^\d{14}$/ } @patient_ibex_nums));

  return;
}

# Method:  output
#
# Purpose: Output the chart XML generated by process_patients.  Outputs to
#          STDOUT by default but return a reference to an XML::Simple object's
#          XMLin result hash if provided with an XML::Simple object instance.
#
#          If process_patients has not been called previously, or if ibex
#          numbers remain in patient_list, this routine will call
#          process_patients to ensure that output contains chart XML for all
#          patients in the list.
#
# Params:  0: Output method (optional).
#
#             If an XML::Simple object reference is provided, this means that
#             output() will call XML::Simple::XMLin() on the XML output
#             generated and return a reference to the resulting hash.
#
#             If a reference to a scalar is provided, the output will be
#             appended to that scalar.
#
#             If nothing is provided, the output prints to STDOUT
#
# Returns: Depends on input parameter.  Either an XML hash ref or nothing.
sub output {
  my ($self, $output_to) = @_;

  # Make sure all patients in the list are processed
  if (@{ $self->{'patient_list'} } > 0) {
    $self->process_patients();
  }

  my $xml = join('',
    '<?xml version = "1.0" encoding="ISO-8859-1"?>',
    "\n",
    $self->_make_tag_and_attribs(MEDICAL_CHARTS, 'count', ($self->{'patient_count'} || 0), 'version', IVERSION),
    @{ $self->{'XML'} },
    $self->_make_tag_and_attribs('/' . MEDICAL_CHARTS),
  );

  # Handle XML::Simple::XMLin hash ref return
  if (ref($output_to) eq 'XML::Simple') {
    $self->_reset();
    return $output_to->XMLin($xml);

  # Append to a scalar
  } elsif (ref($output_to) eq ref(\'')) { #'
    ${$output_to} .= $xml;

  # Or just print the XML to STDOUT
  } else {

    # Only print the Content-type and Cache-control headers when printing
    # to STDOUT after a web request
    if ($ENV{'REQUEST_METHOD'} =~ /\S/) {
      print 'Content-type: text/xml', "\n", IBEX::MasterPage::Constants::HTTP_NO_CACHE(), "\n\n";
    }
    print $xml;
  }
  $self->_reset();

  return;
}

# Method:  process_patients
#
# Purpose: Generate the chart XML output for each patient in the patient list
#
# Params:  None
#
# Returns: None
sub process_patients {
  my $self = shift;

  foreach (@{ $self->{'patient_list'} }) {

    # Patient is most likely in hst, so attempt to find them there first
    my $pat = $self->{'db'}->select_row(
      "SELECT " . COLUMNS . ",exitdate
                                         FROM hst
                                         WHERE site > 0 AND ibex=?", $_
    );
    unless ($pat->{'site'}) {
      $pat = $self->{'db'}->select_row(
        "SELECT " . COLUMNS . ",ord21,naalert,ord31,ptrack,ord33,bed
                                   FROM pat WHERE ibex=? AND site > 0", $_
      );
      next unless $pat->{'site'};
    }

    my (@xml, @dats, $errors, @active_dats);
    $self->_setup_org(undef, $pat->{'site'});
    $self->_setup_caches();

    push(@xml,
      $self->_make_tag_and_attribs(MEDICAL_CHART,
        'site',      $pat->{'site'},
        'site_name', $self->{'org'}->{$pat->{'site'}}->{'name'},
        'medrec',    $pat->{'medrec'},
        'acctnum',   $pat->{'acctnum'},
        'lname',     $pat->{'lname'},
        'fname',     $pat->{'fname'},
        'mname',     $pat->{'mname'},
        'suffix',    $pat->{'suffix'},
        'person',    $pat->{'person'},
        'ibex',      $pat->{'ibex'},
        'custom_insurance_id', $pat->{'custom_insurance_id'},
      ),
      $self->_make_tag_and_attribs(CHART),
    );
    $self->{'patient_count'}++;

    my $EMR = IBEX::EMR->new($pat->{'site'}, $pat->{'ibex'}, {'idb' => $self->{'db'}});


    # Only increment patient count and write a chart view if we got an EMR
    # object back
    if ($EMR) {
      $self->_write_chart_view($EMR);
      @dats = @{ $EMR->get_emr_lines() };

      ## if we need to remove repeating phrases, we have to load the phrases first
      $EMR->setup_repeating_phrases($self->{'org'}->{$pat->{'site'}}->{'nctcs'});
    } else {
      $errors++;
      push(@xml, $self->_make_block_and_attribs(ESCAPE, ERROR, '', 'error', IBEX::EMR::get_last_error(),));
    }

    # Store an error if we do not have any chart lines
    unless (@dats) {
      $errors++;
      push(@xml, $self->_make_block_and_attribs(ESCAPE, ERROR, '', 'error', ERR_FAILED_CHART_LINES,));
    }

    my (@flowsheets, %flowsheet_attributes);
    foreach my $dat (@dats) {

      # Store active flowsheet entries and their attributes
      if ($dat->{'nct'} eq IBEX::EMR::NCT_FLOWSHEET() ||
          $dat->{'nct'} eq IBEX::EMR::NCT_FLOWSHEET_VS()) {
        if ($dat->{'section'} eq IBEX::EMR::SECT_FLOWSHEET_ATTRIB()) {
          $flowsheet_attributes{ $dat->{'chart_xref'} } = IBEX::EMR::Line->new($dat)->data();
        } else {
          push(@flowsheets, $dat);
        }
      }

      # SKIPNUMS is not used until after flowsheet and vital signs entries are
      # processed, because those entries are modified to generate XML and we do
      # not want to use their content directly from the chart
      next if SKIPNUMS->{ $dat->{'nct'} } || $dat->{'status'} eq IBEX::EMR::INACTIVE();

      # Generate a common output format to fix entries that were improperly formatted
      if ( $dat->{'nct'} eq IBEX::EMR::NCT_PRESCRIPTION() && $dat->{'part'} ne 'NOTES' ) {
        my $parsed_line = IBEX::EMR::Line->new($dat);
        my @data_segments = @{$parsed_line->data()};
        if (@data_segments == 1) {
          my $value = $data_segments[0]->value();
          $value =~ s/=Quantity/ : Quantity/;
          $data_segments[0]->value($value);
          $parsed_line->data(\@data_segments);
          $dat->{'data'} = $parsed_line->emr_line()->{'data'};
        }
      }

      if ( $dat->{'nct'} eq IBEX::EMR::NCT_INSTRUCTION() && ($dat->{'part'} eq 'PROCEDURES AND TESTS' || $dat->{'part'} eq 'INSTRUCTIONS') ) {
        my $text = IBEX::Escape::chart_unescape( $dat->{'data'} );
        $text =~ s!<BR>!\n!g;       # fix HTML new lines
        $text =~ s!\n\n!\n!g;       # double new lines to single (3 should become 2)
        $text =~ s!<SPAN[^>]*>|!!g; # remove HTML attempts to bold text
        $text =~ s!</SPAN>!!g;
        $text =~ s!\e[^\| ]*!!g;    # remove PCL background gray elementsb(always followed by a | or space
        $dat->{'data'} = $text;
      }

      push(@xml, $self->_make_tag_and_attribs(ENTRY, 'num', $dat->{'nct'}), $self->_make_header($dat),);

      my %seqs = %{ $self->_get_nct_sequences($pat, $dat) };
      my $hseq = $seqs{'hseq'};
      delete $seqs{'hseq'};

      foreach (@{ FIELD_DEF() }) {
        my $tag_name  = $_->{'tag_name'};
        my $emr_field = $_->{'emr_field'};

        if ($tag_name eq 'entry_id') {
          push(@xml,
               $self->_make_tag_and_attribs($tag_name, %seqs),
               $self->_escape($dat->{$emr_field}),
               $self->_make_tag_and_attribs("/$tag_name"),
              );
        } elsif ($tag_name eq 'sub_section') {
          push(@xml,
               $self->_make_tag_and_attribs($tag_name, 'hseq', $hseq),
               $self->_escape($dat->{$emr_field}),
               $self->_make_tag_and_attribs("/$tag_name"),
              );

        } else {
          push(@xml, $self->_make_tag($tag_name, $dat->{$emr_field}));
        }
      }

      if ($dat->{'nct'} eq IBEX::EMR::NCT_FORM()) {
        push(@xml, $self->_make_abnormal(IBEX::CHARTING::formdata($dat->{'data'}, 'xml')));
      } else {
        push(@xml, $self->_process_markup($dat, $EMR));
      }
      push(@xml, $self->_make_tag_and_attribs('/' . ENTRY));
    }

    push(@xml, $self->_make_tag_and_attribs('/' . CHART));

    # Don't bother doing other sections if errors occurred
    unless ($errors) {
      push(@xml,
        $self->_make_allergies_and_meds($pat),
        $self->_make_prescription($pat),
        $self->_make_med_svc($pat),
        $self->_make_site_info($self->{'org'}->{$pat->{'site'}}),
        $self->_make_patient_info($pat),
        $self->_make_timers($pat),
        $self->_make_problem_list($pat),
        $self->_make_diagnoses($pat),
      );

      # Process Flowsheet entries
      if (@flowsheets) {
        push(@xml, $self->_make_flowsheet(\@flowsheets, \%flowsheet_attributes, $pat->{'site'}));
      }

      push(@xml,
        $self->_make_images($pat),
        $self->_make_orders($pat),
        $self->_make_order_results($pat),
        $self->_make_documents_and_forms($pat),
		$self->_make_signatures($pat),
      );
    }

    push(@{ $self->{'XML'} }, @xml, $self->_make_tag_and_attribs('/' . MEDICAL_CHART));
  }

  $self->{'patient_list'} = [];

  return;
}

# Method:  _escape
#
# Purpose: Remove/convert characters in a scalar to prevent the scalar
#          breaking the XML output
#
# Params:  0: Scalar to process
#
# Returns: Processed scalar
sub _escape {
  my ($self, $value) = @_;

  my $key = $value;
  unless(exists($ESCAPED_VALUES{$key})) {
    $value = IBEX::Escape::xml_escape($value, !$self->{'sdk'});
    $value =~ s/\s+$//;
    $ESCAPED_VALUES{$key} = $value;
  }

  return $ESCAPED_VALUES{$key};
}

# Method:  _get_nct_sequences
#
# Purpose: Return all of the necessary sequencing information for a given
#          num and hname combination for an entry in the nct table
#
# Params:  0: Patient information hash ref
#          1: Chart line hash ref
#
# Returns: Reference to a hash of sequencing information
sub _get_nct_sequences {
  my ($self, $pat, $dat) = @_;

  # Med Services and Prescriptions entries with parts that contain lowercase
  # letters, or any Current Meds entries, do not have sequencing information in
  # nct so we want to ignore the part name when doing a lookup
  my $dat_part;
  if (($dat->{'nct'} == IBEX::EMR::NCT_MEDICATIONS()) ||
      (($dat->{'nct'} == IBEX::EMR::NCT_MED_SVC() ||
        $dat->{'nct'} == IBEX::EMR::NCT_RX()) &&
        $dat->{'part'} =~ /[a-z]/)) {
    $dat_part = '';
  } else {
    $dat_part = $dat->{'part'};
  }

  my $lookup_site = $self->{'org'}->{$pat->{'site'}}->{'nctcs'};

  unless (exists $self->{'sequence_cache'}->{$lookup_site}->{$dat->{'nct'}}) {
    $self->{'sequence_cache'}->{$lookup_site}->{$dat->{'nct'}} = {};

    # Read all entries for this nct num, since there is seldom only one nct.num
    # instance in a patient's chart.
    my $sql = "SELECT num,hname," . join(',', @{ NCT_SEQ() }) . " FROM nct WHERE site=? AND num=?";
    while (my $seq = $self->{'db'}->select_rows($sql, $lookup_site, $dat->{'nct'})) {

      my $hname = $seq->{'hname'};
      my $num   = $seq->{'num'};

      delete $seq->{'hname'};
      delete $seq->{'num'};

      # Sequence must at least be '0' (in case of NULL)
      $seq->{$_} ||= 0 foreach @{ NCT_SEQ() };

      $self->{'sequence_cache'}->{$lookup_site}->{$num}->{$hname} = $seq;
    }
  }

  # If an nct entry wasn't found for this nct.num,nct.hname combo, make an
  # empty entry to avoid future lookups
  unless (exists $self->{'sequence_cache'}->{$lookup_site}->{$dat->{'nct'}}->{$dat_part}) {
    my %h = map { $_ => 0 } @{NCT_SEQ()};
    $self->{'sequence_cache'}->{$lookup_site}->{$dat->{'nct'}}->{$dat_part} = \%h;
  }

  return $self->{'sequence_cache'}->{$lookup_site}->{$dat->{'nct'}}->{$dat_part};
}

# Method: _idx_with_other_info
#
# Purpose: Generate <code>..</code> and <desc>..</desc> blocks from idx table
#          lookups.
#
# Params:  0: Patient information hash ref
#          1: Code name
#          2: Misc name
#          3: Additional info
#
# Returns: idx info XML scalar
sub _idx_with_other_info {
  my ($self, $pat, $code, $misc, $demodata) = @_;

  my $id = $pat->{$code};
  my $desc;
  unless ($id =~ /\S/) {
    $id = DEMO_OTHER_CODE();
    # other_text shouldn't be empty
    $desc = $demodata->{'other_text'};
  } else {
    $desc = $self->_idx_name_lookup($pat->{'site'}, $code, $id);
  }

  return join('',
    $self->_make_block_and_attribs(ESCAPE, 'code', $id),
    $self->_make_block_and_attribs(ESCAPE, 'desc', $desc),
    $misc ? $self->_make_block_and_attribs(ESCAPE, $misc,
      $self->_idx_misc_lookup($pat->{'site'}, $code, $id)
    ) : ''
  );
}

# Method: _idx_info
#
# Purpose: Generate <code>..</code> and <desc>..</desc> blocks from idx table
#          lookups.
#
# Params:  0: Patient information hash ref
#          1: Code name
#          2: Misc name
#
# Returns: idx info XML scalar
sub _idx_info {
  my ($self, $pat, $code, $misc) = @_;

  my $id = $pat->{$code};

  return join('',
    $self->_make_block_and_attribs(ESCAPE, 'code', $id),
    $self->_make_block_and_attribs(ESCAPE, 'desc',
      $self->_idx_name_lookup($pat->{'site'}, $code, $id)
    ),
    $misc ? $self->_make_block_and_attribs(ESCAPE, $misc,
      $self->_idx_misc_lookup($pat->{'site'}, $code, $id)
    ) : ''
  );
}

# Method: _idx_id_lookup
#
# Purpose: Retrieve the idx.id value that corresponds to a given idx.name value
#
# Params:  0: Code site
#          1: Code column name from pat/hst table
#          2: Code name (idx.name)
#
# Returns: idx.id value
sub _idx_id_lookup {
  return _idx_lookup(@_, ID);
}

# Method: _idx_lookup
#
# Purpose: If necessary, look up the idx.name value that corresponds to a given
#          idx.value, or the idx.id value that corresponds to a given idx.name
#          value.  Uses caching, so if the value has been previously retrieved,
#          it is returned from the cache.  If the value is not already cached,
#          the values for all of a site's particular idx.type are retrieved and
#          cached, and then the requested name value is returned.  This is to
#          avoid many small, very specific queries.
#
# Params:  0: Site: Patient's site number
#          1: Code column name from pat/hst table
#          2: Lookup value (idx.id or idx.name value)
#          3: Lookup type: 'id' or 'name' (constants defined at start of code)
#                          defining what should be looked up
#
# Returns: Requested value
sub _idx_lookup {
  my ($self, $site, $code, $lookup_value, $lookup_type) = @_;

  my $key_column = IDX_LOOKUPS->{$lookup_type};
  return unless ($lookup_value =~ /\S/ && $key_column);

  my $code_type  = CODES->{$code}->{'type'};
  my $code_share = CODES->{$code}->{'share'};
  my $cs_site    = ( grep {$_ eq $code} @{DEMO_CODE_SHARE()} ) ? $self->{'code_share'}->{$code} : $self->{'org'}->{$site}->{$code_share};
  my $cache_name = 'idx_' . $lookup_type . '_cache';

  unless (exists $self->{$cache_name}->{$site}->{$code}->{$lookup_value}) {
    $self->{$cache_name}->{$site}->{$code}->{$lookup_value} = "";

    my $sql = "SELECT id,name,misc FROM idx WHERE site=? AND type=?";
    while (my $res = $self->{'db'}->select_rows($sql, $cs_site, $code_type)) {
      $self->{$cache_name}->{$site}->{$code}->{ $res->{$key_column} } = $res->{$lookup_type};
    }
  }

  return $self->{$cache_name}->{$site}->{$code}->{$lookup_value};
}

# Method: _idx_misc_lookup
#
# Purpose: Retrieve the idx.misc value that corresponds to a given idx.id value
#
# Params:  0: Code site
#          1: Code column name from pat/hst table
#          2: Code id (idx.id)
#
# Returns: idx.misc value
sub _idx_misc_lookup {
  return _idx_lookup(@_, ALT_CODE);
}

# Method: _idx_name_lookup
#
# Purpose: Retrieve the idx.name value that corresponds to a given idx.id value
#
# Params:  0: Code site
#          1: Code column name from pat/hst table
#          2: Code id (idx.id)
#
# Returns: idx.name value
sub _idx_name_lookup {
  return _idx_lookup(@_, NAME);
}

# Method: _idx_alt_dispo_lookup
#
# Purpose: Retrieve the idx.misc value (an alternate disposition) that corresponds to a given idx.id value (an exitcode)
#
# Params:  0: Patient information hash ref
#          1: Code name
#
# Returns: idx.misc value (alternate disposition)
sub _idx_alt_dispo_lookup {

  my ($self, $pat, $code) = @_;

  my ( $alt_code, $num )  = split( /\|/, $self->_idx_misc_lookup($pat->{'site'}, $code, $pat->{'exitcode'} ) );

  return $alt_code;
}

# Method:  _make_abnormal
#
# Purpose: Generate XML for abnormal content, wrapped in a
#          <text>..</text> block
#
# Params:  0: String of abnormal content
#          1: Abnormal tag name
#
# Returns: Abnormal XML scalar
sub _make_abnormal {
  my ($self, $str, $abnormal) = @_;

  return
    join('',
         $self->_make_tag_and_attribs(DATA, 'abnormal', $abnormal,
           map { ($_, '') } ('billing_type_id', 'billing_type', 'billing_code',
                             'risk', 'clinical_id', 'lmrp', 'options_reviewed',
                             'data_reviewed', 'level_of_risk')
         ),
         $self->_make_tag_and_attribs(TEXT),
         $self->_escape($str),
         $self->_make_tag_and_attribs('/' . TEXT),
         $self->_make_tag_and_attribs('/' . DATA));

}

# Method:  _make_allergies_and_meds
#
# Purpose: Generate XML for allergies and meds
#
# Params:  0: Patient information hash ref
#
# Returns: Allergies and meds XML scalar
sub _make_allergies_and_meds {
  my ($self, $pat) = @_;

  my (@known_alg, @curr_meds, @alg_data);
  my $allergy_count          = 0;
  my $inactive_allergy_count = 0;
  my $med_count              = 0;
  my $inactive_med_count     = 0;

  my $SQL = "SELECT * FROM alg WHERE ibex=? AND site=? AND (type=? OR (type=? AND actionstatus<>?)) ORDER BY alg.name";
  while (my $res = $self->{'db'}->select_rows($SQL, $pat->{'ibex'}, $pat->{'site'}, ALG_MEDICATION_TYPE, ALG_ALLERGY_TYPE, IBEX::AlgMed::UNCONFIRMED())) {
    push(@alg_data, $res);
  }

  require IBEX::AlgMed::XML;
  my $alg_med_xml = IBEX::AlgMed::XML->new('db' => $self->{'db'}, 'site' => $pat->{'site'});

  foreach my $res (@alg_data) {
  	if ($res->{'type'} eq ALG_ALLERGY_TYPE) {
      $allergy_count++;
      $inactive_allergy_count++ if ($res->{'status'} eq DB_INACTIVE);
      push (@known_alg, $alg_med_xml->generate_allergy_xml($res, $pat->{'site'}, undef, $self->{'org'}->{ $pat->{'site'} } ));

    } else {
    	$med_count++;
    	$inactive_med_count++ if ($res->{'status'} eq IBEX::Medication::INACTIVE());
    	push (@curr_meds, $alg_med_xml->generate_medication_xml($res, $pat->{'site'}, undef, $self->{'org'}->{ $pat->{'site'} } ));

    }
  }

  return
    join('',
         $self->_make_block_and_attribs(NOESCAPE,
           'known_allergies', join('', @known_alg),
           'count',           $allergy_count,
           'active',          ($allergy_count - $inactive_allergy_count),
           'inactive',        $inactive_allergy_count,
         ),
         $self->_make_block_and_attribs(NOESCAPE,
           'current_medications', join('', @curr_meds),
           'count',               $med_count,
           'active',              ($med_count - $inactive_med_count),
           'inactive',            $inactive_med_count,
         )
    );
}

# Method:  _make_block_and_attribs
#
# Purpose: Generate an XML block (tags with child tags) scalar (which
#          optionally contains one or more name="value" pairs within it)
#
# Params:  0:  No escape flag (if set, the value is not escaped)
#          1:  Tag name
#          2:  Tag value
#          3+: List of name, value pairs of attributes
#
# Returns: Tag block XML scalar
sub _make_block_and_attribs {
  my $self     = shift;
  my $noescape = shift;
  my $name     = shift;
  my $value    = shift;

  return join('',
    $self->_make_tag_and_attribs($name, @_),
    ($noescape ? $value : $self->_escape($value)),
    "</$name>\n"
  );
}

# Method:  _make_diagnoses
#
# Purpose: Generate XML for patient's diagnoses
#
# Params:  0: Patient information hash ref
#
# Returns: Patient diagnoses XML scalar
sub _make_diagnoses {
  my $self = shift;
  my $pat = shift;

  my $final_diagnosis = IBEX::FinalDiagnosis->new('pat'=>$pat,'org'=>{'site'=>$self->{'site'}});
  my $diagnoses = $final_diagnosis->get_diagnoses('type'=>1,'code'=>1,'user'=>1,'profee'=>1,);

  my @diagnosis_nodes;

  foreach my $diagnosis (@{$diagnoses}) {
    my @diagnosis_tags;
    foreach my $tag ('code','description','dx_time') {
      if (my $value = $diagnosis->{$tag}) {
        my %data;
        if (ref $value eq ref {}) {
          %data = %{$value};
          $value = delete $data{$tag} || delete $data{'name'};
          %data = () if !$value;
        }
        push @diagnosis_tags, $self->_make_block_and_attribs(ESCAPE, $tag=>$value, %data);
      }
    }
    push @diagnosis_tags, $self->_make_user('user', $diagnosis->{'user'}->{'user_id'});
    ## If we have an attending user num, make the <attending> tag.  If not,
    ## we want an empty one, and don't want the tag to have system user.
    if (my $att_doc = $diagnosis->{'attending'}->{'user_id'}) {
      push @diagnosis_tags, $self->_make_user('attending', $att_doc);
    }
    else {
      push @diagnosis_tags, $self->_make_tag('attending');
    }

    push @diagnosis_nodes, $self->_make_block_and_attribs(NOESCAPE, 'diagnosis', join('', @diagnosis_tags), 'type'=>$diagnosis->{'type'}, 'bill_type'=>$diagnosis->{'bill_type'});
  }
  return $self->_make_block_and_attribs(NOESCAPE, 'diagnoses'=>join('', @diagnosis_nodes), 'count'=>scalar @{$diagnoses});
}

# Method:  _make_documents_and_forms
#
# Purpose: Generate XML for patient documents and forms
#
# Params:  0: Patient information hash ref
#
# Returns: Documents and forms XML scalar
sub _make_documents_and_forms {
  my ($self, $pat) = @_;

  my $dpath = $self->{'org'}->{ $pat->{'site'} }->{'root'}
            . 'dsigs'
            . $IBEX::DIR
            . substr($pat->{'ibex'}, 0, 4)
            . $IBEX::DIR
            . substr($pat->{'ibex'}, 4, 2)
            . $IBEX::DIR;

  my $ipath = IBEX::IMAGES::get_image_path($pat->{'ibex'}, $pat->{'site'});

  my $TMPFILE = $self->{'org'}->{ $pat->{'site'} }->{'root'}
              . 'temp'
              . $IBEX::DIR
              . $self->{'user'}
              . $pat->{'ibex'}
              . time()
              . 'xml_to';

  my $SQL = "SELECT service,type,name,usr,alienkey,losecs
             FROM trx
             WHERE ibex=? AND site=? AND (type='" . PATIENT_DOC . "' or
                   (type='" . PDF_FORM . "' AND service=" . SERVICE_DOCS_AND_FORMS . " AND alienkey>' '))
                   AND status='" . DB_ACTIVE . "'";

  my (@dxml, $dcount);
  while (my $ddat = $self->{'db'}->select_rows($SQL, $pat->{'ibex'}, $pat->{'site'})) {
    my $tmpfile = $TMPFILE;
    my $dfile;

    # PDF forms
    if ($ddat->{'type'} eq PDF_FORM) {
      $dfile = $tmpfile = $ipath . $pat->{'ibex'} . $ddat->{'losecs'};
      next unless $ddat->{'alienkey'} =~ /\.pdf$/;

      # Patient documents
    } else {
      $dfile = $pat->{'ibex'} . '-' . $ddat->{'alienkey'} . '.sedf';
      my $dfull = $dpath . $dfile;
      my ($DF, $TF);
      unless (open($DF, '<', $dfull)) {
        push(@dxml,
          $self->_make_block_and_attribs(ESCAPE,
            ERROR,         '',
            'error',       ERR_FAILED_SOURCE_FILE_OPEN,
            'source_file', $dfull,
            'id',          $ddat->{'losecs'},
            'error_cause', $!,
          )
        );
        next;
      }
      binmode $DF;
      unless (open($TF, '>', $tmpfile . '.ps')) {
        push(@dxml,
          $self->_make_block_and_attribs(ESCAPE,
            ERROR,         '',
            'error',       ERR_FAILED_DOC_FILE_OPEN,
            'type',        '.ps',
            'source_file', $tmpfile . '.ps',
            'id',          $ddat->{'losecs'},
            'error_cause', $!,
          )
        );
        close $DF;
        next;
      }
      my $buf;
      read($DF, $buf, (stat($DF))[7]);
      close $DF;

      require Compress::Zlib;

      $buf = Compress::Zlib::uncompress($buf);
      unless ($buf) {
        push(@dxml,
          $self->_make_block_and_attribs(ESCAPE,
            ERROR,          '',
            'error',        ERR_FAILED_DOC_FILE_CREATE,
            'type',         '.ps',
            'source_file',  $tmpfile . '.ps',
             'id',          $ddat->{'losecs'},
             'error_cause', $!,
          )
        );
        next;
      }
      print $TF $buf;
      close $TF;
      require IBEX::Print;
      my $prog = $self->{'org'}->{ $pat->{'site'} }->{'root'}
               . 'utils'
               . $IBEX::DIR
               . 'gs'
               . $IBEX::DIR
               . 'bin'
               . $IBEX::DIR
               . 'gswin32c'
               . IBEX::Print::LIB03_GS()
               . $tmpfile
               . '.pdf '
               . $tmpfile . '.ps';

      my (@retval, $file_content);

      # Redirect standard output of ghostscript to pipe
      # Capture stderr, but throw out stdout
      if (open(my $GSOUT, "$prog 2>&1 1>nul |")) {
        while (<$GSOUT>) {
          chomp;
          push(@retval, ' ', $_);
        }
        close($GSOUT);
        $file_content = join('', @retval);
        if ($file_content =~ /\S/) {
          push(@dxml,
            $self->_make_block_and_attribs(ESCAPE,
              ERROR,         $prog,
              'error',       ERR_FAILED_FILE_CONVERT . ': ' . $file_content,
              'type',        '.ps to .pdf',
              'source_file', $tmpfile . '.pdf',
              'id',          $ddat->{'losecs'},
              'orig_file',   $dfull,
              'error_cause', $!,
            )
          );
          next;
        }
      } else {
        push(@dxml,
          $self->_make_block_and_attribs(ESCAPE,
            ERROR,         $prog,
            'error',       ERR_ERROR_FILE_CONVERT . ': ' . $file_content,
            'type',        '.ps to .pdf',
            'source_file', $tmpfile . '.pdf',
            'id',          $ddat->{'losecs'},
            'orig_file',   $dfull,
            'error_cause', $!,
          )
        );
        next;
      }
    }    # End patient documents

    my $TF;
    unless (open($TF, '<', $tmpfile . '.pdf')) {
      push(@dxml,
        $self->_make_block_and_attribs(ESCAPE,
          ERROR,         '',
          'error',       'failed to open temp file',
          'type',        '.pdf',
          'source_file', $tmpfile . '.pdf',
          'id',          $ddat->{'losecs'},
          'error_cause', $!,
        )
      );
      next;
    }

    $dcount++;
    binmode $TF;
    my $buf;
    read($TF, $buf, (stat($TF))[7]);
    close $TF;
    unlink($TMPFILE . '.ps');
    unlink($TMPFILE . '.pdf');
    push(@dxml,
      $self->_make_tag_and_attribs('document',
        'size',          length($buf),
        'encoding',      'Base64',
        'mime_type',     'application/pdf',
        'document_type', $ddat->{'type'},
        'id',            $ddat->{'losecs'}
      )
    );

    push(@dxml,
      $self->_make_block_and_attribs(ESCAPE, 'desc', $ddat->{'name'}),
      $self->_make_user('entry_user', $ddat->{'usr'}),
      $self->_make_block_and_attribs(ESCAPE, 'data', encode_base64($buf)),
      $self->_make_tag_and_attribs('/document'),
    );
  }

  return $self->_make_block_and_attribs(NOESCAPE,
    'patient_documents', join('', @dxml),
    'count', ($dcount || 0),
  );
}

# Method:  _make_flowsheet
#
# Purpose: Generate XML for patient's flowsheet entries
#
# Params:  0: Reference to a list of flowsheet entries
#          1: Reference to a hash of flowsheet attributes
#          2: Patient's site number
#
# Returns: Flowsheet XML scalar
sub _make_flowsheet {
  my ($self, $flowsheets, $flowsheet_attributes, $site) = @_;
  require 'lib04.ibx';
  my (@field_names, @header_names, @xml);

  push(@xml, $self->_make_tag_and_attribs(FLOWSHEET));

  # Flowsheets are difficult because of the way they get written to the chart.
  # Assessment information must be included, and it is not all kept in one line
  # because of the way assessments work.  Flowsheet item names and assessment
  # names and fields are not kept with their respective values, so we need to
  # read through all appropriate flowsheet lines in the chart and link these
  # items together.
  foreach my $af (@{$flowsheets}) {
    if ($af->{'nct'} eq IBEX::EMR::NCT_FLOWSHEET_VS()) {

      # This specifies vital sign names or assessment field names.
      # Change 'O2 SAT' to 'O2' to be compatible with constants, plus other discrepancies between db vital names and those used at e.g. triage
      my @data = @triage_from_db{@{IBEX::EMR::Line->new($af)->data()}};
      push(@field_names, @data);

      # This specifies the name of an assessment or the name of a group
      # of vitals.
      push(@header_names, map { $af->{'part'} } @data);
      $af = undef;
    }
  }

  foreach my $f (@{$flowsheets}) {
    next unless defined $f;

    my $tag = ($f->{'status'} eq IBEX::EMR::INACTIVE()) ? INACTIVE_ENTRY : ENTRY;
    push(@xml, $self->_make_tag_and_attribs($tag, 'num', IBEX::EMR::NCT_FLOWSHEET_VS()), $self->_make_header($f));

    my @field_attribs;
    my @field_values = @{IBEX::EMR::Line->new($f)->data()};
    my @field_units = map {IBEX::VITALS::vs_units($_,$self->{'org'}->{$site})} @field_names;

    # A chart_xref value for a flowsheet entry may have associated attributes
    if ($f->{'chart_xref'} =~ /\S/ && exists $flowsheet_attributes->{$f->{'chart_xref'}} && ref $flowsheet_attributes->{$f->{'chart_xref'}} eq ref []) {
      @field_attribs = @{$flowsheet_attributes->{ $f->{'chart_xref'} }};

      # New Attributes are written to the Chart with '(' and ')' added on
      # to either end.  Remove them now.
      foreach (@field_attribs) {
        if ( /^\(/ ) {
          s/^\(//;
          s/\)$//;
        }
      }
    }

    my $last_group;
    for (my $h = 0; $h < @field_names; $h++) {
      if ($header_names[$h] ne $last_group) {
        if ($last_group && @field_names) {
          push(@xml, $self->_make_tag_and_attribs('/' . FIELD_GROUP));
        }
        $last_group = $header_names[$h];
        push(@xml, $self->_make_tag_and_attribs(FIELD_GROUP, 'name', $last_group));
      }

      # Time does not have attributes, need to adjust index for attribute checking in ATTRIBUTE_ID_MAP works
      my $has_attr = $h != 6;


      my $attr_id = '';
      push(@xml, $self->_make_tag_and_attribs(FIELD),
                 $self->_make_tag(NAME, VS_INFO()->{$field_names[$h]}->{'xml'}));
      push(@xml, $self->_make_tag(DESC, VS_INFO()->{$field_names[$h]}->{'desc'})) if $has_attr;
      push(@xml, $self->_make_tag(VALUE, $field_values[$h]));

      # Only display the <attribute> tag for vitals that may have an attribute
      if ( $has_attr ) {
        my @attributes = split ( /, /, $field_attribs[$h] ), '';
        push @xml, $self->_generate_vital_sign_attribute_xml($site, $h, @attributes);
      }
      push(@xml, $self->_make_tag(UNIT, $field_units[$h])) if $has_attr;
      push(@xml, $self->_close_tag(FIELD));
    }

    push(@xml, $self->_close_tag(FIELD_GROUP)) if $last_group;
    push(@xml, $self->_close_tag($tag));
  }

  push(@xml, $self->_close_tag(FLOWSHEET));

  return join('', @xml);
}

# Method: _make_followup_doctors
#
# Purpose: Look up followup doctors from trx table
#					 and create followup doctors xml
#
# Params:  0: patient hash ref
#
# Returns: an array of followup doctor xml blocks
#
sub _make_followup_doctors {
	my ($self, $pat) = @_;

	my @followup_doctors;

	unless ($self->{'fud_db'}) {
			$self->{'fud_db'} = IBEX::DB->allocate(IBEX::DB->opendb_DBI());
	}

	while	( my $res = $self->{'fud_db'}->select_rows(
		" SELECT name FROM trx "
		." WHERE ibex = ? "
		." AND site = ? "
		." AND type = 'F' "
		." AND riskred = 'FUD' "
		." AND status = 'A' "
		, $pat->{'ibex'}, $pat->{'site'}
		)
	) {

	 	push(@followup_doctors,
		$self->_make_tag_and_attribs("followup_doctor"),
		$self->_make_block_and_attribs(ESCAPE, 'name', $res->{'name'}),
		$self->_make_tag_and_attribs("/followup_doctor")
	 	);
	}

	return @followup_doctors;
}

# Method:  _make_header
#
# Purpose: Generate XML tags to represent EMR line header information.  Remove/
#          convert characters in an attribute scalar to prevent the scalar
#          breaking the XML output
#
# Params:  0: EMR line with header to process
#
# Returns: Resulting XML scalar
sub _make_header {
  my ($self, $line) = @_;

  my @xml;
  foreach(@{HEADER_DEF()}) {
    if($_->{'element_name'} ne 'user') {
      push(@xml, $self->_make_tag($_->{'element_name'}, $line->{$_->{'emr_field'}}));
    } else {
      push(@xml, $self->_make_user($_->{'element_name'}, $line->{$_->{'emr_field'}}));
    }
  }

  return join('', @xml);
}

# Method:  _make_images
#
# Purpose: Generate XML for patient images
#
# Params:  0: Patient information hash ref
#
# Returns: Patient images XML scalar
sub _make_images {
  my ($self, $pat) = @_;

  my @image_xml;
  my $image_count = 0;
  my $ipath = IBEX::IMAGES::get_image_path($pat->{'ibex'}, $pat->{'site'});
  my $SQL = "SELECT losecs, name, alienkey
             FROM trx
             WHERE ibex=? AND site=? AND type='" . TRX_IMAGES . "' AND status='" . DB_ACTIVE . "'";
  while (my $idat = $self->{'db'}->select_rows($SQL, $pat->{'ibex'}, $pat->{'site'})) {
    for my $apage (1 .. int($idat->{'alienkey'})) {
      $apage = sprintf('%03d', $apage);
      my $jn = $pat->{'ibex'} . $idat->{'losecs'} . '.' . $apage . '.jpg';
      my $jf = $ipath . $jn;
      if (open my $JPG, '<', $jf) {
        $image_count++;

        my $image_url;
        if ($ENV{'HTTP_HOST'} ne '') {
          my $protocol = $ENV{'SERVER_PROTOCOL'} =~ /HTTPS/i ? 'https' : 'http';
          $image_url = "$protocol://$ENV{'HTTP_HOST'}/"
                     . "ibex23.mpex?n=$self->{'site'}&amp;"
                     . "pass=y&amp;ibex=$pat->{'ibex'}&amp;"
                     . "losecs=$idat->{'losecs'}";
        }

        push(@image_xml,
          $self->_make_tag_and_attribs(IMAGE,
            'id',        $idat->{'losecs'},
            'name',      $idat->{'name'},
            'page',      int($apage),
            'size',      -s $jf,
            'encoding',  'Base64',
            'mime_type', 'image/jpg',
            'path',      $jf,
            'file',      $jn,
            'url',       $image_url,
            'code',      $self->_idx_id_lookup( $pat->{'site'}, IMAGE_TITLE(), $idat->{'name'} ),
          )
        );
        local $/ = undef;
        binmode $JPG;
        push(@image_xml, encode_base64(<$JPG>));
        close($JPG);
        push(@image_xml, $self->_make_tag_and_attribs('/' . IMAGE));
      }
    }
  }

  return join('',
    $self->_make_tag_and_attribs(IMAGES,
      'count',    $image_count,
      'path',     $ipath
    ),
    (join('', @image_xml, $self->_make_tag_and_attribs('/' . IMAGES))),
  );
}

# Method:  _make_med_svc
#
# Purpose: Generate XML for patient's medication services information
#
# Params:  0: Patient information hash ref
#
# Returns: Patient medication services XML scalar
sub _make_med_svc {
  my ($self, $pat) = @_;

  my @medserv_meds;
  my $medserv_count         = 0;
  my $inactive_medsvc_count = 0;

  my $meds = IBEX::Patient::Meds::MedSvc->new($self->{'db'}, $pat->{'ibex'}, $pat->{'site'}, 1);

  foreach my $order ($meds->get_orders()) {
    $medserv_count++;

    my ( $med_servs, $is_inactive ) = $self->_build_medication_service_content($order);

    $inactive_medsvc_count = $inactive_medsvc_count + $is_inactive;

    push(@medserv_meds, $self->_make_block_and_attribs(NOESCAPE, 'medication_service', join('', @{$med_servs}), 'id', $order->get_losecs(), 'is_inactive', !$order->is_active()));
  }

  return $self->_make_block_and_attribs(NOESCAPE, 'medication_services', join('', @medserv_meds), 'count', $medserv_count, 'active', ($medserv_count - $inactive_medsvc_count), 'inactive', $inactive_medsvc_count);
}


# Method:  make_one_med_svc
#
# Purpose: Generate XML for patient's single medication services information
#
# Params:  0: Single medication object
#
# Returns: Single patient medication services XML scalar
sub make_one_med_svc {

  my ( $self, $order ) = @_;

  my ( $med_servs, $is_inactive ) = $self->_build_medication_service_content($order);

  return $self->_make_block_and_attribs(NOESCAPE, 'medication_service', join('', @{$med_servs}), 'id', $order->get_losecs(), 'is_inactive', !$order->is_active());
}

# Method:  _make_orders
#
# Purpose: Generate XML for patient's orders information
#
# Params:  0: Patient information hash ref
#
# Returns: Patient orders XML scalar
sub _make_orders {
  my ($self, $pat) = @_;

  my (@aord, @iord);
  my $ord_query_sql = "SELECT query_num as num,
                              mnemonic, description,
                              req as required,
                              value as code_value,
                              display_value, sequence,
                              query_ts as timestamp,
                              usr, losecs
                         FROM ord_queries
                         WHERE ibex=? AND site=? AND status='A'";
  my %hoa;
  while (my $qdat = $self->{'db'}->select_rows($ord_query_sql, $pat->{'ibex'}, $pat->{'site'})) {
    #create a hash of arrays, using losecs as key
    #later queries will be grouped with details by this key
    # { losecs1 => [\%query1, \%qeury2, ...],
    #   losecs2 => [\%query3, \%qeury4, ...], ... }
    push @{ $hoa{ $qdat->{ 'losecs' } } }, $qdat;
  }

  my $SQL='SELECT t.status, t.name, t.service, t.usr, t.trxdate,
                  t.thrudate, t.usrchg, t.datechg, t.doctor, t.losecs,
                  t.mins, t.lvlpts, t.cr, t.amt, t.qty, t.face, t.alienkey, t.cpt,

                  d.department, d.dtesend, d.usrsend, d.sendminutes,
                  d.specdate, d.specminutes, d.dtedone, d.usrdone, d.unit,
                  d.chgcode, d.flag, d.task, d.error, d.order_number, d.cancelreason

          FROM trx t
          LEFT JOIN ord_info d
          ON t.ibex=d.ibex AND t.site=d.site AND t.losecs=d.losecs
          WHERE t.ibex=? AND t.site=? AND t.type=?';

  while (my $odat = $self->{'db'}->select_rows($SQL, $pat->{'ibex'}, $pat->{'site'}, TRX_CHARGE_CODES)) {
    my $ordtag = (($odat->{'status'} eq DB_INACTIVE) ? 'inactive_' : '') . 'order';
    my @oxml = (
      $self->_make_tag_and_attribs($ordtag,
        'id',     $odat->{'losecs'},
        'charge', (($odat->{'face'} !~ /\S/ || $odat->{'face'} =~ /^[QS]$/) ? 0 : 1),
        'sent',   (($odat->{'status'} eq 'S') ? 1 : 0),
        'credit', (($odat->{'cr'} eq 'N') ? 0 : 1)
      ),

      $self->_make_block_and_attribs(ESCAPE, 'type', $odat->{'service'}),
      $self->_make_block_and_attribs(ESCAPE, 'interface_type',
                                     $odat->{'face'}
      ),
      $self->_make_block_and_attribs(ESCAPE,
                                     'type_description',
                                     $self->_escape(OTYPE->{ $odat->{'service'} } || ''
                                     )
      ),
      $self->_make_block_and_attribs(ESCAPE, 'code',              $odat->{'alienkey'}),
      $self->_make_block_and_attribs(ESCAPE, 'order_description', $self->_escape($odat->{'name'})),
      $self->_make_block_and_attribs(ESCAPE, 'cpt_code',          $odat->{'cpt'})
    );

    if ($odat->{'service'} == SERVICE_SVC ||
        $odat->{'service'} == SERVICE_RN_ORDER) {
      push(@oxml, $self->_make_user('ordering_doctor', $odat->{'doctor'}));
    }
    push(@oxml,
         $self->_make_block_and_attribs(ESCAPE, 'entry_timestamp', $odat->{'trxdate'}),
         $self->_make_user('entry_user', $odat->{'usr'}));

    if ($odat->{'thrudate'} =~ /\S/) {
      push(@oxml,
           $self->_make_block_and_attribs(ESCAPE, 'complete_timestamp', $odat->{'thrudate'}),
           $self->_make_user('complete_user', $odat->{'usrchg'}));
    }

    if ($odat->{'status'} eq ORDER_CANCELED) {
      push(@oxml,
           $self->_make_block_and_attribs(ESCAPE, 'inactive_timestamp', $odat->{'datechg'}),
           $self->_make_user('inactive_user', $odat->{'usrchg'}));
    }

    push(@oxml,
         $self->_make_block_and_attribs(ESCAPE, 'level_points', $odat->{'lvlpts'}),
         $self->_make_block_and_attribs(ESCAPE, 'amount', sprintf('%1.2f', $odat->{'amt'})),
         $self->_make_block_and_attribs(ESCAPE, 'quantity', $odat->{'qty'} || 1));

    #order_details
    push(@oxml, $self->_make_tag_and_attribs('order_details'));

    my ($cancel_ts, $cancel_user, $send_ts, $send_user, $done_ts, $done_user);
    if ($odat->{'status'} eq ORDER_CANCELED) {
      $cancel_ts   = $odat->{ 'datechg' };
      $cancel_user = $odat->{ 'usrchg' };
    } elsif ($odat->{'task'} eq TASK_DONE) {
      $done_ts     = $odat->{ 'dtedone' };
      $done_user   = $odat->{ 'usrdone' };
    } else { # order is sent
      $send_ts     = $odat->{ 'dtesend' };
      $send_user   = $odat->{ 'usrsend' };
    }

    push(@oxml,
        $self->_make_block_and_attribs(ESCAPE, 'department',       $odat->{ 'department' }),
        $self->_make_block_and_attribs(ESCAPE, 'sendminutes',      $odat->{ 'sendminutes' }),
        $self->_make_block_and_attribs(ESCAPE, 'specdate',         $odat->{ 'specdate' }),
        $self->_make_block_and_attribs(ESCAPE, 'specminutes',      $odat->{ 'specminutes' }),
        $self->_make_block_and_attribs(ESCAPE, 'status',           $odat->{ 'status' }),
        $self->_make_block_and_attribs(ESCAPE, 'unit',             $odat->{ 'unit' }),
        $self->_make_block_and_attribs(ESCAPE, 'chgcode',          $odat->{ 'chgcode' }),
        $self->_make_block_and_attribs(ESCAPE, 'flag',             $odat->{ 'flag' }),
        $self->_make_block_and_attribs(ESCAPE, 'task',             $odat->{ 'task' }),
        $self->_make_block_and_attribs(ESCAPE, 'error',            $odat->{ 'error' }),
        $self->_make_block_and_attribs(ESCAPE, 'order_number',     $odat->{ 'order_number' }),
        $self->_make_block_and_attribs(ESCAPE, 'cancel_reason',    $odat->{ 'cancel_reason' }),
        $self->_make_block_and_attribs(ESCAPE, 'trx_mins',         $odat->{ 'mins' }),
        $self->_make_block_and_attribs(ESCAPE, 'done_timestamp',   $done_ts),
        $self->_make_block_and_attribs(ESCAPE, 'cancel_timestamp', $cancel_ts),
        $self->_make_block_and_attribs(ESCAPE, 'send_timestamp',   $send_ts),
        $self->_make_user('done_user',   $done_user),
        $self->_make_user('cancel_user', $cancel_user),
        $self->_make_user('send_user',   $send_user));

    #order_details/query
    if ( $hoa { $odat->{ 'losecs' } } ) {
      foreach my $query_hashref (@ {$hoa { $odat->{ 'losecs' } }}) {
        push(@oxml, $self->_make_tag_and_attribs('query'));
        push(@oxml, $self->_make_user('user', $query_hashref->{ 'usr' }));
        delete $query_hashref->{ 'usr' };

        while ((my $key, my $value) = each( %{ $query_hashref })) {
          push(@oxml, $self->_make_block_and_attribs(ESCAPE, $key, $value));
        }
        push(@oxml, $self->_make_tag_and_attribs('/query'));
      }
    }
    push(@oxml, $self->_make_tag_and_attribs('/order_details'));
    push(@oxml, $self->_make_tag_and_attribs("/$ordtag"));

    if ($odat->{'status'} eq DB_INACTIVE) {
      push(@iord, (join('', @oxml)));
    } else {
      push(@aord, (join('', @oxml)));
    }
  }

  return $self->_make_block_and_attribs(NOESCAPE,
    'orders',   join('', @aord, @iord),
    'count',    (scalar @aord + scalar @iord),
    'active',   (scalar @aord),
    'inactive', (scalar @iord),
  );
}

# Method:  _make_order_results
#
# Purpose: Generate XML for patient's order results information
#
# Params:  0: Patient information hash ref
#
# Returns: Patient order resutls XML scalar
sub _make_order_results {
  my ($self, $pat) = @_;

  my $results = 0;
  my @xml;
  if ($pat->{'acctnum'} =~ /\S/) {
    my $results_obj = IBEX::Results->new({'ibex' => $pat->{'ibex'}, 'account_number' => $pat->{'acctnum'}, 'site' => $pat->{'site'}});
    foreach my $result (@{$results_obj->get_results(1)}) {
      $results++;
      push(@xml,
        $self->_make_tag_and_attribs('result'),
        $self->_make_block_and_attribs(ESCAPE, 'name',                       $result->get_name()),
        $self->_make_block_and_attribs(ESCAPE, 'source',                     $result->get_source()),
        $self->_make_block_and_attribs(ESCAPE, 'ordering_provider_fname',    $result->get_ordering_provider_first_name()),
        $self->_make_block_and_attribs(ESCAPE, 'ordering_provider_lname',    $result->get_ordering_provider_last_name()),
        $self->_make_block_and_attribs(ESCAPE, 'observation_date',           $result->get_observation_date()),
        $self->_make_block_and_attribs(ESCAPE, 'specimen_date',              $result->get_specimen_date()),
        $self->_make_block_and_attribs(ESCAPE, 'order_number',               $result->get_order_number()),
        $self->_make_block_and_attribs(ESCAPE, 'status',                     $result->get_status()),
        $self->_make_block_and_attribs(ESCAPE, 'status_description',         $result->get_status_description()),
        $self->_make_block_and_attribs(ESCAPE, 'loinc',                      $result->get_loinc_code()),
        $self->_make_block_and_attribs(ESCAPE, 'alternate_code',             $result->get_alternate_code()),
        $self->_make_block_and_attribs(ESCAPE, 'alternate_code_system_name', $result->get_alternate_code_system_name()),
        $self->_make_block_and_attribs(ESCAPE, 'alternate_text',             $result->get_alternate_text()),
        $self->_make_block_and_attribs(ESCAPE, 'code',                       $result->get_code()),
        $self->_make_block_and_attribs(ESCAPE, 'department',                 $result->get_department()),
      );
      if ($result->get_source() eq IBEX::Results::RADIOLOGY_SOURCE_ID()) {
        push(@xml,
          $self->_make_tag_and_attribs('test'),
          $self->_make_block_and_attribs(ESCAPE, 'text', $result->get_text()),
          $self->_make_tag_and_attribs('/test'),
        );
      } else {
        foreach my $test (@{$result->get_components()}) {
          push(@xml,
            $self->_make_tag_and_attribs('test'),
            $self->_make_block_and_attribs(ESCAPE, 'name',                       $test->get_name()),
            $self->_make_block_and_attribs(ESCAPE, 'text',                       $test->get_text()),
            $self->_make_block_and_attribs(ESCAPE, 'result',                     $test->get_result()),
            $self->_make_block_and_attribs(ESCAPE, 'link',                       $test->get_link()),
            $self->_make_block_and_attribs(ESCAPE, 'comment',                    $test->get_notes()),
            $self->_make_block_and_attribs(ESCAPE, 'date',                       $test->get_test_date()),
            $self->_make_block_and_attribs(ESCAPE, 'range',                      $test->get_range()),
            $self->_make_block_and_attribs(ESCAPE, 'flag',                       $test->get_flag()),
            $self->_make_block_and_attribs(ESCAPE, 'status',                     $test->get_status()),
            $self->_make_block_and_attribs(ESCAPE, 'units',                      $test->get_units()),
            $self->_make_block_and_attribs(ESCAPE, 'loinc',                      $test->get_loinc_code()),
            $self->_make_block_and_attribs(ESCAPE, 'alternate_code',             $test->get_alternate_code()),
            $self->_make_block_and_attribs(ESCAPE, 'alternate_code_system_name', $test->get_alternate_code_system_name()),
            $self->_make_block_and_attribs(ESCAPE, 'alternate_description',      $test->get_alternate_description()),
            $self->_make_block_and_attribs(ESCAPE, 'code',                       $test->get_code()),
            $self->_make_block_and_attribs(ESCAPE, 'code_system_name',           $test->get_code_system_name()),
            $self->_make_block_and_attribs(ESCAPE, 'organization_name',          $test->get_organization_name()),
            $self->_make_block_and_attribs(ESCAPE, 'organization_addr_1',        ($test->get_organization_street())[0]),
            $self->_make_block_and_attribs(ESCAPE, 'organization_addr_2',        ($test->get_organization_street())[1]),
            $self->_make_block_and_attribs(ESCAPE, 'organization_city',          $test->get_organization_city()),
            $self->_make_block_and_attribs(ESCAPE, 'organization_state',         $test->get_organization_state()),
            $self->_make_block_and_attribs(ESCAPE, 'organization_zip',           $test->get_organization_zip()),
            $self->_make_tag_and_attribs('/test'),
          );
        }
      }
      push(@xml, $self->_make_tag_and_attribs('/result'));
    }
  }

  return $self->_make_block_and_attribs(NOESCAPE,
    'results', join('', @xml),
    'count', $results);
}

# Method:  _make_site_info
#
# Purpose: Generate XML for main site information
#
# Params:  0: Site information hash ref
#
# Returns: Site information XML scalar
sub _make_site_info {
	my ($self, $org) = @_;

	my @site = (
	  $self->_make_block_and_attribs(ESCAPE, 'addr_1',        $org->{'street_1'}),
    $self->_make_block_and_attribs(ESCAPE, 'addr_2',        $org->{'street_2'}),
    $self->_make_block_and_attribs(ESCAPE, 'city',          $org->{'city'}),
    $self->_make_block_and_attribs(ESCAPE, 'state',         $org->{'state'}),
    $self->_make_block_and_attribs(ESCAPE, 'zip',           $org->{'zip'}),
	);

	return $self->_make_block_and_attribs(NOESCAPE, 'site_info', join('', @site));
}


# Method:  _make_patient_info
#
# Purpose: Generate XML for main patient information
#
# Params:  0: Patient information hash ref
#
# Returns: Patient information XML scalar
sub _make_patient_info {
  my ($self, $pat) = @_;

  my @patient = (
    $self->_pat_info(NOESCAPE, 'urgency',          $self->_idx_info($pat, URGENCY)),
    $self->_pat_info(ESCAPE,   'gender',           $pat->{'gender'}),
    $self->_pat_info(ESCAPE,   'DOB',              $pat->{'dob'}, 'display', IBEX::Time::date2str($pat->{'dob'})),
    $self->_pat_info(ESCAPE,   'age',              $pat->{'age'}),
    $self->_pat_info(ESCAPE,   'ageunits',         $pat->{'ageunits'}),
    $self->_pat_info(ESCAPE,   'zip',              $pat->{'zip'}),
    $self->_pat_info(ESCAPE,   'government_id',    $pat->{'ssn'}),
    $self->_pat_info(ESCAPE,   'phone',            $pat->{'phone'}),
    $self->_pat_info(NOESCAPE, 'language',         $self->_idx_info($pat, LANGUAGE)),
    # When adding new demographics, replace anon array ref with [keys %{IBEX::Patient::Constants::DEMOGRAPHICS_MAP()}]
    $self->_pat_demographics($pat, ['R']),
    $self->_pat_demographics($pat, ['EC'], 'ethnicities'),
	$self->_pat_demographics($pat, ['GI'], 'gender_identities'),
	$self->_pat_demographics($pat, ['SX']),
    $self->_pat_info(ESCAPE,   'call-in_patient',  $pat->{'ord33'}),
    $self->_pat_info(ESCAPE,   'complaint',        $pat->{'complaint'}),
    $self->_pat_info(ESCAPE,   'person_id',        $pat->{'person'}),
    $self->_pat_info(ESCAPE,   'weight',           $pat->{'weight'}),
    $self->_pat_info(ESCAPE,   'height',           $pat->{'height'}),
    $self->_pat_info(ESCAPE,   'bmi',              $pat->{'bmi'}),
    $self->_pat_info(ESCAPE,   'withdraw_consent', $pat->{'withdraw'}),
    $self->_pat_info(ESCAPE,   'patient_alert',    $pat->{'ord21'}),
    $self->_pat_info(ESCAPE,   'name_alert',       $pat->{'naalert'}),
    $self->_pat_info(ESCAPE,   'obscure_name',     $pat->{'ord31'}),
    $self->_pat_info(ESCAPE,   'badge',            $pat->{'ptrack'}),
    $self->_pat_info(ESCAPE,   'addr1',            $self->_address_lookup($pat)->{'addr1'}),
    $self->_pat_info(ESCAPE,   'addr2',            $self->_address_lookup($pat)->{'addr2'}),
    $self->_pat_info(ESCAPE,   'city',             $self->_address_lookup($pat)->{'city'}),
    $self->_pat_info(ESCAPE,   'state',            $self->_address_lookup($pat)->{'state'}),
    $self->_pat_info(ESCAPE,   'zipcode',          $self->_address_lookup($pat)->{'zip'}),
    $self->_pat_info(ESCAPE,   'county',           $self->_address_lookup($pat)->{'county'}),
    $self->_pat_info(ESCAPE,   'visit_number',      $pat->{'unit'}),
  );

  foreach my $doc ('attdoc', 'admdoc', 'refdoc') {
    my @currinfo = (
      $self->_make_block_and_attribs(ESCAPE, 'title', $self->{'org'}->{ $pat->{'site'} }->{$doc}),
      $self->_make_block_and_attribs(ESCAPE, 'id',    $pat->{ substr($doc, 0, 3) . 'id' }),
      $self->_make_block_and_attribs(ESCAPE, 'name',  $pat->{$doc}),
    );

    push(@patient, $self->_pat_info(NOESCAPE, $doc, join('', @currinfo)));
  }

  push(@patient,
    $self->_pat_info(NOESCAPE, 'doctor',       $self->_make_user('user', $pat->{'doctor'}), 'hospid', $STAFF{$pat->{'doctor'}}->{'hospid'}),
    $self->_pat_info(NOESCAPE, 'resident',     $self->_make_user('user', $pat->{'resident'})),
    $self->_pat_info(NOESCAPE, 'drextender',   $self->_make_user('user', $pat->{'drextender'})),
    $self->_pat_info(NOESCAPE, 'primarynurse', $self->_make_user('user', $pat->{'primarynurse'})),
    $self->_pat_info(NOESCAPE, 'triagenurse',  $self->_make_user('user', $pat->{'triagenurse'})),
    $self->_pat_info(NOESCAPE, 'extender',     $self->_make_user('user', $pat->{'extender'})),
    $self->_pat_info(NOESCAPE, 'chargenurse',  $self->_make_user('user', $pat->{'chargenurse'})),
  );

  push(@patient,
    $self->_pat_info(ESCAPE,   'acuity',            $pat->{'acuity'}),
    $self->_pat_info(NOESCAPE, 'triage_trans',      $self->_idx_info($pat, TTRANS)),
    $self->_pat_info(ESCAPE,   'admitarea',         $pat->{'admitarea'}),
    $self->_pat_info(ESCAPE,   'admitroom',         $pat->{'admitroom'}),
    $self->_pat_info(NOESCAPE, 'admit_source',      $self->_idx_info($pat, ADMIT)),
    $self->_pat_info(NOESCAPE, 'payment',           $self->_idx_info($pat, PAY)),
    $self->_pat_info(NOESCAPE, 'disposition_trans', $self->_idx_info($pat, DTRANS)),
    $self->_pat_info(NOESCAPE, 'disposition_cond',  $self->_idx_info($pat, CONDITION)),
    $self->_pat_info(NOESCAPE, 'disposition',       $self->_idx_info($pat, EXIT)),
    $self->_pat_info(NOESCAPE, 'disposition_type',  $self->_idx_info($pat, EXIT_TYPE)),
    $self->_pat_info(NOESCAPE, 'disposition_alternate', $self->_idx_alt_dispo_lookup($pat, EXIT)),
    $self->_pat_info(ESCAPE,   'exit_date',         $pat->{'exitdate'}),
    $self->_pat_info(NOESCAPE, 'call_back',         $self->_idx_info($pat, FOLLOW)),
  );

  #custom indicators
  push(@patient,
	$self->_make_tag_and_attribs('custom_indicators'),
	$self->_pat_indicators_lookup($pat),
	$self->_make_tag_and_attribs("/custom_indicators")
  );

  # Patient IDs
  push(@patient,
    $self->_make_tag_and_attribs('ids'),
	$self->_pat_id_lookup($pat),
	$self->_make_tag_and_attribs("/ids")
  );

  push(@patient,
    $self->_make_tag_and_attribs('bed_info',
      'dept',      $pat->{'dept'},
      'ward',      $pat->{'ward'},
      'bed',       $pat->{'bed'}
    ),
    $self->_make_block_and_attribs(ESCAPE, 'display', $pat->{'dept'} . ' '
                                   . $pat->{'ward'} . ' ' . $pat->{'bed'} ),
    $self->_make_tag_and_attribs("/bed_info")
  );

	# followup doctors
	push(@patient,
		$self->_make_tag_and_attribs('followup_doctors'),
		$self->_make_followup_doctors($pat),
		$self->_make_tag_and_attribs('/followup_doctors')
	);

  return $self->_make_block_and_attribs(NOESCAPE, 'patient_info', join('', @patient));
}

# Method:  _make_prescription
#
# Purpose: Generate XML for patient's prescription information
#
# Params:  0: Patient information hash ref
#
# Returns: Patient prescription XML scalar
sub _make_prescription {
  my ($self, $pat) = @_;

  my $prescription_count          = 0;
  my $inactive_prescription_count = 0;
  my @prescriptions;
  my %pharmacy_locations;

  # Generate the 'Prescription' XML
  my $SQL = 'SELECT * FROM rx WHERE ibex=? AND site=? ORDER BY name';
  my @rx_data;
  while (my $res = $self->{'db'}->select_rows($SQL, $pat->{'ibex'}, $pat->{'site'})) {
    push(@rx_data, $res);
  }

  my $indications = IBEX::Indication::Actions->new($self->{'org'})->get_medication_indication_descriptions();
  my $durations   = IBEX::DurationOverride::Actions->new($self->{'org'})->get_duration_override_descriptions();

  my $final_diagnosis_descriptions;
  my $patient_diagnoses = IBEX::FinalDiagnosis->new({
    'db'  => $self->{'db'},
    'drs' => $self->{'drs'},
    'org' => $self->{'org'},
    'pat' => $pat,
  })->get_diagnoses();
  for my $diagnosis (@$patient_diagnoses) {
    my $code = $diagnosis->{'code'}->{'code'};
    $final_diagnosis_descriptions->{$code} = $diagnosis->{'description'};
  }

  foreach my $res (@rx_data) {
    $res->{'type'} = IBEX::AlgMed::CURRENT_MEDICATIONS();
    $res->{'sched'} = $res->{'schedule'};
    IBEX::AlgMed::resolve_codes($res, $pat->{'site'}, $self->{'db'});
    $prescription_count++;

    my $drugcat = $res->{'drug_cat'};
    my @prescription = (
      $self->_make_block_and_attribs(ESCAPE, 'name', $res->{'name'}),
      $self->_make_block_and_attribs(ESCAPE, 'entry_timestamp', substr( $res->{'sysdate'}, 0, 12 )),
      $self->_make_user('entry_user', $res->{'usr'}),
    );

    if ($res->{'status'} eq IBEX::Medication::INACTIVE()) {
      push(@prescription,
        $self->_make_block_and_attribs(ESCAPE, 'inactive_timestamp', $res->{'chgdate'}),
        $self->_make_user('inactive_user', $res->{'usr'}),
      );
      $inactive_prescription_count++;
    }
    my @erx_fields;
    if ($res->{'pharmacy'}) {
      unless (exists $pharmacy_locations{$res->{'pharmacy'}}) {
        require IBEX::WS::ERx;
        my $erx = IBEX::WS::ERx->new($self->{'db'},
          {
            'rcopia' => $res->{'pharmacy'},
            'org' => $self->{'org'}
          }
        );
        my $response = $erx->send_command('search_pharmacy');
        if ($response->{'PharmacyList'}) {
          $pharmacy_locations{$res->{'pharmacy'}} =
            $response->{'PharmacyList'}->{'Pharmacy'}->[0]; ## sending an Rcopia ID will get one result
        }
      }
      my $pharmacy_info = $pharmacy_locations{$res->{'pharmacy'}};
      my @pharmacy_info = (
        $self->_make_block_and_attribs(ESCAPE, 'name', $pharmacy_info->{'Name'}),
        $self->_make_block_and_attribs(ESCAPE, 'phone', $pharmacy_info->{'Phone'}),
        $self->_make_block_and_attribs(ESCAPE, 'address1', $pharmacy_info->{'Address1'}),
        $self->_make_block_and_attribs(ESCAPE, 'address2', $pharmacy_info->{'Address2'}),
        $self->_make_block_and_attribs(ESCAPE, 'cross_street', $pharmacy_info->{'CrossStreet'}),
        $self->_make_block_and_attribs(ESCAPE, 'city', $pharmacy_info->{'City'}),
        $self->_make_block_and_attribs(ESCAPE, 'state', $pharmacy_info->{'State'})
      );
      my @pharmacy = (
        $self->_make_block_and_attribs(NOESCAPE, 'pharmacy', join('', @pharmacy_info))
      );
      push(@erx_fields,
        @pharmacy,
        $self->_make_block_and_attribs(ESCAPE, 'erx_status', $res->{'erx_event'})
      );
    }
    push(@prescription,
      $self->_make_block_and_attribs(ESCAPE, 'unit',                             $res->{'unit'}),
      $self->_make_block_and_attribs(ESCAPE, 'dispense',                         $res->{'dispense'}),
      $self->_make_block_and_attribs(ESCAPE, 'quantity',                         $res->{'dose'}),
      $self->_make_block_and_attribs(ESCAPE, 'schedule',                         $res->{'schedule'}),
      $self->_make_block_and_attribs(ESCAPE, $self->{'main_drug_code_mnemonic'}, $res->{'ndc'}),
      $self->_make_block_and_attribs(ESCAPE, 'drug_cat',                         $self->{'drug_categories'}{ $self->{'drug_categories'}{$drugcat}[1] }[0], 'id', ($self->{'drug_categories'}{$drugcat}[1] || 0)),
      $self->_make_block_and_attribs(ESCAPE, 'drug_subcat',                      $self->{'drug_categories'}{$drugcat}[0], 'id', $drugcat || 0),
      $self->_make_block_and_attribs(ESCAPE, 'active_ingredient_id',             $res->{'drug_id'}),
      $self->_make_block_and_attribs(ESCAPE, 'notes',                            $res->{'notes'}),
      $self->_make_block_and_attribs(ESCAPE, 'schedule_description',             $res->{'sched_text'}),
      $self->_make_block_and_attribs(ESCAPE, 'unit_description',                 $res->{'unit_text'}),
      $self->_make_block_and_attribs(ESCAPE, 'refills',                          $res->{'refills'}),
      $self->_make_block_and_attribs(ESCAPE, 'allow_substitution',               $res->{'substitute'}),
      $self->_make_block_and_attribs(ESCAPE, 'dispense_unit',                    $res->{'dispense_unit'}),
      $self->_make_block_and_attribs(ESCAPE, 'dispense_unit_description',        $res->{'dispense_unit_text'}),
      $self->_make_block_and_attribs(ESCAPE, 'erx_ndc',                          $res->{'erx_ndc'}),
      $self->_make_block_and_attribs(ESCAPE, 'antimicrobial_indication',         (exists $indications->{$res->{'indication'}} ? $res->{'indication'} : '')),
      $self->_make_block_and_attribs(ESCAPE, 'antimicrobial_indication_description', (exists $indications->{$res->{'indication'}} ? $indications->{$res->{'indication'}} : $res->{'indication'})),
      $self->_make_block_and_attribs(ESCAPE, 'daily_med_mme',                    $res->{'daily_med_mme'}),
      $self->_make_block_and_attribs(ESCAPE, 'duration_override',                (exists $durations->{$res->{'duration'}} ? $res->{'duration'} : '')),
      $self->_make_block_and_attribs(ESCAPE, 'duration_override_description',    (exists $durations->{$res->{'duration'}} ? $durations->{$res->{'duration'}} : $res->{'duration'})),
      $self->_make_block_and_attribs(ESCAPE, 'rx_indication',                    $res->{'ctl_sub_indication'}),
      $self->_make_block_and_attribs(ESCAPE, 'rx_indication_description',        $final_diagnosis_descriptions->{$res->{'ctl_sub_indication'}}),
      @erx_fields,
    );

    push(@prescriptions,
      $self->_make_block_and_attribs(NOESCAPE,
        'prescription', join('', @prescription),
        'id',           $res->{'losecs'},
        'is_inactive',  ($res->{'status'} eq IBEX::Medication::INACTIVE()),
      ),
    );
  }

  return $self->_make_block_and_attribs(NOESCAPE,
    'prescriptions', join('', @prescriptions),
    'count',         $prescription_count,
    'active',        ($prescription_count - $inactive_prescription_count),
    'inactive',      $inactive_prescription_count
  );
}

# Method:  _make_problem_list
#
# Purpose: Generate XML for patient's problem list information
#
# Params:  0: Patient information hash ref
#
# Returns: Patient problem list XML scalar
sub _make_problem_list {
  my ($self, $pat) = @_;

  my @problems;
  # Get the problem list data
  my $problem_list = IBEX::ProblemList->new( { 'patient' => $pat } );
  my @problem_objs = $problem_list->get_problems();

  foreach my $problem ( @problem_objs ) {
    my @episode_objs = $problem->get_episodes();
    # Add each Problem block to problems array
    push(@problems,
      $self->_make_tag_and_attribs('problem'),
      $self->_make_block_and_attribs(ESCAPE, 'problem_code', $problem->get_code()),
      $self->_make_block_and_attribs(ESCAPE, 'problem_code_system', $problem->get_code_system()),
      $self->_make_block_and_attribs(ESCAPE, 'problem_name', $problem->get_name()),
    );

    # Get all the episode data for the specific problem
    my @episodes;
    foreach my $episode ( @episode_objs ) {

      # Save the episode data
      push(@episodes,
        $self->_make_tag_and_attribs('episode'),
        $self->_make_block_and_attribs(ESCAPE, 'problem_display', $episode->get_problem_display()),
        $self->_make_block_and_attribs(ESCAPE, 'status_code', $episode->status_code),
        $self->_make_block_and_attribs(ESCAPE, 'status_display', $episode->status_display()),
        $self->_make_block_and_attribs(ESCAPE, 'status_code_system', $episode->status_code_system()),
        $self->_make_block_and_attribs(ESCAPE, 'onset_date', $episode->onset_date()),
        $self->_make_block_and_attribs(ESCAPE, 'resolution_date', $episode->resolution_date()),
        $self->_make_block_and_attribs(ESCAPE, 'entered_by', $episode->get_entered_by()),
        $self->_make_block_and_attribs(ESCAPE, 'notes', $episode->comment()),
        $self->_make_block_and_attribs(ESCAPE, 'modify_date', $episode->modify_date()),
        $self->_make_block_and_attribs(ESCAPE, 'encounter_id', $episode->external_id()),
        $self->_make_block_and_attribs(ESCAPE, 'snomed_code', $episode->get_snomed_code(1)),
        $self->_make_block_and_attribs(ESCAPE, 'snomed_status_code', $self->{ 'idx_misc_cache' }->{ $self->{ 'site' } }->{ PROBLEM_LIST_TYPE() }->{ $episode->status_code() }),
        $self->_make_tag_and_attribs("/episode"),
      );
    }
    # Add the Episodes block
    push(@problems,
      $self->_make_block_and_attribs(NOESCAPE,
      'episodes', join('',@episodes),
      'count', scalar @episode_objs,
      ));
    # Add the closing problem tag
    push(@problems, $self->_make_tag_and_attribs("/problem"));
  }

  # Return the complete ProblemList block
  return $self->_make_block_and_attribs(NOESCAPE,
    'problem_list', join('',@problems),
    'count', scalar @problem_objs,
  );
}

# Method:  _make_tag
#
# Purpose: Generate a tag with a given name and value
#
# Params:  0: Tag name
#          1: Tag value
#
# Returns: XML tag scalar
sub _make_tag {
  my ($self, $name, $value) = @_;

  my $key = join('|', $name, $value);
  unless(exists($TAGS{$key})) {
    my $tag = join('', '<', $name, '>', $self->_escape($value), '</', $name, '>', "\n");

    # Timestamps are generally going to be unique, so caching them is not
    # worth the memory use
    if ($name =~ /timestamp/) {
      return $tag;
    } else {
      $TAGS{$key} = $tag;
    }
  }

  return $TAGS{$key};
}

# Method:  _make_tag_and_attribs
#
# Purpose: Generate an XML tag scalar (which optionally contains one or more
#          name="value" pairs within it)
#
# Params:  0: Tag name
#          1: List of attribute names and values
#
# Returns: Tag and attributes XML scalar
sub _make_tag_and_attribs {
  my $self = shift;
  my $name = shift;
  my ($ix, @att);

  my $key = join('|', $name, @_);
  unless(exists($TAGS{$key})) {
    # Only process @_ if it has an even length
    unless (@_ % 2) {
      for ($ix = 0; $ix < @_; $ix += 2) {
        last unless $_[$ix] =~ /\S/;

        my $value = $_[ $ix + 1 ];
        $value =~ s/\s+$//;

        push(@att, join('', $_[$ix], '="', $self->_escape($value), '"'));
      }
    }

    my $tag = '<' . join(' ', $name, @att) . ">";
    $TAGS{$key} = $tag;
  }
  return $TAGS{$key};
}

# Method:  _make_timers
#
# Purpose: Generate XML for patient's timers information
#
# Params:  0: Patient information hash ref
#
# Returns: Patient timers XML scalar
sub _make_timers {
  my ($self, $pat) = @_;

  my @timers;

  my $SQL = "SELECT mins,type,service,trxdate,thrudate,losecs,name,usr,usrchg,
                 datechg,doctor,lvlpts,cr,amt,qty,face,alienkey
             FROM trx
             WHERE ibex=? AND site=? AND
                   type IN('"
    . TRX_RN_TIMERS() . "','" . TRX_AUTO_TIMERS() . "','" . TRX_MANUAL_TIMERS() . "')";
  while (my $timedat = $self->{'db'}->select_rows($SQL, $pat->{'ibex'}, $pat->{'site'})) {
    my @timersparts = ($self->_make_block_and_attribs(ESCAPE, 'type', $timedat->{'type'}));

    if ($timedat->{'type'} eq TRX_AUTO_TIMERS) {
      if ($timedat->{'service'} >= SERVICE_TIMERS_LIMIT) {
        push(@timersparts, $self->_make_block_and_attribs(ESCAPE, 'type_description', 'medication timer'));
      } else {
        push(@timersparts, $self->_make_block_and_attribs(ESCAPE, 'type_description', 'auto timer'));
      }

    } elsif ($timedat->{'type'} eq TRX_RN_TIMERS) {
      push(@timersparts, $self->_make_block_and_attribs(ESCAPE, 'type_description', 'RN timer'));
      $timedat->{'name'} = TIMER_SERVICES->{ $timedat->{'service'} };

    } else {
      push(@timersparts, $self->_make_block_and_attribs(ESCAPE, 'type_description', 'manual timer'));
    }

    push(@timersparts,
      $self->_make_block_and_attribs(ESCAPE, 'sub_type', $timedat->{'service'}),
      $self->_make_block_and_attribs(ESCAPE, 'desc', $timedat->{'name'}),
    );

    if ($timedat->{'type'} eq TRX_AUTO_TIMERS ||
        $timedat->{'type'} eq TRX_MANUAL_TIMERS) {
      push(@timersparts,
        $self->_make_block_and_attribs(ESCAPE, 'entry_timestamp', $timedat->{'trxdate'}),
        $self->_make_user('entry_user', $timedat->{'usr'}),
        $self->_make_block_and_attribs(ESCAPE, 'complete_timestamp', $timedat->{'thrudate'}),
      );
    } else {
      push(@timersparts,
        $self->_make_block_and_attribs(ESCAPE, 'entry_timestamp', substr($pat->{'ibex'}, 0, 12)),
        $self->_make_user('entry_user', $timedat->{'usr'}),
        $self->_make_block_and_attribs(ESCAPE, 'complete_timestamp', $timedat->{'trxdate'}),
      );
    }

    push(@timersparts,
      $self->_make_user('complete_user', $timedat->{'usrchg'}),
      $self->_make_block_and_attribs(ESCAPE, 'mins', $timedat->{'mins'}),
    );

    push(@timers,
      $self->_make_block_and_attribs(NOESCAPE,
        'timer', join('', @timersparts),
        'id',    $timedat->{'losecs'}
      ),
    );
  }

  return $self->_make_block_and_attribs(NOESCAPE,
    'timers', join('', @timers),
    'count', (scalar @timers)
  );
}

# Method:  _make_user
#
# Purpose: Generate a user block (type varies based on input tag name) XML
#          scalar or list of element scalars
#
# Params:  0: Tag name
#          1: drs.num value
#          2: Separate element flag.  If provided, this routine will
#             return a list of element scalars where each element's name
#             and value are the name and value of what would normally be
#             included in the element as attributes.  The first element
#             will be the element in its usual format (with attributes)
#
# Returns: User block XML scalar or list of scalars
sub _make_user {
  my ($self, $tag, $drsnum, $attribute_elements_flag) = @_;

  $attribute_elements_flag ||= 0;

  unless(exists($STAFF_TAGS{$drsnum}->{$tag}->{$attribute_elements_flag})) {
    my $ref_staff = $self->_staff_lookup($drsnum);
    my $element = $self->_make_block_and_attribs(NOESCAPE, $tag, $self->_username($drsnum), %{$ref_staff});

    push(@{$STAFF_TAGS{$drsnum}->{$tag}->{$attribute_elements_flag}}, $element);

    if ($attribute_elements_flag) {
      foreach (keys(%{$ref_staff})) {
        push(@{$STAFF_TAGS{$drsnum}->{$tag}->{$attribute_elements_flag}}, $self->_make_block_and_attribs(NOESCAPE, $tag . '_' . $_, $ref_staff->{$_}));
      }
    }
  }

  return @{$STAFF_TAGS{$drsnum}->{$tag}->{$attribute_elements_flag}};
}

# Method:  _pat_demographics
#
# Purpose: Generate XML for patient's demographic information
#
# Params:  0: Patient information hash ref
#          1: array ref of demographic codes
#          2: optional scalar tag (will use type otherwise)
#
# Returns: Patient demographic XML array
sub _pat_demographics {
  my ($self, $pat, $demos, $tag) = @_;

  require IBEX::Patient::Constants;
  my @demographics;
  # It is acknowledged that there is some extra overhead (left joins) for demographics other than race.
  # However, the impact is very small.
  my $sql = 'SELECT d.id, ds.code, ds.description, d.other_text FROM demographics d '
          . 'LEFT JOIN demographics_admin_map dam ON d.type=dam.type AND d.id=dam.code AND d.site=dam.site '
          . 'LEFT JOIN demographics_standards ds ON ds.type=dam.type AND ds.code=dam.standard_code AND ds.site=dam.site '
          . 'WHERE d.type=? AND d.ibex=? AND d.site=?';
  foreach my $code ( @{$demos} ) {
    my (@demoparts, @tempdata);
    my $type = IBEX::Patient::Constants::DEMOGRAPHICS_MAP()->{$code};
    while (my $demodata = $self->{'db'}->select_rows($sql, $code, $pat->{'ibex'}, $pat->{'site'})) {
      push @tempdata, $demodata;
    }
    foreach my $demodata ( @tempdata ) {
      $pat->{$type} = $demodata->{'id'};
      if ($type eq RACE()) {
        push @demoparts, $self->_pat_info(NOESCAPE, $type, $self->_race_info($pat, $type, 'alternate_code', $demodata));
      } elsif ($type eq GENDER_IDENTITY() || $type eq SEXUAL_ORIENTATION()) {
        push @demoparts, $self->_pat_info(NOESCAPE, $type, $self->_idx_with_other_info($pat, $type, 'snomed_code', $demodata));
      } else {
        push @demoparts, $self->_pat_info(NOESCAPE, $type, $self->_idx_info($pat, $type, 'alternate_code'));
      }
    }

    push @demographics, $self->_make_block_and_attribs(NOESCAPE,
      ($tag ? $tag : $type . 's'), join('', @demoparts),
      'count',     (scalar @demoparts)
    );
  }

  return @demographics;
}

# Method:  _pat_info
#
# Purpose: Generate the XML tags for one piece of patient information
#
# Params:  0: No escape flag (if provided, value is not escaped)
#          1: Field name
#          2: Field value
#
# Returns: Patient information XML scalar
sub _pat_info {
  my ($self, $noescape, $field, $value, @attribs) = @_;

  return $self->_make_block_and_attribs($noescape, $field, $value, @attribs);

}

# Method:  _process_markup
#
# Purpose: Generate XML for a chart line's data
#
# Params:  0: Chart line hash ref
#
# Returns: Chart line XML
sub _process_markup {
  my ($self, $dat, $emr) = @_;

  unless(exists($MARKUPS{$dat->{'data'}})) {
    my (@xml, $row_text, @sentence);

    # Name side markup - ^chart writer^javascript^charge by documentation^risk^clinical id^mdm
    # Value side markup - verbage^charge by documentation^abnormal^clinical id^risk^lmrp^mdm
    foreach my $ele (split /\&/, $dat->{'data'}) {
      my $abnormal = (index($ele, '^U') > -1) ? 1 : 0;
      $ele = _strip_markup($ele);

      if ($ele !~ /^\^/) {
        push(@xml, $self->_make_abnormal($ele, $abnormal));
        next;
      }

      my ($type, $content) = (substr($ele, 1, 1), substr($ele, 2));
      next if SKIPMARKUP->{$type};

      my ($txt, $risk, $clinical_id, $lmrp, $mdm, $opt_rev, $data_rev, $lrisk,
          $bill_type, $bill_code, $bill_type_id);

      my ($name, $value) = split(/=/, $content, 2);
      my @value_parts = split(/\^/, $value);
      if ($name || $value) {
        my @name_parts  = split(/\^/, $name);

        # Billing
        my $bill =
          ($value_parts[ VALUE_CHARGE_BY_DOC() ] =~ /\S/) ? $value_parts[ VALUE_CHARGE_BY_DOC() ] :
                                                            $name_parts[ NAME_CHARGE_BY_DOC() ];
        if (substr($bill, 0, 1) eq 'Q') {
          $bill_type_id = substr($bill, 1, 1);
          ($bill_type, $bill_code) = (BILLTYPE->{$bill_type_id}, substr($bill, 2));
        }

        # Risk
        $risk =
          ($value_parts[ VALUE_RISK() ] =~ /\S/) ? $value_parts[ VALUE_RISK() ] :
                                                   $name_parts[ NAME_RISK() ];

        # Clinical id (SNOMED)
        $clinical_id =
          ($value_parts[ VALUE_CLINICAL_ID() ] =~ /\S/) ? $value_parts[ VALUE_CLINICAL_ID() ] :
                                                          $name_parts[ NAME_CLINICAL_ID() ];

        # LMRP
        $lmrp = $value_parts[ VALUE_LMRP() ];

        # Medical Decision Making (MDM)
        my ($mdm_left, $mdm_right);
        $mdm_left = $name_parts[ NAME_MDM() ]    if $name_parts[ NAME_CLINICAL_ID() ];
        $mdm_right = $value_parts[ VALUE_MDM() ] if $value_parts[ VALUE_CLINICAL_ID() ];
        $mdm = ($mdm_right) ? $mdm_right : $mdm_left;

        if ($mdm && $mdm =~ /^(\d)(\d)(\d)$/) {
          $opt_rev  = $1;
          $data_rev = $2;
          $lrisk    = $3;
        }

        # Text
        $txt = join(' ', $name_parts[ NAME_CHART_WRITER() ], $value_parts[ VALUE_VERBAGE() ]);
      } else {
        $txt = $content;
      }

      $txt =~ s/^\s+//;
      $txt =~ s/\s+$//;

      push(@xml,
        $self->_make_tag_and_attribs(DATA,
          'billing_type_id',  $bill_type_id,
          'billing_type',     $bill_type,
          'billing_code',     $bill_code,
          'risk',             $risk,
          'abnormal',         $abnormal,
          'clinical_id',      $clinical_id,
          'lmrp',             $lmrp,
          'options_reviewed', $opt_rev,
          'data_reviewed',    $data_rev,
          'level_of_risk',    $lrisk
        ),
        $self->_make_block_and_attribs(ESCAPE(), TEXT(), $txt)
      );

      if ($clinical_id) {
        # Get the value part of the text
        push @xml, $self->_make_block_and_attribs(ESCAPE(), VALUE(), $value_parts[ VALUE_VERBAGE() ]);

        require IBEX::ClinicalId;
        my $clin_id = IBEX::ClinicalId->new({'clinical_id'=>$clinical_id,'site'=>$self->{'org'}->{$emr->{'site'}}->{'nctcs'}});
        if (my $count = @{$clin_id->{'codes'}}) {
          push @xml, $self->_make_tag_and_attribs('codes', 'count', $count);
          require IBEX::CodeSystem;
          foreach my $code (@{$clin_id->{'codes'}}) {
            my $code_system = IBEX::CodeSystem->new($code->{'code_system'});
            push @xml, $self->_make_block_and_attribs(ESCAPE(),
              'code' => $code->{'code'},
              'type' => $code_system->get_display(),
              'oid'  => $code_system->get_oid(),
            );
          }
          push @xml, $self->_make_tag_and_attribs('/codes');
        }
      }

      ## For repeating phrases, remove the ending punctuation, then check if
      ## there's a new phrase encountered. If there is, push the old phrase's
      ## list onto the array keeping all the text and clear @sentence so we can
      ## start over.  Otherwise, push the text onto @sentence.
      $txt =~ s/[,\.]\s*$//;
      if ($emr->remove_repeating_phrases($txt)) {
        $row_text .= (join ', ', @sentence, $txt) . '. ';
        @sentence = ();
      }
      else {
        push @sentence, $txt;
      }

      push(@xml, $self->_make_tag_and_attribs('/' . DATA));
    }
    if (@sentence) {
      $row_text .= (join ', ', @sentence) . '.';
    }
    $emr->reset_phrase_count();

    push @xml, $self->_make_tag(ENTRY_TEXT, $row_text);

    $MARKUPS{$dat->{'data'}} = join('', @xml);
  }

  return $MARKUPS{$dat->{'data'}};
}

# Method: _race_info
#
# Purpose: Generate <code>..</code> and <desc>..</desc> blocks from idx table
#          and <omb_code>..</omb_code> and <omb_desc>..</omb_desc> blocks from demographics_standards table lookups.
#
# Params:  0: Patient information hash ref
#          1: Code name
#          2: Misc name
#          3: Additional standards info
#
# Returns: race info XML scalar
sub _race_info {
  my ($self, $pat, $code, $misc, $demodata) = @_;

  my $xml = $self->_idx_info($pat, $code, $misc);
  $xml .= join('',
    $self->_make_block_and_attribs(ESCAPE, 'omb_code', $demodata->{'code'}),
	$self->_make_block_and_attribs(ESCAPE, 'omb_desc', $demodata->{'description'})
  );

  return $xml;
}

# Method:  _reset
#
# Purpose: Reset object information that should get reset after a call to
#          output()
#
# Params:  None
#
# Returns: None
sub _reset {
  my $self = shift;
  $self->{'patient_count'} = 0;
  $self->{'XML'}           = [];

  return;
}

# Method:  _setup_caches
#
# Purpose: Set up two caches of idx table information.  One that links a
#          site, type, and name combination to an idx.id value, and one
#          that links a site, type, and id combinations to an idx.name value.
#
# Params:  None
#
# Returns: None
sub _setup_caches {
  my $self = shift;

  my $types = join(',', map { "'$_->{type}'" } values(%{ CODES() }));

  # Get the list of sites that the user's site shares from
  my %sites;
  require IBEX::CodeShare;
  my $cs = IBEX::CodeShare->new( $self->{'db'}, $self->{'site'} )->get_all_cs();
  $self->{'code_share'} = $cs;

  foreach my $site (keys(%{ $self->{'org'} })) {
    foreach (keys %{ $cs }) {
      next unless $cs->{$_} =~ /\d/;
      $sites{ $cs->{$_} }++;
    }
  }

  return unless (%sites);

  # Pull all codes of required types from specified sites.  Fear not!  This
  # query was tested at Inova and it returned a mere 722 rows (out of 8,477)
  # and processed them in .005 seconds.
  my $sql = 'SELECT site,type,name,id,misc FROM idx
             WHERE type IN(' . $types . ') AND
                   site IN(' . join(',', keys(%sites)) . ')';

  while (my $res = $self->{'db'}->select_rows($sql)) {
    $self->{'idx_id_cache'  }->{ $res->{'site'} }->{ $res->{'type'} }->{ $res->{'name'} } = $res->{'id'};
    $self->{'idx_name_cache'}->{ $res->{'site'} }->{ $res->{'type'} }->{ $res->{'id'}   } = $res->{'name'};
    $self->{'idx_misc_cache'}->{ $res->{'site'} }->{ $res->{'type'} }->{ $res->{'id'}   } = $res->{'misc'};
  }

  return;
}

# Method:  _setup_org
#
# Purpose: Set up and return org table information hash ref for object.  Tries
#          to use provided hash ref and will look up any columns that it needs
#          if they are not provided.
#
# Params:  0: Options hash ref (might contain 'org' key)
#          1: Site number
#
# Returns: None
sub _setup_org {
  my $self    = shift;
  my $options = shift;
  my $site    = shift;

  return if (exists $self->{'org'}->{$site});

  my $org;
  require IBEX::CodeShare;
  my $cs = IBEX::CodeShare->new( $self->{'db'}, $site )->get_all_cs();
  my %mapping = (
    'admitcs' => IBEX::CodeShare::TRIAGE(),
    'exitcs' => IBEX::CodeShare::DISPO(),
    'paycs' => IBEX::CodeShare::PAYMENT(),
    'concs' => IBEX::CodeShare::CONDITION(),
    'racecs' => IBEX::CodeShare::RACE(),
    'langcs' => IBEX::CodeShare::LANGUAGE(),
    'ethnicitycs' => IBEX::CodeShare::ETHNICITY(),
    'ttrancs' => IBEX::CodeShare::TRIAGE_TRANSPORT(),
    'dtrancs' => IBEX::CodeShare::DISPO_TRANSPORT(),
    'urgcs' => IBEX::CodeShare::URGENCY(),
    'nctcs' => IBEX::CodeShare::CHARTING(),
    'vscs' => IBEX::CodeShare::FLOWSHEET(),
    'imgtlcs' => IBEX::CodeShare::IMAGE_TITLE(),
    'callbackcs' => IBEX::CodeShare::CALL_BACK(),
  );
  my @columns = (qw(root admdoc attdoc refdoc site name street_1 street_2 city state zip opts));

  # Options hash ref was provided with an org information hash ref
  if (ref $options eq ref {} &&
      exists $options->{'org'} &&
      ref $options->{'org'} eq ref {}) {
    $org = $options->{'org'};

    # Look up any columns that are missing and put them into the org
    # information hash ref
    my @lookup_list = grep { !exists $org->{$_} } @columns;
    my @cs_lookup_list = grep { !exists $org->{$_} } keys %mapping;
    if (@lookup_list) {
      my $cols = join(',', @lookup_list);
      my $res = $self->{'db'}->select_row("SELECT $cols FROM org WHERE site=$site");

      foreach (@lookup_list) {
        $org->{$_} = $res->{$_};
      }
    }
    foreach (@cs_lookup_list) {
      $org->{$_} = $cs->{$mapping{$_}};
    }

    # Options hash ref was not provided with an org information hash ref,
    # so create it
  } else {
    my $cols = join(',', @columns);
    $org = $self->{'db'}->select_row("SELECT $cols FROM org  WHERE site=$site");
    foreach (keys %mapping) {
      $org->{$_} = $cs->{$mapping{$_}};
    }
  }

  $self->{'org'}->{$site} = $org;
}

# Method: _pat_indicators_lookup
#
# Purpose: Look up Custom Indicators from pat_indicators table
#
# Params:  0: patient ibex number
#
# Returns: Patient indicators array
#
sub _pat_indicators_lookup {
	my ($self, $pat) = @_;

	my @indicators;
	my @indicator_data;

	unless ($self->{'indicator_db'}) {
		$self->{'indicator_db'} = IBEX::DB->allocate(IBEX::DB->opendb_DBI());
	}

	my $sql = 'SELECT type, description, pat_indicators.code, template, pat_indicators.cs_site FROM pat_indicators, custom_indicators WHERE ibex=?
				AND pat_indicators.site=? AND pat_indicators.cs_site = custom_indicators.site AND
				pat_indicators.type = custom_indicators.code AND pat_indicators.admreq = ?';


	while (my $res = $self->{'indicator_db'}->select_rows($sql, $pat->{'ibex'}, $pat->{'site'}, 'N')) {
	  push @indicator_data, $res;
	}

	my $ci_obj = IBEX::CustomIndicators->new($self->{'indicator_db'}, $pat->{'site'});

	foreach my $indicator (@indicator_data) {
	  my $template = $ci_obj->get_code_data($indicator->{'type'},$indicator->{'code'}, $indicator->{'cs_site'});
	  push(@indicators,
		$self->_make_tag_and_attribs("custom_indicator"),
		$self->_make_block_and_attribs(ESCAPE, 'type', $indicator->{'type'}),
		$self->_make_block_and_attribs(ESCAPE, 'typedesc', $indicator->{'description'}),
		$self->_make_block_and_attribs(ESCAPE, 'value', $indicator->{'code'}),
		$self->_make_block_and_attribs(ESCAPE, 'description', $template->{'description'}),
		$self->_make_tag_and_attribs("/custom_indicator")
	  );
	}

	return @indicators;
}

# Method: _pat_id_lookup
#
# Purpose: Look up Patient IDs from patient_id table
#
# Params:  0: patient ibex number
#
# Returns: Patient ID array
#
sub _pat_id_lookup {
  my ($self, $pat) = @_;

  my @id_data;
  my @ids;

  my $sql = "SELECT p.patient_id, t.type_desc, t.type_desc_short, t.type
			FROM patient_id AS p, patient_id_type AS t
			WHERE p.patient_id_type_id = t.patient_id_type_id AND
			p.ibex = ? AND p.site = ?";

  while (my $res = $self->{'db'}->select_rows($sql, $pat->{'ibex'}, $pat->{'site'})) {
    push @id_data, $res;
  }

  foreach my $pat_id (@id_data) {
    push(@ids,
      $self->_make_tag_and_attribs("id"),
	  $self->_make_block_and_attribs(ESCAPE, 'type', $pat_id->{'type'}),
	  $self->_make_block_and_attribs(ESCAPE, 'short_desc', $pat_id->{'type_desc_short'}),
	  $self->_make_block_and_attribs(ESCAPE, 'long_desc', $pat_id->{'type_desc'}),
	  $self->_make_block_and_attribs(ESCAPE, 'value', $pat_id->{'patient_id'}),
	  $self->_make_tag_and_attribs("/id")
	);
  }

  return @ids;
}

# Method: _address_lookup
#
# Purpose: Look up Patient Address from adr table
#
# Params:  0: patient medrec value
#
# Returns: Patient address hash ref
#
sub _address_lookup {
	my ($self, $pat) = @_;

	unless (exists $pat->{'address'}) {
		unless ($self->{'adr_db'}) {
			$self->{'adr_db'} = IBEX::DB->allocate(IBEX::DB->opendb_DBI());
		}
	  my $res = $self->{'adr_db'}->select_row("SELECT addr1, addr2, city, state, zip, county FROM adr WHERE medrec=?", $pat->{'medrec'});
	  foreach (keys %{$res}) {
	    $pat->{$_} = $res->{$_};
	  }
	}

	return $pat;
}

# Method:  _build_medication_service_content
#
# Purpose: Generate content for medication_service xml segment
#
# Params:  0: Single medication object
#
# Returns: Single patient medication services XML reference and inactive/active
#
sub _build_medication_service_content {

    my ( $self, $order ) = @_;

    my $formulary = IBEX::Formulary->new($self->{'site'}, $self->{'db'});
    my $indications = IBEX::Indication::Actions->new($self->{'org'})->get_medication_indication_descriptions();

    my $is_inactive = 0;

    my $status = $order->get_med_status();
    my $verbiage = $status->{'verbiage'};
    $verbiage =~ s/\s//g;
    my $status_attribs = {};
    if ($status->{'custom'}) {
      $status_attribs->{'custom'} = 1;
      $status_attribs->{'code'} = $status->{'code'};
    }

    my @med_servs = (
      $self->_make_block_and_attribs(ESCAPE, 'name', $order->get_name()),
      $self->_make_block_and_attribs(ESCAPE, 'entry_timestamp', $order->{'order_date'}),
      $self->_make_user('entry_user', $order->{'order_usr'},     1),
      $self->_make_user('order_for_user', $order->{'order_for_usr'}, 1),
      $self->_make_block_and_attribs(ESCAPE, 'order_number', $order->{'order_number'}),
      $self->_make_block_and_attribs(ESCAPE, 'med_status', $verbiage, %{$status_attribs}),
    );

    unless ($order->is_active()) {
      my ($date, $user) =
        ($order->is_cancelled) ? $order->get_cancel_data() :
                                 $order->get_delete_data();
      push(@med_servs,
        $self->_make_block_and_attribs(ESCAPE, 'inactive_timestamp', $date),
        $self->_make_user('inactive_user', $user, 1),
      );

      $is_inactive++;
    }

    foreach ('ack', 'hold', 'unhold', 'give', 'discontinue', 'discontinued') {
    	if ( MEDSVC_STATUS->{$_} eq $verbiage) {
	      if (int($order->{ $_ . '_date' })) {
	        push(@med_servs,
	          $self->_make_user($_ . '_user', $order->{ $_ . '_usr' }, 1),
	          $self->_make_block_and_attribs(ESCAPE, $_ . '_date',    $order->{ $_ . '_date' }),
	          $self->_make_block_and_attribs(ESCAPE, $_ . '_sysdate', $order->{ $_ . '_sysdate' } || $order->{ $_ . '_date' }),
	        );
	      } else {
	        push(@med_servs,
	          $self->_make_user($_ . '_user', undef, 1),
	          $self->_make_block_and_attribs(ESCAPE, $_ . '_date', ''),
	          $self->_make_block_and_attribs(ESCAPE, $_ . '_sysdate', ''),
	        );
	      }
	    }
    }

    my @custom_actions;
    foreach my $custom (sort {$a->{'sysdate'} <=> $b->{'sysdate'}} values %{$order->get_custom_actions()}) {
      my @data = (
        $self->_make_user('entry_user', $custom->{'entry_user'}, 1),
        $self->_make_block_and_attribs(ESCAPE, 'entry_date', $custom->{'entry_date'}),
        $self->_make_block_and_attribs(ESCAPE, 'entry_sysdate', $custom->{'sysdate'}),
      );

      push @custom_actions, $self->_make_block_and_attribs(NOESCAPE, 'action', join('', @data),
        'code'        => $custom->{'code'},
        'description' => $custom->{'description'},
        'verbiage'    => $custom->{'verbiage'},
        'color'       => $custom->{'color'},
      );
    }
    push @med_servs, $self->_make_block_and_attribs(NOESCAPE, 'actions', join('', @custom_actions), 'count'=>scalar(@custom_actions));

    my $dose = $order->get_dose();
    $dose = ($dose =~ /\S/) ? $dose : '*';

    my $source_indication = $order->get_med_indication;
    my $indication = exists $indications->{$source_indication} ? $source_indication : '';
    my $indication_description = exists $indications->{$source_indication} ? $order->get_med_indication_description : $source_indication;
    push(@med_servs,
         $self->_make_block_and_attribs(ESCAPE, 'dosage',             $order->get_dose_unit_description()),
         $self->_make_block_and_attribs(ESCAPE, 'dose',               $dose),
         $self->_make_block_and_attribs(ESCAPE, 'unit',               $order->get_unit()),
         $self->_make_block_and_attribs(ESCAPE, 'route',              $order->get_route),
         $self->_make_block_and_attribs(ESCAPE, 'time',               $order->get_med_time),
         $self->_make_block_and_attribs(ESCAPE, 'repeat',             $order->get_med_repeat),
         $self->_make_block_and_attribs(ESCAPE, 'notes',              $order->get_med_notes),
         $self->_make_block_and_attribs(ESCAPE, 'rate',               $order->get_rate),
         $self->_make_block_and_attribs(ESCAPE, 'rate_unit',          $order->get_rate_unit),
         $self->_make_block_and_attribs(ESCAPE, 'schedule',           $order->get_med_time_description, 'code', $order->{'med_time'}),
         $self->_make_block_and_attribs(ESCAPE, 'type',               $order->get_type),
         $self->_make_block_and_attribs(ESCAPE, 'product_code',       $order->get_product_code()),
         $self->_make_block_and_attribs(ESCAPE, 'procedure_code',     $order->get_procedure_code()),
         $self->_make_block_and_attribs(ESCAPE, 'antimicrobial_indication', $indication),
         $self->_make_block_and_attribs(ESCAPE, 'antimicrobial_indication_description', $indication_description),
    );

    if ($order->is_given() && $order->{'iv_type'} =~ /\S/ && $order->{'stop_sysdate'} =~ /^\d+$/) {
      my ($stop_sysdate, $stop_date, $stop_usr);
      if ($order->{'iv_type'} eq 'Injection') {
        ($stop_date, $stop_usr, $stop_sysdate) = $order->get_give_data();
      } else {
        ($stop_date, $stop_usr, $stop_sysdate) = @{$order}{ 'stop_date', 'stop_usr', 'stop_sysdate' };
      }

      # Append the last two digits of the give_date value to the stop_date
      # value to calculate duration because give_date is 14 digits and
      # stop_date is only 12 and without matching seconds in the two
      # values, the calculated duration minutes may be slightly off.
      my $duration_mins = IBEX::Time::diff_minutes($order->{'give_date'}, $stop_date . substr($order->{'give_date'}, 12, 2));

      push(@med_servs,
           $self->_make_user('stop_user', $stop_usr, 1),
           $self->_make_block_and_attribs(ESCAPE, 'stop_date',    $stop_date),
           $self->_make_block_and_attribs(ESCAPE, 'stop_sysdate', $stop_sysdate),
           $self->_make_block_and_attribs(ESCAPE, 'duration',     $duration_mins),
      );
    }

    push(@med_servs,
      $self->_make_block_and_attribs(ESCAPE, 'route_description', $order->get_route_description()),
      $self->_make_block_and_attribs(ESCAPE, 'time_description', $order->get_med_time_description()),
      $self->_make_block_and_attribs(ESCAPE, 'unit_description', $order->get_printed_unit_description()),
    );

    if ($order->is_drug() || $order->is_combo()) {
      my @formularies;
      foreach my $comp ($order->get_components()) {
        my $dose    = $comp->get_entered_dose();
        $dose = ($dose =~ /\S/) ? $dose : '*';
        my (@category_data, @subcategory_data);
        if (my $drugcat = $comp->{'drug_category_id'}) {
          push @category_data, $self->{'drug_categories'}->{$self->{'drug_categories'}->{$drugcat}->[1]}->[0], 'id', ($self->{'drug_categories'}->{$drugcat}->[1] || 0);
          push @subcategory_data, $self->{'drug_categories'}->{$drugcat}->[0], 'id', $drugcat || 0;
        }


        # Get formularies containing the component.
        # Combo meds are never on formulary, so we'll only add them on the drug level
        if ($order->is_drug) {
          push @formularies, $self->_make_block_and_attribs(NOESCAPE, 'formulary', 'inpatient', 'code', 'i') if $formulary->is_inpatient($comp->get_packaging_id());
          push @formularies, $self->_make_block_and_attribs(NOESCAPE, 'formulary', 'outpatient', 'code', 'o') if $formulary->is_outpatient($comp->get_packaging_id());
          push @formularies, $self->_make_block_and_attribs(NOESCAPE, 'formulary', 'machine', 'code', 'm') if $formulary->is_machine($comp->get_packaging_id());
        }

        my $component = join('',
          $self->_make_block_and_attribs(ESCAPE,   'name',                 $comp->get_full_name()),
          $self->_make_block_and_attribs(ESCAPE,   'dosage',               $comp->get_dose_unit_description()),
          $self->_make_block_and_attribs(ESCAPE,   'dose',                 $dose),
          $self->_make_block_and_attribs(ESCAPE,   'dose_form',            $comp->get_drug_form()),
          $self->_make_block_and_attribs(ESCAPE,   'dose_form_code',       $comp->get_drug_form_id()),
          $self->_make_block_and_attribs(ESCAPE,   'unit',                 $comp->get_entered_unit()),
          $self->_make_block_and_attribs(ESCAPE,   $self->{'main_drug_code_mnemonic'}, $comp->get_packaging_id()),
          $self->_make_block_and_attribs(ESCAPE,   'drug_cat',             @category_data),
          $self->_make_block_and_attribs(ESCAPE,   'drug_subcat',          @subcategory_data),
          $self->_make_block_and_attribs(ESCAPE,   'active_ingredient_id', $comp->get_active_id),
          $self->_make_block_and_attribs(ESCAPE,   'frmcode',              $formulary->get_hosp_id_by_ndc($comp->get_packaging_id())),
          $self->_make_block_and_attribs(ESCAPE,   'formulation_id',       $comp->{'drug_id'}),
          $self->_make_block_and_attribs(ESCAPE,   'unit_description',     $comp->get_entered_unit_printed_description()),
          $self->_make_block_and_attribs(ESCAPE,   'product_code',         $comp->get_product_code()),
          $self->_make_block_and_attribs(ESCAPE,   'procedure_code',       $comp->get_procedure_code()),
          $self->_make_block_and_attribs(ESCAPE,   'service',              $comp->get_service()),
          $self->_make_block_and_attribs(ESCAPE,   'type',                 $comp->get_type()),
          $self->_make_block_and_attribs(ESCAPE,   'cvx',                  $comp->get_cvx_code()),
          $self->_make_block_and_attribs(ESCAPE,   'rxnorm',               $comp->get_rxcui()),
        );

        push(@med_servs, $self->_make_block_and_attribs(NOESCAPE, 'component', $component, 'id', $comp->{'id'}));
      }
      push @med_servs, $self->_make_block_and_attribs(NOESCAPE, 'formularies', join('', @formularies));
    }

    return ( \@med_servs, $is_inactive );

}

# Method:  _staff_lookup
#
# Purpose: If necessary, look up the caregiver information for a given drs.num.
#          Uses caching, so if the value has been previously retrieved, it is
#          returned from the cache.
#
# Params:  0: drs.num value
#
# Returns: Caregiver information hash ref
sub _staff_lookup {
  my ($self, $drsnum) = @_;

  # Allow the return of all blank values if an undefined drs.num
  # value is passed in.
  return { map { $_, '' } values %{ DRS_FIELDS() } } unless defined $drsnum;

  unless (exists $STAFF{$drsnum}) {
    unless ($self->{'staff_db'}) {
      $self->{'staff_db'} = IBEX::DB->allocate(IBEX::DB->opendb_DBI());
    }
    $STAFF{$drsnum} = $self->{'staff_db'}->select_row('SELECT ' . join(',', map { "$_ as " . DRS_FIELDS()->{$_} } keys %{ DRS_FIELDS() }) . " FROM drs WHERE num=?", $drsnum);

    unless ($STAFF{$drsnum}->{'num'}) {
      $STAFF{$drsnum} = { map { $_ eq 'num' ? ($_, 0) : ($_, '') } values %{ DRS_FIELDS() } };
    }
  }

  return $STAFF{$drsnum};
}

# Method:  _strip_markup
#
# Purpose: Strip markup from an element scalar
#
# Params:  0: Element scalar
#
# Returns: Modified element scalar
sub _strip_markup {
  my $ele = shift;

  $ele =~ s/\<LF\>/\n/g;
  $ele =~ s/\<BR\>/\n/gi;
  $ele =~ s/\<(\/)?pre\>//gi;
  $ele =~ s/<SPAN [^>]*>/ /g;
  $ele =~ s/<\/SPAN>/ /g;
  $ele =~ s/<NEWPAGE>/ /g;

  return $ele;
}

# Method:  _username
#
# Purpose: Return the user name (last, first) for a given drs.num value
#
# Params:  0: drs.num
#
# Returns: User name
sub _username {
  my ($self, $usernum) = @_;

  return '' unless $usernum;

  return $self->_escape($STAFF{$usernum}{'last'} . ', ' . $STAFF{$usernum}{'first'});
}

# Method:  _write_chart_view
#
# Purpose: Write a chart view entry to the patient's chart
#
# Params:  0: EMR object
#
# Returns: None
sub _write_chart_view {
  my ($self, $EMR) = @_;

  $EMR->write_lines(IBEX::EMR::Line->new({'sys_time' => IBEX::Time::timestamp(),
                                          'user'     => $self->{'user'},
                                          'nct'      => IBEX::EMR::NCT_CHART_VIEW,
                                          'section'  => IBEX::EMR::SECT_ADMIN,
                                          'part'     => 'CHART VIEW',
                                          'data'     => {'chart_writer' => uc(IBEX::EMR::Line::DataSegment::TYPE_TEXT()),
                                                         'value'        => 'XML View',
                                                        },
                                         }));

  return;
}


# Method:  _get_vital_sign_attribute_info
#
# Purpose: Get the vital sign attribute info (code, type) from the database
#
# Params:  0: site (vscs)
#          1: type (VITALS_XX constant)
#          2: attribute (The vital sign attribute in the chart)
#
# Returns: None
sub _get_vital_sign_attribute_info {
  my ($self, $site, $type, $attribute) = @_;

  if ($attribute eq '') {
    return '';
  }

  my $code_share = CODES->{$type}->{'share'};
  my $vscs = $self->{'org'}->{$site}->{$code_share};

  my $sql = "SELECT code, type, status FROM vital_sign_attributes
              LEFT JOIN vital_signs ON vital_signs.id = vital_sign_attributes.parentId
              WHERE vital_sign_attributes.name = ?
                AND vital_signs.name = ?
                AND site = ?";

  $type = $self->_get_proper_vital_sign_type($type);
  my $row = $self->{'db'}->select_row($sql, $attribute, $type, $vscs);

  return $row;
}

# Method:  _get_proper_vital_sign_type
#
# Purpose: Write a chart view entry to the patient's chart
#
# Params:  0: EMR object
#
# Returns: None
sub _get_proper_vital_sign_type {
  my ($self, $type) = @_;

  return {
      VITALS_BP() => 'BP',
      VITALS_O2() => 'O2 Sat',
      VITALS_PAIN() => 'Pain',
      VITALS_PULSE() => 'Pulse',
      VITALS_RESP() => 'Resp',
      VITALS_TEMP() => 'Temp',
      VITALS_MAP()  => 'MAP',
      VITALS_END_TIDAL() => 'End-Tidal CO2',
    }->{$type};

}

sub _generate_vital_sign_attribute_xml {
  my ($self, $site, $vital_attribute_index, @attributes) = @_;

  # Time does not have any attributes
  if ($vital_attribute_index == 6) {
    return '';
  }
  my @xml;

  push @xml, $self->_make_tag_and_attribs('attributes');

  for my $attribute (@attributes) {
      my $attribute_info = $self->_get_vital_sign_attribute_info($site, ATTRIBUTE_ID_MAP->[$vital_attribute_index], $attribute);

      my $attribute_id = $attribute_info->{'code'};
      my $attribute_type =
        $attribute_info->{'type'} eq '1' ? 'Primary' :
        $attribute_info->{'type'} eq '2' ? 'Secondary': '';

      push @xml, $self->_make_tag_and_attribs('attribute'),
                 $self->_make_tag(ATTRIBUTE_NAME, $attribute),
                 $self->_make_tag(ATTRIBUTE_ID, $attribute_id),
                 $self->_make_tag('attribute_type', $attribute_type),
                 $self->_close_tag('attribute');

  }

  push @xml, $self->_close_tag('attributes');

  return join('', @xml);
}

sub _make_signatures {
  my ($self, $pat) = @_;

  my @xml;
  my @signed_entries;
  my @unsigned_entries;
  my @losecs;
  my $signed_count = 0;
  my $unsigned_count = 0;
  my $total_count = 0;

  # Signed Entries
  my $sql = "SELECT losecs FROM sgn WHERE ibex = ? AND site = ?";
  while (my $row = $self->{'db'}->select_rows($sql, $pat->{'ibex'}, $pat->{'site'})) {
    push @losecs, $row->{'losecs'};
	$signed_count++;
  }

  push @signed_entries, $self->_make_tag_and_attribs(SIGNED, 'count', $signed_count);

  my $sql = "SELECT usr, trxdate FROM trx WHERE ibex = ? AND site = ? AND type = ? AND service = ? AND losecs IN (" . (join ',', map { '?' } @losecs) . ')';
  while (my $row = $self->{'db'}->select_rows($sql, $pat->{'ibex'}, $pat->{'site'}, TRX_DIG_SIG, SERVICE_DIG_SIG, @losecs)) {
    push @signed_entries, $self->_make_tag_and_attribs(SIGNED_ENTRY);
    push @signed_entries, $self->_make_block_and_attribs(ESCAPE, 'timestamp', $row->{'trxdate'});
	push @signed_entries, $self->_make_user('user', $row->{'usr'});
    push @signed_entries, $self->_close_tag(SIGNED_ENTRY);
  }

  push @signed_entries, $self->_close_tag(SIGNED);

  # Unsigned Entries
  my $sql = "SELECT count(*) as cnt FROM sigaud WHERE ibex = ? AND site = ?";
  $unsigned_count = $self->{'db'}->select_row( $sql, $pat->{'ibex'}, $pat->{'site'})->{'cnt'};
  push @unsigned_entries, $self->_make_tag_and_attribs(UNSIGNED, 'count', $unsigned_count);

  my $sql = "SELECT usr FROM sigaud WHERE ibex = ? AND site = ?";
  while (my $row = $self->{'db'}->select_rows($sql, $pat->{'ibex'}, $pat->{'site'})) {
    push @unsigned_entries, $self->_make_tag_and_attribs(UNSIGNED_ENTRY);
	push @unsigned_entries, $self->_make_user('user', $row->{'usr'});
    push @unsigned_entries, $self->_close_tag(UNSIGNED_ENTRY);
  }

  push @unsigned_entries, $self->_close_tag(UNSIGNED);

  $total_count = $signed_count + $unsigned_count;

  push @xml, $self->_make_tag_and_attribs(SIGNATURES, 'count', $total_count);

  push @xml, @signed_entries;

  push @xml, @unsigned_entries;

  push @xml, $self->_close_tag(SIGNATURES);

  return join('', @xml);
}

sub _close_tag {
  my ($self, $tag) = @_;

  return $self->_make_tag_and_attribs('/' . $tag);
}
1;
