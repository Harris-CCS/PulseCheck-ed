use strict;

## Package: IBEX::EMR (Electronic Medical Record)
##
## Purpose: Have an object-oriented way to access a patient's chart
##
## Methods: new
##          add_clinical_identifiers
##          add_magic_allergy
##          add_magic_erx_events
##          add_magic_med_admin
##          add_magic_orders
##          add_magic_problem_list
##          add_new_lines
##          apply_filter_all_unsigned
##          apply_filter_nct_display
##          apply_filter_nct_sections
##          apply_filter_user_unsigned
##          apply_filter_users
##          change_to_emr_line
##          emr_line
##          get_active_emr_lines
##          get_current_index
##          get_emr_lines
##          get_highest_line_number
##          get_line_by_index
##          get_magic_orders_output
##          get_magic_orders_users
##          get_nct_nums
##          get_nct_value
##          get_orders
##          get_raw_lines
##          get_users
##          inactive
##          is_nct_present
##          load_legacy_chart
##          load_nct
##          load_user_names
##          move_chart_on_dispo
##          move_chart_on_readmit
##          parse_data_markup
##          read_active_emr_lines
##          read_emr_lines
##          reload_emr
##          remove_clinical_identifiers
##          remove_repeating_phrases
##          reset_index
##          reset_phrase_count
##          set_idb_handle
##          set_nct
##          setup_repeating_phrases
##          sort_emr_lines
##          write_after_pruning_duplicate_and_blank_lines
##          write_lines
##          _build_nct_regex
##          _check_magic_reqs
##          _idx_code_lookup
##          _inactivation
##          _is_invalid_db
##          _is_invalid_site
##          _load_emr
##          _med_sort
##          _read_next_line
##          _reorder_med_entries
##          _add_error
##          get_errors
##          get_last_error
##
## Package subs:
##              get_ibex_with_entries
##              _get_search_sql
##
## Tests: IBEX_EMR.t

package IBEX::EMR;

use lib '..';
use IBEX::AlgMed;
use IBEX::ChartSection::Order;
use IBEX::ChartSection::Order::Details;
use IBEX::DB;
use IBEX::Drug;
use IBEX::EMR::Line::DataSegment;
use IBEX::WS::ERx::update_prescription_events;
use IBEX::Escape;
use IBEX::Medication;
use IBEX::Patient::Meds::MedSvc;
use IBEX::Time;
use IBEX::Utils;

use Exporter 'import';
use Fcntl qw(:DEFAULT :flock :seek);

use Scalar::Util 'blessed';

our @EXPORT_OK = qw(_add_error _is_invalid_db _is_invalid_site get_errors get_last_error);

use constant LOAD_LEGACY_CHARTS => 1;

use constant {    ##Different views
    ADMIN_VIEW  => 'aview',
    ASSOC_VIEW  => 'sview',
    DOCTOR_VIEW => 'dview',
    NURSE_VIEW  => 'nview',

    ##Available filters
    ALL_UNSIGNED  => 'all_unsigned',
    NCT_SECTIONS  => 'sections',
    USERS         => 'users',
    USER_UNSIGNED => 'user_unsigned',

    ##Available columns for chart views
    ADMIN_SEQ       => 'aseq',
    ASSOC_SEQ       => 'sseq',
    DOCTOR_SEQ      => 'dseq',
    FAX_SEQ         => 'fseq',
    INTERFACE_1_SEQ => 'iseq',
    INTERFACE_2_SEQ => 'i2seq',
    INTERFACE_3_SEQ => 'i3seq',
    INTERFACE_4_SEQ => 'i4seq',
    NURSE_SEQ       => 'nseq',
    PRINT_1_SEQ     => 'pseq',
    PRINT_2_SEQ     => 'p2seq',
    PRINT_3_SEQ     => 'p3seq',
    PRINT_4_SEQ     => 'p4seq',
    PRINT_5_SEQ     => 'p5seq',
    PRINT_6_SEQ     => 'p6seq',
    PRINT_7_SEQ     => 'p7seq',
    PRINT_8_SEQ     => 'p8seq',

    ##Additional sorts
    SYS_TIME  => 'sys_time',
    USER_TIME => 'user_time',

    ##Specific NCT numbers the library uses
    NCT_ADDENDUM             => 225,
    NCT_ADMISSION_REQUEST    => 223,
    NCT_ALLERGY              => 19,
    NCT_AMBULANCE            => 215,
    NCT_ATTENDING            => 212,
    NCT_CALL_BACK            => 211,
    NCT_CALLIN               => 219,
    NCT_CARE_COORD_REQUEST   => 241,
    NCT_CHART_PRINT          => 7,
    NCT_CHART_VIEW           => 5,
    NCT_DELETED_SIGNED_ENTRY => 239,
    NCT_DIG_SIG              => 6,
    NCT_DISPOSITION          => 16,
    NCT_EKG_INTERPRETATION   => 201,
    NCT_EVENTS               => 238,
    NCT_FLOWSHEET_VS         => 10,
    NCT_FLOWSHEET            => 11,
    NCT_FORM                 => 20,
    NCT_GREET                => 214,
    NCT_IMAGING              => 21,
    NCT_INACTIVE             => -1,
    NCT_INSTRUCTION          => 17,
    NCT_KNOWN_ALLERGY        => 209,
    NCT_LAB_INTERPRETATION   => 203,
    NCT_MEANINGFUL_USE       => 23,
    NCT_MED_ADMIN            => 217,
    NCT_MED_REC              => 218,
    NCT_MED_SVC              => 210,
    NCT_MEDICATIONS          => 216,
    NCT_ORDERS               => 205,
    NCT_ORDER_DETAILS        => 235,
    NCT_HIDDEN_SECTION       => 242,
    NCT_PAST_MEDICAL_HISTORY => 3,
    NCT_PATIENT_DATA_CHANGE  => 9,
    NCT_PATIENT_NOTES        => 213,
    NCT_PHYSICAL_EXAM        => 4,
    NCT_PHYSICIAN_ADDENDUM   => 226,
    NCT_PRESCRIPTION         => 15,
    NCT_PROBLEM_LIST         => 236,
    NCT_PROBLEM_LIST_AUDIT   => 237,
    NCT_RAD_INTERPRETATION   => 204,
    NCT_RESULTS              => 14,
    NCT_ROS                  => 2,
    NCT_RX                   => 15,
    NCT_TRIAGE               => 1,
    NCT_DOCTOR_NOTES         => 202,
    NCT_NURSE_NOTES          => 206,
    NCT_NURSE_PROC_RESTRAINT => 207,
    NCT_NURSE_PROC_SEDATION  => 208,
    NCT_COMMUNICATIONS       => 299,

    ##Section titles
    SECT_ADMIN              => 'ADMIN',
    SECT_ALLERGY            => 'KNOWN ALLERGIES',
    SECT_AMBULANCE          => 'AMBULANCE',
    SECT_CALLIN             => 'CALL IN',
    SECT_DISPOSITION        => 'DISPOSITION',
    SECT_EVENTS             => 'EVENTS',
    SECT_FLOWSHEET          => 'FLOWSHEET',
    SECT_FLOWSHEET_ATTRIB   => 'FLOWSHEET ATTRIBUTES',
    SECT_FORM               => 'FORM',
    SECT_GREET              => 'GREET',
    SECT_INSTRUCTION        => 'INSTRUCTION',
    SECT_MED_ADMIN          => 'MEDICATION ADMINISTRATION SUMMARY',
    SECT_MED_SVC            => 'MEDICATION SERVICE',
    SECT_MEDICATIONS        => 'CURRENT MEDICATIONS',
    SECT_ORDERS             => 'ORDERS',
    SECT_ORDER_DETAILS      => 'ORDER DETAILS',
    SECT_PAST_MEDICAL_HISTORY => 'PAST MEDICAL HISTORY',
    SECT_PMH                => 'PAST MEDICAL HISTORY',
    SECT_PROBLEM_LIST       => 'PROBLEM LIST',
    SECT_PROBLEM_LIST_AUDIT => 'PROBLEM LIST AUDIT',
    SECT_RX                 => 'PRESCRIPTION',
    SECT_TRIAGE             => 'TRIAGE',
    SECT_VITAL_SIGNS        => 'VITAL SIGNS',

    ##IDX types needed for meds
    IDX_MED_ROUTE => 'AC',
    IDX_MED_UNIT  => 'BE',
    IDX_URGENCY   => 'Z',

    ##IDX type for repeating phrases
    IDX_REPEATING_PHRASE => 'AV',

    ##Other constants
    ACTIVE_LINES => 1,
    CPT_SERVICE  => 220,
    DB_PACKAGE   => 'IBEX::DB',
    INACTIVE     => 'I',
    MAX_MED_NAME => 40,
    MAX_SITE_NUM => 255,
    SYSTEM       => 'System',
    SIG_PENDING  => 'SIGNATURE PENDING',

    ##Error constants
    CANT_LOCK_CHT  => 'Cannot lock chart',
    CANT_OPEN_CHT  => 'Cannot open chart',
    INVALID_PARAMS => 'Invalid parameters',
    INVALID_DB_OBJ => 'Invalid DB object passed',
    MAGIC_NEED_IDB => 'Magic sections require a database handle',

    ##File lock constants
    FATAL     => 1,
    NOT_FATAL => 0,
    READ_LOCK => 1,

    ## Order status
    ORDERED => '10',
    SENT    => '20',
    DONE    => '40',
    CANCELED_TYPE_1 => '50',
    CANCELED_TYPE_2 => '52',
};

# Map nct.hname to pat/hst columns for the EVENTS section
use constant EVENTS => {
  'RESIDENT'        => 'resident',
  'ATTENDING'       => 'doctor',
  'DOCTOR EXTENDER' => 'drextender',
};

use constant LINE_HEADER =>
  qw(sys_time user losecs level status doc_id no_link inactive_time inactive_user table_xref audio chart_xref user_time);
use constant LINE_SEGMENTS => qw(header nct section part data);
use constant DB_FIELDS =>
  qw(sys_time usr  losecs lvl   status doc_id no_link inactive_time inactive_user table_xref audio chart_xref user_time nct section part data); # Because 'user' and 'level' are SQL reserved words :/
use constant DUPLICATE_CHECK_FIELDS => (LINE_HEADER(), splice(@{[LINE_SEGMENTS()]}, 1));
use constant SKIP_BLANK_CRITERIA => ({'nct' => NCT_TRIAGE(), 'section' => SECT_TRIAGE(), 'part' => 'PRESENTED AS UNKNOWN'},
                                     {'nct' => NCT_TRIAGE(), 'section' => SECT_TRIAGE(), 'part' => 'PRIORITY IN QUEUE'},
                                     {'nct' => NCT_TRIAGE(), 'section' => SECT_TRIAGE(), 'part' => 'CARE INSTRUCTIONS'},
                                    );

use constant BETWEEN_FIELDS => qw(sys_time inactive_time user_time);
use constant IN_FIELDS      => qw(site user losecs level status doc_id no_link inactive_user table_xref chart_xref nct section part);

my %db_map;
@db_map{DB_FIELDS()} = (LINE_HEADER(), splice(@{[LINE_SEGMENTS()]}, 1));

##define the list of different ways to sort the lines
use constant SORT_TYPES => {
  ADMIN_SEQ()       => 1,
  ASSOC_SEQ()       => 1,
  DOCTOR_SEQ()      => 1,
  FAX_SEQ()         => 1,
  INTERFACE_1_SEQ() => 1,
  INTERFACE_2_SEQ() => 1,
  INTERFACE_3_SEQ() => 1,
  INTERFACE_4_SEQ() => 1,
  NURSE_SEQ()       => 1,
  PRINT_1_SEQ()     => 1,
  PRINT_2_SEQ()     => 1,
  PRINT_3_SEQ()     => 1,
  PRINT_4_SEQ()     => 1,
  PRINT_5_SEQ()     => 1,
  PRINT_6_SEQ()     => 1,
  PRINT_7_SEQ()     => 1,
  PRINT_8_SEQ()     => 1,
  SYS_TIME()        => 1,
  USER_TIME()       => 1,
};

##Some sections need to indicate they don't have entries
use constant NO_DOCUMENTED => {
  NCT_KNOWN_ALLERGY() => 'No recorded allergies',
  NCT_MEDICATIONS()   => 'No recorded medications',
  NCT_RX()            => 'No recorded prescriptions',
  NCT_PROBLEM_LIST()  => 'No recorded problems',
};

##Confirmed problems
use constant {
  NO_CONFIRMED_PROBLEMS   => 'No recorded, confirmed problems',
  ONLY_CONFIRMED_PROBLEMS => 'Only confirmed problems are displayed',
};

##The following sections do not require signatures
use constant NO_SIG_REQUIRED => {
  NCT_ADMISSION_REQUEST() => 1,
  NCT_CHART_VIEW()        => 1,
  NCT_EVENTS()            => {'TRANSFER' => 1},
  NCT_IMAGING()           => 1,
  NCT_MED_ADMIN()         => 1,
  NCT_ORDER_DETAILS()     => 1,
  NCT_PROBLEM_LIST()      => 1,
};

##The following options are for views set up in the nct table, and are sorted differently
use constant NCT_DISPLAY => {
  ADMIN_SEQ()       => 1,
  ASSOC_SEQ()       => 1,
  DOCTOR_SEQ()      => 1,
  FAX_SEQ()         => 1,
  INTERFACE_1_SEQ() => 1,
  INTERFACE_2_SEQ() => 1,
  INTERFACE_3_SEQ() => 1,
  INTERFACE_4_SEQ() => 1,
  NURSE_SEQ()       => 1,
  PRINT_1_SEQ()     => 1,
  PRINT_2_SEQ()     => 1,
  PRINT_3_SEQ()     => 1,
  PRINT_4_SEQ()     => 1,
  PRINT_5_SEQ()     => 1,
  PRINT_6_SEQ()     => 1,
  PRINT_7_SEQ()     => 1,
  PRINT_8_SEQ()     => 1,
};

##The list of markups which indicate a text field/box is the chart writer
use constant TEXT_WRITER => {
  'C' => 1,
  'c' => 1,
  'U' => 1,
};

## Method: new
##
## Purpose: Create a new IBEX::EMR object
##
## Parameters: 0 - Patient's site
##             1 - Patient's ibex number (triage date)
##             2 (optional) - a hash reference with optional parameters set
##
## Optional Hash Values: idb - an IBEX::DB handle (needed if doing "magic" sections")
##                       keep_raw_lines - indicates the unchanged chart lines should be saved in an array (use for backwards-compatability.)
##                       for_writing - a boolean indicating the chart will only be written to
##
## Returns: an IBEX::EMR object
sub new {
  my $class = shift;
  my $site = shift;
  my $ibex = shift;
  my $options = shift;

  # Make sure we were given valid-looking site, ibex, and (optional) IBEX::DB handle
  if (    $site !~ /^\-?\d{1,3}$/ # negative sign indicates inactivated patient
       || abs($site) > MAX_SITE_NUM
       || $ibex !~ /^\d{14}$/
       || ( defined $options && ref $options ne ref {} ) )
  {
    _add_error( INVALID_PARAMS );
    return;
  }

  my $self = {
               site => $site,
               ibex => $ibex
             };

  if ( exists $options->{ 'idb' } ) {
    if ( ref $options->{ 'idb' } ne DB_PACKAGE ) {
      _add_error( INVALID_DB_OBJ );
      return;
    }
    $self->{ 'idb' } = $options->{ 'idb' };
  } else {
    $self->{'idb'} = IBEX::DB->allocate();
  }

  if ( exists $options->{ 'keep_raw_lines' } ) {
      $self->{ 'keep_raw_lines' } = 1;
  }

  if (exists $options->{ 'logged_in_user' }) {
    $self->{'logged_in_user'} = $options->{'logged_in_user'};
  }

  my $pat_sql = <<EOSQL;
SELECT TOP 1 ibex FROM pat WITH(NOLOCK) WHERE ibex=? AND site=?
EOSQL
  (my $hist_sql = $pat_sql) =~ s/\bpat\b/hst/;
  if (keys %{$self->{'idb'}->select_row($pat_sql, $self->{'ibex'}, $self->{'site'})}) {
    $self->{'historical'} = 0;
  } elsif (keys %{$self->{'idb'}->select_row($hist_sql, $self->{'ibex'}, $self->{'site'})}) {
    $self->{'historical'} = 1;
  } else {
    _add_error('Could not find patient in database');
    return;
  }

  bless $self, $class;

  if (LOAD_LEGACY_CHARTS) {
    my $table = $self->{'historical'} ? 'archive_charts' : 'active_charts';
    my $sql = "SELECT TOP 1 id FROM charting..$table WITH(NOLOCK) WHERE ibex=? AND site=?";
    unless (keys %{$self->{'idb'}->select_row($sql, $self->{'ibex'}, $self->{'site'})}) {
      $self->load_legacy_chart();
    }
  }

  if (!$options->{'for_writing'}) {
    if ($self->_load_emr()) {
      $self->reset_index();
    }
    else {
      return; ##if we aren't able to load an existing chart, something went wrong
    }
  }

  return $self;
}

## Method: add_magic_allergy
##
## Purpose: Add a patient's allergies to the chart
##
## Parameters: 0 - Patient's med rec number
##             1 - printing flag.  Set to true if being used on a printout
##
## Returns: None
sub add_magic_allergy {
  my $self   = shift;
  my $medrec = shift;
  my $printout = shift;

  return unless $self->_check_magic_reqs();

  # Add the allergies to the list of chart entries.
  if ($printout) {
    my @results = IBEX::Drug::patient_drug_details($self->{'ibex'}, $medrec, IBEX::AlgMed::ALLERGIES(), $self->{'site'});
    if (@results) {
      my $now = IBEX::Time::timestamp();
      foreach(sort { lc $a->{'name'} cmp lc $b->{'name'} } @results) {
        my $details = join(', ', IBEX::AlgMed::get_allergy_details($_));
        my $alt_name = $_->{'alt_name'} =~ /\S/ ? " ($_->{'alt_name'})" : '';
        $self->add_new_lines(
                    {
                      'nct'         => NCT_KNOWN_ALLERGY,
                      'data'        => IBEX::Escape::html_unescape($details),
                      'section'     => SECT_ALLERGY,
                      'part'        => ($_->{'name'}
                        . ($_->{'parent_name'} ? " [From: $_->{'parent_name'}$alt_name]" : $alt_name)
                        . ($_->{'actionstatus'} eq IBEX::AlgMed::UNCONFIRMED() ? ' (Unconfirmed)' : '')),
                      'sys_time'    => $now,
                      'user_time'   => $now,
                    }
        );
      }
    } else {
      $self->add_new_lines(
                  {
                    'nct'         => NCT_KNOWN_ALLERGY,
                    'data'        => '',
                    'section'     => SECT_ALLERGY,
                    'empty_label' => NO_DOCUMENTED->{ NCT_KNOWN_ALLERGY() },
                  }
      );
    }
  } else {
    my $drug_str = IBEX::Drug::patient_drug_details($self->{'ibex'}, $medrec, IBEX::AlgMed::ALLERGIES(), $self->{'site'});
    $self->add_new_lines(
                {
                  'nct'         => NCT_KNOWN_ALLERGY,
                  'data'        => $drug_str,
                  'section'     => SECT_ALLERGY,
                  'empty_label' => NO_DOCUMENTED->{ NCT_KNOWN_ALLERGY() },
                }
    );
  }
  return;
}

## Method: add_magic_erx_events
##
## Purpose: Add a patient's allergies to the chart
##
## Parameters: 0 - Patient's ibex number
##             1 - losecs of the rx
##             2 - printing flag.  Set to true if being used on a printout
##
## Returns: None
my %rcopia_erx_events;
sub add_magic_erx_events {
  my $self   = shift;
  my $losecs = shift;
  my $print = shift;
  
  my $erx = IBEX::WS::ERx::update_prescription_events->new();
  unless ( keys %rcopia_erx_events ) {
    # get all events fore the patients Rx orders in a single treansaction
    my $sql = "
      SELECT losecs, ree.*
      FROM rx
        INNER JOIN rcopia_erx_events ree ON ree.rcopia = rx.rcopia
      WHERE ibex=? AND site=?";
    while ( my $res = $self->{'idb'}->select_rows($sql, $self->{'ibex'}, $self->{'site'}) ) {
      $res->{'action'} = $erx->get_event_code_description( $res->{'event_code'} ) unless $res->{'action'};
      push @{ $rcopia_erx_events{$res->{'losecs'}} }, $res;
    }
  }
  my $bold = $print ? "" : '<B>';
  my $unbold = $print ? "" : '</B>';
  my $sep = $print ? "\n" : '<BR>';
  my $info = '';
  if ( $rcopia_erx_events{$losecs} ) {
    $info = "$sep${bold}Events$unbold:";
    for ( @{ $rcopia_erx_events{$losecs} } ) {
       $info .= "$sep$_->{'action'} on $_->{'event_date'}";
    }
  }
  return $info;
}

## Method: add_magic_med_admin
##
## Purpose: Add a patient's medication administration summary to the chart
##
## Parameters: 0 - User's drs.num  ##TODO: find out why IBEX::Patient::Meds::MedSvc requires this and see if it can be removed
##             1 - reference to org hash with medroutecs and medunitcs defined
##
## Returns: None
sub add_magic_med_admin {
  my $self = shift;
  my $user = shift;
  my $org  = shift;

  return unless $self->_check_magic_reqs();

  my $has_notes = 0;
  my $meds = IBEX::Patient::Meds::MedSvc->new( $self->{'idb'}, $self->{'ibex'}, $self->{'site'}, $user );
  my ( @top_orders, @med_orders );
  foreach my $medication ( $meds->get_orders() ) {
    next if $medication->get_status() eq IBEX::Medication::INACTIVE() && !$medication->{'cancel_date'};    # deleted, skip
    $has_notes = 1 if $medication->get_med_notes();
    my $top;
    my $status = $medication->get_med_status();
    $medication->{'time'}       = $status->{'entry_date'};
    $medication->{'status_val'} = $status->{'verbiage'};

    ##canceled and ordered meds should appear first, then held and given meds
    if ($status->{'name'} eq 'cancel' || $status->{'name'} eq 'order') {
      push( @top_orders, $medication );
    } else {
      push( @med_orders, $medication );
    }
  }

  @top_orders = sort { $b->{ 'time' } <=> $a->{ 'time' } } @top_orders;
  @med_orders = sort { $b->{ 'time' } <=> $a->{ 'time' } } @med_orders;

  my %idx;
  _idx_code_lookup( $self->{ 'idb' }, \%idx, IDX_MED_ROUTE, $org->{ 'medroutecs' }   );
  _idx_code_lookup( $self->{ 'idb' }, \%idx, IDX_MED_UNIT,  $org->{ 'medunitcs' }, 1 );

  require IBEX::MakeTableMarkup;
  my $med_table = IBEX::MakeTableMarkup->new();
  foreach my $medication ( @top_orders, @med_orders ) {
    my $med_name_in_table;
    # First limit med name in table to MAX_MED_NAME chars, then escape the special characters.
    if ( $medication->get_med_notes() ) {
      $med_name_in_table = '*' . substr($medication->get_med_name(), 0, MAX_MED_NAME-1);
    } else {
      $med_name_in_table = substr($medication->get_med_name(), 0, MAX_MED_NAME);
    }
    if ($medication->{'type'} eq 'I') {
      # IV fluid with additives
      my $component_count = scalar @{ $medication->{'components'} };
      my $iv_base = ( grep {$_->{'type'} eq 'B'} @{ $medication->{'components'} } )[0];
      my @additives = sort { lc $a->{'brand_name'} cmp  lc $b->{'brand_name'} } grep {$_->{'type'} eq 'A'} @{ $medication->{'components'} };
      my ($name, $dose);
			if ( @additives ) {
				my (@name, @dose);
				foreach my $additive (@additives) {
					push @name, $additive->{'brand_name'};
					push @dose, join(' ', $additive->{'entered_dose'}, $additive->{'entered_unit'});
				}
				$name = join('<br>and ', @name) . '<br> - in - ';
				$dose = join('<br>', @dose) . '<br>';
			}
      $med_table->add_row([
        # The name of the med
        { 'value' => $name . $iv_base->{'brand_name'} },
        # The dosage and units
        { 'value' => $dose . $medication->get_dose() . ' ' . $medication->get_unit_description() },
        # The route
        { 'value' => $idx{ IDX_MED_ROUTE() }{ $medication->get_route() } || $medication->get_route() },
        # The status
        { 'value' => $medication->{ 'status_val' } },
        # The time of the med
        { 'value' => IBEX::Time::short_time( $medication->{ 'time' } ) . ' ' . IBEX::Time::short_date( $medication->{ 'time' } ) },
      ]);
    } else {
      $med_table->add_row([
        # The name of the med
        { 'value' => $med_name_in_table },
        # The dosage and units
        { 'value' => $medication->get_dose() . ' ' . $medication->get_unit_description() },
        # The route
        { 'value' => $idx{ IDX_MED_ROUTE() }{ $medication->get_route() } || $medication->get_route() },
        # The status
        { 'value' => $medication->{ 'status_val' } },
        # The time of the med
        { 'value' => IBEX::Time::short_time( $medication->{ 'time' } ) . ' ' . IBEX::Time::short_date( $medication->{ 'time' } ) },
      ]);
    }

    foreach my $user (@{$medication->get_all_users()}) {
      $self->{'users'}->{$user} = 1;
    }
  }

  if ( $med_table->get_count() ) {
    $med_table->add_header_row([
      { 'value' => 'Drug Name'    },
      { 'value' => 'Dose Ordered' },
      { 'value' => 'Route'        },
      { 'value' => 'Status'       },
      { 'value' => 'Time'         }
    ]);
    if ( $has_notes ) {
      $med_table->add_non_table_text(
        '*Additional information available in notes'
      );
    }
    $med_table->add_non_table_text(
      'Detailed record available in Medication Service section.'
    );

    my $now = IBEX::Time::timestamp();
    $self->add_new_lines({
      'nct'       => NCT_MED_ADMIN,
      'data'      => $med_table->get_chart_string(),
      'section'   => SECT_MED_ADMIN,
      'sys_time'  => $now,
      'user_time' => $now,
    });
  }
  return;
}

## Method: add_magic_orders
##
## Purpose: Add a patient's orders to the chart
##
## Parameters: 0 - reference to org hash with visitsvc and mdvisitsvc defined
##
## Returns: None
##
## Note: This routine behaves differently from the other chart entries and get_magic_orders_output should be called
##       when wanting to display the orders section.
sub add_magic_orders {
  my $self = shift;
  my $org  = shift;


  return if exists $self->{'orders'} || !$self->_check_magic_reqs();

  ## Visit levels should not appear in the Orders section of the chart, so we
  ## need to make sure they aren't selected. If one of the visit levels is set
  ## to none, we don't want to ignore some charges which have an svctype of 0
  my $svctype;
  if ( $org->{'visitsvc'} || $org->{'mdvisitsvc'} ) {
    $svctype = sprintf 'AND svctype not in (%s)', join ', ', grep { $_ } ( $org->{'visitsvc'}, $org->{'mdvisitsvc'} );
  }

  my $sql = "SELECT cr, trx.status, ord_info.status AS ord_status, trx.name,
               trx.losecs, trx.face, trx.usr, ord_info.doctor, usrchg, datechg,
               thrudate, usrsend, dtesend, usrorder, usrdone, trxdate,
               riskgreen, riskred, qty, service, display_on_chart, mnemonic,
               description, value, display_value, ord_queries.usr AS query_usr,
               ord_queries.query_ts, ord_queries.status AS query_status,
               sequence, ord_info.cancelreason
             FROM trx
             LEFT JOIN ord_queries ON trx.ibex = ord_queries.ibex AND
                                      trx.losecs = ord_queries.losecs
             LEFT JOIN ord_info ON trx.ibex = ord_info.ibex AND
                                   trx.losecs = ord_info.losecs
             WHERE trx.ibex = ? AND
                   trx.site = ? AND
                   type = ? AND
                   service IN (?, ?, ?)
                   $svctype";

  my @query_fields = qw(
    description display_on_chart display_value mnemonic sequence query_status query_ts query_usr value
  );



  while ( my $res = $self->{'idb'}->select_rows( $sql, @{$self}{'ibex','site'}, 'Q', 210, 230, 220 ) ) {
    my ($losecs, $mnemonic) = @{$res}{'losecs','mnemonic'};

    ## load the data for the order into the object if it hasn't already been loaded
    unless ( exists $self->{'orders'}->{$losecs} ) {

      ## For the orders section, we need to display the user who made the order,
      ## the doctor it was made for, and the user who changed the order
      my %order_users;
      foreach my $user_field ('doctor', 'usrchg', 'usr') {
        my $user = $res->{$user_field};
        $self->{'users'}->{$user} = 1;
        $order_users{$user} = 1;
      }

      ## Add order users to the $self->{'orders_users'}
      foreach my $user_field ('usr', 'usrchg', 'usrorder', 'usrsend', 'usrdone' ) {
        my $user = $res->{$user_field};
        $self->{'orders_users'}->{$user} = 1;
        $order_users{$user} = 1;
      }

      $res->{'users'} = [grep { /\S/ } keys %order_users];
      $res->{'details'} = [];
      $self->{'orders'}->{$losecs} = $res;
    }

    ## Because REASON and COMMENT are displayed in the ORDERS section and the
    ## ORDER DETAILS section of the chart we need to show whether or not to
    ## display it on the chart for the ORDERS section. 'comment_on_chart'
    ## and 'reason_on_chart' must be added to the 'orders' member directly
    ## because the order information msy have already been added to the object.
    if ($mnemonic eq 'REASON' || $mnemonic eq 'COMMENT') {
      $self->{'orders'}->{$losecs}->{lc $mnemonic . '_on_chart'} = $res->{'display_on_chart'};
    }

    if ($mnemonic =~ /\S/) {
      my %details = map { $_ => $res->{$_} } @query_fields;
      push(@{$self->{'orders'}->{$losecs}->{'details'}}, \%details);
    }
  }

  return;
}

## Method: add_magic_problem_list
##
## Purpose: Add a patient's current problem list to the chart
##
## Parameters: 0 (optional) - current patient
##
## Returns: None
sub add_magic_problem_list {
  my $self = shift;
  my $patient = shift || $self->{'ibex'};

  return unless $self->_check_magic_reqs();

  require IBEX::Org;
  require IBEX::OrgOptions;
  require IBEX::ProblemList;

  my $org_obj = IBEX::Org->new($self->{'site'});
  # Is the site setting for the Problem List section set to confirmed problems?
  my $pl_cnfrm_set = ($org_obj->org_options->get_option(IBEX::OrgOptions::PROB_LIST_CHART_CONFIRM())
                      eq IBEX::OrgOptions::CONFIRMED_PROBLEMS());

  my $problem_list = IBEX::ProblemList->new({'patient' => $patient});
  my @problems = $problem_list->get_problems();

  my $line_data = {'nct' => NCT_PROBLEM_LIST, 'section' => SECT_PROBLEM_LIST};
  if (@problems) {
    require IBEX::MakeTableMarkup;
    require IBEX::Problem::Episode;

    my $problem_list_table = IBEX::MakeTableMarkup->new();
    $problem_list_table->add_header_row([{'value' => 'Problem Name'},
                                         {'value' => 'Status'},
                                         {'value' => 'Date Diagnosed'},
                                         {'value' => 'Date Resolved'},
                                         {'value' => 'Confirm Status'},]);

    # Flag is used to determine whether or not to display problem table
    # If chart display setting is 'all problems' or there is a confirmed problem
    #   then the flag is set to 1
    my $cnfrmd_problems = $pl_cnfrm_set ? 0 : 1;
    foreach my $problem (sort { ($a->get_display || $a->get_name) cmp ($b->get_display || $b->get_name) } @problems) {
      my @episodes = $problem->get_episodes();
      if ( $pl_cnfrm_set ) {
        # Check for confirmed problems
        @episodes = grep { $_->confirm_status eq IBEX::Problem::Episode::CONFIRMED() } @episodes;
        # If none found (array empty), skip to next problem
        next if ( !@episodes );
        # Confirmed problem found so set the flag to 1
        $cnfrmd_problems = 1;
      }
      foreach my $episode (sort { $b->onset_date cmp $a->onset_date } @episodes) {
        $problem_list_table->add_row([{'value' => ($problem->get_display || $problem->get_name)},
                                      {'value' => $episode->status_display},
                                      {'value' => IBEX::Time::date2str($episode->onset_date) || $episode->onset_date},
                                      {'value' => IBEX::Time::date2str($episode->resolution_date) || $episode->resolution_date},
                                      {'value' => IBEX::Problem::Episode::CONFIRM_DISPLAYS()->{$episode->confirm_status}},
                                     ]);
      }
    }

    # Check if flag set
    # If set, display problem table
    if ( $cnfrmd_problems ) {
      $line_data->{'part'} = ONLY_CONFIRMED_PROBLEMS() if ( $pl_cnfrm_set );
      $line_data->{'data'} = $problem_list_table->get_chart_string();
    }
    # If not set, display appropriate message
    else {
      $line_data->{'empty_label'} = NO_CONFIRMED_PROBLEMS();
    }
  }
  else {
    $line_data->{'empty_label'} = $pl_cnfrm_set ? NO_CONFIRMED_PROBLEMS() : NO_DOCUMENTED->{ NCT_PROBLEM_LIST() };
  }

  my $now = IBEX::Time::timestamp();
  $self->add_new_lines($line_data);

  return;
}

## Method: add_new_lines
##
## Purpose: adds a new line to the list of chart entries
##
## Parameters: 0+ - a list of new emr_lines to be added
##
## Returns: None
sub add_new_lines {
  my $self = shift;
  push @{ $self->{ 'emr_lines' } }, @_;
  return;
}

## Method: apply_filter_all_unsigned
##
## Purpose: filter out entries of the chart which have been signed
##
## Parameters: None
##
## Returns: None
sub apply_filter_all_unsigned {
  my $self = shift;
  my $org = shift;

  # Process signed entries if there are signed entries present
  my @new_lines;
  if ( exists $self->{ 'nct_nums' }{ NCT_DIG_SIG() } ) {
    my %signed_users;
    foreach my $line ( reverse @{ $self->{ 'emr_lines' } } )
    { ##reverse it because the signatures happen closer to the end than the beginning
      ##When a digital signature that is pending completes, the entry gets inactivated.  We want to
      ## use those entries to indicate when the signature took place
      unless ( exists $signed_users{ $line->{ 'user' } } ) {
        ##The entries pending a signature completetion display as signed
        ##Post-4.0 completed signature entries are active and contain a chart_xref linking them to the pending signature entry,
        ##  while the pre-4.1 entries are active and do not contain a chart_xref.  The displaying of signed/unsigned entries do not
        ##  depend on the completion status of the signature.
        if (
             $line->{ 'nct' } == NCT_DIG_SIG
             && (
                  ( $line->{ 'data' } =~ /${\SIG_PENDING}/ )
                  || (    $line->{ 'status' } ne INACTIVE
                       && $line->{ 'losecs' } =~ /\S/ )
                )
           )
        {
          $signed_users{ $line->{ 'user' } } = 1;
        }
        else {
          unshift @new_lines, $line;    ##unshift so the entries come out in the correct order
        }
      }
    }

    # Otherwise just use all of the existing lines
  }
  else {
    @new_lines = @{ $self->{ 'emr_lines' } };
  }

  # We always need to remove entries in Admin (except for deletion of signed entries)
  # and entries that do not require a signature, regardless of whether or not digital
  # signatures have been performed on this chart
  @new_lines = grep {
         ($_->{'section'} ne SECT_ADMIN || $_->{'nct'} == NCT_DELETED_SIGNED_ENTRY)
      && !exists NO_SIG_REQUIRED->{ $_->{ 'nct' } }
      && !(    $_->{'nct'} eq NCT_DISPOSITION
            && $_->{'data'} eq "^s=" . $org->get_field('removal_text') )
  } @new_lines;


  $self->{ 'emr_lines' } = \@new_lines;

  return;
}

## Method: apply_filter_nct_display
##
## Purpose: filter out sections of the chart which are set in Chart View (stored in the nct table) to not display
##
## Parameters: 0 - the IBEX::EMR constant which associates with a chart view
##
## Returns: None
sub apply_filter_nct_display {
  my $self      = shift;
  my $chartview = shift;

  return unless NCT_DISPLAY->{ $chartview };
  ##remove the chart lines set to not display
  $self->{ 'emr_lines' } = [
    grep {
      $self->{ 'nct' }{ $_->{ 'nct' } }{ $chartview } != 0
        || !exists $self->{ 'nct' }{ $_->{ 'nct' } }{ $chartview }
      } @{ $self->{ 'emr_lines' } }
  ];

  return;
}

## Method: apply_filter_nct_sections
##
## Purpose: filter out sections of the chart based off nct numbers
##
## Parameters: 0+ - a list of nct numbers whose sections should display
##
## Returns: None
sub apply_filter_nct_sections {
  my $self = shift;

  my %sections = map { $_ => 1 } @_;
  $self->{ 'emr_lines' } =
    [ grep { exists $sections{ $_->{ 'nct' } } }
      @{ $self->{ 'emr_lines' } } ];

  return;
}

## Method: apply_filter_user_unsigned
##
## Purpose: filter out chart entries to leave unsigned entries by a particular user
##
## Parameters: 0 - a user number (drs.num) whose unsigned entries should display
##
## Returns: None
##
## TODO: apply_filter_user_unsigned and apply_filter_all_unsigned are
##       almost identical.  Certainly their main functionality can be combined
##       to create two small public routines and one private routine that does
##       the work
sub apply_filter_user_unsigned {
  my $self = shift;
  my $user = shift;
  my $org = shift;

  # Process signed entries if there are signed entries present
  my @new_lines;
  if ( exists $self->{ 'nct_nums' }{ NCT_DIG_SIG() } ) {
    foreach my $line ( reverse @{ $self->{ 'emr_lines' } } )
    { ##reverse it because the signatures happen closer to the end than the beginning
      ##When a digital signature that is pending completes, the entry gets inactivated.  We want to
      ## use those entries to indicate when the signature took place
      if ( $line->{ 'user' } == $user ) {
        ##The entries pending a signature completetion display as signed
        ##Post-4.0 completed signature entries are active and contain a chart_xref linking them to the pending signature entry,
        ##  while the pre-4.1 entries are active and do not contain a chart_xref.  The displaying of signed/unsigned entries do not
        ##  depend on the completion status of the signature.
        if (
             $line->{ 'nct' } == NCT_DIG_SIG
             && (
                  $line->{ 'data' } =~ /${\SIG_PENDING}/
                  || (    $line->{ 'status' } ne INACTIVE
                       && $line->{ 'losecs' } =~ /\S/ )
                )
           )
        {
          last; ##Once we get the digital signature, we don't need the rest of the chart entries
        }
        else {
          unshift @new_lines, $line;    ##unshift so the entries come out in the correct order
        }
      }
    }
    # Otherwise just use all of the existing lines for this user
  }
  else {
    @new_lines =
      grep { $_->{ 'user' } == $user } @{ $self->{ 'emr_lines' } };
  }

# We always need to remove entries in Admin and entries that do not require
# a signature, regardless of whether or not digital signatures have been
# performed on this chart
  @new_lines = grep {
         $_->{ 'section' } ne SECT_ADMIN
      && !exists NO_SIG_REQUIRED->{ $_->{ 'nct' } }
      && !(    $_->{ 'nct' } eq NCT_DISPOSITION
            && $_->{ 'data' } eq "^s=" . $org->get_field('removal_text') )
  } @new_lines;

  $self->{ 'emr_lines' } = \@new_lines;

  return;
}

## Method: apply_filter_users
##
## Purpose: filter out entries of the chart not made by certain users
##
## Parameters: 0+ - a list of users whose sections should display
##
## Returns: None
sub apply_filter_users {
  my $self = shift;

  ##@_ should be a list of user numbers
  my %users = map { $_ => 1 } @_;

  my @lines;
  foreach my $line (@{$self->{'emr_lines'}}) {
    # Keep this line if it is attributed to a user that we're filtering to,
    # it's a line that is an empty section and should still display,
    # or it's part of order details, which has already been filtered.
    if (exists $users{$line->{ 'user' }} || (exists $users{$line->{'inactive_user'}} && $line->{'nct'} != NCT_MED_SVC) || $line->{'empty_label'} ||
        $line->{'nct'} == NCT_ORDER_DETAILS ) {
      push @lines, $line;
    }
    elsif (exists $line->{'other_users'}) {
      ## Orders have other users attributed to entries, so make sure to display them
      foreach my $other_user (@{$line->{'other_users'}}) {
        if (exists $users{$other_user}) {
          push @lines, $line;
          last;
        }
      }
    }
  }

  $self->{ 'emr_lines' } = \@lines;

  return;
}

## Method: change_to_emr_line
##
## Purpose: takes a hash reference and converts it to a _legacy_ text format emr line suitable for writing to the patient's chart;
##         this function should be considered _deprecated_ and not used in new code
##
## Parameters: 0 - reference to a hash with a emr line's info
##
## Returns: A pipe- and colon-delimited string suitable for writing to the patient's chart
sub change_to_emr_line {
  shift if ref( $_[0] ) eq __PACKAGE__;
  my $emrlineinfo = $_[0];
  $emrlineinfo->{ 'header' } = join ':',
    @{ $emrlineinfo }{ LINE_HEADER() };
  return join '|', @{ $emrlineinfo }{ LINE_SEGMENTS() };
}

## Method: emr_line
##
## Purpose: Takes a line from a emr and returns a hash reference with the line's info
##
## Parameters: 0 - a pipe- and colon-delimited string of a single entry in the patient's chart
##
## Returns: a reference to a hash containing the information for the chart entry
##
## Note: Here's a listing of what each location maps to:
##
##    0       1       2        3      4
##  header | nct | section | part | data
##
##  The header maps as follows:
##
##     0         1       2       3        4        5        6           7                8             9          10        11           12
##  sys_time : user : losecs : level : status : doc_id : no_link : inactive_time : inactive_user : table_xref : audio : chart_xref : user_time
##
sub emr_line {
  shift if ref( $_[0] ) eq __PACKAGE__;
  chomp(my $line = shift);
  return IBEX::EMR::Line->new($line);
}

## Method: get_active_emr_lines
##
## Purpose: Get a list of all or section-specific active entries
##
## Parameters: 0+ (optional) - Nct numbers indicating which entries should be returned
##
## Returns: An array reference with either all active entries or all active entries for a particular section (indicated by the nct num)
sub get_active_emr_lines {
  my $self = shift;

  my $nct_regex = ( @_ ) ? _build_nct_regex( @_ ) : undef;

  return $nct_regex
    ? [
    grep {
           $_->{ 'nct' } =~ $nct_regex
        && $_->{ 'status' } ne INACTIVE
      } @{ $self->{ 'emr_lines' } }
    ]    ##Active lines that match the nct num
    : [ grep { $_->{ 'status' } ne INACTIVE }
        @{ $self->{ 'emr_lines' } } ];    ##Active lines
}

## Method: get_current_index
##
## Purpose: Get the index of the list of the chart entries
##
## Parameters: None
##
## Returns: An integer indicating the current index of the chart entries
sub get_current_index {
  my $self = shift;
  return $self->{ 'emr_index' };
}

## Method: get_emr_lines
##
## Purpose: Get a list of all or section-specific entries
##
## Parameters: 0+ (optional) - Nct numbers indicating which entries should be returned
##
## Returns: An array reference with either all entries or all entries for a particular section (indicated by the nct num)
sub get_emr_lines {
  my $self = shift;

  my $nct_regex = ( @_ ) ? _build_nct_regex( @_ ) : undef;

  return $nct_regex ? [ grep { $_->{ 'nct' } =~ $nct_regex } @{ $self->{ 'emr_lines' } } ] : $self->{ 'emr_lines' };
}

## Method: get_highest_line_number
##
## Purpose: Reloads emr_lines to find the highest current line number.
##          Intended to replace the deprecated 'get_emr_file' which was being used by the Rules Engine to get a file size to determine
##          if the chart file had changed.  This function should be avoided if at all possible; note especially the side effect
##          of calling reload_emr.
##
## Parameters: none
##
## Returns: the line number
sub get_highest_line_number {
  my $self = shift;

  $self->reload_emr();

  my @line_numbers = map {$_->{'line_number'}} @{$self->get_emr_lines()};
  my $max = 0;
  for my $number (@line_numbers) {
    $max = $number if $number > $max;
  }

  return $max;
}

## Package sub: get_ibex_with_entries
## Purpose: return all ibex numbers matching a set of search criteria
##          (AND; if you want OR call the routine with each criterion individually)
## Params: 0 - hash of params:
##             'only' => 'active' or 'archive'; if present limits search to patients in
##                       'active_charts' (pat table) or 'archive_charts' respectively, otherwise searches both
##             field => [@vals]; for a given field from LINE_HEADER or LINE_SEGMENTS, adds
##                      'field BETWEEN $val[0] AND $val[1]' or
##                      'field IN (@vals)' as appropriate
sub get_ibex_with_entries {
  my $params = ref $_[0] eq ref {} ? shift : {@_};
  my $idb = IBEX::DB->allocate();

  my @tables;
  for my $table ('active', 'archive') {
    if (!exists $params->{'only'} || $params->{'only'} eq $table) {
      push @tables, "${table}_charts";
    }
  }
  delete $params->{'only'};

  my @sql;
  my @sql_params;
  for my $field (keys %$params) {
    my ($this_sql, @these_params) = _get_search_sql($field, $params->{$field});
    next unless defined $this_sql;
    push @sql, $this_sql;
    push @sql_params, @these_params;
  }
  return unless @sql;

  my @ibex_list;
  for my $table (@tables) {
    my $sql = "SELECT DISTINCT(ibex) FROM charting..$table WHERE " . join(' AND ', @sql);
    while (my $res = $idb->select_rows($sql, @sql_params)) {
      push @ibex_list, $res->{'ibex'};
    }
  }

  return @ibex_list;
}

## Method: get_line_by_index
##
## Purpose: Returns an emr line for a specified location in the list of chart entries
##
## Parameters: 0 - the index for the entry
##
## Returns: an emr line (hash reference)
sub get_line_by_index {
  my $self  = shift;
  my $index = shift;
  return $self->{ 'emr_lines' }->[$index];
}

## Method: get_magic_orders_output
##
## Purpose: The "magic" orders section is dealt with differently than the other chart entries; this routine will
##          return the output for how the section should be displayed
##
## Parameters: 0 - a string of org.orderssection, used for determining which orders should be displayed
##             1 - a hash reference of the user information (keyed off drs.num)
##             2 (optional) - a hash reference of optional parameters
##
## Optional Hash Values: use_line_feed - a flag indicating the entries should be separated with a line feed instead of a break (used when printing)
##
## Returns: A string of the output of the orders section
sub get_magic_orders_output {
  my $self               = shift;
  my $org_orders_section = shift;
  my $users              = shift;
  my $options            = shift;

  my $order_details_section = IBEX::ChartSection::Order::Details->new({
      'chart_lines' => $self->{'emr_lines'},
      'options' => $options,
      'logged_in_user' => $self->{'logged_in_user'},
      'order_users' => $users
    });

  my %filter_users = $self->_get_order_filter_users($options);

  my @order_details_table;

  for my $order ( $self->_sort_orders_by_name() ) {

    if ($self->_skip_order_cpt_service($order, $org_orders_section)) {
      next;
    }

    if ($options->{'show_user_unsigned_only'} == 1) {
      $self->_show_unsigned_orders_for_user_only($order, $users);
      next;
    }
    elsif ($options->{'show_all_unsigned_only'} == 1) {
      $self->_show_unsigned_orders_only($order, $users);
      next;
    }

    if ( exists $options->{'order_details'} && $options->{'order_details'} ) {
      $order_details_section->set_order($order);

      # Do filtering here for the order details table, since later filtering
      # cannot determine which user numbers apply to individual rows of the
      # table.
      if (%filter_users) {
        unless ($order_details_section->order_has_user_in_filter(%filter_users)) {
          next;
        }
      }

      $order_details_section->render();
    }
    else {
      my $order_section = IBEX::ChartSection::Order->new({
        'chart_lines' => $self->{'emr_lines'},
        'order' => $order,
        'user' => $self->{'logged_in_user'},
        'order_users' => $users,
        'for_printing' => $options->{'for_printing'}
      });


      my @order_data = $order_section->render();

      $self->_add_order_line($order, \@order_data, $order->{'usr'});

    }
  }

  if (exists $options->{'order_details'} && $options->{'order_details'} && $order_details_section->get_count() && !$self->{'has_order_details'}) {
    ## handle possible multiple calls to this routine
    $self->{'has_order_details'} = 1;
    $self->add_new_lines({
      'nct'         => NCT_ORDER_DETAILS,
      'section'     => SECT_ORDER_DETAILS,
      'data'        => $order_details_section->get_output(),
    });
  }

}

sub _add_order_line {
  my $self = shift;
  my $order = shift;
  my $order_data = shift;
  my $user = shift;


  my $new_order_line = {
                        'nct'         => NCT_ORDERS,
                        'section'     => SECT_ORDERS,
                        'user'        => $user,
                        'part'        => $order->{'name'},
                        'sys_time'    => $order->{'trxdate'},
                        'user_time'   => $order->{'trxdate'},
                        'data'        => '^s=' . join( "\n", @{$order_data} ), ##make the entries look like text box entries
                        'status'      =>'A',
                        'other_users' => $order->{'users'},
                       };

  unless ($self->_line_already_entered($new_order_line, NCT_ORDERS())) {
    $self->add_new_lines($new_order_line);
  }

  return;
}

sub _show_unsigned_orders_for_user_only {
  my $self = shift;
  my $order = shift;
  my $users = shift;


  my $order_section = IBEX::ChartSection::Order->new({
        'chart_lines' => $self->{'emr_lines'},
        'order' => $order,
        'user' => $self->{'logged_in_user'},
        'order_users' => $users,
  });


  if (!$order_section->user_needs_to_sign_order()) {
    return;
  }

  my @order_data = $order_section->render();

  # Add line under the current user so that line shows up properly (will not get filtered out)
  $self->_add_order_line($order, \@order_data, $self->{'logged_in_user'});

  return;
}

sub _show_unsigned_orders_only {
  my $self = shift;
  my $order = shift;
  my $users = shift;


  my $order_section = IBEX::ChartSection::Order->new({
        'chart_lines' => $self->{'emr_lines'},
        'order' => $order,
        'user' => $self->{'logged_in_user'},
        'order_users' => $users,
  });

  if (!$order_section->order_is_unsigned()) {
    return;
  }

  my @order_data = $order_section->render();

  # Add line under the current user so that line shows up properly (will not get filtered out)
  $self->_add_order_line($order, \@order_data, $self->{'logged_in_user'});

  return;
}

sub _get_order_filter_users {
  my $self = shift;
  my $options = shift;

  if (!exists $options->{'order_details'} || !$options->{'order_details'}) {
    return undef;
  }

  if (!exists $options->{'users_to_display'} || !$options->{'users_to_display'}) {
    return undef;
  }

  return map { $_ => 1 } @{$options->{'users_to_display'}};

}

## Other sections in the chart may need to know about the cpts, but orders should not display them
## Org.oderssection is a string of the order departments which should display. Do not display if the department
## (trx.face) is not in the string (or if there is no department and unknown departments should not display
## (indicated with a _ in orderssections.))
sub _skip_order_cpt_service {
  my $self = shift;
  my $order = shift;
  my $org_orders_section = shift;


  if ( $order->{'service'} == CPT_SERVICE()) {
    return 1;
  }

  if ($order->{'face'} !~ /\S/ && index( $org_orders_section, '_') == -1) {
    return 1;
  }

  if (index( $org_orders_section, $order->{'face'}) == -1) {
    return 1;
  }

  return 0;
}

sub _sort_orders_by_name {
  my $self = shift;

  return sort { lc $a->{'name'} cmp lc $b->{'name'} } values %{ $self->{'orders'} }
}

sub _line_already_entered {
  my $self = shift;
  my $new_line = shift;
  my $line_type = shift;

  my @existing_lines = @{$self->get_emr_lines($line_type)};

  for my $existing_line (@existing_lines) {
    if (!grep{$new_line->{$_} ne $existing_line->{$_}} keys %{$new_line}) {
      return 1;
    }
  }

  return 0;
}

## Method: get_magic_orders_users
##
## Purpose: Get a list of users who placed, ordered, or changed an order
##
## Parameters: None
##
## Returns: An array of users (drs.num) who affected orders
sub get_magic_orders_users {
  my $self = shift;
  return grep { /^\d+$/ } keys %{ $self->{'orders_users'} };
}

## Method: get_nct_nums
##
## Purpose: get an array of distinct nct nums present in the EMR
##
## Parameters: None
##
## Returns: an array of the nct nums
sub get_nct_nums {
  my $self = shift;

  return grep { /^\d+$/ } keys %{ $self->{ 'nct_nums' } };
}

## Method: get_nct_value
##
## Purpose: get a value stored in the nct table for a particular nct number
##
## Parameters: 0 - The nct number
##             1 - The name of the nct column whose value should be returned
##
## Returns: the nct column value if it was selected, an empty string otherwise
sub get_nct_value {
  my $self    = shift;
  my $nct_num = shift;
  my $nct_col = shift;

  return
    exists $self->{ 'nct' }->{ $nct_num }->{ $nct_col }
    ? $self->{ 'nct' }->{ $nct_num }->{ $nct_col }
    : '';
}

## Method: get_orders
##
## Purpose: get a reference to a hash of orders made for this patient
##
## Parameters: None
##
## Returns: a hash reference.  References an empty hash unless there are orders
sub get_orders {
  my $self = shift;

  return $self->{ 'orders' } || {};
}

## Method: get_raw_lines
##
## Purpose: get a reference to an array of the raw chart lines
##
## Parameters: None
##
## Returns: an array reference.  References an empty hash unless there are orders
##
## Note: This is for backwards compatability only!  Files changed to use IBEX::EMR
##         should not use this, if possible.
sub get_raw_lines {
  my $self = shift;

  return $self->{ 'raw_lines' } || [];
}

## Method: get_users
##
## Purpose: get an array of the users (drs.num entries) who made entries
##
## Parameters: None
##
## Returns: an array of the drs.num values for the users
sub get_users {
  my $self = shift;
  return grep { /^-?\d+$/ } keys %{ $self->{ 'users' } };
}

## Method: inactive
##
## Purpose: Inactivate provided line numbers in the chart
##
## Parameters: 0+ - line numbers to inactivate
##
## Returns: Boolean success return from write_lines
##
## Note: If you are inactivating lines and writing new lines, it would be
## better to just make one call to write_lines and send it line numbers
## and new lines, to avoid opening, locking, writing, and closing the
## chart file multiple times.
sub inactive {
  my ($self, @line_numbers) = @_;

  require IBEX::AUTH;
  my $now = IBEX::Time::timestamp();
  my @entries;
  foreach (@line_numbers) {
    next unless /^\d+$/;
    push(@entries, _inactivation($now, $IBEX::AUTH::USER, $_));
  }

  return $self->write_lines(@entries);
}

## Method: is_nct_present
##
## Purpose: check if the chart has an entry for a particular nct
##
## Parameters: 0 - the nct number
##
## Returns: A boolean indicating if the chart has an entry for that nct number
sub is_nct_present {
  my $self = shift;
  my $nct  = shift;

  return exists $self->{ 'nct_nums' }{ $nct };
}

## Method: load_legacy_chart()
##
## Purpose: reads in chart lines from legacy chart file, and then loads them into the database
##
## Parameters: none
##
## Returns: the boolean returned by write_lines indicating succes or failure
sub load_legacy_chart {
  my $self = shift;
  require IBEX::LegacyEMR;

  # Inactivated patients have negative site numbers in the database, but the directory of the chart file did not include that negative sign.
  my $old_emr = IBEX::LegacyEMR->new(abs($self->{'site'}), $self->{'ibex'}, {'keep_raw_lines' => 1});
  return unless $old_emr;

  my @old_emr_lines = map {$old_emr->emr_line($_)} @{$old_emr->get_raw_lines()};

  for my $line (@old_emr_lines) {
    for my $field (keys %$line) {
      # split in emr_line will yield empty strings in header fields, but they need to be changed to undef so they get entered as NULLs in the database.
      # (The database write will fail if you put say '' in an int column instead of NULL.)
      $line->{$field} = undef if $line->{$field} eq '';
    }
  }

  my $check_already_loaded_sql = <<EOSQL;
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED
BEGIN TRANSACTION
SELECT * FROM charting..loaded_legacy_charts WHERE ibex=? AND site=?
COMMIT TRANSACTION
EOSQL

  my $already_loaded = scalar keys %{$self->{'idb'}->select_row($check_already_loaded_sql, $self->{'ibex'}, abs($self->{'site'}))};

  my $insert_entry_sql = <<EOSQL;
INSERT INTO charting..loaded_legacy_charts (ibex, site, pid, caller, start_time) VALUES (?, ?, ?, ?, ?)
EOSQL

  my $mark_end_sql = <<EOSQL;
UPDATE charting..loaded_legacy_charts SET end_time=? WHERE ibex=? AND site=?
EOSQL

  if ( $already_loaded || !$self->{'idb'}->execute($insert_entry_sql, $self->{'ibex'}, abs($self->{'site'}), $$, (caller(1))[1], IBEX::Time::timestamp()) ) {
    # Another process has loaded, or is trying to load, this chart from its legacy file to the db; give them a chance to finish, and then check the chart table again
    sleep(3);
    my $table = $self->{'historical'} ? 'archive_charts' : 'active_charts';
    my $sql = "SELECT TOP 1 id FROM charting..${table} WHERE ibex=? AND site=?";
    if (keys %{$self->{'idb'}->select_row($sql, $self->{'ibex'}, $self->{'site'})}) {
      return -1; # We didn't really write anything, so we can't honestly claim $successful_write; but we don't want to report failure either.
    } else {
      # The other process claimed to be loading the chart but either died or is taking too long.
      IBEX::Utils::dtfl($sql,
                        "Patient $self->{'ibex'} at site $self->{'site'} has an entry in loaded_legacy_charts, but the chart file was not loaded to the chart table.  Please contact support for investigation.");
      IBEX::Utils::wlr('F') if $IBEX::AUTH::USER;
    }
  }

  my $successful_write = $self->write_lines(@old_emr_lines);

  if ($successful_write) {
    $self->{'idb'}->execute($mark_end_sql, IBEX::Time::timestamp(), $self->{'ibex'}, abs($self->{'site'}));
  } else {
    IBEX::Utils::dtfl('UNKNOWN',
                      "An unknown error occurred while attempting to load legacy chart file for patient $self->{'ibex'} at site $self->{'site'}.  Please contact support for investigation.");
    IBEX::Utils::wlr('F') if $IBEX::AUTH::USER;
  }

  return $successful_write;
}

## Method: load_nct
##
## Purpose: load the nct values for the current site
##
## Parameters: 0 - the nct code sharing site
##             1+ - the extra columns from nct which should be selected
##
## Returns: None
sub load_nct {
  my $self    = shift;
  my $nctcs   = shift;
  my @columns = @_;

  my $columns = join ',', @columns;

  unless ( $self->{'nct'} ) {
    my $sql = "SELECT * FROM nct WHERE site=$nctcs";
    while ( my $res = $self->{ 'idb' }->select_rows( $sql ) ) {
      $self->{'nct'}{$res->{'num'}} = $res unless exists $self->{'nct'}{$res->{'num'}};
      ##to ensure uniqueness, check num, tname, and hname
      $self->{'nct'}{$res->{'num'}}{$res->{ 'tname'}}{$res->{'hname'}} = $res->{'hseq'};
    }
  }
  return;
}

## Method: load_user_names
##
## Purpose: load the user names from drs, based off drs.num
##
## Parameters: 0+ - a list of extra drs.num values whose names should be looked up
##
## Returns: None
sub load_user_names {
  my $self = shift;

  ## If we don't have any numbers to look up (either because the users hash is empty or there weren't
  ##  any numbers passed in), we want to return
  ## We also want to strip out any non-digits
  my @nums_to_get =
    grep { /^\d+$/ }
    exists $self->{ 'users' }
    ? ( keys %{ $self->{ 'users' } }, @_ )
    : @_;
  unless ( @nums_to_get ) {
    $self->{ 'user_names' } = {};
    return;
  }

  my $nums = join ',', @nums_to_get;
  my $sql = "select first, last, num from drs where num in ($nums)";
  while ( my $res = $self->{ 'idb' }->select_rows( $sql ) ) {
    $self->{ 'user_names' }{ $res->{ 'num' } } =
      "$res->{'last'}, $res->{'first'}";
  }

  return;
}

## Method: move_chart_on_dispo
##
## Purpose: Move chart table entries from active_charts table to archive_charts table.
##          Throws a dtfl if unable to move.
##
## Parameters: none
## Returns:    none
sub move_chart_on_dispo {
  my $self = shift;
  my $idb = $self->{'idb'};

  $idb->execute('BEGIN TRANSACTION move_chart');
  my $move_sql = 'EXECUTE ibex..pc_move_chart_on_dispo ' . join(', ', map {"\@$_ = ?"} ('ibex', 'site'));
  $idb->execute($move_sql, $self->{'ibex'}, $self->{'site'});

  if (my $error = $idb->error()) {
    IBEX::Utils::dtfl($move_sql . ' - ' . join(', ', $self->{'ibex'}, $self->{'site'}) . "\nSQL error: $error");
    $idb->execute('ROLLBACK TRANSACTION move_chart');
    IBEX::Utils::wlr('F');
  } else {
    $idb->execute('COMMIT TRANSACTION move_chart');
  }
}

## Method: move_chart_on_readmit
##
## Purpose: Move chart table entries from archive_charts table to active_charts table.
##          Throws a dtfl if unable to move.
##
## Parameters: none
## Returns:    none
sub move_chart_on_readmit {
  my $self = shift;
  my $idb = $self->{'idb'};

  $idb->execute('BEGIN TRANSACTION move_chart');
  my $move_sql = 'EXECUTE ibex..pc_move_chart_on_readmit ' . join(', ', map {"\@$_ = ?"} ('ibex', 'site'));
  $idb->execute($move_sql, $self->{'ibex'}, $self->{'site'});

  if (my $error = $idb->error()) {
    IBEX::Utils::dtfl($move_sql . ' - ' . join(', ', $self->{'ibex'}, $self->{'site'}) . "\nSQL error: $error");
    $idb->execute('ROLLBACK TRANSACTION move_chart');
    IBEX::Utils::wlr('F');
  } else {
    $idb->execute('COMMIT TRANSACTION move_chart');
  }
}

## Method: parse_data_markup
##
## Purpose: Parse the markup in a chart line's data section and split the markup
##          to appropriate hash entries.
##
##          name=value
##          ^chart_writer^javascript^cbd^risk^clinical_id=value^cbd^abnormal^clinical_id
##
## Parameters: 0 - The segment of the data section which should be split into
##                 hash values.
##
## Returns: A hash reference with the different chart markup sections set.
##
## Note: This can be called as an OO method or just a regular method call.
##       clinical_id and cbd can appear in either the name or value section,
##         but the value is the one used.
sub parse_data_markup {
  my $self = shift if ref($_[0]) eq __PACKAGE__;
  my $data_segment = shift;

  ## If we don't start with a ^, just return
  return unless substr($data_segment, 0, 1) eq '^';

  my ($name, $value) = split /=/, $data_segment, 2;
  my $ret;

  ##The data segment starts out with a ^, so we don't want a blank in the list
  @{$ret}{qw(chart_writer javascript cbd risk clinical_id)} = split /\^/, (substr $name, 1);

  my @values = map { IBEX::Escape::chart_unescape($_) } split /\^/, $value;

  $ret->{'value'} = $values[0];
  $ret->{'abnormal'} = $values[2];

  ## Charge by documentation and clinical id can get assigned to both the name and
  ## the value.  Template Builder doesn't allow both fields to have a clinical id,
  ## so we will check to make sure we aren't replacing a good value with nothing.
  ## It was also verified CBD is not done with putting a ^QX code (or whatever) on
  ## both the name and value of an object.
  $ret->{'cbd'} = $values[1] if $values[1] =~ /\S/;
  $ret->{'clinical_id'} = $values[3] if $values[3] =~ /\S/;

  return $ret;
}

## Method: read_active_emr_lines
##
## Purpose: Returns the active emr lines (section-specific if an nct num is passed) so
##            each line can be used in a loop
##
## Parameters: 0+ (optional) - List of nct nums indicating which sections should be returned
##
## Returns: The next active emr line
##
## Note: This should be called in a loop (e.g. while (my $line = $emrobj->read_active_emr_lines()) { ... } )
##       An internal counter is used for keeping track of the current line being read.  If you would like to read the entries again
##         (or want to do a new nct section), call reset ($emrobj->reset_index())
sub read_active_emr_lines {
  my $self = shift;

  return $self->read_emr_lines( ACTIVE_LINES, @_ );
}

## Method: read_emr_lines
##
## Purpose: Returns the emr lines (section-specific if an nct num is passed) so
##            each line can be used in a loop
##
## Parameters: 0 - a flag indicating active lines should be read
##             1+ (optional) - Nct nums indicating which sections should be returned
##
## Returns: The next emr line
##
## Note: This should be called in a loop (e.g. while (my $line = $emrobj->read_emr_lines()) { ... } )
##       An internal counter is used for keeping track of the current line being read.  If you would like to read the entries again
##         (or want to do a new nct section), call reset ($emrobj->reset_index())
sub read_emr_lines {
  my $self        = shift;
  my $read_active = shift;

  my $nct_regex = ( @_ ) ? _build_nct_regex( @_ ) : undef;

  return $self->_read_next_line( $read_active )
    unless
    $nct_regex;  ## if we don't get an nct num, return the next emr line

  ##we need to make sure the next emr line has the nct entry which matches up to the provided nct num
  my $line = $self->_read_next_line( $read_active );
  while ( $line && ( $line->{ 'nct' } !~ $nct_regex ) ) {
    $line = $self->_read_next_line( $read_active );
  }
  return $line;
}

## Method: reload_emr
##
## Purpose: loads a patient's chart entries into the object
##
## Parameters: None
##
## Returns: None
sub reload_emr {
  my $self = shift;

  $self->reset_index();
  $self->_load_emr();

  return;
}

## Method: remove_repeating_phrases
##
## Purpose: Remove repeating phrases from chart entries
##
## Parameters: 0 - the string which should have the phrase removed
##
## Returns: Boolean to indicate a new phrase was found
sub remove_repeating_phrases {
    my ($self, $value) = @_;

    return if (!exists $self->{'drop_phrases'});

    my $found = '';
    my $changed = ($self->{'last_phrase'} && $self->{'phrase_count'});
    foreach my $phrase (@{$self->{'drop_phrases'}->{substr($value, 0, $self->{'shortest_phrase_length'})}}) {
        if ( index($value, $phrase.' ') == 0 ) {
            if ( $self->{'last_phrase'} eq $phrase ) {
                $self->{'phrase_count'}++;
                $_[1] =~ s/\Q$phrase //; # change the actual value
                return;
            }
            $found = $phrase;
            last;
        }
    }
    $self->reset_phrase_count($found);
    return $changed;
}

## Method: reset_index
##
## Purpose: Resets the counter for the current index of emr lines
##
## Parameters: None
##
## Returns: None
##
## Note: This routine should be called before reading a new chart section or re-reading the entries
sub reset_index {
  my $self = shift;
  $self->{ 'emr_index' } = -1;
  return;
}

## Method: reset_phrase_count
##
## Purpose: Resets the counter for the dropped repeated phrases
##
## Parameters: 0 - phrase to set as last_phrase (optional)
##
## Returns: None
##
## Note: This routine should be called after a chart line's data has the repeating phrases removed
sub reset_phrase_count {
  my $self = shift;
  my $phrase = shift || '';
  $self->{'last_phrase'} = $phrase;
  $self->{'phrase_count'} = 0;
  return;
}

## Method: set_idb_handle
##
## Purpose: sets the IBEX::DB handle for the object
##
## Parameters: 0 - the IBEX::DB handle which will be used by the object
##
## Returns: A flag indicating whether or not the handle was set
##
## Note: If an IBEX::DB handle is passed to new(), this routine does not need to be called:
##         it should only be called if the handle is conditionally needed
sub set_idb_handle {
  my $self = shift;
  my $idb  = shift;

  unless ( ref( $idb ) eq DB_PACKAGE ) {
    $self->_add_error( INVALID_DB_OBJ );
    return 0;
  }

  $self->{ 'idb' } = $idb;

  return 1;
}

## Method: set_nct
##
## Purpose: set the nct values for the current site.  This method can be used
##          in place of a call to load_nct when the calling program already
##          has nct information
##
## Parameters: 0: Reference to a list of hash references containing nct
##                nct table information
##
## Returns: None
sub set_nct {
  my $self     = shift;
  my $nct_info = shift;

  foreach ( @{ $nct_info } ) {
    $self->{ 'nct' }{ $_->{ 'num' } } = $_;
  }
  return;
}

sub set_current_user {
  my $self = shift;
  my $user = shift;
  $self->{'logged_in_user'} = $user;
}

## Method: setup_repeating_phrases
##
## Purpose: get the repeating phrases from IDX and store it in $self->{'drop_phrases'}
##
## Parameters: 0: site number to use (eg. org->nctcs)
##
## Returns: None
sub setup_repeating_phrases {
    my $self = shift;
    my $site = shift;
    my $len;
    my $sql = "SELECT name, len(name) as l FROM idx WHERE site=? AND type = ? AND status = 'A' ORDER BY l, name";
    while (my $row = $self->{'idb'}->select_rows($sql, $site, IDX_REPEATING_PHRASE)) {
        $len = $row->{'l'} if !$len;
        unshift @{$self->{'drop_phrases'}->{substr($row->{'name'}, 0, $len)}}, $row->{'name'};
    }
    $self->{'shortest_phrase_length'} = $len;
    $self->reset_phrase_count();
    return;
}


## Method: sort_emr_lines
##
## Purpose: sort the list of emr entries
##
## Parameters: 0 - An IBEX::EMR constant for which emr line value should be used for the sort
##
## Returns: None
sub sort_emr_lines {
  my $self      = shift;
  my $sort_type = shift;

  ##If we are sorting based on a user role sequence, sort first by the order set in the nct table, then alphabetically.
  ##Otherwise, sort by the parameter passed in
  if ( NCT_DISPLAY->{ $sort_type } ) {
    $self->{ 'emr_lines' } = [
      sort {
        ##First, compare the sequence set up in nct.
        if ( $self->{ 'nct' }{ $a->{ 'nct' } }{ $sort_type } != $self->{ 'nct' }{ $b->{ 'nct' } }{ $sort_type } ) {
          return $self->{'nct'}{$a->{'nct'}}{$sort_type} <=> $self->{'nct'}{$b->{'nct'}}{$sort_type};
        }
        ##Then, sort the sections alphabetically.
        elsif ( $a->{ 'section' } ne $b->{ 'section' } ) {
          return $a->{ 'section' } cmp $b->{ 'section' };
        }
        ##After the Orders section is in the correct spot, the entries should be sorted
        ##chronologically.
        elsif ($a->{'section'} eq SECT_ORDERS && $b->{'section'} eq SECT_ORDERS) {
          return $a->{'sys_time'} <=> $b->{'sys_time'};
        }
        ##Then sort on nct.hseq, if it exists.
        elsif ( exists $self->{ 'nct' }{ $a->{ 'nct' } }{ $a->{ 'section' } }{ $a->{ 'part' } } &&
                exists $self->{ 'nct' }{ $b->{ 'nct' } }{ $b->{ 'section' } }{ $b->{ 'part' } } ) {
          return $self->{ 'nct' }{ $a->{ 'nct' } }{ $a->{ 'section' } } { $a->{ 'part' } } <=>
                 $self->{ 'nct' }{ $b->{ 'nct' } }{ $b->{ 'section' } } { $b->{ 'part' } };
        }
        ##If the hseq doesn't exist, it's an orphaned entry which should display last.
        else {
          return exists $self->{ 'nct' }{ $b->{ 'nct' } } { $b->{ 'section' } }{ $b->{ 'part' } } <=>
                 exists $self->{ 'nct' }{ $a->{ 'nct' } } { $a->{ 'section' } }{ $a->{ 'part' } };
        }
      } @{ $self->{ 'emr_lines' } }
    ];
    # re-order the meds in the section alphabetically and keep the follow ups with the medications
    if ( $self->is_nct_present ( NCT_MED_SVC ) or $self->is_nct_present ( NCT_MED_REC ) ) {
      $self->_reorder_med_entries();
    }
  }
  elsif ( $sort_type eq SYS_TIME || $sort_type eq USER_TIME ) {
    $self->{ 'emr_lines' } = [
      sort {
        if ( !$a->{ $sort_type } ) {
          return 1;
        }
        elsif ( !$b->{ $sort_type } ) {
          return -1;
        }
        else {
          return $a->{ $sort_type } cmp $b->{ $sort_type };
        }
      } @{ $self->{ 'emr_lines' } }
    ];
    ## reorder the meds to keep the follow ups with the medications when ordering by chronological
    if ( $self->is_nct_present ( NCT_MED_SVC ) ) {
      $self->_reorder_med_entries($sort_type);
    }
  }
  return;
}

## Method: add_clinical_identifiers
##
## Purpose: Add clinical IDs (that are been associated with a chart entry)
##
## Parameters: 0+ - An array of information with the new clinical ID information
##
## Returns: None
sub add_clinical_identifiers {
  my $self = shift;
  my $new_entries = shift;

  foreach my $new (@{$new_entries}) {
    $self->{'idb'}->execute("INSERT INTO clinical_id (" . join(',', keys %{$new}) . ') VALUES (' . join(',', (('?') x values %{$new})) . ')', values %{$new})
  }

  return;
}

## Method: remove_clinical_identifiers
##
## Purpose: Remove clinical IDs (that had been associated with a chart entry)
##
## Parameters: 0+ - An array of information identifying a clinical ID entry.
##
## Returns: None
sub remove_clinical_identifiers {
  my $self = shift;
  my $inactivated_entries = shift;

  foreach my $old (@{$inactivated_entries}) {
    $self->{'idb'}->execute("DELETE FROM clinical_id WHERE " . (join(' AND ', map { "$_=?" } keys %{$old})), values %{$old});
  }

  return;
}

## Method: write_after_pruning_duplicate_and_blank_lines
##
## Purpose: To remove "duplicate" (an identical chart entry already exists) and "blank" (empty data field) lines from a list of input chart lines, and
##          then write them to the chart.
##          This function can _discard_ data that would otherwise have been written to the chart, without the ability to recover such lost data.
##          This function should _only_ be needed by interface code for handling eCTAS entries (which can contain such duplicate and blank entries), and is
##          intended to be called for such eCTAS entries as an alternative to calling write_lines().
##
## Parameters: 0+ - An array of information suitable for writing to the chart.
##                  Can contain any of the following:
##                  1) Reference to a hash of header/line parts and values
##                  2) IBEX::EMR::Line objects
##                  3) Scalars (legacy chart string format, as produced by change_to_emr_line())
##             Note that unlike write_lines(), this function does not accept a scalar that is just a number (indicating the line number of a chart line to be deleted)
##             as input.  Such number inputs are silently discarded.
##
## Returns:    The return value of the call to write_lines on those elements of the input list that are neither duplicate nor blank entries.
sub write_after_pruning_duplicate_and_blank_lines {
  my $self = shift;
  my @new_chart_lines = @_;
  my @chart_lines_to_write;

  $self->reload_emr(); # Make sure we have captured all recent writes to the chart
  my @active_chart_lines = @{$self->get_active_emr_lines()};

  for my $new_chart_line (@new_chart_lines) {
    my $check_line;
    if (my $ref = ref $new_chart_line) {
      if ($ref eq 'IBEX::EMR::Line') {
        $check_line = $new_chart_line->emr_line();
      } elsif ($ref eq ref {}) {
        $check_line = \%{$new_chart_line};
      } else {
        next; # Skip an unrecognized reference
      }
    } elsif ($new_chart_line =~ /^\d+$/) {
      next; # Skip line numbers, as this routine does not support deletes
    } else {
      $check_line = $self->emr_line($new_chart_line)->emr_line(); # Convert legacy chart string to hash, hopefully should not happen
    }

    if (my @blank_criteria = grep {my $this_criterion = $_; !grep {$this_criterion->{$_} ne $check_line->{$_}} keys %$this_criterion} SKIP_BLANK_CRITERIA()) {
      # If this line to be added matches any of the criteria for skipping blank lines...
      if (!grep {$_ =~ /\S/} map {$_->value()} @{IBEX::EMR::Line->new($check_line)->data()}) {
        # and this line's data values are all blank...
        if (!grep {my $active_chart_line = $_;
                   grep {my $blank_criterion = $_;
                         !grep {$blank_criterion->{$_} ne $active_chart_line->{$_}} keys %$blank_criterion
                        } @blank_criteria
                  } @active_chart_lines) {
          # and there is no existing chart line matching any of these criteria (for which this "blank" line would actually be a deactivation)...
          next; # then skip this (blank) line.
        }
      }
    }

    my $found_duplicate;
    for my $active_line (@active_chart_lines) {
      if (!grep {$check_line->{$_} ne $active_line->{$_}} DUPLICATE_CHECK_FIELDS()) {
        $found_duplicate = 1;
        last;
      }
    }

    push @chart_lines_to_write, $new_chart_line unless $found_duplicate;
  }

  return $self->write_lines(@chart_lines_to_write);
}

## Method: write_lines
##
## Purpose: Write EMR lines to the chart
##
## Parameters: 0+ - An array of information suitable for writing to the chart.
##                  Can contain any of the following:
##                  1) Reference to a hash of header/line parts and values
##                  2) IBEX::EMR::Line objects
##                  3) Scalars
##                     Note that if a given scalar is just a number, it will be
##                     treated as a line number for entry inactivation, and an
##                     inactivation line will be written to the chart.
##
## Returns: A boolean indicating whether all of the lines were written or not
sub write_lines {
  my $self = shift;
  my @chart_lines = @_;

  require IBEX::AUTH;
  my $now = IBEX::Time::timestamp();

  my $wrote_all_lines = 1;

  my $idb = $self->{'idb'};
  $idb->execute('BEGIN TRANSACTION chart_write');

  my (@add_lines, @remove_lines, @add_clis, @remove_clis);
  my $procedure = $self->{'historical'} ? 'pc_append_line_to_archive_chart' : 'pc_append_line_to_active_chart';

  my $append_sql = "EXECUTE ibex..${procedure} " . join(', ', map {"\@$_ = ?"} ('ibex', 'site', DB_FIELDS));
  foreach my $chart_line (@chart_lines) {
    my ($write_line, $inactivating);
    if (ref $chart_line eq ref {}) {
      $write_line = IBEX::EMR::Line->new($chart_line);
    }
    elsif (ref $chart_line eq 'IBEX::EMR::Line') {
      $write_line = $chart_line;
    }
    elsif ($chart_line =~ /^\d+$/) {
      $write_line = _inactivation($now, $IBEX::AUTH::USER, $chart_line);

      if (! grep {$write_line->{'nct'} eq $_} (NCT_FLOWSHEET_VS(), NCT_FLOWSHEET())){
        my $line_to_remove = $self->{'emr_lines'}->[$chart_line];
        $inactivating = 1;
        foreach my $data_segment (@{IBEX::EMR::Line->new($line_to_remove)->data()}) {
          next unless $data_segment->clinical_id() =~ /\S/;

          push @remove_clis, {
            'id'      => $data_segment->clinical_id(),
            'site'    => $self->{'site'},
            'ibex'    => $self->{'ibex'},
            'drs_num' => $line_to_remove->{'user'},
            'sysdate' => $line_to_remove->{'sys_time'},
            'hname'   => $line_to_remove->{'part'},
            'tname'   => $line_to_remove->{'section'},
            'nct_num' => $line_to_remove->{'nct'},
          };
        }
      }
    }
    else {
      $write_line = $self->emr_line($chart_line);
    }

    if (!$inactivating && !grep {$write_line->{'nct'} eq $_} (NCT_FLOWSHEET_VS(), NCT_FLOWSHEET())) {
      foreach my $data_segment (@{$write_line->data()}) {
        next unless ref $data_segment eq 'IBEX::EMR::Line::DataSegment' && $data_segment->clinical_id() =~ /\S/ && $data_segment->value() =~ /\S/;

        push @add_clis, {
          'id'      => $data_segment->clinical_id(),
          'site'    => $self->{'site'},
          'ibex'    => $self->{'ibex'},
          'drs_num' => $write_line->{'user'},
          'label'   => substr($data_segment->chart_writer(), 1),
          'value'   => $data_segment->value(),
          'sysdate' => $write_line->{'sys_time'},
          'usrdate' => $write_line->{'user_time'} || $write_line->{'sys_time'},
          'hname'   => $write_line->{'part'},
          'tname'   => $write_line->{'section'},
          'nct_num' => $write_line->{'nct'},
        };
      }
    }

    # Make sure the data segment is correct
    my %cloned_line = %{$write_line};
    my $delimiter = $cloned_line{'nct'} == IBEX::EMR::NCT_FLOWSHEET_VS() ? IBEX::EMR::Line::DataSegment::DELIMITER() : IBEX::EMR::Line::DELIMITER_DATA();
    $cloned_line{'data'} = join $delimiter, map { blessed($_) && $_->isa('IBEX::EMR::Line::DataSegment') ? $_->get_text() : $_ } (ref $cloned_line{'data'} ? @{$cloned_line{'data'}} : $cloned_line{'data'});
    $idb->execute($append_sql, $self->{'ibex'}, $self->{'site'}, @cloned_line{LINE_HEADER(), splice(@{[LINE_SEGMENTS()]}, 1)});
    if (my $error = $idb->error()) {
      IBEX::Utils::dtfl( $append_sql . ' - ' . join(', ', map {"$_ => $cloned_line{$_}"} (LINE_HEADER(), splice(@{[LINE_SEGMENTS()]}, 1))) . "\nSQL error: $error");
      $idb->execute('ROLLBACK TRANSACTION chart_write');
      IBEX::Utils::wlr('F') if $IBEX::AUTH::USER;
      $wrote_all_lines = 0;
      last;
    }
  }

  $self->remove_clinical_identifiers(\@remove_clis);
  $self->add_clinical_identifiers(\@add_clis);

  $idb->execute('COMMIT TRANSACTION chart_write') if $wrote_all_lines;

  return $wrote_all_lines;
}

## Method: _build_nct_regex
##
## Purpose: Take a list of nct numbers and turn them into a regex that can be used to match EMR lines
##
## Parameters: 0+ - Nct numbers
##
## Returns: A precompiled regex that can be used to match any nct num from the list
sub _build_nct_regex {
  my @nct_nums = grep { /^\d+$/ } @_;

  my $nct_regex;
  if ( @nct_nums ) {
    $nct_regex = '^(?:' . join( '|', @nct_nums ) . ')$';
    $nct_regex = qr/$nct_regex/;
  }

  return $nct_regex;
}

## Method: _check_magic_reqs
##
## Purpose: Verifies the required attributes are set before attempting to add magic sections,
##          setting the object's error if they are not correct.
##
## Parameters: None
##
## Returns: A flag indicating the proper parameters are set
sub _check_magic_reqs {
  my $self = shift;
  unless ( defined $self->{ 'idb' } ) {
    $self->_add_error( MAGIC_NEED_IDB );
    return;
  }
  return 1;
}

## Package sub: _get_search_sql
## Purpose: return sql search string and parameter list
{
  my (%between_fields, %in_fields);
  @between_fields{BETWEEN_FIELDS()} = ();
  @in_fields{IN_FIELDS()}           = ();

  sub _get_search_sql {
    my $field  = shift;
    my @params = @{+shift};
    return unless @params;

    $field = (grep {$db_map{$_} eq $field} keys %db_map)[0] unless $field eq 'site'; # Rename the db field if it's one of the ones that differ

    return unless defined $field;

    my $sql;
    if (exists $between_fields{$field}) {
      return unless @params == 2;
      $sql = "($field BETWEEN ? AND ?)";
    } elsif (exists $in_fields{$field}) {
      $sql = "($field IN (" . join(', ', ('?') x @params) . "))";
    } else {
      return;
    }

    return $sql, @params;
  }
}

## Method: _idx_code_lookup
##
## Purpose: internal routine used to look up the idx values for a specific idx.type
##
## Parameters: 0 - an IBEX::DB handle
##             1 - a reference to the hash which will hold the results
##             2 - the idx.type being looked up
##             3 - the code share site used for the entries
##             4 (optional) - a flag indicating the idx.misc value should be used for the result
##
## Returns: None
##
## Note: This is NOT an object-oriented method
sub _idx_code_lookup {
  my ( $idb, $idxhash, $type, $cssite, $use_misc_as_name ) = @_;
  my $sql =
    "SELECT id,misc,name FROM idx WHERE type='$type' AND site=$cssite";
  while ( my $res = $idb->select_rows( $sql ) ) {
    $idxhash->{ $type }{ $res->{ 'id' } } =
      ( $use_misc_as_name ) ? $res->{ 'misc' } : $res->{ 'name' };
  }

  return;
}

## Method: _inactivation
##
## Purpose: Create an 'inactivation' information hash reference
##
## Parameters: 0 - System time for entry
##             1 - User number for entry (defaults to '0' if not provided)
##             2 - Line number for entry
##
## Returns: Hash reference of entry inactivation information
sub _inactivation {
  my ($sys_time, $user, $line_num) = @_;

  $user ||= 0;

  return {
    'sys_time' => $sys_time,
    'user'     => $user,
    'nct'      => NCT_INACTIVE,
    'data'     => $line_num,
  };
}

## Method: _is_invalid_db
##
## Purpose: Check for an invalid database handle object
##
## Parameters: 0 - DB handle
##
## Returns: Boolean for whether handle is invalid
sub _is_invalid_db {
  my $db = shift;
  return ref $db ne DB_PACKAGE;
}

## Method: _is_invalid_site
##
## Purpose: Check for an invalid site number
##
## Parameters: 0 - Site number
##
## Returns: Boolean for whether site number is invalid
sub _is_invalid_site {
  my $site = shift;
  return $site !~ /^\d{1,3}$/ || $site > MAX_SITE_NUM;
}

## Method: _load_emr
##
## Purpose: loads a patient's chart entries into the object
##
## Parameters: None
##
## Returns: None
sub _load_emr {
  my $self = shift;

  my $idb = $self->{'idb'};

  ## Procedures and Tests/DCI can be really long, so handle this here.
  $idb->{'db'}->{'LongReadLen'} = 200000;

  my $procedure = $self->{'historical'} ? 'pc_retrieve_lines_from_archive_chart' : 'pc_retrieve_lines_from_active_chart';
  my $sql = "EXECUTE ibex..${procedure} " . join(', ', map {"\@$_ = ?"} ('ibex', 'site'));

  my ( @emr_lines, @raw_lines );

  $self->{ 'nct_nums' } = {};
  $self->{ 'users' }    = {};

  my $i = -1;
  while (my $response = $idb->select_rows($sql, $self->{'ibex'}, $self->{'site'})) {
    my $emr_line = {};
    @{$emr_line}{@db_map{DB_FIELDS()}} = @{$response}{DB_FIELDS()};

    # Make a copy of the entry so the original can still be used if keep_raw_lines option was chosen
    my $line = {%$emr_line};
    $line->{'header'} = join(':', @{$line}{LINE_HEADER()}); # Required by some legacy code, the header field should _not_ be used in new code
    $line->{'user_time'} = $line->{'sys_time'} unless $line->{'user_time'};

    ##if an entry indicates a previous entry is inactive, appropriately mark
    ##that previous entry.
    if ( $line->{ 'nct' } == NCT_INACTIVE && ref( $emr_lines[ $line->{ 'data' } ] ) eq ref {} ) {
      my $inactivated_line = $emr_lines[ $line->{ 'data' } ];
      $inactivated_line->{'status'} = INACTIVE;
      $inactivated_line->{'inactive_user'} = $line->{'user'};
      $inactivated_line->{'inactive_time'} = $line->{'sys_time'};

      # At some point we changed "HISTORY" to "PAST MEDICAL HISTORY".  Make
      # sure that all sections marked as PMH (by nct number) have a section
      # that is "PAST MEDICAL HISTORY"
    } elsif ($line->{'nct'} == NCT_PAST_MEDICAL_HISTORY) {
      $line->{'section'} = SECT_PMH;
    }
    # For digital signature, the user time should always be the time that signature
    # is requested, not the time to process the request.
    if ($line->{'nct'} eq NCT_DIG_SIG && $line->{'data'} !~ /${\SIG_PENDING}/) {
      foreach my $tmp_line (reverse @emr_lines) {
        if (
          $tmp_line->{'nct'}  eq NCT_DIG_SIG       &&
          $tmp_line->{'user'} eq $line->{'user'}   &&
          $tmp_line->{'data'} =~ /${\SIG_PENDING}/
        ) {
          $line->{'user_time'} = $tmp_line->{'user_time'};
          last;
        }
      }
    }

    ##we want to know which users made entries or inactivated entries
    $self->{ 'users' }{ $line->{ 'user' } }          = 1;
    $self->{ 'users' }{ $line->{ 'inactive_user' } } = 1;

    ##save distinct nct nums present in the chart
    $self->{ 'nct_nums' }{ $line->{ 'nct' } } = 1;

    unless ( $line->{ 'nct' } == NCT_INACTIVE ) {
      push @raw_lines, $self->change_to_emr_line($emr_line) if exists $self->{'keep_raw_lines'}; ##for compatability/signing, because many files still need the array of lines
      $line->{ 'line_number' } = ++$i;
      push @emr_lines, $line;
    }
  }
  $self->{ 'emr_lines' } = \@emr_lines;
  $self->{ 'raw_lines' } = \@raw_lines;

  ##Prescriptions, Current Medications, and Known Allergies need to indicate if there aren't any documented values.
  ##  Allergies takes care of that when the magic section is added, but we need the others to have their labels if
  ##  they do not have entries in the chart.
  foreach my $empty_section ( NCT_RX, NCT_MEDICATIONS ) {
    unless (
      exists $self->{ 'nct_nums' }{ $empty_section }  &&
      (
        ( $empty_section != NCT_MEDICATIONS ) ||
        @{ $self->get_active_emr_lines( IBEX::EMR::NCT_MEDICATIONS ) }
      )
    ) {
      $self->add_new_lines({
        'nct'         => $empty_section,
        'empty_label' => NO_DOCUMENTED->{ $empty_section },
        'section'     => $empty_section == NCT_RX ? SECT_RX : SECT_MEDICATIONS,
      });
      $self->{ 'nct_nums' }{ $empty_section } = 1;
    }
  }
  return 1;
}

## Method: _med_sort
##
## Purpose: sort the medications according to the sort key set and returns the data for the medication
##
## Parameters: An array of medications or medication notes
##
## Returns: The data entries, properly sorted, for the passed-in meds or med notes
sub _med_sort {
  return map { $_->{ 'data' } }
    sort     { $a->{ 'sort_key' } cmp $b->{ 'sort_key' } } @{$_[0]};
}

## Method: _read_next_line
##
## Purpose: internal routine used to read the next emr line
##
## Parameters: 0 (optional) - a flag indicating the emr line should be an active entry
##
## Returns: The next emr line (hash reference)
##
## Note: This routine uses the emr_index to keep track of which line is being read
sub _read_next_line {
  my $self   = shift;
  my $active = shift;

  $self->{ 'emr_index' }++;
  my $line = $self->get_line_by_index( $self->{ 'emr_index' } );

  ##If we only want active entries, make sure to check the status
  if ( $active ) {
    while ( $line && $line->{ 'status' } eq INACTIVE ) {
      $self->{ 'emr_index' }++
        ; ##we still need to increment the counter when skipping over inactive entries
      $line = $self->get_line_by_index( $self->{ 'emr_index' } );
    }
  }
  return $line;
}

## Method: _reorder_med_entries
##
## Purpose: Reorders the Medication Services and Medication Reconciliation
##          entries to be grouped by status, then alphabetically.  This routine
##          expects that if a chronological sort is not being performed, then
##          the first med entry encountered in emr_lines has already been moved
##          within the list to its proper position per Chart View sequence.
##          This position will be used to splice in all med entries once they
##          have been reordered properly.
##
## Parameters: 0 - (optional) sort type
##
## Returns: None
sub _reorder_med_entries {
  my ($self, $sort_type) = @_;

  my( %followup_entries, @meds, @cncl_meds, @notes, @emr_list, @rec_list,
      $first_med_svc, $first_med_rec );

  my $line_position = 0;
  foreach my $line ( @{ $self->{'emr_lines'} } ) {
    if ( $line->{'nct'} == NCT_MED_SVC ) {
      $first_med_svc = $line_position unless defined $first_med_svc;

      ##get the first losecs the entry references
      my $followupls = ( split /&/, $line->{'chart_xref'} )[0];

      # using a hash based on the 'losecs' will group the follow-ups/Cancel
      # after signing with the drug being given.  The hash entry content being
      # an array keeps the follow-ups in chronological order for the drug they
      # are linked to
      if ( $followupls =~ /\S/ ) {
        # the MED_SVC followups are always attached to the order they are
        # associated with
        push @{ $followup_entries{$followupls} }, $line;
        $line = undef;
      } elsif ( !$sort_type ) {
        my $line_info = { 'data' => $line, 'sort_key' => uc $line->{'part'} };
        if ( substr( $line->{'part'}, 0, 11 ) =~ /\(CANCELL?ED\)/ ) { #localization problem
          # unless chronological, the sort is alphabetical but placed at the
          # end of the section
          push @cncl_meds, $line_info;
        } else {
          # unless chronological, the sort is alphabetical by the drug name
          push @meds, $line_info;
        }
        $line = undef;
      }
    } elsif ( $line->{'nct'} == NCT_MED_REC && !$sort_type ) {
      $first_med_rec = $line_position unless defined $first_med_rec;

      # We want to group the medication reconciliation by the status given
      # (^m=).  If there is a med rec entry that doesn't have a status, have
      # those first, but still sorted
      my $sort_start;
      if ( $line->{'data'} =~ /\^m=([^&]+)/ ) {
        $sort_start = $1;
      }

      my $line_info = {
        'data'     => $line,
        'sort_key' => uc("$sort_start - $line->{'part'}")
      };

      if ( $line->{'table_xref'} ) {
        push @rec_list, $line_info;
      } else {
        push @notes, $line_info;
      }
      $line = undef;
    }
    $line_position++;
  }

  ##Add the data back to the list of entries, sorted first by the meds, then
  ##the canceled meds, then the notes.  The entries which link together (the
  ##many-to-one chart_xref-to-losecs) need to display
  if (!$sort_type) {
    my @med_svc = (_med_sort(\@meds), _med_sort(\@cncl_meds));
    my @med_rec = (_med_sort(\@rec_list), _med_sort(\@notes));

    if (defined $first_med_svc && defined $first_med_rec) {
      if ($first_med_svc > $first_med_rec) {
        splice( @{ $self->{'emr_lines'} }, $first_med_svc, 0, @med_svc );
        splice( @{ $self->{'emr_lines'} }, $first_med_rec, 0, @med_rec );
      } else {
        splice( @{ $self->{'emr_lines'} }, $first_med_rec, 0, @med_rec );
        splice( @{ $self->{'emr_lines'} }, $first_med_svc, 0, @med_svc );
      }
    } elsif (defined $first_med_svc) {
      splice( @{ $self->{'emr_lines'} }, $first_med_svc, 0, @med_svc );
    } elsif (defined $first_med_rec) {
      splice( @{ $self->{'emr_lines'} }, $first_med_rec, 0, @med_rec );
    }
  }

  $line_position = 0;
  my @lines = @{$self->{'emr_lines'}};
  foreach my $newline (@{$self->{'emr_lines'}}) {
    my $real_losecs = ( split /&/, $newline->{'losecs'} )[0];
    if ( exists $followup_entries{$real_losecs} && $newline->{'status'} ne INACTIVE() && $newline->{'nct'} == NCT_MED_SVC()) {
      splice( @lines, $line_position + 1, 0, @{$followup_entries{$real_losecs}});
      $line_position += @{$followup_entries{$real_losecs}};
      delete $followup_entries{$real_losecs};
    }
    $line_position++;
  }

  $self->{'emr_lines'} = [grep { defined } @lines];

  return;
}

##Error handling
##Scoping is done here to keep the variable holding the package error accessible only to the error routines
{
  our $last_error;

  ## Method: _add_error
  ##
  ## Purpose: Add an error to the object's list of errors and set the last error encountered
  ##
  ## Parameters: 0 - The error string
  ##
  ## Returns: None
  sub _add_error {
    my $self = shift if ref( $_[0] ) && $_[0]->isa( __PACKAGE__ );

    $last_error = shift;

    push @{ $self->{ 'errors' } }, $last_error if $self;
    return;
  }

  ## Method: get_errors
  ##
  ## Purpose: Get all of the errors the object currently has
  ##
  ## Parameters: None
  ##
  ## Returns: A reference to an array containing all the errors the object has
  sub get_errors {
    my $self = shift;
    return $self->{ 'errors' };
  }

  ## Method: get_last_error
  ##
  ## Purpose: Get the last error the package (or object) encountered
  ##
  ## Parameters: None
  ##
  ## Returns: If called with an object, returns the last error the object encountered.
  ##          Otherwise returns the last error the package encountered
  sub get_last_error {
    my $self = shift;
    return ref( $self )
      && $self->isa( __PACKAGE__ )
      ? $self->{ 'errors' }->[-1]
      : $last_error;
  }
}

1;
