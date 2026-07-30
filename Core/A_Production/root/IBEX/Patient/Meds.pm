use strict;

## Package: IBEX::Patient::Meds
##
## Purpose: Abstract class for encapsulating medication orders for patient
##
## Methods: new
##          add_order
##          get_order
##          get_orders
##
## Tests:
package IBEX::Patient::Meds;

use IBEX::Medication;
use IBEX::Org;

use constant MED_SVC_TYPE => 'M';
use constant RX_TYPE      => 'P';

## Method: new
##
## Purpose:
##
## Parameters:
##   0: db handle (will be converted to IBEX:DB)
##   1: $IBEX
##   2: $SITE
##   3: $USER
##   4: medication type MED_SVC_TYPE or RX_TYPE
##
## Returns: a new IBEX::Patient::Meds object
sub new {
  my ( $class, $db, $ibex, $site, $user, $type ) = @_;
  if (!$db || !$ibex || !$site || !defined $user || !$type) {
    die "Bad parms ($ibex,$site,$user,$type)for " . __PACKAGE__ . '::_new';
  }

  #if($type eq RX_TYPE){
  #TODO for rx's lookup past rx visit meds as well back to the rx visit limit
  #}
  return bless(
    {
       db   => $db,
       ibex => $ibex,
       site => $site,
       type => $type,
       org  => IBEX::Org->new($site),
       user => $user
    }, $class
  );
}

## Method: add_order
##
## Purpose: Add a newly constructed IBEX::Medication object to this patient's set of orders
##
## Parameters:
##   1: IBEX::Medication object
##   2: who the med is being ordered for (in most cases the ordering doctor)
##   3: (optional) who is ordering the med.
##
## Returns: order id (med.losecs) of newly created order on success; false on fail
##
## Notes: If this method succeeds it is equivalent to placing the initial order for a medication for a patient
sub add_order {
  my $self = shift;
  my ($med_obj, $order_for_user, $order_user) = @_;
  if (ref $med_obj && $med_obj->isa('IBEX::Medication') && $order_for_user) {
    $med_obj->{'order_for_usr'} = $order_for_user;
    $med_obj->{'order_usr'}     = $order_user if $order_user =~ /\S/;
    $med_obj->{'type'} ||= $self->{'type'};

    #in case used on different order or patient, helps make the object re-usable
    $med_obj->_unbind();

    return $med_obj->save($self->{'ibex'}, $self->{'site'});
  }
  return;
}

## Method: get_order
##
## Purpose: Retrieve a particular med order for a patient
##
## Parameters: 0 - id of med order (med.losecs)
##
## Returns: requested order or undef on fail
sub get_order {
  my $self = shift;
  my $losecs = shift;

  if ($losecs) {
    return IBEX::Medication->load_from_patient(
      $self->{'db'},
      $self->{'user'},
      $self->{'ibex'},
      $self->{'site'},
      $losecs
    );
  }
  return;
}

## Method: get_orders
##
## Purpose: Retrieve all med orders for a patient
##
## Parameters: None
##
## Returns: list of IBEX::Medication
sub get_orders {
  my $self   = shift;

  return @{IBEX::Medication::load_all_patient_meds($self->{'db'}, $self->{'ibex'}, $self->{'org'})};
}

1;