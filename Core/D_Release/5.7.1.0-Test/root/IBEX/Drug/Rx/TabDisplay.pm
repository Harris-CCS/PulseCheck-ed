use strict;

### Checkout #3 ########
## Package: IBEX::Drug::Rx::TabDisplay
##
## Purpose: Display the content of tabs on the Rx page
##
## Methods: new
##          assemble_name
##          availability_info
##          drug_row_info
##          get_display
##          get_drug_display
##          get_ndcs
##          get_quick_list_adder
##          get_tab_id
##          get_tabs
##          _build_display
##          _build_drug_display
##          _build_formulary
##          _build_med_rows_display
##          _build_nonmed_rows_display
##          _build_refills_option
##          _get_erx_failure_drugs
##          _get_erx_icon
##          _get_ndc_med
##          _get_nonmed_quick_list_drugs
##          _get_quick_list_drugs
##          _get_recall_drugs
##          _get_search_drugs
##          _init
##          _process_quick_list_tab
##
## Tests:
package IBEX::Drug::Rx::TabDisplay;

use feature qw(state switch);

use IBEX::AlgMed;
use IBEX::AlgMed;
use IBEX::DataItems;
use IBEX::Drug::Display;
use IBEX::Drug::Order;
use IBEX::Drug::QuickListTab;
use IBEX::DrugDB;
use IBEX::DurationOverride::Actions;
use IBEX::Escape;
use IBEX::Formulary;
use IBEX::Indication::Actions;
use IBEX::OrgOptions;
use IBEX::RenderObject::Element;

use constant {
  TYPE_QUICK_LIST => 1,
  TYPE_SEARCH => 2,
  TYPE_RECALL => 3,
  TYPE_ERX_FAILURE => 4,
  TYPE_ERX_CHANGE => 5,
  TYPE_NON_MED => 6,
  TYPE_NDC => 7,
  TYPE_ERX_CHANGE_SEARCH => 8,
  COLSPAN => 9,
  TYPE_ERX_REFILL => 10,
  TYPE_ERX_REFILL_SEARCH => 11,
  

  NONMED_LABEL      => 'Non-medication',
  NOTES_LABEL       => 'Notes',
  PER_DOSE_LABEL    => 'per dose',
  QTY_LABEL         => 'Qty',
  DOSAGE_WARNING_LABEL => 'Dosing Information/Interactions/Warnings/Side Effects',
  TOTAL_LABEL       => 'total',

  PRESCRIPTION => 'P',
};

use constant PARAMS => [
  'allergy_overrides',
  'db',
  'erx_failures',
  'erx_changes',
  'erx_refills',
  'medication_overrides',
  'mp',
  'ndc',
  'patient',
  'recall_ibex',
  'search',
  'has_erx',
  'can_erx',
  'has_epcs',
  'can_epcs',
  'erx_only',
  'tab_id',
  'row_id',
  'type',
  'user',
];

## Method: new
##
## Purpose:
##
## Parameters:
##
## Returns:
sub new {
  my $class = shift;
  my $params = shift;

  my $self = bless {
    'ndcs' => {},
    'quick_list_tabs' => []
  }, $class;
  $self->_init($params);

  die 'type is required' unless $self->{'type'};
  return $self;
}

## Method: assemble_name
##
## Purpose: Create the string to display the name of the prescription
##
## Parameters: 0 - a hash reference of drug information
##
## Returns: A string of the name of the drug
sub assemble_name {
  my $drug_info = shift;

  $drug_info->{'brand'}    =~ s/\s+$//;
  $drug_info->{'doseform'} =~ s/\s+$//;
  $drug_info->{'strength'} =~ s/\s+$//;
  $drug_info->{'route'}    =~ s/\s+$//;

  my $name;
  if ($drug_info->{'brand'} eq NONMED_LABEL) {
    $name = join(' : ', @{$drug_info}{'brand', 'qty', 'unit', 'schedule'});
  } else {
    $name = join(' : ', @{$drug_info}{'brand', 'doseform', 'strength', 'route'});
  }

  # Remove extra instance(s) of ' : ' at the end of the name. Do not just remove
  # them all willy-nilly, since they are delimiters that may be needed between
  # some values.
  $name =~ s/(?: : )+$//;

  return $name;
}

## Method: availability_info
##
## Purpose: Create the string for the display of the Generic and Rx/OTC info
##
## Parameters: 0 - a hash reference of drug information
##
## Returns: A string of the availability info
sub availability_info {
  my $info = shift;

  my @availability_info;
  push @availability_info, 'Generic' if $info->{'generic'} eq 'G';
  push @availability_info, ( $info->{'rx_otc'} eq 'R' ? 'Rx' : 'OTC' ) if $info->{'rx_otc'};
  return @availability_info ? ' ('. join ( ', ', @availability_info ) . ')' : '';
}

## Method: drug_row_info
##
## Purpose: Put together all of the information needed to build a row of the drug
##
## Parameters: 0 - a hash ref of data about the drug
##             1 - id for the selected drug's group
##             2 - selected drug's id
##             3 - id used for overrides
##             4 - id used to provide special java operation.
##
## Returns: a hash ref of data that can be used to display the drug in a row
sub drug_row_info {
  my ($self, $drug_data, $select_id, $drug_id, $override_id, $key) = @_;

  state $row_counter = 0;
  my $row_class = 'data_row' . ( $row_counter++ % 2 );

  my (@reactions, @reactions_req, @reactions_chg, 
      %inters, %inters_req, %inters_chg,
      @hid_list, @hid_list_req, @hid_list_chg, 
      %inter_done, %inter_done_req, %inter_done_chg);

  my $RXNAME = $drug_data->{'brand'} || $drug_data->{'name'};
  my @reaction_data;
  my @reaction_data_req;
  my @reaction_data_chg;
  
  foreach my $react (@{$self->{'drug_display'}->{'rtrigger'}->{$drug_data->{'dnum'}}}) {
    my $drug  = $react->{'dname2'};
    my $sev   = $react->{'sevtxt'};
    next if $inter_done{ $drug }->{ $sev };    # don't duplicate the interaction overrides.

    $inter_done{ $drug }->{ $sev } = 1;
    $row_class = 'drug_interaction';
    $inters{ $RXNAME } .= $drug . ", ";
    my $listvals = $react->{'int_id'} . '|' . $RXNAME . '|' . $drug;
    push @hid_list, { 'name' => 'pid', 'value' => $listvals };
    push @reaction_data, {
      'drug' => $drug,
      'reaction' => $sev . ' INTERACTION',
      'drug_id' => $react->{'dnum2'},
    };
    push @reactions, "$react->{'dnum2'}^$sev INTERACTION^$drug";
  }
  
  foreach my $react (@{$self->{'drug_display'}->{'rtrigger_req'}->{$drug_data->{'change_requested'}->[0]->{'drug_id'}}}) {
    my $drug  = $react->{'dname2'};
    my $sev   = $react->{'sevtxt'};
    next if $inter_done_req{ $drug }->{ $sev };    # don't duplicate the interaction overrides.

    $inter_done_req{ $drug }->{ $sev } = 1;
    #$row_class = 'drug_interaction';
    $inters_req{ $RXNAME } .= $drug . ", ";
    my $listvals = $react->{'int_id'} . '|' . $RXNAME . '|' . $drug;
    push @hid_list_req, { 'name' => 'pid', 'value' => $listvals };
    push @reaction_data_req, {
      'drug' => $drug,
      'reaction' => $sev . ' INTERACTION',
      'drug_id' => $react->{'dnum2'},
    };
    push @reactions_req, "$react->{'dnum2'}^$sev INTERACTION^$drug";
  }
  
  foreach my $react (@{$self->{'drug_display'}->{'rtrigger_chg'}->{$drug_data->{'dnum'}}}) {
    my $drug  = $react->{'dname2'};
    my $sev   = $react->{'sevtxt'};
    next if $inter_done_chg{ $drug }->{ $sev };    # don't duplicate the interaction overrides.

    $inter_done_chg{ $drug }->{ $sev } = 1;
    #$row_class = 'drug_interaction';
    $inters_chg{ $RXNAME } .= $drug . ", ";
    my $listvals = $react->{'int_id'} . '|' . $RXNAME . '|' . $drug;
    push @hid_list_chg, { 'name' => 'pid', 'value' => $listvals };
    push @reaction_data_chg, {
      'drug' => $drug,
      'reaction' => $sev . ' INTERACTION',
      'drug_id' => $react->{'dnum2'},
    };
    push @reactions_chg, "$react->{'dnum2'}^$sev INTERACTION^$drug";
  }

  if ( $self->{'drug_display'}->{'algreact'}->{ $drug_data->{'dnum'} } ) {
    my $allergy_drugs = join ', ', map { "'$_'" } sort { lc $a cmp lc $b } keys %{ $self->{'drug_display'}->{'algreact'}->{$drug_data->{'dnum'}} };
    push @reaction_data, {
      'drug' => $allergy_drugs,
      'reaction' => 'ALLERGY REACTION',
    };
    $row_class = 'allergy_interaction';
    $inters{$RXNAME} = $allergy_drugs . ", ";
    push @reactions, "$drug_data->{'dnum'}^ALLERGY REACTION^$allergy_drugs";
  }
  
  if (@reactions) {
    push @hid_list, {
      'name' => "inters$override_id",
      'value' => join('|', @reactions),
      'forType' => 'ord',
    };
  }
  
  if ( $self->{'drug_display'}->{'algreact_req'}->{ $drug_data->{'change_requested'}->[0]->{'drug_id'} } ) {
    my $allergy_drugs = join ', ', map { "'$_'" } sort { lc $a cmp lc $b } keys %{ $self->{'drug_display'}->{'algreact_req'}->{ $drug_data->{'change_requested'}->[0]->{'drug_id'}} };
    
    push @reaction_data_req, {
      'drug' => $allergy_drugs,
      'reaction' => 'ALLERGY REACTION',
    };
    #$row_class = 'allergy_interaction';
    $inters_req{$RXNAME} = $allergy_drugs . ", ";
    push @reactions_req, "$drug_data->{'dnum'}^ALLERGY REACTION^$allergy_drugs";
  }

  if (@reactions_req) {
    push @hid_list_req, {
      'name' => "inters_req$override_id",   #anne meme
      'value' => join('|', @reactions_req),
      'forType' => 'req',
    };
  }
  
  if ( $self->{'drug_display'}->{'algreact_chg'}->{ $drug_data->{'dnum'} } ) {
    my $allergy_drugs = join ', ', map { "'$_'" } sort { lc $a cmp lc $b } keys %{ $self->{'drug_display'}->{'algreact_chg'}->{ $drug_data->{'dnum'}} };
    
    push @reaction_data_chg, {
      'drug' => $allergy_drugs,
      'reaction' => 'ALLERGY REACTION',
    };
    #$row_class = 'allergy_interaction';
    $inters_chg{$RXNAME} = $allergy_drugs . ", ";
    push @reactions_chg, "$drug_data->{'dnum'}^ALLERGY REACTION^$allergy_drugs";
  }

  if (@reactions_chg) {
    push @hid_list_chg, {
      'name' => "inters_chg$override_id",   #anne meme
      'value' => join('|', @reactions_chg),
      'forType' => 'chg',
    };
  }
  
  unless ($self->{'formulary'}) {
    $self->_build_formulary();
  }

  my $icons = $self->{'formulary'}->get_icon_formulary($drug_data->{'ndc'}, @{$self->{'org'}}{@{IBEX::Formulary::FLAG_RX_DISP()}});

  if ($self->{'has_erx'}) {
    if ($icons =~ /\S/) {
      $icons .= '&nbsp;';
    }
    $icons .= $self->_get_erx_icon($drug_data->{'ndc'});
  }

  my %h = (
    'key'         => $key,
    'color'       => $row_class,
    'ibex'        => $self->{'ibex'},
    'name'        => $drug_data->{'name'},
    'route'    => $drug_data->{'route'},
    'drug_id'     => $drug_id . '-' . $self->{'tab_id'},
    'select_id'   => $select_id,
    'override_id' => $override_id,
    'icon'     => $icons,
    'hid_list' => \@hid_list,
    'hid_list_req' => \@hid_list_req,
    'hid_list_chg' => \@hid_list_chg,
    'disp'     => $drug_data->{'dispense'},
    'dispense_unit' => $drug_data->{'dispense_unit'},
    'quan'     => $drug_data->{'qty'},
    'unit'     => $drug_data->{'unit'},
    'schd'     => $drug_data->{'schedule'},
    'ndc'      => $drug_data->{'ndc'},
    'erx_ndc'  => $self->{'drugdb'}->get_base_ndc($drug_data->{'ndc'}),
    'notes'    => $drug_data->{'notes'},
    'notes_label' => NOTES_LABEL,
    'refills'     => $drug_data->{'refills'} || 0,
    'substitute'  => $drug_data->{'substitute'},
    'dea_schedule' => $drug_data->{'dea_schedule'},

    'change_base' => $drug_data->{'change_base'},
    'change_ordered' => $drug_data->{'change_ordered'},
    'change_requested' => $drug_data->{'change_requested'},

    'latest_event_code' => $drug_data->{'latest_event_code'},
    'latest_event_type' => $drug_data->{'latest_event_type'},
    'latest_action' => $drug_data->{'latest_action'},
    'approved_change_med' => $drug_data->{'approved_change_med'},
  );

  $h{'druggroup'} = $drug_data->{'druggroup'} if $drug_data->{'druggroup'} =~ /\S/;
  $h{'drugcat'} = $drug_data->{'drugcat'} if $drug_data->{'drugcat'} =~ /\S/;

  my (@each_inter, @each_alg);
  if ($inters{$drug_data->{'brand'} || $drug_data->{'name'}}) {
    foreach my $reaction (@reaction_data) {
      my $inter = $reaction->{'reaction'} . ': ' . $reaction->{'drug'};
      $inter =~ s/^\s+//;
      $inter =~ s/\s+$//;
      if ($reaction->{'reaction'} eq 'ALLERGY REACTION') {
        push @each_alg, $inter;
      }
      else {
        push @each_inter, $inter;
      }
    }
    $h{'interaction_str'} = join( ',', map { "'" . IBEX::Escape::js_html_escape($_) . "'" } @each_inter );
    $h{'allergy_str'}  = join( ',', map { "'" . IBEX::Escape::js_html_escape($_) . "'" } @each_alg );
    $h{'interactions'} = \@each_inter;
    $h{'allergies'} = \@each_alg;
  }
  
  my (@each_inter_req, @each_alg_req);
  if ($inters_req{$drug_data->{'brand'} || $drug_data->{'name'}}) {
    foreach my $reaction (@reaction_data_req) {
      my $inter = $reaction->{'reaction'} . ': ' . $reaction->{'drug'};
      $inter =~ s/^\s+//;
      $inter =~ s/\s+$//;
      if ($reaction->{'reaction'} eq 'ALLERGY REACTION') {
        push @each_alg_req, $inter;
      }
      else {
        push @each_inter_req, $inter;
      }
    }
    $h{'interaction_str_req'} = join( ',', map { "'" . IBEX::Escape::js_html_escape($_) . "'" } @each_inter_req );
    $h{'allergy_str_req'}  = join( ',', map { "'" . IBEX::Escape::js_html_escape($_) . "'" } @each_alg_req );
    $h{'interactions_req'} = \@each_inter_req;
    $h{'allergies_req'} = \@each_alg_req;
  }
  
  my (@each_inter_chg, @each_alg_chg);
  if ($inters_chg{$drug_data->{'brand'} || $drug_data->{'name'}}) {
    foreach my $reaction (@reaction_data_chg) {
      my $inter = $reaction->{'reaction'} . ': ' . $reaction->{'drug'};
      $inter =~ s/^\s+//;
      $inter =~ s/\s+$//;
      if ($reaction->{'reaction'} eq 'ALLERGY REACTION') {
        push @each_alg_chg, $inter;
      }
      else {
        push @each_inter_chg, $inter;
      }
    }
    $h{'interaction_str_chg'} = join( ',', map { "'" . IBEX::Escape::js_html_escape($_) . "'" } @each_inter_chg );
    $h{'allergy_str_chg'}  = join( ',', map { "'" . IBEX::Escape::js_html_escape($_) . "'" } @each_alg_chg );
    $h{'interactions_chg'} = \@each_inter_chg;
    $h{'allergies_chg'} = \@each_alg_chg;
  }

  if ( $drug_data->{'multum'} > 1 ) {
    $h{'multum'} = $drug_data->{'multum'};
  }

  my $accordian = 1;
  my @override_list;

  foreach my $reaction_datum (@reaction_data) {
    state $BX = 0;
    my $is_allergy_reaction = $reaction_datum->{'reaction'} eq 'ALLERGY REACTION';
    my %h2 = (
      'tr_class'      => $is_allergy_reaction ? 'allergy' : 'drug',
      'drug_id'       => $drug_id,
      'select_id'     => $select_id,
      'override_id'   => $override_id,
      'accordian_val' => ( $accordian - 1 ),
      'interaction'   => $reaction_datum->{'reaction'},
      'con_drug'      => $reaction_datum->{'drug'},
    );

    my @overrides;
    my ($AM, $OV) = $is_allergy_reaction
                  ? ('A', $drug_data->{'dnum'})
                  : ('M', $reaction_datum->{'drug_id'});

    foreach my $override_option ($AM eq 'A' ? @{$self->{'allergy_overrides'}} : @{$self->{'medication_overrides'}}) {
      push @overrides, {
        'drug_id'   => $drug_id,
        'select_id' => $select_id,
        'ov'        => $OV,
        'bx'        => $BX,
        'value'     => $override_option
      };
    }
    $h2{'other_label'} = 'Other';
    $h2{'overrides'}   = \@overrides;
    $h2{'ov'}          = $OV;
    $h2{'bx'}          = $BX;
    $h2{'interactions'}  = $each_inter[$BX];
    $BX++;

    $accordian++;
    push @override_list, \%h2;
  }
  $h{'override_list'} = \@override_list if @override_list;

  $h{'accordian_val'} = ( $accordian - 1 );

  my $accordian_req = 1;
  my @override_list_req;
  
  foreach my $reaction_datum (@reaction_data_req) {
    state $BX = 0;
    my $is_allergy_reaction = $reaction_datum->{'reaction'} eq 'ALLERGY REACTION';
    my %h2 = (
      'tr_class'      => $is_allergy_reaction ? 'allergy' : 'drug',
      'drug_id'       => $drug_id,
      'select_id'     => $select_id,
      'override_id'   => $override_id,
      'accordian_val_req' => ( $accordian_req - 1 ),
      'interaction'   => $reaction_datum->{'reaction'},
      'con_drug'      => $reaction_datum->{'drug'},
    );

    my @overrides;
    my ($AM, $OV) = $is_allergy_reaction
                  ? ('A', $drug_data->{'dnum'})
                  : ('M', $reaction_datum->{'drug_id'});

    foreach my $override_option ($AM eq 'A' ? @{$self->{'allergy_overrides'}} : @{$self->{'medication_overrides'}}) {
      push @overrides, {
        'drug_id'   => $drug_id,
        'select_id' => $select_id,
        'ov'        => $OV,
        'bx'        => $BX,
        'value'     => $override_option
      };
    }
    $h2{'other_label'} = 'Other';
    $h2{'overrides'}   = \@overrides;
    $h2{'ov'}          = $OV;
    $h2{'bx'}          = $BX;
    $h2{'interactions'}  = $each_inter[$BX];
    $BX++;

    $accordian_req++;
    push @override_list_req, \%h2;
  }
  $h{'override_list_req'} = \@override_list_req if @override_list_req;
  $h{'accordian_val_req'} = ( $accordian_req - 1 );
  
  my $accordian_chg = 1;
  my @override_list_chg;
  
  foreach my $reaction_datum (@reaction_data_chg) {
    state $BX = 0;
    my $is_allergy_reaction = $reaction_datum->{'reaction'} eq 'ALLERGY REACTION';
    my %h2 = (
      'tr_class'      => $is_allergy_reaction ? 'allergy' : 'drug',
      'drug_id'       => $drug_id,
      'select_id'     => $select_id,
      'override_id'   => $override_id,
      'accordian_val_chg' => ( $accordian_chg - 1 ),
      'interaction'   => $reaction_datum->{'reaction'},
      'con_drug'      => $reaction_datum->{'drug'},
    );

    my @overrides;
    my ($AM, $OV) = $is_allergy_reaction
                  ? ('A', $drug_data->{'dnum'})
                  : ('M', $reaction_datum->{'drug_id'});

    foreach my $override_option ($AM eq 'A' ? @{$self->{'allergy_overrides'}} : @{$self->{'medication_overrides'}}) {
      push @overrides, {
        'drug_id'   => $drug_id,
        'select_id' => $select_id,
        'ov'        => $OV,
        'bx'        => $BX,
        'value'     => $override_option
      };
    }
    $h2{'other_label'} = 'Other';
    $h2{'overrides'}   = \@overrides;
    $h2{'ov'}          = $OV;
    $h2{'bx'}          = $BX;
    $h2{'interactions'}  = $each_inter[$BX];
    $BX++;

    $accordian_chg++;
    push @override_list_chg, \%h2;
  }
  $h{'override_list_chg'} = \@override_list_chg if @override_list_chg;
  $h{'accordian_val_chg'} = ( $accordian_chg - 1 );

  return \%h;
}

## Method: get_display
##
## Purpose: Get the IBEX::RenderObject::Element used for the display of the tab
##
## Parameters: None
##
## Returns: An IBEX::RenderObject::Element
sub get_display {
  my $self = shift;
  return $self->{'display'};
}

## Method: get_drug_display
##
## Purpose: Get the IBEX::Drug::Display object used
##
## Parameters: None
##
## Returns: An IBEX::Drug::Display object
sub get_drug_display {
  my $self = shift;
  return $self->{'drug_display'};
}

## Method: get_ndcs
##
## Purpose: Get the list of NDCs for the tab
##
## Parameters: None
##
## Returns: An array ref of NDCs
sub get_ndcs {
  my $self = shift;
  return [keys %{$self->{'ndcs'}}];
}

## Method: get_quick_list_adder
##
## Purpose: Get the display to add a drug to the quick list
##
## Parameters: 0 - the drug id for the row
##             1 - the category the drug belongs to
##
## Returns: An array ref of NDCs
sub get_quick_list_adder {
  shift if ref $_[0] eq __PACKAGE__;
  my $drug_id = shift;
  my $category = shift;

  my @ql_adds = (
    ['br'],
    ['img', {
      'class' => 'hand icon',
      'src' => '/rmi/images/fav_off.png',
      'id' => "fav$drug_id",
      'title' => 'Click to add to quick list.',
    }],
    ['input', {
      'type' => 'checkbox',
      'class' => 'cloaked',
      'name' => "aql$drug_id",
      'id' => "aql$drug_id",
    }],
    ['div', {
      'class' => 'cloaked',
      'id' => "aql_dialog$drug_id",
      'children' => [
        ['span', {
          'class' => 'super_search',
          'name'  => 'ql_cat_search',
          'children' => [
            ['input', {
              'type'    => 'text',
              'id'      => "cat_disp$drug_id",
              'size'    => 25,
            }],
          ],
        }],
      ],
    }],
  );
  push @ql_adds,
    ['input', {
      'type'  => 'hidden',
      'id'    => "cat$drug_id",
      'name'  => "cat$drug_id",
      'value' => $category,
    }];
  return @ql_adds;
}

## Method: get_tab_id
##
## Purpose: Get the id for the current tab
##
## Parameters: None
##
## Returns: The current tab's id
sub get_tab_id {
  my $self = shift;
  return $self->{'tab_id'};
}

## Method: get_tabs
##
## Purpose: Get the tabs that would display at the top of the main Rx table
##
## Parameters: None
##
## Returns: An array ref of tab info
sub get_tabs {
  my $self = shift;
  return $self->{'quick_list_tabs'};
}

## Method: _build_display
##
## Purpose: Build the IBEX::RenderObject::Element for the current tab
##
## Parameters: None
##
## Returns: An IBEX::RenderObject::Element of the tab
sub _build_display {
  my $self = shift;

  my (@med_list, @non_med_list);
  my $rx_tab_body = IBEX::RenderObject::Element->new('tbody');
  given ($self->{'type'}) {
    when (TYPE_QUICK_LIST) {
      $self->{'tab_id'} ||= IBEX::Drug::QuickListTab::MOST_USED_ID();
      @med_list = $self->_get_quick_list_drugs($rx_tab_body);
    }
    when (TYPE_SEARCH)      {
      $self->{'tab_id'} ||= IBEX::Drug::QuickListTab::SEARCH_ALL_ID();##if we got a tab_id, use that, because it could mean we're doing an Alternatives search
      @med_list = $self->_get_search_drugs();
      $rx_tab_body->set_attribs({
        'name' => 'searchBody',
      });
    }
    when (TYPE_RECALL)      {
      $self->{'tab_id'} = 'recall';
      my ($recall_meds, $recall_non_meds) = $self->_get_recall_drugs();
      @med_list = @{$recall_meds};
      @non_med_list = @{$recall_non_meds};
      $rx_tab_body->set_attribs({
        'name' => 'recallBody',
        'id' => 'qlRecall' . $self->{'recall_ibex'},
      });
      $rx_tab_body->append_child('tr', {
        'children' => [
          ['th', {
            'id' => 'recallLabel' . $self->{'recall_ibex'},
            'colSpan' => COLSPAN,
            'class' => 'text-left',
          }],
        ],
      });
    }
    when (TYPE_ERX_FAILURE) {
      $self->{'tab_id'} = IBEX::Drug::QuickListTab::ERX_FAILURES_ID();
      @med_list = $self->_get_erx_failure_drugs();
      $rx_tab_body->set_attribs({
        'name' => 'failuresBody',
      });
    }
    when (TYPE_ERX_CHANGE) {
      $self->{'tab_id'} = IBEX::Drug::QuickListTab::ERX_CHANGES_ID();
      @med_list = $self->_get_erx_change_drugs();
      $rx_tab_body->set_attribs({
        'name' => 'changesBody',
      });
    }
    when (TYPE_NON_MED) {
      @non_med_list = $self->_get_nonmed_quick_list_drugs();
      $rx_tab_body->set_attribs({
        'id' => 'qlTab' . $self->{'tab_id'} . 'Body',
      })
    }
    when (TYPE_NDC) {
      push @med_list, $self->_get_ndc_med();
    }
    when (TYPE_ERX_CHANGE_SEARCH) {
      my (@rxchange_med_list, @rxchange_search_med_list);
      $self->{'tab_id'} = IBEX::Drug::QuickListTab::ERX_CHANGES_ID();
      my $row = substr($self->{'row_id'}, 0, index($self->{'row_id'}, '-'));
      
      @rxchange_med_list = $self->_get_erx_change_drugs();
      @rxchange_search_med_list = $self->_get_search_drugs(1, $self->{'row_id'}, 'rxchange');

      foreach my $med (@rxchange_med_list) {
        my $id = $med->{'select_id'} . '-' . $self->{'tab_id'};
        if ( $id  eq $self->{'row_id'}) {
          $med->{'rxchange_search'} = \@rxchange_search_med_list;
          #should only have one
          push @med_list, $med;
        }
      }
      #grab 'search_results' from @rxchange_new_search_med_list and add to  @med_list
      my $ss_div = IBEX::RenderObject::Element->new('div');
      $ss_div->set_attribs({
        'id' => 'ssDiv' . $self->{'row_id'},
        'name' => 'ssDiv' . $self->{'row_id'},
      });
      $rx_tab_body = $ss_div;
    }
    when (TYPE_ERX_REFILL) {
      $self->{'tab_id'} = IBEX::Drug::QuickListTab::ERX_REFILLS_ID();
      @med_list = $self->_get_erx_refill_drugs();
      $rx_tab_body->set_attribs({
        'name' => 'refillsBody',
      });
    }
    when (TYPE_ERX_REFILL_SEARCH) {
      my (@refill_med_list, @refill_search_med_list);
      $self->{'tab_id'} = IBEX::Drug::QuickListTab::ERX_REFILLS_ID();
      @refill_med_list = $self->_get_erx_refill_drugs();
      @refill_search_med_list = $self->_get_search_drugs(1, $self->{'row_id'}, 'refill');

      foreach my $med (@refill_med_list) {
        my $id = $med->{'select_id'} . '-' . $self->{'tab_id'};
        if ( $id  eq $self->{'row_id'}) {
          $med->{'rxchange_search'} = \@refill_search_med_list;
          #should only have one
          push @med_list, $med;
        }
      }
      #grab 'search_results' from @rxchange_new_search_med_list and add to  @med_list
      my $ss_div = IBEX::RenderObject::Element->new('div');
      $ss_div->set_attribs({
        'id' => 'ssDiv' . $self->{'row_id'},
        'name' => 'ssDiv' . $self->{'row_id'},
      });
      $rx_tab_body = $ss_div;
    }
  }

  if ($self->{'type'} == TYPE_ERX_CHANGE_SEARCH || $self->{'type'} == TYPE_ERX_REFILL_SEARCH)  {
    $self->_build_search_select_display($rx_tab_body, @med_list);
  } else {
    $self->_build_med_rows_display($rx_tab_body, @med_list);
  }

  unless ( $self->{'erx_only'} ) {
    $self->_build_nonmed_rows_display($rx_tab_body, ($self->{'type'} == TYPE_RECALL), @non_med_list);
  }

  return $self->{'display'} = $rx_tab_body;
}

sub _build_search_select_display {
  my $self = shift;
  my $rx_tab_body = shift;
  my @med_list = @_;

  return $rx_tab_body unless @med_list;

  my @name_children;
  my $json = new JSON;
  my $current_tab_id = $self->{'tab_id'};
  my %drug_row_info;
  $drug_row_info{'id'} = 'HELLO' . $self->{'row_id'};
  my $searchDiv = IBEX::RenderObject::Element->new('div', \%drug_row_info);

  my $di_obj = IBEX::DataItems->new({'site'=>$self->{'site'}, 'db'=>$self->{'db'}, 'page'=>IBEX::DataItems::PRESCRIPTIONS()});
  my $data_items = $di_obj->get_hash();

  my (@drug_list, @drug_js_setup);

  for my $l (@med_list) {
    
    my $rxchange_search_first_result = $l->{'rxchange_search'}[0]->{'search_results'}->[0];

    push @name_children,
      #Search All select
      ['span', {
        'class' => 'super_search form-control',
        'name'  => "rxchange_search_select$l->{'drug_id'}",
        'id'    => "rxchange_search_select$l->{'drug_id'}",
        'children' => [
          ['input', {
            'searchList' => $json->encode($l->{'rxchange_search'}[0]->{'search_results'}),
            'id' => "search_list$l->{'drug_id'}",
            'value' => $rxchange_search_first_result->{'name'},
            'class' => 'clear-off form-control',
          }],
          ['input', {
            'type' => 'hidden',
            'name' => "search_name$l->{'drug_id'}",
            'id' => "search_name$l->{'drug_id'}",
            'value' => $self->{'search'},
          }],
          ['input', {
            'type' => 'hidden',
            'name' => "dea_schedule_chg$l->{'drug_id'}",
            'id' => "dea_schedule_chg$l->{'drug_id'}",
            'value' => $rxchange_search_first_result->{'dea_schedule'},
          }],
          ['script', {
            'text' => "console.log('we made it 2'); jQuery('#rxselect" . $l->{"drug_id"} . "').hide(); jQuery('#rxchange_dosing" . $l->{"drug_id"} . "').show(); jQuery('#ndc" 
              . $l->{"drug_id"} . "').val('" . $rxchange_search_first_result->{'ndc'} . "');jQuery('#erx_ndc" . $l->{"drug_id"} . "').val('" 
              . $self->{'drugdb'}->get_base_ndc($rxchange_search_first_result->{'ndc'}) . "'); checkEpcsDrugRcopiaID('" . $l->{"drug_id"} . "','" . $rxchange_search_first_result->{'ndc'} . "');"
          }],
        ],
      }];

      if ($l->{'rxchange_search'}[0]->{'override_list_chg'}) {
        my @overrides;
        for my $r ( @{ $l->{'rxchange_search'}[0]->{'override_list_chg'} } ) {
          my $common_id = $r->{'select_id'};
          push(@overrides,
            ['div', {
              'name' => 'overrides_chg_' . $common_id,
              'class' => $r->{'tr_class'} . '_interaction hand',
              'forType' => 'chg',
              'select' => $common_id,
              'accordian' => $r->{'accordian_val_chg'},
              'children' => [
                ['input', {
                  'type' => 'hidden',
                  'id' => 'int_' . $common_id . '_' . $r->{'accordian_val_chg'},
                  'value' => "$r->{'tr_class'},$r->{'override_id'},$r->{'ov'}",
                  'int_type' => $r->{'tr_class'},
                  'dnum' => $r->{'ov'},
                }],
                ['img', {
                  'src' => '/rmi/images/up.gif',
                  'id' => 'img_' . $common_id . '_' . $r->{'accordian_val_chg'},
                }],
                ['span', {
                  'class' => 'title_info',
                  'innerHTML' => $r->{'interaction'} . ': ',
                }],
                ['span', {
                  'innerHTML' => $r->{'con_drug'},
                }],
                ['div', {
                  'id' => 'acc_' . $common_id . '_' . $r->{'accordian_val_chg'},
                  #'forType' => 'chg',
                }],
              ],
            }],
          );
        }
  
        push @name_children, @overrides;
    }
    
    my @hid_list_chg;
    my $inters_chg = $l->{'rxchange_search'}[0]->{'hid_list_chg'};
    
    if ($inters_chg) {
      for my $inter ( @{ $l->{'rxchange_search'}[0]->{'hid_list_chg'}} ) {
        push @hid_list_chg, 
          ['input', {
            'type' => 'hidden',
            'name'  => $inter->{'name'},
            'value' => $inter->{'value'},
            'forType' => 'chg',
          }];
      }
    }
    push @name_children, @hid_list_chg;

    push @drug_list, {
      'key'  => $l->{'key'},
      'id' => $l->{'drug_id'},
      'dispUnit' => $l->{'dispense_unit'} || '',## this one can be NULL and there's something odd that makes it the text "null"
      'dispUnitName' => IBEX::AlgMed::get_medication_unit_name($l->{'dispense_unit'}, $self->{'site'}, $self->{'db'}),
      'unit' => $l->{'unit'},
      'unitName' => IBEX::AlgMed::get_medication_unit_name($l->{'unit'}, $self->{'site'}, $self->{'db'}),
      'sched' => $l->{'schd'},
      'schedName' => IBEX::AlgMed::get_prescription_schedule_name($l->{'schd'}, $self->{'site'}, $self->{'db'}),
      'indReq' => $data_items->{IBEX::DataItems::INDICATION()} eq 'R', # currently not used
      'rxchangeInfo' =>  {
        'base' => $l->{'change_base'},
        'ordered' => $l->{'change_ordered'},
        'requested' => $l->{'change_requested'},
      },
      'rxchangeDrugs' => $l->{'change_requested'},
    };
    next unless exists $l->{'drug_info'};

    for (my $x = 0; $x < @{$l->{'drug_info'}}; $x++) {
      $l->{'drug_info'}->[$x]->{'indication'} = $data_items->{IBEX::DataItems::INDICATION()};
      $l->{'drug_info'}->[$x]->{'duration'}   = $data_items->{IBEX::DataItems::DURATION_OVERRIDE()};
      $l->{'drug_info'}->[$x]->{'daily_med_mme'}   = $data_items->{IBEX::DataItems::DAILY_MED_MME()};
      $l->{'drug_info'}->[$x]->{'ctl_sub_indication'} = $data_items->{IBEX::DataItems::CS_INDICATION()};
      my $info = $json->encode($l->{'drug_info'}->[$x]);
      push @drug_js_setup, 'setDrugInfo("' . $l->{'select_id'} . '-' . $current_tab_id . '_' . ($x + 1) . '", ' . $info . ')';
    }

    # store the initial interactions and allergy list items (must be a normal array)
    foreach my $list ('interactions', 'allergies') {
      #next unless (exists $l->{$list} && @{$l->{$list}});
      next unless (exists $l->{'rxchange_search'}[0]->{$list} && @{$l->{'rxchange_search'}[0]->{$list}});
      #my $list_info = $json->encode($l->{$list});
      my $list_info = $json->encode($l->{'rxchange_search'}[0]->{$list});
      #push @drug_js_setup, 'set' . ucfirst($list) . '("' . $l->{'select_id'} . '-' . $current_tab_id . '", ' .$list_info . ')';
      push @drug_js_setup, 'set' . ucfirst($list) . '("' . $l->{'rxchange_search'}[0]->{'select_id'} . '-' . $current_tab_id . '", ' . $list_info . ')';
    }

  }

  $searchDiv->add_children(
    @name_children
  );

  $rx_tab_body->append_child($searchDiv);

  push @drug_js_setup, 'drugList = ' . $json->encode(\@drug_list) if @drug_list;
  if (@drug_js_setup) {
    $rx_tab_body->append_child('script', {'text' => join ';', @drug_js_setup});
  }

  return $rx_tab_body;
}

## Method: _build_med_rows_display
##
## Purpose: Build the IBEX::RenderObject::Element for the current tab of meds
##
## Parameters: 0 - an IBEX::RenderObject::Element for the tab's body (it gets modified)
##             1+ - The list of meds
##
## Returns: An IBEX::RenderObject::Element of the tab's tbody (the same as the passed-in one)
sub _build_med_rows_display {
  my $self = shift;
  my $rx_tab_body = shift;
  my @med_list = @_;

  return $rx_tab_body unless @med_list;
  require JSON;

  my $med_ind_actions = IBEX::Indication::Actions->new($self->{'org'});
  my $medication_indication_list = $med_ind_actions->get_medication_indication_list();
  my $dur_ovr_actions = IBEX::DurationOverride::Actions->new($self->{'org'});

  my $di_obj = IBEX::DataItems->new({'site'=>$self->{'site'}, 'db'=>$self->{'db'}, 'page'=>IBEX::DataItems::PRESCRIPTIONS()});
  my $data_items = $di_obj->get_hash();

  my (@drug_list, @drug_js_setup);

  my $erx_time = time();
  my $json = new JSON;
  my $current_tab_id = $self->{'tab_id'};
  for my $l (@med_list) {
    state $erx_sel = 0;

    #  Create a row for either an accordion for a group of drugs or a drug selection.
    #  Output is a (^/v) selector or the drug selector checkbox in column 1
    my %drug_row_info = ('class' => $l->{'color'});
    my $base_class = ($self->{'type'} eq TYPE_ERX_CHANGE || $self->{'type'} eq TYPE_ERX_REFILL) ? 'cloaked' : '';
    my $left_class = ($self->{'type'} eq TYPE_ERX_CHANGE || $self->{'type'} eq TYPE_ERX_REFILL) ? 'left cloaked' : 'left';

    if (exists $l->{'drug_group'}) {
      $drug_row_info{'id'} = 'drug_group' . $l->{'select_id'} . '-' . $current_tab_id;
      $drug_row_info{'class'} .= ' hand';
      $drug_row_info{'onclick'} = "accordianDrugGroup(document.getElementById('img_group$l->{'select_id'}-$current_tab_id'), '$l->{'select_id'}" . '-' . $current_tab_id . "', '$self->{'display_dosing_prog'}');";
    }

    my $drug_row = IBEX::RenderObject::Element->new('tr', \%drug_row_info);
    my $change_code;
    # Column 1:
    my @checkbox_children;

    # output any hidden information
    if (exists $l->{'hid_list'}) {
      for my $h ( @{ $l->{'hid_list'} } ) {
        push @checkbox_children, ['input', {
          'name' => $h->{'name'},
          'type' => 'hidden',
          'forType' => $h->{'forType'},
          'value' => IBEX::Escape::html_escape($h->{'value'}),
        }];
      }
    }
    
    if (exists $l->{'hid_list_req'}) {
      for my $h ( @{ $l->{'hid_list_req'} } ) {
        push @checkbox_children, ['input', {
          'name' => $h->{'name'},
          'type' => 'hidden',
          'forType' => $h->{'forType'},
          'value' => IBEX::Escape::html_escape($h->{'value'}),
        }];
      }
    }

    if (exists $l->{'drug_group'}) {
      push @checkbox_children,
        ['img', {
          'src' => '/rmi/images/up.gif',
          'id' => "img_group$l->{'select_id'}-$current_tab_id",
        }];
      for my $d ( @{ $l->{'drug_info'} } ) {
        push @checkbox_children,
          ['input', {
            'type' => 'hidden',
            'name' => "ndc$l->{'drug_id'}",
            'id' => "ndc$l->{'drug_id'}",
            'value' => $d->{'ndc'},
          }],
          ['input', {
            'type' => 'hidden',
            'name' => "erx_ndc$l->{'drug_id'}",
            'id' => "erx_ndc$l->{'drug_id'}",
            'value' => $self->{'drugdb'}->get_base_ndc($l->{'ndc'}),
          }],
          ['input', {
            'type' => 'hidden',
            'name' => "erx_rcopia$l->{'drug_id'}",
            'id' => "erx_rcopia$l->{'drug_id'}",
            'value' => '',
          }];
      }
      my $sel = $l->{'drug_group'}->[0];
      if ( $self->{'can_erx'} && $sel->{'dea_schedule'} && ! $self->{'has_epcs'} ) {
        push @checkbox_children,
          ['img', {
            'src' => '/rmi/images/Button_Printer.gif',
            'title' => IBEX::Escape::html_escape("This is a Schedule $sel->{'dea_schedule'} Controlled Substance.\nThe prescription will be printed."),
            'id' => "print$l->{'select_id'}-$current_tab_id",
          }];
      }
      push @checkbox_children,
        ['input', {
          'type' => 'hidden',
          'name' => "dea_schedule$l->{'select_id'}-$current_tab_id",
          'id' => "dea_schedule$l->{'select_id'}-$current_tab_id",
          'value' => $sel->{'dea_schedule'},
        }],
        ['input', {
          'type' => 'hidden',
          'name' => "route$l->{'select_id'}-$current_tab_id",
          'id' => "route$l->{'select_id'}-$current_tab_id",
          'value' => $sel->{'route'},
        }];
    }
    else {
      my @checkbox_onclick = (
        "accordian_all(this,'$l->{'select_id'}" . '-' . $current_tab_id . "');",
      );

      if ($l->{'interaction_str'} || $l->{'allergy_str'}) {
        push @checkbox_children,
          ['input', {
            'type' => 'hidden',
            'name' => "searchOverride$l->{'drug_id'}",
            'id' => "searchOverride$l->{'drug_id'}",
            'value' => 1,
          }];
        push @checkbox_onclick, "setInitialInteractions('" . $l->{'drug_id'} . "','" . IBEX::Escape::js_html_escape($l->{'name'}) . "',[$l->{'interaction_str'}],[$l->{'allergy_str'}],this)";
      }
      if ( $self->{'type'} eq TYPE_ERX_CHANGE ) {
        my %rxchange_selects = (
          '' => '',
          'approve' => 'Approve',
          'change'  => 'Change',
          'deny'    => 'Deny',
          'validate'=> 'Validate',
        );
        my @rxchange_options;
        for ( '', 'approve', 'change', 'deny', 'validate' ) {
          next if $_ eq 'change' && $l->{'change_base'}->{'change_type'} eq 'P';
          next if $_ eq 'validate' && $l->{'change_base'}->{'change_type'} ne 'U';
          next if ($_ eq 'approve' || $_ eq 'change') && $l->{'change_base'}->{'change_type'} eq 'U';

          push @rxchange_options,
            [
              'option' => {
                'value' => $_,
                'innerHTML' => $rxchange_selects{$_},
              }
            ];
        }

        my $display = ($l->{'latest_event_code'} eq 'approved' || $l->{'latest_event_code'} eq 'denied' || $l->{'latest_event_code'} eq 'pending') ? "display: none" : "";
        push @checkbox_children,
          ['select', {
            'name' => "action$l->{'drug_id'}",
            'id' => "action$l->{'drug_id'}",
            'value' => $l->{'drug_id'},
            'children' => \@rxchange_options,
            'class' => 'form-control medium',
            'style' => $display,
          }],
      }
      
      if ( $self->{'type'} eq TYPE_ERX_REFILL ) {
        my %refill_selects = (
          '' => '',
          'approve' => 'Refill',
          'change'  => 'Replace',
          'deny'    => 'Deny',
        );
        my @refill_options;
        for ( '', 'approve', 'change', 'deny') {
          push @refill_options,
            [
              'option' => {
                'value' => $_,
                'innerHTML' => $refill_selects{$_},
              }
            ];
        }
      
        my $display = ($l->{'latest_event_code'} eq 'approved' || $l->{'latest_event_code'} eq 'denied' || $l->{'latest_event_code'} eq 'pending') ? "display: none" : "";
        push @checkbox_children,
          ['select', {
            'name' => "action$l->{'drug_id'}",
            'id' => "action$l->{'drug_id'}",
            'value' => $l->{'drug_id'},
            'children' => \@refill_options,
            'class' => 'form-control medium',
            'style' => $display,
          }],
      }
      
      push @checkbox_children,
        ['input', {
          'type' => 'checkbox',
          'name' => 'w',
          'class' => $base_class,
          'id' => "w$l->{'drug_id'}",
          'value' => $l->{'drug_id'},
          'onclick' => join(';', @checkbox_onclick),
        }];

      if ($self->{'can_erx'} && $self->{'has_epcs'}) {
        push @checkbox_children,
          ['img', {
            'id' => "epcs_icon$l->{'drug_id'}",
            'src' => '/rmi/images/' . 'progress_indicator.gif',
            'title' => 'Attempting to retrieve EPCS Drug State Permissions',
          }],
          ['img', {
            'style' => 'visibility: hidden;',
            'src' => '/rmi/images/Button_Printer.gif',
            'title' => IBEX::Escape::html_escape("This is a Schedule $l->{'dea_schedule'} Controlled Substance.\nThe prescription will be printed."),
            'id' => "print$l->{'drug_id'}",
          }],
          ['input', {
            'type' => 'hidden',
            'name' => "epcs_print$l->{'drug_id'}",
            'id' => "epcs_print$l->{'drug_id'}",
            'value' => 0,
          }];
      }
      elsif ($self->{'can_erx'} && $l->{'dea_schedule'} ){
        push @checkbox_children,
          ['img', {
            'src' => '/rmi/images/Button_Printer.gif',
            'title' => IBEX::Escape::html_escape("This is a Schedule $l->{'dea_schedule'} Controlled Substance.\nThe prescription will be printed."),
            'id' => "print$l->{'drug_id'}",
          }];
      }
      
      if ( $self->{'type'} eq TYPE_ERX_CHANGE ) {
        $change_code = $l->{'change_base'}->{'change_type'};
        my $isDone = $l->{'latest_event_code'} eq 'approved' || $l->{'latest_event_code'} eq 'denied' || $l->{'latest_event_code'} eq 'pending';
        my $change_type =
          $change_code eq 'G' ? 'Generic Substitution' :
          $change_code eq 'T' ? 'Therapeutic Interchange' :
          $change_code eq 'P' ? 'Prior Authorization' :
                                "Unknown ($change_code)";

        if ($isDone) {
          my $action = $l->{'latest_event_code'} . ($l->{'approved_change_med'} ? "<br>with changes" : "");
          $change_type = $change_type . "<br><br><b>" . $action . "</b>";
        }

        push @checkbox_children,
          ['br'],
          ['div', {'innerHTML' => $change_type } ];
      }
      
      push @checkbox_children,
        ['input', {
          'type' => 'hidden',
          'name' => "ndc$l->{'drug_id'}",
          'id' => "ndc$l->{'drug_id'}",
          'value' => $l->{'ndc'},
        }],
        ['input', {
          'type' => 'hidden',
          'name' => "erx_ndc$l->{'drug_id'}",
          'id' => "erx_ndc$l->{'drug_id'}",
          'value' => $self->{'drugdb'}->get_base_ndc($l->{'ndc'}),
        }],
        ['input', {
          'type' => 'hidden',
          'name' => "erx_rcopia$l->{'drug_id'}",
          'id' => "erx_rcopia$l->{'drug_id'}",
          'value' => '',
        }],
        ['input', {
          'type' => 'hidden',
          'name' => "dea_schedule$l->{'drug_id'}",
          'id' => "dea_schedule$l->{'drug_id'}",
          'value' => $l->{'dea_schedule'},
        }],
        ['input', {
          'type' => 'hidden',
          'name' => "route$l->{'drug_id'}",
          'id' => "route$l->{'drug_id'}",
          'value' => $l->{'route'},
        }],
        ['input', {
          'type' => 'hidden',
          'name' => "currSel$l->{'drug_id'}",
          'id' => "currSel$l->{'drug_id'}",
          'value' => '',
        }];

      if ( $self->{'type'} eq TYPE_ERX_CHANGE ) {
        push @checkbox_children,
          ['input', {
            'type' => 'hidden',
            'name' => "source_ndc$l->{'drug_id'}",
            'id' => "source_ndc$l->{'drug_id'}",
            'value' => '',
          }],
          ['input', {
            'type' => 'hidden',
            'name' => "drug_description$l->{'drug_id'}",
            'id' => "drug_description$l->{'drug_id'}",
            'value' => '',
          }],
          ['input', {
            'type' => 'hidden',
            'name' => "base_order_number$l->{'drug_id'}",
            'id' => "base_order_number$l->{'drug_id'}",
            'value' => '',
          }],
          ['input', {
            'type' => 'hidden',
            'name' => "base_rx_rcopia$l->{'drug_id'}",
            'id' => "base_rx_rcopia$l->{'drug_id'}",
            'value' => '',
          }],
          ['input', {
            'type' => 'hidden',
            'name' => "rxchange_type$l->{'drug_id'}",
            'id' => "rxchange_type$l->{'drug_id'}",
            'value' => '',
          }];
      }
      
      if ( $self->{'type'} eq TYPE_ERX_REFILL ) {
        push @checkbox_children,
          ['input', {
            'type' => 'hidden',
            'name' => "source_ndc$l->{'drug_id'}",
            'id' => "source_ndc$l->{'drug_id'}",
            'value' => '',
          }],
          ['input', {
            'type' => 'hidden',
            'name' => "drug_description$l->{'drug_id'}",
            'id' => "drug_description$l->{'drug_id'}",
            'value' => '',
          }],
          ['input', {
            'type' => 'hidden',
            'name' => "base_order_number$l->{'drug_id'}",
            'id' => "base_order_number$l->{'drug_id'}",
            'value' => '',
          }],
          ['input', {
            'type' => 'hidden',
            'name' => "base_rx_rcopia$l->{'drug_id'}",
            'id' => "base_rx_rcopia$l->{'drug_id'}",
            'value' => '',
          }],
          ['input', {
            'type' => 'hidden',
            'name' => "rxchange_type$l->{'drug_id'}",
            'id' => "rxchange_type$l->{'drug_id'}",
            'value' => '',
          }];
      }

      if ($self->{'type'} == TYPE_SEARCH || $self->{'type'} == TYPE_NDC) {
        push @checkbox_children, get_quick_list_adder($l->{'drug_id'}, $l->{'druggroup'});
      }
    }

    $drug_row->append_child('td', {
      'class' => 'grid centered',
      'style' => 'vertical-align:top;',
      'children' => \@checkbox_children,
    });

    # Column 2:

    #  1) if grouping, output the name and span the remaining columns and output the basic drug name,
    #  2) othewise, fill in the name and allerg/interaction name/div;  and then output the remaining columns
    my @name_children;
    my @rxchange_substitution;
    my %name_info = ('class' => 'grid', 'style' => 'border-right:0px;vertical-align:top;');
    if (exists $l->{'drug_group'}) {
      $name_info{'colSpan'} = COLSPAN - 2;
    }

    my $drug_needs_indication;

    if ($self->{'type'} == TYPE_SEARCH) {
      my $first_result = $l->{'search_results'}->[0];
      $drug_needs_indication = exists $medication_indication_list->{$first_result->{'drugcat'}};

      push @name_children,
        ['span', {
          'class' => 'super_search form-control',
          'name'  => 'search_select',
          'children' => [
            ['input', {
              'searchList' => $json->encode($l->{'search_results'}),
              'id' => "search_list$l->{'drug_id'}",
              'value' => $first_result->{'name'},
              'class' => 'clear-off form-control',
            }],
            ['input', {
              'type' => 'hidden',
              'name' => "search_name$l->{'drug_id'}",
              'id' => "search_name$l->{'drug_id'}",
              'value' => $self->{'search'},
            }],
          ],
        }];

      if ( $self->{'drugdb'}->drc_available() ) { push @name_children,
        ['span', {
          'style' => 'padding-left:5px',
          'class' => 'link nowrap',
          'innerHTML' => DOSAGE_WARNING_LABEL,
          'dosingProg' => $self->{'display_dosing_prog'},
          'name' => "dosing$l->{'drug_id'}",
          'drugId' => $l->{'drug_id'},
          'multum' => $l->{'multum'},
        }];
      }
    }
    elsif ($self->{'type'} eq TYPE_ERX_CHANGE || $self->{'type'} eq TYPE_ERX_REFILL) {
      my $rxchange_search_first_result = $l->{'rxchange_search'}[0]->{'search_results'}->[0];
      $drug_needs_indication = exists $medication_indication_list->{$l->{'drugcat'}};


      my @rxchange_drugs;
      my @rxchange_subs;
      my @rxchange_options;
      my $option = 0;

      for my $sel ( @{$l->{'change_requested'}} ) {
        
        push @rxchange_drugs, ['div', {'innerHTML' => $sel->{'drug_description'}}];
        push @rxchange_subs, ( $sel->{'sig_substitution'} eq 'n' ? 'Dispense as written' : 'May substitute' ), ['br'];
        push @rxchange_options,
          [
            'option' => {
              'value' => $option++,
              'innerHTML' => "$sel->{'drug_brand'} $sel->{'drug_form'} $sel->{'drug_strength'} $sel->{'drug_route'} ($sel->{'sig_dose'} $sel->{'sig_dose_unit'} $sel->{'drug_strength'} $sel->{'drug_route'})"
            }
          ],
      }
      
      if ($self->{'type'} eq TYPE_ERX_CHANGE) {
        @rxchange_substitution = (
          ['br'],
          ( $l->{'change_ordered'}->{'sig_substitution'} eq 'n' ? 'Dispense as written' : 'May substitute' ),
          ['br'],
          ['br'],
          ['span', {
            'id' => "daw_accept$l->{'drug_id'}",
            'class' => 'top cloaked font-medium',
            'children' => [
              $rxchange_subs[0],
            ],
          }],
          ['span', {
            'class' => 'top font-medium',
            'id' => "daw_change$l->{'drug_id'}",
            'children' => [
              @rxchange_subs,
            ],
          }],
        );
        # The dropdown for the drug select
        push @name_children,
          ['div', {
            'children' => [
              'Ordered:',
              ['br'],
              IBEX::Escape::html_escape($l->{'name'}),
              ['br'],

              ['label' => {
                'style' => "display: inline-block; padding-top: 8px",
                'children' => [
                  #the dropdown to select a drug for accept/change
                  ['input', {
                    'id' => "rxchangerequest$l->{'drug_id'}O",
                    'name' => "rxchangerequest$l->{'drug_id'}",
                    'type' => 'radio',
                    'style' => "display: none",
                    'checked' => "checked",
                  }],
                  ( $l->{'change_base'}->{'change_type'} ne 'P' ? 'Requested:' : '' ),
                ],
              }],

              ['label' => {
                'children' => [
                  #Search All hyperlink
                  ['input', {
                    'id' => "rxchangerequest$l->{'drug_id'}N",
                    'name' => "rxchangerequest$l->{'drug_id'}",
                    'type' => 'radio',
                    'style' => "display: none",
                  }],
                  ['a', {
                    'class' => 'standard_link',
                    'href' => '#',
                    'id' => "searchlink$l->{'drug_id'}",
                    'onclick' => "displaySearchAll(\"$l->{'drug_id'}\");",
                    'innerHTML' => "Search All",
                    'style' => "display: none; text-decoration:none; cursor:default; color:black",
                    'disabled' => "disabled",
                  }],
                ],
              }],
            ],
          }],
          # the list when no action is selected
          ['div', {
            'id' => 'col1_rxchange_drugs'.$l->{'drug_id'},
            'children' => \@rxchange_drugs,
          }];
      } elsif ($self->{'type'} eq TYPE_ERX_REFILL) {
        
        @rxchange_substitution = (
          ['br'],
          ['span', {
            'id' => "daw_accept$l->{'drug_id'}",
            'class' => 'top cloaked font-medium',
            'children' => [
              $rxchange_subs[0],
            ],
          }],
          ['span', {
            'class' => 'top font-medium',
            'id' => "daw_change$l->{'drug_id'}",
            'children' => [
              @rxchange_subs,
            ],
          }],
        );

        # The dropdown for the drug select
        push @name_children,
          ['div', {
            'children' => [
              ['label' => {
                'style' => "display: inline-block; padding-top: 8px",
                'children' => [
                  #the dropdown to select a drug for accept/change
                  ['input', {
                    'id' => "rxchangerequest$l->{'drug_id'}O",
                    'name' => "rxchangerequest$l->{'drug_id'}",
                    'type' => 'radio',
                    'style' => "display: none",
                    'checked' => "checked",
                  }],
                  # ( $l->{'change_base'}->{'change_type'} ne 'P' ? 'Requested:' : '' ),
                  'Requested:',
                ],
              }],

              ['label' => {
                'children' => [
                  #Search All hyperlink
                  ['input', {
                    'id' => "rxchangerequest$l->{'drug_id'}N",
                    'name' => "rxchangerequest$l->{'drug_id'}",
                    'type' => 'radio',
                    'style' => "display: none",
                  }],
                  ['a', {
                    'class' => 'standard_link',
                    'href' => '#',
                    'id' => "searchlink$l->{'drug_id'}",
                    'onclick' => "displaySearchAll(\"$l->{'drug_id'}\");",
                    'innerHTML' => "Search All",
                    'style' => "display: none; text-decoration:none; cursor:default; color:black",
                    'disabled' => "disabled",
                  }],
                ],
              }],
            ],
          }],
          # the list when no action is selected
          ['div', {
            'id' => 'col1_rxchange_drugs'.$l->{'drug_id'},
            'children' => \@rxchange_drugs,
          }];
      }

      #rxchange is complete, display action approve/change drug
      if ($l->{'approved_change_med'}) {
        push @name_children,
          ['div', {
            'children' => [
              'Changed:',
              ['br'],
              IBEX::Escape::html_escape($l->{'approved_change_med'}),
              ['br'],
            ],
          }];
      }

      push @name_children,
        ['select', {
          'name' => 'rxselect'.$l->{'drug_id'},
          'id' => 'rxselect'.$l->{'drug_id'},
          'class' => $left_class . ' form-control',
          'value' => 0,
          'children' => \@rxchange_options,
        }],

        ['div', {
          'id' => "ssDiv$l->{'drug_id'}",
          'name' => "ssDiv$l->{'drug_id'}",
          'children' => [
            ['div', {
              'id' => "HELLO$l->{'drug_id'}",
              'name' => "HELLO$l->{'drug_id'}",
              'children' => [
                ['span', {
                  'id' => "rxchange_search_select$l->{'drug_id'}",
                  'class' => 'super_search',
                  'style' => "display: none",
                }]
              ],
            }]
          ],
        }];
        
      if ( $self->{'drugdb'}->drc_available() ) { push @name_children,
        ['span', {
          'style' => 'padding-left:5px; display:none;',
          'class' => 'link nowrap',
          'innerHTML' => DOSAGE_WARNING_LABEL,
          'dosingProg' => $self->{'display_dosing_prog'},
          'id' => "rxchange_dosing$l->{'drug_id'}",
          'name' => "rxchange_dosing$l->{'drug_id'}",
          'drugId' => $l->{'drug_id'},
          'multum' => $l->{'multum'},
        }];
      }

      my @rxchange_deny_options;
      for (
        [ '',    '' ],
        [ 'AA', 'Patient unknown to the prescriber' ],
        [ 'AB', 'Patient never under prescriber care' ],
        [ 'AC', 'Patient no longer under prescriber care' ],
        [ 'AD', 'Patient has requested refill too soon' ],
        [ 'AE', 'Medication never prescribed for patient' ],
        [ 'AF', 'Patient should contact prescriber first' ],
        [ 'AG', 'Refill not appropriate' ],
        [ 'AM', 'Ask patient to call for appointment' ],
        [ 'AN', 'Prescriber not associated with this practice' ],
        [ 'AP', 'Request already responded to by other means' ],
        [ 'BE', 'Medication denied at patient request' ],
        [ 'CZ', 'Patient had allergy to requested medication' ],
        [ 'DA', 'Medication has been discontinued' ]
      ) {
        my ( $key, $name ) = @{$_};
        push @rxchange_deny_options,
          [ 'option' => {
            'value' => $key,
            'innerHTML' => $name,
          }];
      }
      push @name_children,
        ['div', {
          'id' => "deny_reason$l->{'drug_id'}",
          'class' => $base_class,
          'children' => [
            ['br'],
            'Deny Reason:',
            ['br'],
            [ 'select', {
              'name' => "change_code$l->{'drug_id'}",
              'children' => \@rxchange_deny_options,
              'class' => 'form-control',
            }],
            ['br'],
            ['input', {
              'name'      => "change_note$l->{'drug_id'}",
              'size'      => 50,
              'maxLength' => 70,
              'value'     => '',
              'class'     => 'form-control',
            }],
          ],
        }],
        ['div', {
          'id' => "prior_auth$l->{'drug_id'}container",
          'class' => $left_class,
          'children' => [
            ['br'],
            'Authorization Code:',
            ['br'],
            ['input', {
              'name'      => "prior_auth$l->{'drug_id'}",
              'size'      => 50,
              'maxLength' => 70,
              'value'     => '',
              'class'     => 'form-control',
            }],
          ],
        }];

       push @name_children,
        ['input', {
          'type' => 'hidden',
          'name' => "pharmacy$l->{'drug_id'}",
          'value' => $l->{'change_base'}->{'pharmacy'},
        }],
    }
    else {
      $drug_needs_indication = exists $medication_indication_list->{$l->{'drugcat'}};
      my ($drug_name, $drug_info) = split(/ : /, $l->{'name'}, 2);
      $drug_name = IBEX::Escape::html_escape($drug_name);
      $drug_info = IBEX::Escape::html_escape($drug_info);

      if ($self->{'drugdb'}->drc_available() && $l->{'multum'}) {
        push @name_children, ['a', {
          'class' => 'standard_link',
          'href' => '#',
          'id' => "link$l->{'drug_id'}",
          'drugId' => $l->{'drug_id'},
          'multum' => $l->{'multum'},
          'dosingProg' => $self->{'display_dosing_prog'},
          'onclick' => 'displayDoseIntWarn(this);',
          'title' => DOSAGE_WARNING_LABEL,
          'innerHTML' => $drug_name,
        }];
      }
      else {
        push @name_children, ['div', {'innerHTML' => $drug_name}];
      }

      if ($drug_info =~ /\S/) {
        push @name_children, ['br'], ['div', {
          'innerHTML' => '&nbsp;&nbsp;' . $drug_info,
          'id' => "drugData$l->{'drug_id'}",
        }];
      }
    }

    unless (exists $l->{'drug_group'}) {
      if ($drug_needs_indication && $data_items->{IBEX::DataItems::INDICATION()} ne 'A') {
        require IBEX::SuperSelect;
        my $med_ind = $med_ind_actions->get_medication_indications();
        my $med_ind_req = $data_items->{IBEX::DataItems::INDICATION()} eq 'R' ? 1 : 0;
        my $super_select = IBEX::SuperSelect->new({
          'label_classes' => 'form-control medium',
          'id' => "indication$l->{'drug_id'}",
          'options' => [map { {'value' => $_->{'code'}, 'text' => $_->{'description'}} } @{$med_ind}],
          'free_text' => 'Other, please describe',
          'data' => {'req' => $med_ind_req},
        });
        push @name_children,
          ['div', {
            'id' => "indication$l->{'drug_id'}container",
            'children' => [
              'Antimicrobial Indication',
              ['br'],
              $super_select->get_wrapper(),
            ]
          }];
      }

      if ($data_items->{IBEX::DataItems::CS_INDICATION()} ne 'A') {
        require IBEX::SuperSelect;
        require IBEX::FinalDiagnosis;
        my $diagnoses = IBEX::FinalDiagnosis->new('pat' => $self->{'ibex'}, 'org' => $self->{'org'}, 'drs' => $self->{'mp'}->drs, 'db' => $self->{'db'})->get_diagnoses_options();
        my $cs_ind_req = $data_items->{IBEX::DataItems::CS_INDICATION()} eq 'R' ? 1 : 0;
        my $super_select = IBEX::SuperSelect->new({
          'label_classes' => 'form-control medium',
          'id' => "csind$l->{'drug_id'}",
          'options' => [map { {'value' => $_->{'code'}, 'text' => $_->{'description'}} } @{$diagnoses}],
          'data' => {'req' => $cs_ind_req},
        });
        push @name_children,
          ['br'],
          ['div', {
            'class' => $base_class,
            'id' => "csind$l->{'drug_id'}container",
            'children' => [
              'Rx Indication',
              ['br'],
              $super_select->get_wrapper(),
            ]
          }];
      }

      push @name_children,
        ['div', {
          'children' => [
            ['span', {
              'id' => "daw$l->{'drug_id'}",
              'class' => 'left cloaked font-medium',
              'style' => 'padding-top: 8px;',
              'children' => [
                ['input', {
                  'type' => 'radio',
                  'value' => 'N',
                  'name' => "subs$l->{'drug_id'}",
                  'id' => "subs$l->{'drug_id'}n",
                  'checked' => ($l->{'change_requested'}->[0]->{'sig_substitution'} eq 'n'),
                }],
                ['label', {
                  'innerHTML' => 'Dispense as written',
                }],
                ['input', {
                  'type' => 'radio',
                  'value' => 'Y',
                  'name' => "subs$l->{'drug_id'}",
                  'id' => "subs$l->{'drug_id'}y",
                  'checked' => ($l->{'change_requested'}->[0]->{'sig_substitution'} ne 'n'),
                }],
                ['label', {
                  'innerHTML' => 'May substitute',
                }],
              ],
            }],
          ],
        }];
    }

    $drug_row->add_children(
      ['td', {
        'class' => 'grid top',
        'children' => [
          ['table', {
            'style' => 'width:100%',
            'class' => 'font-medium',
            'children' => [
              ['tr', {
                'children' => [
                  ['td', {
                    'class' => 'top',
                    'children' => \@name_children,
                  }],
                  ['td', {
                    'class' => 'top',
                    'children' => \@rxchange_substitution,
                  }],
                ],
              }],
            ],
          }],
        ],
      }],
    );
    # Column 3 ( skip for rxchange and refill)
    if ( $self->{'type'} ne TYPE_ERX_CHANGE && $self->{'type'} ne TYPE_ERX_REFILL) {
      my %form_disp_settings = (
        'style' => 'border-left:0px;vertical-align:top;',
        'class' => 'centered',
      );

      if (exists $l->{'drug_group'}) {
        ## If in a group, this is the last column in the group's header row.
        ## We need to get the proper colspan, taking away the two columns
        ##  already displayed for the arrow and med name
        $form_disp_settings{'colspan'} = COLSPAN - 2;
      }
      else {
        $form_disp_settings{'children'} = [['span', {
          'id' => "icons$l->{'drug_id'}",
          'innerHTML' => $l->{'icon'},
        }]];
      }

      $drug_row->add_children(['td', \%form_disp_settings]);
    }

    # Column 4 (3 for rxchange and refill)

    #   create Daily MED/MME textbox if needed in the Dose column
    my $daily_med_mme;
    if ($data_items->{IBEX::DataItems::DAILY_MED_MME()} ne 'A') {
      $daily_med_mme =
        ['div', {
          'id' => 'daily_mme'.$l->{'drug_id'}.'container',
          'class' => $left_class,
          'children' => [
            ['span', {
              'innerHTML' => 'Daily MED/MME',
              'title' => 'Morphine Equivalent Dose (MED)/Morphine Milligram Equivalent (MME)',,
            }],
            ['br'],
            ['input', {
              'size'      => 9,
              'maxLength' => 10,
              'name'      => "daily_med_mme$l->{'drug_id'}",
              'id'        => "daily_med_mme$l->{'drug_id'}",
              'value'     => '',
              'data-req'  => ( $data_items->{IBEX::DataItems::DAILY_MED_MME()} eq 'R' ? 1 : '' ),
              'onkeyup'   => q[CharFilter(this, '^0-9a-zA-Z/ \.')],
              'class'     => 'form-control',
            }],
          ],
        }];
    }

    #   create duration override dropdown if needed in the Dispense column

    my $override_reason;
    if ($data_items->{IBEX::DataItems::DURATION_OVERRIDE()} ne 'A') {
        require IBEX::SuperSelect;
        my $dur_ovr = $dur_ovr_actions->get_duration_overrides();
        my $dur_ovr_req = $data_items->{IBEX::DataItems::DURATION_OVERRIDE()} eq 'R' ? 1 : 0;
        my $super_select = IBEX::SuperSelect->new({
          'label_classes' => 'form-control medium',
          'id'        => "duration$l->{'drug_id'}",
          'options'   => [map { {'value' => $_->{'code'}, 'text' => $_->{'description'}} } @{$dur_ovr}],
          'free_text' => 'Other, please describe',
          'data'      => {'req' => $dur_ovr_req},
        });
        $override_reason =
          ['div', {
            'id'    => "duration$l->{'drug_id'}container",
            'class' => $left_class,
            'children' => [
              ['label', {'innerHTML' => 'Duration Override Reason'}],
              ['br'],
               $super_select->get_wrapper(),
            ]
          }];
    }

    my @dose_children = ( ['label', {'innerHTML' => QTY_LABEL . ' (' . PER_DOSE_LABEL . ')'}], ['br'] );
    my @unit_children = ( ['label', {'innerHTML' => 'Unit'}] );
    
    if ( $self->{'type'} eq TYPE_ERX_CHANGE) {
      my @quan_change;
      for my $sel ( @{$l->{'change_requested'}} ) {
        push @quan_change, ( IBEX::Escape::html_escape($sel->{'sig_dose'}) || '<none>' ), ['br'];
      }
      push @dose_children, [ 'span', {
        'children' => [
          IBEX::Escape::html_escape($l->{'quan'}),
          ['br'],
          ['br'],
          ['div', {
            'id' => "quan_accept$l->{'drug_id'}",
            'class' => $base_class,
            'children' => [ $quan_change[0] ],
          }],
          ['div', {
            'id' => "quan_change$l->{'drug_id'}",
            'children' => \@quan_change,
          }],
        ]
      }];
    
      my @unit_change;
      for my $sel ( @{$l->{'change_requested'}} ) {
        push @unit_change, ( IBEX::Escape::html_escape($sel->{'sig_dose_unit'}) || '<none>' ), ['br'];;
      }
      push @unit_children, [ 'span', {
        'children' => [
          ['br'],
          IBEX::Escape::html_escape($l->{'unit'}),
          ['br'],
          ['br'],
          ['div', {
            'id' => "unit_accept$l->{'drug_id'}",
            'class' => $base_class,
            'children' => [ $unit_change[0] ],
          }],
          [ 'div', {
            'id' => "unit_change$l->{'drug_id'}",
            'children' => \@unit_change,
          }],
        ],
      }];
    }
    
    if ( $self->{'type'} eq TYPE_ERX_REFILL) {
      my @quan_change;
      for my $sel ( @{$l->{'change_requested'}} ) {
        push @quan_change, ( IBEX::Escape::html_escape($sel->{'sig_dose'}) || '<none>' ), ['br'];
      }
      push @dose_children, [ 'span', {
        'children' => [
          ['div', {
            'id' => "quan_accept$l->{'drug_id'}",
            'class' => $base_class,
            'children' => [ $quan_change[0] ],
          }],
          ['div', {
            'id' => "quan_change$l->{'drug_id'}",
            'children' => \@quan_change,
          }],
        ]
      }];

      my @unit_change;
      for my $sel ( @{$l->{'change_requested'}} ) {
        push @unit_change, ( IBEX::Escape::html_escape($sel->{'sig_dose_unit'}) || '<none>' ), ['br'];;
      }
      push @unit_children, [ 'span', {
        'children' => [
          ['div', {
            'id' => "unit_accept$l->{'drug_id'}",
            'class' => $base_class,
            'children' => [ $unit_change[0] ],
          }],
          [ 'div', {
            'id' => "unit_change$l->{'drug_id'}",
            'children' => \@unit_change,
          }],
        ],
      }];
    }

    push @dose_children,
      ['input', {
        'size' => 7,
        'maxLength' => 10,
        'name' => "quan$l->{'drug_id'}",
        'id'   => "quan$l->{'drug_id'}",
        'class' => $base_class . ' form-control short',
        'value' => IBEX::Escape::html_escape($l->{'quan'}),
      }];

    push @unit_children,
      ['div', {
        'class' => $base_class,
        'id' => "unit$l->{'drug_id'}_td",
        'name' => "unit$l->{'drug_id'}_td",
      }],
      $daily_med_mme;

    # 3 internal columns when
    unless (exists $l->{'drug_group'}) {
      $drug_row->add_children(
        ['td', {
          'class' => 'grid nowrap',
          'style' => 'border-right:0px;vertical-align:top;',
          'children' => \@dose_children,
        }],
        ['td', {
          'class' => 'grid nowrap',
          'style' => 'border-right:0px;border-left:0px;vertical-align:top;',
          'children' => \@unit_children,
        }],
      );
      if ( $self->{'type'} ne TYPE_ERX_CHANGE && $self->{'type'} ne TYPE_ERX_REFILL) {
        $drug_row->add_children(
          ['td', {
            'class' => 'grid',
            'width' => 0,
            'style' => 'border-left:0px;vertical-align:top;',
            'id' => "StatusCell$l->{'drug_id'}",
            'name' => 'StatusCell',
            'children' => [
              ['br']
            ],
          }],
        );
      }

      # Column 5 (4 for rxchange and refill)
      my @schd_children = ( ['br'] );;
      if ( $self->{'type'} eq TYPE_ERX_CHANGE || $self->{'type'} eq TYPE_ERX_REFILL) {
        my @schd_change;
        for my $sel ( @{$l->{'change_requested'}} ) {
          push @schd_change, ($sel->{'sig_dose_timing'} || $sel->{'sig_dose_other'} ? IBEX::Escape::html_escape("$sel->{'sig_dose_timing'} $sel->{'sig_dose_other'}") : '<none>' ), ['br'];
        }
        push @schd_children,
          [ 'span', {
            'children' => [
              ['br'],
              ['br'],
              ['div', {
                'id' => "schd_accept$l->{'drug_id'}",
                'class' => $base_class,
                'children' => [ $schd_change[0] ],
              }],
              [ 'div', {
                'id' => "schd_change$l->{'drug_id'}",
                'children' => \@schd_change,
              }],
            ],
          }];
      }
      push @schd_children,
        ['div', {
          'class' => $base_class,
          'id' => "schd$l->{'drug_id'}_td",
          'name' => "schd$l->{'drug_id'}_td",
        }];

      $drug_row->add_children(
        ['td', {
          'class' => 'grid nowrap',
          'style' => 'border-right:0px;vertical-align:top;',
          'children' => \@schd_children,
        }]
      );

      # Column 6 (5 for rxchange and refill)

      my @disp_qty_children = ( ['label', {'innerHTML' => QTY_LABEL . ' (' . TOTAL_LABEL . ')'}], ['br'] );
      if ( $self->{'type'} eq TYPE_ERX_CHANGE ) {
        my @disp_change;
        for my $sel ( @{$l->{'change_requested'}} ) {
          push @disp_change, ( IBEX::Escape::html_escape($sel->{'sig_quantity'}) || '<none>' ), ['br'];
        }
        push @disp_qty_children,
          [ 'span', {
            'children' => [
              IBEX::Escape::html_escape($l->{'disp'}),
              ['br'],
              ['br'],
              ['div', {
                'id' => "disp_accept$l->{'drug_id'}",
                'class' => $base_class,
                'children' => [ $disp_change[0] ],
              }],
              ['div', {
                'id' => "disp_change$l->{'drug_id'}",
                'children' => \@disp_change,
              }],
            ],
          }];
      }
      
      if ( $self->{'type'} eq TYPE_ERX_REFILL) {
        my @disp_change;
        for my $sel ( @{$l->{'change_requested'}} ) {
          push @disp_change, ( IBEX::Escape::html_escape($sel->{'sig_quantity'}) || '<none>' ), ['br'];
        }
        push @disp_qty_children,
          [ 'span', {
            'children' => [
              ['div', {
                'id' => "disp_accept$l->{'drug_id'}",
                'class' => $base_class,
                'children' => [ $disp_change[0] ],
              }],
              ['div', {
                'id' => "disp_change$l->{'drug_id'}",
                'children' => \@disp_change,
              }],
            ],
          }];
      }
      
      push @disp_qty_children,
        ['input', {
          'class' => $base_class . ' form-control short',
          'size' => 4,
          'maxLength' => 8,
          'name' => "disp$l->{'drug_id'}",
          'id' => "disp$l->{'drug_id'}",
          'value' => IBEX::Escape::html_escape($l->{'disp'}),
        }],
        ['div', {
          'class' => $base_class,
          'id' => "refills$l->{'drug_id'}_td",
          'name' => "refills$l->{'drug_id'}_td",
        }];

      my @disp_unit_children = ( ['label', {'innerHTML' => 'Unit'}] );
      if ( $self->{'type'} eq TYPE_ERX_CHANGE ) {
        my @disp_unit_change;
        for my $sel ( @{$l->{'change_requested'}} ) {
          push @disp_unit_change, ( IBEX::Escape::html_escape($sel->{'sig_quantity_unit'}) || '<none>' ), ['br'];;
        }
        push @disp_unit_children,
          [ 'span', {
            'children' => [
              ['br'],
              IBEX::Escape::html_escape($l->{'dispense_unit'}),
              ['br'],
              ['br'],
              ['div', {
                'id' => "dispunit_accept$l->{'drug_id'}",
                'class' => $base_class,
                'children' => [ $disp_unit_change[0] ],
              }],
              ['div', {
                'id' => "dispunit_change$l->{'drug_id'}",
                 'children' => \@disp_unit_change,
              }],
            ],
          }];
      }

      if ( $self->{'type'} eq TYPE_ERX_REFILL) {
        my @disp_unit_change;
        for my $sel ( @{$l->{'change_requested'}} ) {
          push @disp_unit_change, ( IBEX::Escape::html_escape($sel->{'sig_quantity_unit'}) || '<none>' ), ['br'];;
        }
        push @disp_unit_children,
          [ 'span', {
            'children' => [
              ['div', {
                'id' => "dispunit_accept$l->{'drug_id'}",
                'class' => $base_class,
                'children' => [ $disp_unit_change[0] ],
              }],
              ['div', {
                'id' => "dispunit_change$l->{'drug_id'}",
                 'children' => \@disp_unit_change,
              }],
            ],
          }];
      }

      my @disp_refills_children;
      if ( $self->{'type'} eq TYPE_ERX_CHANGE ) {
        my @disp_refills_change;
        for my $sel ( @{$l->{'change_requested'}} ) {
          push @disp_refills_change, IBEX::Escape::html_escape($sel->{'sig_refills'}), ['br'];
        }
        push @disp_refills_children,
          'Refills',
          ['br'],
          IBEX::Escape::html_escape($l->{'refills'}),
          ['br'],
          ['br'],
          ['div', {
            'id' => "refills_accept$l->{'drug_id'}",
            'class' => $base_class,
            'children' => [ $disp_refills_change[0] ],
          }],
          ['div', {
            'id' => "refills_change$l->{'drug_id'}",
             'children' => \@disp_refills_change,
          }];
      }

      if ( $self->{'type'} eq TYPE_ERX_REFILL) {
        my @disp_refills_change;
        for my $sel ( @{$l->{'change_requested'}} ) {
          push @disp_refills_change, IBEX::Escape::html_escape($sel->{'sig_refills'}), ['br'];
        }
        push @disp_refills_children,
          'Refills',
          ['div', {
            'id' => "refills_accept$l->{'drug_id'}",
            'class' => $base_class,
            'children' => [ $disp_refills_change[0] ],
          }],
          ['div', {
            'id' => "refills_change$l->{'drug_id'}",
             'children' => \@disp_refills_change,
          }];
      }

      push @disp_unit_children,
        ['div', {
          'class' => $base_class,
          'id' => "dispunit$l->{'drug_id'}_td",
          'name' => "dispunit$l->{'drug_id'}_td",
        }];

      $drug_row->add_children(
        ['td', {
          'class' => 'grid top',
          'children' => [
            ['table', {
              'style' => 'width:100%',
              'class' => 'font-medium',
              'children' => [
                ['tr', {
                  'children' => [
                    ['td', {
                      'class' => 'left',
                      'style' => 'padding-right:10px',
                      'children' => \@disp_qty_children,
                    }],
                    ['td', {
                      'class' => 'top',
                      'style' => 'padding-right:10px',
                      'children' => \@disp_unit_children,
                    }],
                    ['td', {
                      'class' => 'top',
                      'style' => 'padding-right:10px',
                      'children' => [
                        ['span', {
                          'id' => "refills_change$l->{'drug_id'}_td",
                          'style' => $base_class,
                          'children' => \@disp_refills_children,
                        }]
                      ],
                    }],
                  ],
                }],
                ['tr', {
                  'children' => [
                    ['td', {
                      'children' => [
                        ['select', {
                          'name' => "refills$l->{'drug_id'}",
                          'id' => "refills$l->{'drug_id'}",
                          'class' => 'cloaked form-control medium',
                          'children' => [
                            map { _build_refills_option($_, $l->{'refills'}) } (0 .. 3)
                          ],
                        }],

                      ],
                    }],
                  ],
                }],
                ['tr', {
                  'children' => [
                    ['td', {
                      'children' => [
                        $override_reason,
                      ],
                    }],
                  ],
                }],
              ],
            }],
          ],
        }]
      );

      # Column 7 (6 for rxchange and refill)
      my @notes_children;
      if ( $self->{'type'} eq TYPE_ERX_CHANGE ) {
        my @notes_change;
        for my $sel ( @{$l->{'change_requested'}} ) {
          push @notes_change,
            ['div', {
              'innerHTML' => ( $sel->{'sig_patient_notes'} ? 'View' : 'None' ),
              'title' => IBEX::Escape::html_escape($sel->{'sig_patient_notes'}),
              'children' => [
                ['br'],
              ],
            }];
        }
        push @notes_children,
          ['br'],
            ['div', {
              'title' => IBEX::Escape::html_escape($l->{'note'}),
              'children' => [
                ( $l->{'note'} ? 'View' : 'None' ),
                ['br'],
              ],
            }],
          ['br'],
          ['div', {
            'id' => "note_accept$l->{'drug_id'}",
            'children' => [ $notes_change[0] ],
          }],
          ['div', {
            'id' => "note_change$l->{'drug_id'}",
            'children' => \@notes_change,
            'style' => "display: none",
          }];
      }
      
      if ( $self->{'type'} eq TYPE_ERX_REFILL ) {
        my @notes_change;
        for my $sel ( @{$l->{'change_requested'}} ) {
          push @notes_change,
            ['div', {
              'innerHTML' => ( $sel->{'all_notes'} ? 'View' : 'None' ),
              'title' => IBEX::Escape::html_escape($sel->{'all_notes'}),
              'children' => [
                ['br'],
              ],
            }];
        }
        push @notes_children,
          ['div', {
            'id' => "note_accept$l->{'drug_id'}",
            'children' => [ $notes_change[0] ],
          }],
          ['div', {
            'id' => "note_change$l->{'drug_id'}",
            'children' => \@notes_change,
            'style' => "display: none",
          }];
      }

      $drug_row->add_children(
        ['td', {
          'class' => 'grid top centered',
          'style' => 'padding-top:2px;vertical-align:top;',
          'children' => [
            @notes_children,
            ['div', {
              'id' => "noteIconDiv$l->{'drug_id'}",
              'style' => ( $self->{'type'} eq TYPE_ERX_CHANGE || $self->{'type'} eq TYPE_ERX_REFILL ) ? "display: none" : "",
              'children' => [
                ['br'],
                ['span', {
                  'class' => ($l->{'notes'} =~ /\S/ ? 'note-full' : 'note-blank') . ' hand',
                  'title' => IBEX::Escape::html_escape($l->{'notes'}),
                  'drugId' => $l->{'drug_id'},
                  'id' => "noteIcon$l->{'drug_id'}",
                }],
                ['div', {
                  'id' => "noteDlg$l->{'drug_id'}",
                  'name' => 'noteDlg',
                  'children' => [
                    [ 'textarea',
                      {
                        'class' => 'cloaked',
                        'id' => "notes$l->{'drug_id'}",
                        'name' => "notes$l->{'drug_id'}",
                        'style' => 'width:100%;height:95%',
                        'children' => [IBEX::Escape::html_escape($l->{'notes'})],
                      },
                    ],
                  ],
                }],
              ],
            }],
          ],
        }],
      );

      # Column 7 for rxchange and refill

      if ( $self->{'type'} eq TYPE_ERX_CHANGE || $self->{'type'} eq TYPE_ERX_REFILL ) {
        require IBEX::WS::ERx;
        my $erx = IBEX::WS::ERx->new($self->{'db'},
          {
            'rcopia' => $l->{'change_base'}->{'pharmacy'},
            'org' => $self->{'mp'}->{'org'}
          }
        );
        my $response = $erx->send_command('search_pharmacy');
        my $pharmacy = $response->{'PharmacyList'}->{'Pharmacy'}->[0];
        my @pharmacy_info;
        if ( $pharmacy ) {
          @pharmacy_info = (
            $pharmacy->{'Name'}, ['br'],
            $pharmacy->{'Address1'}, ['br'],
            "$pharmacy->{'City'}, $pharmacy->{'State'} $pharmacy->{'Zip'}", ['br'],
            "Phone: $pharmacy->{'Phone'}", ['br'],
            "Fax: $pharmacy->{'Fax'}", ['br'],
          );
        }
        else {
          @pharmacy_info = (
            '<Unknown>',
          );
        }
        my $base = $l->{'change_base'};
        my $gender = $base->{'pat_sex'} eq 'M' ? 'Male' : $base->{'pat_sex'} eq 'F' ? 'Female' : $base->{'pat_sex'};
        $drug_row->add_children(
          ['td', {
            'style' => 'border-left:0px;vertical-align:top;;text-align:left;',
            'class' => 'centered',
            'children' =>  [
              "$base->{'pat_first_name'} $base->{'pat_middle_name'} $base->{'pat_last_name'} $base->{'pat_suffix'}", ['br'],
              $base->{'pat_address1'}, ['br'],
              $base->{'pat_address2'}, ['br'],
              "$base->{'pat_city'}, $base->{'pat_state'} $base->{'pat_zip'}", ['br'],
              $base->{'pat_phone'}, ['br'],
              "DOB: $base->{'pat_dob'} - Gender; $gender", ['br'],
              ['br'],
              "Pharmacy:", ['br'],
              @pharmacy_info,
            ],
          }],
        );
      }
      
      # additional hidden values

      $drug_row->add_children(
        ['input', {
          'type' => 'hidden',
          'id' => "multum$l->{'drug_id'}",
          'name' => "multum$l->{'drug_id'}",
          'value' => $l->{'multum'},
        }],
        ['input', {
          'type' => 'hidden',
          'id' => "name$l->{'drug_id'}",
          'name' => "name$l->{'drug_id'}",
          'value' => IBEX::Escape::html_escape($l->{'name'}),
        }],
        ['input', {
          'type' => 'hidden',
          'id' => "route$l->{'drug_id'}",
          'name' => "route$l->{'drug_id'}",
          'value' => $l->{'route'},
        }],
        ['input', {
          'type' => 'hidden',
          'id' => "rteId$l->{'drug_id'}",
          'name' => "rte$l->{'drug_id'}",
          'value' => $l->{'route'},
        }],
      );
    }

    $rx_tab_body->append_child($drug_row);

    # Javascript will find the location of the dropdown in the table and add the drug selections
    # but the interaction information must be in a separate row following the name row to allow the insertions
    #
    # Output the Allergy/Drug interaction overrides
    if ($l->{'override_list'}) {
      my @overrides;
      for my $r ( @{ $l->{'override_list'} } ) {
        my $common_id = $r->{'select_id'} . '-' . $current_tab_id;
        push(@overrides,
          ['div', {
            'name' => 'overrides_ord_' . $common_id,
            'forType' => 'ord',
            'class' => $r->{'tr_class'} . '_interaction hand',
            'select' => $common_id,
            'accordian' => $r->{'accordian_val'},
            'children' => [
              ['input', {
                'type' => 'hidden',
                'id' => 'int_' . $common_id . '_' . $r->{'accordian_val'},
                'value' => "$r->{'tr_class'},$r->{'override_id'},$r->{'ov'}",
                'int_type' => $r->{'tr_class'},
                'dnum' => $r->{'ov'},
              }],
              ['img', {
                'src' => '/rmi/images/up.gif',
                'id' => 'img_' . $common_id . '_' . $r->{'accordian_val'},
              }],
              ['span', {
                'class' => 'title_info',
                'innerHTML' => $r->{'interaction'} . ': ',
              }],
              ['span', {
                'innerHTML' => $r->{'con_drug'},
              }],
              ['div', {
                'id' => 'acc_' . $common_id . '_' . $r->{'accordian_val'},
                #'forType' => 'ord',
              }],
            ],
          }],
        );
      }

      $rx_tab_body->append_child('tr', {
        'class' => $l->{'color'},
        'children' => [
          ['td', {'innerHTML' => '&nbsp;', 'class' => 'grid'}],
          ['td', {
            'colSpan' => 2,
            'children' => \@overrides,
          }],
          ['td', {
            'colSpan' => COLSPAN - 3,
          }],
        ],
      });
    }
    
    if ($l->{'override_list_req'}) {
      my @overrides;
      for my $r ( @{ $l->{'override_list_req'} } ) {
        my $common_id = $r->{'select_id'} . '-' . $current_tab_id;
        push(@overrides,
          ['div', {
            'name' => 'overrides_req_' . $common_id,
            'forType' => 'req',
            'class' => $r->{'tr_class'} . '_interaction hand',
            'select' => $common_id,
            'accordian' => $r->{'accordian_val_req'},
            'style' => 'display: none',
            'children' => [
              ['input', {
                'type' => 'hidden',
                'id' => 'int_' . $common_id . '_' . $r->{'accordian_val_req'},
                'value' => "$r->{'tr_class'},$r->{'override_id'},$r->{'ov'}",
                'int_type' => $r->{'tr_class'},
                'dnum' => $r->{'ov'},
              }],
              ['img', {
                'src' => '/rmi/images/up.gif',
                'id' => 'img_' . $common_id . '_' . $r->{'accordian_val_req'},
              }],
              ['span', {
                'class' => 'title_info',
                'innerHTML' => $r->{'interaction'} . ': ',
              }],
              ['span', {
                'innerHTML' => $r->{'con_drug'},
              }],
              ['div', {
                'id' => 'acc_' . $common_id . '_' . $r->{'accordian_val_req'},
                #'forType' => 'req',
              }],
            ],
          }],
        );
      }

      $rx_tab_body->append_child('tr', {
        'class' => $l->{'color'},
        'children' => [
          ['td', {'innerHTML' => '&nbsp;', 'class' => 'grid'}],
          ['td', {
            'colSpan' => 2,
            'children' => \@overrides,
          }],
          ['td', {
            'colSpan' => COLSPAN - 3,
          }],
        ],
      });
    }

    push @drug_list, {
      'key'  => $l->{'key'},
      'id' => $l->{'drug_id'},
      'dispUnit' => $l->{'dispense_unit'} || '',## this one can be NULL and there's something odd that makes it the text "null"
      'dispUnitName' => IBEX::AlgMed::get_medication_unit_name($l->{'dispense_unit'}, $self->{'site'}, $self->{'db'}),
      'unit' => $l->{'unit'},
      'unitName' => IBEX::AlgMed::get_medication_unit_name($l->{'unit'}, $self->{'site'}, $self->{'db'}),
      'sched' => $l->{'schd'},
      'schedName' => IBEX::AlgMed::get_prescription_schedule_name($l->{'schd'}, $self->{'site'}, $self->{'db'}),
      'indReq' => $data_items->{IBEX::DataItems::INDICATION()} eq 'R', # currently not used
      'rxchangeInfo' =>  {
        'base' => $l->{'change_base'},
        'ordered' => $l->{'change_ordered'},
        'requested' => $l->{'change_requested'},
      },
      'rxchangeDrugs' => $l->{'change_requested'},
    };
    next unless exists $l->{'drug_info'};

    for (my $x = 0; $x < @{$l->{'drug_info'}}; $x++) {
      $l->{'drug_info'}->[$x]->{'indication'} = $data_items->{IBEX::DataItems::INDICATION()};
      $l->{'drug_info'}->[$x]->{'duration'}   = $data_items->{IBEX::DataItems::DURATION_OVERRIDE()};
      $l->{'drug_info'}->[$x]->{'daily_med_mme'}   = $data_items->{IBEX::DataItems::DAILY_MED_MME()};
      $l->{'drug_info'}->[$x]->{'ctl_sub_indication'} = $data_items->{IBEX::DataItems::CS_INDICATION()};
      my $info = $json->encode($l->{'drug_info'}->[$x]);
      push @drug_js_setup, 'setDrugInfo("' . $l->{'select_id'} . '-' . $current_tab_id . '_' . ($x + 1) . '", ' . $info . ')';
    }

    # store the initial interactions and allergy list items (must be a normal array)
    foreach my $list ('interactions', 'allergies') {
      next unless (exists $l->{$list} && @{$l->{$list}});
      my $list_info = $json->encode($l->{$list});
      push @drug_js_setup, 'set' . ucfirst($list) . '("' . $l->{'select_id'} . '-' . $current_tab_id . '", ' .$list_info . ')';
    }
  }

  push @drug_js_setup, 'drugList = ' . $json->encode(\@drug_list) if @drug_list;
  if (@drug_js_setup) {
    $rx_tab_body->append_child('script', {'text' => join ';', @drug_js_setup});
  }
  return $rx_tab_body;
}

## Method: _build_drug_display
##
## Purpose: Build the IBEX::Drug::Display used by the object
##
## Parameters: None
##
## Returns: An IBEX::Drug::Display object
sub _build_drug_display {
  my $self = shift;

  return $self->{'drug_display'} = IBEX::Drug::Display->new($self->{'drug_display_args'});
}

## Method: _build_formulary
##
## Purpose: Build the IBEX::Formulary used by the object
##
## Parameters: None
##
## Returns: An IBEX::Formulary object
sub _build_formulary {
  my $self = shift;
  return $self->{'formulary'} = IBEX::Formulary->new($self->{'mp'}->{'org'}->get_field('frmcs'), $self->{'db'}, $self->{'user'}, keys %{$self->{'ndcs'}});
}

## Method: _build_nonmed_rows_display
##
## Purpose: Build the IBEX::RenderObject::Element for the current tab of non-meds
##
## Parameters: 0 - an IBEX::RenderObject::Element for the tab's body (it gets modified)
##             1 - a boolean indicating the row is displayed for recall drugs
##             2+ - The list of non-meds
##
## Returns: An IBEX::RenderObject::Element of the tab's tbody (the same as the passed-in one)
sub _build_nonmed_rows_display {
  my $self = shift;
  my $rx_tab_body = shift;
  my $is_for_recall = shift;
  my @non_meds = @_;

  foreach my $non_med (@non_meds) {
    state $row_counter = @{$rx_tab_body->get_children()} % 2;
    my $drug_id = $non_med->{'drug_id'} || 'nonmedical' . IBEX::Drug::QuickListTab::NON_MEDICATION_ID() . '-' . $row_counter;

    my @select_children  = (
      ['input', {
        'type' => 'checkbox',
        'name' => 'w',
        'value' => $drug_id,
        'id' => 'w' . $drug_id,
      }] );
    if ( $self->{'can_erx'} && $self->{'has_epcs'} ) {
      push @select_children,
        ['img', {
          'id' => "epcs_icon$drug_id",
          'src' => '/rmi/images/progress_indicator.gif',
          'title' => '',
          'style' => 'visibility: hidden',
        }];
    }
    push @select_children,
      ['img', {
        'src' => '/rmi/images/Button_Printer.gif',
        'title' => "This is a free text prescription.\nThis prescription will be printed.",
        'id' => "print$drug_id",
      }];

    my @td_list = (
     ['td', {
        'class' => 'grid centered',
        'children' => \@select_children,
      }],
      ['td', {
        'class' => 'grid',
        'colSpan' => $is_for_recall ? 2 : 1, ## when doing a recall, factor in the name displays of non-meds
        'children' => [
          ['input', {
            'type' => 'hidden',
            'id' => "name$drug_id",
            'name' => "name$drug_id",
            'value' => $non_med->{'brand'},
          }],
          ['span', {
            'innerHTML' => IBEX::Escape::html_escape($non_med->{'brand'}),
          }],
        ],
      }],
    );

    my $spacer_td = ['td', {
      'colSpan' => COLSPAN - 3,
    }];

    my $note_td = ['td', {
      'class' => 'grid centered',
      'children' => [
        ['span', {
          'class' => ($non_med->{'notes'} =~ /\S/ ? 'note-full' : 'note-blank') . ' hand',
          'title' => IBEX::Escape::html_escape($non_med->{'notes'}),
          'drugId' => $drug_id,
          'id' => "noteIcon$drug_id",
        }],
        ['div', {
          'id' => "noteDlg$drug_id",
          'name' => 'noteDlg',
          'children' => [
            ['textarea', {
              'class' => 'cloaked',
              'id' => "notes$drug_id",
              'name' => "notes$drug_id",
              'value' => IBEX::Escape::html_escape($non_med->{'notes'}),
              'style' => 'width:100%;height:95%',
            }],
          ],
        }],
      ],
    }];

    if ($is_for_recall) {
      push @td_list, ['td', {'colSpan' => 3, 'class' => 'grid'}], ['td', {'class' => 'grid'}], ['td', {'class' => 'grid'}], $note_td;
    }
    else {
      push @td_list, $note_td, ['td', {'style' => 'width:99%;', 'colSpan' => COLSPAN - 3}];
    }

    $rx_tab_body->append_child('tr', {
      'class' => 'data_row' . ($row_counter++ % 2),
      'children' => \@td_list,
    });
  }

  return $rx_tab_body;
}

## Method: _build_refills_option
##
## Purpose: Build a tag that could be used for the refills dropdown
##
## Parameters: None
##
## Returns: An array ref of values that can be used by IBEX::RenderObject::Element for an <option> tag
sub _build_refills_option {
  my $option = shift;
  my $refills = shift;

  my %opt = (
    'value' => $option,
    'innerHTML' => $option . ' Refill' . ($option != 1 ? 's' : ''),
  );
  if ($refills == $option) {
    $opt{'selected'} = 1;
  }

  return ['option', \%opt];
}

## Method: _get_erx_failure_drugs
##
## Purpose: Get the list of drugs that failed to e-prescribe
##
## Parameters: None
##
## Returns: An array of drug row information
sub _get_erx_failure_drugs {
  my $self = shift;

  my $sql = 'SELECT * FROM rx WHERE ibex = ? AND status <> ? AND erx_status IN (?,?,?)';
  my @sql_params = ($self->{'ibex'}, 'I', 'E', 'F', 'T');
  my @failed_orders;
  while (my $failed_order = $self->{'db'}->select_rows($sql, @sql_params)) {
    $failed_order->{'qty'} = $failed_order->{'dose'};
    $failed_order->{'notes'} = $failed_order->{'short_notes'};
    $failed_order->{'label'} = $failed_order->{'name'};
    $failed_order->{'dnum'} = $failed_order->{'drug_id'};
    $self->{'drug_display_args'}->{'checklist'}->{$failed_order->{'drug_id'}} = $failed_order->{'name'};
    push @failed_orders, $failed_order;
  }

  $self->_build_drug_display();
  my @failure_drugs;
  foreach my $failed_order (@failed_orders) {
    my $drug_info = $self->{'drugdb'}->get_drug_info_by_ndc([$failed_order->{'ndc'}])->[0];
    foreach my $key (keys %{$drug_info}) {
      $failed_order->{$key} = $drug_info->{$key};
    }
    push @failure_drugs, $self->drug_row_info(
      $failed_order,
      IBEX::Drug::Order::FAILURE_ORDER() . $failed_order->{'losecs'},
      IBEX::Drug::Order::FAILURE_ORDER() . $failed_order->{'losecs'},
      IBEX::Drug::Order::FAILURE_ORDER(),
    );
    $self->{'ndcs'}->{$failed_order->{'ndc'}} = 1;
  }
  return @failure_drugs;
}

## Method: _get_erx_change_drugs
##
## Purpose: Get the list of drugs that are marked with change requests by the pahrmacy
##
## Parameters: None
##
## Returns: An array of drug row information
sub _get_erx_change_drugs {
  my $self = shift;

  my @columns =
    qw( ibex site usr losecs sysdate chgdate status ndc name form_id drug_id drug_cat dose unit schedule
        dispense substitute refills notes short_notes opt_notes rcopia erx_event pharmacy dispense_unit erx_status
        ibex_dt dea_schedule pharmacy_note_prefix pharmacy_note order_number erx_ndc drug_form_id indication rxcui
        supervisor duration daily_med_mme ctl_sub_indication epcs_token erx_notification_id erx_deny_reason_code
        erx_deny_note erx_pdmp_code erx_state erx_fill from_erx_notification_id
    );

  my $cols = join( ',', @columns );
  my $sql = "SELECT $cols FROM ibex..rx WHERE ibex = ? AND usr = ? AND status = ? AND erx_status IN (?,?,?) AND erx_notification_id > ? ORDER BY sysdate DESC";
  my @sql_params = ($self->{'ibex'}, $self->{'user'}, 'A', 'S', 'V', 'U', '');
  my @change_orders;
  while (my $change_orders = $self->{'db'}->select_rows($sql, @sql_params)) {
    $change_orders->{'qty'} = $change_orders->{'dose'};
    $change_orders->{'notes'} = $change_orders->{'short_notes'};
    $change_orders->{'label'} = $change_orders->{'name'};
    $change_orders->{'dnum'} = $change_orders->{'drug_id'};
    if ($change_orders->{'erx_status'} ne 'U') {
      $self->{'drug_display_args'}->{'checklist'}->{$change_orders->{'drug_id'}} = $change_orders->{'name'};
    }
    push @change_orders, $change_orders;
  }

  my %checklist_requested; #allergies
  my %checklist_requested_drugs = %{$self->{'drug_display_args'}->{'checklist'}}; #drug drug interaction
  for my $sel ( @change_orders ) {
    $sel->{'change_base'} = $self->{'db'}->select_row(
      'SELECT * FROM ibex..rcopia_rxchange_base WHERE rx_notification_id=?',
      $sel->{'erx_notification_id'}
    );
    my $sel_ord_drug_id;
    while ( my $res = $self->{'db'}->select_rows(
      'SELECT * FROM ibex..rcopia_rxchange_drugs WHERE rx_notification_id=?',
      $sel->{'erx_notification_id'}
     ) ) {
       if ( $res->{'change_type'} eq 'O' ) {
        $sel->{'change_ordered'} = $res;
        $sel_ord_drug_id = $res->{'drug_id'};
      }
      else {
        if ($res->{'drug_id'}) {
          $checklist_requested{$res->{'drug_id'}} = $res->{'drug_description'};
          $checklist_requested_drugs{$res->{'drug_id'}} = $res->{'drug_description'};
        }

        push @{$sel->{'change_requested'}}, $res;
      }
      
      #removed the ordered drug_id since we are preparing for the requested drug (for the same notification_id)
      if ($sel_ord_drug_id) {
        delete $checklist_requested_drugs{$sel_ord_drug_id};
      }
    }
    $self->{'drug_display_args'}->{'checklist_requested'} = \%checklist_requested;
    $self->{'drug_display_args'}->{'checklist_requested_drugs'} = \%checklist_requested_drugs;

    #get latest status
    my $res = $self->{'db'}->select_row( 'SELECT rcopia, name FROM ibex..rx WHERE ibex = ? AND from_erx_notification_id=?', $self->{'ibex'}, $sel->{'erx_notification_id'} );
    $sel->{'approved_change_med'} = $res->{'name'};

    my $res = $self->{'db'}->select_row( 'SELECT TOP 1 event_code, event_type, action FROM ibex..rcopia_erx_events WHERE rcopia=? and event_type=? ORDER BY rcopia_erx_events_id DESC', $sel->{'rcopia'}, 'M' );
    if (!$res->{'event_code'}) {
      $res = $self->{'db'}->select_row( 'SELECT TOP 1 event_code, event_type, action FROM ibex..rcopia_erx_events WHERE rcopia=? ORDER BY rcopia_erx_events_id DESC', $sel->{'rcopia'});
    }
    $sel->{'latest_event_code'} = $res->{'event_code'};
    $sel->{'latest_event_type'} = $res->{'event_type'};
    $sel->{'latest_action'} = $res->{'action'};
  }
  $self->_build_drug_display();

  my @change_drugs;
  foreach my $change_order (@change_orders) {
    my $drug_info = $change_order->{'change_requested'}->[0];
    foreach my $key (keys %{$drug_info}) {
      $change_order->{$key} = $drug_info->{$key};
    }
    push @change_drugs, $self->drug_row_info(
      $change_order,
      IBEX::Drug::Order::CHANGES_ORDER() . $change_order->{'erx_notification_id'},
      IBEX::Drug::Order::CHANGES_ORDER() . $change_order->{'erx_notification_id'},
      IBEX::Drug::Order::CHANGES_ORDER() . $change_order->{'erx_notification_id'} . '-' . IBEX::Drug::QuickListTab::ERX_CHANGES_ID(),
      IBEX::Drug::Order::CHANGES_ORDER(),
    );
    $self->{'ndcs'}->{$change_order->{'drug_ndc'}} = 1;
  }
  return @change_drugs;
}

sub _get_erx_refill_drugs {
  my $self = shift;

  my @columns =
    qw(rcopia_refill_id timestamp type status notification_id sysdate rx erx_status erx_notification_sent site ibex 
    drs_num drs_status provider_rcopia provider_lname provider_fname provider_username provider_address1 provider_address2 provider_city provider_state provider_zip provider_phone 
    pat_rcopia pat_prefix pat_last_name pat_first_name pat_middle_name pat_suffix pat_sex pat_dob pat_address1 pat_address2 pat_city pat_state pat_zip pat_home_phone pat_work_phone 
    pharmacy_rcopia refill_text 
    sig_source_ndc sig_source_description sig_action sig_dose sig_dose_unit sig_route2 sig_dose_timing sig_dose_other sig_duration sig_quantity sig_quantity_unit sig_refills 
    sig_substitution sig_other_notes sig_patient_notes sig_comments sig_date_written sig_date_last_filled sig_strength sig_schedule sig_form sig_route sig_rcopia sig_ndc 
    sig_brand_type sig_brand 
    sigdisp_source_ndc sigdisp_source_description sigdisp_action sigdisp_dose sigdisp_dose_unit sigdisp_route2 sigdisp_dose_timing sigdisp_dose_other sigdisp_duration 
    sigdisp_quantity sigdisp_quantity_unit sigdisp_refills sigdisp_substitution sigdisp_other_notes sigdisp_patient_notes sigdisp_comments sigdisp_date_written 
    sigdisp_date_last_filled sigdisp_strength sigdisp_schedule sigdisp_form sigdisp_route sigdisp_rcopia sigdisp_ndc sigdisp_brand_type sigdisp_brand
    );

  my $cols = join( ',', @columns );
  
  my $sql = "SELECT $cols FROM ibex..rcopia_refill WHERE ibex = ? AND drs_num = ? AND status = ? ORDER BY timestamp DESC";
  my @sql_params = ($self->{'ibex'}, $self->{'user'}, 'pending');
  my @refill_req;
  while (my $refill_req = $self->{'db'}->select_rows($sql, @sql_params)) {
    push my @notes, $refill_req->{'sigdisp_patient_notes'}, $refill_req->{'sigdisp_comments'}, $refill_req->{'sigdisp_other_notes'};
    @notes = grep /\S/, @notes;
    my $notes_str = join(', ', @notes);
    
    $refill_req->{'qty'} = $refill_req->{'sigdisp_dose'};
    $refill_req->{'notes'} = $notes_str;
    $refill_req->{'label'} = $refill_req->{'sigdisp_source_description'};
    $refill_req->{'dnum'} = $refill_req->{'drug_id'}; #for interaction and reaction check
    $self->{'drug_display_args'}->{'checklist'}->{$refill_req->{'drug_id'}} = $refill_req->{'name'};
    
    $refill_req->{'ndc'} = $refill_req->{'drug_ndc'};
    
    #build the base struc
    my %base = (
      'pat_last_name' => $refill_req->{'pat_last_name'},
      'pat_first_name' => $refill_req->{'pat_first_name'},
      'pat_middle_name' => $refill_req->{'pat_middle_name'},
      'pat_suffix' => $refill_req->{'pat_suffix'},
      'pat_prefix' => $refill_req->{'pat_prefix'},
      'pat_dob' => $refill_req->{'pat_dob'},
      'pat_sex' => $refill_req->{'pat_sex'},
      'pat_address1' => $refill_req->{'pat_address1'},
      'pat_address2' => $refill_req->{'pat_address2'},
      'pat_city' => $refill_req->{'pat_city'},
      'pat_zip' => $refill_req->{'pat_zip'},
      'pat_state' => $refill_req->{'pat_state'},
      'pat_phone' => $refill_req->{'pat_home_phone'},
      'rx_notification_id' => $refill_req->{'notification_id'},
      'timestamp' => $refill_req->{'timestamp'},
      'pharmacy' => $refill_req->{'pharmacy_rcopia'}
    );
    $refill_req->{'change_base'} = \%base;
    
    #build the requested struc (for the refill are the sigdisp_ data)
    my %requested = (
      'sig_comments' => $refill_req->{'sigdisp_comments'},
      'drug_strength' => $refill_req->{'sigdisp_strength'},
      'drug_source_ndc' => $refill_req->{'sigdisp_source_ndc'},
      'drug_route' => $refill_req->{'sigdisp_route'},
      'sig_quantity' => $refill_req->{'sigdisp_quantity'},
      'sig_duration' => $refill_req->{'sigdisp_duration'},
      'rx_notification_id' => $refill_req->{'notification_id'},
      'drug_schedule' => $refill_req->{'sigdisp_schedule'},
      'drug_form' => $refill_req->{'sigdisp_form'},
      'drug_rcopia' => $refill_req->{'sigdisp_rcopia'},
      'sig_route' => $refill_req->{'sigdisp_route'},
      'timestamp' => $refill_req->{'timestamp'},
      'sig_quantity_unit' => $refill_req->{'sigdisp_quantity_unit'},
      'sig_substitution' => $refill_req->{'sigdisp_substitution'},
      'sig_dose' => $refill_req->{'sigdisp_dose'},
      'sig_dose_unit' => $refill_req->{'sigdisp_dose_unit'},
      'drug_ndc' => $refill_req->{'sigdisp_ndc'},
      'sig_dose_timing' => $refill_req->{'sigdisp_dose_timing'},
      'drug_description' => $refill_req->{'sigdisp_source_description'},
      'drug_brand_type' => $refill_req->{'sigdisp_brand_type'},
      'sig_refills' => $refill_req->{'sigdisp_refills'},
      'sig_action' => $refill_req->{'sigdisp_action'},
      'sig_other_notes' => $refill_req->{'sigdisp_other_notes'},
      'sig_patient_notes' => $refill_req->{'sigdisp_patient_notes'},
      'drug_brand' => $refill_req->{'sigdisp_brand'},
      'sig_date_written' => $refill_req->{'sigdisp_date_written'},
      'sig_dose_other' => $refill_req->{'sigdisp_dose_other'},
      'all_notes' => $notes_str
    );
    push @{$refill_req->{'change_requested'}}, \%requested;
    
    #build ordered struc (for the refill are the sig_ data.  currently not being used in refill)
    my %ordered = (
      'sig_comments' => $refill_req->{'sig_comments'},
      'drug_strength' => $refill_req->{'sig_strength'},
      'drug_source_ndc' => $refill_req->{'sig_source_ndc'},
      'drug_route' => $refill_req->{'sig_route'},
      'sig_quantity' => $refill_req->{'sig_quantity'},
      'sig_duration' => $refill_req->{'sig_duration'},
      'rx_notification_id' => $refill_req->{'notification_id'},
      'drug_schedule' => $refill_req->{'sig_schedule'},
      'drug_form' => $refill_req->{'sig_form'},
      'drug_rcopia' => $refill_req->{'sig_rcopia'},
      'sig_route' => $refill_req->{'sig_route'}, 
      'timestamp' => $refill_req->{'timestamp'},
      'sig_quantity_unit' => $refill_req->{'sig_quantity_unit'},
      'sig_substitution' => $refill_req->{'sig_substitution'},
      'sig_dose' => $refill_req->{'sig_dose'},
      'sig_dose_unit' => $refill_req->{'sig_dose_unit'},
      'drug_ndc' => $refill_req->{'sig_ndc'},
      'sig_dose_timing' => $refill_req->{'sig_dose_timing'},
      'drug_description' => $refill_req->{'sig_source_description'},
      'drug_brand_type' => $refill_req->{'sig_brand_type'},
      'sig_refills' => $refill_req->{'sig_refills'},
      'sig_action' => $refill_req->{'sig_action'},
      'sig_other_notes' => $refill_req->{'sig_other_notes'},
      'sig_patient_notes' => $refill_req->{'sig_patient_notes'},
      'drug_brand' => $refill_req->{'sig_brand'},
      'sig_date_written' => $refill_req->{'sig_date_written'},
      'sig_dose_other' => $refill_req->{'sig_dose_other'}
    );
    $refill_req->{'change_ordered'} = \%ordered;
    
    push @refill_req, $refill_req;
  }

  $self->_build_drug_display();

  my @refill_drugs;
  foreach my $rr (@refill_req) {
    my $drug_info = $rr->{'change_requested'}->[0];
    foreach my $key (keys %{$drug_info}) {
      $rr->{$key} = $drug_info->{$key};
    }
    push @refill_drugs, $self->drug_row_info(
      $rr,
      IBEX::Drug::Order::REFILLS_ORDER() . $rr->{'notification_id'},
      IBEX::Drug::Order::REFILLS_ORDER() . $rr->{'notification_id'},
      IBEX::Drug::Order::REFILLS_ORDER() . $rr->{'notification_id'} . '-' . IBEX::Drug::QuickListTab::ERX_REFILLS_ID(),
      IBEX::Drug::Order::REFILLS_ORDER(),
    );
    $self->{'ndcs'}->{$rr->{'drug_ndc'}} = 1;
  }
  return @refill_drugs;
}

## Method: _get_erx_icon
##
## Purpose: Get the icon for e-Rx formulary checking
##
## Parameters: 0 - an NDC
##
## Returns: A string for the e-Rx formulary icon
sub _get_erx_icon {
  my $self = shift;
  my $ndc = shift;

  my $erx_ndc = $self->{'drugdb'}->get_base_ndc($ndc);
  return qq[<span name="cov$erx_ndc" tooltip="Not yet loaded"><img class="icon icon-small" src="/rmi/images/rx.png"></span>];
}

## Method: _get_ndc_med
##
## Purpose: Get a drug based off a specific NDC
##
## Parameters: None
##
## Returns: Drug row information
sub _get_ndc_med {
  my $self = shift;

  my $drug_data = $self->{'drugdb'}->get_drug_info_by_ndc([$self->{'ndc'}])->[0];

  $self->_build_formulary();
  $drug_data->{'doseform'} = $drug_data->{'dose_form'};
  $drug_data->{'name'} = assemble_name($drug_data);

  my @show_formulary_flags = @{$self->{'org'}}{@{IBEX::Formulary::FLAG_RX_DISP()}};
  $drug_data->{'icons'} = $self->{'formulary'}->get_icon_formulary($drug_data->{'ndc'}, @show_formulary_flags);
  if ($self->{'has_erx'}) {
    if ($drug_data->{'icons'} =~ /\S/) {
      $drug_data->{'icons'} .= '&nbsp;'
    }
    my $erx_ndc = $self->{'drugdb'}->get_base_ndc($drug_data->{'ndc'});
    $drug_data->{'icons'} .= $self->_get_erx_icon($erx_ndc);
  }
  $drug_data->{'dnum'} = $drug_data->{'drug'};

  $self->{'ndcs'}->{$drug_data->{'ndc'}} = 1;

  $self->{'drug_display_args'}->{'checklist'}->{$drug_data->{'drug'}} = $drug_data->{'label'};
  $self->_build_drug_display();

  ## Have it work the like a search, where the javascript will handle everything
  return $self->drug_row_info($drug_data, 'SR', 'SR', 'SO', 'SR');
}

## Method: _get_nonmed_quick_list_drugs
##
## Purpose: Get the list of quick list drugs for the non-medication tab
##
## Parameters: 0 - The IBEX::RenderObject::Element for the tab
##
## Returns: An array of drug row information
sub _get_nonmed_quick_list_drugs {
  my $self = shift;

  my @non_meds;
  my $sql = 'select brand, notes from rxl where usr = ? and ndc is null order by brand';
  while (my $res = $self->{'db'}->select_rows($sql, $self->{'user'})) {
    push @non_meds, $res;
  }

  return @non_meds;
}

## Method: _get_quick_list_drugs
##
## Purpose: Get the list of quick list drugs for a specific tab
##
## Parameters: 0 - The IBEX::RenderObject::Element for the tab
##
## Returns: An array of drug row information
sub _get_quick_list_drugs {
  my $self = shift;
  my $rx_tab_body = shift;

  my $tabs_obj = new IBEX::Drug::QuickListTab();
  $tabs_obj->init({
    'user'    => $self->{'user'},
    'site'    => $self->{'site'},
    'ibex'    => $self->{'ibex'},
    'ql_type' => PRESCRIPTION,
    'db'      => $self->{'db'},
    'erx_only' => $self->{'erx_only'},
  });

  my ($current_tab, $do_grouping);
  my $orig_tab_id = $self->{'tab_id'};
  ($current_tab, $do_grouping, @{$self->{'quick_list_tabs'}}) = $tabs_obj->get_tabs(\$self->{'tab_id'}, $self->{'drug_display_args'}->{'checklist'});

  $rx_tab_body->set_attribs({
    'id' => 'qlTab' . $self->{'tab_id'} . 'Body',
  });

  my @tab_data;
  # generate the list to be displayed
  foreach my $sel (@{$current_tab}) {
    foreach my $brand ( sort {lc $a cmp lc $b} keys %{ $sel } ) {
      foreach ( @{ $sel->{ $brand } } ) {
        ## If we don't have a dnum, it means the drug was obsoleted.
        next unless $_->{'dnum'};

        $_->{'name'} = assemble_name($_);
        $self->{'drug_display_args'}->{'checklist'}->{ $_->{'dnum'} } = $_->{'name'};
        $_->{'name'} .= availability_info($_);

        # break out the single drug or group (when not Category or Alpha list) into individual selections
        if ( @{ $sel->{ $brand } } == 1 || !$do_grouping ) {
          push @tab_data, $_;
        }
      }
      if ( @{ $sel->{ $brand } } > 1 && $do_grouping ) {
        # For Catagory/Alpha selection lists;
        #   A group of drugs with the same brand are stored as a group output and the
        #   group accordian selector needs info which can be derived from the first entry.
        push @tab_data, { 'name' => $brand, 'drug_group' => $sel->{ $brand } };
      }
    }
  }

  # Collect ndcs for drugs on this tab, to decrease IBEX::Formulary
  # execution time
  foreach (@tab_data) {
    if (exists $_->{'drug_group'}) {
      foreach (@{$_->{'drug_group'}}) {
        $self->{'ndcs'}->{$_->{'ndc'}} = 1;
      }
    } else {
      $self->{'ndcs'}->{$_->{'ndc'}} = 1;
    }
  }

  $self->_build_drug_display();
  $self->_build_formulary();

  return $self->_process_quick_list_tab(@tab_data);
}

## Method: _get_recall_drugs
##
## Purpose: Get the list of recall drugs from a specific visit
##
## Parameters: None, requires 'recall_ibex' to be set
##
## Returns: An array of drug row information
sub _get_recall_drugs {
  my $self = shift;

  my %RCS;
  # recall information needs to have the current dea_schedule value from the drug database
  my $SQL  = "SELECT name, ndc, form_id AS multum, drug_id as dnum, dose as qty, dispense_unit,
                     short_notes as notes, dispense, unit, schedule, losecs, drug_cat as drugcat
              FROM rx
              WHERE ibex=? AND site=? AND status=? and usr=? ORDER BY name";
  my @ndcs;
  while (my $res = $self->{'db'}->select_rows($SQL, $self->{'recall_ibex'}, $self->{'site'}, 'A', $self->{'user'})) {
    $self->{'drug_display_args'}->{'checklist'}->{$res->{'dnum'}} = $res->{'name'};
    $RCS{$res->{'losecs'}} = $res;
    $self->{'ndcs'}->{$res->{'ndc'}} = 1;
    $res->{'name'} .= availability_info($res);
    push @ndcs, $res->{'ndc'};
  }

  $self->_build_drug_display();
  $self->_build_formulary();


  my %current_drug_info;
  foreach my $drug_info (@{$self->{'drugdb'}->get_drug_info_by_ndc(\@ndcs)}) {
    $current_drug_info{$drug_info->{'ndc'}} = $drug_info;
  }

  my (@recall_meds, @recall_non_meds);
  foreach my $sel ( sort { lc $a->{'name'} cmp lc $b->{'name'} } values %RCS ) {
    state $rx_count = 0;

    my $recall_id = IBEX::Drug::Order::RECALL_ORDER() . $self->{'recall_ibex'} . $rx_count;

    if (!$sel->{'multum'}) {
      $sel->{'brand'} = $sel->{'name'};
      $sel->{'dnum'} = 'nonmedical' . $recall_id;
      push @recall_non_meds, $sel;
      $rx_count++;
      next;
    }

    ## Use the current data from the drug database.  If we don't have data, don't show the drug
    next unless exists $current_drug_info{$sel->{'ndc'}};
    my @needed_current_data = ('dea_schedule', 'generic', 'rx_otc', 'route');
    @{$sel}{@needed_current_data} = @{$current_drug_info{$sel->{'ndc'}}}{@needed_current_data};

    if ($sel->{'ndc'}) {
      my @flags = $self->{'formulary'}->get_flags( $sel->{'ndc'} );
      if ($self->{'org'}->{'rxinpat'} eq 'Y' or $self->{'org'}->{'rxoutpat'} eq 'Y' or $self->{'org'}->{'rxpyxis'}  eq 'Y') {
        next unless   ($self->{'org'}->{'rxinpat'} eq 'Y' && $flags[0])
                   or ($self->{'org'}->{'rxoutpat'} eq 'Y' && $flags[1])
                   or ($self->{'org'}->{'rxpyxis'}  eq 'Y' && $flags[2]);
      }
      @{$sel}{'inpat','outpat','pyxis'} = @flags;
    }

    my $row_info = $self->drug_row_info(
      $sel, $sel->{'multum'} . '_' . $rx_count . '_' . IBEX::Drug::QuickListTab::RECALL_ID(),
      $recall_id,
      $recall_id . '-recall',
      $recall_id
    );

    push @{$row_info->{'hid_list'}}, {
      'name' => "recall$recall_id-$self->{'tab_id'}",
      'value' => join '|', @{$sel}{'name','multum','ndc','dnum','route','drugcat'},
    };

    push @recall_meds, $row_info;
    $rx_count++;
  }

  return (\@recall_meds, \@recall_non_meds);
}

## Method: _get_search_drugs
##
## Purpose: Get a list of drugs for a specific brand
##
## Parameters: None, but requires 'search' to be set
##
## Returns: An array of drug row information
sub _get_search_drugs {
  my $self = shift;
  my $exchange_search = shift;
  my $row_id = shift;
  my $type = shift;

  my @search_rows = sort { $a->{'brand'} cmp $b->{'brand'} || $a->{'dose_form'} cmp $b->{'dose_form'} || $a->{'strength'} cmp $b->{'strength'} } @{$self->{'drugdb'}->get_drug_info_by_brand($self->{'search'}, 'rx')};
  my @show_formulary_flags = @{$self->{'org'}}{@{IBEX::Formulary::FLAG_RX_DISP()}};
  $self->_build_formulary();

  #drug drug interaction - get all the ordered prescription drugs
  if ($exchange_search) {
    my @columns =
      qw( ibex site usr losecs sysdate chgdate status ndc name form_id drug_id drug_cat dose unit schedule
          dispense substitute refills notes short_notes opt_notes rcopia erx_event pharmacy dispense_unit erx_status
          ibex_dt dea_schedule pharmacy_note_prefix pharmacy_note order_number erx_ndc drug_form_id indication rxcui
          supervisor duration daily_med_mme ctl_sub_indication epcs_token erx_notification_id erx_deny_reason_code
          erx_deny_note erx_pdmp_code erx_state erx_fill from_erx_notification_id
      );

    my $cols = join( ',', @columns );
    my $sql = "SELECT $cols FROM ibex..rx WHERE ibex = ? AND usr = ? AND status = ? AND erx_status IN (?,?,?) AND erx_notification_id > ? ORDER BY sysdate DESC";
    my @sql_params = ($self->{'ibex'}, $self->{'user'}, 'A', 'S', 'V', 'U', '');
    my @change_orders;
    while (my $change_orders = $self->{'db'}->select_rows($sql, @sql_params)) {
      #ordered med info needed for allergy reaction/med interaction
      $change_orders->{'dnum'} = $change_orders->{'drug_id'};
      $self->{'drug_display_args'}->{'checklist_changed_drugs'}->{$change_orders->{'drug_id'}} = $change_orders->{'name'};
      push @change_orders, $change_orders;
    }
  }

  my @search_results;
  my $sel = 0;
  foreach my $row (@search_rows) {
    $row->{'doseform'} = $row->{'dose_form'};
    $row->{'name'} = $row->{'label'} = assemble_name($row) . availability_info($row);


    $row->{'icons'} = $self->{'formulary'}->get_icon_formulary($row->{'ndc'}, @show_formulary_flags);
    if ($self->{'can_erx'}) {
      if ( $self->{'has_epcs'} ) {
        my $id = ($exchange_search) ? ("$self->{'row_id'}-$row->{'ndc'}") : ("SR$self->{'row_id'}-$self->{'tab_id'}-$row->{'ndc'}" );
        $row->{'epcs'} =
          qq[<img width=18 height=18 title="Loading" id="epcs_icon$id" src="/rmi/images/progress_indicator.gif">] .
          qq[<img width="16" height="16" style="visibility: hidden" id="print$id" src="/rmi/images/Button_Printer.gif" complete="complete">].
          qq[<input type="hidden" name="epcs_print$id" id="epcs_print$id" value=0>];
      }
      if ($row->{'icons'} =~ /\S/) {
        $row->{'icons'} .= '&nbsp;'
      }
      $row->{'icons'} .= $self->_get_erx_icon($row->{'ndc'});
    }
    $row->{'dnum'} = $row->{'drug'};
    $row->{'erx_ndc'} = $self->{'drugdb'}->get_base_ndc($row->{'ndc'});

    push @search_results, $row;
    $self->{'ndcs'}->{$row->{'ndc'}} = 1;

    if ($exchange_search) {
      $self->{'drug_display_args'}->{'checklist_changed'}->{$row->{'drug'}} = $row->{'label'};
      $self->{'drug_display_args'}->{'checklist_changed_drugs'}->{$row->{'drug'}} = $row->{'label'};
    } else {
      $self->{'drug_display_args'}->{'checklist'}->{$row->{'drug'}} = $row->{'label'};
    }
    $sel++;
  }

  $self->_build_drug_display();
  ##all the results would have the same data, we just need to make the dropdown for the different ndcs
  my $select_id = $row_id || 'SR';
  my $drug_id = $row_id || 'SR';
  my $override_id = ($type eq 'rxchange' || $type eq 'refill') ? $row_id : 'SO';  
  my $key =  $row_id || 'SR';
  
  #my $row_data = $self->drug_row_info($search_results[0], 'SR', 'SR', 'SO', 'SR');
  my $row_data = $self->drug_row_info($search_results[0], $select_id, $drug_id, $override_id, $key);
  $row_data->{'search_results'} = \@search_results;
  # All selectable drugs for a brand name are the same category. This is not formulary dependent.
  if (@search_results) {
#    $row_data->{'drugcat'} = $self->{'drugdb'}->get_categories({ 'subcat' => $search_results[0]->{'drugcat'} })->{'cat'};
  }
  return $row_data;
}

## Method: _init
##
## Purpose: Initialize the object
##
## Parameters: A hash ref of parameters (keys defined in the PARAMS constant)
##
## Returns: None
sub _init {
  my $self = shift;
  my $params = shift;

  foreach my $param (@{PARAMS()}) {
    $self->{$param} = $params->{$param} if defined $params->{$param};
  }

  my $patient = $self->{'patient'};
  die 'Patient info missing' unless ref $patient eq 'IBEX::Patient';
  die 'MasterPage object missing' unless ref($self->{'mp'}) =~ /^IBEX::MasterPage/;

  $self->{'ibex'} = $patient->ibex();

  my $mp = $self->{'mp'};
  $self->{'site'} = $mp->site();
  $self->{'org'} = $mp->org->get_all_fields();

  $self->{'drugdb'} = IBEX::DrugDB->new( $self->{'org'}, $self->{'db'} );

  $self->{'display_dosing_prog'} = $mp->org->org_options()->get_option(IBEX::OrgOptions::DOSING_DECISION_SUPPORT()) eq IBEX::OrgOptions::YES() ? 'ibex7d.ibx' : 'ibex5u.ibx';

  $self->{'drug_display_args'} = {
    'db'            => $self->{'db'},
    'style'         => 'table',
    'table_width'   => 3,
    'ibex'          => $self->{'ibex'},
    'org'           => $self->{'org'},
    'drs'           => $mp->drs->get_all_fields(),
    'pat'           => $patient->get_all_fields(),
    'site'          => $patient->get_field('site'),
    'rx_hold_check' => 1,
    'target'        => PRESCRIPTION,
    'medrec'        => $patient->get_field('medrec'),
    'checklist'     => {},
    'checklist_requested' => {},
    'checklist_changed' => {},
  };

  if ($self->{'recall_ibex'}) {
    $self->{'type'} = TYPE_RECALL;
  }
  elsif ($self->{'ndc'}) {
    $self->{'type'} = TYPE_NDC;
  }
  elsif ($self->{'search'}) {
    $self->{'type'} = TYPE_SEARCH;
    if ($self->{'tab_id'} == 6) {
      $self->{'type'} = TYPE_ERX_CHANGE_SEARCH; #8
    }
    if ($self->{'tab_id'} == 8) {
      $self->{'type'} = TYPE_ERX_REFILL_SEARCH; #11
    }
  }
  elsif ($self->{'erx_failures'}) {
    $self->{'type'} = TYPE_ERX_FAILURE;
  }
  elsif ($self->{'erx_changes'}) {
    $self->{'type'} = TYPE_ERX_CHANGE;
  }
  elsif ($self->{'erx_refills'}) {
    $self->{'type'} = TYPE_ERX_REFILL;
  }
  elsif ($self->{'tab_id'} == IBEX::Drug::QuickListTab::NON_MEDICATION_ID()) {
    $self->{'type'} = TYPE_NON_MED;
  }
  else {
    $self->{'type'} = TYPE_QUICK_LIST;
  }

  ## If you're making the object, you need the display, so let's build it!
  $self->_build_display();

  return;
}

## Method: _process_quick_list_tab
##
## Purpose: Process the data for a quick list tab
##
## Parameters: 0+ - an array of drug data for the tab
##
## Returns: An array of drug row information
sub _process_quick_list_tab {
  my $self = shift;

  my @tabs = @_;
  my @ql_drugs;

  my $med_ind_actions = IBEX::Indication::Actions->new($self->{'org'});
  my $medication_indication_list = $med_ind_actions->get_medication_indication_list();
  my $di_obj = IBEX::DataItems->new({'site'=>$self->{'site'}, 'db'=>$self->{'db'}, 'page'=>IBEX::DataItems::PRESCRIPTIONS()});
  my $data_items = $di_obj->get_hash();

  foreach my $drug_data (@tabs) {
    state $rx_count = 0;
    if (exists $drug_data->{'drug_group'}) {
      my @drug_info;

      # all interaction information for the group can be derived from the 1st entry
      $drug_data->{'dnum'} = ( @{ $drug_data->{'drug_group'} } )[0]->{'dnum'};
      my $group_info = $self->drug_row_info(
        $drug_data,
        $drug_data->{'multum'} . '_' . $rx_count,
        IBEX::Drug::Order::RXL_GROUP_ORDER() . $drug_data->{'num'} . '_' . $rx_count,
        IBEX::Drug::Order::RXL_GROUP_ORDER() . $rx_count . '-' . $self->{'tab_id'},
        IBEX::Drug::Order::RXL_GROUP_ORDER(),
      );
      $group_info->{'name'} = $drug_data->{'name'};   # Apply the Group Name

      foreach my $drug ( @{ $drug_data->{'drug_group'} } ) {
        unless ($drug->{'name'}) { # re-create name if this is an obsolete drug
          $drug->{'doseform'} =~ s/\s*$//;
          $drug->{'name'} = join ' : ', $drug->{'brand'}, $drug->{'doseform'}, $drug->{'strength'}, $drug->{'route'};
        }
        my @icon_info;
        foreach ( @{ $self->{'formulary'}->get_icon_info($drug->{'ndc'}) } ) {
          next unless $self->{'org'}->{'rx_' . $_->{'type'} . '_icon'} eq 'Y';
          push @icon_info, "$_->{'src'}^$_->{'reason'}^$_->{'title'}";
        }
        my $icons = join ':', @icon_info;

        push @drug_info, {
          'ibex' => $self->{'ibex'},
          'site' => $self->{'site'},
          'ndc' => $drug->{'ndc'},
          'erx_ndc' => $self->{'drugdb'}->get_base_ndc($drug->{'ndc'}),
          'multum' => $drug->{'multum'},
          'color' => $group_info->{'color'},
          'drugId' => "3$drug->{'num'}-$self->{'tab_id'}",
          'drugName' => $drug->{'name'},
          'doseform' => $drug->{'doseform'},
          'route' => $drug->{'route'},
          'disp' => $drug->{'dispense'},
          'quan' => $drug->{'qty'},
          'unit' => $drug->{'unit'},
          'unitName' => IBEX::AlgMed::get_medication_unit_name($drug->{'unit'}, $self->{'site'}, $self->{'db'}),
          'dispUnit' => $drug->{'dispense_unit'} || '',
          'dispUnitName' => IBEX::AlgMed::get_medication_unit_name($drug->{'dispense_unit'}, $self->{'site'}, $self->{'db'}),
          'schd' => $drug->{'schedule'},
          'schdName' => IBEX::AlgMed::get_prescription_schedule_name($drug->{'schedule'}, $self->{'site'}, $self->{'db'}),
          'icons' => $icons,
          'notes' => $drug->{'notes'},
          'route' => $drug_data->{'route'},
          'rteId' => $drug_data->{'route'},
          'dea_schedule' => $drug->{'dea_schedule'},
          'indReq' => $data_items->{IBEX::DataItems::INDICATION()} eq 'R', # used ?
          'indShow' => exists $medication_indication_list->{$drug->{'drugcat'}},
          'csShow' => $data_items->{IBEX::DataItems::CS_INDICATION()} ne 'A',
        };
      }
      $group_info->{'drug_info'}  = \@drug_info;
      $group_info->{'drug_group'} = $drug_data->{'drug_group'};
      $group_info->{'dea_schedule'} = ( @{ $drug_data->{'drug_group'} } )[0]->{'dea_schedule'};
      push @ql_drugs, $group_info;
    }
    else {
      push @ql_drugs, $self->drug_row_info(
        $drug_data,
        $drug_data->{'multum'} . '_' . $rx_count . '_' . $self->{'tab_id'},
        IBEX::Drug::Order::RXL_DRUG_ORDER() . $drug_data->{'num'},
        IBEX::Drug::Order::RXL_DRUG_ORDER() . $drug_data->{'num'} . '-' . $self->{'tab_id'},
        IBEX::Drug::Order::RXL_DRUG_ORDER()
      );
    }
    $rx_count++;
  }

  return @ql_drugs;
}

1;
