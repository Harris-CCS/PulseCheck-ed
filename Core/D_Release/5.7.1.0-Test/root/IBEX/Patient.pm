use strict;

package IBEX::Patient;

### Checkout #2 #######

# Package: IBEX::Patient
#
# Purpose: Retrieve patient data from pat/hst table
#
# Methods: new
#          add_admission_entry
#          add_ccd_indicators
#          add_vitals
#          archived
#          demo
#          emr
#          field_changed
#          get_age
#          get_all_fields
#          get_all_visits
#          get_bed
#          get_bmi
#          get_callback
#          get_clinician
#          get_comments
#          get_custom
#          get_demo
#          get_dispo
#          get_dob
#          get_done
#          get_drs_init
#          get_field
#          get_follow_ups
#          get_gender
#          get_gender_age
#          get_gender_age_dob
#          get_gender_code
#          get_gender_discrepancy_text
#          get_gender_map
#          get_gender_system
#          get_header_bar
#          get_height
#          get_length_of_stay
#          get_name
#          get_name_no_object
#          get_orders
#          get_pmd
#          get_problem_list
#          get_rntimer
#          get_table
#          get_timer
#          get_urgency
#          get_vs_bp
#          get_vs_field
#          get_vs_level
#          get_vs_stamp
#          get_weight
#          get_weight_height
#          ibex
#          is_other_text
#          load
#          load_ids
#          org
#          registered
#          remove_ccd_indicators
#          set_demo
#          set_fields
#          triage
#          triage_add_part
#          triage_add_vital_signs_attrs
#          triage_add_vital_signs_value
#          triage_cde
#          triage_chg
#          triage_edt
#          triage_get_code_system
#          triage_get_code_systems
#          triage_put
#          triage_svc
#          triage_trx
#          _drs
#          _ectas_on
#          _get_param
#          _idb
#          _reset
#          _set_bp_from_parts
#          _set_param
#          _site
#          _user
#
# Package subs OR object methods:
#          identifies_as_female
#          identifies_as_male
#          is_female
#          is_male
#          is_other
#          is_unknown
#
# Package sub only:
#          build_gender_dropdown_options
#          gender_and_idenitity_are_mismatched
#          gender_systems_with_hst_patients
#          list_gender_codes_in_system
#          make_gender_identity_map
#          map_gender_display
#          mark_if_mismatched
#          retrieve_tracking_board_patients
#          _create_dropdown_option
#          _normalize_gender_code
#
# Test:    t/IBEX_Patient.t

use DBI;

use IBEX::AUTH;
use IBEX::CodeShare;
use IBEX::Drs;
use IBEX::EMR;
use IBEX::EMR::Line;
use IBEX::EMR::Line::DataSegment;
use IBEX::Escape;
use IBEX::Org;
use IBEX::OrgOptions;
use IBEX::Patient::Constants qw(:all);
use IBEX::Patient::HeaderBar;
use IBEX::Permission;
use IBEX::SitePreferences;
use IBEX::Time;
use IBEX::Utils;

use constant {

  # parameter constants
  IDB       => 'idb',
  USER      => 'user',
  DRS_INITS => 'drs_inits',
  PERM      => 'perm',
  GI_MAP    => 'gender_identity_map',

  # constants for name format
  LENGTH    => 'length',
  DELIMITER => 'delimiter',
  COMMA     => ',',
  DOT       => '.',
  FORMAT    => '%',
  STRING    => 's',

  # marker for mismatch between birth sex and gender identity
  MISMATCH_MARKER => '*',
};

sub GENDER_MAP;

# Method:  new
# Purpose: Create a new IBEX::Patient object
# Params:  0: IBEX number or
#             hash or hashref containing parameters:
#                idb(IBEX::DB)         (optional)
#                user                  user number,drs hashref, or IBEX::Drs (optional, defaults to $IBEX::AUTH::USER)
#                site                  site number,org hashref, or IBEX::Org (optional, defaults to drs.site then $IBEX::AUTH::USER_SITE)
#                ibex                  ibex number or pat hashref (optional, call load() later)
# Returns: self
sub new {
  my $class = shift;
  my $input = ref $_[0] eq ref {} ? shift :
              @_ == 1             ? { IBEX() => shift } :
                                    {@_};

  my $self = bless {}, $class;
  $self->_reset();

  # load IBEX::DB
  if ( exists $input->{ IDB() } ) {
    $self->_idb( $input->{ IDB() } );
  }

  # load user/drs
  if ( exists $input->{ USER() } ) {
    $self->_drs( $input->{ USER() } );
  }

  # load org
  if ( exists $input->{ SITE() } ) {
    $self->org( $input->{ SITE() } );
  }

  # load pat and demographics from hash or ibex
  if ( exists $input->{ IBEX() } ) {
    $self->load( $input->{ IBEX() } );
    $self->demo( $input->{ IBEX() } );
  }

  $self->_set_param(GI_MAP, make_gender_identity_map($self->_idb, $self->_site));
  return $self;
}

# Method:  add_admission_entry
# Purpose: Add an admission part to the patients chart similar to what triage does
#          This function is a companion to IBEX::LIB06::on_data_change()
#          This function does not handle chart line deletion/inactivation
# Params:  0 - required hashref containing old patient data
#          1 - required hashref containing keys for site, ibex, and admission fields ('eun' or 'admitcode' or 'ttranscode')
#          2 - required scalar of the time of triage (ibex format but can be undef if not needed)
#          3 - user id (optional - defaults to -1)
#          4 - db handle (optional)
# Returns: 0 - no chart entries added, 1 - chart entry(s) added
sub add_admission_entry {
  my ($old_patient_info, $patient_info, $triage_time, $user, $idb ) = @_;

  my $site = $patient_info->{'site'};
  my $ibex = $patient_info->{'ibex'};
  if ( ref $idb ne 'IBEX::DB' ) {
    $idb = IBEX::DB->allocate();
  }
  my $org  = $idb->select_row('SELECT * FROM org WHERE site=?', $site);
  return 0 unless keys %{$org} && $ibex =~ /\d{14}/;

  # current interface Assessment (ORU) message uses only eun, admitcode, and ttranscode
  # ambsvc, dept, and bed can be added later if needed
  my $admission_hash = {EUN()        => {'label' => uc($org->{URGLABEL()}), 'header_id' => 6, 'type' => 'Z', 'codeshare' => IBEX::CodeShare::URGENCY()},
                        ADMITCODE()  => {'label' => 'ADMISSION SOURCE',     'header_id' => 4, 'type' => 'A', 'codeshare' => IBEX::CodeShare::TRIAGE()},
                        TTRANSCODE() => {'label' => 'TRANSPORT',            'header_id' => 5, 'type' => 6,   'codeshare' => IBEX::CodeShare::TRIAGE_TRANSPORT()},
                       };

  my %admissions;
  foreach my $key (keys %{$patient_info}) {
    if ( $admission_hash->{$key} ) {
      $admissions{$key} = $patient_info->{$key} if $patient_info->{$key} =~ /\S/;
    }
  }
  # if there is no admission data, then jump out now!
  return 0 unless keys %admissions;

  my $code_share = IBEX::CodeShare->new($idb, $site);
  my $cs_hash = $code_share->get_all_cs();
  # determine if ectas urgency score is being used and if so, replace urgency input param
  if ($patient_info->{EUN()}) {
    if ( IBEX::SitePreferences->new($idb, $site)->{'prefs'}->{IBEX::SitePreferences::ORG_PREFERENCES()}->{'ectas'} eq 'Y' ) {
      my $res = $idb->select_row(
        'SELECT id FROM idx WHERE type=? AND misc3=? AND site=?', $admission_hash->{EUN()}->{'type'}, $patient_info->{EUN()}, $cs_hash->{IBEX::CodeShare::URGENCY()}
      );
      # if find ectas score then use id found, else just use original 'eun' value
      if ($res->{'id'} =~ /\S/) {
        $patient_info->{EUN()} = $res->{'id'};
      }
    }
  }

  # convert id value to name value for chart display
  foreach my $field (keys %admissions) {
    if ($patient_info->{$field} =~ /\S/) {
      my $res = $idb->select_row(
        'SELECT name FROM idx WHERE type=? AND id=? AND site=?', $admission_hash->{$field}->{'type'}, $patient_info->{$field}, $cs_hash->{$admission_hash->{$field}->{'codeshare'}}
      );
      $patient_info->{$field} = $res->{'name'} =~ /\S/ ? $res->{'name'} : $patient_info->{$field};
    }
  }

  # determine the patient data changes
  my %patient_data_change;
  foreach my $field (keys %admissions) {
    if ( $old_patient_info->{$field} =~ /\S/ && $patient_info->{$field} ne $old_patient_info->{$field} ) {
      $patient_data_change{$field} = 1;
    }
  }

  # determine the added patient data
  my %add_patient_data;
  foreach my $field (keys %admissions) {
    next if $patient_data_change{$field} || $old_patient_info->{$field} =~ /\S/;
    $add_patient_data{$field} = 1;
  }

  my @chart_entry;
  if ( keys %add_patient_data ) {
    my @section_entry;
    # add sort to put in order (eun, admitcode, ttranscode)
    # may eventually want to change to use a predefined sort array
    foreach my $field (sort {$admission_hash->{$b}->{'type'} cmp $admission_hash->{$a}->{'type'}} keys %add_patient_data) {
      push(@section_entry, IBEX::EMR::Line::DataSegment->new({
          'type'       => IBEX::EMR::Line::DataSegment::TYPE_TEXT(),
          'javascript' => 'TRIAGEHEADER' . $admission_hash->{$field}->{'header_id'},
          'label'      => $admission_hash->{$field}->{'label'} . ':',
          'value'      => $patient_info->{$field},
        })
      );
    }
    ### only add Time of Triage if Urgency included
    if ( $triage_time && $add_patient_data{EUN()} ) {
      push(@section_entry, IBEX::EMR::Line::DataSegment->new({
          'type'       => IBEX::EMR::Line::DataSegment::TYPE_TEXT(),
          'javascript' => 'TRIAGEHEADER' . $admission_hash->{EUN()}->{'header_id'},
          'label'      => 'Time of Triage:',
          'value'      => IBEX::Time::date2str($triage_time),
        })
      );
    }

    push(@chart_entry, IBEX::EMR::Line->new({
           'sys_time' => IBEX::Time::timestamp(),
           'user'     => $user || -1,
           'nct'      => IBEX::EMR::NCT_TRIAGE(),
           'section'  => IBEX::EMR::SECT_TRIAGE(),
           'part'     => 'ADMISSION',
           'data'     => \@section_entry,
          })
        ) if @section_entry;
  }

  if ( keys %patient_data_change ) {
    my @section_entry;
    # add sort to put in order (eun, admitcode, ttranscode)
    # may eventually want to change to use a predefined sort array
    foreach my $field (sort {$admission_hash->{$b}->{'type'} cmp $admission_hash->{$a}->{'type'}} keys %patient_data_change) {
      push(@section_entry, IBEX::EMR::Line::DataSegment->new({
          'type'       => IBEX::EMR::Line::DataSegment::TYPE_TEXT(),
          'javascript' => 'TRIAGEHEADER' . $admission_hash->{$field}->{'header_id'},
          'label'      => $admission_hash->{$field}->{'label'} . ':',
          'value'      => $patient_info->{$field},
        })
      );
    }

    push(@chart_entry, IBEX::EMR::Line->new({
           'sys_time' => IBEX::Time::timestamp(),
           'user'     => $user || -1,
           'nct'      => IBEX::EMR::NCT_PATIENT_DATA_CHANGE(),
           'section'  => IBEX::EMR::SECT_ADMIN(),
           'part'     => 'PATIENT DATA CHANGE',
           'data'     => \@section_entry,
          })
        ) if @section_entry;
  }

  my $EMR = IBEX::EMR->new($site, $ibex, {'idb' => $idb, 'for_writing' => 1});
  return $EMR->write_lines(@chart_entry);
}

# Method: add_ccd_indicators
# Purpose: add new letter ids (A, M, P, etc.) to the patient's ccd indicator
# Params: 0 .. n - the new letter ids to add to the patient's ccd
# Returns: the updated value of the patient's ccd_confirmation
sub add_ccd_indicators {
  my $self = shift;
  my @new_ccd_letters = @_;

  my $ccd_confirmation = $self->get_field(CCD_CONFIRMATION());
  foreach my $new_ccd_letter (@new_ccd_letters) {
    unless ($ccd_confirmation =~ /$new_ccd_letter/) {
      $ccd_confirmation .= $new_ccd_letter;
    }
  }

  $self->set_fields(CCD_CONFIRMATION(), $ccd_confirmation);
  return $ccd_confirmation;
}

# Method: add_vitals
# Purpose: add vitals to the patient
# Params: 0 - a hash with the vitals (BP, Pulse, Resp, etc.) set.  For vitals attributes, prepend an 'A' ('ABP', 'APulse')
#         1 - the user who entered the vitals
#         2 - flag indicating we should create lines for the TRIAGE -> VITAL SIGNS section
#         3 - flag indicating it's a brand new patient (without a chart), so don't update pat or write to the chart
# Returns: success - @chart_entries, failure - undef
sub add_vitals {
  my $self = shift;
  my $vitals = shift;
  my $vs_user = shift;
  my $make_triage_entry = shift;
  my $for_new_patient = shift;

  # return if there are no vitals to add
  return unless ( grep { $vitals->{$_} =~ /\S/ } qw(Pulse Resp Temp Pain O21 BP BPD BPS MAP EndTidal O2) );

  require 'lib04.ibx';
  my $losecs = IBEX::Time::diff_seconds($self->ibex());
  my $vitals_id = IBEX::Utils::crand(4);

  my (@vs_data, @vs_attributes, $vs_do_chart, %mapped_vitals);

  # handle BP coming in as separate elements
  foreach ('BPS', 'BPD') {
    $mapped_vitals{IBEX::VITALS::VS_INPUT_MAP()->{$_}} = $vitals->{$_};
  }
  _set_bp_from_parts($vitals);

  # Handle O2 sat coming in as two different ones
  if (exists $vitals->{'O2'} && !exists $vitals->{'O21'}) {
    $vitals->{'O21'} = $vitals->{'O2'};
  }

  my $sysdate = IBEX::Time::timestamp();
  # make sure we have a valid time value
  if ($vitals->{'Time_val'} =~ /^\d{12}/ ) {
    $vitals->{'Time_val'} = IBEX::Time::short_date_time($vitals->{'Time_val'});
  } elsif ($vitals->{'Time_val'} !~ /\S/ ) {
    $vitals->{'Time_val'} = IBEX::Time::short_date_time($sysdate);
  }

  for ('BP','Pulse','Resp','Temp','Pain','O21','Time_val', 'MAP', 'EndTidal') {
    if ( $vitals->{$_} =~ /\S/ ) {
      $vs_do_chart = 1;
      push @vs_data, $vitals->{$_};
      my $attribute = 'A'.$_;
      my $value = '';
      my $counter = 0;
      if ($vitals->{$attribute} =~ /\S/) {
        $value .= $vitals->{$attribute};
        $counter++;
      }
      if ($vitals->{$attribute . '_1'} =~ /\S/) {
        if ($counter) {
          $value .= ', ';
        }
        $value .= $vitals->{$attribute . '_1'};
      }
      push @vs_attributes, IBEX::Escape::chart_escape($value);
      $mapped_vitals{IBEX::VITALS::VS_INPUT_MAP()->{$_}} = $vitals->{$_};
    }
    else {
      push @vs_data, '';
      push @vs_attributes, '';
    }
  }

  my @chart_entries = (
    IBEX::EMR::Line->new({
      'sys_time' => $sysdate,
      'user'     => $vs_user,
      'doc_id'   => $vitals_id,
      'chart_xref' => $losecs,
      'user_time'  => $vitals->{'Time_val_orig'} || $vitals->{'time'},
      'nct'      => IBEX::EMR::NCT_FLOWSHEET(),
      'section'  => IBEX::EMR::SECT_FLOWSHEET(),
      'data'     => \@vs_data,
    }),
    IBEX::EMR::Line->new({
      'sys_time' => $sysdate,
      'user'     => $vs_user,
      'doc_id'   => $vitals_id,
      'chart_xref' => $losecs,
      'user_time'  => $vitals->{'Time_val_orig'} || $vitals->{'time'},
      'nct'      => IBEX::EMR::NCT_FLOWSHEET(),
      'section'  => IBEX::EMR::SECT_FLOWSHEET_ATTRIB(),
      'data'     => \@vs_attributes,
    }),
  );

  if ($make_triage_entry) {
    my @triage_section;

    triage_add_vital_signs_value('BP', 'BP', 12, $vitals->{'BP'}, \@triage_section);
    triage_add_vital_signs_attrs('BP_ATTRIBUTE', 'ABP', 19, $vitals, \@triage_section);

    triage_add_vital_signs_value('Pulse', 'Pulse', 13, $vitals->{'Pulse'}, \@triage_section);
    triage_add_vital_signs_attrs('Pulse_ATTRIBUTE', 'APulse', 20, $vitals, \@triage_section);

    triage_add_vital_signs_value('Resp', 'Resp', 14, $vitals->{'Resp'}, \@triage_section);
    triage_add_vital_signs_attrs('Resp_ATTRIBUTE', 'AResp', 21, $vitals, \@triage_section);

    triage_add_vital_signs_value('Temp', 'Temp', 15, $vitals->{'Temp'}, \@triage_section);
    triage_add_vital_signs_attrs('Temp_ATTRIBUTE', 'ATemp', 22, $vitals, \@triage_section);

    triage_add_vital_signs_value('Pain', 'Pain', 16, $vitals->{'Pain'}, \@triage_section);
    triage_add_vital_signs_attrs('Pain_ATTRIBUTE', 'APain', 23, $vitals, \@triage_section);

    triage_add_vital_signs_value('O21', 'O21', 17, $vitals->{'O21'}, \@triage_section);
    triage_add_vital_signs_attrs('AO21_ATTRIBUTE', 'AO21', 24, $vitals, \@triage_section);

    triage_add_vital_signs_value('Time_val', 'Time', 18, $vitals->{'time'}, \@triage_section);

    triage_add_vital_signs_value('MAP', 'MAP', 25, $vitals->{'MAP'}, \@triage_section);
    triage_add_vital_signs_attrs('MAP_ATTRIBUTE', 'AMAP', 26, $vitals, \@triage_section);

    triage_add_vital_signs_value('EndTidal', 'EndTidal', 27, $vitals->{'EndTidal'}, \@triage_section);
    triage_add_vital_signs_attrs('AEndTidal_ATTRIBUTE', 'AEndTidal', 28, $vitals, \@triage_section);

    if (@triage_section) {
      my $chart_entry_to_get_data_from = $chart_entries[0];

      push(@chart_entries,
        IBEX::EMR::Line->new({
          'sys_time' => $sysdate,
          'user'     => $vs_user,
          'doc_id'   => $chart_entry_to_get_data_from->{'doc_id'},
          'chart_xref' => $chart_entry_to_get_data_from->{'chart_xref'},
          'user_time'  => $vitals->{'Time_val_orig'} || $vitals->{'time'},
          'nct'      => IBEX::EMR::NCT_TRIAGE(),
          'section'  => IBEX::EMR::SECT_TRIAGE(),
          'part'     => IBEX::EMR::SECT_VITAL_SIGNS(),
          'data'     => \@triage_section,
        }),
      );
    }
  }

  unless ($for_new_patient) {
    my $emr = $self->emr() || IBEX::EMR->new($self->_site, $self->ibex, {'idb' => $self->_idb, 'for_writing' => 1});
    $self->emr($emr);
    $self->emr()->write_lines(@chart_entries) || return;

    my $current_vitals = $self->get_vs_field(VS_FIELDS());
    my %vsflags = IBEX::VITALS::vscompare($self->get_field('age'), $self->get_field('ageunits'), \%mapped_vitals, $current_vitals, undef, undef, $self->org->get_field('vscs'));

    my $sql = 'UPDATE pat SET vsuser=?,vsdate=?,' . IBEX::VITALS::VS_SYS() . '=?,' .
                 IBEX::VITALS::VS_DIA() . '=?,' . IBEX::VITALS::VS_PULSE() . '=?,' .
                 IBEX::VITALS::VS_RESP() . '=?,' . IBEX::VITALS::VS_TEMP() . '=?,' .
                 IBEX::VITALS::VS_PAIN() . '=?,' . IBEX::VITALS::VS_O2() . '=?,' .
                 IBEX::VITALS::VS_MAP() . '=?,' .
                 IBEX::VITALS::VS_END_TIDAL() . '=?,' .
                 'vsmaplevel = ?,
                 vsendtidallevel = ?,
                 ord11 = ?,
                 ord12 = ?,
                 ord13 = ?,
                 ord14 = ?,
                 ord15 = ?,
                 ord23 = ?
               WHERE ibex = ? AND site = ?';

    $self->_idb->execute($sql,
      $vs_user,
      substr($mapped_vitals{ IBEX::VITALS::VS_DATE() }, 0, 12),
      $mapped_vitals{ IBEX::VITALS::VS_SYS() },
      $mapped_vitals{ IBEX::VITALS::VS_DIA() },
      $mapped_vitals{ IBEX::VITALS::VS_PULSE() },
      $mapped_vitals{ IBEX::VITALS::VS_RESP() },
      $mapped_vitals{ IBEX::VITALS::VS_TEMP() },
      $mapped_vitals{ IBEX::VITALS::VS_PAIN() },
      $mapped_vitals{ IBEX::VITALS::VS_O2() },
      $mapped_vitals{ IBEX::VITALS::VS_MAP() },
      $mapped_vitals{ IBEX::VITALS::VS_END_TIDAL() },
      $vsflags{ IBEX::VITALS::VS_MAP() },
      $vsflags{ IBEX::VITALS::VS_END_TIDAL() },
      $vsflags{ IBEX::VITALS::VS_BP() },
      $vsflags{ IBEX::VITALS::VS_PULSE() },
      $vsflags{ IBEX::VITALS::VS_RESP() },
      $vsflags{ IBEX::VITALS::VS_TEMP() },
      $vsflags{ IBEX::VITALS::VS_PAIN() },
      $vsflags{ IBEX::VITALS::VS_O21() },
      $self->ibex,
      $self->_site
    ) || return;

    # If there is vitals data, we may need to write out trigger files.
    if ($vs_user && ($vitals->{'Time_val_orig'} =~ /\d/ || $vitals->{'time'} =~ /\d/)) {
      my %vitals;
      foreach my $type (@{IBEX::VITALS::VS_INPUT_LIST()}) {
        my $val = $vitals->{$type};
        if ($type eq 'O2') {
          $val = ($vitals->{'O21'} =~ /\S/ ? $vitals->{'O21'} : $vitals->{'O22'});
        }
        next unless $val =~ /\S/;
        my $attr = $vitals->{'A' . $type};
        if ($type eq 'O2') {
          $attr = $vitals->{'AO21'};
        }
        $vitals{uc $type} = {'attr' => $attr, 'value' => $val, 'time' => $vitals->{'Time_val_orig'} || $vitals->{'time'}};
      }
      if (%vitals) {
        IBEX::VITALS::vs_triggers(\%vitals, {'ibex' => $self->ibex()}, $self->org, $self->_drs);
      }
    }
  }

  return @chart_entries;
}


# Method:  archived
# Purpose: Check if patient is archived
# Params:  none
# Returns: true if archived
sub archived {
  my $self = shift;
  return exists $self->{'_fields'}->{ EXITDATE() };
}

# A package sub, not a method
# Purpose: Returns string with html options for a gender dropdown
# Params: 0: The gender system used (e.g. "Gender" vs "Birth Sex")
#         1: (optional) which option to mark as selected
sub build_gender_dropdown_options {
  my $system = shift;
  my $selected_gender = shift;

  $selected_gender = _normalize_gender_code($selected_gender, $system);

  my @genders = list_gender_codes_in_system($system);
  return unless @genders;

  # Add a blank option at the head of the list.
  my $options = _create_dropdown_option(' ', ' ');

  for my $gender (@genders) {
    my $selected = '';
    # Some clients apparently liked to send entire labels, counting on the previous behavior of the sent value being trunctated to 1 char
    # (and that initial char being identical to the old gender codes).  Allow said clients to continue sending labels and attempt to do the
    # right thing with them.
    if ($gender eq $selected_gender || lc(GENDER_MAP->{$gender}{'label'}) eq lc($selected_gender)) {
      $selected = ' SELECTED';
    }
    $options .= _create_dropdown_option($gender, GENDER_MAP->{$gender}{'label'}, $selected);
  }

  return $options;
}


# Method:  demo
# Purpose: Loads the patient demographic data
# Params:  0: pat hashref or IBEX number
# Returns: none
sub demo {
  my $self = shift;
  my $data = shift;

  my $demo = {};
  my $ibex;
  if ( !ref $data && $data ) {
    $ibex = $data;
  }

  if (ref $data eq ref {} && exists $data->{'ibex'}) {
    $ibex = $data->{'ibex'};
  }

  # IBEX number
  if ($ibex) {
    while (my $pat = $self->_idb->select_rows_sp('pc_patient_get_demo', {'ibex' => $ibex, 'site' => $self->_site})) {
      $demo->{DEMOGRAPHICS_MAP()->{$pat->{'type'}}}->{$pat->{'id'} =~ /\S/ ? $pat->{'id'} : $pat->{'other_text'}} = $pat;
    }
  }
  $self->{'demographics'} = $demo;

  return;
}

# Method:  emr
# Purpose: Set and get EMR for the patient
# Params:  0: EMR (optional)
# Returns: the patient's EMR
sub emr {
  my $self = shift;
  my $emr = shift;

  if ($emr) {
    $self->{'emr'} = $emr;
  }

  return $self->{'emr'};
}

# Method:  field_changed
# Purpose: Determine if a field would be changed
# Params:  0: the field to check for a change
#          1: the new value for the field
# Returns: A boolean indicating whether or not the new field is different
sub field_changed {
  my $self = shift;
  my $field = shift;
  my $value = shift;

  return $self->get_field($field) ne $value;
}

sub gender_and_identity_are_mismatched {
  my $param = shift;

  return unless (ref $param eq ref {} && !grep {!exists $param->{$_}} qw(is_female is_male ident_male ident_female));

  return 1 if grep {$param->{'is_'.$_} && defined($param->{'ident_'.$_}) && !$param->{'ident_'.$_}} qw(female male);
}

# A package sub, not a method
# Purpose: Returns gender systems that have archived patients (used for reports, such as Chart Archive and Patient List)
# Params: 0: IBEX::DB object handle
# Returns: list of gender systems
sub gender_systems_with_hst_patients {
  my $IDB = shift;
  my @gender_systems;

  for my $system (sort {IBEX::SitePreferences::GENDER_SYSTEM_TABLE->{$a} cmp IBEX::SitePreferences::GENDER_SYSTEM_TABLE->{$b}}
                  @{IBEX::SitePreferences::GENDER_SYSTEMS()}) {
    my $hist_clause = '';
    if ($system eq IBEX::SitePreferences::HISTORICAL_GENDER_SYSTEM()) {
      $hist_clause = "OR gender_system IS NULL";
    }

    my $sql = <<EOSQL;
SELECT TOP 1 ibex FROM hst WHERE gender_system=? $hist_clause
EOSQL

    push @gender_systems, $system if keys %{$IDB->select_row($sql, $system)};
  }

  push @gender_systems, IBEX::SitePreferences::HISTORICAL_GENDER_SYSTEM unless @gender_systems;

  return @gender_systems;
}

# Method:  get_age
# Purpose: Get the age with units
# Params:  none
# Returns: formatted age with units
sub get_age {
  my $self  = shift;
  my $force_display_units = shift;

  my $age   = $self->get_field( AGE() ) || NULL();
  my $units = $self->get_field( AGEUNITS() );
  if ( $units && ($units ne YEARS() || $force_display_units)) {
    $age .= $units;
  }
  return $age;
}

# Method:  get_all_fields
# Purpose: Returns a hashref of all fields
# Params:  none
# Returns: pat or hst hashref
sub get_all_fields {
  my $self = shift;
  return $self->{'_fields'};
}

# Method:  get_all_visits
# Purpose: Get the ibex numbers of previous visits of the patient
# Params:  0 (optional) - a hash ref with following optional entries:
#                         only_current_site    - a boolean indicating only visits to the current site should be found
#                         only_previous_visits - a boolean indicating only previous visits should be found, in addition to the current
# Returns: A descending-ordered array of ibex numbers
sub get_all_visits {
  my $self   = shift;
  my $params = shift;

  unless ( exists $self->{'visits'} ) {
    ## If the patient doesn't have a medrec, we can't find previous visits for them,
    ## so just return the current visit's ibex
    my $medrec = $self->get_field('medrec');
    if ($medrec =~ /\S/) {
      ## Set the parameters for the sql
      ## While parallel arrays aren't ideal, it's the easiest to work with to make sure the
      ## column has the table specified. If the table is not specified, there's some funny
      ## error from SQL when it tries to determine the column type that causes it to select
      ## formats incorrectly (seen when getting medrec and site.)
      my @columns = ('medrec = ?');
      my @params  = ($medrec);

      if ( $params->{'only_current_site'} ) {
        push @columns, 'site = ?';
        push @params, $self->get_field('site');
      }

      if ( $params->{'only_previous_visits'} ) {
        push @columns, 'ibex <= ?';
        push @params, $self->ibex;
      }

      ## create the clauses needed for each table
      my %clauses;
      foreach my $table ('pat', 'hst') {
        $clauses{$table} =  join ' and ', map { $table . '.' . $_ } @columns;
      }

      my $sql = "select ibex from pat where $clauses{'pat'} union select ibex from hst where $clauses{'hst'}"
              . ' order by ibex desc';



      my $db = $self->_idb;
      my @ibexes;
      ## Get the list of ibex numbers, passing @params once for pat and once for hst
      while ( my $res = $db->select_rows( $sql, @params, @params ) ) {
        push @ibexes, $res->{'ibex'};
      }

      $self->{'visits'} = \@ibexes;
    }
    else {
      $self->{'visits'} = [ $self->ibex ];
    }
  }

  return wantarray ? @{ $self->{'visits'} } : $self->{'visits'};
}

# Method:  get_bed
# Purpose: Get patient bed data
# Params:  none
# Returns: formatted bed text
sub get_bed {
  my $self = shift;
  my $bed  = NULL();
  $bed .= $self->get_field( DEPT() ) . SPACE() if $self->org->get_field( MAXDEPTS() ) > 1;
  $bed .= $self->get_field( WARD() );
  $bed .= SPACE() . $self->get_field( BED() ) if $self->get_field( BED() )   =~ /\S/;
  $bed .= '/' . $self->get_field( WARD2() )   if $self->get_field( WARD2() ) =~ /\S/;
  return $bed;
}

# Method:  get_bmi
# Purpose: Get patient BMI (Body Mass Index)
#   For Meaningful use;
#     1) Convert centimeters to inches
#     2) Convert kilograms to pounds
#     3) calculate BMI using the accepted formula '(lbs/(in*in))*703'
# Params:  2 optional:
#            0: Patient's height in centimeters
#            1: Patient's weight in kilograms
#          If not provided, uses set height and weight for patient object.
# Returns: float numeric number of BMI
sub get_bmi {
  my ($height, $weight);

  if (ref $_[0] eq __PACKAGE__) {
    my $self = shift;
    $height = $self->get_field( HEIGHT() );
    $weight = $self->get_field( WEIGHT() );
  } else {
    ($height, $weight) = @_;
  }
  return undef unless $height > 0;

  $height = IBEX::Utils::numeric_value($height) * 0.393701;
  $weight = IBEX::Utils::numeric_value($weight) * 2.20462;
  $weight = -$weight if $weight < 0;

  # Formula: http://www.cdc.gov/healthyweight/assessing/bmi/adult_bmi/index.html
  my $bmi = ( $weight / ( $height * $height ) ) * 703;
  return sprintf("%.2f", $bmi);
}

# Method:  get_callback
# Purpose: Get callback data
# Params:  none
# Returns: hashref of callback fields
sub get_callback {
  my $self = shift;
  my $data = {};
  foreach my $field ( @{ CALLBACK_FIELDS() } ) {
    my ($key) = keys %{$field};
    $data->{$key} = {
      NAME()  => $field->{$key},
      VALUE() => $self->get_field($key),
    };
  }
  return $data;
}

# Method:  get_clinician
# Purpose: Gets the initials for MD or RN for patient
# Params:  0+: pat/hst fields containing drs values
#               (or MD_FIELDS, RN_FIELDS, DRS_FIELDS constants)
# Returns: requested DRS initial
#           or
#          hashref of requested DRS initials
sub get_clinician {
  my $self   = shift;
  my @fields = @_;

  # check for valid DRS fields
  my @clinicians;
  foreach my $field (@fields) {
    if ( $field eq MD_FIELDS() ) {
      push @clinicians, @{ MD_FIELDS() };
    }
    elsif ( $field eq RN_FIELDS() ) {
      push @clinicians, @{ RN_FIELDS() };
    }
    elsif ( grep { $field eq $_ } @{ DRS_FIELDS() } ) {
      push @clinicians, $field;
    }
  }

  # if we don't have any, get them all
  if ( !@clinicians ) {
    @clinicians = @{ DRS_FIELDS() };
  }

  my $data;
  foreach my $clin (@clinicians) {

    # check if the requested field is enabled in ORG
    if ( exists DRS_LOOKUP()->{$clin}
      && exists DRS_LOOKUP()->{$clin}->{ ORG() }
      && $self->org->get_field( DRS_LOOKUP()->{$clin}->{ ORG() } ) ne YES() )
    {
      next;
    }

    # if the field is populated, store it
    if ( my $num = $self->get_field($clin) ) {
      my $init = $self->get_drs_init($num);
      if ( @clinicians == 1 ) {
        $data = $init;
      }
      else {
        $data->{$clin} = $init;
      }
    }
  }
  return $data;
}

# Method:  get_comments
# Purpose: Get comments
# Params:  none
# Returns: hashref containing:
#           note:     true if set
#           comments: list of comments
sub get_comments {
  my $self = shift;

  my $data = {
    NOTE() => ( $self->get_field( ORD45() ) eq YES() ),
    NO_LINK()  => $self->_drs->permissions->is_exclude( IBEX::Permission::COMMENTS() ),
    COMMENTS() => [],
  };

  my $max = $self->org->get_org_option( IBEX::OrgOptions::MTB_COMMENTS() );
  foreach my $x ( 1 .. $max ) {
    my $comment = $self->get_field( 'cmt' . $x );
    if ( $comment =~ /\S/ ) {
      my $class = $self->get_field( 'cmt_class_' . $x );
      push @{ $data->{ COMMENTS() } }, {
        'text'  => IBEX::Escape::html_escape($comment),
        'class' => $class
        };
    }
  }

  return $data;
}

# Method:  get_custom
# Purpose: Get custom indicator fields
# Params:  none
# Returns: arrayref of hashref of custom indicator fields
sub get_custom {
  my $self = shift;

  my @customs;

  require IBEX::CustomIndicators;
  require IBEX::PatientIndicators;
  my $ci_obj = IBEX::CustomIndicators->new($self->_idb, $self->_site);
  my $res = IBEX::PatientIndicators::get_sorted_customindicators('ibex'=>$self->ibex(),'site'=>$self->_site,'db'=>$self->_idb);
  foreach my $ind (@{$res}) {
    my $data = $ci_obj->get_code_data($ind->{'type'},$ind->{'code'},$ind->{'cs_site'});
    next unless $data->{'image'};
    push @customs, {
      IMAGE() => '/images/custom_indicators/' . $data->{'image'},
      TITLE() => $ind->{'description'} . ': ' . $data->{'description'},
      };
  }

  return \@customs;
}

# Method:  get_demo
# Purpose: Get demographics
# Params:  0: optional type
# Returns: hashref of type data or a hashref of a specific type
sub get_demo {
  my $self = shift;
  my $type = shift;

  if ($type) {
    if (exists $self->{'demographics'}->{$type}) {
      return $self->{'demographics'}->{$type};
    }
    else {
      return {};
    }
  }
  return $self->{'demographics'};
}

# Method:  get_dispo
# Purpose: Get dispo field data requested
# Params:  0+: fields requested (default: all)
# Returns: value or hashref of values
sub get_dispo {
  my $self   = shift;
  my @fields = @_;

  my @codes;

  # load requested fields or all
  foreach my $field (@fields) {
    if ( $field eq DISPO_FIELDS() ) {
      @codes = ();
      last;
    }
    elsif ( grep { $field eq $_ } @{ DISPO_FIELDS() } ) {
      push @codes, $field;
    }
  }
  if ( !@codes ) {
    @codes = @{ DISPO_FIELDS() };
  }

  my $dispo;
  foreach my $code (@codes) {
    my $result = {};
    my $value  = $self->get_field($code);
    if ( $value =~ /\S/ ) {
      $result->{ VALUE() } = $value;

      # get the name for exittype and exitcode
      if ( exists EXIT_MAP->{$code} ) {
        my $sql = 'SELECT name FROM idx WHERE site=? AND id=? AND type=?';
        my $name = $self->_idb->select_row( $sql, $self->org->get_field( EXITCS() ), $value, EXIT_MAP()->{$code} )->{ NAME() };
        if ( $name =~ /\S/ ) {
          $result->{ NAME() } = $name;
        }
      }
    }
    if ( @codes == 1 ) {
      $dispo = $result;
    }
    else {
      $dispo->{$code} = $result;
    }
  }
  return $dispo;
}

# Method:  get_dob
# Purpose: Get the date of birth
# Params:  None
# Returns: formatted date of birth (MM/DD/YYYY)
sub get_dob {
  my $self = shift;
  return IBEX::Time::short_date( $self->get_field( DOB() ) ) || NULL();
}

# Method:  get_done
# Purpose: Get done values
# Params:  none
# Returns: hashref containing:
#           readytogo: true if Y
#           done:      list of done
sub get_done {
  my $self = shift;
  my $data = {
    READYTOGO() => ( $self->get_field( READYTOGO() ) eq YES() ),
    DONE() => [],
  };

  if ( my $cms = $self->get_field( CMS() ) ) {
    push @{ $data->{ DONE() } }, {
      CLASS() => 'cms_score',
      TEXT()  => $cms,
      };
  }

  foreach my $ord ( @{ DONE_FIELDS() } ) {
    if ( my $value = $self->get_field( $ord->[ KEY() ] ) ) {
      push @{ $data->{ DONE() } }, {
        CLASS() => 'done_' . $ord->[ VAL() ],
        TEXT()  => $value,
        };
    }
  }

  if ( $self->get_field( VSDATE() ) =~ /\S/ ) {
    my $class = VS_DONE_CLASS->{ $self->get_vs_level };
    push @{ $data->{ DONE() } }, {
      CLASS() => VS_DONE_CLASS->{ $self->get_vs_level },
      TEXT()  => 'V',
      };
  }

  if ( $self->get_field( ORD32() ) eq YES() ) {
    push @{ $data->{ DONE() } }, {
      CLASS() => 'done_attending_note',
      TEXT()  => '&#8730',
      };
  }

  if ( my $ord44 = $self->get_field( ORD44() ) ) {
    foreach my $x ( 0, 1 ) {
      if ( my $level = RULE_LEVEL_MAP->{ substr( $ord44, $x, 1 ) } ) {
        $level .= '_rn' if $x;
        push @{ $data->{ DONE() } }, { IMAGE() => 'rule_' . $level . '.gif', };
      }
    }
    my $md_rule = substr( $ord44, 0, 1 );
    my $rn_rule = substr( $ord44, 1, 1 );
    my $md_tsg  = substr( $ord44, 2, 1 );
    my $rn_tsg  = substr( $ord44, 3, 1 );

    if ( ( $md_rule eq 'Y' && $md_tsg eq 'Y' ) || ( $rn_rule eq 'Y' && $rn_tsg eq 'Y' ) ) {
      push @{ $data->{ DONE() } }, { IMAGE() => 'risk_high.gif', };
    }
  }

  if ( $self->org->get_field( GOTHIE() ) eq YES() ) {
    my $ccd = $self->get_field( CCD_CONFIRMATION() );
    my @title;
    push @title, 'Allergy Data Not Confirmed'            if $ccd =~ /A/;
    push @title, 'Current Medication Data Not Confirmed' if $ccd =~ /M/;
    push @title, 'Problem List Data Not Viewed'          if $ccd =~ /P/;
    push @title, 'External Data Not Viewed'              if $ccd =~ /O/;
    if (@title) {
      push @{ $data->{ DONE() } }, {
        TITLE() => join( "\n", @title ),
        IMAGE() => 'ext_info.gif',
      };
    }
  }

  if ( $self->org->get_org_option( IBEX::OrgOptions::HIS() ) eq IBEX::OrgOptions::MEDITECH() && $self->get_field( UNIT() ) ) {
    push @{ $data->{ DONE() } }, { IMAGE() => 'mt.gif', };
  }

  if ( $self->org->get_org_option( IBEX::OrgOptions::CAREBRIDGE() ) eq IBEX::OrgOptions::YES() && $self->get_field( CAREBRIDGE() ) ) {
    require IBEX::CareBridge;
    my $cb_obj = IBEX::CareBridge->new( { PAT() => $self, ORG() => $self->org() } );
    if ( my $image = $cb_obj->get_img( $cb_obj->get_last() ) ) {
      push @{ $data->{ DONE() } }, { IMAGE() => $image, };
    }
  }

  if ( my $medrecon_needed = $self->get_field( MEDRECON_NEEDED() ) ) {
    if ( $medrecon_needed =~ /\S/ ) {
      push @{ $data->{ DONE() } }, { IMAGE() => ( ( $medrecon_needed eq YES() ) ? 'rec_not_done.gif' : 'rec_done.gif' ), };
    }
  }
  return $data;
}

# Method:  get_drs_init
# Purpose: Get the initials for the requested user num
# Params:  0: user num
# Returns: user initials
sub get_drs_init {
  my $self = shift;
  my $user = shift;

  my $inits = $self->_get_param( DRS_INITS() ) || {};
  if ( !exists $inits->{$user} ) {
    my @users = ($user);
    foreach my $field ( @{ DRS_FIELDS() } ) {
      if ( my $user = $self->get_field($field) ) {
        push @users, $user if !exists $inits->{$user};
      }
    }
    my $sql = 'SELECT num,init FROM drs WHERE num IN (' . join( COMMA(), ('?') x @users ) . ')';
    while ( my $drs = $self->_idb->select_rows( $sql, @users ) ) {
      $inits->{ $drs->{ NUM() } } = $drs->{ INITIALS() };
    }
    $self->_set_param( DRS_INITS(), $inits );
  }
  return exists $inits->{$user} ? $inits->{$user} : $user;
}

# Method:  get_field
# Purpose: Gets the requested pat/hst field
# Params:  0: field
# Returns: value
sub get_field {
  my $self  = shift;
  my $field = shift;

  return $self->{'_fields'}->{$field};
}

# Method:  get_follow_ups
# Purpose: Get follow up contacts
# Params:  none
# Returns: Array ref of contacts
sub get_follow_ups {
  my $self = shift;

  my @contacts;
  my $idb = $self->_idb();
  my $sql = 'SELECT f.*
    FROM fax f, trx t
    WHERE f.num = t.alienkey
    AND f.site = t.site
    AND t.site=?
    AND t.ibex=?
    AND t.type=?
    AND t.status=?
    ORDER BY name';
  while ( my $data = $idb->select_rows($sql, $self->_site(), $self->ibex(), 'F', 'A') ) {
    push @contacts, $data;
  }
  return \@contacts;
}


# Method:  get_gender
# (Can also be used as a package sub, if supplied a gender code.)
# Purpose: Get gender (without system, to be displayed as text) or full gender label
# Params: 0: flag for full text, or optional gender system if called as package sub
# Returns: full gender text or gender value
sub get_gender {
  my $self_or_code = shift;
  my $full;
  my $system;

  my $gender_identity_mismatch;
  if (ref $self_or_code) {
    $full = shift;
    my $self = $self_or_code;
    if (!$full) {
      $gender_identity_mismatch = gender_and_identity_are_mismatched({'is_female'    => $self->is_female(),
                                                                      'is_male'      => $self->is_male(),
                                                                      'ident_female' => $self->identifies_as_female(),
                                                                      'ident_male'   => $self->identifies_as_male(),
                                                                     });
    }
  } else {
    $system = shift;
  }

  my $gender_code = get_gender_code($self_or_code, $system);

  if (exists GENDER_MAP->{$gender_code}) {
    if ( $full ) {
      return GENDER_MAP->{$gender_code}{'label'};
    } else {
      return mark_if_mismatched(GENDER_MAP->{$gender_code}{'gender'}, $gender_identity_mismatch);
    }
  }

  # Unrecognized and unparsable code in pat table (or whatever we were handed, if called as a package sub).  Just return it.
  return $gender_code;
}

# Method:  get_gender_age
# Purpose: Get the gender age formatted text
# Params:  none
# Returns: formatted gender and age
sub get_gender_age {
  my $self = shift;
  return $self->get_gender() . $self->get_age();
}

# Method:  get_gender_age_dob
# Purpose: Get the gender age date of birth formatted text
# Params:  None
# Returns: formatted gender, age and date of birth
sub get_gender_age_dob {
  my $self = shift;
  return $self->get_gender_age() . ( $self->get_dob() ? ' (' . $self->get_dob() . ')' :
                                   $self->_ectas_on() && $self->get_age() ? ' (estimated)' : '');
}

# Method:  get_gender_code
# (Can also be used as package sub.)
# Purpose: Return gender code derived from gender and gender system from pat/hst table
# Params:  none (if method) OR gender and (optional) system (if package sub)
# Returns: full gender code
sub get_gender_code {
  my $input_code = shift; # if normalized version is not a recognized code we return the supplied value
  my $gender_code; # normalized
  my $self;
  my $gender_system;

  if (ref $input_code) {
    $self = $input_code;
    $input_code  = $self->get_field(GENDER());
  } else {
    $gender_system = shift;
  }

  return _normalize_gender_code($input_code, $gender_system);
}

# Method: get_gender_discrepancy_text
# Purpose: provide notation used on Patient Data and Dispo pages if patient was assigned
# a gender under a different system than the current one
# Params: none
# Returns: text value which is either '' if no discrepancy or the discrepancy notation
sub get_gender_discrepancy_text {
  my $self = shift;
  my $discrepancy_text = '';

  if ($self->get_gender_code() =~ /\S/) {
    my $pat_gender_system = $self->get_gender_system();
    my $site_gender_system = IBEX::SitePreferences->new($self->_idb, $self->_site)->get(IBEX::SitePreferences::ORG_PREFERENCES)->{'gender_system'};

    if ($pat_gender_system ne $site_gender_system) {
      $discrepancy_text = <<EOT;
(Previously entered as @{[IBEX::SitePreferences::GENDER_SYSTEM_TABLE()->{$pat_gender_system}]}: @{[$self->get_gender(1)]})
EOT
    }
  }

  return $discrepancy_text;
}

# Method: get_gender_map
# (Can also be used as a package sub, if supplied a gender code.)
# Purpose: return hash ref containing the entry from GENDER_MAP whose key is object's gender code, or the supplied code if called as a package sub
# Params: none (method), or supplied code (package sub) plus optional gender system
# Returns: hashref containing appropriate entry from GENDER_MAP
sub get_gender_map {
  my $self_or_code = shift;
  my $gender_system = shift;
  my $gender_code = get_gender_code($self_or_code, $gender_system);

  my $gender_map;
  if (exists GENDER_MAP->{$gender_code}) {
    $gender_map = \%{GENDER_MAP->{$gender_code}};
  } else {
    # Unrecognized and unparsable code in pat table (or whatever we were handed, if called as a package sub).  Just return it.
    $gender_map = {'gender' => $gender_code,
                   'label'  => $gender_code,
                   'system' => '',
                  };
  }

  return $gender_map;
}

# Method:  get_gender_system
# (Can also be used as a package sub, if supplied a gender code.)
# Purpose: return system (e.g. 'GE' for 'Gender' or 'BS" for 'Birth Sex') for patient's gender code
# Params:  none (method), or supplied code (package sub)
# Returns: gender system, or undef if unrecognized system/code
sub get_gender_system {
  my $self_or_code = shift;
  my $gender_code = get_gender_code($self_or_code);
  if (exists GENDER_MAP->{$gender_code}) {
    return GENDER_MAP->{$gender_code}{'system'};
  } else {
    return;
  }
}

# Method:  get_header_bar
# Purpose: Gets the header bar
# Params:  0: hashref of parameters
# Returns: header bar html
sub get_header_bar {
  my $self = shift;
  my $header = shift || {};

  my $header_bar = IBEX::Patient::HeaderBar->new($self);
  foreach my $param ( AERIAL(), NO_LINK(), CHART_LOCK() ) {
    $header_bar->param( $param, $header->{$param} );
  }
  return $header_bar;
}

# Method:  get_height
# Purpose: Gets the height value
# Params:  0: optional flag to return only the numeric portion of the height
# Returns: formatted height text
sub get_height {
  my $self   = shift;
  my $numeric_only = shift;

  my $height = IBEX::Utils::numeric_value($self->get_field(HEIGHT()));
  return $height if $numeric_only;

  if ( $height > 0 ) {
    $height .= ' cm';
  }
  else {
    $height = NULL();
  }
  return $height;
}

# Method:  get_length_of_stay
# Purpose: Gets the time the patient has been in the ED
# Params:  None
# Returns: Time patient has been (or was, for archived patients) in the ED
##           in the form H:MM (or :MM if no hours)
sub get_length_of_stay {
  my $self = shift;

  my $los_mins;
  if ($self->archived) {
    $los_mins = $self->get_field('losmins');
  }
  else {
    $los_mins = IBEX::Time::diff_minutes($self->ibex);
  }

  return IBEX::Time::minutes_to_los($los_mins);
}

# Method:  get_name
# Purpose: Gets the formatted name
#          Note: this is related to get_name_no_object. Changes here will require changes there.
# Params:  0: config parameter hashref
#               truncate: Boolean for whether or not this name should be
#                         truncated.
#               for_mini_label: Boolean for whether or not this name will be
#                               used on mini-labels.  Mini-labels use a
#                               different from of truncation than standard
#                               display, since they allow fewer characters.
#               reverse: Boolean for whether or not the first name should be
#                        printed first.  Default is for the last name to
#                        come first, in the following format:
#                          lname, fname mname suffix
#                        If set, format will become:
#                          fname mname lname suffix
# Returns: name as string
sub get_name {
  my $self = shift;
  my $config = ref $_[0] eq ref {} ? shift : {};

  # The basic idea is to build format data and order data
  #
  # $format hash contains format data for displaying each name field
  #   contains keys for each name field
  #   each name hash contains:
  #     length    => length to crop field
  #     delimiter => text to append after field
  my $has;
  my $format = {};
  foreach my $field (@{NAME_FIELDS()}) {
    $format->{$field} = {
      LENGTH()    => NULL(),
      DELIMITER() => SPACE(),
    };
    $has = 1 if $self->get_field($field) =~ /\S/;
  }
  return if !$has;
  $format->{SUFFIX()}->{DELIMITER()} = NULL();

  # build the initial order
  my @order;
  if ($config->{REVERSE()}) {
    @order = (FNAME(),MNAME(),LNAME(),SUFFIX());
  }
  else {
    $format->{LNAME()}->{DELIMITER()} = COMMA().SPACE();
    @order = @{NAME_FIELDS()};
  }

  # see if the name needs to be truncated
  if ( $config->{TRUNCATE()} ) {

    # Determine maximum allowable length for name
    my $max_length = $config->{MINI_LABEL()} ? MINI_LENGTH() : SHORT_LENGTH();

    # build a hash containing the lengths
    my $length = {};
    foreach my $field ( @{ NAME_FIELDS() } ) {
      $length->{$field} = length $self->get_field($field);
    }

    # org setting for middle names
    if ( $self->org->get_org_option( IBEX::OrgOptions::FULL_MIDDLE_NAMES() ) eq IBEX::OrgOptions::NO() ) {
      $format->{ MNAME() }->{ LENGTH() } = 1;
      $length->{ MNAME() } = 1 if $length->{ MNAME() };
    }

    # add up the lengths
    my $l = 0;
    foreach my $field (@order) {
      if ( $length->{$field} ) {
        $l += $length->{$field};
        $l += length $format->{$field}->{ DELIMITER() };
      }
    }

    # too long, crop more
    if ( $l > $max_length ) {

      # set first name initial
      $format->{ FNAME() }->{ LENGTH() } = 1;

      # cropping for mini labels
      if ( $config->{ MINI_LABEL() } ) {
        if ( $length->{ LNAME() } > 11 ) {
          $format->{ LNAME() }->{ LENGTH() }    = 10;
          $format->{ LNAME() }->{ DELIMITER() } = DOT() . $format->{ LNAME() }->{ DELIMITER() };
        }
        $format->{ FNAME() }->{ DELIMITER() } = DOT() if !$config->{ REVERSE() };

        # don't include middle name
        for ( my $x = 0; $x < @order; $x++ ) {
          if ( $order[$x] eq MNAME() ) {
            splice @order, $x, 1;
            last;
          }
        }
      }

      # cropping for truncate
      else {
        $format->{ FNAME() }->{ DELIMITER() } = DOT();

        # set middle name initial
        $format->{ MNAME() }->{ LENGTH() } = 1;
        $format->{ MNAME() }->{ DELIMITER() } = $config->{ REVERSE() } ? DOT() . SPACE() : DOT();
      }
    }
  }

  # build the name format and names list
  my $name_format = NULL();
  my @name_parts;
  foreach my $field (@order) {
    $name_format .= FORMAT();
    $name_format .= DOT() . $format->{$field}->{ LENGTH() } if $format->{$field}->{ LENGTH() };
    $name_format .= STRING() . $format->{$field}->{ DELIMITER() };
    push @name_parts, $self->get_field($field);
  }

  # build the name
  my $patname = sprintf $name_format, @name_parts;

  # Remove extra whitespace and return the name
  $patname =~ s/^\s+//;
  $patname =~ s/\s+$//;
  $patname =~ tr/ //s;

  return $patname;
}

# Method:  get_name_no_object
# Purpose: Gets the formatted name w/o the blessed IBEX::Patient object
#          Note: this is based upon get_name. Changes in get_name will require changes here.
# Params:  0: hashref of patient data including key(s) for name info
# Returns: name as string
sub get_name_no_object {
  my $data = shift;

  return unless ref $data eq ref {};
  # The basic idea is to build format data and order data
  #
  # $format hash contains format data for displaying each name field
  #   contains keys for each name field
  #   each name hash contains:
  #     length    => length to crop field
  #     delimiter => text to append after field
  my $has;
  my $format = {};
  foreach my $field (@{NAME_FIELDS()}) {
    $format->{$field} = {
      LENGTH()    => NULL(),
      DELIMITER() => SPACE(),
    };
    $has = 1 if $data->{$field} =~ /\S/;
  }
  return if !$has;
  $format->{SUFFIX()}->{DELIMITER()} = NULL();

  # build the initial order
  $format->{LNAME()}->{DELIMITER()} = COMMA().SPACE();
  my @order = @{NAME_FIELDS()};

  # build the name format and names list
  my $name_format = NULL();
  my @name_parts;
  foreach my $field (@order) {
    $name_format .= FORMAT();
    $name_format .= DOT() . $format->{$field}->{ LENGTH() } if $format->{$field}->{ LENGTH() };
    $name_format .= STRING() . $format->{$field}->{ DELIMITER() };
    push @name_parts, $data->{$field};
  }

  # build the name
  my $patname = sprintf $name_format, @name_parts;

  # Remove extra whitespace and return the name
  $patname =~ s/^\s+//;
  $patname =~ s/\s+$//;
  $patname =~ tr/ //s;

  return $patname;
}

# Method:  get_orders
# Purpose: Get orders
# Params:  none
# Returns: arrayref of orders
sub get_orders {
  my $self = shift;
  return if !$self->ibex;
  my @orders;

  # Outstanding order
  if ( $self->get_field( ORD47() ) eq YES() ) {
    push @orders, { IMAGE() => 'redcheck.gif', };
  }

  # Results not viewed
  if ( my $ord27 = $self->get_field( ORD27() ) ) {
    if ( $ord27 eq ABNORMAL() ) {
      push @orders, { IMAGE() => 'rord.gif', };
    }
    else {
      push @orders, { IMAGE() => 'gord.gif', };
    }
  }

  foreach my $order ( @{ ORDERS_FIELDS() } ) {
    my $color;
    my $class = NULL();
    my $value;
    if ( ref $order eq ref [] ) {
      $color = $self->get_field( $order->[ KEY() ] );
      $value = $order->[ VAL() ];
    }
    else {
      ( $color, $value ) = split NULL(), $self->get_field($order);
      $class = '_custom';
    }
    if ( exists ORDERS_CLASS->{$color} ) {
      push @orders, {
        CLASS() => ORDERS_CLASS->{$color} . $class,
        TEXT()  => $value,
        };
    }
  }

  push @orders, {
    CLASS() => REGISTERED_CLASS->[ $self->registered() ] . ' smaller',
    TEXT()  => '*',
    };

  return \@orders;
}

# Method:  get_pmd
# Purpose: Get the requested PMDs
# Params:  0+: pat/hst PMD fields (optional)
# Returns: requested PMD
#           or
#          hashref of requested PMDs
sub get_pmd {
  my $self   = shift;
  my @fields = @_;

  # load requested or all
  my @pmds;
  foreach my $field (@fields) {
    if ( grep { $field eq $_ } @{ PMD_FIELDS() } ) {
      push @pmds, $field;
    }
  }
  if ( !@pmds ) {
    @pmds = @{ PMD_FIELDS() };
  }

  my $data;
  foreach my $pmd (@pmds) {
    my $doc = $self->get_field($pmd);
    if ( @pmds == 1 ) {
      $data = $doc;
    }
    else {
      $data->{$pmd} = $doc;
    }
  }
  return $data;
}

# Method:  get_problem_list
# Purpose: Get the list of problems for the patient
# Params:  none
# Returns: array of problems
sub get_problem_list {
  my $self = shift;

  require IBEX::ProblemList;
  my $problem_list = IBEX::ProblemList->new( 'db' => $self->_idb, 'patient' => $self );
  return $problem_list->get_problems;
}

# Method:  get_rntimer
# Purpose: Get RN timer data
# Params:  none
# Returns: hashref
sub get_rntimer {
  my $self = shift;
  return if !$self->ibex;

  my $data;

  if ( $self->org->get_org_option( IBEX::OrgOptions::ADV_ADM_RN_CHART() ) eq IBEX::OrgOptions::YES()
    && $self->org->get_org_option( IBEX::OrgOptions::ADV_ADM_RISK_CHART() ) eq IBEX::OrgOptions::YES()
    && ( my $org_timer = $self->org->get_field( RNTIMER() ) ) )
  {

    my $timer   = 60 * ( $self->get_field( RNTIMERSET() ) || $org_timer );
    my $seconds = $timer - IBEX::Time::diff_seconds( IBEX::Time::timestamp( $self->get_field( RNTIMER() ) ) );
    my $sign    = $seconds < 0 ? NEG() : NULL();
    my $display = IBEX::Time::seconds_to_los( abs($seconds) );

    $data = {
      TIMER()   => $timer,
      SECONDS() => $seconds,
      DISPLAY() => $sign . $display,
    };
  }
  return $data;
}

# Method:  get_table
# Purpose: Get the table the patient data came from
# Params:  None
# Returns: name of table the data was stored in
sub get_table {
  my $self = shift;
  return $self->archived() ? HST() : PAT();
}

# Method:  get_timer
# Purpose: Get formatted requested timer field
# Params:  0: pat/hst timer field
# Returns: formatted timer text
sub get_timer {
  my $self  = shift;
  my $timer = shift;
  return IBEX::Time::seconds_to_los( IBEX::Time::diff_seconds( IBEX::Time::timestamp( $self->get_field($timer) ) ) );
}

# Method:  get_urgency
# Purpose: Gets urgency
# Params:  none
# Returns: urgency
sub get_urgency {
  my $self = shift;
  my $urg;
  if ( $self->archived ) {
    my $sql = 'SELECT misc FROM idx WHERE id=? AND type=? AND site=?';
    $urg = $self->_idb->select_row( $sql, $self->get_field( EUN() ), URGENCY(), $self->org->get_field( URGCS() ) )->{ MISC() };
  }
  else {
    $urg = $self->get_field( ORD42() );
  }
  return ($urg) ? $urg : 'N';
}

# Method:  get_vs_bp
# Purpose: Get vssys and vsdia as vsbp
# Params:  none
# Returns: VSBP value
sub get_vs_bp {
  my $self = shift;
  my @bp;
  foreach my $field ( VSSYS(), VSDIA() ) {
    my $value = $self->get_field($field);
    push @bp, $value if $value =~ /\S/;
  }
  return join '/', @bp;
}

# Method:  get_vs_field
# Purpose: Gets requested VS fields
# Params:  0+: VS fields (optional)
# Returns: requested VS value
#           or
#          hashref of requested VS values
sub get_vs_field {
  my $self   = shift;
  my @fields = @_;

  # requested values or all values
  my @vs_fields;
  foreach my $field (@fields) {
    if ( grep { $field eq $_ } @{ VS_FIELDS() } ) {
      push @vs_fields, $field;
    }
  }
  if ( !@vs_fields ) {
    @vs_fields = @{ VS_FIELDS() };
  }

  my $data;
  foreach my $field (@vs_fields) {
    # VSBP is a calculated field
    my $attrib = ( $field eq VSBP() ) ? $self->get_vs_bp() : $self->get_field($field);
    if ( @vs_fields == 1 ) {
      $data = $attrib;
    }
    else {
      $data->{$field} = $attrib;
    }
  }
  return $data;
}

# Method:  get_vs_level
# Purpose: Check the level field for the requested VS field or all fields
# Params:  0: vs field
# Returns: VSNORM, VSWARN, or VSSEVERE
sub get_vs_level {
  my $self  = shift;
  my $field = shift;

  # get a list of VS levels to check
  #  default to all
  my @fields;
  if ( exists VS_LEVELS->{$field} ) {
    push @fields, VS_LEVELS->{$field};
  }
  else {
    @fields = values %{ VS_LEVELS() };
  }

  # append them all to one string
  my $level = NULL();
  foreach my $f (@fields) {
    $level .= $self->get_field($f);
  }

  # check against the ranges
  my $value = VS_CLASS_NORM();
  if ( $level =~ /${\VS_SEVERE}/ ) {
    $value = VS_CLASS_SEVERE();
  }
  elsif ( $level =~ /${\VS_WARN}/ ) {
    $value = VS_CLASS_WARN();
  }
  return $value;
}

# Method:  get_vs_stamp
# Purpose: Gets the VS user/timestamp
# Params:  none
# Returns: user/timestamp
sub get_vs_stamp {
  my $self = shift;
  my @vs_stamp;
  if ( my $vsuser = $self->get_field( VSUSER() ) ) {
    push @vs_stamp, $self->get_drs_init($vsuser);
  }
  if ( my $vsdate = $self->get_field( VSDATE() ) ) {
    push @vs_stamp, IBEX::Time::date2str($vsdate);
  }
  return join SPACE(), @vs_stamp;
}

# Method:  get_weight
# Purpose: Gets the weight value
# Params:  0: optional flag to return only the numeric portion of the weight
# Returns: formatted weight text
sub get_weight {
  my $self   = shift;
  my $numeric_only = shift;

  my $weight = IBEX::Utils::numeric_value($self->get_field(WEIGHT()));
  return abs($weight) if $numeric_only;

  if ( $weight > 0 ) {
    $weight .= ' kg';
  }
  elsif ( $weight < 0 ) {
    $weight = abs($weight) . ' kg (est.)';
  }
  else {
    $weight = NULL();
  }
  return $weight;
}

# Method:  get_weight_height
# Purpose: Gets the weight and height formatted text
# Params:  None
# Returns: formatted weight and height
sub get_weight_height {
  my $self = shift;
  my $weight = $self->get_weight();
  my $height = $self->get_height();
  my @text;
  push @text, $weight if $weight;
  push @text, $height if $height;
  return join '/', @text;
}

# Method:  ibex
# Purpose: Set and get IBEX number
# Params:  0: IBEX number (optional)
# Returns: IBEX number
sub ibex {
  my $self = shift;
  my $ibex = shift;

  if ($ibex) {
    $self->{ IBEX() } = $ibex;
  }
  return $self->{ IBEX() };
}



# A package sub, not a method
# Purpose: Returns a list of gender codes corresponding to a given system (for example, for one-off callers generating their own dropdown
# where build_gender_dropdown_options would not really be suitable)
# Params: 0: The gender system used (e.g. "Gender" vs "Birth Sex")
sub list_gender_codes_in_system {
  my $system = shift;

  return sort {GENDER_MAP->{$a}{'label'} cmp GENDER_MAP->{$b}{'label'}} grep {GENDER_MAP->{$_}{'system'} eq $system} keys %{GENDER_MAP()};
}

# Method:  load
# Purpose: Loads the patient data
# Params:  0: pat hashref or IBEX number
# Returns: IBEX number if found
sub load {
  my $self = shift;
  my $data = shift;

  # clears old data
  $self->_reset();

  my $pat;

  if ( $data ) {
    if ( !ref $data ) {
      # IBEX number
      foreach my $table ( PAT(), HST() ) {
        my $sql = "SELECT $table.*, adr.addr1, adr.addr2, adr.city, adr.state, adr.zip as adr_zip, adr.h_phone, adr.w_phone FROM $table " .
          "left join adr on $table.medrec = adr.medrec and $table.site = adr.site " .
          "WHERE $table.ibex=?";
        $pat = $self->_idb->select_row( $sql, $data );
        last if ( exists $pat->{ IBEX() } );
      }
      $self->load_ids($pat->{IBEX()});
    } else {
      $pat = {%{$data}}; # copy so we don't overwrite user's supplied hash
    }

    $pat->{GENDER()} = _normalize_gender_code($pat->{GENDER()}, $pat->{GENDER_SYSTEM()});
    delete $pat->{GENDER_SYSTEM()}; # not needed by the object once the code is normalized to include the system

    $self->{'_fields'} = $pat;
  }

  return $self->ibex($pat->{ IBEX() }) if exists $pat->{ IBEX() };
}

# Method:  load_ids
# Purpose: Load the ids the patient has
# Params:  0: ibex
# Returns: hashref of patient ids
sub load_ids {
  my $self = shift;
  my $ibex = shift;

  my $idb = $self->_idb();
  my %ids;
  while (my $res = $idb->select_rows_sp('pc_patient_get_ids', [{'name' => 'ibex', 'value' => ($self->ibex() || $ibex), 'type' => DBI::SQL_VARCHAR}])) {
    $ids{$res->{'patient_id_type_id'}} = $res->{'patient_id'};
  }
  return $self->{'ids'} = \%ids;
}

# Method:  map_gender_display
# Purpose: Map the display of the patients' gender, marking mismatches with an *
# Params:  0: an array ref of hashes (patient info), with gender and gender_system
#          1: an IBEX::DB object
#          2: the current site
# Returns: None, but modifies the hashes passed in
sub map_gender_display {
  my $patients = shift;
  my $idb = shift;
  my $site = shift;

  my $gi_map = make_gender_identity_map($idb, $site);

  for my $patient (@{$patients}) {
    next unless $patient->{'gender'} =~ /\S/;
    my $has_gi;
    my @gi_codes;
    while (my $demo = $idb->select_rows_sp('pc_patient_get_demo', {'ibex' => $patient->{'ibex'}, 'site' => $site})) {
      next unless $demo->{'type'} eq GENDER_IDENTITY_TYPE();
      push @gi_codes, ($demo->{'id'} =~ /\S/ ? $demo->{'id'} : $demo->{'other_text'});
    }

    my $gender_code = get_gender_code($patient->{'gender'}, $patient->{'gender_system'});
    my $gender_identity_mismatch;
    $gender_identity_mismatch = gender_and_identity_are_mismatched({'is_female'    => is_female($gender_code),
                                                                    'is_male'      => is_male(  $gender_code),
                                                                    'ident_female' => identifies_as_female($patient->{'ibex'}, $gi_map, @gi_codes),
                                                                    'ident_male'   => identifies_as_male(  $patient->{'ibex'}, $gi_map, @gi_codes),
                                                                   });
    $patient->{'gender_display'} = mark_if_mismatched(get_gender($gender_code), $gender_identity_mismatch);
  }

  return;
}

sub make_gender_identity_map {
  my $idb  = shift;
  my $site = shift;

  my $gi_map;

  my $sql = q{SELECT name, id FROM idx WHERE site=? AND type=? AND status='A'};
  my @sql_params = ($site, GENDER_IDENTITY_TYPE);
  while (my $res = $idb->select_rows($sql, @sql_params)) {
    $gi_map->{$res->{'id'}} = $res->{'name'};
  }

  return $gi_map;
}

sub mark_if_mismatched {
  my $gender   = shift;
  my $mismatch = shift;

  return $gender . ($mismatch ? MISMATCH_MARKER() : '');
}

# Method:  org
# Purpose: Sets the org hash or Gets the requested org field or all fields
# Params:  0: org hash (optional)
#          1: field (optional)
# Returns: value or org hashref
sub org {
  my $self = shift;
  my $org  = shift;

  if ( $org || !$self->_get_param( ORG() ) ) {
    if ( !$org ) {
      if ($IBEX::AUTH::MasterPage) {
        $org = $IBEX::AUTH::MasterPage->org;
      }
      else {
        $org = $self->_site;
      }
    }
    if ( ref $org ne 'IBEX::Org' ) {
      $org = IBEX::Org->new($org);
    }
    $self->_set_param( ORG(), $org );
    $self->_site( $org->get_field('site') );
  }
  return $self->_get_param( ORG() );
}

# Method:  registered
# Purpose: Get registered level
# Params:  none
# Returns: 0, 1, or 2
sub registered {
  my $self  = shift;
  my $level = 0;
  if ( $self->get_field( MEDREC() ) =~ /\S/
    && $self->get_field( ACCTNUM() ) =~ /\S/ )
  {
    $level++;
    my $bluecode = $self->org->get_org_option(IBEX::OrgOptions::ORDERS_BLUE_CODE);
    if ( ( $bluecode eq IBEX::OrgOptions::ZIPCODE() && $self->get_field( ZIP() ) )
      || ( $bluecode eq IBEX::OrgOptions::PAYCODE() && $self->get_field( PAYCODE() ) ) )
    {
      $level++;
    }
  }
  return $level;
}

# Method: remove_ccd_indicators
# Purpose: remove letter ids (A, M, P, etc.) from the patient's ccd_confirmation
# Params: 0 .. n - the letter ids to remove from the patient's ccd_confirmation
# Returns: the updated value of the patient's ccd_confirmation
sub remove_ccd_indicators {
  my $self = shift;
  my @ccd_letters_to_remove = @_;

  my $ccd_confirmation = $self->get_field(CCD_CONFIRMATION());
  my $remove_letters = join '|', @ccd_letters_to_remove;
  $ccd_confirmation =~ s/$remove_letters//;

  $self->set_fields(CCD_CONFIRMATION(), $ccd_confirmation);

  return $ccd_confirmation;
}

# Method:  set_demo
# Purpose: Set the demographics data for a type (with or w/o the other_text) or multiple types w/o other_text
# Params:  0: hashref of types or type ids (if other included, then must have key equal to other value)
#          1: (optional but required if other included) demographic type like 'race', 'ethnicity', 'sexual_orientation', 'gender_identity'
#          2: (optional) other value
# Returns: none
sub set_demo {
  my $self = shift;
  my $data = shift;
  my $type = shift;
  my $other = shift;

  return if ref $data ne ref {} || ($other && !$type);

  my $sql_ins = 'INSERT INTO demographics (ibex,id,type,site,other_text) VALUES (?,?,?,?,?)';
  my $sql_del = 'DELETE FROM demographics WHERE ibex=? AND id=? AND type=? AND site=? AND other_text IS NULL';
  my $sql_del_other = 'DELETE FROM demographics WHERE ibex=? AND id=? AND type=? AND site=? AND other_text=?';
  foreach my $key (keys %{DEMOGRAPHICS_MAP()}) {
    my $val = DEMOGRAPHICS_MAP()->{$key};
    my $ids;
    if ( !$type ) {
      $ids = $data->{$val};
    } elsif ($type && $type eq $val) {
      $ids = $data;
    } else {
      next;
    }
    # Get the original demographic data
    my %demos;
    my $old_other;
    my $sql = 'SELECT id,other_text FROM demographics WHERE ibex=? AND type=? AND site=?';
    while (my $res = $self->_idb->select_rows($sql, $self->ibex, $key, $self->_site)) {
      $demos{$res->{'id'} =~ /\S/ ? $res->{'id'} : $res->{'other_text'}} = 1;
	  $old_other = $res->{'other_text'} =~ /\S/ ? $res->{'other_text'} : undef;
    }
    # Delete must be handled before insert
    # Will get a duplicate constraint error if a other selection is changed to a different other selection
    foreach my $curr_id ( keys %demos ) {
      next if $ids->{$curr_id};
      unless ( $old_other ) {
        $self->_idb->execute($sql_del,$self->ibex,$curr_id,$key,$self->_site);
      } else {
        $self->_idb->execute($sql_del_other,$self->ibex,'',$key,$self->_site,$old_other);
      }
      delete $self->{'demographics'}->{$val}->{$curr_id};
    }
    foreach my $new_id ( keys %{$ids} ) {
      next if $demos{$new_id};
      $self->_idb->execute($sql_ins,$self->ibex,$new_id,$key,$self->_site,undef);
      $self->{'demographics'}->{$val}->{$new_id} = 1;
    }
    if ($other) {
      $self->_idb->execute($sql_ins,$self->ibex,'',$key,$self->_site,$other);
      $self->{'demographics'}->{$val}->{$other} = 1;
    }
  }

  return;
}

# Method:  set_fields
# Purpose: Set specified fields that are not read only
# Params:  0: hash or hashref of pat fields
# Returns: true if updated
sub set_fields {
  my $self = shift;
  my $fields = ref $_[0] eq ref {} ? shift : {@_};
  my @fields;
  my @values;
  foreach my $field (keys %{$fields}) {
    next unless $self->field_changed($field, $fields->{$field});
    $self->{'_fields'}->{$field} = $fields->{$field};

    my $gender_system;
    if ($field eq GENDER()) { # note no self; we need the values for the supplied code, not the existing one in the object
      ($fields->{$field}, $gender_system) = @{get_gender_map($fields->{$field})}{'gender', 'system'};
    }
    push @fields, $field.'=?';
    push @values, $fields->{$field};
    if ($field eq GENDER()) {
      push @fields, GENDER_SYSTEM() . '=?';
      push @values, $gender_system;
    }

    ## If we're clearing out one of the fields DrFirst uses, we want to update the
    ## Rcopia ID to make sure we resend the info.  We also want to clear DrFirst
    ## fields.
    if (RCOPIA_INFO_FIELDS()->{$field} && !$self->{'cleared_all_rcopia'}) {
      if (RCOPIA_ID_FIELDS()->{$field}) {
        $self->{'cleared_all_rcopia'} = 1;##If we've cleared all of the rcopia fields, we don't need to check again
        foreach my $col (@{RCOPIA_COLS()}) {
          ## continue if we're updating one of the fields (which really shouldn't happen)
          ## or if we are updating the rcopia column and it has already been handled (we don't want duplicates!)
          next if ($fields->{$col} || ($col eq 'rcopia' && $self->{'cleared_rcopia'}));
          push @fields, $col.'=?';
          push @values, undef;
          $self->{'_fields'}->{$col} = undef;
        }
      }
      elsif (!$self->{'cleared_rcopia'}) {
        $self->{'cleared_rcopia'} = 1;## keep track of the fact we've already updated the Rcopia ID
        push @fields, 'rcopia=?';
        push @values, undef;
        $self->{'_fields'}->{'rcopia'} = undef;
      }
    }
  }
  if (@fields && $self->ibex) {
    my $table = $self->get_table;
    return $self->_idb->execute("UPDATE $table SET ".join(', ',@fields).' WHERE ibex=?', @values, $self->ibex);
  }
  return;
}

# Method:  retrieve_tracking_board_patients
# Purpose: Get the list of patients needed for the tracking board
# Params:  0: the SQL used to get the patients
#          1: the parameters for the SQL
#          2: an IBEX::DB object
#          3: the current site
# Returns: an array of patients
sub retrieve_tracking_board_patients {
  my $sql    = shift;
  my $sql_params = shift;
  my $idb    = shift;
  my $site   = shift;

  my @patients;
  while (my $res = $idb->select_rows($sql, @{$sql_params})) {
    push @patients, $res;
  }

  map_gender_display(\@patients, $idb, $site);

  return @patients;
}

# Method:  triage
# Purpose: auto triage a patient
# Params:  0: $self
#          1: hashref of input params (will accept what ibex35 sends and
#               additionally includes the following keys of hashrefs:
#                 'vitals' - basic vital fields
#                 'ids'    - currently just ectas - must be unique key name
#               and the following keys:
#                 'bed'  - bed value as written to pat table
#                 'ward' - ward value as written to pat table
#                 'dept' - department value as written to pat table
#
#          2: hashref of data with following keys:
#               'chart_entry' - arrayref for charting entries
#               'posts'      - arrayref for templating posts
#               'merge_list'  - arrayref for info to be merged
#               'amb_date'    - scalar for ambulance date
#               'amb_time'    - scalar for ambulance time
#               'ambu_note'   - scalar for ambulance note
#               'greet_note'  - scalar for greet note
#               'call_note'   - scalar for call note
# Returns: 0: status (0: success, 1: failure)
#          1: arrayref of error messages
sub triage {
  my $self  = shift;
  my $input = shift;
  my $data  = shift;

  my ( $DEPT, $WARD, $BED, $VAL, $ICD, $CLR, $RISKRED, $RISKGREEN, $COMPLAINTCOLOR,
       $IBEX, $TRXFACE, $TRXAPC, $tname,
       $hname, $nct_num, $amb_tname, $amb_nct_num, %demos, %other_text, $free_text_checked
  );

  my @chart_entry = ref $data->{'chart_entry'} eq ref [] ? @{$data->{'chart_entry'}} : ();
  my @posts       = ref $data->{'posts'} eq ref [] ? @{$data->{'posts'}} : ();
  my @merge_list  = ref $data->{'merge_list'} eq ref [] ? @{$data->{'merge_list'}} : ();
  # set $MST appropriately; 'ms' nonempty or ectas on and no 'adp' key for step 1, otherwise full
  my $MST = ($input->{'ms'} || ($self->_ectas_on() && not exists $input->{'adp'})) ? '10' : '20';
  my $USER = $self->_user;

  my %INP = %{$input};
  foreach my $key ( keys %INP ) {
    my $value = $INP{$key};
    if ( ($key eq 'palert')   || ($key eq 'reg_ready') ||
         ($key eq 'nalert')   || ($key eq 'tmail')     ||
         ($key eq 'didphist') || ($key eq 'withdraw')  ||
         ($key eq 'tpage')    || ($key eq 'hidename')  ||
         ($key eq 'tralg')    || ($key eq 'trcm')      ||
         ($key eq 'erx_med_hst_consent') ) {
      $value = 'Y';
    }
    elsif ( $key eq 'suffix') {
      $value =~ tr/&//d;
    }
    elsif ( $key eq 'bed' || substr( $key, 0, 4 ) eq 'bed-') {
      if ( $value && $value !~ /\|/ ) {
        $BED = $value;
        next;
      }
      ( $DEPT, $WARD, $BED ) = split( /\|/, $value ) if ( $value );
    }
    elsif ( $key eq 'dept' ) {
      $DEPT = $value;
    }
    elsif ( $key eq 'ward' ) {
      $WARD = $value;
    }
    # Complaint input from the High Risk drop down or the hidden field
    # associated with a super search result option
    elsif ( $key eq 'complainthr' || $key eq 'complaint_disp') {
      ( $value, $ICD, $CLR ) = split /\|/, $value;
      if ($value =~ /\S/) {
        $RISKRED = '186';
        if ($CLR eq 'Z') {
          $RISKRED   = '186,187';
          $RISKGREEN = '186';
        }
        $INP{'complaint'} = triage_edt($value, 'complaint');
        $COMPLAINTCOLOR = ($CLR eq 'A') ? '' : $CLR;
        next;
      }
    }
    # Freetext complaint input without picking an option from the super
    # search results
    elsif ( $key eq 'complaint') {
      $INP{'complaint'} = triage_edt($value, $key) unless $INP{'complaint'} =~ /\S/;
      next;
    }
    elsif ($key eq 'pharm_val') {##pharmacy selection
      $INP{'pharmacy'} = $value;
      next;
    }
    elsif ($key eq GENDER()) {
      # Normalize with current gender system (in case the system was not set by e.g. an incoming interface message)
      $INP{$key} = _normalize_gender_code($INP{$key},
                                          IBEX::SitePreferences->new($self->_idb, $self->_site)->get(IBEX::SitePreferences::ORG_PREFERENCES)->{'gender_system'});
    }
    elsif ($key eq 'race_select' || $key eq 'race') {
      next unless ref $value || $value =~ /\S/;
      push @{$demos{'race'}}, (ref $value eq ref [] ? @{$value} : $value);
    }
	elsif ($key eq 'ethnicity') {
      next unless ref $value || $value =~ /\S/;
	  push @{$demos{'ethnicity'}}, (ref $value eq ref [] ? @{$value} : $value);
	}
	elsif ($key eq 'sexual_orientation') {
      next unless (ref $value || $value =~ /\S/) && (ref $value ne ref [] || $value->[0] =~ /\S/);
	  push @{$demos{'sexual_orientation'}}, (ref $value eq ref [] ? @{$value} : $value);
	}
	elsif ($key eq 'gender_identity') {
      next unless ref $value || $value =~ /\S/;
	  push @{$demos{'gender_identity'}}, (ref $value eq ref [] ? @{$value} : $value);
	}
    elsif ($key eq 'gender_identity_inp') {
      $free_text_checked = 1;
    }
    elsif ($key eq 'gender_identity_free_inp') {
      $other_text{'gender_identity'} = $value;
    }
    elsif ( substr( $key, 0, 3 ) eq 'VVE') {
      $value = triage_edt( $value );
      $key = substr($key, 3);
      $INP{$key} = $value;
      if ( $key eq 'Time_val' && $value =~ /\S/ ) {
        $INP{'Time_val_orig'} = $value;
        $INP{'time'}          = IBEX::Time::short_date_time( $value );
        next;
      }
    }
    elsif ( $key eq 'vitals' ) {
      next if ref $value ne ref {};
      my $vregex = qr/(?:Pulse|Resp|Temp|Pain|O21|BP|BPD|BPS|MAP|EndTidal)/i;
      foreach my $vkey (keys %{$value}) {
        next if $vkey !~ $vregex;
        $INP{$vkey} = $value->{$vkey};
      }
      next;
    }
    elsif ( $key eq 'ids' ) {
      next if ref $value ne ref {};
      foreach my $idkey (keys %{$value}) {
        # next if $INP{$idkey};  # needed?
        $INP{$idkey} = $value->{$idkey};
      }
      next;
    }
    $INP{ $key } = triage_edt( $value, $key );
  }

  foreach my $height_weight_field (qw(wtamt wtdec lbamt lbdec mtamt ftamt ftdec)) {
    next unless exists $INP{$height_weight_field};
    $INP{$height_weight_field} =~ tr/0-9//dc;
  }
  $INP{'fname'} =~ s/(\w+)/\u\L$1/g;
  $INP{'mname'} =~ s/(\w+)/\u\L$1/g;
  $INP{'lname'} =~ s/(\w+)/\u\L$1/g;

  if ( substr( $INP{'lname'}, 0, 2 ) eq 'Mc') {
    substr( $INP{'lname'}, 2, 1 ) =~ tr/a-z/A-Z/;
  }

  my $CIP = ($INP{'cit'} || $INP{'cig'} || $INP{'callin'} || $data->{'call_note'} =~ /\S/) ? 'Y' : undef;
  $MST += 2 if ( $INP{'reg_ready'} );

  my ($ABSWEIGHT, @ED_MESSAGES);
  if (exists $INP{'wtamt'} || exists $INP{'wtdec'} || exists $INP{'lbamt'} || exists $INP{'lbdec'}) {
    if ( ( $INP{'wtamt'} > 0 || $INP{'wtdec'} > 0 ) &&
         ( $INP{'lbamt'} > 0 || $INP{'lbdec'} > 0 ) ) {
      push @ED_MESSAGES, 'Enter only one type of weight';
    }
    if ( $INP{'wtamt'} > 0 || $INP{'wtdec'} > 0 ) {
      $INP{'weight'} = $INP{'wtamt'} . '.' . ($INP{'wtdec'} || 0);
    }
    elsif ( $INP{'lbamt'} > 0 || $INP{'lbdec'} > 0 ) {
      $INP{'weight'} = sprintf( '%.2f', ( $INP{'lbamt'} . '.' . $INP{'lbdec'} ) * 0.45359237 );
    }
    else {
      $INP{'weight'} = 0;
    }

    $ABSWEIGHT = $INP{'weight'};
    if ( $INP{'weight'} eq '.') {
      $INP{'weight'} = $ABSWEIGHT = 0;
    }
    elsif ( $INP{'wtest'} eq 'Y') {
      $INP{'weight'} = -$INP{'weight'};
    }
  }

  if (exists $INP{'mtamt'} || exists $INP{'ftamt'} || exists $INP{'ftdec'}) {
    if ( $INP{'mtamt'} > 0 && ( $INP{'ftamt'} > 0 || $INP{'ftdec'} > 0 ) ) {
      push @ED_MESSAGES, 'Enter only one type of height';
    }
    if ( $INP{'ftdec'} >= 12 && $INP{'ftamt'} > 0 ) {
      push @ED_MESSAGES,
        'In height/length, the number of inches should be less than 12';
    }
    if ( $INP{'mtamt'} > 0 || $INP{'mtdec'} > 0 ) {
      $INP{'height'} = $INP{'mtamt'} . '.' . $INP{'mtdec'};
    }
    elsif ( $INP{'ftamt'} > 0 || $INP{'ftdec'} > 0 ) {
      $INP{'height'} = sprintf( "%.2f", ( ( $INP{'ftamt'} * 12 ) + $INP{'ftdec'} ) * 2.54 );
    }
    else {
      $INP{'height'} = 0;
    }
  }

  my $JOHNDOE = 0;
  if ( $INP{'fname'} !~ /\S/ ) {
    $JOHNDOE++;
    $INP{'fname'} = ( is_female($INP{GENDER()})) ? 'Jane' : 'John';
  }

  if ( $INP{'lname'} !~ /\S/ ) {
    $JOHNDOE++;
    $INP{'lname'} = 'Doe';
  }

  require IBEX::AdmissionRequest;
  require IBEX::Bed;
  require IBEX::CustomIndicators;
  require IBEX::Department;
  require IBEX::Settings::Site;
  require IBEX::Ward;
  require 'lib04.ibx';
  require 'lib06.ibx';

  my $ROOT   = $self->org->get_field( ROOT() );
  my $SITE   = $self->org->get_field( SITE() );
  my $OPTS   = $self->org->org_options;
  my $site_settings = IBEX::Settings::Site->new({
    'site' => $SITE,
    'db' => $self->_idb
  });

  # get custom indicator hash data only when necessary
  my $custom_indicators_used = grep {substr($_,0,3) eq 'ci_' && $INP{$_} =~ /\S/} keys %INP;
  my $ci_hash = {};
  if ($custom_indicators_used) {
    my $ci_obj = IBEX::CustomIndicators->new($self->_idb, $SITE);
    my $ci_vals = $ci_obj->get_all_active_ci();
    foreach my $type (keys %{$ci_vals}) {
      my $uc_type = $INP{'ci_'.$type} =~ /\S/ ? $type : uc($type);
      $ci_hash->{$type} = $INP{'ci_'.$uc_type} if $INP{'ci_'.$uc_type} =~ /\S/;
    }
  }

  my $ADMITDAY  = ( localtime )[6];
  my $SYSDATE   = IBEX::Time::timestamp();
  my $ADMITDATE = substr($SYSDATE, 0, 12);

  my %dept_info = %{IBEX::Department::get_dept({'site' => $SITE, 'status' => IBEX::Department::ACTIVE()})};
  my $DEPTNAME = $dept_info{$DEPT}->{'name'};
  push @ED_MESSAGES, 'Not a valid department' if $DEPTNAME !~ /\S/;

  my %ward_info = %{IBEX::Ward::get_ward({'site' => $SITE, 'status' => [IBEX::Ward::ACTIVE(), IBEX::Ward::DEFAULT()]})};
  my $WARDNAME = $ward_info{$DEPT . '|' . $WARD}->{'name'};
  push @ED_MESSAGES, 'Not a valid ward' if $WARDNAME !~ /\S/;

  my ($DOB, $AGE, $AGEUNITS, $days_old);
  if (exists $INP{'dob_val'}) {
    require 'lib20.ibx';
    $DOB = substr($INP{'dob_val'}, 0, 8);
    $INP{'dob'} = $DOB;
    ($AGE, $AGEUNITS) = IBEX::Age::dob( $DOB );
    $days_old = IBEX::Age::daysold($AGE, $AGEUNITS);
    $INP{'age'} = $AGE;
    $INP{'ageunits'} = $AGEUNITS;
    push(@ED_MESSAGES, IBEX::Age::check_dob($DOB));
  }

  if ( $OPTS->is_YES(IBEX::OrgOptions::BROSELOW()) && $ABSWEIGHT > 2.4 &&
       $ABSWEIGHT < 36.1 && exists $INP{'weight'}) {
    my @brs = ( 3.5, 4.5, 5.5, 7.5, 9.5, 11.5, 14.5, 18.5, 23.5, 29.5, 36.1 );
    foreach my $pos ( 0 .. $#brs ) {
      if ( $ABSWEIGHT < $brs[$pos] ) {
        $INP{'broselow'} = sprintf( "%02d", ( $pos + 1 ) );
        last;
      }
    }
  }

  my $VSUSER    = 0;
  my $COMPLAINT = exists $INP{'complaint'} ? $INP{'complaint'} : undef;

  return (1, \@ED_MESSAGES) if @ED_MESSAGES;

  my %VS = (
    'vspulse' => $INP{'Pulse'},
    'vsresp'  => $INP{'Resp'},
    'vstemp'  => $INP{'Temp'},
    'vspain'  => $INP{'Pain'},
    'vso21'   => $INP{'O21'},
    'vsdia'   => $INP{'BPD'},
    'vssys'   => $INP{'BPS'},
    'vsmap'   => $INP{'MAP'},
    'vsendtidal' => $INP{'EndTidal'},
  );

  if ($INP{'O21'} =~ /\S/) {
    my $o2_sat_attribute = '';

    if ($INP{'AO21'} =~ /\S/) {
      $o2_sat_attribute .= $INP{'AO21'};
    }

    if ($INP{'AO21_1'} =~ /\S/) {
      if ($o2_sat_attribute =~ /\S/) {
        $o2_sat_attribute .= ', ';
      }
      $o2_sat_attribute .= $INP{'AO21_1'};
    }

    $o2_sat_attribute =~ s/^\s*on:? //i;
    if ($o2_sat_attribute =~ /\S/) {
      $VS{'vso22'} = $o2_sat_attribute;
    }
  }

  my %VSF;
  if ( ( grep { /\d/ } values %VS ) ) {
    $INP{'vsdate'} = substr($INP{'Time_val_orig'}, 0, 12);
    $VSUSER = $USER;
    %VSF = IBEX::VITALS::vscompare($AGE, $AGEUNITS, \%VS, undef, undef, $ROOT, $self->org->get_field( VSCS() ));
  }

  if ( $JOHNDOE == 2 ) {
    my $JD = $self->org->get_field( JOHNDOE() );
    $JD = 0 if ( ( $JD < 0 ) || ( $JD > 25 ) );
    $INP{'mname'} = substr('ABCDEFGHIJKLMNOPQRSTUVWXYZ', $JD, 1 );
    $JD = 0 if ( ++$JD > 25 );
    my $ID = $self->org->get_field( JOHNDOEID() );

    if ( $ID > 0 ) {
      $INP{'lname'} .= " $ID";
      $ID++;
    }
    $self->_idb->execute( "UPDATE org SET johndoe=?, johndoeid=? WHERE site=?", $JD, $ID, $SITE );
  }

  my @chart_entry = ();
  $INP{'site'} = $SITE;

  # If there is a withdraw key value in %INP, use it for $WITHDRAW, otherwise use 'N'
  my $WITHDRAW = $INP{'withdraw'} ? $INP{'withdraw'} : 'N';

  # Calculate Body Mass Index
  if (exists $INP{'height'} && exists $INP{'weight'}) {
    $INP{'bmi'} = IBEX::Patient::get_bmi(@INP{'height','weight'});
  }

  # may need to update gender identity vars accordingly
  # do this before %INP is updated for demographics
  if ($free_text_checked && $other_text{'gender_identity'}) {
    # if the free text checkbox is checked for gender identity, add it to the array ref of $demos{'gender_identity'}
    push @{$demos{'gender_identity'}}, $other_text{'gender_identity'};
  } elsif ($other_text{'gender_identity'}) {
    # if the free text checkbox is not checked, remove it from the %other_text hash
    $other_text{'gender_identity'} = undef;
  }

  foreach my $demo (keys %{IBEX::Patient::DEMOGRAPHICS_LIST()}) {
    if ( exists $demos{$demo} ) {
      @{$demos{$demo}} = sort @{$demos{$demo}};
      $INP{$demo} = \@{$demos{$demo}};
    } else {
      $INP{$demo} = [];
    }
  }

  # Radio button merge for Greet does not send a greettime field from the frontend.
  # But a ^Cgrt is passed that contains the greet time. That time will be used when
  # this occurs. If we a triaging an adt patient do not change greettime
  if ( $INP{'greeted'} && !$INP{'adt'} ) {
    $INP{'greettime'} = $INP{'greeted'};
  }

  my ( $greettime, $trxmins );
  if ( $INP{'greettime'} || $INP{'adt'} ) {
    $greettime = IBEX::Time::timestamp( $INP{'greettime'} );
    $trxmins   = IBEX::Time::diff_minutes( $greettime );
  }

  my $results = IBEX::LIB06::on_data_change({}, \%INP, $USER, undef, undef, undef, undef, 1);
  my @section_entry = ();
  my @data_segments = @{$results->{IBEX::LIB06::LINES_ADDED_TO_CHART()}->{IBEX::LIB06::PATIENT_IDENTIFIER()}[0]->{'data'}};
  if ( $self->_ectas_on() && !grep {$_->chart_writer() =~ /sDOB:/} @data_segments ) {
    for my $data_segment (@data_segments) {
      next unless $data_segment->chart_writer() =~ /sAGE:/;
      $data_segment->value($data_segment->value() . ' (estimated)');
    }
  }
  push @section_entry, @data_segments;

  triage_add_part({'section_part'=>'PATIENT', 'chart_entry'=>\@chart_entry, 'sysdate'=>$SYSDATE, 'user'=>$USER, 'section_entry'=>\@section_entry});

  my( $RNTIMERSET, $URGENCYCOLOR );
  my %occupied_beds = %{IBEX::Bed::get_occupied_beds_areas({'site' => $SITE, 'dept' => $DEPT, 'ward' => $WARD, 'bed' => $BED})};
  $RNTIMERSET = 0;

  if ( $INP{'eun'} =~ /\S/ ) {
    # determine if ectas urgency score is being used and if so, replace urgency input param
    if ( $self->_ectas_on() && $INP{'ids'}->{'ectas'} =~ /\S/ ) {
      my $res = $self->_idb->select_row(
        'SELECT id FROM idx WHERE type=? AND misc3=? AND site=?', 'Z', $INP{'eun'}, $self->org->get_field( URGCS() )
      );
      # if find ectas score then use id found, else just use original 'eun' value
      if ($res->{'id'} =~ /\S/) {
        $INP{'eun'} = $res->{'id'};
      }
    }

    my $res = $self->_idb->select_row(
      'SELECT id,name,misc,misc2 FROM idx WHERE type=? AND id=? AND site=?', 'Z', $INP{'eun'}, $self->org->get_field( URGCS() )
    );
    $INP{'ord42'} = $URGENCYCOLOR = substr( $res->{'misc'}, 0, 1 );
    my ( $RNTIMER ) = split( /\|/, $res->{'misc2'} );
    $RNTIMERSET = $RNTIMER if ( $RNTIMER > 0 );
    triage_put( \@section_entry, uc( $self->org->get_field( URGLABEL() ) ), $res->{'name'}, 6 );
  }

  $self->triage_cde({'type'=>'A','id'=>'admitcode','heading'=>'ADMISSION SOURCE','codeshare'=>'admitcs','position'=>4,'input'=>\%INP,'section_entry'=>\@section_entry});
  triage_put( \@section_entry, 'AMBULANCE', $INP{'ambsvc'} );
  $self->triage_cde({'type'=>6,'id'=>'ttranscode','heading'=>'TRANSPORT','codeshare'=>'ttrancs','position'=>5,'input'=>\%INP,'section_entry'=>\@section_entry});
  triage_put( \@section_entry, 'DEPT', $DEPTNAME, 10 ) if ( $self->org->get_field( MAXDEPTS() ) > 1 );

  # Put in holding area if bed not available.
  if ($BED =~ /\S/) {
    if (exists $occupied_beds{$DEPT . '|' . $WARD . '|' . $BED}) {
      ## Get list of active holding areas in the department
      my %hold_area_info = %{IBEX::Ward::get_ward({'site' => $SITE, 'dept' => $DEPT, 'type' => IBEX::Ward::HOLDING_AREA(), 'status' => IBEX::Ward::ACTIVE()})};

      ## Grab the first one you come to
      foreach my $dept_ward (keys %hold_area_info) {
        $BED  = '';
        $WARD = $hold_area_info{$dept_ward}->{'ward'};
        last;
      }
    }
  }

  my $wardbed = $WARD . ' ' . $BED;
  $wardbed =~ s/\s+$//;
  triage_put(\@section_entry, 'BED', $wardbed, 11);
  triage_add_part({'section_part'=>'ADMISSION', 'chart_entry'=>\@chart_entry, 'sysdate'=>$SYSDATE, 'user'=>$USER, 'section_entry'=>\@section_entry});

  if ( grep {exists $INP{$_}} PROVIDERS() ) {
    foreach my $provider ( @{PROVIDERS_DATA()} ) {
      my ($key, $value) = each %{$provider};
      next unless ( $INP{$key} );
      # TODO - perform single sql outside of loop instead of potentially 9 sql statements inside
      my $res = $self->_idb->select_row('SELECT first,last FROM drs WHERE num=?', $INP{$key});
      triage_put(\@section_entry, $value, $res->{'first'} . ' ' . $res->{'last'});
    }
    triage_add_part({'section_part'=>'PROVIDERS', 'chart_entry'=>\@chart_entry, 'sysdate'=>$SYSDATE, 'user'=>$USER, 'section_entry'=>\@section_entry});
  }

  foreach (@{$results->{IBEX::LIB06::LINES_ADDED_TO_CHART()}->{IBEX::LIB06::COMPLAINT_IDENTIFIER()}[0]->{'data'}}) {
    push @section_entry, $_;
  }

  triage_add_part({'section_part'=>'COMPLAINT', 'chart_entry'=>\@chart_entry, 'sysdate'=>$SYSDATE, 'user'=>$USER, 'section_entry'=>\@section_entry});
  triage_put(\@section_entry, 'COMMENT', $INP{'comment'}, '', 1);
  triage_add_part({'section_part'=>'COMMENT', 'chart_entry'=>\@chart_entry, 'sysdate'=>$SYSDATE, 'user'=>$USER, 'section_entry'=>\@section_entry});

  # If ADT unit update comes after loading data to triage screen but before
  # patient is in ibex
  if ( defined $INP{'adt'} ) {
    my $adt_ref = $self->_idb->select_row('SELECT unit, ccd_confirmation FROM adt WHERE acctnum=? AND site=?', $INP{'adt'}, $SITE);
    $INP{'unit'} = $adt_ref->{'unit'};
    $INP{'ccd_confirmation'} = $adt_ref->{'ccd_confirmation'};
  }

  my @fax;
  foreach my $pcd_type ('adm','att','ref') {
    my ($col, $val);

    # If there is no 'doc' value, then it means there is no related PCP
    if ( $INP{$pcd_type.'follow'} =~ /\S/ && $INP{$pcd_type.'doc'} =~ /\S/ ) {
      $col = 'num';
      $val = $INP{$pcd_type.'follow'};
    }
    elsif ( $INP{$pcd_type.'drid'} =~ /\S/ &&  $INP{$pcd_type.'doc'} =~ /\S/ ) {
      $col = 'hospid';
      $val = $INP{$pcd_type.'drid'};
    }
    elsif ( $INP{$pcd_type.'doc'} =~ /\S/ ) {
      # skip any pcd which has a 'doc' but no 'drid' or 'follow'
      # This means there is an entry that did not change
      next;
    }
    else {
      # clear out the 'drid' since the 'doc' is empty
      $INP{$pcd_type.'drid'} = '';
      push @fax, {
        'num'  => '',
        'name' => '',
        'tid'  => $pcd_type,
      };
      next;
    }

    # TODO - perform single sql outside of loop instead of potentially 3 sql statements inside
    my $res = $self->_idb->select_row("SELECT num,last+', '+first as name,addr1,hospid FROM fax WHERE status=? AND $col=? AND site=?", 'A', $val, $self->org->get_field( FAXSITE() ));
    if (exists $res->{'num'}) {
      $INP{$pcd_type.'drid'} = $res->{'hospid'};
      my $name = ( $res->{'name'} =~ /\w/ ) ?  $res->{'name'} :  $res->{'addr1'};
      $name =~ tr/\'//d;
      push @fax, {
        'num'  => $res->{'num'},
        'name' => $name,
        'tid'  => $pcd_type,
      };
    }
  }

  my ( $TRXLVL, $TRXAMT, $TRXRVU, $ERR, $SQL, @params );
  $self->_idb->execute('BEGIN TRANSACTION');

  my $secs = (localtime)[0];
  my $sec_limit = $secs + 19;

  my $ORDS = join(',', map { "ord$_" } ( 0 .. 33, 42 .. 55 ));

  if ($BED =~ /\S/) {
    my %available_beds = %{IBEX::Bed::get_bed({'site' => $SITE, 'status' => [IBEX::Bed::AMBULANCE(), IBEX::Bed::EMPTY()]})};

    my $dept_ward_bed = join('|', $DEPT, $WARD, $BED);
    my $msg;
    my %occupied_beds = %{IBEX::Bed::get_occupied_beds_areas({'site' => $SITE, 'dept' => $DEPT, 'ward' => $WARD, 'bed' => $BED})};

    if (!exists $available_beds{$dept_ward_bed}) {
      $msg = 'This bed is not available'
    } elsif (exists $available_beds{$dept_ward_bed} && $available_beds{$dept_ward_bed}->{'status'} eq IBEX::Bed::AMBULANCE()) {
      my $res = IBEX::Bed::update_bed({
        'bed'        => $BED,
        'ward'       => $WARD,
        'dept'       => $DEPT,
        'site'       => $SITE,
        'user'       => $USER,
        'new_status' => IBEX::Bed::EMPTY(),
      });
      if (!$res) {
        $msg = 'Could not clear Ambulance bed';
      }
    } elsif (exists $occupied_beds{$dept_ward_bed}) {
      $msg = 'This bed is occupied';
    }

    if ( $msg ) {
      $self->_idb->execute('ROLLBACK');
      push @ED_MESSAGES, $msg;
      return (1, \@ED_MESSAGES);
    }
  }

  foreach my $cnt ($secs .. $sec_limit) {
    my $KEY = sprintf( "%02d", ( ( $cnt > 59 ) ? 0 : $cnt ) );

    $IBEX = $ADMITDATE . $KEY;
    my $now = time();

    # Because of differences in time zones it is possible an ibex collision can happen with a patient in hst
    next if ($self->_idb->select_row('SELECT ibex FROM hst WHERE ibex=?', $IBEX)->{'ibex'});

    my $greet_time = substr( $IBEX, 0, 12 );

    # If there's no pharmacy selected, get the last pharmacy for this patient from the previous visit that had a pharmacy assigned.
    unless ($INP{'pharmacy'} =~ /\S/) {
      require IBEX::Pharmacy;
      my $pharmacy = new IBEX::Pharmacy('db' => $self->_idb, 'org' => $self->org);
      my $last_pharmacy = $pharmacy->get_last('medrec' => $INP{'medrec'}, 'person' => $INP{'person'});
      if ($last_pharmacy->{'RcopiaID'} =~ /\S/) {
        $INP{'pharmacy'} = $last_pharmacy->{'RcopiaID'};
      }
    }
    my %uniq_id = $self->org->org_options->is_PERSON_ID(IBEX::OrgOptions::VISIT_HIST_ID()) ? ('id' => 'person', 'value' => $INP{'person'}, 'desc' => 'Person ID') : ('id' => 'medrec', 'value' => $INP{'medrec'}, 'desc' => 'Medical Record Number');

    # Double-quoting parameters and failing over to 0 to handle undef->NULL
    # conversion that might otherwise result in insert failures.
    # TODO: Maybe someday our database will be smarter. Put these in some kind
    # of a hash.
    ### vars: $IBEX $BED $DOB $COMPLAINT $SITE $ADMITDAY $VSUSER %VS $now $USER $WARD $COMPLAINTCOLOR
    ###       %VSF $CIP $URGENCYCOLOR $WITHDRAW $RNTIMERSET $DEPT $ADMITDATE $MST $greet_time
    @params = (
      "$IBEX",                     "$INP{'medrec'}",            "$INP{'unit'}",
      ($INP{'age'} || 0),          "$INP{'ageunits'}",          @{get_gender_map($INP{GENDER()})}{'gender', 'system'},
      "$INP{'admitcode'}",         "$INP{'lname'}",             "$INP{'fname'}",
      "$INP{'mname'}",             "$INP{'suffix'}",            "$BED",
      ($INP{'resident'} || 0),     ($INP{'drextender'} || 0),   ($INP{'doctor'} || 0),
      ($INP{'doctor'} || 0),       "$DOB",                      "$COMPLAINT",
      "$INP{'comment'}",           '',                          '',
      ($INP{'primarynurse'} || 0), ($INP{'extender'} || 0),     ($INP{'triagenurse'} || 0),
      ($INP{'chargenurse'} || 0),  "$INP{'eun'}",               $SITE,
      $ADMITDAY,                   "$INP{'paycode'}",           "$INP{'zip'}",
      "$INP{'language'}",          '',                          "$INP{'ssn'}",
      "$INP{'acctnum'}",           ' ',                         ' ',
      ' ',                         'N',                         ' ',
      ' ',                         ($INP{'weight'} || 0),       ($INP{'height'} || 0),
      'N',                         "$INP{'phone'}",             $VSUSER,
      "$INP{'vsdate'}",            "$VS{'vssys'}",              "$VS{'vsdia'}",
      "$VS{'vspulse'}",            "$VS{'vsresp'}",             "$VS{'vstemp'}",
      "$VS{'vspain'}",             $now,                        $USER,
      $now,                        "$INP{'admdoc'}",            "$INP{'attdoc'}",
      "$INP{'refdoc'}",            "$WARD",                     "$INP{'ptrack'}",
      '',                          '',                          '',
      '',                          '',                          '',
      '',                          '',                          '',
      '',                          "$COMPLAINTCOLOR",           "$VSF{'vsbp'}",
      "$VSF{'vspulse'}",           "$VSF{'vsresp'}",            "$VSF{'vstemp'}",
      "$VSF{'vspain'}",            '',                          '',
      '',                          '',                          '',
      "$INP{'palert'}",            '',                          "$VSF{'vso21'}",
      '',                          '',                          '',
      '',                          '',                          '',
      '',                          "$INP{'hidename'}",          '',
      "$CIP",                      "$URGENCYCOLOR",             '',
      '',                          '',                          '',
      '',                          '',                          '',
      '',                          '',                          '',
      '',                          '',                          '',
      "$VS{'vsO2'}",               "$INP{'admdrid'}",           "$INP{'attdrid'}",
      "$INP{'refdrid'}",           '',                          "$INP{'ttranscode'}",
      '',                          '',                          "$INP{'person'}",
      "$WITHDRAW",                 '',                          $RNTIMERSET,
      "$DEPT",                     "$INP{'broselow'}",          '',
      "$ADMITDATE",                0,                           "$INP{'nalert'}",
      '',                          '',                          '',
      '',                          '',                          '',
      "$MST",                      0,                           '',
      0,                           0,                           '',
      "$greet_time",               "$INP{'ccd_confirmation'}",  '',
      ($INP{'bmi'} || 0.00),       $INP{'pharmacy'},            ($INP{'scribe'} || 0),
      $INP{'erx_med_hst_consent'}, ($INP{'care_coordinator'} || 0), ($INP{'care_coordinator'} ? 'A' : ''),
      $INP{'custom_insurance_id'}, "$VS{'vsmap'}",              "$VSF{'vsmap'}",
      "$VS{'vsendtidal'}",         "$VSF{'vsendtidal'}"
    );

    $SQL = "
        MERGE pat WITH (HOLDLOCK) AS t
        USING (VALUES (?, ?)) AS s (site, $uniq_id{'id'})
        ON t.site=s.site AND t.$uniq_id{'id'} = ? and t.$uniq_id{'id'} <> ''
        WHEN NOT MATCHED BY TARGET THEN
      INSERT (
        ibex,        medrec,     unit,       age,              ageunits,     @{[GENDER()]}, @{[GENDER_SYSTEM()]},
        admitcode,   lname,      fname,      mname,            suffix,       bed,
        resident,    drextender, doctor,     firstdoctor,      dob,          complaint,
        cmt1,        cmt2,       cmt3,       primarynurse,     extender,     triagenurse,
        chargenurse, eun,        site,       admitday,         paycode,      zip,
        language,    race,       ssn,        acctnum,          acuity,       exitcode,
        concode,     readytogo,  admitarea,  admitroom,        weight,       height,
        readmit,     phone,      vsuser,     vsdate,           vssys,        vsdia,
        vspulse,     vsresp,     vstemp,     vspain,           rntimer,      rntimerusr,
        roomtimer,   admdoc,     attdoc,     refdoc,           ward,         ptrack,
        $ORDS,       vso2,       admid,      attid,            refid,        flag,
        ttranscode,  dtranscode, survey,     person,           withdraw,     ward2,
        rntimerset,  dept,       broselow,   bilstatus,        deptdate,
        dispo,       naalert,    follow,     cbreason,         prevcbstatus, prevcbreason,
        diagnosis,   cms,        tstatus,    regperson,        bilstatus2,   facilitycoder,
        profeecoder, id_image,   greet_time, ccd_confirmation, ethnicity,    bmi,
        pharmacy,    scribe,     erx_med_hst_consent,          care_coordinator, care_coordinator_status,
        custom_insurance_id,     vsmap,      vsmaplevel,       vsendtidal,       vsendtidallevel
      ) VALUES(" . join(',', (('?') x @params)) . '); SELECT @@ROWCOUNT AS count';
    unshift @params, $SITE, "$uniq_id{'value'}", "$uniq_id{'value'}";
    my $insert_count = $self->_idb->select_row($SQL, @params)->{'count'};
    $ERR = $self->_idb->error();

    unless ( $ERR->num() ) {
      if ( $insert_count == 0 ) {
        if ($uniq_id{'value'} =~ /\S/) {
          my $sql = "SELECT ibex,bed,ward FROM pat WHERE $uniq_id{'id'}=? AND site=?";
          my $res = $self->_idb->select_row($sql, $uniq_id{'value'}, $SITE);
          if ($res->{'ibex'}) {
            push @ED_MESSAGES, "The $uniq_id{'desc'} is already triaged to " . $res->{'ward'} . ' ' . $res->{'bed'};
          }
        }
        return (@ED_MESSAGES ? 1 : 0, \@ED_MESSAGES);
      }
      last;
    }
  }

  if ( $ERR->num() > 0 ) {
    $self->_idb->execute('ROLLBACK');
    IBEX::Utils::dtfl( $SQL, $ERR->text() . ".  Parameters: '" . join("', '", @params) . "'", $ROOT, $SITE );
    IBEX::Utils::wlr('F');
  }

  $self->ibex($IBEX);

  if ($custom_indicators_used) {
    my $get_hash = {'ibex'=>$IBEX,'site'=>$SITE,'user'=>$USER,'db'=>$self->_idb};
    my $ret = IBEX::PatientIndicators::set_customindicators($get_hash,{'ibex'=>$IBEX,'type'=>$ci_hash});
    $ERR = $self->_idb->error();
    if ( $ERR->num() > 0 || $ret) {
      $self->_idb->execute('ROLLBACK');
      IBEX::Utils::dtfl( 'IBEX::PatientIndicators::set_customindicators', $ERR->text() . ".  Parameters: '" . "$IBEX, $SITE, $USER" . "'", $ROOT, $SITE );
      IBEX::Utils::wlr('F');
    }
  }

  # check if there are any adt patients with demographics
  my %adt_demos;
  if ( $INP{'adt'} =~ /\S/ ) {
    require IBEX::Demographics;

    my $code_data = IBEX::Demographics::get_all_demographics({'ibex'    => $INP{'adt'},
                                                              'site'    => $SITE,
                                                              'db'      => $self->_idb,
                                                              'triaged' => 'N'});
    %adt_demos = map {IBEX::Patient::DEMOGRAPHICS_MAP()->{$_} => 1} keys %{$code_data};
  }

  my %ids_only;
  # since we didn't set the free text value for sexual orientation during input param processing, let's do this now
  $other_text{'sexual_orientation'} = $demos{'sexual_orientation'}->[0] if $demos{'sexual_orientation'}->[0] && is_other_text('sexual_orientation', $demos{'sexual_orientation'}->[0], $SITE, $self->_idb);
  foreach my $demos (keys %{IBEX::Patient::DEMOGRAPHICS_LIST()}) {
    # process adt patients with demographics first (updates)
    if ($adt_demos{$demos}) {
      my $ret = IBEX::Demographics::set_demographics_by_type({'ibex'=>$INP{'adt'}, 'site'=>$SITE, 'type'=>IBEX::Demographics::TYPE_MAP()->{$demos}, 'triaged'=>'N', 'db'=>$self->_idb}, {'ibex'=>$IBEX, 'id'=>$INP{$demos}, 'triaged'=>'Y'});
      if ( $ret ) {
        $self->_idb->execute('ROLLBACK');
        IBEX::Utils::dtfl( 'INSERT INTO demographics(ibex,type,site,triaged,id) VALUES (?,?,?,?,?)', $self->_idb->error()->text() . ".  Parameters: '$IBEX,IBEX::Demographics::TYPE_MAP()->{$demos},$SITE,Y,$INP{$demos}->[0]'", $ROOT, $SITE );
        IBEX::Utils::wlr('F');
      }
    }
    # process non-adt patient demographics next when data exists (inserts)
    elsif (ref $demos{$demos} eq ref [] && @{$demos{$demos}}) {
      require IBEX::Demographics;
      my @set_ids = $demos eq 'gender_identity' || $demos eq 'sexual_orientation' ? (grep {$_ ne $other_text{$demos}} @{$demos{$demos}}) : @{$demos{$demos}};
      # keep an array ref for each demographic of id's w/o free text values
      $ids_only{$demos} = \@set_ids;
      # added set for 'triaged' because it was failing a library check
      my $ret = IBEX::Demographics::set_demographics_by_type({'ibex'=>$IBEX, 'site'=>$SITE, 'type'=>IBEX::Demographics::TYPE_MAP()->{$demos}, 'db'=>$self->_idb},
                                                             {'id'=>(@{$ids_only{$demos}} ? $ids_only{$demos} : undef), 'other'=>($other_text{$demos} ? $other_text{$demos} : undef), 'triaged'=>'Y'});
      if ( $ret ) {
        $self->_idb->execute('ROLLBACK');
        IBEX::Utils::dtfl( 'INSERT INTO demographics(ibex,type,site,triaged,id) VALUES (?,?,?,?,?)', $self->_idb->error()->text() . ".  Parameters: '$IBEX,IBEX::Demographics::TYPE_MAP()->{$demos},$SITE,Y,$INP{$demos}->[0]'", $ROOT, $SITE );
        IBEX::Utils::wlr('F');
      }
	}
  }

  # Update ectas data
  if ($INP{'ids'}) {
    foreach my $id_type (keys %{$INP{'ids'}}) {
      unless ($self->_idb->execute_sp('pc_patient_update_id', [
        {'name' => 'ibex', 'value' => $IBEX, 'type' => DBI::SQL_VARCHAR},
        {'name' => 'site', 'value' => $SITE, 'type' => DBI::SQL_TINYINT},
        {'name' => 'type', 'value' => $id_type, 'type' => DBI::SQL_VARCHAR},
        {'name' => 'patient_id', 'value' => $INP{'ids'}->{$id_type}, 'type' => DBI::SQL_VARCHAR},
      ])) {
        $ERR = $self->_idb->error();
        if ( $ERR->num() > 0 ) {
          $self->_idb->execute('ROLLBACK');
          IBEX::Utils::dtfl( 'pc_patient_update_id', $ERR->text() . ".  Parameters: '" . "$IBEX,$id_type,$INP{'ids'}->{$id_type}" . "'", $ROOT, $SITE );
          IBEX::Utils::wlr('F');
        }
      }
    }
  }

  # TODO: This insert does not work (it's missing a value for 'time').
  $self->_idb->execute(
    "INSERT INTO etl_paturgency_audit (site,ibex,eun) VALUES (?,?,?)",
    $SITE, $IBEX, $INP{'eun'}
  );

  my ($TRXTID, $ALIENKEY, $LSX);
  # hashes for transaction entries
  my $fixed_hash = {'idb'=>$self->_idb, 'site'=>$SITE, 'ibex'=>$IBEX, 'user'=>$USER};  # may be able to combine with $get_hash above
  my (%trxhash, %refhash);
  @refhash{'alienkey','amt',   'face',   'riskred','riskgreen','apc',   'lvlpts','rvu',   'tid',   'lsx'} =
          (\$ALIENKEY,\$TRXAMT,\$TRXFACE,\$RISKRED,\$RISKGREEN,\$TRXAPC,\$TRXLVL,\$TRXRVU,\$TRXTID,\$LSX);
  $INP{'bed'}  = $BED;  # needed for transactions
  $INP{'dept'} = $DEPT;
  $INP{'ward'} = $WARD;

  if ($BED =~ /\S/) {
    $TRXLVL = $TRXAMT = $TRXRVU = 0;
    @trxhash{'type','service','name','mins','trxdate','thrudate','qty'} = ('S',10,'Time to Bed',1,$IBEX,$SYSDATE,1);
    triage_trx($fixed_hash, \%INP, \%trxhash, \%refhash);
  }

  $self->_idb->execute('UPDATE drs SET ibex=? WHERE num=?', $IBEX, $USER);

  my $EMR = IBEX::EMR->new($SITE, $IBEX, {'idb' => $self->_idb, 'for_writing' => 1});
  $self->emr($EMR);
  if (!$EMR) {
    $self->_idb->execute('ROLLBACK');
    IBEX::Utils::dtfl('', IBEX::EMR::get_last_error(), $ROOT, $SITE);
    IBEX::Utils::wlr('F');
  }
  else {
    $self->_idb->execute('COMMIT');
  }

  my $section_num = IBEX::EMR::NCT_TRIAGE();
  my $section_name = IBEX::EMR::SECT_TRIAGE();
  my $HDR = $SYSDATE . ':' . $USER;

  # Prep for Writing to Chart File
  my $wrote_to_chart;
  my (@grtdone, @CHG);
  my $THIS_DATE = $SYSDATE;
  foreach my $post_part ( @posts ) {
    $LSX = '';
    my ( $part, $post ) = split( /\|/, $post_part );
    $part =~ tr/a-z/A-Z/;

    if ( index( $post, '^Q') > -1 ) {
      foreach my $ac ( split /\&/, $post ) {
        my $equal = index( $ac, '=');
        next if ( $equal == -1 );
        my ( $nam, $val ) =
          ( substr( $ac, 0, $equal ), substr( $ac, $equal ) );
        if (    ( substr( $nam, 0, 2 ) eq '^Q' && $val )
             && ( length( $nam ) > 3 ) )
        {
          $self->triage_svc( substr( $nam, 2, 1 ), substr( $nam, 3 ), \@CHG );
        }

        my @nflds = split /\^/, $nam;
        my @vflds = split /\^/, $val;
        foreach ( $nflds[3], $vflds[1] ) {
          if ( substr( $_, 0, 1 ) eq 'Q') {
            $self->triage_svc( substr( $_, 1, 1 ), substr( $_, 2 ), \@CHG );
          }
        }
      }
      $self->triage_chg(\%INP, \%refhash, \@CHG);
    }

    if ( $part eq 'PATIENT HISTORY') {
      $section_num = IBEX::EMR::NCT_PAST_MEDICAL_HISTORY();
      $section_name = IBEX::EMR::SECT_PAST_MEDICAL_HISTORY();
      next;
    }
    elsif ( $part eq 'GREET START') {
      $section_num = IBEX::EMR::NCT_GREET();
      $section_name = IBEX::EMR::SECT_GREET();
      next;
    }
    elsif ( $part eq 'CALL IN START') {
      $section_num = IBEX::EMR::NCT_CALLIN();
      $section_name = IBEX::EMR::SECT_CALLIN();
      next;
    }
    elsif ( $part eq 'AMBULANCE START') {
      $section_num = IBEX::EMR::NCT_AMBULANCE();
      $section_name = IBEX::EMR::SECT_AMBULANCE();
      if ($data->{'ambu_note'}) {
        $THIS_DATE = $data->{'amb_date'};
      }
      next;
    }
    elsif ( $part eq 'END PATIENT HISTORY' ||
            $part eq 'GREET END' ||
            $part eq 'CALL IN END' ||
            $part eq 'AMBULANCE END') {
      $section_num = IBEX::EMR::NCT_TRIAGE();
      $section_name = IBEX::EMR::SECT_TRIAGE();
      if ($data->{'ambu_note'}) {
        $THIS_DATE = $SYSDATE;
      }
      next;
    }

    # Chart ID is added to delineate Greet and Call In parts
    if ($section_num eq IBEX::EMR::NCT_GREET() || $section_num eq IBEX::EMR::NCT_CALLIN()) {
      push @grtdone, $section_num . '|' . $section_name . '|' . $part;
    }
    chop($LSX) if $LSX =~ /&$/; # don't chop if it's not an ampersand; that shouldn't happen unless there be bugs

    # Write to chart section if data exists
    if ( $post =~ /\S/ ) {
      push(@chart_entry, IBEX::EMR::Line->new({
             'sys_time' => $THIS_DATE,
             'user'     => $USER,
             'losecs'   => $LSX,
             'nct'      => $section_num,
             'section'  => $section_name,
             'part'     => $part,
             'data'     => $post,
            })
          );
    }
  }

  my $temp_file_path = $ROOT . 'temp' . $IBEX::DIR . $SITE . '-';
  if ( @merge_list ) {
    # If merging, write to the Admin section of the chart
    my $merge_list = join ", ", @merge_list;
    my $merge_data =  IBEX::EMR::Line::DataSegment->new({
      'type'  => IBEX::EMR::Line::DataSegment::TYPE_CHECKBOX(),
      'value' => $merge_list,
    });
    push(@chart_entry, IBEX::EMR::Line->new({
           'sys_time' => $SYSDATE,
           'user'     => $USER,
           'nct'      => IBEX::EMR::NCT_CHART_VIEW(),
           'section'  => IBEX::EMR::SECT_ADMIN(),
           'part'     => 'MERGE',
           'data'     => $merge_data,
          })
        );
  }

  my $PICKMETHOD = '';
  $PICKMETHOD   = 'ADT'  if (defined $INP{'adt'});
  $PICKMETHOD ||= 'AMB'  if ($INP{'greettime'} && $INP{'amb'});
  $PICKMETHOD ||= 'GRT'  if ($INP{'greet'});
  $PICKMETHOD ||= 'CALL' if ($INP{'callin'});

  # Write ibex number already deleted into chart entry if not step 2
  my $trg_data =  IBEX::EMR::Line::DataSegment->new({
      'type'  => IBEX::EMR::Line::DataSegment::TYPE_TEXT(),
      'label' => 'IBEX NUMBER:',
      'value' => "$IBEX$PICKMETHOD",
    });
  push(@chart_entry, IBEX::EMR::Line->new({
         'sys_time' => $SYSDATE,
         'user'     => $USER,
         'status'   => 'I',
         'nct'      => IBEX::EMR::NCT_TRIAGE(),
         'section'  => IBEX::EMR::SECT_TRIAGE(),
         'part'     => 'PATIENT',
         'data'     => $trg_data,
        })
      );

  push(@chart_entry, IBEX::EMR::Line->new({
         'sys_time' => $SYSDATE,
         'user'     => $USER,
         'nct'      => IBEX::EMR::NCT_FLOWSHEET_VS(),
         'section'  => IBEX::EMR::SECT_FLOWSHEET(),
         'part'     => IBEX::EMR::SECT_VITAL_SIGNS(),
         'data'     => 'BP^PULSE^RESP^TEMP^PAIN^O2 SAT^TIME^MAP^END-TIDAL CO2',
        })
      );

  my $flow_format = $HDR . '|10|FLOWSHEET|';
  if ( open my $EXTRAFLOW, '<', $ROOT . 'inc' . $IBEX::DIR . $SITE . $IBEX::DIR . 'flow_format.txt') {
    while (<$EXTRAFLOW>) {
      chomp;
      next if ( index( $_, '|') == -1 );
      push @chart_entry, $flow_format . $_;
      $wrote_to_chart = 1;
    }
    close $EXTRAFLOW;
  }

  _set_bp_from_parts(\%INP);

  push @chart_entry, $self->add_vitals(\%INP, $USER, 1, 1);

  # If there is vitals data, we may need to write out trigger files.
  if ($VSUSER && $INP{'Time_val_orig'} =~ /\d/ ) {
    my %vitals;
    foreach my $type (@{IBEX::VITALS::VS_INPUT_LIST()}) {
      my $val = $INP{$type};
      if ($type eq 'O2') {
        $val = ($INP{'O21'} =~ /\S/ ? $INP{'O21'} : $INP{'O22'});
      }
      next unless $val =~ /\S/;
      my $attr = $INP{'A' . $type};
      if ($type eq 'O2') {
        $attr = $INP{'AO21'};
      }
      $vitals{uc $type} = {'attr' => $attr, 'value' => $val, 'time' => $INP{'Time_val_orig'}};
    }
    if (%vitals) {
      IBEX::VITALS::vs_triggers(\%vitals, {'ibex' => $IBEX}, $self->org, $self->_drs);
    }
  }

  # Pull in notes from parts that have not already been written to the chart based on the radio button selections
  # Ambulance notes no longer handled here, since the ambulance file is explicitly pulled in now.
  my @extra_files;
  push @extra_files, $data->{'call_note'} . '.call' if $data->{'call_note'};
  my $greet_id = $INP{'greet'} || $data->{'greet_note'};
  push @extra_files, $greet_id . '.call' if $INP{'cig'};    # store the call-in info when flagged as arrived to greet.
  push @extra_files, $greet_id . '.grt' if $data->{'greet_note'};

  foreach ( @extra_files ) {
    if (open my $NOTE, '<', $temp_file_path . $_) {
      foreach my $line ( <$NOTE> ) {
        my $skip;
        foreach my $part ( @grtdone ) {
          if ( index( $line, $part ) > -1 ) {
            $skip = 1;
            last;
          }
        }

        if ( $line =~ /^.+\|219\|CALL ?IN\|CALL ?IN\|\^.Call In:=(\d+)/ ) {
          my $call_in_time = $1;
          my $date_str = IBEX::Time::date2str( $call_in_time );
          $line =~  s/^(.+\|219\|CALL ?IN\|CALL ?IN\|\^.Call In:=)$call_in_time/$1$date_str/;
        }

        if ( !$skip ) {
          $EMR->write_lines($line);
        }
      }
      close $NOTE;
    }
  }

  my %bed_move = (
    'site'     => $SITE,
    'user'     => $USER,
    'start'    => 'Triage',
    'newdept'  => $DEPT,
    'newward'  => $WARD,
    'newbed'   => $BED,
  );
  push(@chart_entry, IBEX::Bed::transfer_event(\%bed_move));
  if (@chart_entry) {
    $wrote_to_chart = 1 if $EMR->write_lines(@chart_entry);
  }

  $TRXLVL = $TRXAMT = $TRXRVU = 0;
  my $trito = 'Triage to ';
  $trito .= "$DEPTNAME " if ( $self->org->get_field( MAXDEPTS() ) > 1 );
  $trito .= "$WARD $BED";
  $trito =~ s/\s+$//;
  @trxhash{'type','service','name','mins','trxdate','thrudate','qty'} = ('B',10,$trito,1,$IBEX,$SYSDATE,1);
  triage_trx($fixed_hash, \%INP, \%trxhash, \%refhash);
  @trxhash{'type','service','name','mins','trxdate','thrudate','qty'} = ('R',12,'RN Timer',-1,$IBEX,$SYSDATE,1);
  triage_trx($fixed_hash, \%INP, \%trxhash, \%refhash);

  if ( $INP{'adt'} =~ /\S/ ) {
    # Delete the adt row
    $self->_idb->execute('DELETE FROM adt WHERE acctnum=? and site=?', $INP{'adt'}, $SITE);
  }

  if ( $INP{'amb'} || $data->{'amb_time'} ) {
    my $ambtime = $greettime;
    if ( !@merge_list ) {
      @trxhash{'type','service','name','mins','trxdate','thrudate','qty'} = ('S',2,'Time of Ambulance',$trxmins,$ambtime,$SYSDATE,1);
      triage_trx($fixed_hash, \%INP, \%trxhash, \%refhash);
    }
    else {
      my $trx_mins = IBEX::Time::diff_minutes( $data->{'amb_time'} );
      @trxhash{'type','service','name','mins','trxdate','thrudate','qty'} = ('S',2,'Time of Ambulance',$trx_mins,$data->{'amb_time'},$SYSDATE,1);
      triage_trx($fixed_hash, \%INP, \%trxhash, \%refhash);
    }
  }

  if ( ( $INP{'greettime'} || $INP{'adt'} ) && !$INP{'amb'}
       && ( $CIP ne 'Y' || ( !$INP{'callintime'}
            || ( $INP{'callintime'} && (grep { /Call In/ } @merge_list) ) ) )
     )
  {
    @trxhash{'type','service','name','mins','trxdate','thrudate','qty'} = ('S',1,'Time of Greet',$trxmins,$greettime,$SYSDATE,1);
    triage_trx($fixed_hash, \%INP, \%trxhash, \%refhash);
    $self->_idb->execute('update pat set greet_time = ? where ibex = ? and site = ?',
                   substr( $greettime, 0, 12 ), $IBEX, $SITE);
  }

  if ( $INP{'callintime'} ) {
    my $ctime    = IBEX::Time::timestamp( $INP{'callintime'} );
    my $trx_mins = IBEX::Time::diff_minutes( $ctime );
    @trxhash{'type','service','name','mins','trxdate','thrudate','qty'} = ('S',6,'Time of Call In',$trx_mins,$ctime,$SYSDATE,1);
    triage_trx($fixed_hash, \%INP, \%trxhash, \%refhash);
  }
  elsif ( $INP{'cig'} eq 'Y') {
    my $call_in_file = $temp_file_path . $greet_id . '.call';
    open my $call_in, '<', $call_in_file;
    my @call_in_file = <$call_in>;
    close $call_in;

    my $call_in_time;
    open $call_in, '>', $call_in_file;
    foreach my $line ( @call_in_file ) {
      if ( $line =~ /^.+\|219\|CALL ?IN\|CALL ?IN\|\^.Call In:=(\d+)/ ) {
        $call_in_time = $1;
        my $date_str = IBEX::Time::datetime_str( $call_in_time );
        $line =~
          s/^(.+\|219\|CALL ?IN\|CALL ?IN\|\^.Call In:=)$call_in_time/$1$date_str/;
      }
      print $call_in $line;
    }
    close $call_in;

    my $trx_mins = IBEX::Time::diff_minutes( $call_in_time );
    @trxhash{'type','service','name','mins','trxdate','thrudate','qty'} = ('S',6,'Time of Call In',$trx_mins,$call_in_time,$SYSDATE,1);
    triage_trx($fixed_hash, \%INP, \%trxhash, \%refhash);
  }

  # Delete the greet record from the grt table and the temp file(s)
  if ($greet_id) {
    $self->_idb->execute('DELETE FROM grt WHERE site=? AND grt=?', $SITE, $greet_id);
    unlink $temp_file_path . $greet_id . '.grt';
    unlink $temp_file_path . $greet_id . '.call' if ($INP{'cig'});
  }

  # Delete the call in record from the grt table and the temp file
  my $call_in_id = $INP{'callin'} || $data->{'call_note'};
  if ($call_in_id) {
    $self->_idb->execute('DELETE FROM grt WHERE site=? AND grt=?', $SITE, $call_in_id);
    unlink $temp_file_path . $call_in_id . '.call';
  }

  # Delete the ambulance record from the grt table and the temp file
  my $ambulance_id = $INP{'amb'} || $data->{'ambu_note'};
  if ($ambulance_id) {
    $self->_idb->execute('DELETE FROM grt WHERE site=? and grt=?', $SITE, $ambulance_id);
    unlink $temp_file_path . $ambulance_id . '.amb';
  }

  if ( $MST eq '10' || $MST eq '12') {
    my $diffmins = IBEX::Time::diff_minutes( $IBEX, $SYSDATE );
    @trxhash{'type','service','name','mins','trxdate','thrudate','qty'} = ('S',5,'Time to Step 2 Triage',$diffmins,$IBEX,'',1);
    triage_trx($fixed_hash, \%INP, \%trxhash, \%refhash);
  }

  # should any timer auto-start at Triage?
  my %START;
  my $SQL = 'SELECT num,name FROM cde WHERE type=? AND site=? AND status=? AND altcode like ?';
  while ( my $res = $self->_idb->select_rows( $SQL, 'W', $self->org->get_field( TIMERCS() ), 'A', '%T') ) {
    $START{ $res->{'num'} } = $res->{'name'};
  }

  foreach ( keys %START ) {
    @trxhash{'type','service','name','mins','trxdate','thrudate','qty'} = ('T',$_,$START{ $_ },0,undef,undef,1);
    triage_trx($fixed_hash, \%INP, \%trxhash, \%refhash);
  }

  $self->_idb->execute('UPDATE pat SET ord24=? WHERE site=? AND ibex=?', 'Y', $SITE, $IBEX) if %START;

  if ( $self->org->get_field(GOTTRIADT()) eq 'Y') {
    foreach my $type ('A04', '36_') {
      my $trifile = $ROOT . 'link' . $IBEX::DIR . 'tri' . $IBEX::DIR . $type . $IBEX;
      my $TX;
      open $TX, '>', $trifile;
      print $TX $USER;
      close $TX;
    }
    # For PC-21642
	  if ( $BED ) {
	    my $trifile = $ROOT . 'link' . $IBEX::DIR . 'tri' . $IBEX::DIR . '88_' . $IBEX;
      my $TX;
      open $TX, '>', $trifile;
      print $TX "$USER|^^|$DEPT^$WARD^$BED|\n";
      close $TX;
	  }
  }

  # Call on_chart_write()
  if ( $wrote_to_chart ) {
    require 'lib34.ibx';
    IBEX::CHART::on_chart_write( $self->_idb, $IBEX, $USER, $SITE, $self->org );
  }

  # Call on_id_change()
  # Once an identifier has been set, no further changes
  # to identifiers are allowed in step 2.
  IBEX::LIB06::on_id_change( $USER, $SITE, $IBEX, '', $INP{'medrec'}, '', $INP{'acctnum'}, '', $INP{'person'} );

  if ($OPTS->is_LYNX(IBEX::OrgOptions::CHARGE_CALCULATOR())) {
    require 'lib58.pm';
    my $obj = IBEX::LYNX::PROBLEM->new($self->_idb,
      {'days_old' => $days_old, 'gender' => $INP{GENDER()}, 'ibex' => $IBEX},
    );

    $obj->save_problems({
      'write_to_chart' => 1,
      'problems'       => [
        $INP{'present_prob_1'}, $INP{'present_prob_2'}, $INP{'present_prob_3'},
        $INP{'present_prob_4'}, $INP{'present_prob_5'},
      ],
    });
  }

  if ( $INP{'ptrack'} =~ /\S/ ) {
    $self->_idb->execute(
      "UPDATE idx SET misc=? WHERE type=? AND id=? AND site=? AND status=?",
      $IBEX, 'Q', $INP{'ptrack'}, $SITE, 'P'
    );
  }

  my $chief_complaint_fdx = $OPTS->get_option(IBEX::OrgOptions::CHIEF_CMPL_FINAL_DX());
  if ( $chief_complaint_fdx ne IBEX::OrgOptions::NO()) {
    my $trxval = undef;
    my @code_systems = $self->triage_get_code_systems($site_settings);

    # Patient complaint is present
    if ($COMPLAINT =~ /\S/) {
      # Get the icd names associated with the complaint diagnosis codes
      my $sql = "SELECT icd.name, icd.code, icd.code_system
                FROM complaints
                LEFT JOIN complaint_codes ON complaint_codes.complaint_id = complaints.id
                INNER JOIN icd ON icd.code = complaint_codes.code
                WHERE complaints.site = ?
                  AND complaints.name = ?
                  AND icd.code_system IN (";

      my @code_system_ids;
      for my $code_system (@code_systems) {
        $sql .= '?, ';
        push @code_system_ids, $code_system->get_id();
      }

      $sql =~ s/, $//;
      $sql .= ')';

      # If complaint as diagnosis is enabled, insert the diagnosis codes for this complaint into trx
      if ($chief_complaint_fdx eq IBEX::OrgOptions::YES()) {
        my @codes;
        # Double loop because of db handler limit - only 1 query can happen
        while (my $code = $self->_idb->select_rows($sql, $self->org->get_field( COMPLAINTCS() ), $COMPLAINT, @code_system_ids)) {
          push @codes, $code;
        }

        for my $code (@codes) {
          $ALIENKEY = $code->{'code'};
          $RISKGREEN = $self->triage_get_code_system($code->{'code_system'}, $site_settings, @code_systems)->get_oid();
          @trxhash{'type','service','name','mins','trxdate','thrudate','qty'} = ('Q',200,$code->{'name'},0,undef,undef,1);
          triage_trx($fixed_hash, \%INP, \%trxhash, \%refhash);
        }
      }
    }
    elsif ($ICD =~ /\S/) {
      my $icdName = $self->_idb->select_row('SELECT name FROM icd WHERE code = ?', $ICD)->{'name'};

      if ($icdName =~ /\S/) {
        $trxval = $icdName;
        $ALIENKEY = $ICD;
      }
    }

   if (defined $trxval && $chief_complaint_fdx eq IBEX::OrgOptions::YES()) {
      # Complaint was not sent so we are defaulting to using the ICD
      require IBEX::CodeSystem::Searcher;
      my $code_searcher = IBEX::CodeSystem::Searcher->new();
      $RISKGREEN = $code_searcher->find_by_diagnosis({'code' => $ALIENKEY, 'description' => $trxval})->get_oid();
      @trxhash{'type','service','name','mins','trxdate','thrudate','qty'} = ('Q',200,$trxval,0,undef,undef,1);
      triage_trx($fixed_hash, \%INP, \%trxhash, \%refhash);
    }
  }

  if ( $INP{'comment'} =~ /\S/ ) {
    @trxhash{'type','service','name','mins','trxdate','thrudate','qty'} = ('N',10,$INP{'comment'},0,undef,undef,1);
    triage_trx($fixed_hash, \%INP, \%trxhash, \%refhash);
  }

  foreach my $fax (@fax) {
    $ALIENKEY = $fax->{'num'};
    $TRXTID   = $fax->{'tid'};
    my $losecs = IBEX::AdmissionRequest::provider_fax($self->org, $IBEX, \%INP,
      { 'type' => $TRXTID,
        'num'  => $ALIENKEY,
        'name' => $fax->{'name'},
        'prev' => '',  ### MODIFIED ###
      }
    );
  }

  if ( $INP{'palert'} eq 'Y' ) {
    @trxhash{'type','service','name','mins','trxdate','thrudate','qty'} = ('S',40,'Patient Indicator',0,$SYSDATE,undef,1);
    triage_trx($fixed_hash, \%INP, \%trxhash, \%refhash);
  }
  if ( $INP{'nalert'} eq 'Y' ) {
    @trxhash{'type','service','name','mins','trxdate','thrudate','qty'} = ('S',41,'Name Indicator',0,$SYSDATE,undef,1);
    triage_trx($fixed_hash, \%INP, \%trxhash, \%refhash);
  }

  ##create a hash of information for the auto timers, with the name and service for the trx insert
  my %trxservice = (
    'doctor'           => {'name' => 'Doctor',           'service' => 20 },
    'drextender'       => {'name' => 'Doctor Extender',  'service' => 21 },
    'resident'         => {'name' => 'Resident',         'service' => 22 },
    'extender'         => {'name' => 'Extender',         'service' => 23 },
    'primarynurse'     => {'name' => 'Nurse',            'service' => 24 },
    'care_coordinator' => {'name' => 'Care Coordinator', 'service' => 25 },
  );

  foreach my $role (qw/doctor resident drextender primarynurse extender care_coordinator/) {
    if ( $INP{ $role } ) {
      ##Give a value of 1 minute for the "Time to" timers
      @trxhash{'type','service','name','mins','trxdate','thrudate','qty'} = ('S',$trxservice{$role}->{'service'},'Time to '.$trxservice{$role}->{'name'},1,$IBEX,$SYSDATE,1);
      triage_trx($fixed_hash, \%INP, \%trxhash, \%refhash);
    }
  }

  IBEX::AlgMed::algmed_file( $self->_idb, $SYSDATE, $SITE, $INP{'acctnum'}, $IBEX,  $self->org->get_all_fields() );

  $self->triage_chg(\%INP, \%refhash, \@CHG);

  if ($self->org->get_field( TRIAGEALERT() ) > 0) {
    if ($INP{'tmail'} eq 'Y') {
      my $patient = IBEX::Patient->new({'ibex' => \%INP});
      my $patname = $patient->get_name();

    require IBEX::Mail::Internal;
      my $mail_obj = IBEX::Mail::Internal->new({
        'db'       => $self->_idb,
        'site'     => $SITE,
        'mailroot' => $self->org->get_field( MAILROOT() ),
      });
      $mail_obj->send_message({
        'to'      => $self->org->get_field( TRIAGEALERT() ),
        'subject' => "Triage: $INP{medrec}",
        'message' => "Medical record: $INP{medrec}\n<A HREF=ibex70.mpex?f=d&p=$IBEX>$patname</A>",
        'from'    => $USER,
      });
    }

    if ($INP{'tpage'} eq 'Y' && $self->org->get_field( SMTPSERVER() ) =~ /\S/ && $$self->org->get_field( SMTPPORT() ) =~ /\S/) {
      my $sql = 'SELECT apager FROM drs WHERE num=? AND status=?';
      my $apager = $self->_idb->select_row($sql, $self->org->get_field( TRIAGEALERT() ), 'A')->{'apager'};
      if ( $apager =~ /\S/ ) {
        require IBEX::Mail::External;
        my $mail_obj = IBEX::Mail::External->new({
          'db'         => $self->_idb,
          'site'       => $SITE,
          'smtpserver' => $self->org->get_field( SMTPSERVER() ),
          'smtpport'   => $self->org->get_field( SMTPPORT() ),
        });
        $mail_obj->send_message({
          'to'      => $apager,
          'from'    => $apager,
          'subject' => "Triage: $INP{medrec}",
          'message' => "Medical record: $INP{medrec}",
        });
      }
    }
  }

  unlink $ROOT . 'hist' . $IBEX::DIR . $SITE . $IBEX::DIR . $INP{'medrec'} if $INP{'didphist'};

  # Throw copy version of triage order sheet to printer
  if ( $OPTS->is_YES(IBEX::OrgOptions::PRINT_TRIAGE_ORD()) ) {
    my $file =
      $ROOT . 'htdocs' . $IBEX::DIR . $self->org->get_field( MDTPLSITE() ) . $IBEX::DIR . 'copys' . $IBEX::DIR . 'triage';

    if ( -e $file ) {
      require IBEX::Print;
      IBEX::Print::make_print( $self->_drs->get_field('prn'), $file, 1, 'C');
    }
  }

  return (@ED_MESSAGES ? 1 : 0, \@ED_MESSAGES);
}

# Method:  triage_add_part
# Purpose: Add a part as a section entry of a chart
# Params:  0: $hash
# Returns: none
sub triage_add_part {
  my $hash = shift;

  push(@{$hash->{'chart_entry'}}, IBEX::EMR::Line->new({
         'sys_time' => $hash->{'sysdate'},
         'user'     => $hash->{'user'},
         'nct'      => IBEX::EMR::NCT_TRIAGE(),
         'section'  => IBEX::EMR::SECT_TRIAGE(),
         'part'     => $hash->{'section_part'},
         'data'     => $hash->{'section_entry'},
        })
      ) if(@{$hash->{'section_entry'}});
  @{$hash->{'section_entry'}} = ();

  return;
}

# Method:  triage_add_vital_signs_attrs
# Purpose: Add vital sign attributes as a data segment in a section entry of
#          a chart
# Params:  0: $type
#          1: $name
#          2: $index
#          3: $inputhash
#          4: $section_entry
# Returns: none
sub triage_add_vital_signs_attrs {
  my ($type, $name, $index, $inputhash, $section_entry) = @_;

  if ($inputhash->{ $type } !~ /\S/ && $type !~ /ATTRIBUTE$/) {
    return;
  }
  # Write the attributes to the triage vital signs section of the chart
  my $value = '';
  my $counter = 0;
  if ($inputhash->{$name} =~ /\S/) {
    $value .= $inputhash->{$name};
    $counter++;
  }

  if ($inputhash->{$name . '_1'} =~ /\S/) {
    if ($counter) {
      $value .= ', ';
    }
    $value .= $inputhash->{$name . '_1'};
  }

  push(@{$section_entry}, IBEX::EMR::Line::DataSegment->new({
      'type'  => IBEX::EMR::Line::DataSegment::TYPE_DROPDOWN(),
      'javascript' => 'TRIAGEHEADER' . $index,
      'value' => $value
    })
  );

  return;
}

# Method:  triage_add_vital_signs_value
# Purpose: Add vital sign values as a data segment in a section entry of a
#          chart
# Params:  0: $vsw
#          1: $label
#          2: $js
#          3: $input
#          4: $section_entry
# Returns: Whether (0) or not (1) the vitals are for 'Time_val'
sub triage_add_vital_signs_value {
  my ($vsw, $label, $js, $input, $section_entry) = @_;

  if ($input !~ /\S/ && $vsw !~ /ATTRIBUTE$/) {
    return 0;
  }

  # Write the values to the triage vital signs section of the chart
  push(@{$section_entry}, IBEX::EMR::Line::DataSegment->new({
      'type'  => IBEX::EMR::Line::DataSegment::TYPE_TEXT(),
      'label' => $label,
      'javascript' => 'TRIAGEHEADER' . $js,
      'value' => $input,
    })
  );

  return ($vsw eq 'Time_val' ? 0 : 1);
}

# Method:  triage_cde
# Purpose: Retrieve the code data for a type, id, and site
# Params:  0: $self
#          1: $hash
# Returns: $res - hashref (keys: name, misc) of code data
sub triage_cde {
  my $self = shift;
  my $hash = shift;

  return {} if ( $hash->{'input'}->{$hash->{'id'}} !~ /\S/ );
  my $res = $self->_idb->select_row(
    'SELECT name FROM idx WHERE type=? AND id=? AND site=?',
    $hash->{'type'}, $hash->{'input'}->{$hash->{'id'}}, $self->org->get_field( $hash->{'codeshare'} )
  );
  triage_put( $hash->{'section_entry'}, $hash->{'heading'}, $res->{'name'}, ($hash->{'position'} ? $hash->{'position'} : '') );

  return $res;
}

# Method:  triage_chg
# Purpose: Create the charge transactions based upon the input ($chg_ref)
# Params:  0: $self
#          1: $inputhash
#          2: $refhash
#          3: $chg_ref
# Returns: none
sub triage_chg {
  my $self = shift;
  my $inputhash = shift;
  my $refhash = shift;
  my $chg_ref = ref $_[0] eq ref [] ? shift : [];

  ${$refhash->{'lsx'}} = '';
  our %em_levels;
  foreach my $chg ( @{$chg_ref} ) {
    my $trxnum  = 0;
    my $trxname = '';
    my $tableid = substr( $chg, 2, 1 );
    my $cn      = substr( $chg, 3 );
    my $trxkey  = ( index( $cn, ' ') > 0 ) ? substr( $cn, 0, index( $cn, ' ') ) : $cn;
    next unless $trxkey =~ /\S/;

    my $res = {};
    if ( $tableid eq 'I' || $tableid eq 'P') {
      $trxnum = ( $tableid eq 'I') ? 200 : 201;
      $res = $self->_idb->select_row('SELECT name FROM icd WHERE code=?', $trxkey);
    }
    elsif ( $tableid eq 'S') {
      $trxnum = 210;
      $res = $self->_idb->select_row(
        'SELECT name,amt,svctype,face,apc,lvlpts FROM svc WHERE code=? AND site=?',
        $trxkey, $self->org->get_field(SVCCS())
      );
    }
    elsif ( $tableid eq 'C') {
      $trxnum = 220;
      $res = $self->_idb->select_row('SELECT name,apc,lvlpts,rvu FROM cpt WHERE code=?', $trxkey);
    }
    next unless $trxnum;
    $trxname = substr($res->{'name'}, 0, 80);
    next unless ( $trxname =~ /\S/ );
    if ( $tableid eq 'S') {
      ${$refhash->{'apc'}}    = $res->{'apc'};
      ${$refhash->{'amt'}}    = $res->{'amt'};
      ${$refhash->{'lvlpts'}} = $res->{'lvlpts'};
      ${$refhash->{'face'}}   = $res->{'face'};

      # If the site does not use E/Point and is using a particular level type
      # other than points, store the level type id associated with this SVC
      unless ($self->org->org_options->is_LYNX(IBEX::OrgOptions::CHARGE_CALCULATOR())) {
        ${$refhash->{'riskgreen'}} = $self->org->org_options->get_option(IBEX::OrgOptions::EM_LEVEL_CALC());
        if (${$refhash->{'riskgreen'}} ne IBEX::OrgOptions::POINT_ADDITION()) {
          unless(exists $em_levels{$cn}) {
            my $sql = 'SELECT id FROM svc_level WHERE site=? AND code=? AND misc2=?';
            $em_levels{$cn} = $self->_idb->select_row($sql, $self->org->get_field(SVCCS()), $cn, ${$refhash->{'riskgreen'}})->{'id'};
          }
          ${$refhash->{'riskred'}} = $em_levels{$cn};
        }
      }
    }
    elsif ( $tableid eq 'C') {
      ${$refhash->{'apc'}}    = $res->{'apc'};
      ${$refhash->{'lvlpts'}} = $res->{'lvlpts'};
      ${$refhash->{'rvu'}}    = $res->{'rvu'};
    }
    ${$refhash->{'alienkey'}} = $cn;
    my $fixed_hash = {'idb'=>$self->_idb, 'site'=>$self->org->get_field( SITE() ), 'ibex'=>$self->ibex, 'user'=>$self->_user};
    my (%trxhash, %refhash);

    @trxhash{'type','service','name','mins','trxdate','thrudate','qty'} = ('Q',$trxnum,$trxname,0,'','',1);
    triage_trx($fixed_hash, $inputhash, \%trxhash, $refhash);
  }
  @{$chg_ref} = ();

  return;
}

# Method:  triage_edt
# Purpose: Clean up improper input params
# Params:  0: $value
#          1: $key
# Returns: $value
sub triage_edt {
  my ( $value, $key ) = @_;

  # TODO: These are eventually going to create some dumb problem for us.
  # Why are we doing this?
  $value =~ tr/\x0D//d;
  $value =~ tr/ / /s;
  $value =~ s/\s+$//;
  $value =~ s/^\s+//;

  if (defined MAX_FIELD_LENGTH()->{$key}) {
    $value = substr($value, 0, MAX_FIELD_LENGTH()->{$key});
  }

  return $value;
}

# Method:  triage_get_code_system
# Purpose: Get the code system that matches the id
# Params:  0: $self
#          1: $id
#          2: $site_settings
#          3: @code_systems
# Returns: $code_system
sub triage_get_code_system {
  my ($self, $id, $site_settings, @code_systems) = @_;

  unless (scalar @code_systems) {
    @code_systems = $self->triage_get_code_systems($site_settings);
  }

  for my $code_system (@code_systems) {
    if ($id eq $code_system->get_id()) {
      return $code_system;
    }
  }

  return undef;
}

# Method:  triage_get_code_systems
# Purpose: Check the site settings and return an array of all the code systems
#          that are enabled ICD9, ICD9/ICD10 if transition, ICD10
#          and if CANADA and CustomDiagnosis then also Custom Diagnosis
# Params:  0: $self
#          1: $site_settings
# Returns: @code_systems
sub triage_get_code_systems {
  my $self = shift;
  my $site_settings = shift;

  my $icdRevision = $self->org->org_options->get_options(IBEX::OrgOptions::ICD_REVISION());
  my $customDiagnosis = ($self->org->org_options->is_YES(IBEX::OrgOptions::CANADIAN()) && $site_settings->get('custom_diagnosis') eq 1) ? 1 : 0;
  my @code_systems;

  require IBEX::CodeSystem;

  if ($icdRevision eq IBEX::OrgOptions::ICD9()) {
    push @code_systems, IBEX::CodeSystem->new(IBEX::CodeSystem::ICD9_DIAG());
  }
  elsif ($icdRevision ne IBEX::OrgOptions::ICD_NONE()) {

    if ($icdRevision eq IBEX::OrgOptions::ICD10_TRANSITION()) {
      push @code_systems, IBEX::CodeSystem->new(IBEX::CodeSystem::ICD9_DIAG());
    }

    push @code_systems, IBEX::CodeSystem->new(IBEX::CodeSystem::ICD10_DIAG());
  }

  if ($customDiagnosis) {
    push @code_systems, IBEX::CodeSystem->new(IBEX::CodeSystem::CUSTOM_DIAGNOSIS());
  }

  return @code_systems;
}

# Method:  is_other_text
# Purpose: Determine if the supplied value is defined in the (type) codeset. If not, it is the 'other' selection.
# Params:  0: $type
#          1: $value
#          2: $site
#          3: $idb
# Returns: 1: use other text, undef: don't use other text
sub is_other_text {
  my ($type, $value, $site, $idb) = @_;

  my $code_share = IBEX::CodeShare->new($idb, $site);
  my $demo_share = $code_share->get_cs_site($type) || $site; # not bothering to map demo constant to code share constant
  my %list;
  my $sql = 'SELECT id FROM idx WHERE type=? AND site=? AND status <> ?';
  while (my $res = $idb->select_rows($sql, IBEX::Demographics::TYPE_MAP()->{$type}, $demo_share, 'I')) {
    $list{$res->{'id'}} = 1;
  }
  my $use_other = !grep {$_ eq $value} keys %list;

  return $use_other;
}

# Method:  triage_put
# Purpose: Send the template data segment to a section entry of a chart
# Params:  0: $section_entry
#          1: $label
#          2: $value
#          3: $header_id
#          4: $no_label
# Returns: none
sub triage_put {
  my ( $section_entry, $label, $value, $header_id, $no_label ) = @_;

  return if ( $value !~ /\S/ );

  push(@{$section_entry}, IBEX::EMR::Line::DataSegment->new({
      'type' => IBEX::EMR::Line::DataSegment::TYPE_TEXT(),
      'javascript' => $header_id =~ /\S/ ? ('TRIAGEHEADER' . $header_id ) : '',
      'label' => !$no_label ? ( $label . ':') : '',
      'value' => $value,
    })
  );

  return;
}

# Method:  triage_svc
# Purpose: Add a service to the charge arrayref
# Params:  0: $self
#          1: $tableid
#          2: $val
#          3: $chg
# Returns: none
sub triage_svc {
  my ($self, $tableid, $val, $chg) = @_;

  my $trxkey =
    ( index( $val, ' ') > 0 )
    ? substr( $val, 0, index( $val, ' ') )
    : $val;
  my $res = {};
  if ( $tableid eq 'I' || $tableid eq 'P') {
    $res =
      $self->_idb->select_row('SELECT name FROM icd WHERE code=?', $trxkey);
  }
  elsif ( $tableid eq 'S') {
    $res = $self->_idb->select_row(
             'SELECT name FROM svc WHERE code=? AND site=?',
             $trxkey, $self->org->get_field(SVCCS()) );
  }
  elsif ( $tableid eq 'C') {
    $res =
      $self->_idb->select_row('SELECT name FROM cpt WHERE code=?', $trxkey);
  }
  elsif ( $tableid eq 'X' && $trxkey =~ /\S/ ) {
    my $SQL = "select grp.type as type,grp.code as code
        FROM grp,cde
        WHERE cde.num=grp.num AND cde.altcode=?
        AND cde.status=? AND cde.site=? AND cde.type=? AND grp.type<>?";
    my @alts;
    while ( my $res = $self->_idb->select_rows( $SQL, $trxkey, 'A', $self->org->get_field(SVCCS()), 'G', 'X') ) {
      push @alts, [ $res->{'type'}, $res->{'code'}, $chg ];
    }
    $self->triage_svc( @{ $_ } ) foreach ( @alts );
  }
  push( @{$chg}, "^Q$tableid$trxkey" ) if ( length( $res->{'name'} ) > 0 );

  return;
}

# Method:  triage_trx
# Purpose: Add transaction entry and initialize related globals
# Params:  0: $hash
#          1: $inphash
#          2: $trxhash
#          3: $refhash
# Returns: none
sub triage_trx {
  my ( $hash, $inphash, $trxhash, $refhash ) = @_;

  my %trx = %{$trxhash};
  my %temp_refhash = map {$_=>${$refhash->{$_}}} keys %{$refhash};
  @trx{keys %temp_refhash} = values %temp_refhash;
  my $losecs = IBEX::Transaction::add_transaction( $hash->{'idb'}, $hash->{'site'}, $hash->{'ibex'}, $hash->{'user'}, $inphash, \%trx );

  ${$refhash->{'riskred'}} = '';
  ${$refhash->{'riskgreen'}} = '';
  ${$refhash->{'face'}} = '';
  ${$refhash->{'alienkey'}} = '';
  ${$refhash->{'apc'}} = '';
  ${$refhash->{'tid'}} = '';
  ${$refhash->{'amt'}} = 0;
  ${$refhash->{'lvlpts'}} = 0;
  ${$refhash->{'rvu'}} = 0;

  ${$refhash->{'lsx'}} .= $losecs . '&';

  return;
}

# A package sub, not a method.
# Makes an individual option element out of component values.
sub _create_dropdown_option {
  my ( $value, $name, $selected ) = @_;
  $selected = '' unless defined $selected;

  return '<OPTION VALUE="' . IBEX::Escape::html_escape($value) . '"' . $selected . '>' .  IBEX::Escape::html_escape($name) . '</OPTION>';
}

# Method:  _drs
# Purpose: Set and get an IBEX::Drs object
# Params:  0: user number, drs hashref, or IBEX::Drs
# Returns: IBEX::Drs object
sub _drs {
  my $self = shift;
  my $drs  = shift;

  if ( $drs || !$self->_get_param( DRS() ) ) {
    if ( !$drs ) {
      if ($IBEX::AUTH::MasterPage) {
        $drs = $IBEX::AUTH::MasterPage->drs;
      }
      else {
        $drs = $self->_user;
      }
    }
    if ( ref $drs ne 'IBEX::Drs' ) {
      $drs = IBEX::Drs->new($drs);
    }
    $self->_set_param( DRS(), $drs );
    $self->_user( $drs->get_field('num') );
    if ( $drs->get_field('site') ) {
      $self->_site( $drs->get_field('site') );
    }
  }
  return $self->_get_param( DRS() );
}

# Method:  _ectas_on
# Purpose: Determine if ectas admin setting is set to 'Y'
# Params:  none
# Returns: 1 if setting is 'Y', otherwise undef
sub _ectas_on {
  my $self = shift;

  my $idb;
  $idb = $self->_get_param(IDB()) || $self->_idb();

  my $site;
  $site = $self->_get_param(SITE()) || $self->_site();

  return IBEX::SitePreferences->new($idb, $site)->{'prefs'}->{IBEX::SitePreferences::ORG_PREFERENCES()}->{'ectas'} eq 'Y';
}

# Method:  _get_param
# Purpose: Get the stored parameter
# Params:  0: parameter name
# Returns: parameter value
sub _get_param {
  my $self  = shift;
  my $param = shift;

  return $self->{'_params'}->{$param};
}

# Method:  _idb
# Purpose: Set and get an IBEX::DB connection
# Params:  0: IBEX::DB object (optional)
# Returns: IBEX::DB object
sub _idb {
  my $self = shift;
  my $idb  = shift;
  if ( !$self->_get_param( IDB() ) ) {
    $self->_set_param( IDB(), IBEX::DB->allocate($idb) );
  }
  return $self->_get_param( IDB() );
}

# A package sub, not a method.
# Takes supplied gender code and verifies that it has a gender system prefixed to it (unless it's blank or unrecognized).
sub _normalize_gender_code {
  my $input_code   = shift;
  my $gender_system = shift;
  $gender_system = IBEX::SitePreferences::HISTORICAL_GENDER_SYSTEM unless defined($gender_system) && $gender_system =~ /\S/;

  my $gender_code = $input_code;
  if ($gender_code =~ /\S/ && !grep {$gender_code =~ /^\Q$_\E/} @{IBEX::SitePreferences::GENDER_SYSTEMS()}) {
    $gender_code = $gender_system . $gender_code;
  }

  if (exists GENDER_MAP->{$gender_code}) {
    return $gender_code;
  } else {
    return $input_code; # Unrecognized and unparsable code in pat table.  Just return it.
  }
}


# Method:  _reset
# Purpose: Clear all data except fields that start with _
# Params:  none
# Returns: none
sub _reset {
  my $self = shift;
  $self->{ IBEX() } = '';
  $self->{'_fields'} = {'ids'=>{}};
  return;
}

sub _set_bp_from_parts {
  my $input = shift;
  if ($input->{'BP'} !~ /\S/ && $input->{'BPS'} && $input->{'BPD'}) {
    $input->{'BP'} = $input->{'BPS'} . '/' . $input->{'BPD'};
  }
  return;
}

# Method:  _set_param
# Purpose: Set a stored parameter
# Params:  0: parameter name
#          1: parameter value
# Returns: none
sub _set_param {
  my $self  = shift;
  my $param = shift;
  my $value = shift;

  $self->{'_params'}->{$param} = $value;
  return;
}

# Method:  _site
# Purpose: Set and get site
# Params:  0: site (optional)
# Returns: site number
sub _site {
  my $self = shift;
  my $site = shift;

  if ( $site || !$self->_get_param( SITE() ) ) {
    $site ||= $IBEX::AUTH::USER_SITE;
    $self->_set_param( SITE(), $site );
  }
  return $self->_get_param( SITE() );
}

# Method:  _user
# Purpose: Set and get user
# Params:  0: user (optional)
# Returns: user number
sub _user {
  my $self = shift;
  my $user = shift;

  if ( $user || !$self->_get_param( USER() ) ) {
    $user ||= $IBEX::AUTH::USER;
    $self->_set_param( USER(), $user );
  }
  return $self->_get_param( USER() );
}

# Construct GENDER_MAP() from idx codes, and is_<gender> utility functions
BEGIN {
  use IBEX::DB;

  my %gender_table;
  my $idb = IBEX::DB->allocate();

  my $sql = q{SELECT * FROM idx WHERE site = 0 AND type = 'GC'};
  while (my $res = $idb->select_rows($sql)) {
    my $gender_code = $res->{'misc'} . $res->{'id'};
    $gender_table{$gender_code} = {'gender' => $res->{'id'},
                                   'label'  => $res->{'name'},
                                   'system' => $res->{'misc'},
                                  };
  }

  sub GENDER_MAP {
    return {%gender_table};
  };

  my %seen;
  # These can be called as package subs, with only a gender code as input (not necessarily the code for a given patient);
  # OR as an object method, which takes an optional code (a convenience method instead of the above package sub) or uses the
  # actual patient code.
  # Each returns 1 if the code corresponds to a label matching the given gender,
  #              0 if the code corresponds to a label that does not match the given gender,
  #              undef if the code does not match any code in GENDER_MAP
  for my $gender (map {lc($gender_table{$_}{'label'})} keys %gender_table) {
    next if exists $seen{$gender};
    $seen{$gender}++;
    eval <<EOEVAL;
      sub is_$gender {
        my \$self;
        my \$code = shift;
        if (ref \$code) {
          \$self = \$code;
          \$code = shift;
          \$code = \$self->get_gender_code() unless defined \$code;
        }

        \$code = _normalize_gender_code(\$code);

        if (exists GENDER_MAP->{\$code}) {
          if (GENDER_MAP->{\$code}{'label'} =~ /^$gender/i) { #'female' contains 'male', hence the ^ anchor (this is arguably a bad way to do all this anyway)
            return 1;
          } else {
            return 0;
          }
        } else {
          return;
        }
      }
EOEVAL
  }

  my %identifies = ('female' => 'identifies as female',
                    'male'   => 'identifies as male',
                   );

  for my $gender (keys %identifies) {
    eval <<EOEVAL;
      sub identifies_as_$gender {
        my \$self_or_ibex = shift;
        my \$gi_map;
        my \@gi_codes;

        if (ref \$self_or_ibex) {
          my \$self = \$self_or_ibex;
          \$gi_map = \$self->_get_param(GI_MAP);
          \@gi_codes = keys %{\$self->get_demo(GENDER_IDENTITY)};
        } else {
          my \$ibex = \$self_or_ibex;
          \$gi_map = shift;
          \@gi_codes = \@_;
        }

        return unless \@gi_codes;

        if (\@gi_codes == 1 && (lc(\$gi_codes[0])             eq lc('$identifies{$gender}') ||
                                lc(\$gi_map->{\$gi_codes[0]}) eq lc('$identifies{$gender}'))) {
          return 1;
        } else {
          return 0;
        }
      }
EOEVAL
  }
}

1;
