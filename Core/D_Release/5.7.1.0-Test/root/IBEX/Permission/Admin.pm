
use strict;



#work with the permission grid field

package IBEX::Permission::Admin;



use IBEX::OrgOptions;

use IBEX::Time;

use base 'IBEX::Permission';



use constant {

  PASSWORD_ADMIN_LBL => 'Password Admin',

  HIDDEN => 'H', # Permission is to be in a hidden value.  Usually means

                 # that it is not applicable based on site settings.



  # Permission categories

  OPERATION_CAT => 'o',

  ADMIN_CAT     => 'a',

  REPORTS_CAT   => 'r',

};



## Keep track of the permissions that do not have Read 

## because it is no different than either Write or Exclude

use constant NO_READ_PERMISSION => {

  IBEX::Permission::CHART_EDIT_POST_SIGN() => 1,

  IBEX::Permission::PATIENT_LIST_RPT()     => 1,

  IBEX::Permission::SCRIBE()               => 1,

  IBEX::Permission::DIRECT_MESSAGING()     => 1,

  IBEX::Permission::PRESCRIPTIONS()        => 1,

  IBEX::Permission::ERX()                  => 1,

};



sub new {

  my ( $class, $current_perm_grid ) = @_;

  $class->SUPER::new(

                      $current_perm_grid

                        or IBEX::Permission::DEFAULT_PERM_GRID

                    );

}



#set a permission

sub set_perm {

  my $self  = shift;

  my $idx   = shift;

  my $value = shift;

  if ( $self->valid_value( $value ) ) {

    $self->set_index( $idx, $value );

  }

  else {

    return 0;

  }

}



#update the database for a user's permissions

sub update_user_db {

  my $self = shift;

  my ( $db, $current_user, $db_user ) = @_;



  return 0 unless $db and $current_user and $db_user;



  my $new_grid = $self->get_string();

  my $DT       = IBEX::Time::timestamp_no_seconds();

  $db->execute(

    "UPDATE drs SET grid='$new_grid',usrsec=$current_user,datesec='$DT' WHERE num=$db_user"

  );

  my $ern = $db->error()->num();



  $ern ? 0 : 1;

}



# All operation permissions as defined on the Permissions/Password screen

my %operation_perms = (

  'PulseCheck&#174;'          => IBEX::Permission::PULSECHECK,          # PulseCheck&#174;

  'Physician Charts'          => IBEX::Permission::PHYSICIAN_CHART,     # Physician Charts

  'Nurse Charts'              => IBEX::Permission::NURSE_CHART,         # Nurse Charts

  'Mail'                      => IBEX::Permission::MAIL,                # Mail

  'Address Book'              => IBEX::Permission::ADDRESS_BOOK,        # Address Book

  'Triage'                    => IBEX::Permission::TRIAGE,              # Triage

  'ADT Match'                 => IBEX::Permission::ADT_MATCH,           # ADT Match

  'Transfer'                  => IBEX::Permission::TRANSFER,            # Transfer

  'Disposition'               => IBEX::Permission::DISPOSITION,         # Disposition

  'Change Shift'              => IBEX::Permission::CHANGE_SHIFT,        # Change Shift

  'Chart Archive'             => IBEX::Permission::CHART_ARCHIVE,       # Chart Archive

  'Charge RN View'            => IBEX::Permission::CHARGE_RN_VIEW,      # Charge RN View

  'Change Site'               => IBEX::Permission::CHANGE_SITE,         # Change Site

  'My Patients'               => IBEX::Permission::MY_PATIENTS,         # My Patients

  'Orders'                    => IBEX::Permission::ORDERS,              # Orders

  'Visit History'             => IBEX::Permission::VISIT_HISTORY,       # Visit History

  'Signatures'                => IBEX::Permission::SIGNATURES,          # Signatures

  'Prescriptions'             => IBEX::Permission::PRESCRIPTIONS,       # Prescriptions

  'Education'                 => IBEX::Permission::EDUCATION,           # Education

  'On Call List'              => IBEX::Permission::ON_CALL_LIST,        # On Call List

  'Bed Control'               => IBEX::Permission::BED_CONTROL,         # Bed Control

  'Chart Coding'              => IBEX::Permission::CHART_CODING,        # Chart Coding

  'Instructions'              => IBEX::Permission::INSTRUCTIONS,        # Instructions

  'Change Patient'            => IBEX::Permission::CHANGE_PATIENT,      # Change Patient

  'Comments'                  => IBEX::Permission::COMMENTS,            # Comments

  'Update Archive'            => IBEX::Permission::UPDATE_ARCHIVE,      # Update Archive

  'Forms'                     => IBEX::Permission::FORMS,               # Forms

  'Imaging'                   => IBEX::Permission::IMAGING,             # Imaging

  'Inactivate Patients'       => IBEX::Permission::INACTIVATE_PATIENTS, # Inactivate Patients

  'Greet'                     => IBEX::Permission::GREET,               # Greet

  'Triage Append'             => IBEX::Permission::TRIAGE_APPEND,       # Triage Append

  'Ambulance'                 => IBEX::Permission::AMBULANCE,           # Ambulance

  'Final Diagnosis'           => IBEX::Permission::FINAL_DIAGNOSIS,     # Final Diagnosis

  'Withdraw Consent'          => IBEX::Permission::WITHDRAW_CONSENT,    # Withdraw Consent

  'Patient Documents'         => IBEX::Permission::PATIENT_DOCUMENTS,   # Patient Documents

  'Flowsheet'                 => IBEX::Permission::FLOWSHEET,           # Flowsheet

  'PicisPen'                  => IBEX::Permission::PICISPEN,            # PicisPen

  'Tracking Board'            => IBEX::Permission::TRACKING_BOARD,      # Tracking Board

  'Medication Services'       => IBEX::Permission::MEDICATION_SVC,      # Medication Services

  'View Patient Name'         => IBEX::Permission::VIEW_PAT_NAME,       # View Patient Name

  'View Complaint'            => IBEX::Permission::VIEW_COMPLAINT,      # View Complaint

  'Co-Sign'                   => IBEX::Permission::CO_SIGN,             # Co-Sign

  'Patient Notes'             => IBEX::Permission::PATIENT_NOTES,       # Patient Notes

  'Admission Request'         => IBEX::Permission::ADMISSION_REQUEST,   # Admission Request

  'HIS History'               => IBEX::Permission::HIS_HISTORY,         # HIS History

  'Call In'                   => IBEX::Permission::CALL_IN,             # Call In

  'Medication Reconciliation' => IBEX::Permission::MED_RECONCILIATION,  # Medication Reconciliation

  'Call Back'                 => IBEX::Permission::CALL_BACK,           # Call Back

  'Change Dept'               => IBEX::Permission::CHANGE_DEPT,         # Change Dept

  'Resource View'             => IBEX::Permission::UAT,                 # Resource View

  'Transcription'             => IBEX::Permission::TRANSCRIPTION,       # Transcription

  'CareBridge'                => IBEX::Permission::CAREBRIDGE,          # CareBridge

  'CareBridge Override'       => IBEX::Permission::CAREBRIDGE_OVERRIDE, # CareBridge Override Rationale

  'eRx'                       => IBEX::Permission::ERX,                 # e-Prescribing

  'Allergies'                 => IBEX::Permission::ALLERGIES,           # Allergies

  'Dosing Override'           => IBEX::Permission::DOSING_OVERRIDE,     # Dosing Override

  'My Tasks'                  => IBEX::Permission::MY_TASKS,            # My Tasks

  'Problem List'              => IBEX::Permission::PROBLEM_LIST,        # Problem List

  'Edit Signed Entry'         => IBEX::Permission::CHART_EDIT_POST_SIGN,# Edit chart entries after signature

  'Scribe'                    => IBEX::Permission::SCRIBE,              # 'Scribe'  

  'Direct Messaging'          => IBEX::Permission::DIRECT_MESSAGING,    # Direct Messaging

  'Care Coordinator Request'  => IBEX::Permission::CARE_COORD_REQUEST,  # Care Coordinator Request

  'Care Coordinator Charts'   => IBEX::Permission::CARE_COORD_CHART ,   # Care Coordinator Charts

);



#

# Method to return the operation permissions by label

#

# If called as a package method will return a simple hash with the labels as keys

# and the index into the permissions grid as the value.  The appropriate hash entries

# are removed based on site settings.

#

# If called as an object method will return a hash of hashes with the labels as keys

# The sub-hashes have the index and setting of that permission as values.  The appropriate

# hash entries are marked as HIDDEN based on site settings.

#

sub get_operation_perms_by_lbl {

  my $self = shift if ref $_[0] eq __PACKAGE__;

  my $org = shift;



  my %perms = ( $self ) ? $self->_get_perms_by_lbl( %operation_perms ) : %operation_perms;



  my $opts = IBEX::OrgOptions->new($org->{'opts'});





  # Take care of site-specific permissions

  if ( $self ) {

    $perms{ 'Call Back' }{ 'value' } = HIDDEN if $org->{ 'nct' } ne 'Y';

    $perms{ 'Transcription' }{ 'value' } = HIDDEN if $opts->is_NO(IBEX::OrgOptions::AUDIO_TRANSCRIPTION);



    unless ( $org->{ 'maxdepts' } > 1 ) {

      $perms{ 'Change Dept' }{ 'value' }  = HIDDEN;

      $perms{ 'Resource View' }{ 'value' } = HIDDEN;

    }



    unless ($opts->is_YES(IBEX::OrgOptions::CAREBRIDGE)) {

      $perms{'CareBridge'}{'value'} = HIDDEN;

      $perms{'CareBridge Override'}{'value'} = HIDDEN;

    }



    if ($opts->is_NO(IBEX::OrgOptions::ERX)) {

      $perms{'eRx'}{'value'} = HIDDEN;

    }



    unless ($opts->is_YES(IBEX::OrgOptions::DOSING_DECISION_SUPPORT)) {

      $perms{'Dosing Override'}{'value'} = HIDDEN;

    }

    

    unless ($org->{'gotmeds'} eq IBEX::OrgOptions::YES()) {

      $perms{'Medication Services'}{'value'} = HIDDEN; 

    }



    unless ($opts->is_YES(IBEX::OrgOptions::DIRECT_MESSAGING())) {

      $perms{'Direct Messaging'}{'value'} = HIDDEN;

    }

  }

  else {

    delete $perms{ 'Call Back' } if $org->{ 'nct' } ne 'Y';

    delete $perms{ 'Transcription' } unless $opts->is_YES(IBEX::OrgOptions::AUDIO_TRANSCRIPTION);



    unless ( $org->{ 'maxdepts' } > 1 ) {

      delete $perms{ 'Change Dept' };

      delete $perms{ 'Resource View' };

    }

    unless ($opts->is_YES(IBEX::OrgOptions::CAREBRIDGE)) {

      delete $perms{'CareBridge'};

      delete $perms{'CareBridge Override'};

    }

    

    unless ($org->{'gotmeds'} eq IBEX::OrgOptions::YES()) {

      delete $perms{'Medication Services'};

    }



    delete $perms{'eRx'} if ($opts->is_NO(IBEX::OrgOptions::ERX));



    unless ($opts->is_YES(IBEX::OrgOptions::DOSING_DECISION_SUPPORT)) {

      delete $perms{'Dosing Override'};

    }



    unless ($opts->is_YES(IBEX::OrgOptions::DIRECT_MESSAGING())) {

      delete $perms{'Direct Messaging'};

    }

  }



  %perms;

}



# All administration permissions as defined on the Permissions/Password screen

my %admin_perms = (

  'Doctors'                    => IBEX::Permission::DOCTORS,             # Doctors

  'Nurses'                     => IBEX::Permission::NURSES,              # Nurses

  'Associates'                 => IBEX::Permission::ASSOCIATES,          # Associates

  'Administrators'             => IBEX::Permission::ADMINISTRATORS,      # Administrators

  'Codes'                      => IBEX::Permission::CODES,               # Codes

  'Beds'                       => IBEX::Permission::BEDS,                # Beds

  'Devices'                    => IBEX::Permission::DEVICES,             # Devices

  'Terminals'                  => IBEX::Permission::TERMINALS,           # Terminals

  'Sites'                      => IBEX::Permission::SITES,               # Sites

  'Preferred Diagnosis'        => IBEX::Permission::PREF_DIAGNOSIS,      # Preferred Diagnosis

  'CPT Codes'                  => IBEX::Permission::CPT_CODES,           # CPT Codes

  'Security Tokens'            => IBEX::Permission::SECURITY_TOKENS,     # Security Tokens

  'Permissions'                => IBEX::Permission::PERMISSIONS,         # Permissions

  'Interfaces and Services'    => IBEX::Permission::INTERFACES,          # Interfaces and Services

  'Instructions'               => IBEX::Permission::INSTRUCTIONS_ADMIN,  # Instructions

  'Services'                   => IBEX::Permission::SERVICES,            # Services

  'Chart Admin/View'           => IBEX::Permission::CHART_ADMIN_VIEW,    # Chart Admin/View

  'Edit Forms'                 => IBEX::Permission::EDIT_FORMS,          # Edit Forms

  'Report Extract'             => IBEX::Permission::REPORT_EXTRACT,      # Report Extract

  'Passive Tracking'           => IBEX::Permission::PASSIVE_TRACKING,    # Passive Tracking

  'Fax Admin'                  => IBEX::Permission::FAX_ADMIN,           # Fax Admin

  'Print Queue'                => IBEX::Permission::PRINT_QUEUE,         # Print Queue

  'Medication Barcode Mapping' => IBEX::Permission::MED_BARCODE_MAPPING, # Medication Barcode Mapping

  'Record Changes'             => IBEX::Permission::RECORD_CHANGES,      # Record Changes

  'Audit Chart Views'          => IBEX::Permission::AUDIT_CHART_VIEWS,   # Audit Chart Views

  'Uploads'                    => IBEX::Permission::UPLOADS,             # Uploads

  'Resource View'              => IBEX::Permission::UAT_ADMIN,           # Resource View

);



#

# Method to return the administration permissions by label

#

# If called as a package method will return a simple hash with the labels as keys

# and the index into the permissions grid as the value.  The appropriate hash entries

# are removed based on site settings.

#

# If called as an object method will return a hash of hashes with the labels as keys

# The sub-hashes have the index and setting of that permission as values.  The appropriate

# hash entries are marked as HIDDEN based on site settings.

#

sub get_administration_perms_by_lbl {

  my $self = shift if ref $_[0] eq __PACKAGE__;

  my $org  = shift;



  my %perms = ( $self ) ? $self->_get_perms_by_lbl( %admin_perms ) : %admin_perms;



  # Take care of site-specific permissions

  if ( $self ) {

    $perms{ 'Resource View' }{ 'value' } = HIDDEN unless $org->{ 'maxdepts' } > 1;

  }

  else {

    delete $perms{ 'Resource View' } unless $org->{ 'maxdepts' } > 1;

  }



  %perms;

}



# All report permissions as defined on the Permissions/Password screen

my %reports_perms = (

  'Management Reports'          => IBEX::Permission::MANAGEMENT_RPTS,     # 'Management Reports'

  'Usage Reports'               => IBEX::Permission::USAGE_RPTS,          # 'Usage Reports'

  'Hour Returns'                => IBEX::Permission::FORTY_EIGHT_HRS_RPT, # '48 Hour Returns'

  'Documentation Status'        => IBEX::Permission::DOC_STATUS_RPTS,     # 'Documentation Status'

  'Joint Commission Log'        => IBEX::Permission::JOINT_COMM_LOG_RPT,  # 'Joint Commission Log'

  'Multiple Chart Print'        => IBEX::Permission::MULTI_CHART_PRT_RPT, # 'Multiple Chart Print'

  'Occupancy Report'            => IBEX::Permission::OCCUPANCY_RPT,       # 'Occupancy Report'

  'Risk Reports'                => IBEX::Permission::RISK_RPTS,           # 'Risk Reports'

  'Charge Reports'              => IBEX::Permission::CHARGE_RPTS,         # 'Charge Reports'

  'Event Tracking'              => IBEX::Permission::EVENT_TRACKING_RPT,  # 'Event Tracking'

  'System Status'               => IBEX::Permission::SYSTEM_STATUS_RPT,   # 'System Status'

  'Fax Reports'                 => IBEX::Permission::FAX_RPTS,            # 'Fax Reports'

  'Summary Report'              => IBEX::Permission::SUMMARY_RPT,         # 'Summary Report'

  'ORYX Report'                 => IBEX::Permission::ORYX_RPT,            # 'ORYX Report'

  'Plugin Reports'              => IBEX::Permission::PLUGIN_RPTS,         # 'Plugin Reports'

  'Interpretation Reports'      => IBEX::Permission::INTERPRETATION_RPTS, # 'Interpretation Reports'

  'Physician Desktop'           => IBEX::Permission::PHYSICIAN_DESK_RPT,  # 'Physician Desktop'

  'Staff Reports'               => IBEX::Permission::STAFF_RPTS,          # 'Staff Reports'

  'Service LOS Comparison'      => IBEX::Permission::SVC_LOS_RPTS,        # 'Service LOS Reports'

  'Rules Reports - Insight'     => IBEX::Permission::RULES_RPTS,          # 'Rules Reports'

  'Record Changes'              => IBEX::Permission::RECORD_CHANGES_RPT,  # 'Record Changes'

  'Physician Productivity'      => IBEX::Permission::PHYSICIAN_PROD_RPT,  # 'Physician Productivity'

  'Core Measures'               => IBEX::Permission::CORE_MEASURES_RPT,   # 'Core Measures'

  'Resource View Overrides'      => IBEX::Permission::UAT_OVERRIDES_RPT,   # 'Resource View Overrides'

  'Resource View Status Extract' => IBEX::Permission::UAT_STATUS_EXT_RPT,  # 'Resource View Status Extract'

  'SVC - Searchable Report'     => IBEX::Permission::SVC_SEARCH_RPT,      # 'SVC - Searchable Report'

  'Promoting Interoperability'      => IBEX::Permission::MEANINGFUL_USE_RPT,  # 'Promoting Interoperability'

  'Dashboards'                  => IBEX::Permission::DASHBOARDS,          # 'Dashboards'

  'Patient List Report'         => IBEX::Permission::PATIENT_LIST_RPT,    # 'Patient List Report'

  'Change Request Report'       => IBEX::Permission::CHANGE_REQUEST_RPT,  # Change Request Report

  'LAC Audit Report'            => IBEX::Permission::LAC_AUDIT_RPT,       # LAC Audit Report

);



#

# Method to return the reports permissions by label

#

# If called as a package method will return a simple hash with the labels as keys

# and the index into the permissions grid as the value.  The appropriate hash entries

# are removed based on site settings.

#

# If called as an object method will return a hash of hashes with the labels as keys

# The sub-hashes have the index and setting of that permission as values.  The appropriate

# hash entries are marked as HIDDEN based on site settings.

#

sub get_reports_perms_by_lbl {

  my $self = shift if ref $_[0] eq __PACKAGE__;

  my $org  = shift;



  my %perms = ( $self ) ? $self->_get_perms_by_lbl( %reports_perms ) : %reports_perms;



  # Take care of site-specific permissions

  if ( $self ) {

    unless ( $org->{ 'maxdepts' } > 1 ) {

      $perms{ 'Resource View Overrides' }{ 'value' }      = HIDDEN;

      $perms{ 'Resource View Status Extract' }{ 'value' } = HIDDEN;

    }

  }

  else {

    unless ( $org->{ 'maxdepts' } > 1 ) {

      delete $perms{ 'Resource View Overrides' };

      delete $perms{ 'Resource View Status Extract' };

    }

  }



  %perms;

}



#

# Private method that constructs a hash of hashes of permission labels

# and their appropriate index and current setting for this object

#

sub _get_perms_by_lbl {

  my $self  = shift;

  my %perms = @_;

  for my $key ( keys %perms ) {

    my $idx = $perms{ $key };

    delete $perms{ $key };

    $perms{ $key }{ 'index' } = $idx;

    $perms{ $key }{ 'value' } = $self->get_perm( $idx );

  }



  %perms;

}



# This subroutine will return a hash with the indices of the permissions

# in the grid string as the keys and the labels of the permissions as the

# values.

#

# This is a package method and not an object method.

#

sub get_all_permissions_by_idx {

  reverse( %operation_perms, %admin_perms, %reports_perms, PASSWORD_ADMIN_LBL, IBEX::Permission::PASSWORD_ADMIN );

}



1;


