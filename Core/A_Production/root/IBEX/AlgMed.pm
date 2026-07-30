use strict;

# Package: IBEX::AlgMed
#
# Purpose: The IBEX::AlgMed package provides a means for entering/charting
#          allergy information, charting allegy/current medication
#          information, allows interface programs to enter/chart multiple
#          allergies and current medications, and give a list of allergy
#          interactions for a patient.
#
# Methods: new
#          activate_inactivate_alg_med
#          add_provider
#          alg_lookup
#          algmed_file
#          build_list
#          build_list_str
#          build_option_list
#          chart_alg_med
#          clear_errors
#          confirm_NA_alg_med
#          convert_alg_info
#          display_interactions
#          drugd
#          edit_alg_med
#          enter_alg (DEPRECATED)
#          enter_alg_info
#          enter_hie_allergies
#          enter_hie_meds
#          get_acctnum
#          get_allergy_details
#          get_allergy_reaction_name
#          get_allergy_reaction_options
#          get_allergy_severity_name
#          get_allergy_severity_options
#          get_allergy_source_name
#          get_allergy_source_options
#          get_allergy_mnemonic
#          get_allergy_parent_mnemonic
#          get_allergy_info
#          get_errors
#          get_free_text_options
#          get_ibex
#          get_ibex_hst
#          get_last_error
#          get_medication_route_name
#          get_medication_route_options
#          get_medication_schedule_name
#          get_medication_schedule_options
#          get_medication_unit_name
#          get_medication_unit_options
#          get_medication_unit_print
#          get_medication_mnemonic
#          get_medication_info
#          get_medrec
#          get_obsolete_drugs
#          get_person
#          get_prescription_schedule_name
#          get_prescription_schedule_options
#          get_printed_drug_name
#          get_providers
#          get_quicklist_entries
#          get_reconciliation_name
#          get_reconciliation_options
#          get_site
#          get_status_description
#          most_recent_visit
#          process_obsolete_drugs
#          process_quicklist_entries
#          resolve_codes
#          update_ccd_info
#          update_queue_file
#          _add_error
#          _best_match
#          _build_chart_comment
#          _chart_info
#          _class_cat_check
#          _codeset_lookup
#          _convert_to_freetext
#          _default_values
#          _drugd_checklist
#          _enter_hie_info
#          _full_drug_name
#          _get_db
#          _get_db_and_org
#          _get_org
#          _is_mine
#          _name_brand_check
#          _set_ibex_hst
#          _set_interface_arguments
#          _set_medrecon_flag
#          _sort_statuses
#          _transaction_commit
#          _transaction_fail
#          _transaction_start
#          _update_alg_audit_table
#          _wipe_out_specific_drug_info
#
# Tests:   IBEX_AlgMed.t

*drugd               = *IBEX::AlgMed::drugd;
*enter_alg           = *IBEX::AlgMed::enter_alg;
*lib05_chart_alg_med = *IBEX::AlgMed::chart_alg_med;
*lib05_algmed_file   = *IBEX::AlgMed::algmed_file;

package IBEX::AlgMed;

use IBEX::AUTH;
use IBEX::DB;
use IBEX::Drug;
use IBEX::EMR::Line::DataSegment;
use IBEX::Escape;
use IBEX::OrgOptions;
use IBEX::Time;
use IBEX::DrugDB;

use constant {
  # Target constants
  # Processing for Allergies
  ALLERGIES => 'A',

  FREE_TEXT => 'ft',

  # Processing for Current Medications
  CURRENT_MEDICATIONS => 'M',
  CURRENT_MEDICATIONS_RXL => 'C',

  # Processing for normal Allergies/Medications
  ALLERGIES_MEDICATIONS => 'E',

  # Process the Allergies/Medications and Prescriptions
  ALLERGIES_MEDICATIONS_RX => 'P',

  # Special Reporting of Allergies/Medications where only Medication Services
  # orders that are given are returned.
  ALLERGIES_MEDICATIONS_GIVEN => 'R',

  # idx types
  ALLERGY_REACTION_TYPE      => 'LQ',
  ALLERGY_SEVERITY_TYPE      => 'LR',
  ALLERGY_SOURCE_TYPE        => 'LS',
  MEDICATION_ROUTE_TYPE      => 'AC',
  MEDICATION_SCHEDULE_TYPE   => 'BS',
  MEDICATION_UNIT_TYPE       => 'BE',
  PRESCRIPTION_SCHEDULE_TYPE => 'S',
  RECONCILIATION_STATUS_TYPE => 'RS',

  # Non-Medications
  NONMED_TEXT => "Does not require Reconciliation \nWill not trigger Free text notification",

  # Audit action details
  CONFIRMED_TEXT      => 'Added',
  EDITED_TEXT         => 'Edited',
  DELETED_TEXT        => 'Deleted',
  INACTIVATED_TEXT    => 'Removed',
  MEDREC_CHANGED_TEXT => 'Patient identifying information changed.',
  REJECTED_TEXT       => 'Marked N/A',

  # Audit table columns
  AUDIT_COLUMNS => [
    'num', 'ibex', 'usr', 'date', 'name', 'status', 'site', 'cmt', 'unit',
    'route', 'sched', 'dose', 'taken', 'recstat', 'recnotes', 'actionstatus',
    'reaction', 'severity', 'source', 'inactivation_reason', 'action_taken',
    'action_info', 'type',
  ],

  # multi-component entry
  MULTI_COMPONENT_PARENT => IBEX::OrgOptions::ENTERED_COMPONENT(),
  MULTI_COMPONENT_DRUG   => IBEX::OrgOptions::ENTERED_DRUG(),

  DATA_TEXT_TYPE => IBEX::EMR::Line::DataSegment::TYPE_TEXT(),
};

use constant {
  # Arguments that must be provided to the constructor
  REQUIRED_ARGUMENTS => [ 'ibex', 'site', 'drs', 'org' ],

  # Org table columns that specify code sharing sites for each of the
  # idx types used by this module
  CODESHARES => {
    MEDICATION_UNIT_TYPE()       => 'medunitcs',
    MEDICATION_ROUTE_TYPE()      => 'medroutecs',
    PRESCRIPTION_SCHEDULE_TYPE() => 'tidcs',
    MEDICATION_SCHEDULE_TYPE()   => 'medschdcs',
    RECONCILIATION_STATUS_TYPE() => 'site',
    ALLERGY_REACTION_TYPE()      => 'algreactioncs',
    ALLERGY_SEVERITY_TYPE()      => 'algseveritycs',
    ALLERGY_SOURCE_TYPE()        => 'algsourcecs',
  },

  # Map object attributes to idx types for backwards compatibility
  ATTRIBUTE_MAPPING => {
    'unit_name'     => MEDICATION_UNIT_TYPE(),
    'unit_print'    => MEDICATION_UNIT_TYPE(),
    'route_name'    => MEDICATION_ROUTE_TYPE(),
    'sched_name'    => PRESCRIPTION_SCHEDULE_TYPE(),
    'recon_name'    => RECONCILIATION_STATUS_TYPE(),
    'medschd_name'  => MEDICATION_SCHEDULE_TYPE(),
  },

  # Field names for pipe-delimited items of various types
  FIELDS => {
    ALLERGIES()           => ['reaction', 'severity', 'source'],
    CURRENT_MEDICATIONS() => ['dose', 'unit', 'route', 'sched'],
  },

  # Constructor targets that require additional processing
  ADDITIONAL_PROCESSING_TARGETS => join('',
    ALLERGIES_MEDICATIONS,
    ALLERGIES_MEDICATIONS_RX,
    ALLERGIES_MEDICATIONS_GIVEN,
  ),

  # Free text constants
  FREE_TEXT_OPTIONS_PER_ROW => 3,

  # Skip over the 4 user free text on the Allergy screen
  FREE_TEXT_OPTIONS_START => 5,

  EDITED => 'E',
  # Actionstatus values
  UNCONFIRMED => 'U',
  CONFIRMED   => 'C',
  REJECTED    => 'R',
  VIEWED      => 'V', # Only used for CCD operations

  # Data source options
  ERX_SOURCE        => 'e-Rx',
  EXTERNAL_SOURCE   => 'HIE',
  INTERFACE_SOURCE  => 'ADT',
  PULSECHECK_SOURCE => 'PC',
  EDPC_SOURCE       => 'ED PulseCheck',
  RX_SOURCE         => 'Pulsecheck Rx',

  # Values for the status field in the alg table
  ACTIVATE   => 'A',
  INACTIVATE => 'I',

  # Status values for HIE
  ACTIVE    => 'A',
  ABORTED   => 'B',
  CANCELLED => 'C',
  COMPLETED => 'D',
  HELD      => 'H',
  NEW       => 'N',
  INACTIVE  => 'I',
  SUSPENDED => 'S',

  # Various modes
  PREVIOUS_VISIT => 'pv',
  QUICK_LIST     => 'l',

  # Error constants
  ALGMED_NOT_FOUND             => 'ANF',
  DB_INSERT_FAILURE            => 'DIF',
  DB_UPDATE_FAILURE            => 'DUF',
  DUPLICATE_ALGMED_EXISTS      => 'DAE',
  CANNOT_ACCESS_CHART          => 'CAC',
  CANNOT_EDIT_ALG              => 'CEA',
  TRANSACTION_COMMIT_FAILURE   => 'TCF',
  TRANSACTION_ROLLBACK_FAILURE => 'TRF',
  TRANSACTION_START_FAILURE    => 'TSF',

  # Error messages
  DB_OPERATION_FAIL_MESSAGE     =>'Unable to process patient information.',
  CANNOT_ACCESS_CHART_MESSAGE   => 'Unable to process patient chart information.',
  INTERFACE_CANNOT_EDIT_MESSAGE => "Cannot edit specified allergy because a user has confirmed or edited it",
};

use constant {
  # List of all HIE statuses
  HIE_STATUSES => [
    ACTIVE,
    ABORTED,
    CANCELLED,
    COMPLETED,
    HELD,
    NEW,
    INACTIVE,
    SUSPENDED,
   ],

  # Descriptions of status/actionstatus flags.
  STATUS_DESCRIPTIONS => {
    ACTIVE()      => 'Active',
    ABORTED()     => 'Aborted',
    CANCELLED()   => 'Canceled', # Yes, 1 'l'. Keep it that way.
    COMPLETED()   => 'Completed',
    CONFIRMED()   => 'Confirmed',
    HELD()        => 'Held',
    NEW()         => 'New',
    INACTIVE()    => 'Inactive',
    REJECTED()    => 'Rejected',
    SUSPENDED()   => 'Suspended',
    UNCONFIRMED() => 'Unconfirmed',
    VIEWED()      => 'Viewed',
  },
};

# List of fields that can be edited by a user
use constant EDITABLE_FIELDS => [
  @{FIELDS()->{ALLERGIES()}},
  @{FIELDS()->{CURRENT_MEDICATIONS()}},
  'taken', 'cmt',
];

# Hashes for caching information
our (
  %drug_class,        %cat_class,             %class_info,
  %mult_info,         %component_info,        %codesets,
  %drug_brand_dname,  %drug_brand_denorm,
  %drug_multum_alr,   %org_cache,             %drug_components,           %component_count,
  %drug_picklist,     %drug_to_load,
  %drug_info_by_ndc,  %drug_info_by_rxcui,    %drug_info_by_alg_id, %drug_info_by_drug,
) = ();

# Error storage
our @_errors = ();

# Method:  new
#
# Purpose: Object constructor
#
# Params:  0: Reference object
#
# Returns: New IBEX::AlgMed object
sub new {
  my $class = shift;
  my %args  = (ref($_[0]) eq ref {}) ? %{ $_[0] } : @_;
  my $self  = bless \%args, ref($class) || $class;

  # Output the drug DB not available message
  if ($args{'rx_hold_check'} || $args{'rx_hold_check_only'}) {
    my $hold_file = $args{'org'}->{'root'} . 'temp' . $IBEX::DIR . 'rxhold';
    if (-e $hold_file && $args{'target'} ne ALLERGIES_MEDICATIONS_GIVEN) {
      open my $HOLDF, '<', $hold_file;
      my $HOLDDATE = <$HOLDF>;
      close $HOLDF;

      require 'lib14.ibx';
      IBEX::HEADER::editcheck($args{'drs'}, $args{'org'}, 1,
        ['The drug database is not available due to a database update.',
         'The process was started ' . $HOLDDATE .
         ' and can take up to an hour or more.',

         'Please wait.',
         '<IMG CLASS="icon" SRC="rmi/images/wait.gif">',
        ]
      );
    }
    return $self if ($args{'rx_hold_check_only'});
  }

  my @required;
  foreach (@{ REQUIRED_ARGUMENTS() }) {
    push(@required, $_) unless $self->{$_};
  }
  if (@required) {
    die "Required Argument(s) " . join(', ', map { "'$_'" } @required) . " not specified\n";
  }

  unless ($self->{'db'}) {
    $self->{'db'} = IBEX::DB->allocate(undef, 'ibex');
  }

  my $drugdb = $self->{'drugdb'} = IBEX::DrugDB->new($args{'org'}, $self->{'db'});

  _codeset_lookup(undef, $self, undef, $args{'site'}, $self->{'db'});

  if ($args{'target'} eq CURRENT_MEDICATIONS || $args{'target'} eq ALLERGIES) {
    $self->process_quicklist_entries() if ($args{'mode'} eq QUICK_LIST);

    # Set the historical ibex number for the patient
    $self->_set_ibex_hst();
  }

  # The 'target' value determines how certain portions of the code are
  # processed.  If there is no target or the target is ALLERGIES, do nothing
  # more.
  if (index(ADDITIONAL_PROCESSING_TARGETS, $args{'target'}) == -1) {
    return $self;
  }

  my $reactions = $drugdb->check_reactions($self, \%args);

  # Store the information for the allergies / medications as object entities
  $self->{'allergy_info'}      = $reactions->{'allergy_info'};
  $self->{'ft_allergy_info'}   = $reactions->{'ft_allergy_info'};
  $self->{'curr_meds_info'}    = $reactions->{'curr_meds_info'};
  $self->{'ft_curr_meds_info'} = $reactions->{'ft_curr_meds_info'};
  $self->{'med_svc_info'}      = $reactions->{'med_svc_info'};
  $self->{'dnum2name'}         = $reactions->{'dnum2name'};
  $self->{'dname2num'}         = $reactions->{'dname2num'};

  # Information about drug warnings and interaction triggers for the medications
  $self->{'algreact'} = $reactions->{'allergies'};#\%ALGREACT;
  $self->{'algreact_req'} = $reactions->{'allergies_req'};#\%ALGREACT_REQ;
  $self->{'algreact_chg'} = $reactions->{'allergies_chg'};#\%ALGREACT_CHG;
  $self->{'rtrigger'} = $reactions->{'interactions'};# \%RTRIGGER;
  $self->{'rtrigger_req'} = $reactions->{'interactions_req'};# \%RTRIGGER_REQ;
  $self->{'rtrigger_chg'} = $reactions->{'interactions_chg'};# \%RTRIGGER_CHG;
  $self->{'otrigger'} = $reactions->{'combo_interactions'};# \%OTRIGGER;
  $self->{'otrigger_req'} = $reactions->{'combo_interactions_req'};# \%OTRIGGER_REQ;
  $self->{'otrigger_chg'} = $reactions->{'combo_interactions_chg'};# \%OTRIGGER_CHG;

  return $self;
}

# Method:  activate_inactivate_alg_med
#
# Purpose: Inactivates or activates an allergy or current meds and logs the action to the audit method
#
# Params:  0: Arguments hash/hash ref
#             'num'        - num value of the alg table
#             'db'         - database handle
#             'ibex'       - ibex number
#             'site'       - site id
#             'org'        - reference to the org table
#             'type'       - type allergy or current med
#             'new_status' - flag to activate 'A' or to inactivate 'I'
#             'user'       - user id
#             'addchart'   - reference to the list of entries to be added
#             'inactchart' - reference to the list of entries to be inactivated
#             'delete'     - If set, deletes the alg entry after writing chart information
#             'drug'       - alg.drug value
#             'name'       - alg.name value
#             'reason'     - reason for activating or inactivating (OPTIONAL)
#             'medrec'     - medical record number (OPTIONAL used by interface)
#
# Returns: None
sub activate_inactivate_alg_med {
  my $self = shift if _is_mine( $_[0] );
  my %args = ( ref( $_[0] ) eq ref {} ) ? %{ $_[0] } : @_;

  @args{'db', 'org'} = _get_db_and_org(@args{'site', 'db', 'org'});

  my $datechg = IBEX::Time::timestamp_no_seconds();
  my $sysdate = IBEX::Time::timestamp();

  my $state = $args{'new_status'} eq INACTIVATE ? INACTIVATED_TEXT : 'Restored';

  $args{'status'} = INACTIVE if ($args{'new_status'} eq ACTIVATE);

  unless(exists $args{'addchart'} && ref $args{'addchart'} eq ref []) {
    $args{'addchart'} = [];
  }

  unless(exists $args{'inactchart'} && ref $args{'inactchart'} eq ref []) {
    $args{'inactchart'} = [];
  }
  if ($args{'provider'} ne PULSECHECK_SOURCE && $args{'provider'} ne EDPC_SOURCE && $args{'provider'} ne RX_SOURCE && $args{'provider'} ne ERX_SOURCE) {
    _set_interface_arguments(\%args);
  }
  return _transaction_fail(1, \%args) unless _transaction_start(\%args);

  my $sql = "SELECT * FROM alg WHERE num=? AND site=?";
  my @params = ($args{'num'}, $args{'site'});
  my $res = $args{'db'}->select_row( $sql, @params );

  if (!$res->{'num'}) {
    my $action = ($args{'new_status'} eq ACTIVATE) ? 'activate' : 'inactivate';
    my $type = ($args{'type'} eq ALLERGIES) ? 'allergy' : 'current medication';
    _add_error(ALGMED_NOT_FOUND, "Cannot find specified $type to $action", $sql, \@params);
    _transaction_fail(2, \%args);
    return 0;
  }
  if (($res->{'usr'} || $res->{'usrchg'}) && !$args{'user'}) {
    _add_error(CANNOT_EDIT_ALG, INTERFACE_CANNOT_EDIT_MESSAGE, $sql, \@params);
    _transaction_fail(3, \%args);
    return 0;
  }

  # This logic applies to activations and inactivations.
  $args{'previous_values'} = $res;
  $args{'drug'} = $res->{'drug'};

  # attach the org->opts for Current Meds doseform / strength print control optiont
  $res->{'org_opts'} = IBEX::OrgOptions->new($args{'org'}{'opts'});

  # Changes to unconfirmed allergies should not change the chart.
  if ($res->{'actionstatus'} ne UNCONFIRMED || ($args{'type'} ne ALLERGIES && $args{'new_status'} eq INACTIVATE)) {
    push @{ $args{'inactchart'} }, _chart_info($args{'type'}, $args{'num'}, $args{'site'}, $args{'db'}, $res);
  }

  if ( exists $res->{'name'} && $res->{'actionstatus'} ne UNCONFIRMED && ( $args{'type'} eq ALLERGIES || $args{'new_status'} eq ACTIVATE ) ) {
    if ( $args{'type'} eq CURRENT_MEDICATIONS ) {
			$res->{'name'} = get_printed_drug_name($res);
      push @{ $args{'addchart'} }, _chart_info($args{'type'}, $args{'num'}, $args{'site'}, $args{'db'}, $res);
    }
    else {
      my %info;
      $info{'num'}         = $res->{'num'};
      $info{'name'}        = $res->{'name'};
      $info{'alt_name'}    = $res->{'alt_name'};
      $info{'parent_name'} = $res->{'parent_name'};
      $info{'reason'}      = $args{'reason'};
      $info{'cmt'}         = $state;
      if ( $args{'new_status'} eq ACTIVATE ) {
        $info{'reaction'} = $res->{'reaction'};
        $info{'severity'} = $res->{'severity'};
        $info{'source'}   = $res->{'source'};
        $info{'original_cmt'} = _build_chart_comment($res);
      }
      $info{'org_opts'} = $res->{'org_opts'};
      push @{ $args{'addchart'} }, _chart_info($args{'type'}, $args{'num'}, $args{'site'}, $args{'db'}, \%info);
    }
  }

  if ( $args{'delete'} ) {
    $args{'db'}->execute( "DELETE FROM alg WHERE num=?", $args{'num'} );
  } else {
    my $update = "UPDATE alg SET status = ?, usrchg = ?, datechg = ?, inactivation_reason = ?, recstat = ? WHERE num = ?";
    $args{'db'}->execute( $update, $args{'new_status'}, $args{'user'}, $datechg, $args{'reason'}, '', $args{'num'} );
  }

  # Set med recon flag as necessary
  _set_medrecon_flag(\%args);

  ## Log alg to alg_audit if allergy only
  if ( $args{'type'} eq ALLERGIES ) {
    $args{'action_taken'} = $args{'delete'} ? DELETED_TEXT : $state;
    return _transaction_fail(4, \%args) unless _update_alg_audit_table(\%args);
  }

  $args{'comment_first'} = ($args{'type'} eq ALLERGIES);
  my $success = IBEX::AlgMed::chart_alg_med(
    @args{'db','ibex','site','org'}, $sysdate,
    @args{'user','type','addchart','inactchart'}, \%args,
  );

  return $success ? _transaction_commit(\%args) : 0;
}

# Method:  add_provider
#
# Purpose: Store a provider id number associated with this record
#
# Params:  0: Provider id number (drs.num)
#
# Returns: None
sub add_provider {
  my ($self, $provider_num) = @_;

  $self->{'providers'}->{$provider_num} = 1;

  return;
}

# Method:  alg_lookup
#
# Purpose: Find the alg.num value for a particular active allergy/current med
#          on a patient, based on the alg.drug and alg.name values
#
# Params:  0: Arguments hash ref
#             'db'     - database handle
#             'ibex'   - ibex number
#             'site'   - site id
#             'type'   - type allergy or current med
#             'drug'   - alg.drug value
#             'name'   - alg.name value
#             'status' - alg.status value (optional)
#
# Returns: alg entries as hash references with alg.num and alg.status
sub alg_lookup {
  my $args = shift;

  my $field = $args->{'type'} eq CURRENT_MEDICATIONS
		? ( $args->{'form_id'} ? 'form_id' : '' )
		: ( $args->{'class'} ? 'class' : ( $args->{'cat'} ? 'cat' : ( $args->{'alg_drug_id'} ?  'alg_drug_id' : '' ) ) );

  return unless exists $args->{$field} && $args->{'name'} =~ /\S/;

  my @params = @{$args}{'ibex', 'type', 'site', 'name'};
  my $sql = "SELECT num,status FROM alg WHERE ibex=? AND type=? AND site=? AND name=?";
  if ($args->{'status'} eq ACTIVE || $args->{'status'} eq INACTIVE) {
    push(@params, $args->{'status'});
    $sql .= ' AND status=?';
  }
  if (!$args->{$field}) {
    $sql .= " AND $field IN('0', ' ', '')";
  } else {
    $sql .= " AND $field=?";
    push(@params, $args->{$field});
  }

  # Entries with 'from_adt' are flat file pre-Triage allergies. They must
  # match against an entry with the specified actionstatus for an edit to
  # be performed.
  if ($args->{'from_adt'} && $args->{'actionstatus'} =~ /\S/) {
    $sql .= ' AND actionstatus=?';
    push(@params, $args->{'actionstatus'});
  }

  # If being called by an interface, force return of something
  # that the interface can act upon.
  if ($args->{'from_adt'} || !$IBEX::AUTH::USER) {
    $sql .= ' AND usr=? AND usrchg=?';
    push(@params, 0, 0);
    if ($args->{'type'} eq ALLERGIES) {
      $sql .= ' AND previous_visit_num IS NULL';

      # Include parent information.
      # When sending parent information, the code will be
      # either in parent_id (native drugs) or parent_rxcui (RxNorm).
      # The default value will be sent if no value is defined
      if ( $args->{'parent_id'} ) {
       push(@params, $args->{'parent_id'});
        $sql .= ' AND parent_id=?';
      } else {
        $sql .= " AND (parent_id is null or parent_id = '')";
      }
      if ( $args->{'parent_rxcui'} ) {
        push(@params, $args->{'parent_rxcui'});
        $sql .= ' AND parent_rxcui=?';
      } else {
        $sql .= " AND (parent_rxcui is null or parent_rxcui = '0')";
      }
    }
  }

  my @entries;
  while(my $res = $args->{'db'}->select_rows($sql, @params)) {
    push(@entries, $res);
  }

  return wantarray ? @entries : $entries[0];
}

# Method:  algmed_file
#
# Purpose: Provides a method for interface programs to enter/chart multiple
#          allergy/current medications.  This is directly called by Sites
#          programs as well as Core.
#
# Params:  0: database handle
#          1: date
#          2: site id
#          3: account number
#          4: ibex number
#          5: reference to a hash of org table information
#
# Returns: None
sub algmed_file {
  my ($db, $date, $SITE, $ACCTNUM, $IBEX, $org) = @_;

  my $allergy_file_path = $org->{'root'} . 'link' . $IBEX::DIR . 'alg' . $IBEX::DIR;
  my $us_file           = $allergy_file_path . $SITE . '_' . $ACCTNUM . '.txt';
  my $no_us_file        = $allergy_file_path . $SITE . $ACCTNUM . '.txt';

  my $allergy_file = -e $us_file ? $us_file : -e $no_us_file ? $no_us_file : '';
  return unless $allergy_file;

  my @algmed_info;
  if (open(my $alg, '<', $allergy_file)) {
    @algmed_info = <$alg>;
    chomp @algmed_info;
    close($alg);
    unlink($allergy_file);
  }

  # Allergies and meds entered through this routine are written to the chart if
  # auto-confirming ADT entries, regardless of the user number passed in.
  # This overrides the logic in enter_alg_info, where this setting is only
  # examined if the user is 0.
  ( $db, $org ) = _get_db_and_org( $SITE, $db, $org );
  my %write_to_chart = (
    ALLERGIES()           => $org->{'org_opts'}->get_option(IBEX::OrgOptions::ADT_CONFIRMED_HX_ALG()),
    CURRENT_MEDICATIONS() => $org->{'org_opts'}->get_option(IBEX::OrgOptions::AUTO_CONFIRM_EXT_CM()),
  );

  # Allergies/meds entered through this routine are always attributed
  # to user number 0!
  my $user = 0;
  foreach(@algmed_info) {
    my %info;
    my @parts = split(/\|/, $_);
    $info{'type'} = shift @parts;

    if ($info{'type'} eq ALLERGIES) {
    	@info{'class', 'cat', 'drug', 'name', 'temp', 'cmt',
          @{FIELDS()->{$info{'type'}}},
          'taken', 'received_id', 'status', 'vendor',
          'vendor_oid', 'rxcui', 'ndc', 'form_id', 'alg_drug_id', 'entered_name', 'entered_drug_id',
          'med_name', 'med_drug_id', 'alt_name',
          'parent_name', 'parent_id', 'parent_vendor', 'parent_rxcui', 'entered_parent_name', 'entered_parent_id',
          'mnemonic', 'parent_mnemonic'
        } = @parts;
    } elsif ($info{'type'} eq CURRENT_MEDICATIONS) {
      @info{'class', 'cat', 'drug', 'name', 'temp', 'cmt',
          @{FIELDS()->{$info{'type'}}},
          'taken', 'received_id', 'status', 'vendor',
          'vendor_oid', 'rxcui', 'ndc', 'form_id', 'alg_drug_id', 'entered_name', 'entered_drug_id',
          'mnemonic'
        } = @parts;
    }
    $info{'entered_drug_id'} = $info{'received_id'} unless $info{'entered_drug_id'};

    # Set actionstatus here so that edit routine knows to match provided
    # actionstatus to that of an existing entry, if found. Otherwise the
    # new entry will be added.
    my $chart_write = $write_to_chart{$info{'type'}};
    $info{'write_to_chart'} = $chart_write;
    $info{'taken'}          = '' if $chart_write;
    $info{'actionstatus'}   = ($chart_write eq IBEX::OrgOptions::YES()) ? CONFIRMED : UNCONFIRMED;
    $info{'from_adt'}       = 1;

    unless(IBEX::AlgMed::edit_alg_med($info{'type'}, $IBEX, $SITE, $user, \%info, $org, $db)) {
      IBEX::AlgMed::enter_alg_info($info{'type'}, $IBEX, $SITE, $user, \%info, $org, $db);
    }
  }

  return;
}

# Method:  build_list
#
# Purpose: This routine is used to create an array of hash information that can
#          be used in a <tmpl_loop var_name>.  Each hash in the array contains
#          the option 'id', 'displayed name' and if appropriate, the item
#          'selected' set to 1.
#
# Params:  0: The name of the option list to build (unit_options,
#             route_options, sched_options or recon_options)
#          1: A value that is used to determine if the option is to be marked
#             as 'selected'
#          2: An optional parameter to be displayed as the first options 'name'
#             with no 'id'
#
# Returns: Reference to list
sub build_list {
  my ($self, $list_sel, $opt_sel, $list_head) = @_;

  my @LIST;
  push(@LIST, $list_head) if ($list_head);
  foreach (@{ $self->{$list_sel} }) {
    my %info = %{$_};
    if ($info{'id'} eq $opt_sel || lc $info{'name'} eq lc $opt_sel) {
      $info{'selected'} = 1;
    }
    push @LIST, \%info;
  }

  return \@LIST;
}

# Method:  build_list_str
#
# Purpose: This routine is used to create an string of <select> option valuaes
#
# Params:  0: The name of the option list to build (unit_options,
#             route_options, sched_options or recon_options) OR a reference to
#             a list of option hashrefs
#          1: A value that is used to determine if the option is to be marked
#             as 'selected'
#          2: An optional parameter to be displayed as the first options 'name'
#             with no 'id'
#
# Returns: Options list string
sub build_list_str {
  my ($self, $list_sel, $opt_sel, $list_head) = @_;

  my @list;
  if ($list_head =~ /\S/) {
    push(@list, '<option value="' . IBEX::Escape::html_escape($list_head->{'id'}) . '">' . IBEX::Escape::html_escape($list_head->{'name'}) . "</option>");
  }
  my $info_list = (ref $list_sel eq ref []) ? $list_sel : $self->{$list_sel};
  foreach my $info (@{$info_list}) {
    my $selected = ($info->{'id'} eq $opt_sel || lc $info->{'name'} eq lc $opt_sel) ? ' selected' : '';
    push(@list, '<option value="' . IBEX::Escape::html_escape($info->{'id'}) . '"' . $selected . '>' . IBEX::Escape::html_escape($info->{'name'}) . '</option>');
  }

  return join("\n", @list);
}

# Method:  build_option_list
#
# Purpose: Build a string that represents an array of hashes in JavaScript,
#          to be used for the unit, route, schedule, reaction, severity,
#          and source drop downs.
#
# Params:  0: Reference to a list of hash references
#          1: Optional flag to include a blank option
#          2: Optional hashref (name => value, id => value) for a first option
#
# Returns: Generated string
sub build_option_list {
  my $self = shift if _is_mine($_[0]);
  my $list = shift;
  my $include_blank = shift;
  my $first_opt = shift;

  my @items;
  if (ref $first_opt eq ref {}) {
    push(@items, '{"name":"' .
      IBEX::Escape::js_escape($first_opt->{'name'}) . '","id":"' .
      IBEX::Escape::js_escape($first_opt->{'id'}) . '"}',
    );
  }
  if ($include_blank) {
    push(@items, '{"name":"","id":""}');
  }
  foreach(@{$list}) {
    my $name = IBEX::Escape::js_escape($_->{'name'});
    my $id = IBEX::Escape::js_escape($_->{'id'});
    push(@items, '{"name":"' . $name . '","id":"' . $id . '"}');
  }

  return join(',', @items);
}

# Method:  chart_alg_med
#
# Purpose: Provides a method for charting allergy/current medication
#          information for core and interface programs.  The $add/
#          $inact parameters are array pointers to the list of entries to be
#          added/inactivated. The content contains the alg entry table 'num',
#          'name' and 'cmt' values for checking/storing.
#
# Params:  0: database handle
#          1: ibex number
#          2: site id
#          3: reference to the org table
#          4: date
#          5: user id
#          6: type allergy or current med
#          7: reference to the list of entries to be added
#          8: reference to the list of entries to be inactivated
#          9: reference to a hash of additional parameters
#             - comment_first: If set, writes the comment as the first part
#               of the chart line instead of the last.  Currently only
#               supported for allergy entries.
#
# Returns: Boolean for success/failure
sub chart_alg_med {
  my ($db, $ibex, $site, $org, $sysdate, $user, $type, $add, $inact, $args) = @_;

  require IBEX::EMR;
  my ($nct_num, $section);
  if ($type eq CURRENT_MEDICATIONS) {
    $nct_num = IBEX::EMR::NCT_MEDICATIONS();
    $section = 'CURRENT MEDICATIONS';
  } elsif ($type eq ALLERGIES) {
    $nct_num = IBEX::EMR::NCT_ALLERGY();
    $section = 'ALLERGY';
  } else {
    return;
  }

  $inact ||= [];
  $add ||= [];

  $args = {} unless (ref $args eq ref {});
  @{$args}{'for_chart','db','ibex','site','org','user'} = (1, $db, $ibex, $site, $org, $user);

  # This routine can be called by other routines or directly.  If another
  # routine called it, 'start_trans' is provided as part of $args (assuming a
  # transaction has been started.)  If a transaction has not been started, this
  # routine will start and commit its own transaction.
  my $start_trans;
  unless($args->{'start_trans'}) {
    $start_trans = 1;
    return _transaction_fail(5, $args) unless _transaction_start($args);
  }

  # When the add and inact lists are the same and both have content, we're
  # doing an information edit.  When this is set, do not write any Allergy
  # $add content to the chart unless its counterpart in $inact can be found
  # in the chart.
  my $editing = ($add eq $inact && @{$add} && @{$inact});

  my %inactivations;

  if (ref $inact eq ref [] && @{$inact}) {
    my @inactive;
    foreach(@{$inact}) {
      my ($num, $dname, $cmt, $data);
      if (ref $_ eq ref {}) {
        ($num, $dname, $cmt) = @{$_}{'num','name','cmt'};
        $data = $_;
      } else {
        ($num, $dname, $cmt) = split /\|/, $_, 3;
        $data = {'num' => $num, 'name' => $dname, 'cmt' => $cmt};
      }
      $dname = _full_drug_name($dname, $data);
      $inactivations{$num}->{'count'}++;
    }

    my $EMR = $args->{'emr'};
    foreach(@{$EMR->get_active_emr_lines($nct_num)}) {
      my $key = $_->{'table_xref'};
      if(exists $inactivations{$key}) {
        push @inactive, $_->{'line_number'};
        $inactivations{$key}->{'in_chart'} = 1;
      }
    }

    $EMR->inactive(@inactive) if (@inactive);
  }

  if (ref $add eq ref [] && @{$add}) {
    my ($non_human_msg, @new_lines);

    # User is 0, probably an interface.
    if ($user == 0) {

      # Did not get a user, but there is a user logged in - this is an action
      # being taken by the system, probably because of a medical record number
      # change that triggered confirmed addition/removal of HX allergies
      $non_human_msg = 'by ' . ($IBEX::AUTH::USER && ($user ne $IBEX::AUTH::USER) ? 'System' : 'Interface');
    }

    if ($type eq CURRENT_MEDICATIONS) {
      foreach(@{$add}) {

        my (%info, @data);
        if ( ref $_ eq  ref {} ) {
          %info = %{$_};
        } else {
          @info{'num', 'name', 'cmt', 'dose', 'route', 'sched', 'taken', 'status'} = split /\|/, $_;
        }

        $info{'dose'} =~ s/\s+$//;
        $info{'status'} = '' unless $info{'status'} eq INACTIVE;

        # Note: Dose actually contains dose and unit
        # chart_escape should not be needed here, since that is handled in DataSegment production
        push(@data, $info{'dose'}) if $info{'dose'} =~ /\S/;
        push(@data, $info{'route'}) if $info{'route'} =~ /\S/;
        push(@data, $info{'sched'}) if $info{'sched'} =~ /\S/;
        if (@data) {
          $data[-1] .= '.';
        } else {
          push(@data, 'Unknown.') if ($args->{'drug'} ne FREE_TEXT);
        }

       	# Patient Dose label should display only if any one/all of dose/unit/route/schedule are entered for a med
        my $data = '<LF><B>Patient Dose: </B>' . join(' ', @data) if(@data);
        @data = ();
        $info{'taken'} =~ s/\.+$//;
        push(@data, 'Last Taken: ' . $info{'taken'} . '.') if $info{'taken'} =~ /\S/;
        $info{'cmt'} =~ s/\.+$//;
        push(@data, $info{'cmt'} . '.') if $info{'cmt'} =~ /\S/;

        $data .= join(' ', @data) if(@data);
        $data =~ tr/ / /s;
        $data =~ s/^\s+//;
        $data =~ s/\s+$//;

        my @data_segments;
        if ($data =~ /\S/) {
          push @data_segments, IBEX::EMR::Line::DataSegment->new({'chart_writer' => DATA_TEXT_TYPE,
                                                                  'value' => $data});
        }

        if ($non_human_msg =~ /\S/) {
          push @data_segments, IBEX::EMR::Line::DataSegment->new({'chart_writer' => DATA_TEXT_TYPE,
                                                                  'value' => $non_human_msg});
        }

        require IBEX::EMR::Line;
        # 'part' does not need to be chart_escaped here, as Line->get_text will do that
        push @new_lines, IBEX::EMR::Line->new({'sys_time'   => $sysdate,
                                               'user'       => $user,
                                               'status'     => $info{'status'},
                                               'table_xref' => $info{'num'},
                                               'nct'        => $nct_num,
                                               'section'    => $section,
                                               'part'       => $info{'name'} . ( $info{'alt_name'} =~ /\S/ ? " ($info{'alt_name'})" : '' ),
                                               'data'       => \@data_segments,
                                              });
      }

    } else { # ALLERGIES
      foreach(@{$add}) {
        my %info;
        if ( ref $_ eq ref {} ) {
          %info = %{$_};
        } else {
          @info{'num', 'name', 'cmt', @{FIELDS()->{$type}}, 'status', 'reason', 'original_cmt'} = split /\|/, $_;
        }
        $info{'status'} = '' unless $info{'status'} eq INACTIVE;

        my $name = _full_drug_name($info{'name'}, \%info);
        if ($editing && !$inactivations{$info{'num'}}->{'in_chart'}) {
          next;
        }

        my @extra;
        push @extra, IBEX::EMR::Line::DataSegment->new({'chart_writer' => DATA_TEXT_TYPE,
                                                        'value'        => $non_human_msg}) if $non_human_msg;
        push @extra, IBEX::EMR::Line::DataSegment->new({'chart_writer' => DATA_TEXT_TYPE() . 'Reason for inactivation:',
                                                        'value' => $info{'reason'}}) if $info{'reason'};
        # When an allergy is restored, the comment is sent as two parts.  The
        # first part, handled above, is for the "Restored/Removed" value.  The
        # second part, handled below, is the comment that is currently
        # associated with the allergy.  This is done so that a restored allergy
        # can still display the original "reaction, severity, source, comment"
        # formatted line.
        push @extra, IBEX::EMR::Line::DataSegment->new({'chart_writer' => DATA_TEXT_TYPE() . '-',
                                                        'value'        => $info{'original_cmt'}}) if $info{'original_cmt'} =~ /\S/;

        my @data_segments = ( get_allergy_details(\%info, $args), @extra );
        my $last_value;
        if (@data_segments) {
          $last_value = $data_segments[-1]->value();
          $last_value =~ s/\.$//;
          $data_segments[-1]->value($last_value);
        }

        require IBEX::EMR::Line;
        push @new_lines, IBEX::EMR::Line->new({'sys_time'   => $sysdate,
                                               'user'       => $user,
                                               'status'     => $info{'status'},
                                               'table_xref' => $info{'num'},
                                               'nct'        => $nct_num,
                                               'section'    => $section,
                                               'part'       => $name,
                                               (@data_segments ? ('data'       => \@data_segments) : ()),
                                              });
      }
    }

    # emr is put into $args by the _transaction_start routine.  It points to a
    # valid IBEX::EMR object, otherwise _transaction_start returned failure.
    if (@new_lines) {
      $args->{'emr'}->write_lines(@new_lines);
    }
  }

  # If this routine started its own transaction, return the result of
  # committing the transaction.  If not, return success - the calling routine
  # will commit the transaction later.
  return $start_trans ? _transaction_commit($args) : 1;
}

# Method:  clear_errors
#
# Purpose: Clear the list of errors encountered
#
# Params:  None
#
# Returns: None
sub clear_errors {
  my $self = shift if _is_mine($_[0]);

  @_errors = ();

  return;
}

# Method:  confirm_NA_alg_med
#
# Purpose: Updates the actionstatus to either 'R' for N/A or 'C' for confirmed
#
# Params:  0: Arguments hash/hash ref
#             'hie_num'     - hie_alg.num or hie_meds.num value
#             'num'         - alg.num value
#             'new_status'  - new value for actionstatus
#             'provider'    - source PulseCheck or HIE
#             'type'        - type allergy or current med
#             'hie_table'   - hie table name hie_alg or hie_meds
#             'patient'     - ibex number or person if working with HIE
#             'screen'      - 'pv' if coming from previous visit tab
#             'db'          - database handle
#             'site'        - site id
#             'org'         - reference to org table
#             'user'        - user id
#             'ibex'        - ibex number
#
# Returns: None
sub confirm_NA_alg_med {
  my $self = shift if _is_mine( $_[0] );
  my %args = ( ref( $_[0] ) eq ref {} ) ? %{ $_[0] } : @_;

  if (($args{'provider'} eq EXTERNAL_SOURCE && !$args{'hie_num'}) ||
      ($args{'provider'} ne EXTERNAL_SOURCE && !$args{'num'})) {
    my $action = ($args{'new_status'} eq REJECTED) ? 'reject' : 'confirm';
    my $type = ($args{'type'} eq ALLERGIES) ? 'allergy' : 'current medication';
    _add_error(ALGMED_NOT_FOUND, "Cannot find specified $type to $action", undef, []);
    return 0;
  }

  return _transaction_fail(6, \%args) unless _transaction_start(\%args);

  my $db = $args{'db'};
  my $sysdate = IBEX::Time::timestamp();
  my $trxdate = substr($sysdate, 0, 12);
  if ( $args{'new_status'} eq REJECTED ) {
    $args{'action_taken'} = REJECTED_TEXT;
    my $entry_num = $args{'num'} =~ /\S/ ? $args{'num'} : $args{'hie_num'};
    my $info;
    if ($args{'provider'} ne EXTERNAL_SOURCE) {
      $db->execute('UPDATE alg SET actionstatus=? WHERE num=?', @args{'new_status','num'});
      $args{'previous_visit'} = 1;
      $info = $db->select_row('SELECT * FROM alg WHERE num=?', $args{'num'});
    } else {
      $db->execute("UPDATE $args{'hie_table'} SET actionstatus=?  WHERE num=?", REJECTED, $args{'hie_num'});
      my $sql;
      if ( $args{'type'} eq CURRENT_MEDICATIONS ) {
        $sql = 'SELECT name, comment AS cmt, dose, route, sched FROM hie_meds WHERE person=? AND num=?';
      } else {
        $sql = 'SELECT name, comment AS cmt, sensitive AS reaction, severity, source FROM hie_alg WHERE person=? AND num=?';
      }
      $info = $db->select_row($sql, @args{'patient','hie_num'});
    }

    # attach the org->opts for Current Meds doseform / strength print control optiont
    $info->{'org_opts'} = IBEX::OrgOptions->new($args{'opts'});

    # Write to the chart for N/A entries
    my $chart_info = _chart_info($args{'type'}, $entry_num, $args{'site'}, $db, $info, 1);
    $chart_info->{'status'} = INACTIVE;
    my @adds = ($chart_info);
    IBEX::AlgMed::chart_alg_med(@args{'db','ibex','site','org'}, $sysdate, @args{'user','type'}, \@adds, undef, \%args);

  } elsif ( $args{'new_status'} eq CONFIRMED ) {
    if ( $args{'provider'} eq EXTERNAL_SOURCE ) {
      $db->execute("UPDATE $args{'hie_table'} SET actionstatus=? WHERE num=?", CONFIRMED, $args{'hie_num'});
      $args{'provider'} = EXTERNAL_SOURCE;
    }
    if ( $args{'screen'} eq PREVIOUS_VISIT ) {
      my $source = $db->select_row('SELECT * FROM alg WHERE num=?', $args{'num'});

      $args{'previous_visit'} = $source->{'previous_visit_num'};
      if ($source->{'ibex'} eq $args{'ibex'}) {
        my %updates = ('actionstatus' => $args{'new_status'});
        if ($source->{'dateadd'} ne $trxdate || $source->{'usr'} != $IBEX::AUTH::USER) {
          $updates{'usrchg'} = $IBEX::AUTH::USER;
          $updates{'datechg'} = $trxdate;
        }
        $updates{'provider'} = $args{'provider'} if $args{'provider'};
        my $sql = 'UPDATE alg SET ' . join(',', map { "$_=?" } keys %updates) . ' WHERE num=?';
        $db->execute($sql, values %updates, $args{'num'});
      }

      # Unconfirmed entry on this patient being moved to confirmed. Need to write to chart.
      if ($source->{'actionstatus'} eq UNCONFIRMED) {
        $args{'action_taken'} = CONFIRMED_TEXT;
        if ($args{'type'} eq CURRENT_MEDICATIONS) {
          # If a non-med was just added, reconciliation needs to be performed.
          _set_medrecon_flag(\%args, 'Y') if ($source->{'nonmed'} ne 'Y');
        }

        # attach the org->opts for Current Meds doseform / strength print control optiont
        $source->{'org_opts'} = IBEX::OrgOptions->new($args{'opts'});

        my @adds = (_chart_info(@args{'type','num','site','db'}, $source));
        IBEX::AlgMed::chart_alg_med(@args{'db','ibex','site','org'}, $sysdate, @args{'user','type'}, \@adds, undef, \%args);
      }
    }
  }

  # Log alg to alg_audit if allergy only
  if ($args{'type'} eq ALLERGIES && $args{'action_taken'} =~ /\S/) {
    $args{'external'} = ($args{'provider'} eq EXTERNAL_SOURCE);
    return _transaction_fail(7, \%args, 1) unless _update_alg_audit_table(\%args);
  }

  return _transaction_commit(\%args);
}

# Method:  convert_alg_info
#
# Purpose: Convert provided class, cat, drug, and name information to match
#          available drug database information/site settings before putting the
#          information into the database.
#
# Params:  0: Reference to allergy/medication information and arguments hash
#
# Returns: None
sub convert_alg_info {
  my $args = shift;
  # It is possible for this routine to be called multiple times by interfaces
  # for a single action. To avoid repeating a bunch of steps that would not be
  # necessary, return here if these inputs have already been marked as converted.
  return if $args->{'converted'}++;

  $args->{'org'} = _get_org($args->{'site'}, $args->{'db'}, $args->{'org'});
  my $db = $args->{'db'};
  my $opts = $args->{'org'}->{'org_opts'};

  if ($args->{'type'} eq ALLERGIES && $args->{'parent_mnemonic'} =~ /\S/) {
  	$args->{'parent_id'} = get_allergy_info($args->{'parent_mnemonic'}, $args->{'site'}, $args->{'db'})->{'alg_drug_id'};
  }
  my $algmed_info;
  if ($args->{'mnemonic'} =~ /\S/) {
    $algmed_info = $args->{'type'} eq ALLERGIES ?    get_allergy_info($args->{'mnemonic'}, $args->{'site'}, $args->{'db'})
                                                : get_medication_info($args->{'mnemonic'}, $args->{'site'}, $args->{'db'});
  }

  foreach (keys %{$algmed_info}) {
    $args->{$_} = $algmed_info->{$_};
  }

  # Remove leading and trailing whitespace from editable fields
  foreach(@{EDITABLE_FIELDS()}) {
    next unless exists $args->{$_};
    $args->{$_} =~ s/^\s+//;
    $args->{$_} =~ s/\s+$//;
  }

  _default_values($args);
  $args->{'cmt'} = substr($args->{'cmt'}, 0, 255);
  if ($args->{'alg_drug_id'} eq FREE_TEXT || $args->{'drug'} eq FREE_TEXT ||
    (!exists $args->{'previous_visit_num'}) && ($args->{'from_adt'} || !$IBEX::AUTH::USER) && (
    # The site is not accepting coded allergies
    ($args->{'org'}->{'org_opts'}->is_NO(IBEX::OrgOptions::ACCEPT_CODED_ALG())) ||
    # or the numeric fields are non-numeric
    ($args->{'rxcui'} =~ /\D/ || $args->{'class'} !~ /^[-+]?\d+$/ || $args->{'cat'} =~ /\D/) # on multum, negative class codes indicate no known allergy, unable to assess, etc.
  )) {
    _convert_to_freetext($args);
    return;
  }

  $args->{'name'} = $args->{'entered_name'} unless $args->{'name'};

  if (($args->{'class'} || $args->{'cat'}) && ! ($args->{'drug'} || $args->{'alg_drug_id'})) {
    _class_cat_check($args);
    return;
  }

  # Determine the values of the drug codes based on the following heirarchy for the supplied code
  # to load the value of all lower level codes;
  #   1) rxcui
  #   2) ndc
  #   3) form_id
  #   4) drug
  #   5) alg_drug_id
  #
  # The rxcui may be related to an ndc, form_id or alg_drug_id. For Current Medications, the
  # form_id must be available or the entry will be made free text. Allergies can use the code
  # supplied that are alg_drug_id codes even if no form_id value is available.
  #
  # All other codes simply require that they be found in the drug database loaded in PulseCheck

  $args->{'alg_name'} = $args->{'name'} if $args->{'type'} eq ALLERGIES && ! $args->{'alg_name'};
  my $use_code_id = $args->{'type'} eq ALLERGIES ? 'alg_drug_id' : 'form_id';
  my $parent_id_pref = $opts->is_MED_IDS_ONLY(IBEX::OrgOptions::LIMIT_ALLERGY_SEARCH()) ? 'med_drug_id' : 'alg_drug_id';

  my $drugdb = IBEX::DrugDB->new($args->{'org'}, $args->{'db'});

  # The 'ndc', 'form_id' and 'drug' can be entered for parent or drug/component
  # This checks the basic part of the entry, the 'parent' info is separate.
  my ( $id_sel, $non_specific_drug );
  if ( $args->{ 'rxcui' } )  {
    $id_sel = 'rxcui';
  }
  elsif ( $args->{'ndc'} ) {
    $id_sel = 'ndc';
  }
  elsif ( $args->{'form_id'} ) {
    $id_sel = 'form_id';
  }
  elsif ( $drugdb->allow_alg_drug_id_as_med() && $args->{'alg_drug_id'} ) {
    $id_sel = 'alg_drug_id';
    $non_specific_drug = 1;
  }
  elsif ( $args->{'type'} ne ALLERGIES ) {
    _convert_to_freetext($args);
    return;
  }
  elsif ( $args->{'drug'} ) {
    # A component entry can be based on both the drug and alg_drug entry (don't overwrite it).
    # A drug entry based on a drug code needs to fill in the empty alg_drug_id.
    $id_sel = 'drug';
    $non_specific_drug = 1;
  }
  elsif ( $args->{'alg_drug_id'} ) {
    $id_sel = 'alg_drug_id';
    $non_specific_drug = 1;
  }
  else {
    _convert_to_freetext($args);
    return;
  }

  my @selects;
  if ( $args->{'parent_rxcui'} ) {
    push @selects, [ MULTI_COMPONENT_PARENT, 'parent_rxcui', 'parent_name' ];
  } elsif ( $args->{'parent_name'} && ( $args->{'ndc'} || $args->{'form_id'} || $args->{'drug'} ) ) {
    push @selects, [ MULTI_COMPONENT_PARENT, $id_sel || 'parent_id', 'parent_name' ];
  }
  push @selects, [ MULTI_COMPONENT_DRUG, $id_sel, 'name' ];

  my %convert_info;
  for my $sel (@selects) {
    my ( $hash_sel, $code_id, $name_id ) = @{$sel};
    my ( %info, @names );

    for my $sel ( @{ _get_drug_info($args, $code_id, $args->{$code_id}, $args->{$name_id}) } ) {
      if ($non_specific_drug) {
        _wipe_out_specific_drug_info($sel);
      }
      for my $name_key ( 'rxcui_name', 'long_brand', 'brand', 'drug_name', 'med_name', 'alg_name', 'name', 'active' ) {
			  next unless $sel->{$name_key};
			  #next if exists $info{$sel->{$name_key}};
			  # PC-24362: Don't create a new key in the %info hash for this description if one already exists UNLESS the key is med_name.  We want to 
			  # prioritize matching on med_name over other db columns, so the below code will allow the information for a drug with a particular
			  # med_name value to overwrite the hash entry for another drug if that same value was found in a field other than med_name.
			  next if ((exists $info{$sel->{$name_key}}) && ($name_key ne 'med_name'));
              $info{$sel->{$name_key}} = $sel;
              #push @names, $sel->{$name_key};
			  # PC-24362: We want _best_match to look for matches in med_name before other fields, so put them at the beginning of the array.  
			  # _best_match will stop searching on the first exact match it finds.
	          if( $name_key eq 'med_name'){ unshift @names, $sel->{$name_key} } else { push @names, $sel->{$name_key} };
      }
    }

    if ( @names ) {
      my $best_match = _best_match($args->{$name_id}, \@names);
      if (exists $info{$best_match}) {
        $convert_info{$hash_sel} = $info{$best_match};
      }
      else {
        $convert_info{$hash_sel} = $info{$names[0]};
      }
    }
    elsif ( $id_sel eq 'alg_drug_id' ) {
      # Entries of FDB HIC codes will not return any information
      $convert_info{$hash_sel} = {}
    } else {
      _convert_to_freetext($args);
			return;
    }
  }

  my $sel_parent = $convert_info{MULTI_COMPONENT_PARENT()};
  my $sel_drug   = $convert_info{MULTI_COMPONENT_DRUG()};
  if ($sel_parent && ($args->{'parent_rxcui'} || $args->{'parent_name'} || $args->{'parent_id'})) {
    $args->{'ndc'}         = $sel_parent->{'ndc'} unless $args->{'ndc'};
    $args->{'form_id'}     = $sel_parent->{'multum'};
    $args->{'drug'}        = $sel_parent->{'drug'};
    $args->{'med_name'}    = $sel_parent->{'med_name'} unless $args->{'med_name'};
    $args->{'med_drug_id'} = $sel_parent->{'med_drug_id'};
    $args->{'parent_name'} = $sel_parent->{'med_name'} unless $args->{'parent_name'};
    $args->{'parent_id'}   = $sel_parent->{$parent_id_pref} unless $args->{'parent_id'};

    if ( $args->{'alg_drug_id'} || $sel_drug->{'alg_drug_id'} ) { # must be derived from rxcui or entered as alg_drug_id (ndc, form_id or drug are for parent)
      $args->{'name'}        = $sel_drug->{'alg_name'} unless $args->{'name'};
      $args->{'alg_name'}    = $sel_drug->{'alg_name'} unless $args->{'alg_name'};
			$args->{'alg_drug_id'} ||= $sel_drug->{'alg_drug_id'};

      # if a component is not found in the list for drugs under the parent code, leave only the component coded
      # Is the alg_drug_id actually in the list of components for the parent?
      unless ($drug_components{$args->{'parent_id'}}) {
        foreach my $component_info ( @{ $drugdb->get_component_info($args->{'parent_id'}) } ) {
          $drug_components{$args->{'parent_id'}}->{$component_info->{'cdrug'}} = 1;
          if ($component_info->{'croot'} eq 'N') {
            $component_count{$args->{'parent_id'}}++;
          }
        }
      }

      my $parent_components = $drug_components{$args->{'parent_id'}};
      unless ($parent_components->{$args->{'alg_drug_id'}}) {
        # Is this a single component alg_drug_id?
        # For FDB, it can be an alg_drug_id with a single component that is in the parent
        # For Multum, it can be a valid drug ID not entered in the multum_mdrug table
        unless ($drug_components{$args->{'alg_drug_id'}}) {
          foreach my $component_info ( @{ $drugdb->get_component_info($args->{'alg_drug_id'}) } ) {
            $drug_components{$args->{'alg_drug_id'}}->{$component_info->{'cdrug'}} = 1;
            if ($component_info->{'croot'} eq 'N') {
              $component_count{$args->{'alg_drug_id'}}++;
            }
          }
        }

        my $component_ok;
        if ( $component_count{$args->{'alg_drug_id'}} == 1 ) {
          # there can be more than one code that define the same component
          foreach my $code (keys %{$drug_components{$args->{'alg_drug_id'}}}) {
            if (exists $parent_components->{$code}) {
              $component_ok = 1;
              last;
            }
          }
        }

        unless ( $component_ok ) {
          $args->{'entered_parent_name'} = $args->{'parent_name'};
          $args->{'parent_rxcui'} = $args->{'ndc'} = $args->{'form_id'} = 0;
          $args->{'parent_name'} = $args->{'parent_id'} = $args->{'drug'} = '';
        }
      }
    }
    else {
      _convert_to_freetext($args);
			return;
    }
  }
  elsif ( $sel_drug ) {
    $args->{'rxcui'}       = $sel_drug->{'rxcui'} unless $args->{'rxcui'};
    $args->{'ndc'}         = $sel_drug->{'ndc'} unless $args->{'ndc'};
    $args->{'form_id'}     = ( $sel_drug->{'multum'} || $sel_drug->{'multum'} ) unless $args->{'form_id'};
    $args->{'drug'}        = $sel_drug->{'drug'} unless $args->{'drug'};
    $args->{'med_name'}    = $sel_drug->{'med_name'} unless $args->{'med_name'};
    $args->{'med_drug_id'} = $sel_drug->{'med_drug_id'} unless $args->{'med_drug_id'};

    $args->{'alg_name'}    = $sel_drug->{'alg_name'} unless $args->{'alg_name'};
    $args->{'alg_drug_id'} = $sel_drug->{'alg_drug_id'} if (!$args->{'alg_drug_id'} && $sel_drug->{'alg_drug_id'});
	# PC-24362: At this point we've matched the med to a row in our drug db, and the previous lines populate any missing fields in our med hash
    #           with values from our drug db.  Below line is being added to aid in consistent display throughout the application:  set 'name'
    #           from the 'brand' of the drug we've matched to in our db.  As opposed to keeping the name sent to us, which may or may not match
    #           that 'brand' name of the drug we've matched it to in our db.  Note that the name sent to us will still be kept in 'ordered_name'.
    $args->{'name'} = $sel_drug->{'brand'} if ($sel_drug->{'brand'});


    _convert_to_freetext($args) unless $args->{'alg_drug_id'};
  }
  else {
    _convert_to_freetext($args);
  }
  # Make the drug free text if...
  if ( $args->{'type'} eq ALLERGIES ) {
    if ( $args->{'alg_drug_id'} ) {
      _name_brand_check($args, 'name', 'alg_drug_id', 'entered_name', 'entered_drug_id');
      if ( $args->{'parent_id'} ) {
        _name_brand_check($args, 'parent_name', 'parent_id', 'entered_parent_name', 'entered_parent_id');
      }
      $args->{'ndc'} = $args->{'drug'} = '';
      $args->{'form_id'} = 0;
    }
    else {
      _convert_to_freetext($args);
    }
  }
  else {
    if ( $args->{ $id_sel } ) {
      _name_brand_check($args, 'name', $id_sel, 'entered_name', 'entered_drug_id');
    }
    else {
       $args->{'parent_name'} = '';
    }
  }

  # Attempt to find an 'rxcui' appropriate for the codes entered
  if ( $args->{'drug'} ne FREE_TEXT && ( ! $args->{'parent_rxcui'} || ! $args->{'rxcui'} ) ) {
    $drugdb->set_rxcui($args);
  }

  _default_values($args);

  return;
}

# Method:  display_interactions
#
# Purpose: Display interactions
#
# Params:  0: The Database connection selector (IBEX::DB object)
#          1: An array containing the information regarding the interaction
#             Each interaction entry is made up of 3 parts
#               1) The drug ID
#               2) The target drug name
#               3) The drug name that the target interacts with
#
#             An optional part can be included to have the 'severity' of the
#             interaction displayed.
#
#             The description of the interaction is read from the 'multum'
#             database based on the drug ID.
#
# Returns: Interactions string
sub display_interactions {
  my ($IDB, @PID) = @_;

  my $drugdb  = IBEX::DrugDB->new();

  my (%pairs, @INTDESC);
  foreach (@PID) {
    my ($id, $df, $dt, $sev) = split /\|/, $_;
    $df =~ s/\s+$//;
    $dt =~ s/\s+$//;
    next if exists $pairs{"$id|$sev"}->{"$df|$dt"} or exists $pairs{"$id|$sev"}->{"$dt|$df"};
    $pairs{"$id|$sev"}->{"$df|$dt"} = 1;
  }

  foreach my $sel (keys %pairs) {
    push @INTDESC, "<P>\n";

    foreach (keys %{ $pairs{$sel} }) {
      next if $_ eq '|';
      my ($d1, $d2) = split /\|/, $_;
      push @INTDESC, qq[<SPAN CLASS="title_info">$d1 with $d2</SPAN><BR>\n];
    }

    my ($id, $sev) = split /\|/, $sel;
    if ($sev =~ /\S/) {
      push @INTDESC, qq[<SPAN CLASS="title_info">--- $sev</SPAN><BR>\n];
    }

    my $DESC = $drugdb->get_interaction_description( $id );
    $DESC =~ s/\s+$/\n/;
    push @INTDESC, $DESC;
  }

  return join "\n", @INTDESC;
}

# Method: drugd
#
# Purpose: Provides a method to build a list of allergy interactions for a
#          patient.  The following are common routines that gather information
#          to be used to:
#              1) determine drug interactions
#              2) display allergy/medication summary information
#          This routine is part of the package, but not an element of the class
#          to allow direct use by interface routine operations
#
# Params:  0: hash reference where the allergy/reaction info will be stored
#          1: drug clasification to check
#          2: drug category to check
#          3: drug id to use to identify a class to check
#          4: database handle (optional - will allocate/close a local
#             one if not supplied)
#
# Returns: None
sub drugd {
  my ($rALGREACT, $class, $cat, $drug, $db) = @_;

  $db = _get_db($db);
  IBEX::AlgMed::_drugd_checklist($rALGREACT, $class, $cat, $drug, $db);
}

# Method:  edit_alg_med
#
# Purpose: Provide a method for editing allergy/medication entries that
#          currently exist in the system
#
# Params:  0: type allergy or current med
#          1: ibex number
#          2: site id
#          3: user id
#          4: reference to a hash of new allergy/medication information
#          5: optional reference to org table information hash
#          6: optional database handle
#
# Returns: Boolean for success/failure
sub edit_alg_med {
  my( $type, $ibex, $site, $user, $info, $org, $db ) = @_;

  # Default to allergy if not passed as input
  $type ||= ALLERGIES;
  $user ||= 0;
  ( $db, $org ) = _get_db_and_org( $site, $db, $org );

  my %info = %{$info};
  @info{'db', 'site', 'type', 'user', 'ibex'} = ($db, $site, $type, $user, $ibex);
  if ($info{'provider'} ne PULSECHECK_SOURCE && $info{'provider'} ne EDPC_SOURCE && $info{'provider'} ne RX_SOURCE && $info{'provider'} ne ERX_SOURCE) {
    _set_interface_arguments(\%info);
  }

  # Get current allergy/medication information
  my $sql = 'SELECT * FROM alg WHERE num=? AND site=?';
  my @params = ($info{'num'}, $site);
  my $res = $db->select_row($sql, @params);

  # Can only edit active entries
  if ($res->{'status'} ne ACTIVE || !$info{'num'}) {
    my $type = ($info{'type'} eq ALLERGIES) ? 'allergy' : 'current medication';
    _add_error(ALGMED_NOT_FOUND, "Cannot find active $type to edit", $sql, \@params);
    return 0;
  }

  # Interfaces cannot edit entries that have been added or edited by a user
  if (($res->{'usr'} || $res->{'usrchg'}) && !$user) {
    _add_error(CANNOT_EDIT_ALG, INTERFACE_CANNOT_EDIT_MESSAGE, $sql, \@params);
    return 0;
  }

  # Keep entered brand information
  # Converts old storage method to store the entered name in its own field
  my ( $dname, $cmt ) = ( split / -- /, $res->{'cmt'}, 2 );
  if ( !$info{'entered_name'} && $dname =~ /^Entered (?:brand|class|category):(.+)$/ ) {
    $info{'entered_name'} = $1 unless  $info{'entered_name'};
    $info{'cmt'} = $cmt;
  }

  # Keep existing data if replacement data has not been provided for edit
  my $information_changed;
  foreach(@{EDITABLE_FIELDS()}) {
    $info{$_} = $res->{$_} unless exists $info{$_};
    $information_changed = 1 if (lc $info{$_} ne lc $res->{$_});
  }

  # If none of the editable information is going to change, don't do an edit.
  return 1 unless $information_changed;

  # Make sure certain necessary additional fields are populated with the data
  # from the database. They can be provided to this routine, but should not
  # be changed
  foreach('doseform', (grep { /name/ } keys(%{$res}))) {
    $info{$_} = $res->{$_};
  }

  return _transaction_fail(8, \%info) unless _transaction_start(\%info);

  my $sysdate = IBEX::Time::timestamp();
  my $trxdate = substr( $sysdate, 0, 12 );

  if ( $type eq CURRENT_MEDICATIONS ) {
    # Clear out the reconciliation status and notes values for a current med when it is edited
    my $sql = "UPDATE alg SET usrchg=?, datechg=?, dose=?, unit=?, route=?, sched=?, taken=?, cmt=?, recstat=? WHERE num=? AND site=?";
    my @params = ($user, $trxdate, @info{'dose','unit','route','sched','taken','cmt'}, undef, $info{'num'}, $site);
    $db->execute($sql, @params);
    my $err = $db->error();
    if ($err) {
      _add_error(DB_UPDATE_FAILURE, $err->text(), $sql, \@params);
      _transaction_fail(9, \%info);
      return 0;
    }

    # If a med was just edited, reconciliation needs to be performed.
    _set_medrecon_flag(\%info, 'Y') if ($info{'nonmed'} ne 'Y');

  } else {
    my $sql ="UPDATE alg SET usrchg=?, datechg=?, reaction=?, severity=?, source=?, cmt=? WHERE num=? AND site=?";
    my @params = ($user, $trxdate, @info{'reaction','severity','source','cmt','num'}, $site);
    $db->execute($sql, @params);
    my $err = $db->error();
    if ($err) {
      _add_error(DB_UPDATE_FAILURE, $err->text(), $sql, \@params);
      _transaction_fail(10, \%info);
      return 0;
    }
  }

  # attach the org->opts for Current Meds doseform / strength print control optiont
  $info{'org_opts'} = IBEX::OrgOptions->new($org->{'opts'});

  # Don't update the chart for edits of unconfirmed entries done by the interface
  unless ($res->{'actionstatus'} eq UNCONFIRMED && !$user) {
    my @adds = (_chart_info($type, $info{'num'}, $site, $db, \%info));

    # The second \@adds will inactivate the current entry before the insert of the update
    IBEX::AlgMed::chart_alg_med($db, $info{'ibex'}, $site, $org, $sysdate, $user, $type, \@adds, \@adds, \%info);
  }

  # Only log in alg_audit if allergy and not unconfirmed.
  if ( $type eq ALLERGIES && $res->{'actionstatus'} ne UNCONFIRMED ) {
    my $args = {
      'db'              => $db,
      'num'             => $info{'num'},
      'action_taken'    => EDITED_TEXT,
      'previous_values' => $res,
    };

    return _transaction_fail(1, \%info, 1) unless _update_alg_audit_table($args);
  }

  return _transaction_commit(\%info);
}

# Method:  enter_alg
#
#          THIS ROUTINE IS DEPRECATED!  ALL NEW ALG/MED DATABASE MANIPULATION
#          THAT WENT THROUGH ENTER_ALG SHOULD NOW USE ENTER_ALG_INFO WITH NEW
#          PARAMETERS!
#
# Purpose: Provide a method for entering/charting allergy information for core
#          and interface programs
#
# Params:  0: type allergy or current med
#          1: ibex number
#          2: site id
#          3: trx date
#          4: drug allergy class
#          5: drug allergy category
#          6: drug id
#          7: brand
#          8: Not used but needs to stay because interfaces uses this routine
#          9: chart write permission
#         10: reference to tmpstr
#         11: array reference
#         12: comments
#         13: user id
#         14: reference to the org table
#         15: dosage
#         16: unit
#         17: route
#         18: schedule
#         19: last taken
#         20: entered_drug_id
#         21: new actionstatus
#         22: alg.num value
#
# Returns: 0: error
#          1: success
sub enter_alg {
  my ($type, $ibex, $site, $trxdate, $wclass, $wcat, $wdrug, $wname, $extra,
      $dochartwrite, $rtmpstr, $rpatisalg, $cmmt, $user, $org, $dose, $unit,
      $route, $sched, $taken, $entered_drug_id, $actionstatus, $num, $dose_form) = @_;

  my $info = {
    'class'           => $wclass,
    'cat'             => $wcat,
    'drug'            => $wdrug,
    'name'            => $wname,
    'dose'            => $dose,
    'unit'            => $unit,
    'route'           => $route,
    'sched'           => $sched,
    'taken'           => $taken,
    'actionstatus'    => $actionstatus,
    'num'             => $num,
    'cmt'             => $cmmt,
    'temp_string'     => $rtmpstr,
    'patisalg'        => $rpatisalg,
    'write_to_chart'  => $dochartwrite,
    'entered_drug_id' => $entered_drug_id,
    'dose_form_code'  => $dose_form,
  };

  $site = $site || $IBEX::AUTH::USER_SITE || $main::SITE;
  $user = $user =~ /\S/ ? $user : $IBEX::AUTH::USER || 0;

  return IBEX::AlgMed::enter_alg_info($type, $ibex, $site, $user, $info, $org);
}

sub enter_alg_info {
  my( $type, $ibex, $site, $user, $info, $org, $db ) = @_;

  # Default to allergy if not passed as input
  $type ||= ALLERGIES;
  ( $db, $org ) = _get_db_and_org( $site, $db, $org );
  my $drugdb  = IBEX::DrugDB->new($org);

  my @entry_info;
  if (ref $info eq ref {}) {
    push @entry_info, $info;
  }
  if (ref $info eq ref []) {
  # if entered as an array, all entries will be of the same 'type'
    push @entry_info, @{$info};
  }

  if ( $type eq CURRENT_MEDICATIONS ) {
    # ADT/HIE entries can be edited based on the current selection from Search/Quick List. The num is used to perform an edit which will CONFIRM the entry
    # Core PulseCheck operations (ibex1t.ibx) will treat the existance as a duplicate entry
    my %ndc_checks;
    my %ndc_cache;
    for my $entry ( @entry_info ) {
      # PulseCheck supplies the 'provider', ADT doesn't.
      $entry->{'provider'} = INTERFACE_SOURCE unless $entry->{'provider'};
      next unless $entry->{'ndc'};
      $ndc_checks{$entry->{'ndc'}} = $entry unless $entry->{'num'};
      $ndc_cache{$entry->{'ndc'}} = $entry if $entry->{'provider'} eq ERX_SOURCE || $entry->{'provider'} eq INTERFACE_SOURCE;
    }
    if ( keys %ndc_checks ) {
      for my $res ( $drugdb->get_info_from_alg_by_ndc( $type, $site, $ibex, (keys %ndc_checks) ) ) {
        next if $res->{'actionstatus'} eq CONFIRMED;
        my $ndc_check = $ndc_checks{$res->{'ndc'}};
        if ( $res->{'dose'}  eq $ndc_check->{'dose'} &&
             $res->{'unit'}  eq $ndc_check->{'unit'} &&
             $res->{'route'} eq $ndc_check->{'route'} &&
             $res->{'sched'} eq $ndc_check->{'sched'}
        ) {
          $ndc_check->{'num'} = $res->{'num'};
          $ndc_check->{'adt_update'} = 1 if $ndc_check->{'num'};
          next;
        }
      }
    }

    if ( keys %ndc_cache ) {
      for my $res ( @{ $drugdb->get_drug_info_by_ndc( [ keys %ndc_cache ], 1 ) } ) {
        $drug_info_by_rxcui{$res->{'rxcui'}} = $res;
        $drug_info_by_ndc{$res->{'ndc'}} = $res;
      }
    }
  }
  my @entry_results;
  for my $entry ( @entry_info ) {
    $entry->{'strength'} = $drug_info_by_ndc{$entry->{'ndc'}}->{'strength'} unless $entry->{'strength'};
    $entry->{'dose_form'} = $drug_info_by_ndc{$entry->{'ndc'}}->{'dose_form'} unless $entry->{'dose_form'};
    $entry->{'drug_route'} = $drug_info_by_ndc{$entry->{'ndc'}}->{'route'} unless $entry->{'drug_route'};
    my $new_entry = process_alg_info ( $type, $ibex, $site, $user, $entry, $org, $db, $drugdb );
    $entry->{'new_entry'} = $new_entry; # identify whether or not a new entry was successfully created.
    push @entry_results, $new_entry; # for code that doesn't expect the result in the $info hash
  }

  # if multiple entries were supplied, the 'new_entry' will have the success state in the entry info.
  return wantarray ? @entry_results : $entry_results[0];
}

sub process_alg_info {
  my( $type, $ibex, $site, $user, $info, $org, $db, $drugdb ) = @_;

  # Default to allergy if not passed as input
  $type ||= ALLERGIES;
  $user ||= 0;

  my %info = %{$info};
  $info{'status'} ||= ACTIVE;
  $info{'no_num_lookup'} = 1;
  @info{'db', 'site', 'type', 'user', 'ibex'} = ($db, $site, $type, $user, $ibex);
  if ($info->{'provider'} eq ERX_SOURCE) {
    convert_alg_info(\%info);
  }
  elsif ($info{'provider'} ne PULSECHECK_SOURCE && $info{'provider'} ne EDPC_SOURCE && $info{'provider'} ne RX_SOURCE) {
    _set_interface_arguments(\%info);
  }

  return _transaction_fail(12, \%info) unless _transaction_start(\%info);

  # For ADT, if we don't get an actionstatus value, determine whether the
  # actionstatus should be confirmed or unconfirmed and set it.
  if (!$user && !defined $info{'actionstatus'}) {
    my $setting = ($type eq ALLERGIES) ? IBEX::OrgOptions::ADT_CONFIRMED_HX_ALG() : IBEX::OrgOptions::AUTO_CONFIRM_EXT_CM();
    if($info{'org'}->{'org_opts'}->is_YES($setting)) {
      $info{'taken'} = ''; # only meaningful for Current Meds, ignored for Allergy entry.
      $info{'actionstatus'} = CONFIRMED;
      $info{'write_to_chart'} = 1;
    } else {
      $info{'actionstatus'} = UNCONFIRMED;
      $info{'write_to_chart'} = 0;
    }
  }
  $info{'actionstatus'} ||= UNCONFIRMED;
  $info{'write_to_chart'} = 0 if  $info{'actionstatus'} eq UNCONFIRMED;

  my $sysdate = IBEX::Time::timestamp();

  # Update an existing entry
  my $trxdate = $info{'trxdate'} || substr( $sysdate, 0, 12 );

  if ( $info{'num'} ) {
    if ( $type eq CURRENT_MEDICATIONS ) {
      my %updates = map { $_ => $info{$_} } qw(dose unit route sched taken cmt);
      if ($info{'on_patient'}) {
        $updates{'datechg'} = $trxdate;
        $updates{'usrchg'}  = $user;
      } elsif ($info{'adt_update'}) {
        $updates{'datechg'} = $trxdate;
        $updates{'usrchg'}  = $user;
        $updates{'actionstatus'} = $info{'actionstatus'};
      } else {
        $updates{'usr'}          = $user;
        $updates{'dateadd'}      = $trxdate;
        $updates{'datechg'}      = ' ';
        $updates{'usrchg'}       = 0;
        $updates{'actionstatus'} = $info{'actionstatus'};
      }
      my $sql = 'UPDATE alg SET ' . join(', ', map { "$_=?" } keys %updates) . ' WHERE num=?';
      my @params = (values %updates, $info{'num'});
      $db->execute($sql, @params);
      my $err = $db->error();
      if ($err) {
        _add_error(DB_UPDATE_FAILURE, $err->text(), $sql, \@params);
        _transaction_fail(13, \%info);
        return 0;
      }
      if ($info{'on_patient'}) {
        my $success = _transaction_commit(\%info);
        if ($success && $info{'status'} eq ACTIVE && ref $info{'store'} eq ref {}) {
          $info{'store'}->{$info{'num'}}++;
        }
        return $success;
      }
    } else {
      my $sql = "UPDATE alg SET dateadd=?, datechg=' ', usrchg=' ', usr=?, status=?, actionstatus=?, reaction=?, severity=?, source=?, cmt=?, inactivation_reason='' WHERE num=?";
      my @params = ($trxdate, $user, ACTIVE, @info{'actionstatus','reaction','severity','source','cmt','num'});
      $db->execute($sql, @params);
      my $err = $db->error();
      if ($err) {
        _add_error(DB_UPDATE_FAILURE, $err->text(), $sql, \@params);
        _transaction_fail(14, \%info);
        return 0;
      } elsif (ref $info{'store'} eq ref{}) {
        $info{'store'}->{$info{'num'}}++;
      }
      $info{'previous_visit'} = 1;
    }
  }

  my $entry_num;
  my $alg_info;
  if (($type eq CURRENT_MEDICATIONS || $type eq ALLERGIES) && !$info{'num'}) {

    # Avoid duplicates
      #
      # Check for duplicates based on the lowest level allergy identifier supplied.
      # This will always be the drug id (dnum) for Current Medications
      #
      my $id_check =
          $info{'drug'} eq  FREE_TEXT ? 'drug'
        : $type eq CURRENT_MEDICATIONS ? 'form_id'
        : $info{'alg_drug_id'} ? 'alg_drug_id'
        : $info{'cat'} ? 'cat'
        : 'class';

      # Check for the identifier to match, or for the identifier to not match but still be structured.
      # Prevent duplicates of the same name and code.
      my @params = ($site, $type, @info{'ibex', 'name', $id_check});
      my $id_check_sql = ' AND ' . $id_check . '=?';
      if ($type eq ALLERGIES && $info{'drug'} ne FREE_TEXT && !$info{'parent_id'}) {
        # Prevent duplicates of the same name with different codes if they are both structured.
        $id_check_sql = ' AND ((' . $id_check . '=?) OR (' . $id_check . '<>? AND drug<>?))';
        push(@params, $info{$id_check}, FREE_TEXT);
      }

      push(@params, INACTIVE); # statusa

      #
      # If the name received would go in the 'Entered <type>:' part of the comment,
      # filter on the name that would actually have been stored as the name
      #
      # This can occur for interface or HIE/CCD entries as well as obsolete drugs
      # being selected from quick lists/previous visits.
      #
      my $extra_sql;
      if ($type eq ALLERGIES) {
        $info{'parent_id'} ||= '';
        $info{'parent_name'} ||= '';
        $extra_sql = ' AND parent_name=?';
        push @params, $info{'parent_name'};
      }

      if ($IBEX::AUTH::USER) {
        #
        # Don't create a user entry or ADT autoconfirmed entry if a matching entry exists that is confirmed,
        # but allow creation of a confirmed user entry that match unconfirmed or rejecetd (N/A) entries.
        # Users only create confirmed entries. Marking an unconfirmed entry as rejected is an update.
        #
        $extra_sql .= ' AND actionstatus=?';
        push @params, CONFIRMED;
      }
      else { # ADT/External
        # Allow Duplicates of ADT entries matching a previous visit entry
        $extra_sql .= ' AND (previous_visit_num IS NULL OR previous_visit_num=?)';
        push @params, 0;

        # autoconfirmed entries will not create a new entry if already confirmed
        if ( $info{'actionstatus'} eq CONFIRMED ) {
          $extra_sql .= ' AND actionstatus=?';
          push @params, CONFIRMED;
        }

        # unconfirmed entries will not not create a new entry if a matching unconfirmed entry exists.
        else {
          $extra_sql .= ' AND actionstatus=?';
          push @params, UNCONFIRMED;
        }
      }

      # Add more criteria to allow additional entries of the same drug
      # if the reaction, severity, or source differ for an allergy entry,
      # or if the dose, unit, route, or schedule differ for a current meds entry.
      #
      # This applies only to interface operations. Users should not be able to do
      # this. NOTE THAT THIS ONLY APPLIES FOR INTERFACE OPERATIONS DEALING WITH
      # UNCONFIRMED ENTRIES. CONFIRMED ENTRIES SHOULD *NEVER* BE DUPLICATED!
      if ($info{'actionstatus'} eq UNCONFIRMED && !$IBEX::AUTH::USER) {
        foreach(@{FIELDS()->{$type}}) {
          # Quote value used for placeholder to handle NULL vs. empty string
          push @params, "$info{$_}";

          my @parts = ("$_=?");
          # Check for NULL or empty string in the DB when the input value does not
          # contain non-whitespace
          push @parts, "$_ IS NULL" if $info{$_} !~ /\S/;

          $extra_sql .= ' AND (' . join(' OR ', @parts) . ')';
        }
      }

      my $sql = 'SELECT num,cmt FROM alg WHERE site=? AND type=? AND ibex=? AND name=?' . $id_check_sql . ' AND status<>?' . $extra_sql;
      $alg_info = $db->select_row($sql, @params);
      # Fail if the patient already has this alg/med.  But do not throw an edit
      # check here because we may be in the process of adding multiple alg/med
      # entries, and encountering duplicates should not stop that.
      if ($alg_info->{'num'}) {
        if(ref $info{'store'} eq ref {}) {
          $info{'store'}->{$alg_info->{'num'}}++;
        }
        _add_error(DUPLICATE_ALGMED_EXISTS, undef, $sql, \@params);
        _transaction_fail(15, \%info, 1);
        # re-add the error. The first time it is used for the DTFL entry but then is wiped out by _transaction_fail().
        # The second time it is added for the last error check on the return to ibex1t. This is only needed for DAE type errors.
        _add_error(DUPLICATE_ALGMED_EXISTS, undef, $sql, \@params);
        return 0;
      }

    $info{'inactivation_reason'} = '' unless $info{'inactivation_reason'} =~ /\S/;
    my $previous_visit = ($info{'actionstatus'} eq CONFIRMED || $type ne ALLERGIES ? undef : $info{'previous_visit_num'});
    if ($previous_visit || ($IBEX::AUTH::USER && !$info{'provider'})) {
      $info{'provider'} = PULSECHECK_SOURCE;
    }

    ## make sure the columns that should be integers have a value so we don't try inserting an empty string
    foreach my $int_col (qw(class cat parent_rxcui rxcui)) {
      $info{$int_col} ||= 0;
    }
    if ($info{'type'} eq CURRENT_MEDICATIONS && ( $info{'ndc'} || $info{'form_id'} )) {
      my $doseform = join(' : ', '', @{$info}{'dose_form','strength','drug_route'});
      $doseform =~ s/[:\s]+$//;
      $info{'doseform'} ||= $doseform;
    }

    my @params = ('', $type, $user, 0, $trxdate, ' ', $site,
      @info{'ibex', 'class', 'cat', 'drug', 'status',
      'name', 'cmt', 'taken', 'actionstatus', 'inactivation_reason' ,'nonmed', 'form_id',
      @{ FIELDS()->{ CURRENT_MEDICATIONS() } },  @{ FIELDS()->{ ALLERGIES() } },
      'rxcui', 'tty', 'ndc', 'alg_drug_id', 'entered_name', 'entered_drug_id', 'vendor', 'vendor_oid', 'doseform', 'dose_form_code',
      'med_name', 'med_drug_id', 'alt_name',
      'parent_name', 'parent_id', 'parent_vendor', 'parent_rxcui', 'entered_parent_name', 'entered_parent_id', 'provider' },
      $previous_visit);

    my $sql = 'INSERT INTO alg (
       multi, type, usr, usrchg, dateadd, datechg, site, ibex, class, cat, drug, status,
       name, cmt, taken, actionstatus, inactivation_reason, nonmed, form_id,
       dose, unit, route, sched, reaction, severity, source,
       rxcui, tty, ndc, alg_drug_id, entered_name, entered_drug_id, vendor, vendor_oid, doseform, dose_form_code,
       med_name, med_drug_id, alt_name,
       parent_name, parent_id, parent_vendor, parent_rxcui, entered_parent_name, entered_parent_id, provider,
       previous_visit_num
       ) VALUES ( ' .
       join ( ',', map { '?' } @params ) .
     ' )';
    $db->execute($sql, @params);
    my $err = $db->error();
    if ($err) {
      _add_error(DB_INSERT_FAILURE, $err->text(), $sql, \@params);
      _transaction_fail(16, \%info);
      return 0;
    }
    # Find the number of this entry
    $entry_num = $db->select_row('SELECT @@IDENTITY AS entry_num')->{'entry_num'};
  }
  else{
    $entry_num = $info{'num'};
  }

  # Store interface queue file info
  if (ref $info{'store'} eq ref {}) {
    $info{'store'}->{$entry_num}++;
  }

  # In/out parameters
  if ( ref( $info{'temp_string'} ) ) {
    ${ $info{'temp_string'} } .= 'This patient is ' . ($type eq CURRENT_MEDICATIONS ? 'taking' : 'allergic to') . " $info{'name'}.\n"
  }
  if ( ref( $info{'patisalg'} ) eq ref [] ) {
    my $ccmt;
    $ccmt = ' - ' . $info{'cmt'} if $info{'cmt'} =~ /\S/;
    my $comment = $info{'name'} . $ccmt;
    push @{ $info{'patisalg'} }, $comment;
  }

  # attach the org->opts for Current Meds doseform / strength print control option
  $info{'org_opts'} = IBEX::OrgOptions->new($org->{'opts'});

  my @adds = (_chart_info($type, $entry_num, $site, $db, \%info));
  if (@adds && $info{'status'} eq INACTIVE) {
    $adds[0]->{'status'} = INACTIVE;
  }

  # If a non-med was just added, reconciliation needs to be performed.
  _set_medrecon_flag(\%info, 'Y') if ($info{'nonmed'} ne 'Y');

  if ( @adds && $info{'write_to_chart'} && uc( $info{'write_to_chart'} ) ne 'N' ) {
    IBEX::AlgMed::chart_alg_med( $db, $info{'ibex'}, $site, $org, $sysdate, $user, $type, \@adds, undef, \%info );
  }

  # Log alg to alg_audit if allergy and we received a user or action is
  # being taken by an interface that results in a confirmed allergy
  if ( $type eq ALLERGIES && ($user || ($info{'actionstatus'} eq CONFIRMED && !$user)) ) {
    $info{'action_taken'} = CONFIRMED_TEXT;
    $info{'external'} = ($info{'hie_alg'} eq 'hie_alg');
    $info{'num'} ||= $entry_num;

    return _transaction_fail(17, \%info, 1) unless _update_alg_audit_table(\%info);
  }

  return ( _transaction_commit(\%info) ? $entry_num : 0 );
}

# Method:  enter_hie_allergies
#
# Purpose: Store the information in the hie_alg table
#
# Params:  0: IBEX::DB object
#          1: Hash reference to the table field names and values to be stored
#
# Returns: 0 for failure, 1 for success
sub enter_hie_allergies {
  return _enter_hie_info('hie_alg', @_);
}

# Method:  enter_hie_meds
#
# Purpose: Store the information in the hie_alg table
#
# Params:  0: IBEX::DB object
#          1: Hash reference to the table field names and values to be stored
#
# Returns: 0 for failure, 1 for success
sub enter_hie_meds {
  return _enter_hie_info('hie_meds', @_);
}

# Method:  get_acctnum
#
# Purpose: returns the account number
#
# Params:  None
#
# Returns: Account number or undef if no account number exists
sub get_acctnum {
  my ($self) = @_;

  return exists $self->{'acctnum'} ? $self->{'acctnum'} : undef;
}

# Method:  get_allergy_details
#
# Purpose: Get a list of allergy detail information to be used for
#          chart writing or printing.  Contains comment, reaction,
#          severity, and source, ignoring any that do not contain
#          non-whitespace.  If used for the chart, markup is included.
#
# Params:  0: Hashref of allergy information
#          1: Arguments hashref
#               'comment_first': Puts the comment as the first item in the
#                                list
#               'for_chart'    : Chart-escapes data and includes chart
#                                markup
#
# Returns: List of details
sub get_allergy_details {
  my ($info, $args) = @_;

  $args = {} unless (ref $args eq ref {});
  my %info = %{$info};

  my @data;
  if ($info{'cmt'} =~ /\S/ && $args->{'comment_first'}) {
    push(@data, IBEX::EMR::Line::DataSegment->new({'chart_writer' => DATA_TEXT_TYPE(),
                                                   'value'        => $info{'cmt'},
                                                  }));
  }
  foreach my $field ('reaction', 'severity', 'source') {
    next unless $info{$field} =~ /\S/;
    my $text = ($info{$field . '_text'} =~ /\S/) ? $info{$field . '_text'} : $info{$field};
    push(@data, IBEX::EMR::Line::DataSegment->new({'chart_writer' => DATA_TEXT_TYPE() . ucfirst($field) . ':',
                                                   'value'        => $text,
                                                  }));
  }
  if ($info{'cmt'} =~ /\S/ && !$args->{'comment_first'}) {
    push(@data, IBEX::EMR::Line::DataSegment->new({'chart_writer' => DATA_TEXT_TYPE() . '-',
                                                   'value'        => $info{'cmt'},
                                                  }));
  }

  if ($args->{'for_chart'}) {
    return @data;
  } else {
    return @data ? ( map {substr($_->chart_writer(), 1) . ' ' . $_->value()} @data ) : '';
  }
}

# Method:  get_allergy_reaction_name
#
# Purpose: Given an allergy reaction id, return the associated description/name
#
# Params:  0: idx.id
#          1: site number
#          2: optional database handle
#
# Returns: Description for code, or code if description cannot be found
sub get_allergy_reaction_name {
  return _codeset_lookup(
    {'type' => ALLERGY_REACTION_TYPE, 'fields' => ['misc2']},
    @_,
  );
}

# Method:  get_allergy_reaction_options
#
# Purpose: Retrieve the list of allergy reaction options
#
# Params:  0: site number
#          1: optional database handle
#
# Returns: List of allergy reaction options
sub get_allergy_reaction_options {
  return _codeset_lookup(
    {'type' => ALLERGY_REACTION_TYPE, 'fields' => ['misc2'], 'return' => []},
    @_,
  );
}

# Method:  get_allergy_severity_name
#
# Purpose: Given an allergy severity id, return the associated description/name
#
# Params:  0: idx.id
#          1: site number
#          2: optional database handle
#
# Returns: Description for code, or code if description cannot be found
sub get_allergy_severity_name {
  return _codeset_lookup(
    {'type' => ALLERGY_SEVERITY_TYPE, 'fields' => ['misc2']},
    @_,
  );
}

# Method:  get_allergy_severity_options
#
# Purpose: Retrieve the list of allergy severity options
#
# Params:  0: site number
#          1: optional database handle
#
# Returns: List of allergy severity options
sub get_allergy_severity_options {
  return _codeset_lookup(
    {'type' => ALLERGY_SEVERITY_TYPE, 'fields' => ['misc2'], 'return' => []},
    @_,
  );
}

# Method:  get_allergy_source_name
#
# Purpose: Given an allergy source id, return the associated description/name
#
# Params:  0: idx.id
#          1: site number
#          2: optional database handle
#
# Returns: Description for code, or code if description cannot be found
sub get_allergy_source_name {
  return _codeset_lookup(
    {'type' => ALLERGY_SOURCE_TYPE, 'fields' => ['misc2']},
    @_,
  );
}

# Method:  get_allergy_source_options
#
# Purpose: Retrieve the list of allergy source options
#
# Params:  0: site number
#          1: optional database handle
#
# Returns: List of allergy source options
sub get_allergy_source_options {
  return _codeset_lookup(
    {'type' => ALLERGY_SOURCE_TYPE, 'fields' => ['misc2'], 'return' => []},
    @_,
  );
}

# Method:  get_allergy_mnemonic
#
# Purpose: Retrieve the allergy mnemonic
#
# Params:  0: Hashref of allergy information
#          1: site number
#          2: optional database handle
#
# Returns: allergy mnemonic from alg_picklist
sub get_allergy_mnemonic {
	my ($alg, $site, $db) = @_;

	my ($name, $id);
	if ($alg->{'alg_drug_id'} =~ /\S/) {
		$name = 'alg_drug_id';
		$id   = $alg->{'alg_drug_id'};
	} elsif ($alg->{'class'} > 0) {
		$name = 'class';
		$id   = $alg->{'class'};
	} elsif ($alg->{'cat'} > 0) {
		$name = 'cat';
		$id   = $alg->{'cat'};
	} else {
		return;
	}
  return $db->select_row('SELECT mnemonic FROM alg_picklist WHERE ' . $name . '=? AND alg_name=? AND site=?', $id, $alg->{'name'}, $site)->{'mnemonic'};
}

# Method:  get_allergy_parent_mnemonic
#
# Purpose: Retrieve the allergy mnemonic
#
# Params:  0: Hashref of allergy information
#          1: site number
#          2: optional database handle
#
# Returns: allergy mnemonic from alg_picklist
sub get_allergy_parent_mnemonic {
	my ($allergy, $site, $db) = @_;
	$allergy->{'parent_id'} =~ /\S/ ? return $db->select_row('SELECT mnemonic FROM alg_picklist WHERE alg_drug_id=? AND alg_name=? AND site=?', $allergy->{'parent_id'}, $allergy->{'parent_name'}, $site)->{'mnemonic'} : '';
}

# Method:  get_allergy_info
#
# Purpose: Retrieve the allergy info based on the mnemonic
#
# Params:  0: allergy mnemonic
#          1: site number
#          2: optional database handle
#
# Returns: hash containing allergy info from alg_picklist
sub get_allergy_info {
	my ($mnem, $site, $db) = @_;
	return $db->select_row('SELECT class, cat, alg_drug_id, alt_name FROM alg_picklist WHERE mnemonic=? AND site=?', $mnem, $site);
}


# Method:  get_errors
#
# Purpose: Retrieve all errors encountered
#
# Params:  None
#
# Returns: List error hashrefs
sub get_errors {
  my $self = shift if _is_mine($_[0]);

  return @_errors;
}

# Method:  get_free_text_options
#
# Purpose: Gather the custom checkboxed items for the current Alg/Med mode
#
# Params:  None
#
# Returns: Pointer to a list of free text options
sub get_free_text_options {
  my $self = shift;

  unless (exists $self->{'free_text_options'}) {

    $self->{'free_text_options'} = [];

    my $FT_SEL = FREE_TEXT_OPTIONS_START;

    my $sql = "SELECT name,misc FROM idx WHERE type=? AND status=? AND site=? ORDER BY id";
    while (my $info = $self->{'db'}->select_rows($sql, $self->{'target'} . 'O', 'Y', $self->get_site())) {
      $info->{'sel'}     = $FT_SEL++;
      $info->{'checked'} = ($info->{'misc'} eq 'Y');                                                 # default as checked
      $info->{'new_row'} = (($FT_SEL - FREE_TEXT_OPTIONS_START) % FREE_TEXT_OPTIONS_PER_ROW == 0);
      push @{ $self->{'free_text_options'} }, $info;
    }
  }

  return $self->{'free_text_options'};
}

# Method:  get_ibex
#
# Purpose: Returns the patient's ibex number
#
# Params:  None
#
# Returns: Patient's current ibex number
sub get_ibex {
  my ($self) = @_;

  return $self->{'ibex'};
}

# Method:  get_ibex_hst
#
# Purpose: Returns the patient's ibex numbers from past visits
#
# Params:  None
#
# Returns: Array reference containing a list of ibex numbers from the hst table
sub get_ibex_hst {
  my ($self) = @_;

  return exists $self->{'ibex_hst'} ? $self->{'ibex_hst'} : [];
}

# Method:  get_last_error
#
# Purpose: Retrieve the last error encountered
#
# Params:  None
#
# Returns: The last error encountered.  A hashref with the following keys:
#            'type':   Scalar for error type constant
#            'error':  Scalar for error text
#            'sql':    Scalar for SQL that failed
#            'params': Reference to a list of parameters passed with SQL as
#                      placeholder values
sub get_last_error {
  my $self = shift if _is_mine($_[0]);

  return $_errors[-1];
}

# Method:  get_medication_route_name
#
# Purpose: Given a medication route id, return the associated description/name
#
# Params:  0: idx.id
#          1: site number
#          2: optional database handle
#
# Returns: Description for code, or code if description cannot be found
sub get_medication_route_name {
  return _codeset_lookup(
    {'type' => MEDICATION_ROUTE_TYPE},
    @_,
  );
}

# Method:  get_medication_route_options
#
# Purpose: Retrieve the list of medication route options
#
# Params:  0: site number
#          1: optional database handle
#
# Returns: List of medication route options
sub get_medication_route_options {
  return _codeset_lookup(
    {'type' => MEDICATION_ROUTE_TYPE, 'return' => []},
    @_,
  );
}

# Method:  get_medication_schedule_name
#
# Purpose: Given a medication schedule id, return the associated description/name
#
# Params:  0: idx.id
#          1: site number
#          2: optional database handle
#
# Returns: Description for code, or code if description cannot be found
sub get_medication_schedule_name {
  return _codeset_lookup(
    {'type' => MEDICATION_SCHEDULE_TYPE},
    @_,
  );
}

# Method:  get_medication_schedule_options
#
# Purpose: Retrieve the list of medication schedule options
#
# Params:  0: site number
#          1: optional database handle
#
# Returns: List of medication schedule options
sub get_medication_schedule_options {
  return _codeset_lookup(
    {'type' => MEDICATION_SCHEDULE_TYPE, 'return' => []},
    @_,
  );
}

# Method:  get_medication_unit_name
#
# Purpose: Given a medication unit id, return the associated description/name
#
# Params:  0: idx.id
#          1: site number
#          2: optional database handle
#
# Returns: Description for code, or code if description cannot be found
sub get_medication_unit_name {
  return _codeset_lookup(
    {'type' => MEDICATION_UNIT_TYPE},
    @_,
  );
}

# Method:  get_medication_unit_options
#
# Purpose: Retrieve the list of medication unit options
#
# Params:  0: site number
#          1: optional database handle
#
# Returns: List of medication unit options
sub get_medication_unit_options {
  return _codeset_lookup(
    {'type' => MEDICATION_UNIT_TYPE, 'return' => []},
    @_,
  );
}

# Method:  get_medication_unit_print
#
# Purpose: Given a medication unit id, return the associated description/name
#          for printing
#
# Params:  0: idx.id
#          1: site number
#          2: optional database handle
#
# Returns: Description for code, or code if description cannot be found
sub get_medication_unit_print {
  return _codeset_lookup(
    {'type' => MEDICATION_UNIT_TYPE, 'fields' => ['misc', 'name']},
    @_,
  );
}

# Method:  get_medication_mnemonic
#
# Purpose: Retrieve the medication mnemonic
#
# Params:  0: ndc code
#          1: site number
#          2: optional database handle
#
# Returns: medication mnemonic from med_picklist
sub get_medication_mnemonic {
	my ($id, $site, $db) = @_;
	return $db->select_row('SELECT mnemonic FROM med_picklist WHERE ndc=? AND site=?', $id, $site)->{'mnemonic'};
}

# Method:  get_medication_info
#
# Purpose: Retrieve the medication info based on the mnemonic
#
# Params:  0: medication mnemonic
#          1: site number
#          2: optional database handle
#
# Returns: hash containing medication info from med_picklist
sub get_medication_info {
	my ($mnem, $site, $db) = @_;
	return $db->select_row('SELECT med_drug_id, ndc, alt_name FROM med_picklist WHERE mnemonic=? AND site=?', $mnem, $site);
}

# Method:  get_medrec
#
# Purpose: Returns the medical record number
#
# Params:  None
#
# Returns: Medical record number or undef if no medical record number exists
sub get_medrec {
  my ($self) = @_;

  return exists $self->{'medrec'} ? $self->{'medrec'} : undef;
}

# Method:  get_obsolete_drugs
#
# Purpose: Retrieve obsolete drug information
#
# Params:  None
#
# Returns: Reference to a hash of obsolete drugs
sub get_obsolete_drugs {
  my $self = shift;

  return exists $self->{'obsolete_drugs'} ? $self->{'obsolete_drugs'} : {};
}

sub get_overrides {
  my $db;
  if (ref $_[0] eq __PACKAGE__) {
    my $self = shift;
    $db = $self->{'db'};
  }
  elsif (ref $_[0] eq 'IBEX::DB') {
    $db = shift;
  }
  else {
    $db = IBEX::DB->allocate();
  }
  my $interactcs = shift;

  my (@allergy_ovr_list, @medication_ovr_list);
  my $sql = 'SELECT name,type FROM cde WHERE status=? AND site=? AND type IN (?,?) ORDER BY name';
  while (my $res = $db->select_rows($sql, 'A', $interactcs, 'A', 'M')) {
    if ($res->{'type'} eq 'A') {
      push @allergy_ovr_list, $res->{'name'};
    }
    else {
      push @medication_ovr_list, $res->{'name'};
    }
  }
  return (\@allergy_ovr_list, \@medication_ovr_list);
}

# Method:  get_person
#
# Purpose: Returns the person id
#
# Params:  None
#
# Returns: Person id or undef if no person id exists
sub get_person {
  my ($self) = @_;

  return exists $self->{'person'} ? $self->{'person'} : undef;
}

# Method:  get_prescription_schedule_name
#
# Purpose: Given a prescription schedule id, return the associated description/name
#
# Params:  0: idx.id
#          1: site number
#          2: optional database handle
#
# Returns: Description for code, or code if description cannot be found
sub get_prescription_schedule_name {
  return _codeset_lookup(
    {'type' => PRESCRIPTION_SCHEDULE_TYPE},
    @_,
  );
}

# Method:  get_prescription_schedule_options
#
# Purpose: Retrieve the list of prescription schedule options
#
# Params:  0: site number
#          1: optional database handle
#
# Returns: List of prescription schedule options
sub get_prescription_schedule_options {
  return _codeset_lookup(
    {'type' => PRESCRIPTION_SCHEDULE_TYPE, 'return' => []},
    @_,
  );
}

# Method:  get_printed_drug_name
#
# Purpose: Build the drug name based on the Current Medication Print options
#
# Params:  0: Hash referece containing the needed options and drug information
#
# Returns: The drug  name
#
sub get_printed_drug_name {
  my $info = shift;

  # Use site settings for charting doseform/packaging and strength
  my $new_doseform;
  if ($info->{'doseform'}) {
    my $show_doseform = $info->{'org_opts'}->is_YES(IBEX::OrgOptions::CURR_MEDS_DOSE());
    my $show_strength = $info->{'org_opts'}->is_YES(IBEX::OrgOptions::CURR_MEDS_STRENGTH());

    my ($blank, $doseform, $strength, @pkg_route) = split(/ : /, $info->{'doseform'});
    my @drug_info;

    push @drug_info, $doseform if $show_doseform;
    push @drug_info, "Strength - " . $strength if $strength =~ /\S/ && $show_strength;
    if ($show_doseform) {
      ## show packaging info and route if we show doseform and strength
      if ($show_strength) {
        push @drug_info, @pkg_route;
      }
      elsif (@pkg_route) {
        ## Show route if we are showing doseform
        ## The @pkg_route only has route if there is only 1 element
        push @drug_info, $pkg_route[-1];
      }
    }

    $new_doseform = join(' : ', '', @drug_info);
  }
  return ( $info->{'med_name'} || $info->{'name'} ) . $new_doseform;
}

# Method:  get_providers
#
# Purpose: Get a list of providers associated with this record
#
# Params:  None
#
# Returns: List of provider drs.num values
sub get_providers {
  my $self = shift;

  if (ref $self->{'providers'} eq ref {}) {
    return keys(%{ $self->{'providers'} });
  } else {
    return ();
  }
}

# Method:  get_quicklist_entries
#
# Purpose: Retrieve user quicklist information
#
# Params:  None
#
# Returns: Reference to a hash of quicklist information
sub get_quicklist_entries {
  my $self = shift;

  return exists $self->{'quicklist_entries'} ? $self->{'quicklist_entries'} : {};
}

# Method:  get_reconciliation_name
#
# Purpose: Given a medication reconciliation id, return the associated
#          description/name
#
# Params:  0: idx.id
#          1: site number
#          2: optional database handle
#
# Returns: Description for code, or code if description cannot be found
sub get_reconciliation_name {
  return _codeset_lookup(
    {'type' => RECONCILIATION_STATUS_TYPE},
    @_,
  );
}

# Method:  get_reconciliation_options
#
# Purpose: Retrieve the list of medication reconciliation options
#
# Params:  0: site number
#          1: optional database handle
#
# Returns: List of medication reconciliation options
sub get_reconciliation_options {
  return _codeset_lookup(
    {'type' => RECONCILIATION_STATUS_TYPE, 'return' => []},
    @_,
  );
}

# Method:  get_site
#
# Purpose: Returns the site id
#
# Params:  None
#
# Returns: Site id
sub get_site {
  my ($self) = @_;

  return $self->{'site'};
}

# Method:  get_status_description
#
# Purpose: Get the description of a status/actionstatus flag
#
# Params:  0: Status/actionstatus flag
#
# Returns: Status description
sub get_status_description {
  my $status = shift;

  return '' unless $status =~ /\S/;

  return exists STATUS_DESCRIPTIONS()->{$status} ? STATUS_DESCRIPTIONS()->{$status} : 'Unknown';
}

# Method:  most_recent_visit
#
# Purpose: Determine the ibex number for the patient's most recent visit, based
#          on medical record number.
#
# Params:  0: Database handle (IBEX::DB)
#          1: Site number
#          2: Medical record number
#
# Returns: Ibex number for the patient's most recent visit.
#          - If the provided medical record number is on the MTB, it will be
#            the ibex number for the patient with that medrec.
#          - If the medical record number exists in Archive, it will be the
#            most recent ibex number in Archive with that medical record
#            number.
#          - If the provided medical record number cannot be found, an empty
#            string is returned.
sub most_recent_visit {
  my ($db, $site, $medrec) = @_;

  return '' unless $medrec =~ /\S/;

  $db = _get_db($db);

  my $res = $db->select_row("SELECT ibex FROM pat WHERE site=? AND medrec=?", $site, $medrec);
  $res->{'table'} = 'pat';

  unless ($res->{'ibex'} =~ /\S/) {
    $res = $db->select_row("SELECT TOP 1 ibex FROM hst WHERE site=? AND medrec=? ORDER by ibex DESC", $site, $medrec);
    $res->{'table'} = 'hst';
  }

  my $ibex = $res->{'ibex'} =~ /\S/ ? $res->{'ibex'} : '';

  return wantarray ? ( $ibex, $res->{'table'} ) : $ibex;
}

# Method:  process_obsolete_drugs
#
# Purpose: Get the list of drugs that are obsolete (drug that is present in
#          multum_dname and not in multum_denorm table or if drug ID is present
#          in both tables but the drug name does not exist in multum_denorm)
#
# Params:  0: Reference to a list of drugs to process
#          1: Optional reference to a hash where obsolete information should be
#             stored.
#
# Returns: Reference to a hash of obsolete drug information.  Same as parameter
#          1 if provided.
sub process_obsolete_drugs {
  my ($self, $drugs, $obsolete_store) = @_;

  my $obsolete = (ref $obsolete_store eq ref {}) ? $obsolete_store : {};
  foreach (sort { lc $a->{'name'} cmp lc $b->{'name'} } @{$drugs}) {
    my $drug = $_->{'drug'};
    my $name = $_->{'name'};

    if (exists $self->{'obsolete_lookups'}->{$drug}) {
      push @{ $obsolete->{$drug} }, $name if $self->{'obsolete_lookups'}->{$drug};
    }
    else {
      $self->{'obsolete_lookups'}->{$drug} = 0;
      if ($self->{'drugdb'}->check_if_drug_is_obsolete($drug)) {
        $self->{'obsolete_lookups'}->{$drug} = 1;
        push @{ $obsolete->{$drug} }, $name;
      }
    }
  }

  return $obsolete;
}

# Method:  process_quicklist_entries
#
# Purpose: Process quicklist entries for the user
#
# Params:  None
#
# Returns: None
sub process_quicklist_entries {
  my $self = shift;

  return unless $self->{'target'} eq ALLERGIES || $self->{'target'} eq CURRENT_MEDICATIONS;

  my %qlinfo;
  my %obs_list;

  my $rxl_target = $self->{'target'} eq ALLERGIES ? ALLERGIES : CURRENT_MEDICATIONS_RXL;

  my $extra_sql;
  my @params = ($rxl_target, $self->{'site'}, $self->{'drs'}->{'num'});
  if ($rxl_target eq ALLERGIES) {
    $extra_sql = ' AND ndc<>?';
    push(@params, FREE_TEXT);
  }

  my $sql = "SELECT * FROM ibex..rxl WHERE type=? AND site=? AND usr=?$extra_sql";
  while (my $info = $self->{'db'}->select_rows($sql, @params)) {
    my $key;
    if ( $self->{'target'} eq ALLERGIES ) {
      $key = lc join '|', $info->{'brand'}, $info->{'reaction'}, $info->{'severity'}, $info->{'source'};
      $info->{'is_link'} = 1;
    } else { # CURRENT_MEDICATIONS
      $info->{'type'} = 'M';
      $key = lc join '|', $info->{'brand'}, $info->{'doseform'}, $info->{'strength'}, $info->{'qty'}, $info->{'unit'}, $info->{'route'}, $info->{'schedule'};
      $info->{'sched'} = $info->{'schedule'};
      $info->{'cat'} = $info->{'class'} = 0;
    }
    $info->{'type_' . $self->{'target'}} = 1;
    $info->{'checkbox'} = 1;
    $info->{'trash'} = $info->{'num'};
    delete $info->{'num'};
    $qlinfo{$key} = $info;
  }

  my $site = $self->get_site();
  foreach (keys %qlinfo) {
    resolve_codes($qlinfo{$_}, $site);
    $self->process_obsolete_drugs([$qlinfo{$_}], \%obs_list);
  }

  $self->{'quicklist_entries'} = \%qlinfo;
  $self->{'obsolete_drugs'} = \%obs_list;
  return;
}

# Method:  resolve_codes
#
# Purpose: Given a hashref of med/allergy information, resolve provided
#          reaction, severity, source, unit, route, and/or schedule codes to
#          descriptions in PulseCheck (or the HIE tables if appropraite).
#          Resolved codes and descriptions are stored as HTML-escaped key/value
#          pairs in the provided hashref.
#
#          Resolved description is stored in [item]_text (where [item] is the
#            original attribute (eg, reaction, sched, etc.)
#          Resolved code is stored in [item]_sel.
#
# Params:  0: Reference to a hash of med/allergy information
#          1: Site number
#          2: Optional database handle (IBEX::DB object)
#
# Returns: None
sub resolve_codes {
  my $self = shift if _is_mine($_[0]);
  my ($data, $site, $db) = @_;

  $db = _get_db($db);

  if ($data->{'type'} eq ALLERGIES) {
    my $reaction_code = ($data->{'provider'} eq EXTERNAL_SOURCE() ? $data->{'sensitive'} : $data->{'reaction'});

    my $reaction = get_allergy_reaction_name($reaction_code, $site, $db);
    my $severity = get_allergy_severity_name($data->{'severity'}, $site, $db);
    my $source   = get_allergy_source_name($data->{'source'}, $site, $db);

    # For allergies from an external source, if the reaction and severity
    # codes did not resolve to descriptions in the system, fail over to
    # provided descriptions if appropriate.  Without a description,
    # unresolved codes are displayed.
    if ($data->{'provider'} eq EXTERNAL_SOURCE()) {
      if ($reaction eq $data->{'sensitive'} && $data->{'sensitive_desc'} =~ /\S/) {
        $reaction = $data->{'sensitive_desc'};
      }
      if ($severity eq $data->{'severity'} && $data->{'severity_desc'} =~ /\S/) {
        $severity = $data->{'severity_desc'};
      }
    }

    $data->{'reaction_text'} = IBEX::Escape::html_escape($reaction);
    $data->{'reaction_sel'}  = IBEX::Escape::html_escape($reaction_code);
    $data->{'severity_text'} = IBEX::Escape::html_escape($severity);
    $data->{'severity_sel'}  = IBEX::Escape::html_escape($data->{'severity'});
    $data->{'source_text'}   = IBEX::Escape::html_escape($source);
    $data->{'source_sel'}    = IBEX::Escape::html_escape($data->{'source'});

  } elsif ($data->{'type'} eq CURRENT_MEDICATIONS) {
    $data->{'unit_text'}  = IBEX::Escape::html_escape(get_medication_unit_name($data->{'unit'}, $site, $db));
    $data->{'unit_sel'}   = IBEX::Escape::html_escape($data->{'unit'});
    $data->{'route_text'} = IBEX::Escape::html_escape(get_medication_route_name($data->{'route'}, $site, $db));
    $data->{'route_sel'}  = IBEX::Escape::html_escape($data->{'route'});
    $data->{'sched_text'} = IBEX::Escape::html_escape(get_prescription_schedule_name($data->{'sched'}, $site, $db));
    $data->{'sched_sel'}  = IBEX::Escape::html_escape($data->{'sched'});
    if ($data->{'dispense_unit'} =~ /\S/) {
      $data->{'dispense_unit_text'} = IBEX::Escape::html_escape(get_medication_unit_name($data->{'dispense_unit'}, $site, $db));
      $data->{'dispense_unit_sel'}  = IBEX::Escape::html_escape($data->{'dispense_unit'});
    }
  }
  return;
}

# Method:  update_ccd_info
#
# Purpose: Update CCD information
#
# Params:  None
#
# Returns: None
sub update_ccd_info {
  my $self = shift;

  my ($table, $or_clause, @params);
  if ($self->{'target'} eq CURRENT_MEDICATIONS) {
    $table     = 'hie_meds';
    $or_clause = '(drug = ? OR status NOT IN (?, ?))';
    @params    = (VIEWED, FREE_TEXT, ACTIVE, NEW, $self->{'pat'}->{'person'}, $self->get_site(), $self->{'pat'}->{'acctnum'});
  } elsif ($self->{'target'} eq ALLERGIES) {
    $table     = 'hie_alg';
    $or_clause = 'status NOT IN (?, ?, ?)';
    @params    = (VIEWED, ACTIVE, NEW, INACTIVE, $self->{'pat'}->{'person'}, $self->get_site(), $self->{'pat'}->{'acctnum'});
  } else {
    return;
  }

  $self->{'db'}->execute("UPDATE $table SET actionstatus = ? WHERE $or_clause AND person = ? AND site = ? AND acctnum = ?", @params);

  # Count the number of unconfirmed hie_meds/hie_alg records for this person
  my $sql_cnt = "SELECT count(*) as hie_count from $table WHERE person = ? AND actionstatus = ? AND site = ? AND acctnum = ?";
  my $hie_count = $self->{'db'}->select_row($sql_cnt, $self->{'pat'}->{'person'}, UNCONFIRMED, $self->get_site(), $self->{'acctnum'});

  # If the count is zero, get the pat record and switch off the allergies
  # unconfirmed flag
  unless ($hie_count->{'hie_count'}) {
    foreach ('pat', 'hst') {
      my $sql = "SELECT ccd_confirmation,ibex FROM $_ WHERE site=? AND ibex = ?";
      my $res = $self->{'db'}->select_row($sql, $self->get_site(), $self->{'ibex'});
      if ($res->{'ibex'}) {
        my $remove = $self->{'target'};
        if ($res->{'ccd_confirmation'} =~ /$remove/) {
          $res->{'ccd_confirmation'} =~ s/$remove//g;
          $self->{'db'}->execute("UPDATE $_ set ccd_confirmation = ? where site = ? AND ibex = ?", $res->{'ccd_confirmation'}, $self->get_site(), $self->{'ibex'});
        }
        last;
      }
    }
  }

  return;
}

# Method:  update_queue_file
#
# Purpose: Update triage queue file with entered/edited/confirmed/NA'd/
#          activated/inactivated allergy/med alg.num values
#
# Params:  0: Reference to a hash of org table information with the following:
#             - root
#             - gottriadt
#          1: ibex number
#          2: Reference to a hash of alg.nums
#
# Returns: None
#
sub update_queue_file {
  my( $org, $ibex, $nums) = @_;

  return unless ( $org->{'gottriadt'} eq 'Y' );

  foreach my $file_type ( '1s_' , '1t_' ) {
    my $queue_file = join( $IBEX::DIR, $org->{'root'}, 'link', 'tri', $file_type . $ibex );

    # Add current queue file content to provided queue file content
    my ($qf, %file_content);
    if ( -e $queue_file ) {
      open $qf, '+<', $queue_file;
      while ( <$qf> ) {
        chomp $_;
        $file_content{$_}++;
      }
    } else {
      # Write out new queue file
      open $qf, '>', $queue_file;
    }

    # In case the file was deleted between the initial read and now,
    # recreate it
    unless(-e $queue_file) {
      open $qf, '>', $queue_file;
      %file_content = ();
    }

    foreach (keys %{$nums}) {
      next if exists $file_content{$_} || $_ !~ /\S/;
      seek($qf, 0, 2);
      if ( $nums->{$_} ) {
      	$nums->{$_} =~ s/\n//g;
      }
      print $qf ($file_type eq '1t_' ? $_ : $nums->{$_}), "\n";
      $file_content{$_}++;
    }
    close $qf;
  }

  return;
}

# Method:  _add_error
#
# Purpose: Store errors
#
# Params:  0: Error type constant
#          1: Database error text (IBEX::_smart_error object's text()
#             return from IBEX::DB)
#          2: SQL executed when error occurred (if applicable)
#          3: Parameters passed for placeholders in SQL
#
# Returns: None
sub _add_error {
  my $self = shift if _is_mine($_[0]);
  my ($error_type, $db_error, $sql, $params) = @_;

  push(@_errors,
    {
      'type'   => $error_type,
      'error'  => $db_error,
      'sql'    => ($sql =~ /\S/ ? $sql : ''),
      'params' => (ref $params eq ref [] ? $params : []),
      'line'   => (caller())[2],
    }
  );

  return;
}

# Method:  _best_match
#
# Purpose: Find the name from the list of available names that most closely matches
#          the supplied name. Uses recursion to match the longest portion of the name
#          possible.
#
# Params:  0: The entered name
#          1: reference to an array of available names
#          3: the character position to check (empty or 0 on the initial call)
#
# Returns: Chart comment
sub _best_match {
  my $match_name = shift;
  my $match_list = shift;
  my $match_depth = shift;

  my $match_part = (split ' ', lc $match_name)[$match_depth];

  return unless $match_part;

  my @possible_matches;
  foreach(@{$match_list}) {
    my $part = (split ' ', lc $_)[$match_depth];
    return $_ if $match_depth && ! $part; # use the shortest exact match possible
    next if lc $match_part ne lc $part;
    push @possible_matches, $_;
  }
  return unless  @possible_matches;

  $match_depth++;
  my $best_match = _best_match ( $match_name, \@possible_matches, $match_depth );
  return $best_match if $best_match;

  my $short_match = $possible_matches[0];
  for ( @possible_matches ) {
    $short_match = $_ if length $_ < length $short_match;
  }
  return $short_match;
}


# Method:  _build_chart_comment
#
# Purpose: Given a reference to a hash of alg/med information, build the comment
#          that should appear for that entry in the chart (includes entered
#          brand/cat/class, which is not present in the comment on ibex1s.
#
# Params:  0: Reference to a hash of alg/med information, containing the following
#             keys: entered_name, cmt, alg_drug_id, cat
#
# Returns: Chart comment
sub _build_chart_comment {
  my $info = shift;

 return $info->{'cmt'} if $info->{'drug'} eq FREE_TEXT;

  my @cmt_head;
  if ($info->{'entered_parent_name'} =~ /\S/ && lc $info->{'entered_parent_name'} ne lc $info->{'parent_name'}) {
    push @cmt_head, 'Entered brand: ' . $info->{'entered_parent_name'};
  }
  if ($info->{'entered_name'} =~ /\S/ && lc $info->{'entered_name'} ne lc $info->{'name'} && $info->{'cmt'} !~ /^Entered (?:brand|class|category)/) {
    push @cmt_head, 'Entered '. ($info->{'alg_drug_id'} ? ( $info->{'parent_name'} ? 'component' : 'brand' ) : $info->{'cat'} > 0 ? 'category' : 'class') . ': ' . $info->{'entered_name'};
  }
  push @cmt_head, $info->{'cmt'} if $info->{'cmt'};
  return join ( ' -- ', @cmt_head );
}

# Method:  _chart_info
#
# Purpose: Given current med/allergy information, create the pipe-delimited
#          line of data used by chart_alg_med to write to the chart.
#
# Params:  0: Entry type (CURRENT_MEDICATIONS/ALLERGIES)
#          1: alg.num value
#          2: Site number
#          3: DB handle
#          4: Current med information hash reference
#          5: Reject flag - Included if user is rejecting the alg/current med
#
# Returns: Pipe-delimited scalar intended to be split apart by chart_alg_med
sub _chart_info {
  my ($type, $num, $site, $db, $info, $reject) = @_;

  my %chart_info = (
    'user'          => $info->{'user'},
    'num'           => $num,
    'name'          => $info->{'name'},
    'doseform'      => $info->{'doseform'},
    'alt_name'      => $info->{'alt_name'},
    'parent_name'   => $info->{'parent_name'},
    'reason'        => $info->{'reason'},
    'for_chart'     => $info->{'for_chart'},
    'comment_first' => $info->{'comment_first'},
    'original_cmt'  => $info->{'original_cmt'},
    'cmt'           => _build_chart_comment($info) . ( $reject ? ' ' . REJECTED_TEXT : '' ),
  );
  if ($type eq CURRENT_MEDICATIONS) {
    $chart_info{'name'}   = get_printed_drug_name ( $info );
    $chart_info{'dose'}   = $info->{'dose'} . ' ' . get_medication_unit_name($info->{'unit'}, $site, $db);
    $chart_info{'route'}  = get_medication_route_name($info->{'route'}, $site, $db);
    $chart_info{'sched'}  = get_prescription_schedule_name($info->{'sched'}, $site, $db);
    $chart_info{'taken'}  = $info->{'taken'};

  } else { # ALLERGIES
    # Only allergies need to set this status, to pass back to chart_alg_med so
    # that it knows to write an inactive line to the chart. Current Meds do not
    # behave this way.
    $chart_info{'status'}   = ($info->{'status'} eq INACTIVE ? INACTIVE : '');

    $chart_info{'reaction'} = get_allergy_reaction_name($info->{'reaction'}, $site, $db);
    $chart_info{'severity'} = get_allergy_severity_name($info->{'severity'}, $site, $db);
    $chart_info{'source'}   = get_allergy_source_name($info->{'source'}, $site, $db);
  }

  return ( \%chart_info );
}

# Method:  _class_cat_check
#
# Purpose: Determine if provided allergy class and category information matches
#          information in the drug database, and convert it if not, storing the
#          appropriate and entered class or category name.
#
# Params:  0: Reference to allergy/medication information and arguments hash
#
# Returns: None
sub _class_cat_check {
  my $args = shift;

  my $drugdb = IBEX::DrugDB->new($args->{'org'}, $args->{'db'});

  my $where = 'cat=?';
  my $cat = $args->{'cat'} || 0;

  my @params = ($cat);
  my ($search_type, $search_val);

  if ($args->{'cat'} > 0) {
    $args->{'class'} = 0;
    $search_val = $cat;
    $search_type = IBEX::DrugDB::ALLERGY_CAT();
  }
  elsif ($args->{'class'} > 0) {
    $where .= ' AND class=?';
    push @params, $search_val = $args->{'class'};
    $search_type = IBEX::DrugDB::ALLERGY_CLASS();
  }
  else {
    return;
  }

  my $alg_name = $drugdb->get_allergy_name_by_id($search_type, $search_val);

  # Cat/class not in the Drug database - make it free text
  if ($alg_name !~ /\S/) {
    $args->{'entered_name'} = $args->{'name'} unless $args->{'entered_name'};
    _convert_to_freetext($args);
    return;
  }

  return if lc $args->{'name'} eq lc $alg_name;

  my $sql = 'SELECT alg_name,alt_name FROM ibex..alg_picklist WHERE site=? AND '.$where;
  my $pl_info = $args->{'db'}->select_row($sql, $args->{'org'}->{'algpicklistcs'}, @params);
  if (lc $args->{'name'} eq lc $pl_info->{'alt_name'} && lc $pl_info->{'alg_name'} eq lc $alg_name) {
    # if the interface sends in an alt_name as a class/cat allergy name, use the real name
    # and store the alt_name in the appropriate fields
    $args->{'alt_name'} = $args->{'entered_name'} = $args->{'name'};
    return;
  }

  # Supply the proper name to the entry
  $args->{'entered_name'} = $args->{'name'} unless $args->{'entered_name'};
  $args->{'name'} = $alg_name;

  return;
}

# Method:  _codeset_lookup
#
# Purpose: Lookup a codeset value or list of values for options.
#
# Params:  0: Reference to a hash of arguments:
#             'type'   => idx.type value to use for lookup
#             'fields' => Reference to a list of fields to use for the returned
#                         value, in the order that the fields should be checked
#          1: Optional idx.id value (not required when getting options list)
#          2: The current site (used to determine code sharing site for
#             idx.type value)
#          3: Optional database handle
#
# Returns: If requesting an array, returns a list of codeset options.
#          Otherwise returns the idx.name/misc/misc2 value requested based on
#          the parameters provided.
sub _codeset_lookup {
  my $args = shift;
  my $self = shift if _is_mine($_[0]);
  my $identifier = shift unless (exists $args->{'return'} && ref $args->{'return'} eq ref []);
  my($site, $db) = @_;

  # Create initial codeset cache structure for this site unless it has been
  # done already.
  unless(exists $codesets{$site}) {
    $codesets{$site} = {
      'shares' => {},
      'types'  => {
        $args->{'type'} => {
          'options' => [],
          'rows' => {},
        }
      },
    };

    $db = _get_db($db);
    my $sql = "SELECT " . join(',', values(%{CODESHARES()})) . " FROM org WHERE site=?";
    $codesets{$site}->{'shares'} = $db->select_row($sql, $site);

    # Create the SELECT 'options' lists and name cross references used by the
    # calling routines
    $sql =
      "SELECT type,id,name,misc,misc2 FROM idx WHERE (" . join(" OR ",
        map
          { "(type='$_' AND site=" . $codesets{$site}->{'shares'}->{CODESHARES()->{$_}} . ")" }
          keys(%{CODESHARES()})) .
      ") AND status=? ORDER BY misc2,name";

    while (my $idx = $db->select_rows($sql, ACTIVE)) {
      $codesets{$site}->{'types'}->{$idx->{'type'}}->{'rows'}->{$idx->{'id'}} = $idx;
      push @{$codesets{$site}->{'types'}->{$idx->{'type'}}->{'options'}}, $idx;
    }
  }

  # TODO: I hate all of this and it is only here for backwards compatibility
  # with programs that are accessing object attributes to display values from
  # these lists/hashes.  The goal here is to eventually have one %codesets
  # hash that can store data from multiple sites and run everything through
  # this routine to do lookups.
  if ($self) {
    foreach my $attr (keys(%{ATTRIBUTE_MAPPING()})) {
      last if exists $self->{$attr};
      my $name_field = ($attr eq 'unit_print' ? 'misc' : 'name');
      my $options_attr = $attr;
      $options_attr =~ s/_.+$/_options/;

      my $cache = $codesets{$site}->{'types'}->{ATTRIBUTE_MAPPING()->{$attr}};
      $cache->{'options'} = [] unless exists $cache->{'options'};
      $self->{$options_attr} = $cache->{'options'};

      $cache->{'rows'} = {} unless exists $cache->{'rows'};
      my %h;
      foreach my $r (values(%{$cache->{'rows'}})) {
        $h{$r->{'id'}} = $r->{$name_field} || $r->{'name'};
      }
      $self->{$attr} = \%h;
    }
  }

  # Default list of fields used to determine value
  unless(exists $args->{'fields'} && ref $args->{'fields'} eq ref []) {
    $args->{'fields'} = ['name'];
  }

  my $cache = $codesets{$site}->{'types'}->{$args->{'type'}};

  # Returning a list - this is for options
  if(exists $args->{'return'} && ref $args->{'return'} eq ref []) {
    my @options;
    foreach(@{$cache->{'options'}}) {
      push(@options, {'id' => $_->{'id'}, 'name' => $_->{$args->{'fields'}->[0]}});
    }
    return @options;

  # Returning a single description
  } elsif ($identifier =~ /\S/) {
    $identifier = IBEX::Escape::html_unescape($identifier);
    my $row = $cache->{'rows'}->{$identifier};
    if (ref $row eq ref {}) {
      foreach(@{$args->{'fields'}}) {
        return $row->{$_} if ($row->{$_} =~ /\S/);
      }
    }
    return $identifier;
  }

  return '';
}

# Method:  _convert_to_freetext
#
# Purpose: Change allergy/med values to values required in order for the
#          entry to be considered free text.
#
# Params:  0: Reference to allergy/medication information hash
#
# Returns: None
sub _convert_to_freetext {
  my $args = shift;
  @{$args}{'rxcui', 'parent_rxcui', 'ndc', 'form_id', 'class', 'cat', 'drug', 'alg_drug_id', 'parent_id'} = ( 0, 0, '', 0, 0, 0, FREE_TEXT, '', '');

  return;
}

# Method:  _default_values
#
# Purpose: Make sure that columns used for entries are defaulted to specific
#          values if the current value is NULL/empty string.
#
# Params: 0: Reference to allergy/medication information ahsh
#
# Returns: None
sub _default_values {
  my $args = shift;

  foreach my $col ('rxcui', 'form_id', 'class', 'cat', 'form_id') {
    $args->{$col} ||= 0;
  }
  foreach my $col ('ndc', 'drug', 'alg_drug_id') {
    $args->{$col} ||= '';
  }

  return;
}



# Method:  _enter_hie_info
#
# Purpose: Store the information in the hie_alg table
#
# Params:  0: Name of table where data will be inserted
#          1: IBEX::DB object
#          2: Hash reference to the table field names and values to be stored
#
# Returns: 0 for insert failure, 1 for success
sub _enter_hie_info {
  my ($table, $db, $info) = @_;

  my $sql = 'INSERT INTO ' . $table . ' (' . join(',', keys %{$info}) . ') VALUES (' . join(',', (('?') x keys %{$info})) . ')';
  my @params = values %{$info};
  $db->execute($sql, @params);

  my $err = $db->error();
  if ($err) {
    _add_error(DB_INSERT_FAILURE, $err->text(), $sql, \@params);
    _transaction_fail(18, $info);
    return 0;
  }

  return 1;
}

# Method:  _full_drug_name
#
# Purpose: Append alternate name and parent name to a given drug name,
#          if applicable.
#
# Params:  0: The base drug name
#          1: Reference to a hash of additional information, possibly
#             containing alternate name (alt_name) and parent name
#             (parent_name)
#
# Returns: The new, full name
sub _full_drug_name {
  my ($name, $info) = @_;

  my $new_name = $name;
  my $alt_name = $info->{'alt_name'} =~ /\S/ ? " ($info->{'alt_name'})" : '';

  if ($info->{'parent_name'} && lc $info->{'parent_name'} ne lc $name) {
    $new_name .= " [From: $info->{'parent_name'}$alt_name]";
  } else {
    $new_name .= $alt_name;
  }

  return $new_name;
}

# Method:  _get_db
#
# Purpose: Conditionally allocate a database handle
#
# Params:  0: Database handle which may or may not be an IBEX::DB object
#
# Returns: IBEX::DB database handle
sub _get_db {
  my $db = shift;

  $db = IBEX::DB->allocate($db) unless ($db && ref $db eq 'IBEX::DB');

  return $db;
}

# Method:  _get_db_and_org
#
# Purpose: Get an IBEX::DB database handle an an org table information hashref
#          containing information required by this module.
#
# Params:  0: Database handle which may or may not be an IBEX::DB object
#          1: Org table information hashref
#
# Returns: Two items: An IBEX::DB database handle and an org table information
#          hashref
sub _get_db_and_org {
  my ($site, $db, $org) = @_;

  $db = _get_db($db);
  $org = _get_org($site, $db, $org);

  return ($db, $org);
}

# Method:  _get_org
#
# Purpose: Get an org table information hashref that contains information
#          required by this module.
#
# Params:  0: Site number
#          1: IBEX::DB database handle
#          2: Org table information hashref
#
# Returns: Org table information hashref
sub _get_org {
  my ($site, $db, $org) = @_;

  # If we didn't get an org table information hashref, pull all columns for
  # the specified site
  if (ref $org ne ref {}) {
    unless(exists $org_cache{$site}) {
      $org_cache{$site} = $db->select_row("SELECT * FROM org WHERE site=?", $site);
    }

  # Otherwise conditionally look up required columns that might be missing
  } else {
    unless ($org->{'root'}) {
      $org->{'root'} = $db->select_row('SELECT root FROM org WHERE site=?', 1)->{'root'};
    }
    unless ($org->{'opts'}) {
      $org->{'opts'} = $db->select_row('SELECT opts FROM org WHERE site=?', $site)->{'opts'};
    }
    $org_cache{$site} = $org;
  }

  unless(exists $org_cache{$site}->{'org_opts'}) {
    $org_cache{$site}->{'org_opts'} = IBEX::OrgOptions->new($org_cache{$site}->{'opts'});
  }

  return $org_cache{$site};
}

# Method:  _is_mine
#
# Purpose: Determine if a provided argument's reference is part of this
#          package or a child of this package
#
# Params:  0: Reference to test
#
# Returns: True if object reference is from this class, a child class, or
#          an older class that has become part of this class or been
#          renamed.
sub _is_mine {
  my $item = shift;

  return ref($item) =~ /^(?:${\__PACKAGE__}|IBEX::DRUG|IBEX::ALG_MED)/i;
}

# Method:  _name_brand_check
#
# Purpose: Determine if provided drug information matches information in the
#          drug database, and convert it if not, storing generic and entered
#          brands.
#
# Params:  0: Reference to allergy/medication information and arguments hash
#
# Returns: None
sub _name_brand_check {
  my $args = shift;
  my $name = shift;
  my $id   = shift;
  my $entered_name = shift;
  my $entered_drug_id = shift;

  my $check_drug = $args->{$id};

  my $name_field = $args->{'type'} eq ALLERGIES ? 'alg_name' : 'brand';
  my $table = $args->{'type'} eq ALLERGIES ? 'alg_picklist' : 'med_picklist';
  my $cs_site =  $args->{'type'} eq ALLERGIES ? $args->{'org'}->{'algpicklistcs'} : $args->{'org'}->{'currentmedspicklistcs'};

  $args->{'cat'} = $args->{'class'} = 0;

  if ( $args->{'type'} eq CURRENT_MEDICATIONS || $id eq 'parent_id' || ( $id eq 'alg_drug_id' && ! $args->{'parent_name'} ) ) {
    # if the name entered is a valid alt_name, assign the name/alt_name info appropriately
    my $cs_site =  $args->{'type'} eq ALLERGIES ? $args->{'org'}->{'algpicklistcs'} : $args->{'org'}->{'currentmedspicklistcs'};
    unless (exists($drug_picklist{$args->{'type'}}->{$cs_site}->{$args->{$name}})) {
      my $sql = "SELECT $name_field FROM ibex..$table WHERE site=? AND alt_name=?";
      my $res = $args->{'db'}->select_rows( $sql, $cs_site, $args->{$name} );
      if ( $res->{$name_field} ) {
        $drug_picklist{$args->{'type'}}->{$cs_site}->{$args->{$name}} = $res->{$name_field};
      }
    }
    if ( $drug_picklist{$args->{'type'}}->{$cs_site}->{$args->{$name}} =~ /\S/ ) {
      $args->{'alt_name'} = $args->{$entered_name} = $args->{$name};
      $args->{$name} = $drug_picklist{$args->{'type'}}->{$cs_site}->{$args->{$name}};
      $args->{$id} = $drug_picklist{$args->{'type'}}->{$cs_site}->{$args->{$name}};
    }
  }

  my $lc_name = lc $args->{$name};

  # get the drug information that best matches the appropriate entered name to the available med_name
  my $drug_info = _get_drug_info($args,  $id, $args->{$id}, $name );
  unless ( $drug_info ) {
    _convert_to_freetext($args);
    return;
  }

  my ( %info, %convert_info, $med_info, $active );
  for my $sel ( @{$drug_info} ) {
    # return if $lc_name eq lc $sel->{'long_brand'};
    return if $lc_name eq lc $sel->{'brand'};
    return if $lc_name eq lc $sel->{'med_name'};
    return if $lc_name eq lc $sel->{'alg_name'};
    return if $lc_name eq lc $sel->{'active'};

    $info{$sel->{'alg_name'}}   = $sel;
    $info{$sel->{'med_name'}}   = $sel;
    $info{$sel->{'brand'}}      = $sel;
    $info{$sel->{'long_brand'}} = $sel;
    $med_info = $sel if $sel->{$id} = $check_drug;
    $active = $sel if $sel->{'active'};
  }

  my $sel;
  if ( %info ) {
    my $best_match = _best_match( $args->{$name}, [ keys %info ] );
    if ( $best_match && exists $info{$best_match} ) {
      $sel = $info{$best_match};
    } elsif ( $active ) {
      $sel = $active;
    } elsif ( $med_info ) {
      $sel = $med_info;
    }

    $args->{$entered_name} = $args->{$name} unless $info{'entered_name'};
    $args->{$name} = $sel->{$name_field};
    $args->{$id} = $sel->{$id};
    $args->{'med_name'} = $sel->{'med_name'};
    $args->{'med_drug_id'} = $sel->{'med_drug_id'};

    return;
  }

  _convert_to_freetext($args);
  return;
}

# Method:  _set_ibex_hst
#
# Purpose: Internal method to collect the patient's ibex numbers from prior
#          visits
#
# Params:  None
#
# Returns: None
sub _set_ibex_hst {
  my ($self) = @_;

  # Might need to find patient-identifying information
  unless (exists $self->{'medrec'} && exists $self->{'person'} && exists $self->{'acctnum'}) {
    foreach my $table ('pat', 'hst') {
      my $sql = "SELECT ibex, medrec, person, acctnum FROM $table WHERE ibex = ? AND site = ?";
      my $res = $self->{'db'}->select_row($sql, $self->get_ibex(), $self->get_site());
      if ($res->{'ibex'} =~ /\S/) {
        $self->{'medrec'}  = $res->{'medrec'}  if $res->{'medrec'}  =~ /\S/;
        $self->{'person'}  = $res->{'person'}  if $res->{'person'}  =~ /\S/;
        $self->{'acctnum'} = $res->{'acctnum'} if $res->{'acctnum'} =~ /\S/;
        last;
      }
    }
  }

  if ($self->{'medrec'} =~ /\S/ && $self->{'target'} eq CURRENT_MEDICATIONS) {
    my $sql_hst = "SELECT TOP 10 ibex FROM hst WHERE medrec=? AND site=? AND ibex<? ORDER BY ibex DESC";

    # Only go back 10 visits
    while (my $ibex = $self->{'db'}->select_rows($sql_hst, $self->get_medrec(), $self->get_site(), $self->get_ibex())) {
      push @{ $self->{'ibex_hst'} }, $ibex->{'ibex'};
    }
  }

  return;
}

# Method:  _set_interface_arguments
#
# Purpose: For interfaces.  When operating on allergies, force operation on the
#          most recent visit.  When operating on allergies or meds, look up an
#          alg.num value for entry if necessary
#
# Params:  0: Arguments hash ref
#             'db'            - database handle
#             'site'          - site id
#             'type'          - type allergy or current med
#             'user'          - user id
#             'drug'          - alg.drug value
#             'name'          - alg.name value
#             'no_num_lookup' - If set, this routine does not try to match
#                               alg.drug/alg.name to an entry on the patient
#
#             Note that to find correct visit, either ibex or medrec must be
#             provided.
#             'ibex'       - (optional) ibex number
#             'medrec'     - (optional) medical record number
#
# Returns: None
sub _set_interface_arguments {
  my $args = shift;

  convert_alg_info($args);

  return if $args->{'user'};


  if ( $args->{'type'} eq ALLERGIES || $args->{'type'} eq CURRENT_MEDICATIONS ) {
    $args->{'user'} = 0;

    if ($args->{'ibex'} =~ /\S/ && $args->{'medrec'} !~ /\S/) {
      foreach('hst', 'pat') {
        my $res = $args->{'db'}->select_row("SELECT medrec FROM $_ WHERE ibex=? AND site=?", $args->{'ibex'}, $args->{'site'});
        if ($res->{'medrec'} =~ /\S/) {
          $args->{'medrec'} = $res->{'medrec'};
          last;
        }
      }
    }

    if ( $args->{'medrec'} =~ /\S/ ) {
      my @most_recent_visit = most_recent_visit($args->{'db'}, $args->{'site'}, $args->{'medrec'});
      if ($args->{'type'} eq ALLERGIES || ($args->{'type'} eq CURRENT_MEDICATIONS && $args->{'ibex'} !~ /\S/)) {
        $args->{'ibex'} = $most_recent_visit[0] if $most_recent_visit[0] =~ /\S/; ## ibex number
      }
      $args->{'hst_pat'} = $most_recent_visit[1]; ## table used to find ibex number
    }
  }

  if (!$args->{'no_num_lookup'} && !$args->{'num'}) {
    $args->{'status'} = ACTIVE unless $args->{'status'};
    my $alg_info = alg_lookup($args);
    $args->{'num'} = $alg_info->{'num'};
  }

  return;
}

# Method:  _set_medrecon_flag
#
# Purpose: Internal method to set the pat/hst medrecon_needed column value to
#          represent the status of medication reconciliation for a patient.
#
# Params:  0: Arguments hash reference
#          1: Force val - If the calling routine knows what the status should
#             be, this value can be provided to avoid some database lookups.
#
# Returns: None
sub _set_medrecon_flag {
  my ($args, $force_val) = @_;

  return unless $args->{'type'} eq CURRENT_MEDICATIONS;

  my $update = "UPDATE $args->{'hst_pat'} SET medrecon_needed = ? WHERE ibex = ? AND site = ?";
  if (defined $force_val) {
    $args->{'db'}->execute($update, $force_val, $args->{'ibex'}, $args->{'site'});
  } else {
    my $sql = 'SELECT COUNT(*) AS cnt FROM alg WHERE type=? AND ibex=? AND status=? AND site=? AND nonmed=?';
    my $med_cnt = $args->{'db'}->select_row($sql,
      CURRENT_MEDICATIONS, $args->{'ibex'}, ACTIVATE, $args->{'site'}, '')->{'cnt'};

    my $already_recon = $args->{'db'}->select_row($sql . ' AND recstat IS NOT NULL',
      CURRENT_MEDICATIONS, $args->{'ibex'}, ACTIVATE, $args->{'site'}, '')->{'cnt'};

    # If there are no medications that need reconcilation set medrecon_needed = ''
    if ( $med_cnt == 0 ) {
      $args->{'db'}->execute($update, '', $args->{'ibex'}, $args->{'site'});

    # If there are medications that need reconcilation set medrecon_needed = 'Y'
    } elsif ( $med_cnt > $already_recon ) {
      $args->{'db'}->execute($update, 'Y', $args->{'ibex'}, $args->{'site'});

    # If there are no medications that need reconcilation and reconcilation
    # has been done set medrecon_needed = 'N'
    } elsif ( $med_cnt == $already_recon ) {
      $args->{'db'}->execute($update, 'N', $args->{'ibex'}, $args->{'site'});
    }
  }

  return;
}

# Method:  _sort_statuses
#
# Purpose: arranges the hie_alg or alg table data by the parameter specs
#
# Params:  0: Array reference of array references of statuses to be returned
#               example: [['A', 'N'], ['H']] makes all active and new allergies
#                        to be listed together and all held allergies to be
#                        listed together and all remaining put in a list
#          1: Table name you wish to sort
#
# Returns: Array reference of array reference containing a hash reference of
#          allergies from the hie_alg or alg tables
sub _sort_statuses {
  my ($self, $arrange, $table) = @_;

  my ($unknown, $final_sort);
  my %seen;
  foreach my $arg (@{$arrange}) {
    my $sub_sort = [];
    foreach my $arg1 (@{$arg}) {
      foreach my $alg (@{ $self->{$table} }) {
        unless (exists $seen{"$alg->{'num'}$alg->{'hie_num'}"}) {
          if ($alg->{'status'} eq $arg1) {
            push @{$sub_sort}, $alg;
            ++$seen{"$alg->{'num'}$alg->{'hie_num'}"};
          } elsif ( !grep { $alg->{'status'} eq $_ } @{HIE_STATUSES()} ) {
            push @{$unknown}, $alg;
            ++$seen{"$alg->{'num'}$alg->{'hie_num'}"};
          }
        }
      }
    }
    push @{$final_sort}, $sub_sort;
  }

  push @{$final_sort}, $unknown ? $unknown : [];

  return $final_sort;
}

# Method:  _transaction_commit
#
# Purpose: After all changes for a transaction are complete, this routine
#          commits the changes to the database and finalizes the chart write
#
# Params:  hash reference with the following key/value pairs
#          db              - database handle
#          ibex            - patient ibex number
#          site            - patient site number
#          user            - user number
#          org             - org table information hash reference
#          nct_fh          - open, locked chart file handle
#          emr             - IBEX::EMR object for chart file
#          start_trans     - flag indicating a transaction has been started
#
# Returns: Boolean for success/failure.  Sets errors when available.  Calling
#          routines should handle this return accordingly and check errors.
sub _transaction_commit {
  my $args = shift;

  # A transaction has not started - we can't commit it
  return 1 unless $args->{'start_trans'};

  # Remove IBEX::EMR object if present
  delete $args->{'emr'} if $args->{'emr'};

  # Commit and check for errors.  Store errors if available.  If commit is
  # successful, remove the start_trans flag and call on_chart_write if this
  # action came from a user.
  $args->{'db'}->execute('COMMIT');
  my $err = $args->{'db'}->error();
  if ($err) {
    _add_error(TRANSACTION_COMMIT_FAILURE, $err->text());
    return _transaction_fail(19, $args, 1);
  } else {
    delete $args->{'start_trans'};

    if ($args->{'user'}) {
      require 'lib34.ibx';
      IBEX::CHART::on_chart_write(@{$args}{'db','ibex','user','site','org'});
    }

    return 1;
  }
}

# Method:  _transaction_fail
#
# Purpose: Process a transaction start failure
#
# Params:  0: hash reference with the following key/value pairs
#             db              - database handle
#             ibex            - patient ibex number
#             site            - patient site number
#             nct_fh          - open, locked chart file handle
#             emr             - IBEX::EMR object for chart file
#             start_trans     - flag indicating a transaction has been started
#          1: Boolean flag to not throw editchecks
#
# Returns: Depends on $IBEX::AUTH::USER.  If user is logged in, throws an edit
#          check unless the second param is provided and true.  If a user is
#          not logged in, returns 0 and the interface has to handle the failure
sub _transaction_fail {
  my ($id, $args, $no_editcheck) = @_;

  # Remove IBEX::EMR object if present
  delete $args->{'emr'} if $args->{'emr'};

  my $error = get_last_error();
  clear_errors();
  IBEX::Utils::dtfl(
    'IBEX::AlgMed - ' . $error->{'type'} . "\n" . $error->{'sql'},
    $error->{'error'},
    $args->{'root'},
    $args->{'site'},
    $error->{'params'} );

  if ($args->{'start_trans'}) {
    my $err;
    $args->{'db'}->execute('ROLLBACK');
    $err = $args->{'db'}->error();
    if ($err) {
      _add_error(TRANSACTION_ROLLBACK_FAILURE, $err->text());
    } else {
      delete $args->{'start_trans'};
    }
  }

  if ($IBEX::AUTH::USER && !$no_editcheck) {
    require 'lib14.ibx';
    my $drs = $args->{'db'}->select_row("SELECT * FROM drs WHERE num=?", $IBEX::AUTH::USER);
    my $error = $args->{'error_message'} || DB_OPERATION_FAIL_MESSAGE();
    IBEX::HEADER::editcheck($drs, $args->{'org'}, 0, [$error . ' - ' . $id . ' - ' .(caller())[2]]);
  } else {
    return 0;
  }
}

# Method:  _transaction_start
#
# Purpose: Attempt to open and lock the patient's chart, and start a SQL
#          transaction for database changes.
#
# Params:  hash reference with the following key/value pairs
#          db              - database handle
#          ibex            - patient ibex number
#          site            - patient site number
#          start_trans     - flag indicating a transaction has been started
#
# Returns: Boolean for success/failure.
sub _transaction_start {
  my $args = shift;

  # Already in a transaction - don't start another
  return if $args->{'start_trans'};

  require IBEX::EMR;
  # Get chart content now, before the transaction locks the chart for appending
  $args->{'emr'} = IBEX::EMR->new($args->{'site'}, $args->{'ibex'});

  if (!$args->{'emr'}) {
    _add_error(CANNOT_ACCESS_CHART, CANNOT_ACCESS_CHART_MESSAGE);
    return 0;
  } else {
    $args->{'db'}->execute('BEGIN TRANSACTION');
    my $err = $args->{'db'}->error();
    if ($err) {
      _add_error(TRANSACTION_START_FAILURE, $err->text());
      return 0;
    } else {
      $args->{'start_trans'} = 1;
    }
  }

  return 1;
}

# Method:  _update_alg_audit_table
#
# Purpose: Update alg_audit table
#
# Params:  hash reference/hash with the following key/value pairs
#          db              - database handle
#          num             - alg.num
#          hie_num         - hie_alg.num
#          ibex            - patient ibex number
#          action_taken    - action taken
#          external        - flag to indicate that it is not a PulseCheck allergy
#          previous_values - hash reference to the values from the alg table before an edit or delete is done
#          previous_visit  - whether and add was done by a confirm from a previous visit
#          newmedrec       - patient's new med rec number
#          oldmedrec       - patient's old med rec number
#          user            - user performing action (used to override usr/
#                            usrchg value found in alg row)
#
# Returns: None
sub _update_alg_audit_table {
  my ($params) = @_;

  $params->{'db'} = _get_db($params->{'db'});

  my( $sql_alg, $alg_num );
  if ( exists $params->{'external'} && $params->{'external'} && $params->{'action_taken'} eq REJECTED_TEXT ) {
    $sql_alg = 'SELECT num, name, site, comment AS cmt, actionstatus, sensitive_desc, severity_desc, sensitive, severity, source, status
                FROM hie_alg WHERE num=?';
    $alg_num = $params->{'hie_num'};
  } else {
    $sql_alg = 'SELECT num, name, ibex, usrchg, status, site, cmt, unit, route, sched, dose, taken, recstat,
                       recnotes, actionstatus, reaction, severity, source, inactivation_reason, usr, type, alt_name, parent_name
                FROM alg WHERE num=?';
    $alg_num = $params->{'num'};
  }

  my $ref_alg;
  if ( $params->{'action_taken'} eq DELETED_TEXT ) {
    $ref_alg = $params->{'previous_values'};
  } else {
    $ref_alg = $params->{'db'}->select_row( $sql_alg, $alg_num );
  }
  return 1 unless $ref_alg->{'num'};

  $ref_alg->{'provider'} = EXTERNAL_SOURCE if exists $params->{'external'} && $params->{'external'};
  my %copy_ref_alg = %{$ref_alg};
  resolve_codes( \%copy_ref_alg, $ref_alg->{'site'}, $params->{'db'} );
  if (exists $params->{'previous_values'} && $params->{'previous_values'}) {
    resolve_codes( $params->{'previous_values'}, $ref_alg->{'site'}, $params->{'db'} );
  }

  # Update action if inactivating allergy and a reason was given
  my @action_taken;
  if ( $params->{'action_taken'} eq INACTIVATED_TEXT && $ref_alg->{'inactivation_reason'} =~ /\S/ ) {
    $ref_alg->{'action_info'} = "Reason: $ref_alg->{'inactivation_reason'}";
  } elsif ( $params->{'action_taken'} eq EDITED_TEXT ) {
    my @flds = (
      {'key' => 'reaction_text', 'label' => 'Reaction'},
      {'key' => 'severity_text', 'label' => 'Severity'},
      {'key' => 'source_text',   'label' => 'Source'},
      {'key' => 'cmt',           'label' => 'Comment'},
    );
    foreach (@flds) {
      my $key = $_->{'key'};
      next if (lc $params->{'previous_values'}->{$key} eq lc $copy_ref_alg{$key});
      my $message;
      if ($params->{'previous_values'}->{$key} !~ /\S/ && $copy_ref_alg{$key} =~ /\S/) {
        $message = "'$copy_ref_alg{$key}' added";
      } elsif ($params->{'previous_values'}->{$key} =~ /\S/ && $copy_ref_alg{$key} !~ /\S/) {
        $message = "'$params->{'previous_values'}->{$key}' removed";
      } else {
        $message = "'$params->{'previous_values'}->{$key}' changed to '$copy_ref_alg{$key}'";
      }
      push @action_taken, "$_->{'label'}: $message";
    }
    $ref_alg->{'action_info'} = join ', ', @action_taken;
  }

  if ( $params->{'newmedrec'} != $params->{'oldmedrec'} ||
       ( exists $params->{'newmedrec'} && exists $params->{'oldmedrec'} && $params->{'newmedrec'} !~ /\S/ && $params->{'oldmedrec'} !~ /\S/ ) ) {
    $ref_alg->{'action_info'} = MEDREC_CHANGED_TEXT;
  }

  # For allergy reaction, severity, and source, store the resolved values instead of the codes
  $ref_alg->{'reaction'} = IBEX::Escape::html_unescape($copy_ref_alg{'reaction_text'});
  $ref_alg->{'severity'} = IBEX::Escape::html_unescape($copy_ref_alg{'severity_text'});
  $ref_alg->{'source'}   = IBEX::Escape::html_unescape($copy_ref_alg{'source_text'});

  # Determine user that entry should be attributed to
  $ref_alg->{'usr'} = (exists $params->{'user'} ? $params->{'user'} : ($ref_alg->{'usrchg'} || $ref_alg->{'usr'} || 0));
  $ref_alg->{'date'} = IBEX::Time::timestamp();

  $ref_alg->{'action_taken'} = $params->{'action_taken'};
  if ( ( $ref_alg->{'action_taken'} eq CONFIRMED_TEXT && $ref_alg->{'action_info'} ne MEDREC_CHANGED_TEXT ) ||
       $ref_alg->{'action_taken'} eq REJECTED_TEXT ) {

    if ( exists $params->{'external'} && $params->{'external'} ) {
      $ref_alg->{'action_info'} = 'from External';
      $ref_alg->{'ibex'} = $params->{'ibex'};
    } else {
      if ( exists $params->{'previous_visit'} && $params->{'previous_visit'} ) {
        $ref_alg->{'action_info'} = 'from Previous';
      }
    }
  }
  $ref_alg->{'name'} = _full_drug_name($ref_alg->{'name'}, $ref_alg);

  my $sql = 'INSERT INTO alg_audit (' . (join(',', @{AUDIT_COLUMNS()})) . ') VALUES (' . (join( ',', ( ('?') x @{AUDIT_COLUMNS()}))) . ')';
  my @sql_params = @{$ref_alg}{@{AUDIT_COLUMNS()}};
  $params->{'db'}->execute($sql, @sql_params);
  my $err = $params->{'db'}->error();
  if ($err) {
    _add_error(DB_INSERT_FAILURE, $err->text(), $sql, \@sql_params);
    return 0;
  }

  return 1;
}


sub _get_drug_info {
  my $args = shift;
  my $code = shift;
  my $id = shift;
	my $name = shift;

  return $drug_to_load{$code}{$id} if $drug_to_load{$code}{$id};

  my $drugdb = IBEX::DrugDB->new( $args->{'org'}, $args->{'db'} );

  my $drug_info;
  $drug_info = ( $drug_info_by_rxcui{$id} ? [ $drug_info_by_rxcui{$id} ] : $drugdb->get_drug_info_by_rxcui( $id, $name ) ) if $code eq 'rxcui' || $code eq 'parent_rxcui';
  $drug_info = ( $drug_info_by_ndc{$id} ? [ $drug_info_by_ndc{$id} ] : $drugdb->get_drug_info_by_ndc( [ $id ] ) ) if $code eq 'ndc';
  $drug_info = $drugdb->get_drug_info_by_formulation_id( $id, $args->{'alg_drug_id'} ) if $code eq 'form_id';
  $drug_info = $drugdb->get_drug_info_by_drug_id( $id ) if $code eq 'drug';
  $drug_info = $drugdb->get_drug_info_by_alg_drug_id( $id ) if $code eq 'alg_drug_id' || $code eq 'parent_id';
  $drug_to_load{$code}{$id} = $drug_info;
  return $drug_info;
}


# Method:  _wipe_out_specific_drug_info
#
# Purpose: Wipe out information that makes a drug really specific (ndc, form_id, etc.)
#
# Params:  0 - a hash of drug information
#
# Returns: None
sub _wipe_out_specific_drug_info {
  my $drug_info = shift;
  $drug_info->{'form_id'} = $drug_info->{'multum'} = 0;
  $drug_info->{'ndc'} = '';
  return;
}

1;
