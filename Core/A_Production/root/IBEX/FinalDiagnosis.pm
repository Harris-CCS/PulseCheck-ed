use strict;

# Package: IBEX::FinalDiagnosis
#
# Purpose: Class to perform various common Final Diagnosis routines,
#          including creating/populating the Final Diagnosis sections of Admission
#          Request and Dispo, as well as writing FD information to the Chart and
#          to the database.
#
# Methods: new
#          create_fd_chart_string
#          db
#          drs
#          get_all_search_html
#          get_diagnoses
#          get_diagnoses_options
#          get_element_id
#          get_entry_html
#          get_primary_ids
#          org
#          pat
#          process_params
#          remove_diagnosis
#          save_diagnoses
#          save_episode
#          setup_fd_template
#          write_fd_to_chart
#          _delete_episode
#          _fd_trx
#          _get_trx_fields
#          _inactivation_lines
#          _init
#          _update_pat

package IBEX::FinalDiagnosis;
use IBEX::DB;
use IBEX::Drs;
use IBEX::Escape;
use IBEX::Org;
use IBEX::OrgOptions;
use IBEX::Patient;
use IBEX::Permission;
use IBEX::Problem::Episode;
use IBEX::Time;

use constant {
  # trx.type
  CHARGE_CODES => 'Q',

  # trx.service
  ADDITIONAL_DIAGNOSIS => 200,
  PRIMARY_DIAGNOSIS    => 201,
  ADMITTING_DIAGNOSIS  => 203,
  ADDITIONAL_PROFEE    => 300,
  PRIMARY_PROFEE       => 301,

  # trx.status
  ACTIVE   => 'A',
  INACTIVE => 'I',

  # types
  PRIMARY    => 'Primary',
  ADDITIONAL => 'Additional',
  ADMITTING  => 'Admitting',

  # bill_types
  FACILITY => 'Facility',
  PROFEE   => 'Profee',

  # tags for element ids
  REMOVE  => 'Remove',
  SELECT  => 'Select',
  CURRENT => 'Current',
};

use constant DIAGNOSIS_TYPES => {
  PRIMARY_DIAGNOSIS()    => PRIMARY(),
  ADDITIONAL_DIAGNOSIS() => ADDITIONAL(),
  ADMITTING_DIAGNOSIS()  => ADMITTING(),
};

use constant PROFEE_TYPES => {
  PRIMARY_PROFEE()    => PRIMARY(),
  ADDITIONAL_PROFEE() => ADDITIONAL(),
};

use constant TRIM_DIAGNOSIS_FIELDS => ['code','description'];

use constant TRX_TO_DIAGNOSIS_MAP => {
  'service'    => 'type',
  'alienkey'   => 'code',
  'name'       => 'description',
  'trxdate'    => 'dx_time',
  'usr'        => 'user',
  'doctor'     => 'attending',
  'riskgreen'  => 'code_system',
};


# Method:  new
# Purpose: Constructor
# Params:  0: hash or hashref of parameters
#             db  - IBEX::DB object (optional)
#             drs - user number, drs hashref, or IBEX::Drs object (required for write)
#             org - site number, org hashref, or IBEX::Org object (required)
#             pat - ibex number, pat/hst hashref, or IBEX::Patient object (required)
# Returns: new FinalDiagnosis object
sub new {
  my $class = shift;
  my $params = ref $_[0] eq ref {} ? shift : {@_};

  my $self = bless {}, $class;
  $self->_init($params);
  return $self;
}

# Method:  create_fd_chart_string
# Purpose: Create the chart string
# Params:  0: diangoses arrayref (optional)
# Returns: Reference to an array of IBEX::EMR::Line::DataSegment objects
sub create_fd_chart_string {
  my $self = shift;
  my $diagnoses = shift || $self->get_diagnoses({});

  my $primary_diagnosis;
  $primary_diagnosis = shift @{$diagnoses} if @{$diagnoses} && $diagnoses->[0]->{'type'} == PRIMARY_DIAGNOSIS();

  require IBEX::EMR::Line::DataSegment;
  my @data_segments = (
    IBEX::EMR::Line::DataSegment->new({
      'type'     => IBEX::EMR::Line::DataSegment::TYPE_TEXT(),
      'label'    => 'PRIMARY:',
      'value'    => ($primary_diagnosis->{'description'} =~ /\S/ ? 
                     $primary_diagnosis->{'description'} : 'None'),
      'abnormal' => 1,                   
    }),
  );
  if (@{$diagnoses}) {
    push(@data_segments, IBEX::EMR::Line::DataSegment->new({
      'type'     => IBEX::EMR::Line::DataSegment::TYPE_TEXT(),
      'label'    => 'ADDITIONAL:',
      'value'    => join(', ', map { $_->{'description'} } (sort { lc $a->{'description'} cmp lc $b->{'description'} } @{$diagnoses})),
      'abnormal' => 1,
    })); 
  }

  return \@data_segments;
}

# Method:  db
# Purpose: set or get IBEX::DB object
# Params:  0: IBEX::DB object (optional)
# Returns: IBEX::DB object
sub db {
  my $self = shift;
  my $db = shift;

  if (!$self->{'db'}) {
    $self->{'db'} = IBEX::DB->allocate($db);
  }
  return $self->{'db'};
}

# Method:  drs
# Purpose: set or get IBEX::Drs object
# Params:  0: user number, drs hashref, or IBEX::Drs object (optional)
# Returns: IBEX::Drs object
sub drs {
  my $self = shift;
  my $drs = shift;

  if ($drs || $drs =~ /^\d+$/) {
    if (!UNIVERSAL::isa($drs, 'IBEX::Drs')) {
      $drs = IBEX::Drs->new($drs);
    }
    $self->{'drs'} = $drs;
  }
  return $self->{'drs'};
}

# Method:  get_all_search_html
# Purpose: Builds html for search and entry of diagnoses
# Params:  none
# Returns: html
sub get_all_search_html {
  my $self = shift;
  
  my $html = $self->get_entry_html(PRIMARY()).'<br>';
  foreach my $count ( 1 .. 4 ) {
    $html .= $self->get_entry_html(ADDITIONAL(),$count);
  }
  return $html;
}

# Method:  get_diagnoses
# Purpose: Builds diagnoses for the patient
# Params:  0: parameters for expanding/including extra data (optional, defaults to all expanded/included)
#             keys: type, code, user, profee
# Returns: arrayref of hashrefs (in order: primary, additional)
sub get_diagnoses {
  my $self = shift;
  my $expand = ref $_[0] eq ref {} ? shift :
               @_                  ? {@_} :
               {
                 'type'        => 1,
                 'code'        => 1,
                 'user'        => 1,
                 'profee'      => 1,
               };

  my @fields = ('losecslink','type_sort = CASE service WHEN '.PRIMARY_DIAGNOSIS().' THEN 1 ELSE 2 END',@{$self->_get_trx_fields()});
  my @services = (keys %{DIAGNOSIS_TYPES()});
  my @sorts = ('type_sort','name','trxdate');

  if ($expand->{'profee'}) {
    push @fields, 'bill_sort = LEFT(service,1)';
    push @services, keys %{PROFEE_TYPES()};
    unshift @sorts, 'bill_sort';
  }

  my $users = {};
  my $found = {};
  my @diagnoses;
  my $sql = 'SELECT '.join(', ', @fields).' 
             FROM trx
             WHERE ibex=?
             AND site=?
             AND type=?
             AND status=?
             AND service IN ('.join(',', (('?') x @services)).')
             ORDER BY '.join(',',@sorts);
  my @params = ($self->pat->ibex(), $self->org->site(), CHARGE_CODES(), ACTIVE(), @services);
  while ( my $diagnosis = $self->db->select_rows($sql, @params) ) {
    next if $found->{$diagnosis->{'code_system'}}->{$diagnosis->{'code'}}->{$diagnosis->{'description'}}++;
    delete $diagnosis->{'type_sort'};
    delete $diagnosis->{'bill_sort'};
    $diagnosis->{'code'} =~ s/\s+$//;
    push @diagnoses, $diagnosis;

    if ($expand->{'user'}) {
      foreach my $user_field ('user','attending') {
        if (!$users->{$diagnosis->{$user_field}}) {
          $users->{$diagnosis->{$user_field}} = {'user_id'=>$diagnosis->{$user_field}};
        }
        $diagnosis->{$user_field} = $users->{$diagnosis->{$user_field}};
      }
    }
    if ($expand->{'type'}) {
      my $type = $diagnosis->{'type'};
      my $bill_type;
      if (exists DIAGNOSIS_TYPES()->{$type}) {
        $diagnosis->{'type'} = DIAGNOSIS_TYPES()->{$type};
        $bill_type = FACILITY();
      }
      elsif (exists PROFEE_TYPES()->{$type}) {
        $diagnosis->{'type'} = PROFEE_TYPES()->{$type};
        $bill_type = PROFEE();
      }
      if ($expand->{'profee'}) {
        $diagnosis->{'bill_type'} = $bill_type;
      }
    }
  }

  if (my @users = keys %{$users}) {
    my $drs_sql = 'SELECT num AS user_id, first, last, first+\' \'+last AS name, npi, mln AS medical_license, hospid AS hosp_id FROM drs WHERE num IN ('.join(',',(('?') x @users)).')';
    while (my $drs = $self->db->select_rows($drs_sql, @users)) {
      my $id = $drs->{'user_id'};
      my $user = $users->{$id};
      @{$user}{keys %{$drs}} = values %{$drs};
    }
  }

  if ($expand->{'code'}) {
    require IBEX::CodeSystem::Searcher;
    my $searcher = IBEX::CodeSystem::Searcher->new();
    foreach my $diagnosis (@diagnoses) {
      my $code_info = {};
      my $code_system = $searcher->find_by_diagnosis($diagnosis);
      if ($code_system->get_display()) {
        $code_info = {
          'code'     => $diagnosis->{'code'},
          'type'     => $code_system->get_display(),
          'type_oid' => $code_system->get_oid(),
        };
      }
      elsif ($diagnosis->{'code'}) {
        $diagnosis->{'description'} = $diagnosis->{'code'}.' '.$diagnosis->{'description'};
      }
      $diagnosis->{'code'} = $code_info;
      delete $diagnosis->{'code_system'};
    }
  }

  return \@diagnoses;
}

# Method:  get_diagnoses_options
# Purpose: get diagnosis data for use by ibex07.ibx for retrieving controlled substance dropdown options
# Params:  none
# Returns: arrayref of hashrefs of diagnosis data for a select dropdown
sub get_diagnoses_options {
  my $self = shift;

  my $diagnoses = $self->get_diagnoses();
  my @opts;
  foreach my $item (@{$diagnoses}) {
    next unless keys %{$item->{'code'}};
    push @opts, {'description' => $item->{'code'}->{'code'} . ' ' . $item->{'description'}, 'code' => $item->{'code'}->{'code'}};
  }
  @opts = {'description' => ' ', 'code' => ' '} unless @opts;
 
  return \@opts;
}

# Method:  get_element_id
# Purpose: Create element id for html input
# Params:  0: element type
#          1: postfix on id
# Returns: element id
sub get_element_id {
  my $self = shift;
  my $type = shift;
  my $postfix = shift;

  my $prefix = __PACKAGE__;
  $prefix =~ s/::/_/g;
  my @info = ($prefix, $type);
  push @info, $postfix if $postfix;
  return join '_', @info;
}

# Method:  get_entry_html
# Purpose: Get html for diagnosis entry
# Params:  0: Title text
#          1: index (optional)
# Returns: html
sub get_entry_html {
  my $self = shift;
  my $title = shift;
  my $index = shift;

  my $element_id = $self->get_element_id($title, $index);

  require IBEX::Autocomplete;
  require IBEX::Settings::Site;

  my $site_settings = IBEX::Settings::Site->new({
    'site' => $self->{'org'}->{'site'},
    'db' => $self->db()
    });

  my $canadian = $self->{'org'}->org_options->get_option(IBEX::OrgOptions::CANADIAN()) eq IBEX::OrgOptions::YES();
  my $icd_rev = $self->{'org'}->org_options->get_option(IBEX::OrgOptions::ICD_REVISION());
  
  my $code_systems = {
    'icd9' => $icd_rev eq IBEX::OrgOptions::ICD9() || $icd_rev eq IBEX::OrgOptions::ICD10_TRANSITION() ? 'true' : 'false',
    'icd10' => $icd_rev eq IBEX::OrgOptions::ICD10() || $icd_rev eq IBEX::OrgOptions::ICD10_TRANSITION() ? 'true' : 'false',
    'custom' => $canadian == 1 && $site_settings->get('custom_diagnosis') == 1 ? 'true' : 'false' ,
  };


  my $field = IBEX::Autocomplete->new(
    'name' => $element_id,
    'api_path' => "pcng/api/preferreddiagnosis/search",
    'presentation_type' => 'autocomplete.list-with-bold-text-template',
    'presentation_keys' => [{'template' => 'text', 'item' => 'name'},
                            {'template' => 'snomed', 'item' => 'snomed'}],
    'max_length' => 80,
    'use_cache' => 1,
    'remote_params' => { 'resultLimit' => 100,
                         'search-criteria-preferred-description' => 'anywhere',
                         'cs_icd9' => $code_systems->{'icd9'},
                         'cs_icd10' => $code_systems->{'icd10'},
                         'cs_custom' => $code_systems->{'custom'}
                       },
    'search_term' => 'description',
    'select_action' => 'FinalDiagnosis.selectDiagnosis',

  );

  my $html = $index < 2 ? '<div class="title_info">'.$title.': </div>' : '';
  $html .= $field->render() . '<br>';
  $html .= '<input type="hidden" id="'.$element_id.'_code_system" name="'.$element_id.'_code_system">';
  $html .= '<input type="hidden" id="'.$element_id.'_code" name="'.$element_id.'_code">';
  $html .= '<input type="hidden" id="'.$element_id.'_name" name="'.$element_id.'_name">';
 
  return $html;
}

# Method:  get_primary_ids
# Purpose: Get list of ids for required check
#          Can be called as an object method or package function since an object may not always be needed
#          - IBEX::FinalDiagnosis->get_primary_ids()
# Params:  none
# Returns: array ref of primary element ids
sub get_primary_ids {
  my $self = (ref $_[0] eq __PACKAGE__ || $_[0] eq __PACKAGE__) ? shift : __PACKAGE__;

  my @ids;
  foreach my $postfix ('',SELECT(),CURRENT()) {
    push @ids, $self->get_element_id(PRIMARY(), $postfix);
  }
  return \@ids;
}

# Method:  org
# Purpose: set or get IBEX::Org object
# Params:  0: site number, org hashref, or IBEX::Org object (optional)
# Returns: IBEX::Org object
sub org {
  my $self = shift;
  my $org = shift;

  if ($org) {
    if (!UNIVERSAL::isa($org, 'IBEX::Org')) {
      $org = IBEX::Org->new($org);
    }
    $self->{'org'} = $org;
  }
  return $self->{'org'};
}

# Method:  pat
# Purpose: set or get IBEX::Patient object
# Params:  0: ibex number, pat/hst hashref, or IBEX::Patient object (optional)
# Returns: IBEX::Patient object
sub pat {
  my $self = shift;
  my $pat = shift;

  if ($pat) {
    if (!UNIVERSAL::isa($pat, 'IBEX::Patient')) {
      $pat = IBEX::Patient->new({'ibex'=>$pat});
    }
    $self->{'pat'} = $pat;
  }
  return $self->{'pat'};
}

# Method:  process_params
# Purpose: Create a list of diagnoses from input parameter
#          Can be called as an object method or package function since an object may not always be needed
#          - IBEX::FinalDiagnosis->process_params($inputs)
# Params:  0: params hashref
# Returns: arrayref of diagnosis hashrefs
sub process_params {
  my $self = (ref $_[0] eq __PACKAGE__ || $_[0] eq __PACKAGE__) ? shift : __PACKAGE__;
  my $params = shift;
  
  my @diagnoses;
  if (ref $params eq ref {}) {
    my @elements = ([PRIMARY(),['',SELECT()]],[ADDITIONAL(),[0 .. 4]],REMOVE());
    foreach my $element (@elements) {
      my $type = $element;
      my $postfix_list = [''];
      if (ref $element eq ref []) {
        ($type, $postfix_list) = @{$element};
      }
      my @mapped = grep {$type eq DIAGNOSIS_TYPES()->{$_}} keys %{DIAGNOSIS_TYPES()};
      my $service = @mapped ? shift @mapped : $type;
      foreach my $postfix (@{$postfix_list}) {
        # PRIMARY is first and allow only one
        next if $type eq PRIMARY() && @diagnoses;
        my $element_id = $self->get_element_id($type, $postfix);
        my $data = $params->{$element_id};
        if ($data =~ /\S/) {
          $data =~ s/^\s+//;
          $data =~ s/\s+$//;
          if (exists $params->{$element_id.'_code'}) {
            push @diagnoses, {
              'type'        => $service,
              'code'        => $params->{$element_id.'_code'},
              'code_system' => $params->{$element_id.'_code_system'},
              'description' => $data,
              'name'        => $params->{$element_id.'_name'},
            };
          }
          elsif ($data !~ /\D/) {
            push @diagnoses, {
              'type'   => $service,
              'losecs' => $data,
            };
          }
        }
      }
    }
  }
  return \@diagnoses;
}

# Method:  remove_diagnosis
# Purpose: remove a diagnosis
# Params:  0: Diagnosis hashref (need losecs or diagnosis data)
# Returns: true if removed
sub remove_diagnosis {
  my $self = shift;
  my $diagnosis = shift;

  my $db = $self->db();
  my $ibex = $self->pat->ibex();
  my $org = $self->org();

  my %trx_where = (
    'ibex'   => $ibex,
    'site'   => $org->site(),
    'type'   => CHARGE_CODES(),
    'status' => ACTIVE(),
  );
  if ($diagnosis->{'losecs'} =~ /\S/) {
    $trx_where{'losecs'} = $diagnosis->{'losecs'};
  }
  elsif ($diagnosis->{'description'} =~ /\S/ && exists DIAGNOSIS_TYPES()->{$diagnosis->{'type'}}) {
    while (my ($trx_field, $diagnosis_field) = each %{TRX_TO_DIAGNOSIS_MAP()}) {
      $trx_where{$trx_field} = $diagnosis->{$diagnosis_field} if $diagnosis->{$diagnosis_field};
    }
  }
  else {
    # need some data
    return;
  }
  my @trx_fields = ('sysdate',@{$self->_get_trx_fields()});
  my $trx_where = join ' AND ', map {"$_=?"} keys %trx_where;
  my @trx_values = values %trx_where;

  $diagnosis = $db->select_row('SELECT '.join(',', @trx_fields).' FROM trx WHERE '.$trx_where, @trx_values);
  return if !$diagnosis->{'losecs'};
  return if !$db->execute('UPDATE trx SET status=? WHERE '.$trx_where, INACTIVE(), @trx_values);
  if ($self->drs->permissions->is_write( IBEX::Permission::PROBLEM_LIST() ) && $org->org_options->is_YES( IBEX::OrgOptions::PROBLEM_LIST() )) {
    $self->_delete_episode($diagnosis);
  }
  my $diagnoses = $self->get_diagnoses({});
  $self->_update_pat($diagnoses);
  return $self->write_fd_to_chart($diagnoses);
}

# Method:  save_diagnoses
# Purpose: Saves a primary diagnosis and list of additional diagnoses for a patient.
#          Performs all necessary chart writes and database changes.
# Params:  0: arrayref of diagnoses hashrefs
#             keys for hashrefs should be the diagnosis side of TRX_TO_DIAGNOSIS_MAP() or just losecs
#             if Primary exists, it should be first
#          1: Y/N For whether or not the patient is being removed from the ER
# Returns: chart string if successful
sub save_diagnoses {
  my $self = shift;
  my $new_diagnoses = shift;

  my $db = $self->db();
  my $org = $self->org();
  my $site = $org->site();
  my $ibex = $self->pat->ibex();

  my $can_add_problem = $self->drs->permissions->is_write( IBEX::Permission::PROBLEM_LIST() ) && $org->org_options->is_YES( IBEX::OrgOptions::PROBLEM_LIST() );

  my $diagnoses = $self->get_diagnoses({'losecs'=>1});
  my $grouped = {};
  my @code_keys = ('code_system','code','description');
  foreach my $diagnosis (@{$diagnoses}) {
    $grouped->{'losecs'}->{$diagnosis->{'losecs'}} = $diagnosis;
    $grouped->{'code'}->{join('|',@{$diagnosis}{@code_keys})} = $diagnosis;
  }

  my $primary_diagnosis;
  foreach my $diagnosis ( @{$new_diagnoses} ) {
    my $old_diagnosis = $diagnosis->{'losecs'} =~ /\S/ ? $grouped->{'losecs'}->{$diagnosis->{'losecs'}} : $grouped->{'code'}->{join('|',@{$diagnosis}{@code_keys})};
    if ($diagnosis->{'type'} == PRIMARY_DIAGNOSIS()) {
      $primary_diagnosis = $diagnosis;
      if (@{$diagnoses} && $diagnoses->[0]->{'type'} == PRIMARY_DIAGNOSIS()) {
        my $old_primary_diagnosis = $diagnoses->[0];
        # if the new primary is already set, move on
        next if $old_primary_diagnosis eq $old_diagnosis;

        # set the old primary to additional
        $db->execute('UPDATE trx SET service=? WHERE site=? AND ibex=? AND type=? AND status=? AND losecs=?', ADDITIONAL_DIAGNOSIS(), $site, $ibex, CHARGE_CODES(), ACTIVE(), $old_primary_diagnosis->{'losecs'});
        $old_primary_diagnosis->{'type'} = ADDITIONAL_DIAGNOSIS();
      }
    }
    if ($old_diagnosis) {
      # if a matching diagnosis was found, keep it
      next if $old_diagnosis->{'type'} == $diagnosis->{'type'} || $old_diagnosis->{'type'} eq PRIMARY_DIAGNOSIS();

      # update type if it does not match
      $db->execute('UPDATE trx SET service=? WHERE site=? AND ibex=? AND type=? AND status=? AND losecs=?', $diagnosis->{'type'}, $site, $ibex, CHARGE_CODES(), ACTIVE(), $old_diagnosis->{'losecs'});
      $old_diagnosis->{'type'} = $diagnosis->{'type'};
    }
    elsif ($diagnosis->{'description'} =~ /\S/) {
      # add if it does not exist
      $diagnosis->{'losecs'} = $self->_fd_trx($diagnosis);

      if ($can_add_problem && $diagnosis->{'losecs'} =~ /\S/) {
        # save to problem list
        $self->save_episode($diagnosis);
      }
    }
  }

  my $diagnoses_list = $self->get_diagnoses({});
  $self->_update_pat($diagnoses_list);
  return $self->write_fd_to_chart($diagnoses_list);
}

# Method:  save_episode
# Purpose: Save a new diagnosis as an episode of a problem
# Params:  0: diagnosis hashref
#             keys for hashref should be the diagnosis side of TRX_TO_DIAGNOSIS_MAP()
# Returns: true if success
sub save_episode {
  my $self = shift;
  my $diagnosis = shift;

  my $db = $self->db();
  my $drs = $self->drs();

  unless ($self->{'default_problem_status'}) {
    $self->{'default_problem_status'} = IBEX::Problem::Episode::find_default_status_info( $db, $self->org->get_field('problemlistcs') );
  }
  
  return unless $self->{'default_problem_status'}->{'id'} =~ /\S/;

  my $status = $self->{'default_problem_status'};

  my ($problem_name, $problem_display);
  if ($diagnosis->{'name'} !~ /\S/) {
    $problem_name = $diagnosis->{'description'};
  }
  else {
    $problem_display = $diagnosis->{'description'};
    $problem_name = $diagnosis->{'name'};
  }

  my $episode = IBEX::Problem::Episode->new( {
      'db'                  => $db,
      'confirm_status'      => IBEX::Problem::Episode::CONFIRMED(),
      'entered_by'          => $drs->get_name(),
      'modify_user'         => $drs->user(),
      'onset_date'          => IBEX::Time::datestamp(),
      'problem_code'        => $diagnosis->{'code'},
      'problem_code_system' => $diagnosis->{'code_system'},
      'problem_display'     => $problem_display,
      'problem_name'        => $problem_name,
      'status_code'         => $status->{'id'},
      'status_display'      => $status->{'name'},
      'ibex'                => $self->pat->ibex(),
    }
  );

  return $episode->save();
}

# Method:  setup_fd_template
# Purpose: Create parameters to feed into template
# Params:  none
# Returns: hashref of parameters
sub setup_fd_template {
  my $self = shift;

  my $params = {
    'final_diag_txt' => 'Final Diagnosis',
    'none_txt'       => 'None',
    'primary_txt'    => PRIMARY(),
    'additional_txt' => ADDITIONAL(),
    'select_title'   => 'Select a Diagnosis to make Primary',
    'select_name'    => $self->get_element_id(PRIMARY(),SELECT()),
    'current_name'   => $self->get_element_id(PRIMARY(),CURRENT()),
    'search_entry'   => $self->get_all_search_html(),
    'write_mode'     => $self->drs->permissions->is_write( IBEX::Permission::FINAL_DIAGNOSIS() ),
  };

  my $diagnoses = $self->get_diagnoses({'code'=>1});

  if (@{$diagnoses} && $diagnoses->[0]->{'type'} == PRIMARY_DIAGNOSIS()) {
    my @primary;
    my $diagnosis = shift @{$diagnoses};
    push @primary, $diagnosis->{'code'}->{'code'} if $diagnosis->{'code'}->{'code'} =~ /\S/;
    push @primary, $diagnosis->{'description'} if $diagnosis->{'description'} =~ /\S/;
    $params->{'prime_diag'} = IBEX::Escape::html_escape(join(' ',@primary));
    $params->{'code_system'} = IBEX::Escape::html_escape($diagnosis->{'code'}->{'type'});
  }
  if (@{$diagnoses}) {
    my @additional_diagnoses;
    foreach my $diagnosis (@{$diagnoses}) {
      my @display;
      push @display, $diagnosis->{'code'}->{'code'} if $diagnosis->{'code'}->{'code'} =~ /\S/;
      push @display, $diagnosis->{'description'} if $diagnosis->{'description'} =~ /\S/;
      if (@display) {
        my $diagnosis_hover = IBEX::Escape::html_escape($diagnosis->{'code'}->{'type'});
        if ($params->{'write_mode'}) {
          $diagnosis_hover .= ' ' if $diagnosis_hover;
          $diagnosis_hover = 'Select to make this '.$diagnosis_hover.'the primary diagnosis',
        }
        push @additional_diagnoses, {
          'diagnosis_value' => $diagnosis->{'losecs'},
          'diagnosis_name'  => IBEX::Escape::html_escape(join(' ',@display)),
          'diagnosis_hover' => $diagnosis_hover,
        };
      }
    }
    $params->{'additional_diagnoses'} = \@additional_diagnoses;
  }

  return $params;
}

# Method:  write_fd_to_chart
# Purpose: Writes entry to the patient's chart for final diagnosis information.
# Params:  0: diangoses arrayref (optional)
# Returns: chart string if success
sub write_fd_to_chart {
  my ($self, $diagnoses) = @_;

  require IBEX::EMR;
  require IBEX::EMR::Line;
  
  my $EMR = IBEX::EMR->new($self->org->site(), $self->pat->ibex());
  my $data_segment = $self->create_fd_chart_string($diagnoses);
  my @inactives = $self->_inactivation_lines($EMR);
  my $new_line = IBEX::EMR::Line->new({
    'sys_time' => IBEX::Time::timestamp(),
    'user'     => $self->drs->user(),
    'nct'      => 18,
    'section'  => 'DIAGNOSIS',
    'part'     => 'FINAL',
    'data'     => $data_segment
  });
  
  return ($EMR->write_lines(@inactives, $new_line)) ? $data_segment : undef;
}

# Method:  _delete_episode
# Purpose: Remove the Problem List episode for the diagnosis requested
# Params:  0: Diagnosis hashref (include sysdate,user,code,code_system,description)
# Returns: true if deleted
sub _delete_episode {
  my $self = shift;
  my $diagnosis = shift;
  
  my $db = $self->db();
  my $ibex = $self->pat->ibex();

  my $problem_code_col = 'ltrim(rtrim(problem_code))';
  my $problem_code_system_col = 'problem_code_system';
  my %pe_where = (
    'ibex'                   => $ibex,
    'action'                 => IBEX::Problem::Episode::ADDED(),
    'modify_user'            => $diagnosis->{'user'},
    'modify_date'            => IBEX::Time::sql_datetime($diagnosis->{'sysdate'}),
    $problem_code_col        => $diagnosis->{'code'},
    $problem_code_system_col => $diagnosis->{'code_system'},
  );
  
  my @extra_clauses = ('(ltrim(rtrim(problem_display))=? OR ltrim(rtrim(problem_name))=?)');
  if ($diagnosis->{'code'} !~ /\S/ && $diagnosis->{'code_system'} !~ /\S/) {
    push @extra_clauses, 'problem_code is NULL', 'problem_code_system is NULL';
    delete $pe_where{$problem_code_system_col};
    delete $pe_where{$problem_code_col};
  }
  
  my $pe_select = 'SELECT episode_id, problem_code, problem_name, problem_display, modify_user, ibex FROM ';
  my $pe_where = join ' AND ', (map {"$_=?"} keys %pe_where), @extra_clauses;
  my @pe_values = (values(%pe_where),$diagnosis->{'description'},$diagnosis->{'description'});
  my $deleted;
  foreach my $table ('problem_episode','problem_episode_history') {
    my $pe_row = $db->select_row($pe_select.$table.' WHERE '.$pe_where, @pe_values);
    if ($pe_row->{'episode_id'}) {
      my $episode = IBEX::Problem::Episode->new( $pe_row );
      $deleted = $episode->delete($self->drs->user());
      last;
    }
  }
  return $deleted;
}

# Method:  _fd_trx
# Purpose: Handles setup of information for IBEX::Transaction specific to final diagnoses.
# Params:  0: diagnosis hashref
#             keys for hashref should be the diagnosis side of TRX_TO_DIAGNOSIS_MAP()
# Returns: losecs
sub _fd_trx {
  my $self = shift;
  my $diagnosis = shift;

  require IBEX::Transaction;

  my $pat = $self->pat();
  my $site = $self->org->site();
  my $ibex = $pat->ibex();
  my $user = $self->drs->user();

  my $trx = {'type'=>CHARGE_CODES()};
  # Define the default values for key entries that may be passed in $trxdata
  while (my ($trx_field, $diagnosis_field) = each %{TRX_TO_DIAGNOSIS_MAP()}) {
    $trx->{$trx_field} = $diagnosis->{$diagnosis_field};
  }

  return IBEX::Transaction::add_transaction( $self->db(), $site, $ibex, $user, $pat->get_all_fields(), $trx );
}

# Method:  _get_trx_fields
# Purpose: Build trx fields based on TRX_TO_DIAGNOSIS_MAP
# Params:  none
# Returns: arrayref of sql fields
sub _get_trx_fields {
  my $self = shift;

  my @fields = ('losecs');
  while (my ($trx_field, $diagnosis_field) = each %{TRX_TO_DIAGNOSIS_MAP()}) {
    my $field = $trx_field;
    if (grep {$diagnosis_field eq $_} @{TRIM_DIAGNOSIS_FIELDS()}) {
      $field = 'ltrim(rtrim('.$trx_field.'))';
    }
    push @fields, "$field AS '$diagnosis_field'";
  }
  return \@fields;
}

# Method:  _inactivation_lines
# Purpose: Get a list of line numbers to inactivate for the previous diagnosis
#          chart entry if one exists
# Params:  0 : IBEX::EMR object to use to read the chart
# Returns: A list of line numbers
sub _inactivation_lines {
  my ($self, $EMR) = @_;
  
  my $user = $self->drs->user();
  my @inactive;

  foreach(reverse(@{$EMR->get_active_emr_lines()})) {
    next if $_->{'nct'} != 18 || $_->{'part'} ne 'FINAL';

    # Got former final diagnosis by this user
    unshift @inactive, $_->{'line_number'};
  }
  
  return @inactive;
}

# Method:  _init
# Purpose: set input parameters
# Params:  0: hashref of input parameters
# Returns: none
sub _init {
  my $self = shift;
  my $params = shift;

  foreach my $param ('db', 'drs', 'org', 'pat') {
    if (exists $params->{$param}) {
      $self->$param($params->{$param});
    }
  }
  
  return;
}

# Method:  _update_pat
# Purpose: Set changed fields for pat/hst table
# Params:  0: diagnosis arrayref (optional)
# Returns: true if updated
sub _update_pat {
  my $self = shift;
  my $diagnoses = shift || $self->get_diagnoses({});

  my $pat = $self->pat();
  my $primary_diagnosis = (@{$diagnoses} && $diagnoses->[0]->{'type'} == PRIMARY_DIAGNOSIS()) ? $diagnoses->[0]->{'description'} : '';

  my $pat_changes = {
    'diagnosis' => $primary_diagnosis,
  };
  $pat_changes->{'carebridge_doc_change'} = 'Y' if $self->org->org_options->is_YES(IBEX::OrgOptions::CAREBRIDGE());
  $pat_changes->{'ord28'} = $primary_diagnosis ? 'D' : '' if !$pat->archived();
  return $pat->set_fields($pat_changes);
}

1;
