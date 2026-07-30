package IBEX::DisplayOptions;

use strict;

# Package: IBEX::DisplayOptions
#
# Purpose: Create an object for easy access to find and/or update drs.shw
#
# Methods: new
#          get_option   - Returns an drs.shw substring value
#          save_options - Save the updated drs.shw for a user
#          set_option   - Set a drs.shw substring value
#
# Tests:

use base 'IBEX::Grid_field';

use constant SHW_GRID_SIZE    => 40;
use constant DEFAULT_SHW_GRID => IBEX::Grid_field::DEFAULT_VALUE x SHW_GRID_SIZE;

# All possible option values - note that some values are specific for certain options
use constant {

                # Current Meds and Rules display
                SHOW_ACTIVE         => 'H',
                SHOW_ALL            => 'S',

                # Section display on the right side of the Chart
                COLLAPSED           => '0',
                EXPANDED            => '1',

                # Charting type
                STANDARD            => '0',
                TABBED              => '1',

                # Tracking board sort columns
                AGE                 => 'G',
                ATTENDING_EXTENDER  => 'O',
                BED                 => 'B',
                BROSELOW            => 'W',
                DISPOSITION         => 'X',
                LOS                 => 'L',
                MEDREC              => 'M',
                NURSE               => 'N',
                NURSE_EXTENDER      => 'U',
                PATIENT_NAME        => 'A',
                PHYSICIAN           => 'D',
                RESIDENT            => 'R',
                URGENCY             => 'Z',

                # Record views
                ACTIVE_AND_INACTIVE => 'I',
                ACTIVE_ONLY         => 'A',

                # Font sizes
                LARGE               => '4',
                MEDIUM              => '3',
                SMALL               => '1',
                STANDARD            => '2',

                # Style sheets
                COLORBLIND          => '2',
                STANDARD            => '1',

                # Sort directions
                ASCENDING           => 'A',
                DESCENDING          => 'D',

                # Patient View
                ALL_PATIENTS        => '0',
                MINE_AND_NONE       => '2',
                MY_PATIENTS         => '1',

                # Charge Nurse View
                CHARGE_NURSE_OFF    => '0',
                CHARGE_NURSE_ON     => '1',

                # User name display in header
                SHOW_INITIALS       => 'I',
                SHOW_NAME           => 'N',

                # Print Preview format
                HTML                => 'H',
                PDF                 => 'F',

                # Barcode lookup
                MEDICATION_SERVICES => 'M',
                MY_PATIENTS         => 'P',

                # Tracking board type
                AERIAL_VIEW         => 'A',
                TABBED_VIEW         => 'T',

                # Admin->Services View
                DEPARTMENT          => 'D',
                SERVICE_TYPE        => 'S',

                # Quick List ordering
                ALPHABETICAL        => 'A',
                CATEGORICAL         => 'C',

                # Med Svc default tab and default search
                FREE_TEXT           => 'F',
                GROUP               => 'G',
                QCPR_PROCEDURE      => 'C',
                QCPR_PRODUCT        => 'P',
                QUICK_LIST          => 'Q',
                SEARCH              => 'S',
                FORMULARY           => 'F',

                # Default options
                YES                 => 'Y',
                NO                  => 'N',

                # Patient filtering
                ALL                 => '0',
                MINE                => '1',
                MINE_AND_NONE       => '2',
};

# Options and their position in the grid string
use constant {
               MY_TASKS_FILTER               =>  0, # My Tasks patient filter
               INACTIVE_CURRENT_MED_DISPLAY  =>  1, # Hide/Show inactive current meds
               CHART_SECTION_DISPLAY         =>  2, # Expanded/Collapsed sections in right side of Chart
               MACROS_IGNORE_OTHER_USERS     =>  3, # Whether macros ignore entries made by other users
               TOUCH_SCREEN_FRIENDLY         =>  4, # Touch-screen friendly style sheet
               TABBED_CHARTING               =>  5, # Use tabbed charting
               TRACKING_BOARD_SORT           =>  6, # Primary sort key for the MTB
               ADMIN_RULES_DISPLAY           =>  7, # Show Active/All rules in Admin->Rules
               RECORD_STATUS_SHOWN           =>  8, # Show Active/All records
               ERX                           =>  9, # E-Prescribing
               FONT_SIZE                     => 10, # Font size
               STYLESHEET                    => 11, # Selected stylesheet
               RX_WRITER_USE_AGREEMENT       => 12, # Whether Rx/Med Svc use agreement has been accepted
               ORDERS_SELECT_ALL             => 13, # Orders option to select/deselect all
               TRACKING_BOARD_SORT_DIRECTION => 14, # Tracking board sort direction
               PATIENT_VIEW                  => 15, # Patient View (All/Mine/Mine and None)
               CHARGE_NURSE_VIEW             => 16, # Charge Nurse View on MTB
               MACRO_EDIT_BEFORE_ENTRY       => 17, # Macro edit before entry
               MY_PATIENTS_FILTER            => 18, # My Patients shows only patients w/out disposition
               CCOW                          => 19, # CCOW
               USER_NAME_DISPLAY_IN_HEADER   => 20, # User name display in header
               PRINT_PREVIEW_FORMAT          => 21, # PDF or HTML print preview
               SHOW_EMPTY_BEDS               => 22, # Show empty beds on MTB
               AUDIO_TRANSCRIPTION_NAG       => 23, # Turn off the Audio Transcription "nag" screen
               BARCODE_LOOKUP_DESTINATION    => 24, # Scanned barcodes to go Med Svc or My Patients
               CHART_CODING_CPT_AGREEMENT    => 25, # Whether CPT agreement in Chart Coding has been accepted
               TRACKING_BOARD_VIEW_TYPE      => 26, # Tabbed/Aerial MTB view
               ADMIN_SERVICES_VIEW           => 27, # Dept/Service Type default view on Admin->Services
               MED_SVC_QL_ORDERING           => 28, # Medication Services Quick List ordering
               RX_QL_ORDERING                => 29, # Rx Quick List ordering
               MED_SVC_DEFAULT_TAB           => 30, # Default tab on Med Svc.
               INACTIVE_IMAGE_DISPLAY        => 31, # Hide/show inactive images
               USER_FRIENDLY_REPORT_EXTRACT  => 32, # User friendly dates, LOS, and ages on report extracts
               ERX_AGREEMENT                 => 33, # eRx use agreement
               MED_SVC_SEARCH                => 34, # Med Svc search radio button
               #####                         => 35, # AVAILABLE OPTION
               #####                         => 36, # AVAILABLE OPTION
               #####                         => 37, # AVAILABLE OPTION
               #####                         => 38, # AVAILABLE OPTION
               #####                         => 39, # AVAILABLE OPTION
               #####                         => 40, # AVAILABLE OPTION
};


# Method: new
#
# Purpose: Create a new IBEX::DisplayOptions object
#
# Params: 0: (optional) - The drs.shw grid for a user
#
# Returns: A new IBEX::DisplayOptions object
sub new{
  my ($class, $current_shw_grid) = @_;
  return $class->SUPER::new($current_shw_grid || DEFAULT_SHW_GRID, SHW_GRID_SIZE);
}

# Method: get_option
#
# Purpose: Get a specific option's current setting
#
# Params: 0: The option whose setting you want
#
# Returns: The option's setting or an empty string on an invalid
#          option
sub get_option {
  my $self = shift;
  my $idx  = shift;

  my $opt = $self->get_index($idx);

  return $opt;
}

# Method: save_options
#
# Purpose: Save the display options for a particular user
#
# Params: 0: The user's drs.num
#         1 (optional): an IBEX::DB object
#
# Returns: The return value for executing the SQL update
sub save_options {
  my $self = shift;
  my $num = shift;
  my $idb = shift;

  unless ($idb) {
    require IBEX::DB;
    $idb = IBEX::DB->allocate();
  }
  my $sql = 'update drs set shw = ? where num = ?';
  return $idb->execute($sql, $self->get_string, $num);
}

# Method: set_option
#
# Purpose: Set a specific option's current setting
#
# Params: 0: The option whose setting you want to set
#
# Returns: true if display option setting successful
sub set_option {
  my $self  = shift;
  my $idx   = shift;
  my $value = shift;

  return $self->set_index($idx, $value);
}

1;
