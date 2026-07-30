use strict;

package IBEX::Patient::Signups::Constants;

# Package: IBEX::Patient::Signups::Constants
#
# Purpose: Signup constants

use IBEX::Permission;
use IBEX::Timers;
use base 'IBEX::Constants';

use constant {
  REQUIRED => 1,
  OPTIONAL => 0,

  ATTENDING   => 'D',
  RESIDENT    => 'R',
  DR_EXTENDER => 'X',
  SCRIBE      => 'S',

  PRIMARY_NURSE => 'N',
  RN_EXTENDER   => 'E',
  TRIAGE_NURSE  => 'T',
  CHARGE_NURSE  => 'H',

  CARE_COORDINATOR => 'C',
};

use constant NOT_PERM => {
  IBEX::Permission::SCRIBE()           => IBEX::Permission::WRITE_PERM(),
  IBEX::Permission::CARE_COORD_CHART() => IBEX::Permission::WRITE_PERM(),
};

use constant ROLES => {
  ATTENDING()     => {
    'field'       => 'doctor',
    'title'       => 'Attending',
    'label'       => 'ATT',
    'description' => 'Attending',
    'type'        => IBEX::Constants::ROLE_PHYSC(),
    'not_subord'  => 1,
    'timer'       => IBEX::Timers::DOCTOR(),
    'additional'  => {
      'field'       => 'firstdoctor',
      'label'       => 'First ATT',
      'timer'       => IBEX::Timers::SECOND_DOCTOR(),
    },
  },
  RESIDENT()      => {
    'field'       => 'resident',
    'title'       => 'Resident',
    'label'       => 'RES',
    'description' => 'Resident',
    'type'        => IBEX::Constants::ROLE_PHYSC(),
    'timer'       => IBEX::Timers::RESIDENT(),
  },
  DR_EXTENDER()   => {
    'field'       => 'drextender',
    'title'       => 'Dr. Extender',
    'label'       => 'EXT',
    'description' => 'Doctor Extender',
    'type'        => IBEX::Constants::ROLE_PHYSC(),
    'timer'       => IBEX::Timers::DR_EXTENDER(),
  },
  SCRIBE()        => {
    'field'       => 'scribe',
    'title'       => 'Scribe',
    'label'       => 'Scribe',
    'description' => 'Scribe',
    'permission'  => {
      IBEX::Permission::SCRIBE() => IBEX::Permission::WRITE_PERM(),
    },
  },
  PRIMARY_NURSE() => {
    'field'       => 'primarynurse',
    'title'       => 'Nurse',
    'label'       => 'RN',
    'description' => 'Primary Nurse',
    'type'        => IBEX::Constants::ROLE_NURSE(),
    'not_subord'  => 1,
    'timer'       => IBEX::Timers::NURSE(),
  },
  RN_EXTENDER()   => {
    'field'       => 'extender',
    'title'       => 'Extender',
    'label'       => 'EXT',
    'description' => 'Extender',
    'type'        => [IBEX::Constants::ROLE_ASSOC(), IBEX::Constants::ROLE_NURSE()],
    'timer'       => IBEX::Timers::EXTENDER(),
  },
  TRIAGE_NURSE() => {
    'field'       => 'triagenurse',
    'title'       => 'Triage Nurse',
    'label'       => 'Triage',
    'description' => 'Triage Nurse',
    'type'        => IBEX::Constants::ROLE_NURSE(),
  },
  CHARGE_NURSE() => {
    'field'       => 'chargenurse',
    'title'       => 'Charge Nurse',
    'label'       => 'Charge',
    'description' => 'Charge Nurse',
    'type'        => IBEX::Constants::ROLE_NURSE(),
  },
  CARE_COORDINATOR() => {
    'field'       => 'care_coordinator',
    'title'       => 'Care Coordinator',
    'label'       => 'CC',
    'description' => 'Care Coordinator',
    'permission'  => {
      IBEX::Permission::CARE_COORD_CHART() => IBEX::Permission::WRITE_PERM(),
    },
  },
};

BEGIN {
  IBEX::Constants::setup_export();
}

1;
