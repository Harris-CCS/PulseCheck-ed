use strict;

#work with the permission grid field

## Package: IBEX::Permission
##
## Purpose: have an object-oriented way of accessing the permissions
##          a user has
##
## Methods: new
##          get_perm
##          is_at_least_read
##          is_exclude
##          is_read
##          is_write
##          valid_value
##
## Tests: IBEX_Permission.t
package IBEX::Permission;
use base 'IBEX::Grid_field';

use constant PERM_GRID_SIZE => 128;

use constant {
               READ_PERM    => 'R',
               WRITE_PERM   => 'W',
               EXCLUDE_PERM => 'X',
             };

# Valid values for permission
use constant VALID => READ_PERM . WRITE_PERM . EXCLUDE_PERM;
use constant DEFAULT_PERM_GRID => IBEX::Grid_field::DEFAULT_VALUE x PERM_GRID_SIZE;

# Permissions and their position in the grid string
use constant {
             PHYSICIAN_CHART         => 0,      # Physician Charts
             NURSE_CHART             => 1,      # Nurse Charts
             ORDERS                  => 2,      # Orders
             MY_PATIENTS             => 3,      # My Patients
             PULSECHECK              => 4,      # PulseCheck&#174;
             CHANGE_PATIENT          => 5,      # Change Patient
             TRIAGE                  => 6,      # Triage
             TRANSFER                => 7,      # Transfer
             DISPOSITION             => 8,      # Disposition
             CHANGE_SHIFT            => 9,      # Change Shift
             CHART_ARCHIVE           => 10,     # Chart Archive
             EDUCATION               => 11,     # Education
             DOCTORS                 => 12,     # Doctors
             NURSES                  => 13,     # Nurses
             ASSOCIATES              => 14,     # Associates
             ADMINISTRATORS          => 15,     # Administrators
             CODES                   => 16,     # Codes
             BEDS                    => 17,     # Beds
             DEVICES                 => 18,     # Devices
             PERMISSIONS             => 19,     # Permissions
             SITES                   => 20,     # Sites
             PREF_DIAGNOSIS          => 21,     # Preferred Diagnosis
             TERMINALS               => 22,     # Terminals
             CHANGE_SITE             => 23,     # Change Site
             MAIL                    => 24,     # Mail
             INTERFACES              => 25,     # Interfaces
             SIGNATURES              => 26,     # Signatures
             ADDRESS_BOOK            => 27,     # Address Book
             SECURITY_TOKENS         => 28,     # Security Tokens
             CPT_CODES               => 29,     # CPT Codes
             VISIT_HISTORY           => 30,     # Visit History
             PRESCRIPTIONS           => 31,     # Prescriptions
             INSTRUCTIONS_ADMIN      => 32,     # Instructions Admin
             CHARGE_RN_VIEW          => 33,     # Charge RN View
             ON_CALL_LIST            => 34,     # On Call List
             BED_CONTROL             => 35,     # Bed Control
             CHART_CODING            => 36,     # Chart Coding
             SERVICES                => 37,     # Services
             INSTRUCTIONS            => 38,     # Instructions
             SVC_SEARCH_RPT          => 39,     # SVC - Searchable Report
             MANAGEMENT_RPTS         => 40,     # 'Management Reports'
             USAGE_RPTS              => 41,     # 'Usage Reports'
             FORTY_EIGHT_HRS_RPT     => 42,     # '48 Hour Returns'
             DOC_STATUS_RPTS         => 43,     # 'Documentation Status'
             JOINT_COMM_LOG_RPT      => 44,     # 'Joint Commission Log'
             MULTI_CHART_PRT_RPT     => 45,     # 'Multiple Chart Print'
             EVENT_TRACKING_RPT      => 46,     # 'Event Tracking'
             SYSTEM_STATUS_RPT       => 47,     # 'System Status'
             PATIENT_NOTES           => 48,     # Patient Notes
             COMMENTS                => 49,     # Comments
             OCCUPANCY_RPT           => 50,     # 'Occupancy Report'
             RISK_RPTS               => 51,     # 'Risk Reports'
             CHARGE_RPTS             => 52,     # 'Charge Reports'
             UPDATE_ARCHIVE          => 53,     # Update Archive
             CHART_ADMIN_VIEW        => 54,     # Chart Admin/View
             IMAGING                 => 55,     # Imaging
             FORMS                   => 56,     # Forms
             FAX_RPTS                => 57,     # 'Fax Reports'
             EDIT_FORMS              => 58,     # Edit Forms
             SUMMARY_RPT             => 59,     # 'Summary Report'
             ORYX_RPT                => 60,     # 'ORYX Report'
             TRACKING_BOARD          => 61,     # Tracking Board
             REPORT_EXTRACT          => 62,     # Report Extract
             INACTIVATE_PATIENTS     => 63,     # Inactivate Patients
             PASSIVE_TRACKING        => 64,     # Passive Tracking
             #DOT_TRIAGE             => 65,     # AVAILABLE PERMISSION
             GREET                   => 66,     # Greet
             TRIAGE_APPEND           => 67,     # Triage Append
             AMBULANCE               => 68,     # Ambulance
             WITHDRAW_CONSENT        => 69,     # Withdraw Consent
             FINAL_DIAGNOSIS         => 70,     # Final Diagnosis
             PLUGIN_RPTS             => 71,     # 'Plugin Reports'
             FAX_ADMIN               => 72,     # Fax Admin
             PATIENT_DOCUMENTS       => 73,     # Patient Documents
             CHANGE_DEPT             => 74,     # Change Dept
             MEDICATION_SVC          => 75,     # Medication Services
             VIEW_PAT_NAME           => 76,     # View Patient Name
             VIEW_COMPLAINT          => 77,     # View Complaint
             UAT                     => 78,     # UAT
             UAT_ADMIN               => 79,     # UAT Admin
             PRINT_QUEUE             => 80,     # Print Queue
             FLOWSHEET               => 81,     # Flowsheet
             CALL_BACK               => 82,     # Call Back
             UAT_OVERRIDES_RPT       => 83,     # 'UAT Overrides'
             UAT_STATUS_EXT_RPT      => 84,     # 'UAT Status Extract'
             MED_BARCODE_MAPPING     => 85,     # Medication Barcode Mapping
             PICISPEN                => 86,     # PicisPen
             ADT_MATCH               => 87,     # ADT Match
             INTERPRETATION_RPTS     => 88,     # 'Interpretation Reports'
             PHYSICIAN_DESK_RPT      => 89,     # 'Physician Desktop'
             STAFF_RPTS              => 90,     # 'Staff Reports'
             SVC_LOS_RPTS            => 91,     # 'Service LOS Reports'
             RULES_RPTS              => 92,     # 'Rules Reports'
             RECORD_CHANGES          => 93,     # Record Changes
             RECORD_CHANGES_RPT      => 94,     # 'Record Changes'
             CO_SIGN                 => 95,     # Co-Sign
             PASSWORD_ADMIN          => 96,     # 'Password Admin'
             ADMISSION_REQUEST       => 97,     # Admission Request
             AUDIT_CHART_VIEWS       => 98,     # Audit Chart Views
             HIS_HISTORY             => 99,     # HIS History
             UPLOADS                 => 100,    # Uploads
             TRANSCRIPTION           => 101,    # Transcription
             PHYSICIAN_PROD_RPT      => 102,    # 'Physician Productivity'
             MED_RECONCILIATION      => 103,    # Medication Reconciliation
             CORE_MEASURES_RPT       => 104,    # 'Core Measures'
             CALL_IN                 => 105,    # Call In
             CAREBRIDGE              => 106,    # CareBridge
             CAREBRIDGE_OVERRIDE     => 107,    # CareBridge Override Rationale
             ERX                     => 108,    # e-Prescribing
             ALLERGIES               => 109,    # Allergies
             DOSING_OVERRIDE         => 110,    # Dosing Override
             MY_TASKS                => 111,    # My Tasks
             MEANINGFUL_USE_RPT      => 112,    # Meaningful Use reports
             PROBLEM_LIST            => 113,    # Problem List
             DASHBOARDS              => 114,    # Dashboards
             CHART_EDIT_POST_SIGN    => 115,    # Chart edits post-signature
             PATIENT_LIST_RPT        => 116,    # Patient List Report
             SCRIBE                  => 117,    # Scribe
             CHANGE_REQUEST_RPT      => 118,    # Change Request Report
             DIRECT_MESSAGING        => 119,    # Direct Messaging
             CARE_COORD_REQUEST      => 120,    # Care Coordinator Request
             CARE_COORD_CHART        => 121,    # Care Coordinator Charts
             LAC_AUDIT_RPT           => 122,    # LAC Audit Report
             MASTER_ACCOUNTS         => 123,    # AVAILABLE PERMISSION
             #####                   => 124,    # AVAILABLE PERMISSION
             #####                   => 125,    # AVAILABLE PERMISSION
             #####                   => 126,    # AVAILABLE PERMISSION
             #####                   => 127,    # AVAILABLE PERMISSION
};

## Method: new
##
## Purpose: create a new IBEX::Permission object from a user's permission grid
##
## Parameters: 0 - the permission grid (drs.grd) which will be converted
##
## Returns: a new IBEX::Permission object
sub new {
  my ( $class, $current_perm_grid ) = @_;
  $class->SUPER::new( $current_perm_grid || DEFAULT_PERM_GRID, PERM_GRID_SIZE );
}

## Method: get_perm
##
## Purpose: get the value of a specific permission
##
## Parameters: the index of the specific permission (an IBEX::Permission constant)
##
## Returns: the value of the permission
sub get_perm {
  my $self = shift;
  my $idx  = shift;
  $self->get_index( $idx );
}

## Method: is_at_least_read
##
## Purpose: determine if a specific permission is at least read level
##
## Parameters: 0 - the index of the permission to be checked (an IBEX::Permission constant)
##
## Returns: a boolean indicating whether or not the permission is at least read level
sub is_at_least_read {
  my $self = shift;
  my $perm = shift;
  my $perm_value = $self->get_perm($perm);
  return $perm_value eq READ_PERM() || $perm_value eq WRITE_PERM();
}

## Method: is_exclude
##
## Purpose: determine if a specific permission is at exclude level
##
## Parameters: 0 - the index of the permission to be checked (an IBEX::Permission constant)
##
## Returns: a boolean indicating whether or not the permission is exclude level
sub is_exclude {
  my $self = shift;
  my $perm = shift;
  return $self->get_perm($perm) eq EXCLUDE_PERM();
}

## Method: is_read
##
## Purpose: determine if a specific permission is read level
##
## Parameters: 0 - the index of the permission to be checked (an IBEX::Permission constant)
##
## Returns: a boolean indicating whether or not the permission is read level
sub is_read {
  my $self = shift;
  my $perm = shift;
  return $self->get_perm($perm) eq READ_PERM();
}

## Method: is_write
##
## Purpose: determine if a specific permission is write level
##
## Parameters: 0 - the index of the permission to be checked (an IBEX::Permission constant)
##
## Returns: a boolean indicating whether or not the permission is write level
sub is_write {
  my $self = shift;
  my $perm = shift;
  return $self->get_perm($perm) eq WRITE_PERM();
}

## Method: valid_value
##
## Purpose: determine if the passed in value is valid or not
##
## Parameters: 0 - $value which is being verified for validity
##
## Returns: a boolean indicating if the value is valid or not
##
## Note: this is an instance ($self) and static (no $self required) method
sub valid_value {
  shift if ref $_[0];
  my $value = shift;
  ( index( VALID, $value ) > -1 );
}

1;
