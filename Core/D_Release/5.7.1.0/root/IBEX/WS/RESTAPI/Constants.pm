use strict;

# Package: IBEX::WS::RESTAPI::Constants
#
# Purpose: Constants for IBEX::WS::RESTAPI
#
# Usage:   The constants will be in the IBEX::WS::RESTAPI::Constants namespace by default
#          If it is safe to export all constants to the calling namespace, do:
#              use IBEX::WS::RESTAPI::Constants qw(:all);
package IBEX::WS::RESTAPI::Constants;

use parent 'IBEX::Constants';

use constant {
  ADDITIONAL_DIAGNOSIS   => 200,
  FINAL_DIAGNOSIS        => 201,
  ADMITTING_DIAGNOSIS    => 203,
  SERVICE_CODE           => 210,
  CHARGE_SERVICE_CODE    => 220,
  ADDITIONAL_PROFEE      => 300,
  PRIMARY_PROFEE         => 301,
  ACTIVE                 => 'A',
  SENT                   => 'S',
  PROCESSING             => 'P',
  NONBILLABLE            => 'T',
  FAILED                 => 'F',
  CHARGE_CODES           => 'Q',
  PHYSICIAN_BILLING      => 'P',
  FACILITY_BILLING       => 'H',
  SUPPLY_CHARGE          => 'S',
  EMPTY_STRING           => q{},
  IMAGE_TIFF             => 'image/tiff',
  APPLICATION_PCL        => 'application/pcl',
  APPLICATION_PDF        => 'application/pdf',
  APPLICATION_XML        => 'application/xml',
  APPLICATION_POSTSCRIPT => 'application/postscript',
  ASCII_TEXT             => 'ascii/text',
  INTERFACE_USER_ID      => 1,
  ECTAS_USER_ID          => -1,
  TEXT_XML               => 'text/xml',
  NO_BILLING_REQUESTED   => 0b00000000,
  CPTS_REQUESTED         => 0b00000001,
  SVCS_REQUESTED         => 0b00000010,

  # Error messages
  ERROR_INVALID_IBEX        => 'Invalid IBEX number (%s).',
  ERROR_PATIENT_IS_INACTIVE => 'Invalid IBEX number (%s). Patient is inactive.',
  SUCCESS => 1,
  FAILURE => 0,
  
  TRUE  => 1,
  FALSE => 0,

  YES => 'Y',
  NO => 'N',

  ACCOUNT_COLUMN_NAME            => 'acctnum',
  ECTAS_ID_COLUMN_NAME           => 'patient_id',
  BYPASS_TRIAGE_LOG_CODE_MESSAGE => 'history filter HSF directive ( DoNotProcessTriageMessageForArchivePatient ) is set to Y',

   # codes used for touchpoint.dbo.pie_hl7_log table
  'DOCTORS_ERROR_CODE'        => 'PE_2',
  'LOGGER_ERROR_CODE'         => 'PE_111',
  'LOG_INFO_CODE'             => 'PM_60',
  'INSURANCE_FILE_ERROR_CODE' => 'PE_12',
  'BYPASS_TRIAGE_LOG_CODE'    => 'PM_23',
  'REG_TIME_CALC_FAIL_CODE'   => 'PE_61',
  'LOG_SUCCESS_CODE'          => 'PM_59',

};

BEGIN {
  IBEX::Constants::setup_export();
}

1;
