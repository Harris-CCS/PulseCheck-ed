use strict;

# Package: IBEX::CareCoordinator
#
# Purpose: Care Coordinator (just the constants for now)

package IBEX::CareCoordinator;

use constant {
  CHART_TYPE => 'CC',

  # data_item settings
  ABSENT   => 'A',
  PRESENT  => 'P',
  REQUIRED => 'R',

  # care_coordinator_status
  REQUESTED => 'R',
  ASSIGNED  => 'A',
  ENTERED   => 'E',
  DONE      => 'D',
  CANCELED  => 'C',

  # template display
  ENTRY  => '8', # 1000
  UPDATE => '4', # 0100
  CANCEL => '2', # 0010

  # Chart NCT nums
  CC_NCT_NUM    => 241,
  ADMIN_NCT_NUM => 9,
  DISPO_NCT_NUM => 16,

  # Chart default sections
  CC_TNAME    => 'CARE COORDINATOR REQUEST',
  ADMIN_TNAME => 'ADMIN',
  DISPO_TNAME => 'DISPOSITION',

  # Chart subsections
  PAT_DATA_HNAME => 'PATIENT DATA CHANGE',
  PATIENT_HNAME  => 'PATIENT',
};

use constant SAVE_FIELDS => [
  'exittype',
  'admid', 'attid', 'refid',
  'care_coordinator_status',
];
use constant PAT_SAVE_FIELDS => [
  'dispo', 'readytogo',
];

use constant BUTTONS => {
  ENTRY()  => 'Enter',
  UPDATE() => 'Update',
  CANCEL() => 'Cancel Request',
};

use constant TITLES => {
  ENTRY()  => 'Entry',
  UPDATE() => 'Update',
  CANCEL() => 'Cancel',
};

use constant CHARGE_SERVICE => {
  'I' => 200,
  'P' => 201,
  'S' => 210,
  'C' => 220,
};

use constant NCT_SECTIONS => {
  CC_NCT_NUM()    => CC_TNAME(),
  ADMIN_NCT_NUM() => ADMIN_TNAME(),
  DISPO_NCT_NUM() => DISPO_TNAME(),
};

use constant STATUS_ICON => {
  REQUESTED() => {'src' => 'user_red.png',    'title' => 'Care Coordinator Requested'},
  ASSIGNED()  => {'src' => 'user_blue.png',   'title' => 'Care Coordinator Signed up'},
  ENTERED()   => {'src' => 'user_orange.png', 'title' => 'Care Coordinator Documentation Entered'},
  DONE()      => {'src' => 'user_green.png',  'title' => 'Care Coordinator Done'},
  CANCELED()  => {'src' => 'user_gray.png',   'title' => 'Care Coordinator Request Canceled'},
};

1;
