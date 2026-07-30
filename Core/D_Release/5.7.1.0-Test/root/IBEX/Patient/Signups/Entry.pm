use strict;

package IBEX::Patient::Signups::Entry;

# Package: IBEX::Patient::Signups::Entry
#
# Purpose: Enter Patient Role signup
#
# Methods: set_all_roles
#          set_role
#          _create_timer
#          _emr
#          _write_to_chart
#
# Not used yet.

use IBEX::EMR;
use IBEX::EMR::Line;
use IBEX::EMR::Line::DataSegment;
use IBEX::Patient::Signups::Constants qw(:all);
use IBEX::Time;
use IBEX::Timers;
use base 'IBEX::Patient::Signups';

use constant PARAMS => {
  'idb'   => OPTIONAL(),
  'pat'   => REQUIRED(),
  'drs'   => REQUIRED(),
};


sub set_all_roles {
  my $self = shift;
  my $signups = shift;

  my $valid_signups = {};
  foreach my $role (keys %{$signups}) {
    if (my $drs = $self->validate_user($role, $signups->{$role})) {
      $valid_signups->{ROLES()->{$role}->{'field'}} = $drs->user();
    }
  }
  return $self->pat()->set_fields($valid_signups);
}

sub set_role {
  my $self = shift;
  my $role = shift;
  my $user = shift;

  my $drs = $self->validate_user($role, $user);
  return if !$drs;
  my $return = 1;
  $return &&= $self->_write_to_chart($role,$drs);
  $return &&= $self->pat()->set_fields({ROLES()->{$role}->{'field'} => $drs->user()});
  $return &&= $self->_create_timer($role,$drs) if ROLES()->{$role}->{'timer'};
  return $return;
}

sub _create_timer {
  my $self = shift;
  my $role = shift;
  my $drs = shift;

  my $role_def = ROLES()->{$role};
  if (my $timer = $role_def->{'timer'}) {
    my $pat = $self->pat();
    my $enterer = $self->drs() || $drs;
    return if $pat->get_field($role_def->{'field'});
    return IBEX::Timers::create_auto_timer({
      'timer'   => $timer,
      'patient' => $pat->get_all_fields(),
      'db'      => $self->idb(),
      'site'    => $enterer->get_field('site'),
      'user'    => $enterer->user(),
    });
  }
  return;
}

sub _emr {
  my $self = shift;

  if (!exists $self->{'_emr'}) {
    my $pat = $self->pat();
    my $site = $pat->get_field('site');
    my $ibex = $pat->ibex();
    $self->{'_emr'} = IBEX::EMR->new($site, $ibex, {'for_writing' => 1});
  }
  return $self->{'_emr'};
}

sub _write_to_chart {
  my $self = shift;
  my $role = shift;
  my $drs = shift;

  my $role_def = ROLES()->{$role};
  my $field = $role_def->{'field'};
  my $description = $role_def->{'description'};

  my $pat = $self->pat();

  my $old_name = $self->get_user_name($pat->get_field($field));
  my $new_name = $self->get_user_name($drs);

  my $enterer = $self->drs() || $drs;

  my $emr = $self->_emr();
  $emr->write_lines(IBEX::EMR::Line->new({
    'sys_time' => IBEX::Time::timestamp(),
    'user'     => $enterer->user(),
    'nct'      => '9',
    'section'  => IBEX::EMR::SECT_ADMIN(),
    'part'     => 'PATIENT DATA CHANGE',
    'data'     => IBEX::EMR::Line::DataSegment->new({
      'type'  => IBEX::EMR::Line::DataSegment::TYPE_DROPDOWN(),
      'value' => '  '.$description.' changed from '.$old_name.' to '.$new_name,
    }),
  }));

  return;
}

1;
