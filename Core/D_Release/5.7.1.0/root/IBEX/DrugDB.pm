use strict;

## Package: IBEX::DrugDB
##
## Purpose: Methods to get data from the drug database
##          that are commom to all drug databases or
##          only access 'ibex' data tables
##
## Methods: new
##
##          check_obsoletes
##
##          drc_available
##
##          get_database_info
##
##          get_allergies_and_intolerances
##
##          get_barcode_drug_search_api
##
##          get_base_ndc
##          get_drug_info_by_rxcui
##          get_id_map_alg
##          get_id_map_rxl
##          get_info_from_alg_by_ndc
##          get_rx_norm_description
##          get_search_url
##
##          insert_quick_list_data
##
##          load_quick_list_data
##          load_quick_list_entry
##          load_quick_list_obsolete_info
##
##          set_current_meds
##          set_rxcui
##
##          has_picklist
##
##          _formulary_filters
##          _get_extra_quick_list_data
##
## Subroutines:
##          available_db_list
##          drug_areas_used
##
## Tests:
package IBEX::DrugDB;

use IBEX::OrgOptions;

use constant {
  SEARCH_TYPE_MED => 'M',
  SEARCH_TYPE_ALG => 'A',

  ALLERGY_CAT   => 'cat',
  ALLERGY_CLASS => 'class',
  ALLERGY_DRUG  => 'drug',

  # Interaction severity text
  # Items [1,2,3,4] are for Multum
  # Items [5,6,7,8] are for FDB (First Data Bank)
  SEVERITY_TEXT => [
    '',
    'MINOR',
    'MODERATE',
    'SEVERE',
    'ALLERGY',
    'UNDETERMINED',
    'MODERATE',
    'SEVERE',
    'CONTRAINDICATED',
  ],

  # Translation between severities and display level (rxalert value in admin->sites)
  INTERACTION_RXALERT => {
    '0' => [1..8],
    '1' => [2,3],
    '2' => [3],
    '5' => [6,7,8],
    '6' => [7,8],
  },
};

# Hashes for caching information
our (%checklist_drugs, @drug_checklist, %drug_class, %cat_class, %class_info, %mult_info, %component_info) = ();
our $do_checklist = 1;

## Method: new
##
## Purpose: Create a new IBEX::DrugDB object for the current drug database
##
## Parameters: 0 - an IBEX::Org object or an org hash
##             1 - an IBEX::DB object
##             2 (optional) - the package that is making the object
##
## Returns: an IBEX::DrugDB::FDB or IBEX::DrugDB::Multum object
my %db_info = (
  IBEX::OrgOptions::FDB() => {
    'class' => 'FDB',
    'db' => 'fdb',
    'code' => IBEX::OrgOptions::FDB(),
    'name' => 'FDB',,
  },
  IBEX::OrgOptions::CAN_FDB() => {
    'class' => 'FDBCa',
    'db' => 'fdb_ca',
    'code' => IBEX::OrgOptions::CAN_FDB(),
    'name' => 'Canadian FDB',
  },
  IBEX::OrgOptions::MULTUM() => {
    'class' => 'Multum',
    'db' => 'vantagerx',
    'code' => IBEX::OrgOptions::MULTUM(),
    'name' => 'Multum',
  },
  IBEX::OrgOptions::MEDISPAN() => {
    'class' => 'Medispan',
    'db' => 'medispan',
    'code' => IBEX::OrgOptions::MEDISPAN(),
    'name' => 'Medispan',
  },
);
sub new {
  my $class   = shift;
  my $org     = shift;
  my $db      = shift;
  my $package = shift;

  if ( $org ) {
    unless (ref $org eq 'IBEX::Org') {
      require IBEX::Org;
      $org = IBEX::Org->new($org);
    }
  }
  else {
    require IBEX::AUTH;
    $org = $IBEX::AUTH::MasterPage->org;
  }

  unless ($db) {
    require IBEX::DB;
    $db = IBEX::DB->allocate();
  }
  ## Figure out which database the site is using, and use the appropriate class
  my $drug_db_vendor = $org->get_org_option(IBEX::OrgOptions::DRUG_DB_VENDOR());
  die "Unknown drug database selector ($drug_db_vendor)" unless exists $db_info{$drug_db_vendor};
  $class = 'IBEX::DrugDB::' . $db_info{$drug_db_vendor}->{'class'};
  $class .= '::' . $package if $package;

  eval "use $class";

  my $self = bless {
    'vendor' => $drug_db_vendor,
    'org'    => $org,
    'db'     => $db,
    'data'   => {},
  }, $class;

  my $org_opts = $org->org_options();
  $self->{'has_erx'} = $org_opts->get_option(IBEX::OrgOptions::ERX()) eq IBEX::OrgOptions::ERX_ORDER() ||
                       $org_opts->get_option(IBEX::OrgOptions::ERX()) eq IBEX::OrgOptions::ERX_BOTH();

  return $self;
}

## Method: available_db_list
##   Executed directly so that an IBEX::DrugDB object is not required
##
## Purpose: Determine which Vendor supplied databases are loaded on the server
##
## Parameters: none
##
## Returns: an array of the available Vendor supplied databases
##
sub available_db_list {
  my @supported_db_selections;
  require IBEX::DB;
  my $db = IBEX::DB->allocate();
  for my $id ( sort { lc $db_info{$a}->{'class'} cmp lc $db_info{$b}->{'class'} } keys %db_info ) {
    my $info = $db_info{$id};
    my $name = $info->{'db'};
    my $res = $db->select_row( "SELECT name FROM master.dbo.sysdatabases WHERE ([name]=? OR name=?)", $name, $name );
    push @supported_db_selections, $info if $res->{'name'} eq $name;
  }
  return @supported_db_selections;
}

sub check_reactions {
  my $self = shift;
  my $algmed = shift;
  my $args = shift;

  # The information stored for allergies/current medications/medication services
  my (@allergy_info, @ft_allergy_info, @curr_meds_info, @ft_curr_meds_info, @med_svc_info, %dnum2name, %dname2num);

  # information about drug warnings and interaction triggers for the medications
  my (%ALGREACT, %RTRIGGER, %OTRIGGER, %ALGREACT_REQ, %RTRIGGER_REQ, %OTRIGGER_REQ, %ALGREACT_CHG, %RTRIGGER_CHG, %OTRIGGER_CHG);

  # The purpose of this section is to load all the necessary information from
  # the 'alg' table that can be displayed and used for drug interaction checking
  my $MEDREC = $args->{'medrec'};
  $MEDREC =~ s/\s+$//;
  my $SITE   = $args->{'site'};
  my $IBEX   = $args->{'ibex'};
  my $target = $args->{'target'};

  require IBEX::AlgMed;
  my @TABL = IBEX::Drug::load_alg_med_table($IBEX, $MEDREC, [ IBEX::AlgMed::ALLERGIES(), IBEX::AlgMed::CURRENT_MEDICATIONS() ], $SITE);
  foreach my $algvals (@TABL) {
    if ($algvals->{'type'} eq IBEX::AlgMed::ALLERGIES()) {
      if ($algvals->{'drug'} eq IBEX::AlgMed::FREE_TEXT()) {
        push @ft_allergy_info, $algvals;
      } else {
        push @allergy_info, $algvals;
      }
    } elsif ($algvals->{'type'} eq IBEX::AlgMed::CURRENT_MEDICATIONS()) {
      next unless $IBEX eq $algvals->{'ibex'};
      next unless $algvals->{'actionstatus'} eq IBEX::AlgMed::CONFIRMED();
      if ($algvals->{'drug'}  eq IBEX::AlgMed::FREE_TEXT()) {
        push @ft_curr_meds_info, $algvals;
      } else {
        push @curr_meds_info, $algvals;
      }
      $dnum2name{ $algvals->{'drug'} } = $algvals->{'name'} . ( $algvals->{'alt_name'} =~ /\S/ ? " ($algvals->{'alt_name'})" : '' );
      $dname2num{ $algvals->{'name'} } = $algvals->{'drug'};
    }
  }

  # Load the list of allergic reactions based on the medications stored in
  # the 'alg' table.  Create entries for combination medications
  # TODO: Cache lookups on multum_mdrug
  my %lookups;
  my %drug_info;
  my @check_info;
  for ( @allergy_info ) {
    if ( $_->{'parent_id'} ) {
      push @check_info, {
        'parent_name' => $_->{'parent_name'},
        'parent_id'   => $_->{'parent_id'},
        'name'        => $_->{'name'},
        'alg_drug_id' => $_->{'alg_drug_id'} || $_->{'drug'},
      };
    } elsif ( $_->{'alg_drug_id'} || $_->{'drug'} ) {
      # No parent or historical drug entry
      push @{ $lookups{$_->{'alg_drug_id'} || $_->{'drug'}} }, $_;
      $drug_info{ $_->{'alg_drug_id'} || $_->{'drug'} } = $_;
    } else {
      # Class or Category
      push @check_info, {
        'name'    => $_->{'name'},
        'class'   => $_->{'class'},
        'cat'     => $_->{'cat'},
      };
    }
  }

  my %code_dup;
  if (keys %lookups) {
    my $lookups = join("','", keys %lookups);
    for my $dinfo ( @{ $self->get_component_info(keys %lookups) } ) {
      next if $code_dup{$dinfo->{'drug'}}->{$dinfo->{'cdrug'}};
      $code_dup{$dinfo->{'drug'}}->{$dinfo->{'cdrug'}} = 1;
      my $lookup_key = 'drug';
      $lookup_key = 'c_root' if (!exists($lookups{$dinfo->{'drug'}}) || @{$lookups{$dinfo->{'drug'}}} == 0) && exists($lookups{$dinfo->{'c_root'}});
      for my $parent_info ( @{ $lookups{$dinfo->{$lookup_key}} } ) {
        my %check;
        $check{'parent_name'} = $parent_info->{'name'};
        $check{'parent_id'}   = $parent_info->{'alg_drug_id'} || $parent_info->{'drug'};
        $check{'name'}        = $dinfo->{'name'};
        $check{'drug'}        = $dinfo->{'cdrug'};
        push @check_info, \%check;
      }
    }
  }

  # build the ALGREACT info based on the combined check_info
  # If a drug dnum selected to be ordered is found as a primary key, there are user specified
  # allergy considerations as identified by the secondary key(s).
  # Using the hash method of storing the allergy considerations avoids duplicate names.
  if (exists $args->{'checklist'} && keys %{$args->{'checklist'}}) {
    %checklist_drugs = ();
    my %allergy_group;
    foreach my $flds (@check_info) {
      my %tALGREACT;
      # Archived patients may only have a value in the $flds->{'alg_drug_id'} ||  $flds->{'drug'} field
      $self->_drugd_checklist(\%tALGREACT, $flds->{'class'}, $flds->{'cat'}, ( $flds->{'alg_drug_id'} ||  $flds->{'drug'} ), $self->{'db'}, $args->{'checklist'});
      foreach my $sel ( keys %tALGREACT) {
        next unless exists $args->{'checklist'}->{$sel};
        $allergy_group{$sel}->{$flds->{'parent_name'} || $flds->{'name'}}->{$flds->{'alt_name'}}->{$flds->{'name'}} = {
          'class' => $flds->{'class'} || 0,
          'cat' => $flds->{'cat'} || 0,
          'drug' => $flds->{'parent_id'} || $flds->{'alg_drug_id'} || $flds->{'drug'},
          'name' => $flds->{'parent_name'} || $flds->{'name'},
        };
      }
    }
    for my $sel ( keys %allergy_group ) {
      for my $name ( keys %{$allergy_group{$sel}} ) {
        for my $alt_name ( keys %{$allergy_group{$sel}->{$name}} ) {
          # the alt_name will either be empty or have a single value
          my $alg_name = $name;
          $alg_name .= " ($alt_name)" if $alt_name =~ /\S/;
          my @components = sort { lc $a cmp lc $b } keys %{$allergy_group{$sel}->{$name}->{$alt_name}};
          $alg_name .= ' ['.join('/', @components).']' if @components > 1 || ( @components == 1 && lc $name ne lc $components[0] );
          $ALGREACT{$sel}->{$alg_name} = $allergy_group{$sel}->{$name}->{$alt_name}->{$components[0]};
        }
      }
    }
  }
  

  if (exists $args->{'checklist_requested'} && keys %{$args->{'checklist_requested'}}) {
    %checklist_drugs = ();
    my %allergy_group;
    foreach my $flds (@check_info) {
      my %tALGREACT_REQ;
      # Archived patients may only have a value in the $flds->{'alg_drug_id'} ||  $flds->{'drug'} field
      $self->_drugd_checklist(\%tALGREACT_REQ, $flds->{'class'}, $flds->{'cat'}, ( $flds->{'alg_drug_id'} ||  $flds->{'drug'} ), $self->{'db'}, $args->{'checklist_requested'});
      foreach my $sel ( keys %tALGREACT_REQ) {
        next unless exists $args->{'checklist_requested'}->{$sel};
        $allergy_group{$sel}->{$flds->{'parent_name'} || $flds->{'name'}}->{$flds->{'alt_name'}}->{$flds->{'name'}} = {
          'class' => $flds->{'class'} || 0,
          'cat' => $flds->{'cat'} || 0,
          'drug' => $flds->{'parent_id'} || $flds->{'alg_drug_id'} || $flds->{'drug'},
          'name' => $flds->{'parent_name'} || $flds->{'name'},
        };
      }
    }
    for my $sel ( keys %allergy_group ) {
      for my $name ( keys %{$allergy_group{$sel}} ) {
        for my $alt_name ( keys %{$allergy_group{$sel}->{$name}} ) {
          # the alt_name will either be empty or have a single value
          my $alg_name = $name;
          $alg_name .= " ($alt_name)" if $alt_name =~ /\S/;
          my @components = sort { lc $a cmp lc $b } keys %{$allergy_group{$sel}->{$name}->{$alt_name}};
          $alg_name .= ' ['.join('/', @components).']' if @components > 1 || ( @components == 1 && lc $name ne lc $components[0] );
          $ALGREACT_REQ{$sel}->{$alg_name} = $allergy_group{$sel}->{$name}->{$alt_name}->{$components[0]};
        }
      }
    }
  }

  if (exists $args->{'checklist_changed'} && keys %{$args->{'checklist_changed'}}) {
    %checklist_drugs = ();
    my %allergy_group;
    foreach my $flds (@check_info) {
      my %tALGREACT_CHG;
      # Archived patients may only have a value in the $flds->{'alg_drug_id'} ||  $flds->{'drug'} field
      $self->_drugd_checklist(\%tALGREACT_CHG, $flds->{'class'}, $flds->{'cat'}, ( $flds->{'alg_drug_id'} ||  $flds->{'drug'} ), $self->{'db'}, $args->{'checklist_changed'});
      foreach my $sel ( keys %tALGREACT_CHG) {
        next unless exists $args->{'checklist_changed'}->{$sel};
        $allergy_group{$sel}->{$flds->{'parent_name'} || $flds->{'name'}}->{$flds->{'alt_name'}}->{$flds->{'name'}} = {
          'class' => $flds->{'class'} || 0,
          'cat' => $flds->{'cat'} || 0,
          'drug' => $flds->{'parent_id'} || $flds->{'alg_drug_id'} || $flds->{'drug'},
          'name' => $flds->{'parent_name'} || $flds->{'name'},
        };
      }
    }
    for my $sel ( keys %allergy_group ) {
      for my $name ( keys %{$allergy_group{$sel}} ) {
        for my $alt_name ( keys %{$allergy_group{$sel}->{$name}} ) {
          # the alt_name will either be empty or have a single value
          my $alg_name = $name;
          $alg_name .= " ($alt_name)" if $alt_name =~ /\S/;
          my @components = sort { lc $a cmp lc $b } keys %{$allergy_group{$sel}->{$name}->{$alt_name}};
          $alg_name .= ' ['.join('/', @components).']' if @components > 1 || ( @components == 1 && lc $name ne lc $components[0] );
          $ALGREACT_CHG{$sel}->{$alg_name} = $allergy_group{$sel}->{$name}->{$alt_name}->{$components[0]};
        }
      }
    }
  }

  # Allergy checking is complete
  # The remainder of the code is for Drug Interaction checking.

  # The following is only done if we need to retreive Medication Services and/
  # or Prescriptions for further processing
  $self->set_current_meds($args, \%dnum2name, \%dname2num);

  # Include prescriptions in the 'interaction' checks
  if ($target eq IBEX::AlgMed::ALLERGIES_MEDICATIONS_RX()) {
    my $sql = "SELECT name,drug_id FROM rx WHERE ibex='$IBEX' AND site=$SITE AND status = 'A'";
    while (my $druginfo = $self->{'db'}->select_rows($sql)) {
      my $name = $druginfo->{'name'};
      $name =~ s/:.*//;
      my $dnum = $druginfo->{'drug_id'};
      $dnum2name{$dnum} = $name;
      $dname2num{$name} = $dnum;
    }
  }

  my %key_hash = map { ($_, 1) } (keys %{ $args->{'checklist'} }, keys %dnum2name);
  if (%key_hash) {
    $self->{'warning'} = $self->has_warnings_and_effects(keys %key_hash);
  }
  else {
    $self->{'warning'} = {};
  }

  # This code identifies which medications interact with other medications
  # Get the data for components of multi-component medications.
  my (%component, %parent);
  if ( keys %key_hash ) {
    for my $dinfo ( @{ $self->get_component_info( keys %key_hash ) } ) {
      $component{ $dinfo->{'drug'} }->{ $dinfo->{'cdrug'} } = $dinfo->{'name'};
      push @{ $parent{ $dinfo->{'cdrug'} } }, $dinfo->{'drug'};
    }
    if (%component) {
      foreach (keys %component) {
        foreach (keys %{ $component{$_} }) {
          $key_hash{$_} = 1;
        }
      }
    }
  }

  # Gather the interactions
  my %inter_xref;
  my $KEYS = join("','", keys %key_hash);
  if (keys %key_hash) {
    my $rxalert = $self->{'org'}->get_field('rxalert');
    for my $rtrigger ( $self->get_drug_interactions( keys %key_hash ) ) {
      # If the interaction severity is a recognized one, but not among the levels selected for display in the rxalert site setting, then
      # skip the trigger creation (that is, don't skip it if it is not a recognized level in case something else is going on).
      next if (grep {$rtrigger->{'severity_id'} eq $_} @{INTERACTION_RXALERT->{'0'}}) && (!grep {$rtrigger->{'severity_id'} eq $_} @{INTERACTION_RXALERT->{$rxalert}});
      $inter_xref{ $rtrigger->{'drug_id_1'} }->{ $rtrigger->{'drug_id_2'} }->{ $rtrigger->{'severity_id'} } = $rtrigger;
    }
  }


  # Find parent drugs that are current/ordered where the child component
  # interaction is flagged, but the parent is not. Create a parent entry that
  # contains the needed info.
  foreach my $dnum1 (keys %inter_xref) {
    foreach my $dnum2 (keys %{ $inter_xref{$dnum1} }) {
      foreach my $sev (keys %{ $inter_xref{$dnum1}->{$dnum2} }) {

        # Create entries for the parents
        foreach my $parent (@{ $parent{$dnum1} }) {
          my %info = %{ $inter_xref{$dnum1}->{$dnum2}->{$sev} };
          $info{'drug_id_1'} = $parent;
          $inter_xref{$parent}->{$dnum2}->{$sev} = \%info;
        }
        foreach my $parent (@{ $parent{$dnum2} }) {
          my %info = %{ $inter_xref{$dnum1}->{$dnum2}->{$sev} };
          $info{'drug_id_2'} = $parent;
          $inter_xref{$dnum1}->{$parent}->{$sev} = \%info;
        }
      }
    }
  }

  foreach my $dnum1 (keys %inter_xref) {
    foreach my $dnum2 (keys %{ $inter_xref{$dnum1} }) {
      next if $dnum1 eq $dnum2;
      foreach my $sev (keys %{ $inter_xref{$dnum1}->{$dnum2} }) {
        my $rtrigger = $inter_xref{$dnum1}->{$dnum2}->{$sev};
        $rtrigger->{'dname1'} = $dnum2name{$dnum1} || $args->{'checklist'}->{$dnum1};
        $rtrigger->{'dnum2'}  = $dnum2;
        $rtrigger->{'dname2'} = $dnum2name{$dnum2} || $args->{'checklist'}->{$dnum2};
        $rtrigger->{'sevtxt'} = SEVERITY_TEXT->[$sev];

        # Store the information for interactions with current/ordered drugs
        if (exists $dnum2name{$dnum2}) {

          # The parent drug is already flagged.  The drug is flagged, but
          # multi-component drugs need to show which component(s) interact
          next if exists $inter_xref{$dnum1}->{ $dnum2name{$dnum2} }->{$sev};

          if ($component{$dnum2}) {
            # Check the components of a multi component drug for interactions
            my @components;
            foreach my $comp (keys %{ $component{$dnum2} }) {
              push @components, $component{$dnum2}->{$comp}
                if exists $inter_xref{$dnum1}->{$comp}->{$sev};
            }

            $rtrigger->{'dname2'} = $dnum2name{$dnum2} . ' ' . join('', map { "[$_]" } @components) if @components;
          }

          push @{ $RTRIGGER{$dnum1} }, $rtrigger;
        }

        # Store the information for Combo medications (custom IV bags, etc.)
        if (exists $args->{'checklist'}->{$dnum2}) {
          push @{ $OTRIGGER{$dnum1} }, $rtrigger;
        }
      }
    }
  }

  #process for prescription rxchange requested drug - drug interaction
  if (exists $args->{'checklist_requested_drugs'} && keys %{$args->{'checklist_requested_drugs'}}) {
    my %key_hash = map { ($_, 1) } (keys %{ $args->{'checklist_requested_drugs'} }, keys %dnum2name);
    if (%key_hash) {
      $self->{'warning'} = $self->has_warnings_and_effects(keys %key_hash);
    }
    else {
      $self->{'warning'} = {};
    }
  
    # This code identifies which medications interact with other medications
    # Get the data for components of multi-component medications.
    my (%component, %parent);
    if ( keys %key_hash ) {
      for my $dinfo ( @{ $self->get_component_info( keys %key_hash ) } ) {
        $component{ $dinfo->{'drug'} }->{ $dinfo->{'cdrug'} } = $dinfo->{'name'};
        push @{ $parent{ $dinfo->{'cdrug'} } }, $dinfo->{'drug'};
      }
      if (%component) {
        foreach (keys %component) {
          foreach (keys %{ $component{$_} }) {
            $key_hash{$_} = 1;
          }
        }
      }
    }
  
    # Gather the interactions
    my %inter_xref;
    my $KEYS = join("','", keys %key_hash);
    if (keys %key_hash) {
      my $rxalert = $self->{'org'}->get_field('rxalert');
      for my $rtrigger ( $self->get_drug_interactions( keys %key_hash ) ) {
        # If the interaction severity is a recognized one, but not among the levels selected for display in the rxalert site setting, then
        # skip the trigger creation (that is, don't skip it if it is not a recognized level in case something else is going on).
        next if (grep {$rtrigger->{'severity_id'} eq $_} @{INTERACTION_RXALERT->{'0'}}) && (!grep {$rtrigger->{'severity_id'} eq $_} @{INTERACTION_RXALERT->{$rxalert}});
        $inter_xref{ $rtrigger->{'drug_id_1'} }->{ $rtrigger->{'drug_id_2'} }->{ $rtrigger->{'severity_id'} } = $rtrigger;
      }
    }
  
  
    # Find parent drugs that are current/ordered where the child component
    # interaction is flagged, but the parent is not. Create a parent entry that
    # contains the needed info.
    foreach my $dnum1 (keys %inter_xref) {
      foreach my $dnum2 (keys %{ $inter_xref{$dnum1} }) {
        foreach my $sev (keys %{ $inter_xref{$dnum1}->{$dnum2} }) {
  
          # Create entries for the parents
          foreach my $parent (@{ $parent{$dnum1} }) {
            my %info = %{ $inter_xref{$dnum1}->{$dnum2}->{$sev} };
            $info{'drug_id_1'} = $parent;
            $inter_xref{$parent}->{$dnum2}->{$sev} = \%info;
          }
          foreach my $parent (@{ $parent{$dnum2} }) {
            my %info = %{ $inter_xref{$dnum1}->{$dnum2}->{$sev} };
            $info{'drug_id_2'} = $parent;
            $inter_xref{$dnum1}->{$parent}->{$sev} = \%info;
          }
        }
      }
    }
  
    foreach my $dnum1 (keys %inter_xref) {
      foreach my $dnum2 (keys %{ $inter_xref{$dnum1} }) {
        next if $dnum1 eq $dnum2;
        foreach my $sev (keys %{ $inter_xref{$dnum1}->{$dnum2} }) {
          my $rtrigger = $inter_xref{$dnum1}->{$dnum2}->{$sev};
          $rtrigger->{'dname1'} = $dnum2name{$dnum1} || $args->{'checklist_requested_drugs'}->{$dnum1};
          $rtrigger->{'dnum2'}  = $dnum2;
          $rtrigger->{'dname2'} = $dnum2name{$dnum2} || $args->{'checklist_requested_drugs'}->{$dnum2};
          $rtrigger->{'sevtxt'} = SEVERITY_TEXT->[$sev];
  
          # Store the information for interactions with current/ordered drugs
          if (exists $dnum2name{$dnum2}) {
  
            # The parent drug is already flagged.  The drug is flagged, but
            # multi-component drugs need to show which component(s) interact
            next if exists $inter_xref{$dnum1}->{ $dnum2name{$dnum2} }->{$sev};
  
            if ($component{$dnum2}) {
              # Check the components of a multi component drug for interactions
              my @components;
              foreach my $comp (keys %{ $component{$dnum2} }) {
                push @components, $component{$dnum2}->{$comp}
                  if exists $inter_xref{$dnum1}->{$comp}->{$sev};
              }
  
              $rtrigger->{'dname2'} = $dnum2name{$dnum2} . ' ' . join('', map { "[$_]" } @components) if @components;
            }
  
            push @{ $RTRIGGER_REQ{$dnum1} }, $rtrigger;
          }
  
          # Store the information for Combo medications (custom IV bags, etc.)
          if (exists $args->{'checklist'}->{$dnum2}) {
            push @{ $OTRIGGER_REQ{$dnum1} }, $rtrigger;
          }
        }
      }
    }    
  }
  
  #process for prescription rxchange changed drug - drug interaction
  if (exists $args->{'checklist_changed_drugs'} && keys %{$args->{'checklist_changed_drugs'}}) {
    my %key_hash = map { ($_, 1) } (keys %{ $args->{'checklist_changed_drugs'} }, keys %dnum2name);
    if (%key_hash) {
      $self->{'warning'} = $self->has_warnings_and_effects(keys %key_hash);
    }
    else {
      $self->{'warning'} = {};
    }
  
    # This code identifies which medications interact with other medications
    # Get the data for components of multi-component medications.
    my (%component, %parent);
    if ( keys %key_hash ) {
      for my $dinfo ( @{ $self->get_component_info( keys %key_hash ) } ) {
        $component{ $dinfo->{'drug'} }->{ $dinfo->{'cdrug'} } = $dinfo->{'name'};
        push @{ $parent{ $dinfo->{'cdrug'} } }, $dinfo->{'drug'};
      }
      if (%component) {
        foreach (keys %component) {
          foreach (keys %{ $component{$_} }) {
            $key_hash{$_} = 1;
          }
        }
      }
    }
  
    # Gather the interactions
    my %inter_xref;
    my $KEYS = join("','", keys %key_hash);
    if (keys %key_hash) {
      my $rxalert = $self->{'org'}->get_field('rxalert');
      for my $rtrigger ( $self->get_drug_interactions( keys %key_hash ) ) {
        # If the interaction severity is a recognized one, but not among the levels selected for display in the rxalert site setting, then
        # skip the trigger creation (that is, don't skip it if it is not a recognized level in case something else is going on).
        next if (grep {$rtrigger->{'severity_id'} eq $_} @{INTERACTION_RXALERT->{'0'}}) && (!grep {$rtrigger->{'severity_id'} eq $_} @{INTERACTION_RXALERT->{$rxalert}});
        $inter_xref{ $rtrigger->{'drug_id_1'} }->{ $rtrigger->{'drug_id_2'} }->{ $rtrigger->{'severity_id'} } = $rtrigger;
      }
    }
  
  
    # Find parent drugs that are current/ordered where the child component
    # interaction is flagged, but the parent is not. Create a parent entry that
    # contains the needed info.
    foreach my $dnum1 (keys %inter_xref) {
      foreach my $dnum2 (keys %{ $inter_xref{$dnum1} }) {
        foreach my $sev (keys %{ $inter_xref{$dnum1}->{$dnum2} }) {
  
          # Create entries for the parents
          foreach my $parent (@{ $parent{$dnum1} }) {
            my %info = %{ $inter_xref{$dnum1}->{$dnum2}->{$sev} };
            $info{'drug_id_1'} = $parent;
            $inter_xref{$parent}->{$dnum2}->{$sev} = \%info;
          }
          foreach my $parent (@{ $parent{$dnum2} }) {
            my %info = %{ $inter_xref{$dnum1}->{$dnum2}->{$sev} };
            $info{'drug_id_2'} = $parent;
            $inter_xref{$dnum1}->{$parent}->{$sev} = \%info;
          }
        }
      }
    }
  
    foreach my $dnum1 (keys %inter_xref) {
      foreach my $dnum2 (keys %{ $inter_xref{$dnum1} }) {
        next if $dnum1 eq $dnum2;
        foreach my $sev (keys %{ $inter_xref{$dnum1}->{$dnum2} }) {
          my $rtrigger = $inter_xref{$dnum1}->{$dnum2}->{$sev};
          $rtrigger->{'dname1'} = $dnum2name{$dnum1} || $args->{'checklist_changed_drugs'}->{$dnum1};
          $rtrigger->{'dnum2'}  = $dnum2;
          $rtrigger->{'dname2'} = $dnum2name{$dnum2} || $args->{'checklist_changed_drugs'}->{$dnum2};
          $rtrigger->{'sevtxt'} = SEVERITY_TEXT->[$sev];
  
          # Store the information for interactions with current/ordered drugs
          if (exists $dnum2name{$dnum2}) {
  
            # The parent drug is already flagged.  The drug is flagged, but
            # multi-component drugs need to show which component(s) interact
            next if exists $inter_xref{$dnum1}->{ $dnum2name{$dnum2} }->{$sev};
  
            if ($component{$dnum2}) {
              # Check the components of a multi component drug for interactions
              my @components;
              foreach my $comp (keys %{ $component{$dnum2} }) {
                push @components, $component{$dnum2}->{$comp}
                  if exists $inter_xref{$dnum1}->{$comp}->{$sev};
              }
  
              $rtrigger->{'dname2'} = $dnum2name{$dnum2} . ' ' . join('', map { "[$_]" } @components) if @components;
            }
  
            push @{ $RTRIGGER_CHG{$dnum1} }, $rtrigger;
          }
  
          # Store the information for Combo medications (custom IV bags, etc.)
          if (exists $args->{'checklist'}->{$dnum2}) {
            push @{ $OTRIGGER_CHG{$dnum1} }, $rtrigger;
          }
        }
      }
    }    
  }
  
  return {
    'allergy_info' => \@allergy_info,
    'ft_allergy_info' => \@ft_allergy_info,
    'curr_meds_info' => \@curr_meds_info,
    'ft_curr_meds_info' => \@ft_curr_meds_info,
    'med_svc_info' => $self->{'data'}->{'med_svc_info'},
    'dnum2name' => \%dnum2name,
    'dname2num' => \%dname2num,
    'allergies' => \%ALGREACT,
    'allergies_req' => \%ALGREACT_REQ,
    'allergies_chg' => \%ALGREACT_CHG,
    'interactions' => \%RTRIGGER,
    'interactions_req' => \%RTRIGGER_REQ,
    'interactions_chg' => \%RTRIGGER_CHG,
    'combo_interactions' => \%OTRIGGER,
    'combo_interactions_req' => \%OTRIGGER_REQ,
    'combo_interactions_chg' => \%OTRIGGER_CHG,
  };
}

## Method: drug_areas_used
##   Executed directly so that an IBEX::DrugDB object is not required
##
## Purpose: Determine which Vendor supplied databases are loaded on the server
##
## Parameters: none
##
## Returns: an array of the available Vendor supplied databases
##
## Determine if drug entries or Quick List entries have been done for the site in;
##  1) Known Allergies
##  2) Current Medications
##  3) Medication Services
##  4) Prescriptions
my @drug_query = (
  [ 'Drug Categories',        'idx',         q{type='BC' and misc = 'F'} ],
  [ 'Known Allergies',        'alg',         q{type='A' and drug <> 'ft'} ],
  [ 'Current Medications',    'alg',         q{type='M' AND drug NOT IN ( 'ft', 'ftm' )} ],
  [ 'Medication Services',    'med_details', q{losecs > 0} ],
  [ 'Prescriptions',          'rx',          q{status='A'} ],
  [ 'Formulary',              'frm',         q{multum > 0} ],
  [ 'Groups',                 'grp',         q{type='M'} ],
  [ 'DDS Routes',             'idx',         q{type='AC' and misc4 > ''} ],
  [ 'Known Allergies QL',     'rxl',         q{type='A' and dnum > ''} ],
  [ 'Current Medications QL', 'rxl',         q{type='C'} ],
  [ 'Medication Services QL', 'rxl',         q{type='M' and ndc <> 'ft'} ],
  [ 'Prescriptions QL',       'rxl',         q{type='P' and ndc > ''} ],
);
sub drug_areas_used {
  my $site = shift;
  return unless $site;
  # If patient/user data contains data codes other than the Vendor Drug Category info in the idx table
  # the Vendor database selection cannot be changed
  my @drug_area;
  require IBEX::DB;
  my $db = IBEX::DB->allocate();
  for my $sel ( @drug_query ) {
    my ( $area, $table, $where ) = @{$sel};
    my $sql = "SELECT TOP 1 site from $table WHERE site=$site AND $where";
    my $info = $db->select_row( $sql );
    if ( $info->{'site'} ) {
      push @drug_area, $area;
    }
  }
  return @drug_area;
}


## Method: check_obsoletes
##
## Purpose:
##   Define whether a drug should be checked for being obsolete
##
## Parameters:
##   none
##
## Returns:
##   1 = true
sub check_obsoletes {
  return 1;
}


## Method: drc_available
##
## Purpose:
##   Define whether Dose Range Checking is available
##
## Parameters:
##   none
##
## Returns:
##   1 = true
sub drc_available {
  return 1;
}

## Method: get_basic_info
##
## Purpose: Get the basic, internal information about the drug database
##
## Parameters: 0 (optional) - the IBEX::OrgOptions constant for the drug database
##
## Returns: A hash with the following set:
##   class
##   db
##   code
##   name
sub get_basic_info {
  my $setting;
  if (ref $_[0]) {
    my $self = shift;
    $setting = $self->{'vendor'};
  }
  else {
    $setting = shift;
  }

  return $db_info{$setting};
}


## Method: get_database_info
##
## Purpose: Get the basic information about the drug database
##
## Parameters: None
##
## Returns: A hash with the following set:
##            change_date (ibex number format)
##            data_version
##            date_loaded (SQL date format)
##            domain_name
##            vendor
sub get_database_info {
  my $self = shift;
  return {} unless $self->{'db'};
  return $self->{'db'}->select_row('select vendor, CONVERT(INT,data_version) as data_version, CONVERT(varchar,change_date,112) as change_date, domain_name, date_loaded from ' . $self->database_name() . '..database_info');
}

## Method: get_allergies_and_intolerances
##
## Purpose: Get drug info when in an allergy class
##
## Parameters: list of allergy classes
##
## Returns: list of hashes containing drug info
sub get_allergies_and_intolerances {
  my $self = shift;
  my $class = shift;
  my $cat = shift;
  my $drug = shift;

  my @components;
  for my $res (	@{ $self->get_component_info ( $drug ) } ) {
	  next if $res->{'croot'} eq 'Y';
	  push @components, $res->{'drug'};
	}

  my @classes = $class ? ( $class ) : ();
  push @classes, $self->get_allergy_class_by_drug( $drug ) if $drug;
  my @allergy_drug_ids;
	for my $res ( $self->get_allergies( \@classes, {} ) ) {
		push @allergy_drug_ids, $res->{'drug'};
	}

  my @drugs;
	if ( @allergy_drug_ids ) {
		for my $res ( $self->get_allergy_brand_by_drug_id( @allergy_drug_ids ) ) {
      $res->{'type'} = 'A';
      push @drugs, $res;
		}
	}
  for my $res ( $self->get_allergy_intolerances( [ $drug, @components ], [] ) ) {
    $res->{'type'} = 'I';
    push @drugs, $res;
  }

  return \@components, \@drugs;
}



## Method: get_barcode_drug_search_api
##
## Purpose: Return an empty string to allow the searcher to use the default 'pcng' call format]
##
## Parameters:
##
## Returns:
sub get_barcode_drug_search_api {
  return '';
}


## Method: get_base_ndc
##
## Purpose: return the base ndc when there is no transladion from a med id
##
## Parameters:
##
## Returns:
sub get_base_ndc {
  return $_[1];
}

##
## Purpose: Get the basic information about the drug database
##
## Parameters: None
##
## Returns: A hash with the following set:
##            change_date (ibex number format)
##            data_version
##            date_loaded (SQL date format)
##            domain_name
##            vendor
sub get_drug_info_by_rxcui {
  my $self = shift;
  my $rxcui = shift;
  my $name = shift;

  my $drug_db_name = $self->database_name();

  my $sql = "
  with filter_map (rxcui,rxn_description,drug_id,tty) as
    ( SELECT rxn_map.rxcui,rxn_description, drug_id,rxn_map.tty
      FROM  $drug_db_name..rxn_map
      GROUP BY rxn_map.rxcui,rxn_description, drug_id,rxn_map.tty
    )
    SELECT
      filter_map.rxcui,
      filter_map.rxn_description,
      code_type,
      filter_map.drug_id
    FROM filter_map
    LEFT JOIN  $drug_db_name..rxn_xref ON rxn_xref.tty = filter_map.tty
    WHERE filter_map.rxcui=?";

  my @drug_info;

  my @info = $self->{'db'}->select_rows($sql, $rxcui);
  for my $rxn_info ( @info ) {
    if ( $rxn_info->{'code_type'} eq 'form_id' ) {
			my $rxn_ndc = $self->get_ndc_by_rxcui_and_name($rxcui, $name);
			if ( $rxn_ndc ) {
				foreach ( @{ $self->get_drug_info_by_ndc([$rxn_ndc]) } ) {
          $_->{'rxcui_name'} = $rxn_info->{'rxn_description'};
          $_->{'rxcui'} = $rxn_info->{'rxcui'};
				  push @drug_info, $_;
				}
			}
			else {
				for ( @{ $self->get_drug_info_by_formulation_id( $rxn_info->{'drug_id'} ) } ) {
					$_->{'alg_name'} = $_->{'name'};
          $_->{'rxcui_name'} = $rxn_info->{'rxn_description'};
					$_->{'rxcui'} = $rxn_info->{'rxcui'};
				  push @drug_info, $_;
				}
			}
    }
		elsif ( $rxn_info->{'code_type'} eq 'alg_drug_id' ) {
      for ( $self->get_allergy_name_by_id( 'drug', $rxn_info->{'drug_id'} ) ) {
				push @drug_info, {
				  'alg_name' => $_,
					'alg_drug_id' => $rxn_info->{'drug_id'},
					'rxcui_name' => $rxn_info->{'rxn_description'},
					'rxcui' => $rxn_info->{'rxcui'},
				};
      }
		}
  }
  return \@drug_info;
}

## Method: get_search_url
##
## Purpose: Get the basic information about the drug database
##
## Parameters: None
##
## Returns: the PulseCheck 'pcng' base url - can be overridden by the method in any drug db package.
sub get_search_url {
  return '/pcng/api/drugs';
}


## Method: get_info_from_alg_by_ndc
##
## Purpose: Get the 'num' for a patients unconfirmed entry ub the 'alg' table based on an NDC.
##          It is a match for any ndc in the alg table that is associated with the base_ndc
##          selected from a Quick List or a Search
##
## Parameters: 0 - entry 'type'
##             1 - site # for the patinet
##             2 - patients ibex number
##             3 - NDC for the Quick List or search/selected drug.
##
## Returns: The 'num' for an existing entry in the 'alg' table
sub get_info_from_alg_by_ndc {
  my ( $self, $type, $site, $ibex, @ndc_list) = @_;
  my @rows;

  my $sql = '
    SELECT num, alg.ndc, actionstatus, form_id, dose, unit, route, sched
    FROM ibex..alg
    LEFT JOIN fdb_ndc_info fni1 ON fni1.ndc = alg.ndc
    LEFT JOIN fdb_ndc_info fni2 ON fni2.base_ndc = fni1.base_ndc
    WHERE type=? AND site=? AND ibex=? AND fni2.ndc IN (' . join(',', (('?') x @ndc_list)) . ')';
  while ( my $res = $self->{'db'}->select_rows( $sql, $type, $site, $ibex, @ndc_list ) ) {
    push @rows, $res;
  }
  return @rows;
}


## Method: get_rx_norm_description
##
## Purpose: Get the description that RxNorm has for the drug
##
## Parameters: 0 - the rxcui for the drug
##             1 - the drug's id
##
## Returns: a string of the drug description
sub get_rx_norm_description {
  my $self = shift;
  my $rxcui = shift;
  my $drug_id = shift;

  my $db_name = $self->database_name();

  return $self->{'db'}->select_row("SELECT rxn_description FROM $db_name..rxn_map WHERE rxcui=? AND drug_id=?", $rxcui, $drug_id)->{'rxn_description'};
}

sub insert_quick_list_data {
  my $self = shift;
  my $data = shift;

  my %qcpr_info;
	my @check_fields = ( 'type', 'site', 'usr', 'brand' );
  if ( $data->{'type'} eq 'A' ) {
		push @check_fields, 'cat', 'class', 'dnum', 'reaction', 'severity', 'source';
  }
  elsif ( $data->{'type'} eq 'C' ) {
		push @check_fields, 'cat', 'class', 'ndc', 'dnum', 'qty', 'route', 'schedule';
  }
  elsif ( $data->{'type'} eq 'M' ) {
		push @check_fields, 'ndc', 'dnum', 'qty', 'route', 'schedule';
    if ( $data->{'product_id'} || $data->{'procedure_id'} ) {
      $qcpr_info{'product_id'} = $data->{'product_id'};
      $qcpr_info{'procedure_id'} = $data->{'procedure_id'};
    }
		delete $data->{'product_id'};
		delete $data->{'procedure_id'};
  }
  elsif ( $data->{'type'} eq 'P' ) {
		push @check_fields, 'ndc', 'qty', 'unit', 'dispense', 'dispense_unit', 'schedule';

  }

	my $sql = 'SELECT num FROM ibex..rx WHERE ' . join ( ',', @check_fields ) . ') VALUES(' . join( ',', map { $data->{$_} } @check_fields ) . ')';
	return if ( $self->{'db'}->select_row( $sql ) )->{'num'};

  my $sql = 'INSERT INTO rxl(' . join ( ',', keys %{$data} ) . ') VALUES(' . join( ',', (('?') x keys %{$data}) ) . ')';
  if ( $self->{'db'}->execute( $sql, values %{$data} ) ) {
    if ( keys %qcpr_info ) {
      my $rxl_num = $self->{'db'}->select_row('SELECT @@IDENTITY AS rxl_num')->{'rxl_num'};
      $sql = 'INSERT INTO rxl_qcpr (rxl_num,' . join ( ',', keys %qcpr_info ) . ') VALUES(?,' . join( ',', (('?') x keys %qcpr_info) ) . ')';
      $self->{'db'}->execute( $sql, $rxl_num, (values %qcpr_info) )
    }
  }
  my $err = $self->{'db'}->error();
  if ($err->num() > 0) {
  my $org = $self->{'org'}->get_all_fields();
    IBEX::Utils::dtfl($sql . ' ' . (join ',', map { "'$_'" } values %{$data}), $err->text(), $org->{'root'}, $org->{'site'});
    IBEX::Utils::wlr('F');
  }
}

sub load_quick_list_data {
  my $self = shift;
  my $site = shift;
  my $ibex = shift;
  my $user = shift;
  my $type = shift;
  my $cat = shift;
  my $top = shift;

  my $rxcs = $self->{'org'}->get_all_fields();
  my ($sql_formulary, $exact);
  if ( $type eq 'P' ) {
    if ( $rxcs->{'rxexactmatch'} eq 'Y' ) {
      $exact = '> 2';
    }
    else {
      $exact = '> 0';
    }

    if ($rxcs->{'rxinpat'} eq 'Y' && $rxcs->{'rxoutpat'} eq 'Y' && $rxcs->{'rxpyxis'}  eq 'Y') {
      $sql_formulary = " AND (formulary_match.inpat $exact OR formulary_match.outpat $exact OR formulary_match.pyxis $exact)";
    }
    elsif ($rxcs->{'rxinpat'} eq 'Y' && $rxcs->{'rxoutpat'} eq 'Y') {
      $sql_formulary = " AND (formulary_match.inpat $exact OR formulary_match.outpat $exact)";
    }
    elsif ($rxcs->{'rxinpat'} eq 'Y' && $rxcs->{'rxpyxis'} eq 'Y') {
      $sql_formulary = " AND (formulary_match.inpat $exact OR formulary_match.pyxis $exact)";
    }
    elsif ($rxcs->{'rxoutpat'} eq 'Y' && $rxcs->{'rxpyxis'} eq 'Y') {
      $sql_formulary = " AND (formulary_match.outpat $exact OR formulary_match.pyxis $exact)";
    }
    elsif ($rxcs->{'rxinpat'} eq 'Y') {
      $sql_formulary = " AND formulary_match.inpat $exact";
    }
    elsif ($rxcs->{'rxoutpat'} eq 'Y') {
      $sql_formulary = " AND formulary_match.outpat $exact";
    }
    elsif ($rxcs->{'rxpyxis'} eq 'Y') {
      $sql_formulary = " AND formulary_match.pyxis $exact";
    }
    elsif ($rxcs->{'rxexactmatch'} eq 'Y' && $rxcs->{'rxinpat'} eq 'N' && $rxcs->{'rxoutpat'} eq 'N' && $rxcs->{'rxpyxis'} eq 'N') {
      $sql_formulary = " AND (formulary_match.inpat $exact OR formulary_match.outpat $exact OR formulary_match.pyxis $exact)";
    }
  }
  else {
    if ( $rxcs->{'medexactmatch'} eq 'Y' ) {
      $exact = '> 2';
    }
    else {
      $exact = '> 0';
    }

    if ($rxcs->{'medinpat'} eq 'Y' && $rxcs->{'medoutpat'} eq 'Y' && $rxcs->{'medpyxis'}  eq 'Y') {
      $sql_formulary = " AND (formulary_match.inpat $exact OR formulary_match.outpat $exact OR formulary_match.pyxis $exact)";
    }
    elsif ($rxcs->{'medinpat'} eq 'Y' && $rxcs->{'medoutpat'} eq 'Y') {
      $sql_formulary = " AND (formulary_match.inpat $exact OR formulary_match.outpat $exact)";
    }
    elsif ($rxcs->{'medinpat'} eq 'Y' && $rxcs->{'medpyxis'} eq 'Y') {
      $sql_formulary = " AND (formulary_match.inpat $exact OR formulary_match.pyxis $exact)";
    }
    elsif ($rxcs->{'medoutpat'} eq 'Y' && $rxcs->{'medpyxis'} eq 'Y') {
      $sql_formulary = " AND (formulary_match.outpat $exact OR formulary_match.pyxis $exact)";
    }
    elsif ($rxcs->{'medinpat'} eq 'Y') {
      $sql_formulary = " AND formulary_match.inpat $exact";
    }
    elsif ($rxcs->{'medoutpat'} eq 'Y') {
      $sql_formulary = " AND formulary_match.outpat $exact";
    }
    elsif ($rxcs->{'medpyxis'} eq 'Y') {
      $sql_formulary = " AND formulary_match.pyxis $exact";
    }
    elsif ($rxcs->{'medexactmatch'} eq 'Y' && $rxcs->{'medinpat'}  eq 'N' && $rxcs->{'medoutpat'} eq 'N' && $rxcs->{'medpyxis'}  eq 'N') {
      $sql_formulary = " AND (formulary_match.inpat $exact OR formulary_match.outpat $exact OR formulary_match.pyxis $exact)";
    }
  }

  # gather all the 'rxl' entries to be displayed
  my $cat_clause = $cat ? "AND rxl.listcat = '$cat'" : '';
  my %ndc_sel;
  my $formulary_match;
  if ($sql_formulary) {
    $formulary_match = 'formulary_match,';
    $sql_formulary .= ' AND rxl.ndc = formulary_match.ndc AND formulary_match.site = ' . $rxcs->{'frmcs'};
  }

  $top = "TOP $top" if $top;

  my $ql_data = $self->_get_filtered_quick_list_data($top, $formulary_match, $cat_clause, $type, $sql_formulary, $user);

  return $self->_get_extra_quick_list_data ($ibex, $user, $rxcs->{'frmcs'}, $ql_data);
}

sub load_quick_list_entry {
  my $self = shift;
  my $site = shift;
  my $ibex = shift;
  my $user = shift;
  my $num = shift;

  my $order = $self->{'db'}->select_row( '
    SELECT * FROM rxl
    LEFT JOIN rxl_qcpr ON rxl_qcpr.rxl_num = rxl.num
    WHERE num=? AND usr=? AND site=?',
    $num, $user, $site
  );
  die "Quick List entry $num for user $user was not found." unless $order->{'ndc'};

  return $self->_get_extra_quick_list_data ($ibex, $user, $site, [ $order ], 'component')->[0]->{'med'};
}

my %obsolete_info;
sub load_quick_list_obsolete_info {
  my $self = shift;
  my $RXL = shift;

  my $ndc = $RXL->{'ndc'};
  unless(exists $obsolete_info{$ndc}) {
    require IBEX::Medication;
    require IBEX::Medication::Component;

    my $comp = IBEX::Medication::Component->new_from_packaging_id($self->{'db'}, undef, $ndc, $self->{'org'});

    my ($obsolete, $cant_order, undef) = IBEX::Medication->new($self->{'db'}, 0, $self->{'org'})->get_drug_obsolete($ndc, $RXL, $comp);
    $obsolete_info{$ndc} = ($obsolete || $cant_order);
  }

  return $obsolete_info{$ndc};
}

## Method: set_current_meds
##
## Purpose: Set the list of Medication Services for the patient
##
## Parameters: 0 - hash with at least the following entries:
##               ibex - patient ibex number
##               site - patient site
##               target - constant used to see if we need only the given meds
##             1 - a hash ref for getting the med name from the form id
##             2 - a hash ref for getting the med form id from the name
##
## Returns: An array ref with the following med attributes set
##            name
##            dosage
##            unit
##            route
##            given
##            components (with its own list of values set)
##              name
##              dnum
##              dose
##              unit
sub set_current_meds {
  my $self = shift;
  my $args = shift;
  my $dnum2name = shift;
  my $dname2num = shift;

  my @med_svc_info;

  require IBEX::Patient::Meds::MedSvc;
  my $meds = IBEX::Patient::Meds::MedSvc->new($self->{'db'}, $args->{'ibex'}, $args->{'site'}, 1);

  require IBEX::AlgMed;
  foreach my $sel ($meds->get_orders()) {
    next if ($sel->is_deleted() || $sel->is_cancelled());

    # Only display medications that are given
    next if $args->{'target'} eq IBEX::AlgMed::ALLERGIES_MEDICATIONS_GIVEN() && !$sel->is_given();

    my (%info, @component);
    if ($sel->is_freetext()) {
      $info{'name'} = $sel->get_name();
    } elsif ($sel->is_combo()) {
      @component = $sel->get_components();
      $info{'name'} = $sel->get_name();
    } else {
      @component = $sel->get_components();
      $info{'name'} =
        ($args->{'print'}) ? $component[0]->get_full_name() :
                           $component[0]->get_brand_name();
    }

    my $temp_dosage = $sel->get_dose();
    $temp_dosage = '*' if $temp_dosage !~ /\S/;
    $info{'dosage'} = $temp_dosage;
    $info{'unit'}   = $sel->get_unit_description();
    $info{'route'}  = $sel->get_route_description();
    $info{'type'}   = $sel->get_type();

    if ($sel->is_given()) {
      $info{'given'} = IBEX::Time::date2str($sel->{'give_date'});
    }

    foreach my $component (@component) {
      my $name      = $component->get_name();
      my $dnum      = $component->get_active_id();
      my $temp_dose = $component->get_entered_dose();
      $temp_dose = '*' if $temp_dose !~ /\S/;
      push @{ $info{'components'} }, {
					'type' => $component->get_type(),
          'name' => $name,
          'dnum' => $dnum,
          'dose' => $temp_dose,
          'unit' => $component->get_entered_unit_description(),
        };
      $dnum2name->{$dnum} = $name;
      $dname2num->{$name} = $dnum
    }
    push @med_svc_info, \%info;
  }

  return $self->{'data'}->{'med_svc_info'} = \@med_svc_info;
}

## Method: set_rxcui
##
## Purpose: Set the rxcui for a given drug
##
## Parameters: 0 - a hash ref with the search Parameters:
##             ndc - the drug's ndc
##             form_id - the drug's formulation id
##             drug - the drug's allergy drug id
##             parent_id - the drug's parent's allergy drug id
##
## Returns: an rxcui
##
## Note: $args->{'rxcui'} is also set
sub set_rxcui {
  my $self = shift;
  my $args = shift;

  my $db_name = $self->database_name();

  my ( $rxcui, $parent_rxcui );
  my $default_sql = '
    SELECT TOP 1 rxcui
    FROM ' . $db_name . '..rxn_map
    left join ' . $db_name . '..rxn_xref on rxn_map.tty = rxn_xref.tty
    where drug_id=? and code_type=?';
  if ($args->{'ndc'}) {
    my $sql = 'SELECT rxcui FROM ' . $db_name . '..rxn_ndc_rxcui WHERE ndc=?';
    $args->{'rxcui'} = $self->{'db'}->select_row($sql, $args->{'ndc'})->{'rxcui'};
  }
  elsif ($args->{'form_id'}) {
    $args->{'rxcui'} = $self->{'db'}->select_row($default_sql, $args->{'form_id'}, 'form_id')->{'rxcui'};
  }
  else {
    if ($args->{'alg_drug_id'}) {
      $args->{'rxcui'} = $self->{'db'}->select_row($default_sql, $args->{'alg_drug_id'}, 'alg_drug_id')->{'rxcui'};
    }
    if ($args->{'parent_id'}) {
      $args->{'parent_rxcui'} = $self->{'db'}->select_row($default_sql, $args->{'parent_id'}, 'alg_drug_id')->{'rxcui'};
    }
  }
}

# Method:  _drugd_checklist
#
# Purpose: Allergy reaction lookup
#
# Params:  0: hash reference where the allergy/reaction info will be stored
#          1: drug clasification to check
#          2: drug category to check
#          3: drug id to use to identify a class to check
#          4: database handle (optional - will allocate/close a local
#             one if not supplied)
#          5: hash reference of drugs to check
#
# Returns: None
sub _drugd_checklist {
  my $self = shift;
  my ($rALGREACT, $class, $cat, $drug, $db, $checklist) = @_;

  # When a checklist of orderable drugs from meds/combo meds that will be
  # displayed from a search, quick list or group, use the IN clause to limit
  # the output of the Sql queries to only those drugs in the checklist.
  # This should provide a performance improvement, particularly for FDB
  # when the list that would be returned contains a huge number of drug
  # ids/names that are not needed for generating the allergy display.
  if ($do_checklist) {
    $do_checklist = 0;
    if ( keys %{$checklist} ) {
      # Filter out free text entries that do not contain drug IDs.
      @drug_checklist = ( grep { $_ } keys %{$checklist} );
      return unless @drug_checklist;

      # Get the components of multi-component medications and add them to the
      # list. This is needed to assure getting the components for checking
      # against class/cat selections.
      for my $info ( @{ $self->get_component_info( @drug_checklist ) } ) {
        $checklist_drugs{ $info->{'cdrug'} }->{ $info->{'drug'} } = $info->{'name'};
      }
    }
  }

  my @class;
  # If a 'drug' or 'cat' is passed in; Multum will have one class, 'fdb' can be 1 or more classes.
  # If there is no 'drug', a 'class' or 'cat' must exist.
  if ($drug) {
    unless (exists $drug_class{$drug}) {
      $drug_class{$drug} = [];
      push @{ $drug_class{$drug} }, $self->get_allergy_class_by_drug($drug);
    }
    push @class, @{ $drug_class{$drug} };
  }
  elsif ($cat) {
    unless (exists $cat_class{$cat}) {
      $cat_class{$cat} = [];
      push @{ $cat_class{$cat} }, $self->get_allergy_class_by_category($cat);
    }
    push @class, @{ $cat_class{$cat} };
  }
  else {
    push @class, $class;
  }

  # Gather all the allergy info for any of the classes
  if (@class) {
    my @get_classes = grep { !exists($class_info{$_}) } @class; # only get classes that haven't already been retreived
    if (@get_classes) {
      for my $info ($self->get_allergies(\@get_classes, \%checklist_drugs)) {
        push @{ $class_info{ $info->{'class'} } }, $info;
      }
    }

    foreach my $class (@class) {
      next unless exists $class_info{$class};
      foreach my $info (@{ $class_info{$class} }) {
        $rALGREACT->{ $info->{'drug'} } = $info->{'name'};
      }
    }
  }

  # Marks the components of the Known Allergy drug entry as an Allergy
  # If we ever start displaying the text to identify Potential Intolerance,
  # the information will be stored in a new hash for intolerances when
  # the info is not already in the alergy reaction hash
  my %components;
  if ($drug) {
    unless ( exists $mult_info{$drug} ) {
      for my $info ( @{ $self->get_component_info( $drug ) } ) {
        push @{ $mult_info{ $info->{'drug'} } }, $info;
      }
    }
    foreach (@{ $mult_info{$drug} }) {
      $components{ $_->{'cdrug'} }++;
    }
  }
  # Gather drugs based on intolerance to the current drug
  if (%components) {
    my @comp_list = grep { !exists($component_info{$_}) } keys %components;
    if (@comp_list) {
      for my $info ($self->get_allergy_intolerances(\@comp_list, \@drug_checklist)) {
        push @{ $component_info{ $info->{'cdrug'} } }, $info;
      }
    }
    foreach (keys %components) {
      next unless exists $component_info{$_};
      foreach (@{ $component_info{$_} }) {
        $rALGREACT->{ $_->{'drug'} } = $_->{'brand'};
      }
    }
  }

  return;
}

sub _formulary_filters {
  my $self = shift;
  my $formulary = shift;

  my $sql;
  my @filters;
  for ( 'inpat', 'outpat', 'pyxis' ) {
    if ($self->{'org'}->get_field($formulary.$_) eq 'Y') {
      push @filters, $_;
    }
  }
  if ( $self->{'org'}->get_field($formulary.'exactmatch') eq 'Y' && ! @filters ) {
    @filters = ( 'inpat', 'outpat', 'pyxis' );
  }
  if ( @filters ) {
    $sql = '
      ( ' . join ( ' OR ', map { "frm.$_='Y'" } @filters ) . ' )';
  }
  return $sql;
}

## Method: _get_extra_quick_list_data
##
## Purpose:
##
## Parameters:
##
## Returns:
my %rxl_obj_map = (
  'ndc'      => 'ndc',
  'strength' => 'dose',
  'unit'     => 'unit',
  'route'    => 'route',
  'notes'    => 'med_notes',
  'schedule' => 'schedule',
  'repeat'   => 'med_repeat'
);

sub _get_extra_quick_list_data {
  my $self = shift;
  my $ibex = shift;
  my $user = shift;
  my $site = shift;;
  my $ql_data = shift;
  my $comp_type = shift;

	# first get the component info definitions for the drugs in one pass
	my %component_info;

  my %component_ids;
  foreach my $rxl ( @{$ql_data} ) {
	  my $ndc = $rxl->{'ndc'};
	  next unless $ndc =~ /^\d+$/;
	  $component_ids{$ndc} = 1;
	}

  if ( $comp_type eq 'component' ) {
    require IBEX::Medication::Component;
    for my $ndc ( keys %component_ids ) {
      $component_info{$ndc} = IBEX::Medication::Component->new_from_packaging_id($self->{'db'}, undef, $ndc, $self->{'org'});
    }
  }
  else {
    foreach ( @{ $self->get_drug_info_by_ndc([ keys %component_ids ]) } ) {
      $component_info{$_->{'ndc'}} = $_;
    }
	}

  require IBEX::Medication;
	# process each quick list entry using the data
  foreach my $rxl ( @{$ql_data} ) {
    my $med = IBEX::Medication->new( $self->{'db'}, $user, $site );
    $med->{'ibex'} = $ibex;
    $rxl->{'med'}   = $med;
    $rxl->{'brand'}    =~ s/\s+$//;
    $rxl->{'strength'} =~ s/\s+$//;
    $rxl->{'route'}    =~ s/\s+$//;
    my $ndc      = $rxl->{'ndc'};
    my $strength = '&nbsp;';

    foreach my $afld ( keys %{ $rxl } ) {
      $med->{ $rxl_obj_map{ $afld } } = $rxl->{ $afld };
    }

    if ( $component_info{$ndc} ) {
		  my $clone = $component_info{$ndc};
      require IBEX::Medication::Component;
      my $comp = IBEX::Medication::Component->new( $med->{'db'}, undef, $self->{'org'} );
      $comp->{$_} = $clone->{$_} foreach keys %{ $clone };
      $comp->set_product_code($rxl->{'product_id'});
      $comp->set_procedure_code($rxl->{'procedure_id'});

      $med->add_component( $comp );
			if ( $self->check_obsoletes() ) {
				my($obsolete, $cant_order);
				($obsolete, $cant_order, $strength) = $med->get_drug_obsolete($ndc, $rxl, $comp);

				if ($obsolete || $cant_order) {
					$rxl->{'obsolete'} = $obsolete;
					$rxl->{'cant_order'} = $cant_order;
				}
				else {
					if ( $comp->{'match'} ) {
						$rxl->{'med'}->{'match'} = $comp->{'match'};
					}
				}
			}
    }
    $rxl->{'full_name'} = $med->get_full_name() if $rxl->{'dnum'};
  }
  return $ql_data;
}

1;
