## Package: IBEX::IandI
##
## Purpose: support methods for Injections and Infussions
##
## Methods: new
##

package IBEX::IandI;
use strict;

## Method: new
##
## Purpose: make a new blank IBEX::IandI object
##
## Parameters: 0 - database handle
##             1 - $ibex
##
## Returns: a new IBEX::IandI object
sub new {
  my ( $class, $db, $ibex ) = @_;
  if ( !$db ) {
    die "Bad parms for " . __PACKAGE__ . "::new";
  }

  my $self =  bless {
    'db'   => $db,
    'ibex' => $ibex,
  }, (ref $class || $class);
  return $self;
}

## Method: get_coding_status
##
## Purpose: add info to the parameter hash for the status of the Injections and Infusiont calculations
##
## Parameters: 0 - hash reference
##             1 - $ibex
##
## Returns: a new IBEX::IandI object
sub get_coding_status {
  my $self = shift;
  my $param_hash = shift;
  my $ibex = shift;

  my %iv_actions;
  while ( my $res = $self->{'db'}->select_rows('SELECT iv_edit FROM med WHERE ibex=? AND status=? AND iv_type>? AND iv_edit IN (?,?,?) AND ( stop_date != ? OR stop_date is NULL )', $ibex, 'A', '', 'G', 'S', 'E', 'Unknown') ) {
     $iv_actions{$res->{'iv_edit'}}++;
  }
  my $iv_ordered = $self->{'db'}->select_row('SELECT COUNT(ibex) AS count FROM med WHERE ibex=? AND status=? AND iv_type>?', $ibex, 'A', '' )->{'count'};
  my $iv_given   = $self->{'db'}->select_row('SELECT COUNT(ibex) AS count FROM med WHERE ibex=? AND status=? AND iv_type>? AND give_date>?', $ibex, 'A', '', '' )->{'count'};
  my $iv_done    = $self->{'db'}->select_row('SELECT COUNT(ibex) AS count FROM med WHERE ibex=? AND status=? AND iv_type>? AND (cpt_losecslink>? OR iv_edit=?)', $ibex, 'A', '', 0, 'C')->{'count'};
  my $iv_no_stop = $self->{'db'}->select_row('SELECT COUNT(ibex) AS count FROM med WHERE ibex=? AND status=? AND iv_type IN (?,?) AND give_date>? AND stop_date IS NULL ', $ibex, 'A', 'Infusion', 'Hydration', '' )->{'count'};
  my $iv_unknown = $self->{'db'}->select_row('SELECT COUNT(ibex) AS count FROM med WHERE ibex=? AND status=? AND iv_type<>? AND stop_date=?', $ibex, 'A', 'Injection', 'Unknown' )->{'count'};

  $param_hash->{'charge_calculator'} = 'i_and_i';
  $param_hash->{'vslvl_txt'}         = 'Injections & Infusions';
  $param_hash->{'vscalc_txt'}        = 'I & I Service';

  if ( $iv_ordered == 0 ) {
    $param_hash->{'vslvl_disable'} = 'disabled';
    $param_hash->{'vslvl_message'} = ' - No IV was ordered.';
  }
  elsif ( $iv_no_stop > 0 || keys %iv_actions ) {
    $param_hash->{'vslvl_message'} = ' - calculation is not complete.';
  }
  elsif ( $iv_unknown ) {
    $param_hash->{'vslvl_disable'} = 'disabled';
    $param_hash->{'vslvl_message'} = " - Stop time(s) documented as 'Unknown'.";
  }
  elsif ( $iv_done ) {
    $param_hash->{'vslvl_disable'} = 'disabled';
    $param_hash->{'vslvl_message'} = " - Calculation complete for current IV's given.";
  }
  if ( $iv_ordered != $iv_given ) {
    $param_hash->{'vslvl_message'} .= ' - IV Medications were ordered but not documented as given.';
    $param_hash->{'vslvl_disable'} = 'disabled' if $iv_given == 0;
  }
}

1;
