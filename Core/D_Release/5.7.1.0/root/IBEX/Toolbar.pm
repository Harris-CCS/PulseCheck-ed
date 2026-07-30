use strict;

## Package: IBEX::Toolbar
##
## Purpose: Toolbar creation and retrieval functionality
##
## Methods: new
##          check_requirements
##          drs
##          external_links
##          get_display_by_id
##          get_gomenu
##          get_links
##          get_permissions
##          get_toolbar
##          get_user_links
##          make_all_links
##          make_links
##          make_user_links
##          org
##          _add_external_links
##          _add_nct_links
##          _generate_gomenu
##          _generate_toolbar
##          _get_gomenu_html
##          _get_toolbar_html
##          _gomenu_file
##          _labels_count
##          _load_requirements
##          _make_all_links
##          _make_gomenu
##          _make_links
##          _make_user_links
##          _options
##          _prep_links
##          _toolbar_file
##
## Tests:   IBEX_Toolbar.t

package IBEX::Toolbar;
use IBEX::Toolbar::Constants qw(:all);

#
# Method:  new
#
# Purpose: Create an IBEX::Toolbar object
#
# Params:  0: db handle
#          1: (optional) hashref to drs and org tables data
#
# Returns: self
#
sub new {
  my $class = shift;
  my $db    = shift;
  my $init  = shift;

  my $self = bless {}, $class;

  $self->{'db'} = $db;

  $self->drs($init->{'drs'});
  # if we have org data, use it. Otherwise, get the site from drs object
  my $org = $init->{'org'} ? $init->{'org'} : $self->drs->get_field('site');
  $self->org($org);

  $self->{'gomenu'} = [];
  $self->{'links'} = [];
  $self->{'user_links'} = [];

  $self->_gomenu_file(sprintf(GOMENU_DIR, $self->org->get_field('root'), $self->org->site()) .
                      sprintf(TOOLBAR_FILE, $self->drs->user()));
  $self->_toolbar_file(sprintf(TOOLBAR_DIR, $self->org->get_field('root'), $self->org->site()) .
                       sprintf(TOOLBAR_FILE, $self->drs->user()));

  return $self;
}

#
# Method:  check_requirements
#
# Purpose: Validate a specific link id against the necessary user
#          permissions and site options (both types: got<opt> and opts.<opt>,
#          where applicable) to determine if access should be granted.
#
# Params:  0: link id to check
#
# Returns: 1 for link available or '' for link not available
#
sub check_requirements {
  my $self = shift;
  my $link_to_check = shift;

  unless (ref $self->{'reqs'} eq ref {}) {
    $self->_load_requirements();
  }

  ## if there is a requirement, check if we met it, otherwise return true
  ## (no requirement needed)
  return exists $self->{'reqs'}->{$link_to_check}
                ? $self->{'reqs'}->{$link_to_check}
                : 1;
}

#
# Method:  drs
#
# Purpose: Set the drs object in the drs attribute
#
# Params:  0: (optional) drs hash ref or drs object
#
# Returns: IBEX::Drs object
#
sub drs {
  my $self = shift;
  my $drs = shift;

  if (!$self->{'drs'}) {
    if (ref $drs eq 'IBEX::Drs') {
      $self->{'drs'} = $drs;
    }
    else {
      require IBEX::Drs;
      $self->{'drs'} = IBEX::Drs->new($drs);
    }
  }

  return $self->{'drs'};
}

#
# Method:  external_links
#
# Purpose: Get/Set the external links table data in the external_links attribute
#
# Params:  0: (optional) external links object
#
# Returns: external_links attribute (external links object)
#
sub external_links {
  my $self = shift;
  my $external_links = shift;

  if (!$self->{'external_links'}) {
    if (!$external_links || (ref $external_links ne 'IBEX::External_Links')) {
      require IBEX::External_Links;
      $self->{'external_links'} = IBEX::External_Links->new($self->org->site());
    }
    else {
      $self->{'external_links'} = $external_links;
    }
  }

  return $self->{'external_links'};
}

#
# Method:  get_display_by_id
#
# Purpose: Retrieve a specific link object display label by id
#
# Params:  id
#
# Returns: display label
#
sub get_display_by_id {
  my $self = shift;
  my $id = shift;

  foreach ( @{$self->{'links'}} ) {
    return $_->display if ( $_->id eq $id );
  }

  return '';
}

#
# Method:  get_gomenu
#
# Purpose: Retrieve the html string for the go menu
#
# Params:  None
#
# Returns: html string representing the go menu
#
sub get_gomenu {
  my $self = shift;

  my $gomenu_html = $self->_get_gomenu_html() || $self->_generate_gomenu();

  return $gomenu_html;
}

#
# Method:  get_links
#
# Purpose: Retrieve the links object(s)
#
# Params:  None
#
# Returns: array ref to link object(s)
#
sub get_links {
  my $self = shift;

  return $self->{'links'};
}

#
# Method:  get_permissions
#
# Purpose: Get the Permission object
#
# Params:  None
#
# Returns: permission attribute
#
sub get_permissions {
  my $self = shift;

  unless ($self->{'permission'}) {
    require IBEX::Permission;
    $self->{'permission'} = $self->drs->permissions();
  }

  return $self->{'permission'};
}

#
# Method:  get_toolbar
#
# Purpose: Retrieve the html string for the toolbar
#
# Params:  None
#
# Returns: html string representing the toolbar
#
sub get_toolbar {
  my $self = shift;

  my $toolbar_html = $self->_get_toolbar_html() || $self->_generate_toolbar();

  return $toolbar_html;
}

#
# Method:  get_user_links
#
# Purpose: Retrieve the user links object(s)
#
# Params:  None
#
# Returns: array ref to user link object(s)
#
sub get_user_links {
  my $self = shift;

  return $self->{'user_links'};
}

#
# Method:  make_all_links
#
# Purpose: Add all the links to the object if they don't exist
#
# Params:  None
#
# Returns: None
#
sub make_all_links {
  my $self = shift;

  if ( !@{$self->{'links'}} && !@{$self->{'user_links'}} ) {
    $self->_make_all_links;
  } elsif ( !@{$self->{'links'}} ) {
    $self->_make_links;
  } elsif ( !@{$self->{'user_links'}} ) {
    $self->_make_user_links;
  }

  return;
}

#
# Method:  make_links
#
# Purpose: Add the links to the object if they don't exist
#
# Params:  None
#
# Returns: None
#
sub make_links {
  my $self = shift;

  if ( !@{$self->{'links'}} ) {
    $self->_make_links;
  }

  return;
}

#
# Method:  make_user_links
#
# Purpose: Add the user links to the object if they don't exist
#
# Params:  None
#
# Returns: None
#
sub make_user_links {
  my $self = shift;

  if ( !@{$self->{'user_links'}} ) {
    $self->_make_user_links;
  }

  return;
}

#
# Method:  org
#
# Purpose: Get/Set the org object in the org attribute
#
# Params:  0: (optional) org hash ref or org object
#
# Returns: IBEX::Org object
#
sub org {
  my $self = shift;
  my $org = shift;

  if (!$self->{'org'}) {
    if (ref $org eq 'IBEX::Org') {
      $self->{'org'} = $org;
    }
    else {
      require IBEX::Org;
      $self->{'org'} = IBEX::Org->new($org);
    }
  }

  return $self->{'org'};
}

#
# Method:  _add_external_links
#
# Purpose: Add the external link data to a links hashref
#
# Params:  0: hashref to links data
#
# Returns: None
#
sub _add_external_links {
  my $self = shift;
  my $links = shift;

  return if ( ref $links ne ref {} );
  require IBEX::External_Links;

  my $ext_links = IBEX::External_Links->new($self->org->site());
  $self->external_links($ext_links);

  my $hospid  = $self->drs->get_field('hospid');
  my $hospid2 = $self->drs->get_field('hospid2');

  ## add the external links to the hash, prepending an x to indicate it's
  ## external
  foreach (keys %{$ext_links}) {
    my $href = $ext_links->{$_}->{'link'};
    if ($href =~ /(?:&|\?)(?:p|ibex)=$/) {
      $href .= '$$IBEX$$';
    }

    $href =~ s!\$\$DRS\.HOSPID\$\$!$hospid!;
    $href =~ s!\$\$DRS\.HOSPID2\$\$!$hospid2!;

    $links->{'x' . $_} = {'href'    => $href,
                          'patient' => ($href =~ m!\$\$[^\$]+\$\$!) ? 1 : 0,
                          'display' => $ext_links->{$_}->{'description'}
                         };
  }

  return;
}

#
# Method: _add_nct_links
#
# Purpose: Add the nct link data to a links hashref
#
# Params:  0: hashref to links data
#
# Returns: None
#
sub _add_nct_links {
  my $self = shift;
  my $links = shift;

  return if ( ref $links ne ref {} );

  my $nct_sql =  "SELECT DISTINCT num,tname,rwx
                  FROM nct
                  WHERE site=? AND doctype=? AND status=? AND
                    fname > ? AND readonly <> ? AND num > ?
                  ORDER BY rwx DESC";

  ## add the external links to the hash, prepending an n to indicate it's a
  ## chart section
  my $nctcs = $self->org->get_field('nctcs');
  require IBEX::Permission;

  # Process each returned row in nct table
  while (my $res = $self->{'db'}->select_rows($nct_sql, $nctcs, 'CORE', 'A', ' ', 'Y', 1)) {
    ## skip if we have done an entry or we don't have permission
    next if exists $links->{'n' . $res->{'num'}};
    next if !$self->get_permissions->is_write($res->{ 'rwx' });

    $links->{'n' . $res->{'num'}} = {'href'    => 'ibex70.mpex?f=d&n2='.$res->{'num'}.'&p=$$IBEX$$',
                                     'display' => ucfirst(lc $res->{'tname'}),
                                     'title'   => $res->{'tname'}.' Chart Section',
                                     'patient' => 1,
                                    };
  }

  return;
}

#
# Method:  _generate_gomenu
#
# Purpose: Create the html for the go menu
#
# Params:  None
#
# Returns: string of html representing the go menu
#
sub _generate_gomenu {
  my $self = shift;

  my @gomenu_html;
  ## generate the go menu if it doesn't exist
  $self->_make_gomenu;

  # Process each item of the go menu
  foreach my $item (@{$self->{'gomenu'}}) {
    push @gomenu_html, $item->get_html;
  }

  # create the go menu file
  if (open my $gm_file, '>', $self->_gomenu_file) {
    print $gm_file @gomenu_html;
    close $gm_file;
  }

  return join '', @gomenu_html;
}

#
# Method:  _generate_toolbar
#
# Purpose: Create the html for the toolbar
#
# Params:  None
#
# Returns: string of html representing the toolbar
#
sub _generate_toolbar {
  my $self = shift;

  ## generate the links
  $self->_make_all_links;

  my @toolbar_html = (WIDTH_JS(), ALL_DIV());

  # get the number of rows - number of rows without a label in
  # the last (rightmost) column
  my $num_rows = POSIX::ceil( @{$self->{'links'}} / NUM_ALL_COLUMNS );
  my @tlinks;

  # the links were sorted in _make_all_links() alphabetically (a-z).
  # however, the display of the all link is top to bottom then left to right
  # in an alphabetic fashion.
  # this code will rearrange the links in the desired format and add the
  # appropriate html for each link.
  for my $row_num (1 .. $num_rows) {
    for my $col_num (1 .. NUM_ALL_COLUMNS) {
      if ( @{$self->{'links'}} < ((($col_num - 1) * $num_rows ) + $row_num)){
         push @toolbar_html, A_CLASS_ALL();
         next;
      }
      push @toolbar_html, $self->{'links'}->[(($col_num - 1) * $num_rows ) + $row_num - 1]->get_html;
    }
  }

  push @toolbar_html, END_DIV();

  # add the user links last
  foreach my $link (@{$self->{'user_links'}}) {
    push @toolbar_html, $link->get_html;
  }

  # create the toolbar file
  if (open my $tb_file, '>', $self->_toolbar_file) {
    print $tb_file @toolbar_html;
    close $tb_file;
  }

  return join '', @toolbar_html;
}

#
# Method:  _get_gomenu_html
#
# Purpose: Get the html representing the go menu from the GoMenu file
#
# Params:  None
#
# Returns: string of html representing the go menu
#
sub _get_gomenu_html {
  my $self = shift;

  my @gomenu_html;
  if (open my $gm_file, '<', $self->_gomenu_file) {
    @gomenu_html = <$gm_file>;
    close $gm_file;
  }

  return join '', @gomenu_html;
}

#
# Method:  _get_toolbar_html
#
# Purpose: Get the html representing the toolbar from the toolbar file
#
# Params:  None
#
# Returns: string of html representing the toolbar
#
sub _get_toolbar_html {
  my $self = shift;

  my @toolbar_html;
  if (open my $tb_file, '<', $self->_toolbar_file) {
    @toolbar_html = <$tb_file>;
    close $tb_file;
  }

  return join '', @toolbar_html;
}

#
# Method:  _gomenu_file
#
# Purpose: Get/Set the gomenu_file attribute
#
# Params:  0: full filepath to go menu data
#
# Returns: gomenu_file attribute
#
sub _gomenu_file {
  my $self = shift;
  my $file = shift;

  if ($file) {
    $self->{'gomenu_file'} = $file;
  }

  return $self->{'gomenu_file'};
}

#
# Method:  _labels_count
#
# Purpose: Get/Set the labels_count attribute
#
# Params:  None
#
# Returns: labels_count attribute
#
sub _labels_count {
  my $self = shift;

  if ( !exists $self->{'labels_count'} ) {
    my $lbl_dvc_placeholds = join(',', map{'?'} @{LABEL_DVC_TYPES()} );
    # manually set the labels_count value
    $self->{'labels_count'} = $self->{'db'}->select_row(
      "SELECT count(*) AS cnt FROM dvc WHERE site=? AND status=?
       AND type IN ($lbl_dvc_placeholds)",
       $self->org->site(), 'Y', @{LABEL_DVC_TYPES()} )->{'cnt'};
  }

  return $self->{'labels_count'};
}

#
# Method:  _load_requirements
#
# Purpose: Set the reqs attribute
#
# Params:  None
#
# Returns: None
#
sub _load_requirements {
  my $self = shift;

  my $perm = $self->get_permissions;
  my $opts = $self->_options;

  $self->{'reqs'} = {
    CHART()              => (($perm->is_at_least_read($perm->PHYSICIAN_CHART) ||
                              $perm->is_at_least_read($perm->NURSE_CHART) ||
                              $perm->is_at_least_read($perm->CARE_COORD_CHART)) &&
                             ($opts->get_option($opts->ADV_ADM_MD_CHART) eq YES ||
                              $opts->get_option($opts->ADV_ADM_RN_CHART) eq YES)
                            ),
    TIMERS()             => ($perm->is_at_least_read($perm->CHANGE_PATIENT)),
    ORDERS()             => ($perm->is_write($perm->ORDERS)),
    MY_TASKS()           => ($perm->is_at_least_read($perm->MY_TASKS)),
    MY_CHARTS()          => ($perm->is_at_least_read($perm->DOC_STATUS_RPTS) &&
                             ($opts->get_option($opts->ADV_ADM_MD_CHART) eq YES ||
                              $opts->get_option($opts->ADV_ADM_RN_CHART) eq YES)
                            ),
    CODING()             => ($perm->is_at_least_read($perm->CHART_CODING)),
    TRIAGE()             => ($perm->is_at_least_read($perm->TRIAGE)),
    ALLERGIES()          => ($perm->is_at_least_read($perm->ALLERGIES) &&
                             ($self->org->get_field('gotrx') eq YES ||
                              $self->org->get_field('gotmeds') eq YES)
                            ),
    RX()                 => ($perm->is_write($perm->PRESCRIPTIONS) &&
                             $self->org->get_field('gotrx') eq YES
                            ),
    DCI()                => ($perm->is_write($perm->INSTRUCTIONS)),
    DISPO()              => ($perm->is_at_least_read($perm->DISPOSITION)),
    DIAGNOSIS()          => ($perm->is_at_least_read($perm->FINAL_DIAGNOSIS)),
    PATIENT_DATA()       => ($perm->is_at_least_read($perm->CHANGE_PATIENT)),
    ### REPORTS() has no requirements
    FLOWSHEET()          => ($perm->is_at_least_read($perm->FLOWSHEET) &&
                             $opts->get_option($opts->ADV_ADM_RN_CHART) eq YES
                            ),
    RESULTS()            => ($perm->is_at_least_read($perm->ORDERS)),
    MAIL()               => (($self->org->get_field('gotmail') ne IBEX::OrgOptions::OFF ||
                              $self->org->get_field('smtpserver') =~ /\S/) &&
                             $perm->is_write($perm->MAIL)
                            ),
    MY_MAIL()            => ($self->org->get_field('gotmail') ne IBEX::OrgOptions::OFF &&
                             $perm->is_at_least_read($perm->MAIL)
                            ),
    ARCHIVE()            => ($perm->is_at_least_read($perm->CHART_ARCHIVE)),
    ### ADMIN() has no requirements
    PROBLEM_LIST()       => ($perm->is_at_least_read($perm->PROBLEM_LIST) &&
                             $opts->get_option($opts->PROBLEM_LIST) eq YES
                            ),
    MY_PATIENTS()        => ($perm->is_at_least_read($perm->MY_PATIENTS)),
    ### MTB() has no requirements
    COMMENTS()           => ($perm->is_at_least_read($perm->COMMENTS)),
    ADDRESS()            => ($perm->is_at_least_read($perm->ADDRESS_BOOK)),
    BEDS()               => ($perm->is_at_least_read($perm->BED_CONTROL)),
    IMAGING()            => (($self->org->get_field('scanroot') =~ /\S/) &&
                             $perm->is_at_least_read($perm->IMAGING)
                            ),
    LABELS()             => ($self->_labels_count() > 0 &&
                             $perm->is_at_least_read($perm->CHANGE_PATIENT)
                            ),
    ON_CALL()            => ($perm->is_at_least_read($perm->ON_CALL_LIST)),
    SHIFT()              => ($perm->is_write($perm->CHANGE_SHIFT)),
    BOOKMARK()           => ($perm->is_at_least_read($perm->CHART_ARCHIVE)),
    ### DISPLAY() has no requirements
    VISIT_HISTORY()      => ($perm->is_at_least_read($perm->VISIT_HISTORY)),
    GREET()              => ($perm->is_at_least_read($perm->GREET) &&
                             ($opts->get_option($opts->GREETER_PAGE_SORT) eq $opts->SORT_BY_DATE ||
                              $opts->get_option($opts->GREETER_PAGE_SORT) eq $opts->SORT_BY_NAME)
                            ),
    AMBULANCE()          => ($perm->is_at_least_read($perm->AMBULANCE) &&
                             $opts->get_option($opts->AMBULANCE_PAGE) eq YES
                            ),
    PULSECHECK()         => ($perm->is_at_least_read($perm->PULSECHECK)),
    DOCUMENTS()          => ($perm->is_at_least_read($perm->PATIENT_DOCUMENTS) &&
                             $self->org->get_field('gotdsign') eq YES
                            ),
    COPIES()             => ($perm->is_write($perm->FORMS)),
    BARCODE_LOOKUP()     => ($perm->is_at_least_read($perm->MY_PATIENTS)),
    MED_SVC()            => ($perm->is_at_least_read($perm->MEDICATION_SVC) &&
                             $self->org->get_field('gotmeds') eq YES
                            ),
    BROSELOW()           => ($perm->is_at_least_read($perm->CHANGE_PATIENT) &&
                             $opts->get_option($opts->BROSELOW) eq YES
                            ),
    PRINT_QUEUE()        => ($perm->is_at_least_read($perm->PRINT_QUEUE) &&
                             $opts->get_option($opts->PRINT_QUEUE) eq YES
                            ),
    PREVIEW()            => (($perm->is_at_least_read($perm->PHYSICIAN_CHART) ||
                              $perm->is_at_least_read($perm->NURSE_CHART) ||
                              $perm->is_at_least_read($perm->CARE_COORD_CHART)) &&
                             ($opts->get_option($opts->ADV_ADM_MD_CHART) eq YES ||
                              $opts->get_option($opts->ADV_ADM_RN_CHART) eq YES)
                            ),
    FORMS()              => ($perm->is_write($perm->FORMS)),
    DASHBOARDS()         => ($perm->is_at_least_read($perm->DASHBOARDS)),
    CHANGE_REQ()         => ($perm->is_write($perm->CHART_ARCHIVE)),
    MESSAGE_CENTER()     => ($perm->is_write($perm->DIRECT_MESSAGING)),
    CARE_COORD_REQ()     => ($perm->is_at_least_read($perm->CARE_COORD_REQUEST)),
    CARE_COORD_BOARD()   => ($perm->is_at_least_read($perm->CARE_COORD_REQUEST)),
    RESOURCEVIEW()       => ($perm->is_at_least_read($perm->UAT) &&
                             $opts->get_option($opts->UAT_MODULE) eq YES
                            ),
    REGISTRATION()       => ($perm->is_at_least_read($perm->ADT_MATCH)),
    INSURANCE()          => ($perm->is_at_least_read($perm->ORDERS) &&
                             $self->org->get_field('gotins') eq YES
                            ),
    ADMISSION_REQ()      => ($opts->get_option($opts->ADMISSION_REQ) =~ /^[Y|C|I]$/ &&
                             $perm->is_at_least_read($perm->ADMISSION_REQUEST)
                            ),
    PEND_ED_ADMIT()      => ($opts->get_option($opts->ADMISSION_REQ) =~ /^[Y|C|I]$/ &&
                             $perm->is_at_least_read($perm->ADMISSION_REQUEST)
                            ),
    QUICK_TRIAGE()       => ($perm->is_at_least_read($perm->TRIAGE) &&
                             $opts->get_option($opts->TWO_STEP_TRIAGE) eq YES
                            ),
    VISIT_DETAIL()       => ($perm->is_at_least_read($perm->VISIT_HISTORY)),
    CURRENT_MEDS()       => ($perm->is_at_least_read($perm->CHANGE_PATIENT) &&
                             $self->org->get_field('gotmeds') eq YES
                            ),
    PRINT_SUMMARY()      => (($perm->is_at_least_read($perm->PHYSICIAN_CHART) ||
                              $perm->is_at_least_read($perm->NURSE_CHART) ||
                              $perm->is_at_least_read($perm->CARE_COORD_CHART)) &&
                             ($opts->get_option($opts->ADV_ADM_MD_CHART) eq YES ||
                              $opts->get_option($opts->ADV_ADM_RN_CHART) eq YES)
                            ),
    CHARGES()            => ($perm->is_at_least_read($perm->CHARGE_RPTS)),
    EDUCATION()          => ($perm->is_at_least_read($perm->EDUCATION)),
    INDOOR_POSITIONING() => ($self->org->get_field('ptrackip') =~ /\S/ &&
                             $self->org->get_field('ptrackport') > 0 &&
                             $perm->is_at_least_read($perm->PASSIVE_TRACKING)
                            ),
    AUDIT_CHART_VIEWS()  => ($perm->is_at_least_read($perm->AUDIT_CHART_VIEWS) &&
                             $opts->get_option($opts->LOG_CHART_VIEWS) eq YES
                            ),
    MED_RECON()          => ($perm->is_at_least_read($perm->MED_RECONCILIATION) &&
                             $self->org->get_field('gotmeds') eq YES
                            ),
    CALL_IN()            => ($perm->is_at_least_read($perm->CALL_IN) &&
                             ($opts->get_option($opts->CALL_IN_SORT) eq $opts->SORT_BY_DATE ||
                              $opts->get_option($opts->CALL_IN_SORT) eq $opts->SORT_BY_NAME)
                            ),
    CALL_BACK_REP()      => ($perm->is_at_least_read($perm->CALL_BACK)),
    CAREBRIDGE()         => ($perm->is_at_least_read($perm->CAREBRIDGE) &&
                             ($perm->is_at_least_read($perm->PHYSICIAN_CHART) ||
                              $perm->is_at_least_read($perm->NURSE_CHART)) &&
                             $opts->get_option($opts->CAREBRIDGE) eq YES
                            ),
    EXT_CLIN_DATA()      => ($perm->is_at_least_read($perm->ORDERS) &&
                             $self->org->get_field('gothie') eq YES
                            ),
    PRINT_PROCEDURES()   => ($opts->is_ON($opts->PROCEDURES_AND_TESTS) && $perm->is_at_least_read($perm->INSTRUCTIONS)),

    ERX_STATUS_REPORT()  => (
                              $self->org->get_field('gotrx') eq YES
                              && (
                                $opts->get_option(IBEX::OrgOptions::ERX()) eq IBEX::OrgOptions::ERX_ORDER() ||
                                $opts->get_option(IBEX::OrgOptions::ERX()) eq IBEX::OrgOptions::ERX_BOTH()
                              )
                              && (
                                $perm->is_at_least_read($perm->USAGE_RPTS())
                                || (
                                  $self->drs->get_field('rcopia_username')
                                  && $perm->is_write($perm->ERX())
                                )
                              )
                            ),
    RX_REFILL_REPORT()  => (
                              $self->org->get_field('gotrx') eq YES
                              && (
                                $opts->get_option(IBEX::OrgOptions::ERX()) eq IBEX::OrgOptions::ERX_ORDER() ||
                                $opts->get_option(IBEX::OrgOptions::ERX()) eq IBEX::OrgOptions::ERX_BOTH()
                              )
                              && (
                                $perm->is_at_least_read($perm->USAGE_RPTS())
                                || (
                                  $self->drs->get_field('rcopia_username')
                                  && $perm->is_write($perm->ERX())
                                )
                              )
                            ),
  };

  return;
}

#
# Method:  _make_all_links
#
# Purpose: Set both the links and user_links attributes
#          Note that a case insensitive sort will be done on the links.
#
# Params:  None
#
# Returns: None
#
sub _make_all_links {
  my $self = shift;

  my $rlinks = $self->_prep_links;

  require IBEX::Toolbar::Link;

  # identify and add the user links
  foreach (split ',', $self->drs->get_field('tb')) {
    next unless ( $rlinks->{$_} );
    my $user_link = IBEX::Toolbar::Link->new($rlinks->{$_});
    $user_link->class( CLASS_TOOLBAR() );
    $user_link->id($_);
    push @{$self->{'user_links'}}, $user_link;
  }

  # sort the links based on the labels - case insensitively
  foreach (sort { lc $rlinks->{$a}->{'display'} cmp lc $rlinks->{$b}->{'display'} } keys %{$rlinks}) {
    # truncate the label if necessary
    if ( length $rlinks->{$_}->{'display'} > LINK_LABEL_LEN() ) {
      $rlinks->{$_}->{'display'} = substr( $rlinks->{$_}->{'display'}, 0, LINK_LABEL_LEN() )
                                   . LABEL_TRUNCATION_TEXT();
    }

    # create a Link object using the rlinks hashref
    my $link = IBEX::Toolbar::Link->new($rlinks->{$_});
    $link->class( CLASS_ALL_TOOLBAR() );
    $link->id($_);
    push @{$self->{'links'}}, $link;
  }

  return;
}

#
# Method:  _make_gomenu
#
# Purpose: Set the gomenu attribute
#
# Params:  None
#
# Returns: None
#
sub _make_gomenu {
  my $self = shift;

  require IBEX::Toolbar::GoMenu;

  # make the user links if they don't exist
  $self->make_user_links();

  # examine each user link
  foreach my $link (@{$self->{'user_links'}}) {
    # include only patient specific links plus DCI but not My Patients
    next unless ( ( $link->href =~ /\$\$/ || $link->javascript =~ /\$\$/ )
                   && $link->id != IBEX::Toolbar::MY_PATIENTS() );
    # also skip external links
    next unless ( substr($link->id, 0, 1) ne 'x' );

    my $init = { 'href'       => $link->href, 'display' => $link->display,
                 'javascript' => $link->javascript };
    # create new object
    my $gomenu = IBEX::Toolbar::GoMenu->new( $init );
    # add to gomenu attribute
    push @{$self->{'gomenu'}}, $gomenu;
  }

  return;
}

#
# Method:  _make_links
#
# Purpose: Set the links attributes
#          Note that a case insensitive sort will be done on the links.
#
# Params:  None
#
# Returns: None
#
sub _make_links {
  my $self = shift;

  my $rlinks = $self->_prep_links;

  require IBEX::Toolbar::Link;

  # sort the links based on the labels - case insensitively
  foreach (sort { lc $rlinks->{$a}->{'display'} cmp lc $rlinks->{$b}->{'display'} } keys %{$rlinks}) {
    # truncate the label if necessary
    if ( length $rlinks->{$_}->{'display'} > LINK_LABEL_LEN() ) {
      $rlinks->{$_}->{'display'} = substr( $rlinks->{$_}->{'display'}, 0, LINK_LABEL_LEN() )
                                   . LABEL_TRUNCATION_TEXT();
    }

    # create a Link object using the rlinks hashref
    my $link = IBEX::Toolbar::Link->new($rlinks->{$_});
    $link->class( CLASS_ALL_TOOLBAR() );
    $link->id($_);
    push @{$self->{'links'}}, $link;
  }

  return;
}

#
# Method:  _make_user_links
#
# Purpose: Set the user_links attributes
#
# Params:  None
#
# Returns: None
#
sub _make_user_links {
  my $self = shift;

  my $rlinks = $self->_prep_links;

  require IBEX::Toolbar::Link;

  # identify and add the user links
  foreach (split ',', $self->drs->get_field('tb')) {
    next unless ( $rlinks->{$_} );
    my $user_link = IBEX::Toolbar::Link->new($rlinks->{$_});
    $user_link->class( CLASS_TOOLBAR() );
    $user_link->id($_);
    push @{$self->{'user_links'}}, $user_link;
  }

  return;
}

#
# Method:  _options
#
# Purpose: Get/Set the options attribute with an OrgOptions object
#
# Params:  None
#
# Returns: options attribute
#
sub _options {
  my $self = shift;

  unless ($self->{'options'}) {
    require IBEX::OrgOptions;
    $self->{'options'} = IBEX::OrgOptions->new($self->org->get_field('opts'));
  }

  return $self->{'options'};
}

#
# Method:  _prep_links
#
# Purpose: Retrieve all the link data in preparation of adding links
#
# Params:  None
#
# Returns: hashref to all links
#
sub _prep_links {
  my $self = shift;

  my $org = $self->org;

  require IBEX::OrgOptions;

  my %links;
  my $gotbbd = $org->get_org_option(IBEX::OrgOptions::ADMISSION_REQ());

  # set the labels_count attr for use in determining whether or not to display
  # the labels link
  $self->_labels_count();

  # check all links for meeting requirements
  foreach my $id (keys %{LINKS()}) {
    next unless $self->check_requirements($id);

    # save off the constant hash data so it isn't modified
    my %link_data = %{LINKS()->{$id}};
    $links{$id} = \%link_data;
    # Some of the hrefs are dependent on site settings, so set them up
    if ( $id == ORDERS() ) {
      $links{$id}->{'href'} = substr($org->get_field('orderentry'), 3, 1) eq YES
                              ? 'site01.ibx?p=$$IBEX$$'
                              : 'ibex6a.ibx?p=$$IBEX$$';
    }
    elsif ( $id == RESULTS() ) {
      $links{$id}->{'href'} = $org->get_org_option(IBEX::OrgOptions::RESULTS_CONFIG) eq YES()
                              ? ($org->get_org_option(IBEX::OrgOptions::DATABASE_RESULTS) eq YES() ?
                                  'ibex7g.ibx?p=$$IBEX$$' : 'ibex5r.ibx?p=$$IBEX$$')
                              : 'site06.ibx?p=$$IBEX$$';
    }
    elsif ( $id == ADMISSION_REQ() ) {
      $links{$id}->{'href'} = $gotbbd eq YES()
                              ? 'site10.ibx?p=$$IBEX$$'
                              : 'ibex6v.ibx?p=$$IBEX$$';
    }
    elsif ( $id == PEND_ED_ADMIT() ) {
      $links{$id}->{'href'} = $gotbbd eq YES()
                              ? 'site11.ibx'
                              : 'ibex6x.ibx';
    }
  }

  ## add the external and chart section links
  $self->_add_external_links(\%links);
  $self->_add_nct_links(\%links);

  return \%links;
}

#
# Method:  _toolbar_file
#
# Purpose: Get/Set the toolbar_file attribute
#
# Params:  0: full filepath to toolbar data
#
# Returns: toolbar_file attribute
#
sub _toolbar_file {
  my $self = shift;
  my $file = shift;

  if ($file) {
    $self->{'toolbar_file'} = $file;
  }

  return $self->{'toolbar_file'};
}

1;
