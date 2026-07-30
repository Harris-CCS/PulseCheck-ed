## Package: IBEX::Medication
##
## Purpose: Class encapsulates a medication and it's components
##          When used with the new() constructor, this class is generic and can be used for representing a medication no matter what it's storage
##          For example, we can use this class for the list of medications for the site as well as the the list of medications for the patient.
##          In order to order a medication from the site list for the patient, create this object then use IBEX::MED_ORDERS::add_order to add it to the patient of interest
##
## Methods: new
##          ack
##          add_component
##          AUTOLOAD
##          cancel
##          clear_stop
##          delete
##          DESTROY
##          get_ack_data
##          get_ack_time
##          get_cancel_data
##          get_cancel_time
##          get_combo_name
##          get_components
##          get_delete_data
##          get_delete_time
##          get_dose_unit_description
##          get_drug_info_from_brand
##          get_drug_info_from_multum
##          get_drug_info_from_ndc
##          get_drug_obsolete
##          get_full_name
##          get_give_data
##          get_give_time
##          get_hold_data
##          get_hold_time
##          get_med_name
##          get_med_notes
##          get_med_indication
##          get_med_indication_description
##          get_med_time_description
##          get_name
##          get_printed_name
##          get_printed_unit_description
##          get_rate_unit_description
##          get_route_description
##          get_schedule_description
##          get_unit_description
##          get_indication_description
##          get_discontinue_data
##          get_discontinue_time
##          give
##          hold
##          discontinue
##          is_acknowledged
##          is_active
##          is_cancelled
##          is_combo
##          is_deleted
##          is_drug
##          is_freetext
##          is_given
##          is_on_hold
##          is_on_discontinue
##          load_component
##          load_from_group
##          load_from_patient
##          load_from_quick_list
##          load_quick_list
##          save
##          set_iv_type
##          set_name
##          set_route
##          set_indication
##          stop
##          unhold
##          discontinued
##          _get_field
##          _get_time
##          _set_cache
##          _set_field
##          _set_inactive
##          _unbind
##
##
## Tests:
##
## Notes: set methods -
##          setting a field causes that field to automatically be updated in both the object and the database.
##          You don't need to call save() to store the set_field changes in the database
##          The object can thus be bound to the database.
##          set fields return $self on success so they can be chained together
package IBEX::Medication;
use strict;

use parent 'IBEX::Medication::Common';

use DBI;
use IBEX::DataItems;
use IBEX::DrugDB;
use IBEX::Medication::Actions;
use IBEX::Time;

use vars qw/$AUTOLOAD/;
use constant MED_FIELDS => qw(type status name route unit schedule dose iv_type iv_site iv_location exclude_usr stop_date stop_sysdate stop_usr med_time med_repeat med_notes order_date ack_date hold_date hold_sysdate unhold_date unhold_sysdate cancel_date cancel_sysdate delete_date give_date give_sysdate order_for_usr order_usr ack_usr hold_usr unhold_usr cancel_usr delete_usr give_usr med_barcode authentication discontinue_date discontinue_sysdate discontinue_usr discontinued_date discontinued_sysdate discontinued_usr rate rate_unit product_code procedure_code indication combo);
use constant AUTO_SET => qw(unit schedule dose iv_type iv_site exclude_usr iv_location stop_usr stop_date stop_sysdate med_time med_repeat med_notes med_barcode order_for_usr order_usr type status give_date rate rate_unit);
use constant AUTO_GET => (AUTO_SET, qw(losecs route order_date procedure_code product_code indication));

use constant MED_FIELDS_SQL_TYPE => {
  'site' => DBI::SQL_TINYINT,
  'ibex' => DBI::SQL_CHAR,
  'type' => DBI::SQL_CHAR,
  'status' => DBI::SQL_CHAR,
  'name' => DBI::SQL_VARCHAR,
  'route' => DBI::SQL_VARCHAR,
  'unit' => DBI::SQL_VARCHAR,
  'schedule' => DBI::SQL_CHAR,
  'dose' => DBI::SQL_VARCHAR,
  'iv_type' => DBI::SQL_VARCHAR,
  'iv_site' => DBI::SQL_INTEGER,
  'iv_location' => DBI::SQL_VARCHAR,
  'exclude_usr' => DBI::SQL_INTEGER,
  'stop_date' => DBI::SQL_CHAR,
  'stop_sysdate' => DBI::SQL_CHAR,
  'stop_usr' => DBI::SQL_INTEGER,
  'med_time' => DBI::SQL_VARCHAR,
  'med_repeat' => DBI::SQL_VARCHAR,
  'med_notes' => DBI::SQL_VARCHAR,
  'order_date' => DBI::SQL_CHAR,
  'ack_date' => DBI::SQL_CHAR,
  'hold_date' => DBI::SQL_CHAR,
  'hold_sysdate' => DBI::SQL_CHAR,
  'unhold_date' => DBI::SQL_CHAR,
  'unhold_sysdate' => DBI::SQL_CHAR,
  'cancel_date' => DBI::SQL_CHAR,
  'cancel_sysdate' => DBI::SQL_CHAR,
  'delete_date' => DBI::SQL_CHAR,
  'give_date' => DBI::SQL_CHAR,
  'give_sysdate' => DBI::SQL_CHAR,
  'order_for_usr' => DBI::SQL_INTEGER,
  'order_usr' => DBI::SQL_INTEGER,
  'ack_usr' => DBI::SQL_INTEGER,
  'hold_usr' => DBI::SQL_INTEGER,
  'unhold_usr' => DBI::SQL_INTEGER,
  'cancel_usr' => DBI::SQL_INTEGER,
  'delete_usr' => DBI::SQL_INTEGER,
  'give_usr' => DBI::SQL_INTEGER,
  'med_barcode' => DBI::SQL_VARCHAR,
  'authentication' => DBI::SQL_CHAR,
  'discontinue_date' => DBI::SQL_CHAR,
  'discontinue_sysdate' => DBI::SQL_CHAR,
  'discontinue_usr' => DBI::SQL_INTEGER,
  'discontinued_date' => DBI::SQL_CHAR,
  'discontinued_sysdate' => DBI::SQL_CHAR,
  'discontinued_usr' => DBI::SQL_INTEGER,
  'rate' => DBI::SQL_VARCHAR,
  'rate_unit' => DBI::SQL_VARCHAR,
  'product_code' => DBI::SQL_INTEGER,
  'procedure_code' => DBI::SQL_INTEGER,
  'indication' => DBI::SQL_VARCHAR,
  'combo' => DBI::SQL_VARCHAR,
};

use constant {
  ACTIVE   => 'A',
  INACTIVE => 'I',
  DRUG_EQUIVALENT_AVAILABLE => 'Drug is obsolete - an equivalent is available',
  DRUG_BRAND_MATCH_AVAILABLE => 'Drug is obsolete - other forms of this brand are available',
  DRUG_NO_LONGER_AVAILABLE => 'Drug no longer available',

  ACK_TITLE    => 'Acknowledge',
  CANCEL_TITLE => 'Cancel',
  DELETE_TITLE => 'Delete',
  COSIGN_TITLE => 'Co-sign',
  GIVE_TITLE   => 'Give',
  HOLD_TITLE   => 'Hold',
  ORDER_TITLE  => 'Order',
  REPEAT_TITLE => 'Repeat',
  UNHOLD_TITLE => 'Unhold',
  DISCONTINUE_TITLE => 'Discontinue',
  DISCONTINUED_TITLE => 'Discontinued',

  TYPE_COMBO => 'C',
  TYPE_MEDICATION => 'M',
  TYPE_FREE_TEXT => 'F',
  TYPE_IV => 'I',
  TYPE_IV_BASE => 'B',
};

our (%ndc_swaps, %multum_denorm, %multum_ndcdnum);

# information needed to populate a medication from a Quick List entry
our %rxl_obj_map = (
                     'ndc'      => 'ndc',
                     'strength' => 'dose',
                     'unit'     => 'unit',
                     'route'    => 'route',
                     'notes'    => 'med_notes',
                     'schedule' => 'schedule',
                     'repeat'   => 'med_repeat'
                   );

# Used to increment losecs each time save() is called in case the routine is
# called twice in the same second.
our $losecs_offset;

#status get methods
#all return a list of (date, user, optional system date) or undef on the status not being set via one of the is_* methods

## Method: new
##
## Purpose: make a new blank IBEX::Medication
##
## Parameters: 0 - database handle (will be converted into IBEX::DB handle)
##             1 - $USER
##             2 - $SITE
##             3 - optional flag to tell this object not to call wlr on save error
##
## Returns: a new IBEX::Medication object
sub new {
  my ( $class, $db, $user, $org, $no_wlr ) = @_;
  if ( !$db ) {
    die "Bad parms for " . __PACKAGE__ . "::new";
  }
  unless (ref $org eq 'IBEX::Org') {
    require IBEX::Org;
    $org = IBEX::Org->new($org || $IBEX::AUTH::USER_SITE);
  }

  my $site =  $org->get_field('site');
  my $self =  bless {
    'db'         => $db,
    'components' => [],
    'order_usr'  => int( $user ),
    'drug_db'    => IBEX::DrugDB->new($org, $db),
    'status'     => ACTIVE,
    'site'       => $site,
    'order_date' => IBEX::Time::timestamp(),
    'no_wlr'     => $no_wlr,
    'org'        => $org
  }, (ref $class || $class);

  $self->_init($db, $site);
  return $self;
}

## Method: ack
##
## Purpose: trigger a medication to be acknowledged by a user
##
## Parameters: 0 - num of user acknowledging the order
##
## Returns: true on success
sub ack {
  my $self = shift;
  my $user = shift;

  return !$self->is_acknowledged() && $self->_set_field('ack_date' => IBEX::Time::timestamp(), 'ack_usr'  => $user);
}

## Method: add_component
##
## Purpose: add a IBEX::Medication::Component object to this IBEX::Medication
##
## Parameters: 0 - IBEX::Medication::Component object
##
## Returns: true on success
##
## Notes: This is usually done after having just created a new one
sub add_component {
  my $self = shift;
  my $component = shift;
  if (ref $component && $component->isa('IBEX::Medication::Component')) {
    $component->_set_ref_to_route( \$self->{'route'} );
    $component->_unbind(); #in case used on different order or patient, helps make the object re-usable
    $component->{'site'} = $self->{'site'};
    push @{ $self->{'components'} }, $component;
    if ( $self->{'losecs'} ) {
      #commit to disk if bound to disk
      return $self->save($self->{'ibex'}, $self->{'site'}, $self->{'losecs'});
    }
    else {
      return 1;
    }
  }
  return;
}

## Method: cancel
##
## Purpose: trigger a medication to be canceled
##
## Parameters: 0 - the num of the user canceling the med
##             1 - chart entry data string formatted for field 4 of the chart
##
## Returns: true on success
sub cancel {
  my $self = shift;
  my ( $user, $entry_date ) = @_;

  if ( !$self->is_cancelled() && $self->is_active() ) {
    my $now  = IBEX::Time::timestamp();
    $entry_date ||= $now;
    if (
         $self->_set_field(
                            cancel_usr     => $user,
                            cancel_date    => $entry_date,
                            cancel_sysdate => $now
                          )
       )
    {
      $self->_set_inactive();
      return 1;
    }
  }
  return;
}

## Method: clear_stop
##
## Purpose: clear a medication stop time
##
## Parameters: None
##
## Returns: None
sub clear_stop {
  my $self = shift;
  $self->_set_field(
                     stop_usr     => 0,
                     stop_date    => '',
                     stop_sysdate => '',
                     iv_edit      => ( $self->{'stop_date'} ? 'E' : 'S' ),
                   );
  return;
}

## Method: custom_action
##
## Purpose: trigger a custom action
##
## Parameters: 0 - $USER that is holding the medication
##             1 - chart entry data string formatted for field 4 of the chart
##
## Returns: true on success
sub custom_action {
  my $self = shift;
  my $user = shift;
  my $action = shift;
  my $entry_date = shift;

  if (!$self->get_custom_action($action->{'code'})) {
    my $date = IBEX::Time::timestamp();
    $entry_date = $entry_date || $date;
    my $fields = {
      'site'        => $self->{'site'},
      'ibex'        => $self->{'ibex'},
      'losecs'      => $self->{'losecs'},
      'code'        => uc($action->{'code'}),
      'description' => $action->{'description'},
      'verbiage'    => $action->{'verbiage'},
      'color'       => $action->{'color'},
      'entry_user'  => $user,
      'entry_date'  => $entry_date,
      'sysdate'     => $date,
    };
    my @keys = keys %{$fields};

    my $db = $self->{'db'};
    $db->execute('BEGIN TRANSACTION custom_action');
    my $sql = 'INSERT INTO med_actions ('.join(',', @keys).') VALUES ('.join(',', (('?') x @keys)).')';
    my $res = $db->execute($sql, @{$fields}{@keys});

    if (my $error = $db->error()) {
      require IBEX::Utils;
      IBEX::Utils::dtfl( $sql . ' - ' . join ( ',', map {"'$_'"} @{$fields}{@keys} ), $error, IBEX::Utils::get_root(), $self->{'site'} );
      $db->execute('ROLLBACK TRANSACTION custom_action');
      IBEX::Utils::wlr( 'F' ) if ($IBEX::AUTH::USER && !$self->{'no_wlr'});
      return 0;
    }

    $db->execute('COMMIT TRANSACTION custom_action');
    $self->get_custom_actions()->{$action->{'code'}} = $fields;

    return $res;
  }
  return;
}

## Method: delete
##
## Purpose: trigger a medication to be deleted
##
## Parameters: 0 - the user who is deleting the entry
##             1 - chart entry data string formatted for field 4 of the chart
##
## Returns: true on success
sub delete {
  my $self     = shift;
  my $user = shift;

  if (!$self->is_deleted() && $self->is_active() && $self->_set_field('delete_date' => IBEX::Time::timestamp(), 'delete_usr'  => $user)) {
    $self->_set_inactive();
    return 1;
  }
  return;
}

## Method: DESTROY
##
## Purpose: Clear out the components and any caching
##
## Parameters: None
##
## Returns: the result of _object_destroy
sub DESTROY {
  my $self = shift;
  $self->{'components'} = (); # Allow the Component DESTROY method to work
  return $self->_object_destroy();
}

## Method: get_ack_data
##
## Purpose: Get the acknowledge date and the acknowledge user
##
## Parameters: None
##
## Returns: the ack_date and ack_user
sub get_ack_data {
  my $self = shift;
  if ($self->is_acknowledged()) {
    return ($self->{'ack_date'}, $self->{'ack_usr'});
  }
  return;
}

## Method: get_ack_time
##
## Purpose: Get the acknowledge
##
## Parameters: None
##
## Returns: The time from triage to the acknowledgement
sub get_ack_time {
  my $self = shift;
  return $self->_get_time('ack');
}

# Method:  get_all_users
# Purpose: return all users that performed an action
# Params:  none
# Returns: arrayref of users
sub get_all_users {
  my $self = shift;

  my %users;
  foreach my $field (MED_FIELDS) {
    if ($field =~ /_usr$/ && (my $user = $self->{$field})) {
      $users{$user} = 1;
    }
  }
  foreach my $action (values %{$self->get_custom_actions()}) {
    $users{$action->{'entry_user'}} = 1;
  }
  my @users = keys %users;
  return \@users;
}

## Method: get_cancel_data
##
## Purpose: Get the cancel date and cancel user
##
## Parameters: None
##
## Returns: An array of the cancel date and cancel user
sub get_cancel_data {
  my $self = shift;
  if ($self->is_cancelled()) {
    return ( $self->{'cancel_date'}, $self->{'cancel_usr'} );
  }
  return;
}

## Method: get_cancel_time
##
## Purpose: Get the time from triage to the med being canceled
##
## Parameters: None
##
## Returns: The time (in seconds) from triage to the cancellation
sub get_cancel_time {
  my $self = shift;
  $self->_get_time('cancel');
}

## Method: get_combo_name
##
## Purpose: get the name of the drug in the form for when it is a combo drug
##
## Parameters: None
##
## Returns: string name and other fields for combo display of drug
sub get_combo_name {
  my $self = shift;
  return $self->get_name() . ' : ' . $self->get_dose_unit_description() . ' : ' . $self->get_route_description();
}

## Method: get_components
##
## Purpose: return a list of IBEX::Medication::Component objects that make up this IBEX::Medication
##
## Parameters: None
##
## Returns: list of IBEX::Medication::Component objects
sub get_components {
  my $self = shift;
  if ( $self->is_combo() ) {
    foreach my $comp ( @{ $self->{'components'} } ) {
      $comp->{'is_combo'} = 1;
    }
  }
  return @{ $self->{'components'} };
}

# Method:  get_custom_action
# Purpose: get custom action
# Params:  0: custom code
# Returns: hashref of custom action if found
sub get_custom_action {
  my $self = shift;
  my $code = shift;

  my $actions = $self->get_custom_actions();
  if (my $action = $actions->{$code}) {
    return $action;
  }
  return;
}

# Method:  get_custom_action_by_color
# Purpose: get the newest custom action that has the requested color
# Params:  0: color code
# Returns: hashref of custom action if found
sub get_custom_action_by_color {
  my $self = shift;
  my $color = shift;

  my $action;
  my $actions = $self->get_custom_actions();
  foreach my $a (values %{$actions}) {
    if ($color eq $a->{'color'} && $a->{'entry_date'} > $action->{'entry_date'}) {
      $action = $a;
    }
  }
  return $action;
}

# Method:  get_custom_actions
# Purpose: get custom actions
# Params:  none
# Returns: hashref of custom actions
sub get_custom_actions {
  my $self = shift;

  if (!$self->{'custom_actions'}) {
    $self->load_custom_actions();
  }
  return $self->{'custom_actions'};
}

## Method: get_delete_data
##
## Purpose: Get the delete date and cancel user
##
## Parameters: None
##
## Returns: An array of the delete date and cancel user
sub get_delete_data {
  my $self = shift;
  if ( $self->is_deleted() ) {
    return ($self->{'delete_date'}, $self->{'delete_usr'});
  }
  return;
}

## Method: get_delete_time
##
## Purpose: Get the time from triage to the med being deleted
##
## Parameters: None
##
## Returns: The time (in seconds) from triage to the deletion
sub get_delete_time {
  my $self = shift;
  return $self->_get_time('delete');
}

## Method: get_dose_unit_description
##
## Purpose: Get the description for the dose
##
## Parameters: None
##
## Returns: the unit for the dose
sub get_dose_unit_description {
  my $self = shift;
  my $dose_unit = $self->{'dose'} || $self->{'default_dose'};
  $dose_unit = '*' if $dose_unit !~ /\S/;
  if ($self->{'unit'} || $self->{'default_unit'}) {
    $dose_unit .= ' ' . ($self->{'printed_unit'} ? $self->get_printed_unit_description() : $self->get_unit_description())
  }
  return $dose_unit;
}

## Method: get_drug_info_from_brand
##
## Purpose: Get information on the drug based on the brand
##
## Parameters: 0 - the brand to get info on
##
## Returns: the drug information
sub get_drug_info_from_brand {
  my $self = shift;
  my $brand = shift;

  return $multum_denorm{'brand'}{$brand} if exists $multum_denorm{'brand'}{$brand};

  my $res = $self->{'drug_db'}->get_drug_info_by_brand($brand)->[0] || {};
  $multum_denorm{'brand'}{$brand} = $res;
  return $res;
}

## Method: get_drug_info_from_multum
##
## Purpose: Get information on the drug based on the multum number
##
## Parameters: 0 - the multum number to get info on
##
## Returns: the drug information
sub get_drug_info_from_multum {
  my $self = shift;
  my $multum = shift;

  return $multum_denorm{'multum'}{$multum} if exists $multum_denorm{'multum'}{$multum};

  my $res = $self->{'drug_db'}->get_drug_info_by_formulation_id($multum)->[0] || {};
  $multum_denorm{'multum'}{$multum} = $res;
  return $res;
}

## Method: get_drug_info_from_ndc
##
## Purpose: Get information on the drug based on the ndc
##
## Parameters: 0 - the brand to get info on
##
## Returns: the drug information
sub get_drug_info_from_ndc {
  my $self = shift;
  my $ndc = shift;

  return $multum_denorm{'ndc'}{$ndc} if exists $multum_denorm{'ndc'}{$ndc};

  my $res = $self->{'drug_db'}->get_drug_info_by_ndc([$ndc])->[0] || {};
  my $info = $self->{'db'}->select_row('SELECT TOP 1 * FROM QCPR_product WHERE site=? AND primary_drug_id=?', $self->{'site'}, $ndc);
  $res->{'product_name'} = $info->{'product_name'};
  $res->{'product_code'} = $info->{'product_code'};
  $multum_denorm{'ndc'}{$ndc} = $res;
  return $res;
}

## Method: get_drug_obsolete
##
## Purpose: determine if a drug is obsolete and get a message about alternatives
##
## Parameters: 0 - an ndc to check
##             1 - the quick list row data
##             2 - component information
##
## Returns: 0 - a message about the drug's obsolete status and alternatives
##          1 - a message about whether or not it can still be ordered
##          2 - the strength of the equivalent
sub get_drug_obsolete {
  my $self = shift;
  my ($ndc, $rxl, $comp) = @_;

  my ($obsolete, $cant_order, $strength);
  if (($rxl->{'multum'} ne ($comp->{'multum'} || $comp->{'drug_id'}) && $rxl->{'multum'} ne $comp->{'form_id'}) || ($rxl->{'brand'} ne ($comp->{'brand'} || $comp->{'brand_name'}) && $rxl->{'brand'} ne $comp->{'long_brand'})) {
    ##recycled NDC or changed name
    my $res = $self->get_drug_info_from_multum($rxl->{'multum'});
    if ( $res->{'ndc'} ) {
      $obsolete = DRUG_EQUIVALENT_AVAILABLE;
    }
    else {
      $res = $self->get_drug_info_from_brand($rxl->{'brand'});
      if ( $res->{'ndc'} ) {
        $obsolete = DRUG_BRAND_MATCH_AVAILABLE;
      }
      else {
        $cant_order = DRUG_NO_LONGER_AVAILABLE;
      }
    }
  }
  elsif (!($comp->{'multum'} || $comp->{'drug_id'})) {
    # Check to see if the quick list can name an alternative order by brand name
    my $res = $self->get_drug_info_from_brand($rxl->{'brand'});
    if ( !$res->{'ndc'} ) {
      $cant_order = DRUG_NO_LONGER_AVAILABLE;
    }
    else {
      $obsolete = DRUG_BRAND_MATCH_AVAILABLE;
      $strength = $comp->{'drug_strength'};
    }
  }
  elsif ( $comp->{'equivalent'} ) {
    $obsolete = DRUG_EQUIVALENT_AVAILABLE;
    $strength = $comp->{'drug_strength'};
  }

  return ($obsolete, $cant_order, $strength);
}

## Method: get_full_name
##
## Purpose: combo and free text and labeled by the user themselves
##          single meds derive the medication name from its component
##
## Parameters: 0 - a flag indicating dose should not be included in the name
##             1 - hash ref or string of options
##               - active_name = include the active name of the first component
##               - no_dose - don't include the dose and route
##               - parts - return an array with the name and dose/route
##
## Returns: string name including the form, strength and ordered dosage/route in the short form of the names
sub get_full_name {
  my $self    = shift;
  my $option = shift || {};

  if (ref $option eq ref '') {
    $option = {$option => 1};
  }

  my $info;
  my $name  = $self->get_med_name() || $self->get_name(); # data from - group || med
  my $dose  = $self->get_dose_unit_description();
  my $route = $self->get_route_description();
  my $strength_form;
  my $active_name;
  unless ( $self->is_combo() || $self->is_freetext ) {
    my $comp = ( $self->get_components() )[0];
    $strength_form  = $self->{'show_drug_form'}     ? ' ' . ($comp->{'drug_form'} || $comp->{'dose_form'})    : '';
    $strength_form .= $self->{'show_drug_strength'} ? ' ' . ($comp->{'drug_strength'} || $comp->{'strength'}) : '';
    if (($name . ' ') =~ m/\Q$strength_form\E$/) {
      $strength_form = '';
    }
    elsif ($strength_form) {
      $strength_form  = ' ' . $strength_form;
    }

    $active_name = $option->{'active_name'} && $comp->{'active_name'} ? " ($comp->{'active_name'})" : '';
  }

  my $full_name = $name . $strength_form . $active_name;

  if ($option->{'no_dose'}) {
    return $full_name;
  }
  else {
    my ($dose_disp, $route_disp);
    if ($option->{'for_printing'}) {
      if ($dose) {
        $dose_disp = '<B>Dose:</B> <u>' . $dose . '</u>';
      }
      if ($route) {
        $route_disp = '<B>Route:</B> <u>' . $route . '</u>';
      }
    }
    else {
      if ($dose) {
        $dose_disp = '<B>Dose:</B> ' . $dose;
      }
      if ($route) {
        $route_disp = '<B>Route:</B> ' . $route;
      }
    }
    my $dose_route = "$dose_disp $route_disp";

    if ($option->{'parts'}) {
      return ($full_name, $dose_route);
    }
    else {
      return $full_name . ' - ' . $dose_route;
    }
  }
}

## Method: get_give_data
##
## Purpose: Get the give date, give user, and give sysdate
##
## Parameters: None
##
## Returns: An array of the give date, give user, and give sysdate
sub get_give_data {
  my $self = shift;
  if ($self->{'give_date'}) {
    return ($self->{'give_date'}, $self->{'give_usr'}, $self->{'give_sysdate'});
  }
  return;
}

## Method: get_give_time
##
## Purpose: Get the time from triage to the med being given
##
## Parameters: None
##
## Returns: The time (in seconds) from triage to the give
sub get_give_time {
  my $self = shift;
  $self->_get_time( 'give' );
}

## Method: get_hold_data
##
## Purpose: Get the hold date, hold user, and hold sysdate
##
## Parameters: None
##
## Returns: An array of the hold date, hold user, and hold sysdate
sub get_hold_data {
  my $self = shift;
  if ( $self->is_on_hold() ) {
    return ($self->{'hold_date'}, $self->{'hold_usr'}, $self->{'hold_sysdate'});
  }
  return;
}

## Method: get_hold_time
##
## Purpose: Get the time from triage to the med being held
##
## Parameters: None
##
## Returns: The time (in seconds) from triage to the hold
sub get_hold_time {
  my $self = shift;
  $self->_get_time( 'hold' );
}

## Method: get_discontinue_data
##
## Purpose: Get the discontinue date, discontinue user, and discontinue sysdate
##
## Parameters: None
##
## Returns: An array of the discontinue date, discontinue user, and discontinue sysdate
sub get_discontinue_data {
  my $self = shift;
  if ( $self->is_on_discontinue() ) {
    return ($self->{'discontinue_date'}, $self->{'discontinue_usr'}, $self->{'discontinue_sysdate'});
  }
  return;
}

## Method: get_discontinue_time
##
## Purpose: Get the time from triage to the med being discontinued
##
## Parameters: None
##
## Returns: The time (in seconds) from triage to the discontinue
sub get_discontinue_time {
  my $self = shift;
  $self->_get_time( 'discontinue' );
}

## Method: get_med_name
##
## Purpose: get the base level name depending on the type of medication
##
## Parameters: None
##
## Returns: the name of the medication
sub get_med_name {
  my $self = shift;

  if ($self->{'org'}->org_options->is_MEDISPAN(IBEX::OrgOptions::DRUG_DB_VENDOR()) || $self->is_combo() || $self->is_freetext()) {
    return $self->{'name'};
  }

  my @comp = $self->get_components();
  return ($comp[0]->{'brand_name'} || $comp[0]->{'brand'}) || $comp[0]->{'long_brand'};
}

## Method: get_med_notes
##
## Purpose: get notes for the med
##
## Parameters: None
##
## Returns: the med's notes
sub get_med_notes {
  my $self = shift;
  return $self->{'med_notes'};
}

## Method: get_med_indication
##
## Purpose: get indication code for the med
##
## Parameters: None
##
## Returns: the med's indication code
sub get_med_indication {
  my $self = shift;
  return $self->{'indication'};
}

## Method: get_med_indication_description
##
## Purpose: get indication description for the med
##
## Paramaters: site, indication code
##
## Returns: the med's indication description
sub get_med_indication_description {
  my $self = shift;
  my $db = $self->{'db'};
  my $cs = $self->{'org'}->code_share();
  my $site = $cs->get_cs_site(IBEX::CodeShare::MED_INDICATION());
  my $desc = $db->select_rows('select description from medication_indication where code=? and site=?', $self->{'indication'}, $site);
  return $desc->{'description'};
}

# Method:  get_med_status
# Purpose: get med svc status
# Params:  none
# Returns: med svc status
sub get_med_status {
  my $self = shift;

  my $status;

  foreach my $lookup (reverse @{IBEX::Medication::Actions::SORTED_STATUSES()}) {
    next if $lookup->{'for'} && $lookup->{'for'} ne 'status';
    if (my $code = $lookup->{'code'}) {
      my $name = IBEX::Medication::Actions::NAME()->{$code};
      my $field = $name eq 'del' ? 'delete' : $name;
      if (my $date = $self->{$field.'_date'}) {
        my $user = $self->{$field.'_usr'};
        my $verbiage = IBEX::Medication::Actions::VERBIAGE()->{$code};
        my $class = lc $verbiage;
        $class =~ s/\s/_/g;
        my $description = IBEX::Medication::Actions::DESCRIPTION()->{$code};

        $status = {
          'entry_date'  => $date,
          'entry_user'  => $user,
          'code'        => $code,
          'name'        => $name,
          'description' => $description,
          'verbiage'    => $verbiage,
          'class'       => $class,
        };
        if (my $sysdate = $self->{$field.'_sysdate'}) {
          $status->{'sysdate'} = $sysdate;
        }
      }
    }
    elsif (my $color = $lookup->{'color'}) {
      if (my $action = $self->get_custom_action_by_color($color)) {
        $status = $action;
        $status->{'class'} = $color eq IBEX::Medication::Actions::ORANGE() ? 'status_orange' : 'status_purple';
        $status->{'custom'} = 1;
      }
    }
    last if $status;
  }

  return $status;
}

## Method: get_med_time_description
##
## Purpose: get the text of the medication timing
##
## Parameters: None
##
## Returns: the text of the medication timing
sub get_med_time_description {
  my $self = shift;
  return $self-> _get_description( 'BS', $self->{'med_time'} );
}

## Method: get_name
##
## Purpose: combo and free text and labeled by the user themselves
##          single meds derive the medication name from its component
##
## Parameters: None
##
## Returns: string name only
sub get_name {
  my $self = shift;
  if ( $self->is_combo() || $self->is_freetext() ) {
    return $self->{'name'};
  }
  else {
    my @comp = $self->get_components();
    return $comp[0]->{'brand_name'} || $comp[0]->{'brand'};
  }
}

## Method: get_printed_name
##
## Purpose: Get printed name of medication
##
## Parameters: 1 - a flag indicating the name and dose/route/rate should be returned in an array
##
## Returns: The printed name of the medication
##
## Notes: In case that the printed code is not defined for a Unit Code, use its Unit
##        Description in printout.
sub get_printed_name {
  my $self = shift;
  my $return_parts = shift;

  $self->{'printed_unit'} = 1;
  my ($name, $fields) = $self->get_full_name({'parts' => 1, 'for_printing' => 1});
  my $rate = $self->get_rate();
  if ($rate =~ /\S/) {
    my $rate_unit = $self->get_rate_unit_description();
    $fields .= " <B>Rate:</B> <u>$rate $rate_unit</u>";
  }

  return $return_parts ? ($name, $fields) : join(' ', $name, $fields);
}

## Method: get_printed_unit_description
##
## Purpose: Get the printed unit display
##
## Parameters: None
##
## Returns: The display of the unit (for printing)
sub get_printed_unit_description {
  my $self = shift;
  return $self->_get_printed_description('BE', $self->{'unit'} || $self->{'default_unit'});
}

## Method: get_rate_unit_description
##
## Purpose: Get the unit for the drug
##
## Returns: The text for the unit
sub get_rate_unit_description {
  my $self = shift;
  return $self->_get_description('BE', $self->get_rate_unit());
}

## Method: get_route_description
##
## Purpose: Get the printed route display
##
## Parameters: None
##
## Returns: The display of the route (for printing)
sub get_route_description {
  my $self = shift;
  return $self-> _get_description('AC', $self->{'route'} || $self->{'default_route'});
}

## Method: get_schedule_description
##
## Purpose: Get the printed schedule display
##
## Parameters: None
##
## Returns: The display of the schedule (for printing)
sub get_schedule_description {
  my $self = shift;
  return $self-> _get_description( 'BS', $self->{'schedule'} );
}

## Method: get_unit_description
##
## Purpose: Get the unit display
##
## Parameters: None
##
## Returns: The display of the unit
sub get_unit_description {
  my $self = shift;
  return $self-> _get_description('BE', $self->{'unit'} || $self->{'default_unit'});
}

## Method: get_indication_description
##
## Purpose: Get the indication display
##
## Parameters: None
##
## Returns: The display of the indication (for printing)
sub get_indication_description {
  my $self = shift;
  my $cs = $self->{'org'}->code_share();
  my $med_indication_site = $cs->get_cs_site(IBEX::CodeShare::MED_INDICATION());
  my $sql = "SELECT description FROM medication_indication WHERE code=? and site=?";
  my $desc = $self->{'db'}->select_row( $sql, $self->{'indication'} || $self->{'default_indication'}, $med_indication_site )->{'description'};
  return $desc;
}

## Method: give
##
## Purpose: trigger a medication to be given
##
## Parameters: 0 - $USER that is giving the medication
##             1 - chart entry data string formatted for field 4 of the chart
##             2 - iv site information from the give templates
##             3 - iv location infromtion fr omthe give templates
##
## Returns: true on success
sub give {
  my $self = shift;
  my ( $user, $entry_date, $iv_site, $iv_location, $med_barcode ) = @_;

  unless ($self->is_given()) {
    my $now = IBEX::Time::timestamp();
    $entry_date = $entry_date || $now;
    return $self->_set_field(
                       'give_usr'     => $user,
                       'give_date'    => substr($entry_date,0,12),
                       'give_sysdate' => $now,
                       'iv_site'      => $iv_site,
                       'iv_location'  => $iv_location,
                       'iv_edit'      => 'G',
                       'med_barcode'  => $med_barcode,
                     );
  }
  return;
}

## Method: hold
##
## Purpose: trigger a medication to be put on hold
##
## Parameters: 0 - $USER that is holding the medication
##             1 - chart entry data string formatted for field 4 of the chart
##
## Returns: true on success
sub hold {
  my $self = shift;
  my ( $user, $entry_date ) = @_;

  unless ($self->is_on_hold()) {
    my $now = IBEX::Time::timestamp();
    $entry_date = $entry_date || $now;
    return $self->_set_field(
                       unhold_usr   => 0,
                       unhold_date  => '',
                       hold_usr     => $user,
                       hold_date    => $entry_date,
                       hold_sysdate => $now
                     );
  }
  return;
}

## Method: discontinue
##
## Purpose: trigger a medication to be put on discontinue
##
## Parameters: 0 - $USER that is discontinuing the medication
##             1 - chart entry data string formatted for field 4 of the chart
##
## Returns: true on success
sub discontinue {
  my $self = shift;
  my ( $user, $entry_date ) = @_;

  unless ($self->is_on_discontinue()) {
    my $now = IBEX::Time::timestamp();
    $entry_date = $entry_date || $now;
    return $self->_set_field(
                       discontinue_usr   => $user,
                       discontinue_date    => $entry_date,
                       discontinue_sysdate => $now
                     );
  }
  return;
}

## Method: is_acknowledged
##
## Purpose: determine if the med has been acknowledged
##
## Parameters: None
##
## Returns: a boolean indicating if the drug order acknowledged
sub is_acknowledged {
  my $self = shift;
  return $self->{'ack_date'} && !$self->is_on_discontinue() && $self->{'ack_date'} > $self->{'discontinued_date'};
}

## Method: is_active
##
## Purpose: Determine if the drug is active
##
## Parameters: None
##
## Returns: a boolean indicating if the drug is active
sub is_active {
  my $self = shift;
  return $self->{'status'} eq ACTIVE;
}

## Method: is_cancelled
##
## Purpose: Determine if the drug has been cancelled
##
## Parameters: None
##
## Returns: a boolean indicating if the drug has been cancelled
sub is_cancelled {
  my $self = shift;
  return !$self->is_active() && $self->{'cancel_date'};
}

## Method: is_combo
##
## Purpose: Determine if the drug is a combo drug (contains more than one Component)
##
## Parameters: None
##
## Returns: a boolean indicating if the drug is a combo drug
sub is_combo {
  my $self = shift;
  return $self->{'type'} eq TYPE_IV || @{ $self->{'components'} } > 1;
}

## Method: is_deleted
##
## Purpose: Determine if the drug has been deleted
##
## Parameters: None
##
## Returns: a boolean indicating if the drug was deleted
sub is_deleted {
  my $self = shift;
  return !$self->is_active() && $self->{'delete_date'};
}

## Method: is_drug
##
## Purpose: Determine if the drug is a single component drug
##
## Parameters: None
##
## Returns: a boolean indicating if the drug is single component
sub is_drug {
  my $self = shift;
  return @{ $self->{'components'} } == 1;
}

## Method: is_freetext
##
## Purpose: Determine if the drug is a free text drug order (contains zero components)
##
## Parameters: None
##
## Returns: a boolean indicating if the drug is free text
sub is_freetext {
  my $self = shift;
  return @{ $self->{'components'} } == 0;
}

## Method: is_given
##
## Purpose: Determine if the drug has been given
##
## Parameters: None
##
## Returns: a boolean indicating if the drug has been given
sub is_given {
  my $self = shift;
  return $self->{'give_date'} && $self->{'give_date'} > $self->{'discontinue_date'} && $self->{'give_date'} > $self->{'discontinued_date'};
}

## Method: is_on_hold
##
## Purpose: Determine if the drug is on hold
##
## Parameters: None
##
## Returns: a boolean indicating if the drug is currently on hold
sub is_on_hold {
  my $self = shift;
  return $self->is_active() && !$self->is_given() && $self->{'hold_date'} > $self->{'unhold_date'} && !$self->is_on_discontinue && $self->{'hold_date'} > $self->{'discontinued_date'};
}

## Method: is_on_discontinue
##
## Purpose: Determine if the drug is on discontinue
##
## Parameters: None
##
## Returns: a boolean indicating if the drug is currently on discontinue
sub is_on_discontinue {
  my $self = shift;
  return $self->is_active() && !$self->is_cancelled &&  !$self->is_deleted && $self->{'discontinue_date'} && !$self->{'discontinued_date'} ;
}


## Method: is_discontinued
##
## Purpose: Determine if the drug is on discontinued
##
## Parameters: None
##
## Returns: a boolean indicating if the drug is currently on discontinued
sub is_discontinued {
  my $self = shift;
  return $self->is_active() && !$self->is_cancelled &&  !$self->is_deleted && $self->{'discontinued_date'} > $self->{'discontinue_date'};
}

## Method: load_component
##
## Purpose: load a IBEX::Medication::Component object into the list of components
##          for this IBEX::Medication object.
##
## Parameters: 0 - IBEX::Medication::Component object
##
## Returns: None
##
## Notes: This is done to avoid the save above, when the components are being
##        populated right from the DB.
sub load_component {
  my $self = shift;
  my $component = shift;
  $component->_set_ref_to_route(\$self->{'route'});
  push @{ $self->{'components'} }, $component;
  return;
}

# Method:  load_custom_actions
# Purpose: load custom actions
# Params:  none
# Returns: none
sub load_custom_actions {
  my $self = shift;

  my $db = $self->{'db'};
  my $ibex = $self->{'ibex'};
  my $losecs = $self->{'losecs'};
  my $site = $self->{'site'};
  $self->{'custom_actions'} = {};

  while (my $action = $db->select_rows('SELECT * FROM med_actions WHERE ibex=? AND site=? AND losecs=? ORDER BY sysdate', $ibex, $site, $losecs)) {
    $action->{'name'} = 'c_'.$action->{'code'};
    $self->{'custom_actions'}->{$action->{'code'}} = $action;
  }
  return;
}

## Method: load_from_group
##
## Purpose: Make a new IBEX::Medication by loading from the medication 'group'
##          Either a Single Component medication or a Combo medication is created based on the group 'type' definition.
##
## Parameters: 0 - database handle (will be converted into IBEX::DB)
##             1 - $USER
##             2 - $IBEX
##             3 - $SITE
##             4 - id of med (grp.id)
##             5 - hash of items to be populated in the object on creation
##
## Returns: a new IBEX::Medication object

sub load_from_group {
  my ($class, $db, $user, $ibex, $site, $group_id, $info) = @_;
  my $self = $class->new($db, $user, $site, $info->{'no_wlr'});
  unless ($ibex && $site && $group_id) {
    die "Bad parms for " . __PACKAGE__ . "::load_from_group";
  }
  $self->{'ibex'} = $ibex;
  my @group_data;
  my $sel = $self->{'db'}->select_row('SELECT * FROM grp WHERE id=?', $group_id);

  # parameters from the group entry used for HTML Template to default the user selections
  $self->{'default_dose'}  = $sel->{'dose'};
  $self->{'default_unit'}  = $sel->{'unit'};
  $self->{'default_route'} = $sel->{'route'};
  $self->{'default_indication'} = $sel->{'indication'};
  $self->{'combo'} = $sel->{'code'} if $sel->{'type'} eq 'V' || $sel->{'type'} eq 'X';

  if ($sel->{'type'} eq 'M') {
    if ($self->{'org'}->org_options->is_MEDISPAN(IBEX::OrgOptions::DRUG_DB_VENDOR())) {
      $self->{'name'} = $sel->{'name'};
    }
    push @group_data, {'id' => $group_id};
  }
  elsif ($sel->{'type'} eq 'X') {
    $self->{'name'} = $sel->{'name'};
    while (my $comp = $self->{'db'}->select_rows(
        'SELECT grp.id, grp.name, grp.type, qcm.qcpr_product_code, qcm.qcpr_procedure_code ' .
        'FROM dbo.grp ' .
        'left join dbo.QCPR_combo_med qcm on qcm.cde_num = grp.num ' .
        'WHERE grp.num=? and grp.site=? and grp.type in(?,?,?) order by grp.name',
        $sel->{'code'}, $sel->{'site'}, 'M', 'A', 'B',
    )) {
      push @group_data, $comp;
      $self->{'procedure_code'} = $comp->{'qcpr_procedure_code'};
      $self->{'product_code'} = $comp->{'qcpr_product_code'};
    }
    $self->{'type'} = TYPE_COMBO();
  }
  elsif ($sel->{'type'} eq 'V') {
    while (my $comp = $self->{'db'}->select_rows(
      'SELECT grp.id, grp.name, grp.type ' .
      'FROM grp ' .
      'WHERE grp.num=? and grp.site=? and grp.type in(?,?) order by grp.name',
      $sel->{'code'}, $sel->{'site'}, 'A', 'B'
    )) {
      push @group_data, $comp;
    }
    $self->{'type'} = TYPE_IV();
    $self->{'name'} = $sel->{'name'};
  }
  elsif ($sel->{'type'} eq 'B') {
    $self->{'name'} = $sel->{'name'};
    $self->{'type'} = TYPE_IV_BASE();
    push @group_data, {'id' => $group_id};
  }
  else {
    die "Bad 'type' parm '$sel->{'type'}' for " . __PACKAGE__ . "::load_from_group";
  }

  require IBEX::Medication::Component;
  foreach my $data (@group_data) {
    my $comp = IBEX::Medication::Component->load_from_group($self->{'db'}, $data->{'id'}, $site, $sel->{'type'});
    $comp->{'group_name'} = $data->{'name'};
    $comp->{'group_type'} = $data->{'type'};
    $self->load_component($comp);
  }

  # parameters supplied when a medication is actually ordered.
  $self->{'dose'}     = $info->{'dose'} !~ /\S/ ? '*' : $info->{'dose'};
  $self->{'unit'}     = $info->{'unit'}  || '';
  $self->{'route'}    = $info->{'route'} || '';
  $self->{'med_time'} = $info->{'time'}  || '';
  $self->{'med_notes'} = $info->{'notes'} || '';
  $self->{'med_repeat'} = $info->{'repeat'} || '';
  $self->{'authentication'} = $info->{'authentication'};
  $self->{'indication'} = $info->{'indication'} || '';
  return $self;
}

sub load_all_patient_meds {
  my ($db, $ibex, $org) = @_;

  my $med_data = $db->select_result_sets_sp('pc_patient_load_meds', [
    {'name' => 'ibex', 'value'  => $ibex, 'type' => MED_FIELDS_SQL_TYPE->{'ibex'}},
    {'name' => 'site', 'value'  => $org->site(), 'type' => MED_FIELDS_SQL_TYPE->{'site'}},
    {'name' => 'include_details', 'value'  => 1, 'type' => DBI::SQL_BIT},
    {'name' => 'include_actions', 'value'  => 1, 'type' => DBI::SQL_BIT},
  ]);

  my $drug_db = IBEX::DrugDB->new($org, $db);
  my %meds;
  foreach my $med (@{$med_data->[0]}) {
    $med->{'db'}         = $db;
    $med->{'components'} = [];
    $med->{'custom_actions'} = {};
    $med->{'drug_db'}    = $drug_db;
    $med->{'org'}        = $org;

    my $med_obj = bless $med, __PACKAGE__;
    $med_obj->_init($db, $org->site);
    $meds{$med->{'losecs'}} = $med_obj;
  }

  if ($med_data->[1]) {
    require IBEX::Medication::Component;

    foreach my $med_details (@{$med_data->[1]}) {
      push @{$meds{$med_details->{'losecs'}}->{'components'}}, IBEX::Medication::Component->new_from_data($db, $drug_db, $med_details);
    }
  }

  if ($med_data->[2]) {
    foreach my $action (@{$med_data->[2]}) {
      $action->{'name'} = 'c_'.$action->{'code'};
      $meds{$action->{'losecs'}}->{'custom_actions'}->{$action->{'code'}} = $action;
    }
  }

  return [values %meds];
}

## Method: load_from_patient
##
## Purpose: make a new IBEX::Medication by loading a pre-existing one for the Patient from the 'med' database
##
## Parameters: 0 - database handle (will be converted into IBEX::DB)
##             1 - $USER
##             2 - $IBEX
##             3 - $SITE
##             4 - id of med order (med.losecs)
##             5 - optional flag to tell this object not to call wlr on save error
##
## Returns: a new IBEX::Medication object
sub load_from_patient {
  my ( $class, $db, $user, $ibex, $site, $losecs, $no_wlr ) = @_;
  my $self = $class->new( $db, $user, $site, $no_wlr );

  if ( !$ibex || !$site || !$losecs ) {
    die "Bad parms for " . __PACKAGE__ . "::load_from_patient";
  }

  $self->{'ibex'}   = $ibex;
  $self->{'losecs'} = $losecs;
  my $order = $db->select_row('SELECT * FROM med left join QCPR_med qm on qm.med_id = med.id WHERE ibex=? AND site=? AND losecs=?', $ibex, $site, $losecs);
  if ( !$order->{'status'} ) {
    die "Medication $losecs does not exist for patient $ibex $site";
  }

  foreach my $ao ( keys( %{ $order } ) ) {
    $self->{ $ao } = $order->{ $ao };
  }

  my @ids;
  while (my $adrug = $db->select_rows('SELECT id FROM med_details WHERE ibex=? AND site=? AND losecs=? ORDER BY id', $ibex, $site, $losecs)) {
    push @ids, $adrug->{'id'};
  }

  # add medord_details unit column as "order_number" property
  $self->{ 'order_number' } = $db->select_row('SELECT unit FROM medord_details WHERE ibex=? AND losecs=?', $ibex, $losecs)->{'unit'};

  require IBEX::Medication::Component;
  foreach my $acomp (@ids) {
    $self->load_component(IBEX::Medication::Component->load_from_patient($db, $acomp, $site));
  }

  $self->load_custom_actions();

  return $self;
}

## Method: load_from_quick_list
##
## Purpose: Make a new IBEX::Medication by loading the Users quick list for medication types.
##
## Parameters: 0 - database handle (will be converted into IBEX::DB)
##             1 - $USER
##             2 - $IBEX
##             3 - $SITE
##             4 - id of med (rxl.num) in 'rxl' table
##             5 - optional flag to tell this object not to call wlr on save error
##
## Returns: a new IBEX::Medication object
sub load_from_quick_list {
  my ( $class, $db, $user, $ibex, $site, $num ) = @_;

  unless ($ibex && $site && $num) {
    die "Bad parms for ($ibex/$site/$num) " . __PACKAGE__ . "::load_from_quick_list";
  }

  my $drug_db = IBEX::DrugDB->new(undef, $db);
  return $drug_db->load_quick_list_entry( $site, $ibex, $user,$num);
}

## Method: load_group
##
## Purpose: Make a new IBEX::Medication by loading from the medication 'group'
##          Either a Single Component medication or a Combo medication is created based on the group 'type' definition.
##
## Parameters: 0 - database handle (will be converted into IBEX::DB)
##             1 - $USER
##             2 - $IBEX
##             3 - $ORG
##             4 - grp.num
##
## Returns: a new IBEX::Medication object
sub load_group {
  my ($db, $user, $ibex, $org, $group_num) = @_;
  unless ($ibex && $org && $group_num) {
    die "Bad parms for " . __PACKAGE__ . "::load_group";
  }

  ## doing this here to avoid a lookup of org and idx on _init when looping through things later
  my $junk_just_to_init_medication_common = __PACKAGE__->new($db, $user, $org);

  my (%group_data, @primary_drug_ids, %component_primary_drug_id_mappings, %qcpr_comp_name_to_use);
  while (my $res = $db->select_rows_sp('pc_meds_load_group_data', {'grp_num' => $group_num, 'site' => $org->get_field('svccs')})) {
    my $med;
    if (exists $group_data{$res->{'id'}}) {
      $med = $group_data{$res->{'id'}};
    }
    else {
      $med = __PACKAGE__->new($db, $user, $org);
      $med->{'ibex'} = $ibex;

      $med->{'default_dose'}  = $res->{'medication_dose'};
      $med->{'default_unit'}  = $res->{'medication_unit'};
      $med->{'default_route'} = $res->{'medication_route'};
      $med->{'route'} = $res->{'medication_route'};
      $med->{'name'} = $res->{'medication_name'};
      $med->{'med_notes'} = $res->{'medication_notes'};
      $med->{'rate'} = $res->{'medication_dose'};
      $med->{'rate_unit'} = $med->{'unit'} = $res->{'medication_unit'};
      $med->{'code'} = $res->{'medication_primary_drug_id'};
      $med->{'indication'} = $res->{'medication_indication'};
      $med->{'schedule'} = $res->{'schedule'};
    }

    require IBEX::Medication::Component;
    my $comp = IBEX::Medication::Component->new($db, $org->get_org_option(IBEX::OrgOptions::DRUG_DB_VENDOR()), $org);
    $comp->set_brand_name((split ' : ', ($res->{'component_name'} || $res->{'medication_name'}))[0]);
    $comp->{'group_type'} = $res->{'component_type'};
    $comp->set_entered_dose($res->{'component_dose'});
    $comp->set_entered_unit($res->{'component_unit'});
    $comp->set_product_code($res->{'product_code'});
    $comp->set_procedure_code($res->{'procedure_code'});
    $med->add_component($comp);

    if ($res->{'medication_type'} ne 'V' && $res->{'medication_type'} ne 'I') {
      $med->{'type'} = $res->{'medication_type'};
      push @primary_drug_ids, $res->{'medication_primary_drug_id'};
      unless (exists $component_primary_drug_id_mappings{$res->{'medication_primary_drug_id'}}) {
        $component_primary_drug_id_mappings{$res->{'medication_primary_drug_id'}} = [];
      }

      ## Non-combo, non-IV meds will have a medication with a single component
      push @{$component_primary_drug_id_mappings{$res->{'medication_primary_drug_id'}}}, $comp;
    }
    elsif ($res->{'medication_type'} eq 'V') {
      $qcpr_comp_name_to_use{$res->{'product_code'}} = $res->{'component_name'};
      $med->{'type'} = TYPE_IV();
    }
    else {
      $med->{'type'} = TYPE_COMBO();
    }

    if ($res->{'component_primary_drug_id'}) {
      push @primary_drug_ids, $res->{'component_primary_drug_id'};

      unless (exists $component_primary_drug_id_mappings{$res->{'component_primary_drug_id'}}) {
        $component_primary_drug_id_mappings{$res->{'component_primary_drug_id'}} = [];
      }
      push @{$component_primary_drug_id_mappings{$res->{'component_primary_drug_id'}}}, $comp;
    }

    $group_data{$res->{'id'}} = $med;
  }
  my $drug_db = IBEX::DrugDB->new($org, $db);
  foreach my $drug_info (@{$drug_db->get_drug_info_by_ndc(\@primary_drug_ids)}) {
    my $ndc = $drug_info->{'ndc'};
    if (exists $component_primary_drug_id_mappings{$ndc}) {
      my %drug_info_copy = %{$drug_info};
      foreach my $comp (@{$component_primary_drug_id_mappings{$ndc}}) {
        if (exists $qcpr_comp_name_to_use{$comp->{'product_code'}}) {
          $drug_info_copy{'brand_name'} = $qcpr_comp_name_to_use{$comp->{'product_code'}};
        }
        elsif ($drug_info_copy{'component_name'}) {
          $drug_info_copy{'brand_name'} = (split ' : ', $drug_info_copy{'component_name'})[0];
        }
        $comp->set_drug_info(\%drug_info_copy);
      }
    }
  }

  return \%group_data;
}

## Method: load_quick_list
##
## Purpose: Make a new array of IBEX::Medication objects by loading the Users quick list based on the user id.
##
## Parameters: 0 - database handle (will be converted into IBEX::DB)
##             1 - $USER
##             2 - $IBEX
##             3 - $SITE
##             4 - (M)edication or (P)rescription
##             5 - <empty> or id of drug catagory to limit output
##             6 - top quantity used for getting data for most used tabs
##
## Returns: an array of IBEX::Medication objects.
sub load_quick_list {
  my ( $class, $db, $user, $ibex, $site, $type, $cat, $top ) = @_;

  unless ($db && $user && $ibex && $site && $type) {
    die 'Bad parms for ' . __PACKAGE__ . '::load_from_quick_list';
  }

  my $drug_db = IBEX::DrugDB->new(undef, $db);
  return @{$drug_db->load_quick_list_data($site, $ibex, $user, $type, $cat, $top)};
}

## Method: save
##
## Purpose: save an IBEX::Medication to the database
##
## Parameters: 0 - $IBEX
##             1 - $SITE
##
## Returns: id (med.losecs) on success or exception under some failure circumstances or zero on fail
##
## Notes: There is usually not a reason to call this routine directly.
##        The IBEX::MED_ORDERS class will call it for you when this medication is added to the patient
#0: $self
sub save {
  my $self = shift;
  my $ibex = shift;
  my $site = shift;

  $self->{'ibex'} = $ibex unless $self->{'ibex'};
  $self->{'site'} = $site unless $self->{'site'};

  unless ($self->{'ibex'} && $self->{'site'}) {
    die "No patient for " . __PACKAGE__ . '::save';
  }

  my $ret = 0;
  my $data_items = IBEX::DataItems->new({'site' => $self->{'site'}, 'db' => $self->{'db'}, 'page' => IBEX::DataItems::MEDICATION_SERVICES()})->get_hash();
  my $indication_absent = $data_items->{IBEX::DataItems::INDICATION()} eq 'A' ? 1 : 0;

  # 'NOT NULL' fields that must have a value for DBI to use placeholders
  $self->{'name'}          = '' unless $self->{'name'};
  $self->{'route'}         = '' unless $self->{'route'};
  $self->{'unit'}          = '' unless $self->{'unit'};
  $self->{'schedule'}      = '' unless $self->{'schedule'};
  $self->{'dose'}          = '' unless $self->{'dose'};
  $self->{'med_time'}      = '' unless $self->{'med_time'};
  $self->{'med_repeat'}    = '' unless $self->{'med_repeat'};
  $self->{'med_notes'}     = '' unless $self->{'med_notes'};
  $self->{'med_barcode'}   = '' unless $self->{'med_barcode'};
  $self->{'order_usr'}     =  0 unless $self->{'order_usr'};  # integer type variable need to be 0
  $self->{'order_for_usr'} =  0 unless $self->{'order_for_usr'};
  $self->{'indication'}    = '' unless $self->{'indication'} || $indication_absent;
  $self->set_iv_type($self->{'iv_info'}->{$self->{'route'} || $self->{'default_route'}});

  unless ($self->{'name'} =~ /\S/) {
    $self->{'name'} = $self->get_med_name();
  }

  if ($self->is_freetext()) {
    $self->set_type(TYPE_FREE_TEXT());
  }
  elsif ($self->is_combo() && !$self->get_type() eq TYPE_IV()) {
    $self->set_type(TYPE_COMBO());
  }

  my $trans_name = 'MED_SAVE';
  $self->{'db'}->execute("BEGIN TRANSACTION $trans_name");
  my @vals = ( map { $self->{$_} } MED_FIELDS );
  my $sql;
  if ( $self->{'losecs'} ) {
    $sql = "UPDATE med SET " . join( ', ', map { $_ . '=?' } MED_FIELDS ) . ' WHERE ibex=? AND site=? AND losecs=?';
    $ret = $self->{'db'}->execute( $sql, @vals, $self->{'ibex'}, $self->{'site'}, $self->{'losecs'} ) ? $self->{'losecs'} : 0;
  }
  else {
    my @sql_params = map { { 'name' => $_, 'value' => $self->{$_}, 'type' => MED_FIELDS_SQL_TYPE->{$_} } } MED_FIELDS;
    unshift @sql_params, {'name' => 'ibex', 'value' => $self->{'ibex'}};
    unshift @sql_params, {'name' => 'site', 'value' => $self->{'site'}};

    $ret = $self->{'losecs'} = $self->{'db'}->select_row_sp('pc_meds_order', \@sql_params)->{'losecs'};
  }
  my $error = $self->{'db'}->error();
  if ($ret && !$error) {
    foreach my $acomp ( $self->get_components() ) {
      $acomp->no_wlr($self->{'no_wlr'});
      unless ( $acomp->save( $self->{'ibex'}, $self->{'site'}, $self->{'losecs'} ) ) {
        $ret = 0;
        last;
      }
    }
  }
  if ( $error || !$ret ) {
    require IBEX::Utils;
    $self->{'losecs'} = undef;
    push @vals, $self->{'ibex'}, $self->{'site'}, $self->{'losecs'};
    IBEX::Utils::dtfl( $sql . ' - ' . join ( ',', map {"'$_'"} grep { /\S/ } @vals ), $error, IBEX::Utils::get_root(), $self->{'site'} );
    $self->{'db'}->execute('ROLLBACK TRANSACTION ' . $trans_name);
    IBEX::Utils::wlr( 'F' ) if ($IBEX::AUTH::USER && !$self->{'no_wlr'});
    return 0;
  }
  $self->{'db'}->execute('COMMIT TRANSACTION ' . $trans_name);

  return $ret;
}


## Method: set_iv_type
##
## Purpose: set the IV type of the medication
##
## Parameters: 0 - IV type
##
## Returns: $self on success, undef otherwise
sub set_iv_type {
  my $self = shift;
  my $iv_type = shift;

  return $self->_set_field('iv_type', $iv_type) ? $self : undef;
}

## Method: set_name
##
## Purpose: set the name of the medication
##
## Parameters: 0 - the string name
##
## Returns: $self on success, undef otherwise
##
## Notes: this is only applicable to medications that have multiple components or zero components (i.e. free text)
sub set_name {
  my $self = shift;
  my $name = shift;

  return $self->_set_field('name', substr($name, 0, 80));
}

## Method: set_route
##
## Purpose: set the route of the medication
##
## Parameters: 0 - the route code
##
## Returns: $self on success, undef otherwise
##
## Notes: we need to also set a reference in the components to that route
sub set_route {
  my $self = shift;
  my ( $route ) = @_;
  if ( $self->_set_field( 'route', $route ) ) {
    foreach my $ac ( $self->get_components() ) {
      $ac->_set_ref_to_route( \$self->{'route'} );
    }
    return $self;
  }
  return;
}

## Method: set_indication
##
## Purpose: set the indication of the medication
##
## Parameters: 0 - the indication code
##
## Returns: $self on success, undef otherwise
sub set_indication {
  my $self = shift;
  my ( $indication ) = @_;
  if ( $self->_set_field( 'indication', $indication ) ) {
    return $self;
  }
  return;
}

## Method: stop
##
## Purpose: enter the stop time information for a med
##
## Parameters: 0 - $USER that is stopping the medication
##             1 - user-entered date/time of stop
##             2 - optional system time of stop (in case restoring old information when deleting) - defaults to current time
##
## Returns: boolean indicating if the stop data was set
sub stop {
  my $self = shift;
  my ($user, $entry_date, $system_time) = @_;

  $system_time ||= IBEX::Time::timestamp();
  $entry_date ||= $system_time;
  return $self->_set_field(
    stop_usr     => $user,
    stop_date    => substr($entry_date, 0, 12),
    stop_sysdate => $system_time,
    iv_edit      => ( $self->{'stop_date'} ? 'E' : 'G' ),
  );
}

## Method: unhold
##
## Purpose: trigger a medication to be lifted from being on hold
##
## Parameters: 0 - the user doing the unhold
##
## Returns: true on success
sub unhold {
  my $self = shift;
  my $user = shift;
  my $entry_date = shift;

  if ( $self->is_on_hold() ) {
    my $now = IBEX::Time::timestamp();
    $entry_date = $entry_date || $now;
    return $self->_set_field(
      hold_usr       => 0,
      hold_date      => '',
      unhold_date    => $entry_date,
      unhold_sysdate => $now,
      unhold_usr     => $user
    );
  }
  return;
}

## Method: discontinued
##
## Purpose: trigger a medication to be lifted from being on discontinued
##
## Parameters: 0 - the user doing the discontinued
##             1 - entry date (optional)
##             1 - system date (optional)
##
## Returns: true on success
sub discontinued {
  my $self = shift;
  my $user = shift;
  my $entry_date = shift;
  my $system_date = shift;

  $system_date ||= IBEX::Time::timestamp();
  $entry_date = $entry_date || $system_date;
  return $self->_set_field(
    discontinued_date    => $entry_date,
    discontinued_sysdate => $system_date,
    discontinued_usr     => $user
  );
}

## Method: _get_field
##
## Purpose: get a specific field's value
##
## Parameters: 0 - the field whose value is sought
##
## Returns: the field's value
sub _get_field {
  my $self = shift;
  my $field = shift;
  return $self->{ $field };
}

## Method: _get_time
##
## Purpose: Get the time difference (in seconds) between an event for the med and the patient's triage date
##
## Parameters: 0 - the event whose time diff is sought
##
## Returns: The time in seconds from triage to the event
sub _get_time {
  my ( $self, $type ) = @_;
  my $sub  = "get_${type}_data";
  my @data = $self->$sub;
  return $data[0] >= $self->{'ibex'} ? IBEX::Time::diff_seconds($self->{'ibex'}, $data[0]) : 0;
}

## Method: _set_cache
##
## Purpose: cache data we've looked up
##
## Parameters: 0 - a reference to the hash that will store the data
##             1 - a reference to the hash with new data
##             2 - the fields to store in the new hash
##
## Returns: None
sub _set_cache {
  my ($cache_ref, $value, @fields) = @_;

  @{$cache_ref}{@{$value}{@fields}} = (($value) x @fields);
  return;
}

## Method: _set_field
##
## Purpose: set a field in the med table with new values
##
## Parameters: 0+ - a hash of med column names to the new values
##
## Returns: a boolean indicating if the update was a success
sub _set_field {
  my $self   = shift;
  my %pairs  = @_;
  my $good   = 1;

  if ($self->{'losecs'} && !$self->{'db'}->execute(
      'UPDATE med SET ' . join(',',  map { $_.'=?'} keys %pairs) . ' WHERE ibex=? AND site=? AND losecs=?',
      values %pairs, $self->{'ibex'}, $self->{'site'}, $self->{'losecs'}
    )
  ) {
    return;
  }
  foreach my $afld (keys %pairs) {
    $self->{ $afld } = $pairs{ $afld };
  }
  return $self;
}

## Method: _set_inactive
##
## Purpose: internal flip status to inactive
##
## Parameters: None
##
## Returns: None
sub _set_inactive {
  my $self = shift;
  return $self->_set_field('status', INACTIVE);
}

## Method: _unbind
##
## Purpose: clear out values that apply to a specific patient and med
##
## Parameters: None
##
## Returns: None
##
## Notes: objects can be bound to database rows, this call unbinds the object so that it can be added to a different med order or patient
sub _unbind {
  my $self = shift;
  foreach my $fld (qw(losecs ibex site)) {
    undef $self->{$fld}
  }
  foreach my $acomp ($self->get_components()) {
    $acomp->_unbind();
  }
  return;
}

## Method: AUTOLOAD
##
## Purpose: several get and set methods are auto-generated here
##
## Parameters: 0 - the field to either get or set
##             1 (optional) - the new value for the field (on a set)
##
## Returns: The value of the field
sub AUTOLOAD {
  my $function = $AUTOLOAD;
  my $pkg      = __PACKAGE__;
  $function =~ s/^$pkg\:\://;
  if ( $function =~ /^set_(.+)/ ) {
    my $field = $1;
    if ( grep { $field eq $_ } AUTO_SET ) {
      my $self = shift;
      return $self->_set_field($field, $_[0]);
    }
    else {
      die "$field is not an auto-set field";
    }
  }
  elsif ( $function =~ /^get_(.+)/ ) {
    my $field = $1;
    if ( grep { $field eq $_ } AUTO_GET ) {
      my $self = shift;
      return $self->_get_field($field, $_[0]);
    }
    else {
      die "$field is not an auto-get field";
    }
  }
  else {
    die $AUTOLOAD . ' is not a known subroutine';
  }
}

1;
