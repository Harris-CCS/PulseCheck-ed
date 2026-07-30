use strict;

# Package: IBEX::WS:DDS
#
# Purpose: Provide routines used in the setup of dosing decision support web
#          service calls
#
# Methods: calculate_AgeInDays
#          calculate_BSA
#          dds_parameters
#          drc_msg_output
#          _required_lookup
#
# Tests:   IBEX_WS_DDS.t

package IBEX::WS::DDS;
use IBEX::DataItems;
use IBEX::DB;
use IBEX::DrugDB;
use IBEX::OrgOptions;
use IBEX::Override;
use IBEX::Permission;

use POSIX qw(pow);

use constant {

  # Database table 'status' column value that represents an active entry
  ACTIVE_STATUS_FLAG     => 'A',

  # Default web service call delay in milliseconds.  Used if 'delay' is not
  # provided to dds_parameters()
  DEFAULT_WS_DELAY_MS    => 2000,

  # Default web service response timeout in milliseconds.  Used if
  # org.ddstimeout is not set.
  DEFAULT_TIMEOUT_MS     => 2000,

  # ibex..idx.type column values for codesets used by this module
  DDS_OVERRIDE_TYPE      => 'DO',
  MEDICATION_ROUTE_TYPE  => 'AC',

  # database_info.data_version column value expected when a site is
  # using FDB instead of Multum
  MEDICATION_DB_FDB_FLAG => 'FDB',

  # SQL for codeset reads from ibex..idx
  IDX_SQL => "SELECT * FROM idx WHERE site=? AND type=? AND status=? ORDER BY misc2",

  # TermTypeIDs
  MULTUM_TERMTYPE => 8,
  FDB_TERMTYPE    => 9,

  # Dose Range Checking Status
  DRC_PASSED        => 'passed',
  DRC_FAILED        => 'failed',
  DRC_TIMEDOUT      => 'timedout',
  DRC_UNABLETOCHECK => 'unabletocheck',
};

# Because of age gaps in dosing data, we may need to change certains ages to
# different ages to get them into the next range.  Define those here.  All ages
# are represented in days.
#
# Structure is a hash where the keys are TermTypeID constants, and the values
# are hashes where each key is the patient's actual age in days, and the value
# is the age in days that should be sent to the DDS service.
use constant AGE_OVERRIDES => {
  MULTUM_TERMTYPE() => {
    28 => 30,
    29 => 30,
  },

  FDB_TERMTYPE() => {

  },
};

# Method:  calculate_AgeInDays
#
# Purpose: Determine a patient's age in days
#
# Params:  0: Patient's DOB (pat/hst.dob)
#          1: Triage date/time (14-digit ibex number format)
#
# Returns: The patient's age in days.  If the patient is calculated to be
#          less than 1 day old, 1 day is returned.  This is the minimum age
#          within the system when the patient has a DOB.  If no DOB has been
#          specified, age in days is 0 for DDS.
sub calculate_AgeInDays {
  my ($DOB, $triage) = @_;

  # No DOB = 0 days old
  return 0 unless ($DOB && $DOB > 0);

  # Use hours, minutes, and seconds from triage time as hours, minutes, and
  # seconds for DOB
  $DOB = substr($DOB, 0, 8) . substr($triage, 8, 14);

  my $diff_dt;

  require IBEX::Time;
  # Only use DateTime when the patient was born before 1970 (IBEX::Time can
  # handle everything else)
  if (substr($DOB, 0, 4) < 1970) {
    require DateTime;

    my ($dobyy, $dobmm, $dobdd, $dobhh, $dobmin, $dobsec) = IBEX::Time::parse_time_info($DOB);
    my ($triyy, $trimm, $tridd, $trihh, $trimin, $trisec) = IBEX::Time::parse_time_info($triage);

    my $DOB_dt = DateTime->new(
      year   => $dobyy,  month  => $dobmm,  day    => $dobdd,
      hour   => $dobhh,  minute => $dobmin, second => $dobsec,
    );

    my $triage_dt = DateTime->new(
      year   => $triyy,  month  => $trimm,  day    => $tridd,
      hour   => $trihh,  minute => $trimin, second => $trisec,
    );

    $diff_dt = $triage_dt->subtract_datetime_absolute($DOB_dt)->in_units('seconds');
  } else {
    $diff_dt = IBEX::Time::diff_seconds($DOB, $triage);
  }

  # Calculate age in days from seconds, rounding to the nearest day
  my $age = int(($diff_dt / IBEX::Time::SECONDS_IN_DAY()) + .5);

  # Age less than 1 day old is treated as 1 day.
  return ($age < 1) ? 1 : $age;
}

# Method:  calculate_BSA
#
# Purpose: Given a height and weight, determine a patient's BSA
#          (body surface area)
#
# Params:  0: Patient's height
#          1: Patient's weight
#
# Returns: Calculated BSA
sub calculate_BSA {
  my ($height, $weight) = @_;

  my $BSA;
  return $BSA unless $weight;

  $weight = sprintf('%.1f', -$weight) if ($weight < 0);

  # Sick Childrens in Toronto Formula
  if ($weight < 10) {
    $BSA = (pow($weight, 0.75) * 0.09224);
  } elsif ($weight < 30) {
    $BSA = (pow($weight, 0.66) * 0.09837);

  # Dubois and Dubois Formula
  } elsif ($height > 0) {
    $BSA = ((pow($weight, 0.425) * pow($height, 0.725)) * 0.007184);
  }

  return sprintf('%.4f', $BSA);
}

# Method:  dds_parameters
#
# Purpose: Set up the parameters required for the dds_setup() JavaScript
#          function in javascript/dds.js, and return the JavaScript code
#          used to "install" DDS on a particular page.
#
# Params:  0: Arguments hash ref with the following:
#
#             REQUIRED:
#             'pat'         : Patient information hash reference
#                             - Needs pat/hst.ibex and pat/hst.site at minimum
#             'org'         : Site information hash reference
#                             - Needs org.site at minimum
#             'drs'         : User information hash reference
#                             - Needs drs.num at minimum
#
#          Note that none of these are required if the 'basic' flag (below) is provided.
#
#             OPTIONAL:
#             'db'          : Database handle
#             'basic'       : Flag to return only the minimum setup code
#                             necessary for monograph display
#
#             SUGGESTED (failure to provide will cause DDS JS setup issues):
#             'DoseAmount'  : Input field used to pull dose amount value
#             'DoseUnit'    : Input field used to pull dose unit value
#             'RouteID'     : Input field used to pull route ID value
#             'TermID'      : Input field used to pull drug ID value
#             'StatusCell'  : Element where DDS information is displayed
#
#             OPTIONAL:
#             'formSubmit'  : JS function called when the form is submitted.
#             'medName'     : Input field used to pull medication/drug name
#             'reconfigure' : JS function called when new drugs are loaded into
#                             the page.  (For instance: Rx Quick List loading
#                             duplicate drugs by clicking on the expand/
#                             collapse arrow)
#             'ResultsCell' : Element where other DDS information is displayed
#             'triggerElem' : Element that triggers DDS setup for a particular
#                             drug when clicked
#
#          Note that DoseAmount, DoseUnit, RouteID, and TermID values can have
#          a unique identifier placeholder ($$uniq$$) put into them for screens
#          where multiple drugs can be ordered.
#          For instance: Providing 'unit$$uniq$$_sel' for DoseUnit and then
#          clicking on the checkbox to order drug 27506, will look in the input
#          field named 'unit27506_sel' to get the dose unit value for that
#          particular drug.
#
# Returns: A string of JavaScript used for DDS
sub dds_parameters {
  my %args = %{shift()};

  my ($pat, $org, $drs, $DB) = delete @args{'pat', 'org', 'drs', 'db'};
  $DB ||= IBEX::DB->allocate();

  my $drugdb  = IBEX::DrugDB->new( $org, $DB );

  # Set TermTypeID (Medication Database Provider) parameter
  my $org_opts = IBEX::OrgOptions->new($org->{'opts'});
  my $drug_db_vendor = $org_opts->get_option(IBEX::OrgOptions::DRUG_DB_VENDOR());
  if ($drug_db_vendor eq IBEX::OrgOptions::FDB() || $drug_db_vendor eq IBEX::OrgOptions::CAN_FDB()) {
    $args{'TermTypeID'} = FDB_TERMTYPE;
  }
  elsif ($drug_db_vendor eq IBEX::OrgOptions::MULTUM()) {
    $args{'TermTypeID'} = MULTUM_TERMTYPE;
  }
  else {
    $args{'TermTypeID'} = "''";
  }

  my $basic_dds_return =
    '<script src="/javascript/dds.js"></script>' .
    '<script type="text/javascript">var termTypeID = ' . $args{'TermTypeID'} . ';';

  # If the basic return has been requested, we're done.
  # Return only the minimum necessary output for dosing monographs to work
  if ($args{'basic'}) {
    return $basic_dds_return . '</script>';
  }

  # Get any missing required org table values
  _required_lookup($DB, 'org',  ['opts', 'medroutecs', 'ddsorcs', 'pedage', 'ddstimeout'], $org, ['site']);

  $args{'delay'} ||= DEFAULT_WS_DELAY_MS;

  # Set timeout - default to 2 seconds
  $args{'tout'} = $org->{'ddstimeout'} ? ($org->{'ddstimeout'} * 1000) : DEFAULT_TIMEOUT_MS;

  # If DDS is not turned on, we're done.
  # Return only the minimum necessary output for dosing monographs to work
  if ($org_opts->get_option(IBEX::OrgOptions::DOSING_DECISION_SUPPORT()) ne IBEX::OrgOptions::YES()) {
    return $basic_dds_return . '</script>';
  }

  # Figure out which table (pat/hst) this patient is stored in
  my $table = ($pat->{'exitdate'} ? 'hst' : 'pat');

  # Get any missing required pat/hst and drs table values
  _required_lookup($DB, $table, ['dob', 'height', 'weight'], $pat, ['ibex','site']);
  _required_lookup($DB, 'drs',  ['grid',                  ], $drs, ['num']);

  # Set route mappings
  $args{'route_desc'} = $drugdb->get_routes();

  my %routes;
  while(my $res = $DB->select_rows(IDX_SQL, $org->{'medroutecs'}, MEDICATION_ROUTE_TYPE, ACTIVE_STATUS_FLAG)) {
    $routes{lc $res->{'name'}} = $res->{'misc4'};
  }

  while (my ($k, $v) = each %{$args{'route_desc'}}) {
    $routes{lc $v} = $k;
  }

  $args{'routes'} = \%routes;

  # Set override permission
  my $permissions = IBEX::Permission->new($drs->{'grid'});
  my $override_perm = $permissions->get_perm(IBEX::Permission::DOSING_OVERRIDE());
  $args{'overridePerm'} = ($override_perm ne IBEX::Permission::WRITE_PERM()) ? IBEX::Permission::EXCLUDE_PERM() : $override_perm;

  # Set override parameters
  my $data_items = IBEX::DataItems->new({'site'=>$org->{'site'}, 'db'=>$DB, 'page'=>IBEX::DataItems::MEDICATION_SERVICES()});
  my $override_item = $data_items->get(IBEX::DataItems::DDS_OVERRIDE());
  $args{'overrideItem'} = ($override_item =~ /[PAR]/) ? $override_item : 'A';

  my $override = IBEX::Override->new('db' => $DB, 'type' => DDS_OVERRIDE_TYPE, 'cs' => $org->{'ddsorcs'});
  $args{'override'} = $override->get_override_display('DRC');

  # Set weight parameter.  Store weight in its own variable to avoid changing
  # weight in patient information hash.
  my $weight = $pat->{'weight'};
  $weight = sprintf('%.1f', -$pat->{'weight'}) if ($weight < 0);
  $args{'WeightInKG'} = $weight;

  # Set BSA parameter
  $args{'BSA'} = calculate_BSA($pat->{'height'}, $weight);

  # Set age parameter, doing age conversion if necessary
  my $age = calculate_AgeInDays(@{$pat}{'dob','ibex'});
  if (defined AGE_OVERRIDES()->{$args{'TermTypeID'}} &&
      defined AGE_OVERRIDES()->{$args{'TermTypeID'}}->{$age}) {
    $age = AGE_OVERRIDES()->{$args{'TermTypeID'}}->{$age};
  }
  $args{'AgeInDays'} = $age;

  # Set autoCheck parameter - different settings for Rx vs. Med Services
  my $check = $org_opts->get_option(
    ($IBEX::AUTH::GLPAGE =~ /^(?:ibex73|ibex07)$/) ?
      IBEX::OrgOptions::RX_DDS_DOSE_RANGE_CHECK() :
      IBEX::OrgOptions::MED_SVC_DDS_DOSE_RANGE_CHECK()
  );

  require JSON;

  # Automatic checking for all, or automatic checking for pediatric and this
  # is a pediatric patient (adjust the pedage to make sure the entire year is accounted for)
  if ($check eq IBEX::OrgOptions::CHECK_ALL() ||
      ($args{'AgeInDays'} && $args{'AgeInDays'} <= (365 * ($org->{'pedage'} + 1)) && $check eq IBEX::OrgOptions::CHECK_PEDIATRIC())) {
    $args{'autoCheck'} = JSON::true();

  # Automatic checking turned off (Rx screens only) - no DDS support
  } elsif ($check eq IBEX::OrgOptions::CHECK_OFF()) {
    return $basic_dds_return . '</script>';

  # Manual checking
  } else {
    $args{'autoCheck'} = JSON::false();
  }

  my $JSON = new JSON;

  return
         '<script src="/javascript/override.js"></script>' .
         $basic_dds_return .
         'var ibex=' . $pat->{'ibex'} . ';' .
         'var DDSParams=' . $JSON->encode(\%args) . ';' .
         'queueOnload("setupDDS(DDSParams)");' .
         '</script>';
}

# Method:  drc_msg_output
#
# Purpose: Fabricate a drc message for printout or display, based on drc status and other information
#
# Params:  0: ref to an entry in drc_results table.
#
# Returns: A line of text for printout or display
sub drc_msg_output {
  my $drc_ref = shift;
  my $drc_output;
  my $drc_status  = $drc_ref->{'status'};
  my $drc_message = $drc_ref->{'message'};

  if ($drc_status eq DRC_PASSED) {
    $drc_output = 'Single Dose Range Checking Passed';
  }
  elsif ($drc_status eq DRC_FAILED) {
    $drc_output = $drc_ref->{'message'};
    $drc_output .= ' - '. $drc_ref->{'override_description'} if $drc_ref->{'override_description'};
  }
  elsif ($drc_status eq DRC_UNABLETOCHECK) {
    $drc_output = 'Unable to Check';
    $drc_output .= ' - '. $drc_message if $drc_message;
  }
  elsif ($drc_status eq DRC_TIMEDOUT) {
    $drc_output = 'Unable to Check - Dose Range Checking service timed out';
  }
  elsif (!$drc_status) {
    $drc_output = 'Dose Range Not Checked';
  }

  return $drc_output;
}

# Method:  _required_lookup
#
# Purpose: Get any missing required database table column values
#
# Params:  0: Database handle
#          1: Database table to look in
#          2: Reference to a list of column names to look up
#          3: Reference to a hash of current database table information
#          4: Reference to a list of column names to use for lookup criteria
#
# Returns: None. Sets retrieved information in hash referenced by $current_data
sub _required_lookup {
  my ($db, $table, $fields, $current_data, $lookup_criteria) = @_;

  my @lookup = grep { !exists $current_data->{$_} } @{$fields};
  if(@lookup) {
    my $res = $db->select_row("SELECT " . join(',', @lookup) . " FROM $table WHERE " . join(' AND ', map { "$_=?" } @{$lookup_criteria}), @{$current_data}{@{$lookup_criteria}});
    @{$current_data}{@lookup} = @{$res}{@lookup} if %{$res};
  }

  return;
}

1;
