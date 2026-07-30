use strict;

## Package: IBEX::CodeShare
##
## Purpose: Load the code share settings for a site
##
## Methods: new
##          error
##          get_all_cs
##          get_cs_site
##          update
##          update_multiple
##
## Tests:
package IBEX::CodeShare;

## List the different code share types
use constant {
  ADMISSION_REQUEST => 'adm_req',
  ADDRESS_BOOK => 'address_book',
  ADDRESS_BOOK_TYPE => 'address_book_type',
  ALLERGY_PICK_LIST => 'alg_pick_list',
  ALLERGY_REACTION => 'alg_reaction',
  ALLERGY_SEVERITY => 'alg_severity',
  ALLERGY_SOURCE => 'alg_source',
  AMBULANCE => 'ambulance',
  BILLING_STATUS => 'bill_status',
  BIOSURVEILLANCE => 'biosurveillance',
  CALL_BACK => 'call_back',
  CAREBRIDGE_OVERRIDE => 'carebridge_override',
  CHARTING => 'charting',
  CODING_MODIFIER => 'hcpcs',
  COMMENT    => 'comment',
  COMPLAINT => 'complaint',
  CONDITION => 'condition',
  COORDINATION_BOARD => 'coordboard',
  CURRENT_MEDS_PICK_LIST => 'current_meds_pick_list',
  CUSTOM_INDICATORS => 'indicators',
  DCI_SPECIAL_INSTRUCTIONS => 'dci',
  DEPARTMENT => 'order_dept',
  DISPO     => 'dispo',
  DISPO_TRANSPORT => 'dispo_trans',
  DURATION_OVERRIDE => 'duration_override',
  ETHNICITY => 'ethnicity',
  FLOWSHEET => 'flowsheet',
  FOLLOW_UP => 'follow_up',
  FORMULARY => 'formulary',
  GENDER_IDENTITY => 'gender_identity',
  IMAGE_TITLE => 'image_title',
  INTERACTION_OVERRIDE => 'interact_over',
  LANGUAGE  => 'language',
  LEVEL_OVERRIDE => 'lvl_override',
  MED_INDICATION => 'med_indication',
  MED_RIGHTS => 'med_rights',
  MEDICATION_ROUTE => 'med_route',
  MEDICATION_SCHEDULE => 'med_sched',
  MEDICATION_UNIT => 'med_unit',
  MEDSVC_CUSTOM_ACTION => 'medsvc_custom_action',
  OCCUPANCY_STATUS => 'occ_status',
  PAYMENT   => 'pay',
  PHARMACY_CATEGORY => 'pharm_cat',
  PROBLEM_LIST_STATUS => 'problem_list_status',
#  PROTOCOLS => 'protocols', ### Will Uncomment this line in Durango ###
  RACE      => 'race',
  RESULTS_DX => 'result_dx',
  ROLE => 'role',
  RX_SCHEDULE => 'rx_sched',
  SERVICE => 'service',
  SEXUAL_ORIENTATION => 'sexual_orientation',
  TIMER      => 'timer',
  TRIAGE    => 'triage',
  TRIAGE_TRANSPORT => 'triage_trans',
  URGENCY => 'urgency',
};

## Method: new
##
## Purpose: create a new IBEX::CodeShare object
##
## Parameters: 0 - an IBEX::DB object
##             1 - the current site
##
## Returns: an IBEX::CodeShare object
sub new {
  my $class = shift;
  my $db = shift;
  my $site = shift;

  my $self = bless {'db' => $db, 'site' => $site}, $class;

  return $self;
}

## Method: error
##
## Purpose: get the last error the object had
##
## Parameters: None
##
## Returns: a string of the last error
sub error {
  my $self = shift;
  return $self->{'error'};
}

## Method: get_all_cs
##
## Purpose: get all of the code share settings for a site
##
## Parameters: None
##
## Returns: a hash ref with the the keys being the code share setting
##          and the values being the code share site
sub get_all_cs {
  my $self = shift;

  my %code_share;
  while (my $res = $self->{'db'}->select_rows('select cs_site, cs_name from code_share where site = ?', $self->{'site'})) {
    $code_share{$res->{'cs_name'}} = $res->{'cs_site'};
  }

  return \%code_share;
}

## Method: get_cs_site
##
## Purpose: get the code share site for a specific setting
##
## Parameters: 0 - a code share setting
##
## Returns: the site the code share points to
sub get_cs_site {
  my $self = shift;
  my $cs_name = shift;

  return $self->{'db'}->select_row('select cs_site from code_share where cs_name = ? and site = ?', $cs_name, $self->{'site'})->{'cs_site'} || $self->{'site'};
}

## Method: update
##
## Purpose: update a code share setting
##
## Parameters: 0 - the code share setting getting update
##             1 - the site the code share setting is getting updated to
##
## Returns: a boolean indicating whether the setting was updated or not
sub update {
  my $self = shift;
  my $cs_name = shift;
  my $cs_site = shift;

  unless ($self->{'db'}->execute_sp('pc_code_share_update', {'site' => $self->{'site'}, 'cs_name' => $cs_name, 'cs_site' => $cs_site})) {
    $self->{'error'} = $self->{'db'}->error();
    return;
  }

  return 1;
}

## Method: update_multiple
##
## Purpose: Update multiple code share settings at once
##
## Parameters: a hash with the keys being the code share settings and the values being the sites
##
## Returns: a boolean indicating whether or not the updates were successful
sub update_multiple {
  my $self = shift;
  my $updates = shift;

  my $current_settings = $self->get_all_cs();

  my $ret = 1;
  ## Loop through the new settings, but let's skip the ones that aren't changing at all
  foreach my $cs_name (keys %{$updates}) {
    next if $current_settings->{$cs_name} == $updates->{$cs_name};
    $ret &&= $self->update($cs_name, $updates->{$cs_name})
  }
  return $ret;
}

1;
