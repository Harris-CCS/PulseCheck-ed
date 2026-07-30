use strict;

## Package: IBEX::WS::RESTAPI::Interfaces::HL7::ADT;
##
## Purpose: Parent class for common functionality between all ADT types of processing
##
## Methods:
##
package IBEX::WS::RESTAPI::Interfaces::HL7::ADT;
use IBEX::WS::RESTAPI::Constants qw(:all);
use base 'IBEX::WS::RESTAPI::Interfaces::HL7';
use IBEX::WS::RESTAPI::Interfaces::TPED::Logger;

# Perl modules
use File::Path;
use Time::Local;

# Core classes
use IBEX::Time;
use IBEX::Patient;
use IBEX::Patient;
use IBEX::Demographics;
use IBEX::Drs;
use IBEX::EMR;
use IBEX::EMR::Line;
use IBEX::EMR::Line::DataSegment;
use IBEX::Flowsheet;
use IBEX::Utils;

use constant {

  'DOB_FORMAT' => '%4d%02d%02d',

  # used for past med history adding to chart
  'ABNORMAL_YES'   => 'Y',
  'NCT_NUMBER'     => 3,

  'INTERFACE_ID' => 0,
  'INTERFACE_USERNAME' => '',

  'ARCHIVE'        => 'archive',
  'TRIAGE'         => 'triage',
  'TRACKING_BOARD' => 'trackingboard',

  # Chart
  'NO_LABEL' => undef,

  # eCTAS
  'ECTAS_TYPE' => 'ectas',

  # Table names
  'ARCHIVE_TABLE'         => 'ibex.dbo.hst',
  'TRIAGE_TABLE'          => 'ibex.dbo.adt',
  'TRACKING_BOARD_TABLE'  => 'ibex.dbo.pat',

  #Error formats
  'ERROR' => "Error - %s",
  'ERROR_NO_PATIENTS_FOUND' => "No patients found matching site: %s - table: %s - column: %s - value: %s",
  'ERROR_MULTIPLE_PATIENTS_FOUND' => "Multiple patients found matching site: %s - table: %s - column: %s - value: %s",

  # HIE Trigger Format and directory path format
  # site#___medrec#___acctnum#___lastname___firstname___personID
  'HIE_TRIGGER_FILE_FORMAT' => "%s___%s___%s___%s___%s___%s",
  'HIE_TRIGGER_DIRECTORY'   => "%slink\\pie\\link\\hiequeue\\outbound\\ccd\\hieadt",
  'HIE_TRIGGER_FILE_PATH'   => "%s\\%s",
  'INS_FILE_DIRECTORY'      => "%slink\\ins\\",
  'UNDERSCORE_FILE'         => "%s%s_%s.txt",
  'NO_UNDERSCORE_FILE'      => "%s%s%s.txt",

  # race code idx table
  'RACECODE' => 'R',

  # SQL queries
  'INSERT_ADDRESS_TABLE'           => 'INSERT INTO ibex.dbo.adr ( %s ) VALUES ( ?,?,?,?,?,?,?,?,?,?,? )',
  'UPDATE_ADDRESS_TABLE'           => 'UPDATE ibex.dbo.adr SET %s WHERE site = ? and medrec = ?',
  'UPDATE_TRACKING_BOARD_TABLE'    => 'UPDATE ibex.dbo.pat SET %s WHERE ibex = ? AND site = ?',
  'QUERY_ADDRESS_TABLE'            => 'SELECT * FROM ibex.dbo.adr WHERE site = ? AND medrec = ? ',
  'QUERY_IBEX_ROOT'                => 'SELECT root FROM ibex.dbo.org WHERE site = ?',
  'QUERY_HIE_SETTING'              => 'SELECT gothie FROM ibex.dbo.org WHERE site = ?',
  'QUERY_SITE_CONFIGURATION'       => 'SELECT %s FROM ibex.dbo.org WHERE site = ?',
  'QUERY_IBEX_BY_ACCTNUM_AND_SITE' => 'SELECT ibex FROM %s WHERE acctnum = ? AND site = ?',
  'QUERY_IBEX_BY_ECTASID_AND_SITE' => 'SELECT ibex FROM ibex.dbo.patient_id AS ID ' .
                                      'JOIN ibex.dbo.patient_id_type AS TYPE ON TYPE.patient_id_type_id = ID.patient_id_type_id ' .
                                      'WHERE ID.patient_id = ? AND ID.site = ? AND TYPE.type = ?',
  'QUERY_ACCTNUM_BY_SITE'          => 'SELECT acctnum FROM ibex.dbo.adt WHERE acctnum = ? AND site = ?',
  'QUERY_PATIENT_DATA'             => 'SELECT * FROM %s WHERE site = ?  AND %s = ?',
  'QUERY_PATIENT_DATA_ECTAS'       => 'SELECT * FROM %s JOIN ibex.dbo.patient_id ON ibex.dbo.patient_id.ibex = %s.ibex WHERE %s.site = ? AND %s= ?',
  'QUERY_PATIENT_LOSECS'                   => 'SELECT losecs FROM ibex.dbo.trx WHERE ibex = ? AND site = ? AND type = ? AND service = ? AND status = ?',
  'QUERY_TRIAGE_COUNT_BY_PATIENT_DATA_AND_SITE' => 'SELECT count(*) AS count FROM %s WHERE last = ? AND first = ? AND dob = ? AND gender = ? AND site = ?',
  'QUERY_TB_COUNT_BY_PATIENT_DATA_AND_SITE'     => 'SELECT count(*) AS count FROM %s WHERE lname = ? AND fname = ? AND dob = ? AND gender = ? AND site = ?',
  'QUERY_IBEX_BY_PATIENT_DATA_AND_SITE'         => 'SELECT ibex FROM %s WHERE last = ? AND first = ? AND dob = ? AND gender = ? AND site = ?',

  'eCTAS_USER' => -1,
};

# array of all doctory types
use constant DOCTOR_TYPES_TO_PROPERTIES => {
  'att' => 'attending_doctor_idnumber',
  'adm' => 'admitting_doctor_idnumber',
  'ref' => 'referring_doctor_idnumber',
};

# SQL columns for ibex.dbo.adr table
use constant PATIENT_ADDRESS_FIELDS => qw[
  addr1 addr2 city state zip county h_phone w_phone datechg site medrec
];

# this is the "Action" attribute value from XML
use constant TRIGGER_TYPES => {
  'TRIAGE'                    => 'TRIAGE',
  'TRANSFER'                  => 'TRANSFER',
  'REMOVE_FROM_ER'            => 'REMOVE_FROM_ER',
  'MERGE_PATIENT_INFO'        => 'MERGE_PATIENT_INFO',
  'UPDATE_PATIENT_INFO'       => 'UPDATE_PATIENT_INFO',
  'MERGE_PATIENT_ACCOUNT'     => 'MERGE_PATIENT_ACCOUNT',
  'MERGE_PATIENT_MEDREC'      => 'MERGE_PATIENT_MEDREC',
  'UPDATE_ALLERGY_MEDICATION' => 'UPDATE_ALLERGY_MEDICATION',
};

# use for loading site configuration
use constant SITE_CONFIG_COLUMNS => qw[
  anyname1 anyname2 anyname3 anyname4 anyname5 anyname6 anyname7 anyname8 admdoc attdoc refdoc langcs paycs racecs
  ttrancs admitcs anycs1 anycs2 anycs3 anycs4 anycs5 anycs6 anycs7 anycs8 gottriadt opts name pedage frmcs
];

# use for building sql insert into ibex.dbo.adt table
use constant ADT_COLUMNS => qw[
  msgid  msgdate a04time medrec first last init age ageunits dob gender
  addr1 addr2 city state zip county homephone workphone language marital religion
  acctnum ssn ethnic admitcode attdrid attdrfirst attdrlast refdrid refdrfirst refdrlast
  admdrid admdrfirst admdrlast paycode diag site admitarea admitroom unit ttranscode
  anycode1 anycode2 anycode3 anycode4 anycode5 anycode6 anycode7 anycode8 person
  withdraw anotes history historytitle suffix ethnicity custom_insurance_id
];

# use for building sql insert into ibex.dbo.pat table
#use constant PAT_COLUMNS => qw[
#  msgid  msgdate medrec first last init age ageunits dob gender
#  addr1 addr2 city state zip county homephone workphone language marital religion
#  acctnum ssn ethnic greet_time admitcode attdrid attdrfirst attdrlast refdrid refdrfirst refdrlast
#  admdrid admdrfirst admdrlast paycode diag site admitarea admitroom unit ttranscode
#  anycode1 anycode2 anycode3 anycode4 anycode5 anycode6 anycode7 anycode8 person
#  withdraw anotes history historytitle suffix ethnicity custom_insurance_id
#];

# use for building sql insert into ibex.dbo.pat table
use constant PAT_TRIAGE_COLUMNS => qw[
  medrec dob complaint paycode zip language ethnicity ssn
  acctnum age ageunits gender lname fname suffix phone mname
  attid admid refid attdoc admdoc refdoc unit admitcode greet_time
  anycode1 anycode2 anycode3 anycode4 anycode5 anycode6 anycode7 anycode8
  ord34 ord35 ord36 ord37 ord38 ord39 ord40 ord41
  person withdraw ttranscode custom_insurance_id
];

# list of all properties to be reset at end of process
use constant RESET_PROPERTIES => qw[
  xml
  ibex
  ibex_root
  is_in_triage
  is_in_archive
  is_on_tracking_board
  patient_state
  multiple_patients
  nct_flag
  house_file
  site_settings
  new_patient_data
  current_patient_data
];

# this constant hash contains columns that appear in hst and pat table but not adt table
# it is used when building SQL statments for adt table
use constant EXCLUDE_COLUMNS_ADT => {
  'greet_time' => 1,
};

# this constant shows the DB column names associated to
# their source property method from this class IBEX::WS::RESTAPI::Interfaces::HL7::ADT()
#
use constant MAP_LOCAL_PROPERTY_TO_COLUMN => {
  'msgdate'  => 'system_time',
  'a04time'  => 'a04_time',
  'age'      => 'age',
  'ageunits' => 'age_units',
  'dob'      => 'dob',
  'site'     => 'site',
  'medrec'       => 'medical_record_number',
  'history'      => 'history',
  'historytitle' => 'history_title',
  'ibex'         => 'ibex',

};

# this constant shows the DB column names associated to
# their source property method from the IBEX::WS::RESTAPI::Interfaces::XML::ADT()
# class.
#
use constant MAP_XML_PROPERTY_TO_COLUMN => {
  msgid    => 'account_number',
  medrec   => 'medical_record_number',
  first    => 'first_name',
  last     => 'last_name',
  fname    => 'first_name',
  lname    => 'last_name',
  init     => 'middle_name',
  mname    => 'middle_name',
  greet_time => 'greet_time',
  gender   => 'gender',
  addr1    => 'street_address',
  addr2    => 'street_address2',
  city     => 'city',
  state    => 'state',
  zip      => 'zip_code',
  county   => 'country_code',
  homephone  => 'home_phone',
  workphone  => 'work_phone',
  language   => 'language',
  marital    => 'marital_status',
  religion   => 'religion',
  acctnum    => 'account_number',
  ssn        => 'ssn',
  ethnic     => 'ethnicity',
  admitcode  => 'admit_code',
  attdrid    => 'attending_doctor_idnumber',
  attdrfirst => 'attending_doctor_givenname',
  attdrlast  => 'attending_doctor_familyname',
  refdrid    => 'referring_doctor_idnumber',
  refdrfirst => 'referring_doctor_givenname',
  refdrlast  => 'referring_doctor_familyname',
  admdrid    => 'admitting_doctor_idnumber',
  admdrfirst => 'admitting_doctor_givenname',
  admdrlast  => 'admitting_doctor_familyname',
  paycode    => 'pay_code',
  diag       => 'complaint',
  admitarea  => 'admit_area',
  admitroom  => 'admit_room',
  unit       => 'unit',
  ttranscode => 'transcode',
  anycode1   => 'anycode1',
  anycode2   => 'anycode2',
  anycode3   => 'anycode3',
  anycode4   => 'anycode4',
  anycode5   => 'anycode5',
  anycode6   => 'anycode6',
  anycode7   => 'anycode7',
  anycode8   => 'anycode8',
  ord34      => 'anycode1',
  ord35      => 'anycode2',
  ord36      => 'anycode3',
  ord37      => 'anycode4',
  ord38      => 'anycode5',
  ord39      => 'anycode6',
  ord40      => 'anycode7',
  ord41      => 'anycode8',
  person     => 'person_id',
  withdraw   => 'withdraw',
  anotes     => 'anotes',
  suffix     => 'suffix',
  ethnicity  => 'ethnicity',
  custom_insurance_id => 'custom_insurance_id'
};

# maps patients address fields to property methods
use constant MAP_PROPERTY_TO_PATIENT_ADDRESS_FIELD => {
  'addr1'   => 'street_address',
  'addr2'   => 'street_address2',
  'city'    => 'city',
  'state'   => 'state',
  'zip'     => 'zip_code',
  'county'  => 'county',
  'h_phone' => 'home_phone',
  'w_phone' => 'work_phone',
  'datechg' => 'system_time',
  'site'    => 'site',
  'medrec'  => 'medical_record_number',
};

# Method: new
# Purpose: creates instance of class
#
# Params: 0: sub class name
#         1: XML param types - required ( either a or b )
#           a. IBEX::WS::RESTAPI::Interfaces::XML::ADT - object
#           b. XML string
#
# Returns: object instance
#
sub new {
  my ( $class, $xml ) = @_;

  my $self = {};
  bless $self, $class;

  if ( ref $xml eq 'IBEX::WS::RESTAPI::Interfaces::XML::ADT' ) {
    $self->xml( $xml );
  } elsif ( $xml =~ /\<.*\>/sm ) {
      my $xml_obj = IBEX::WS::RESTAPI::Interfaces::XML::ADT->new();
      $xml_obj->parse_xml( $xml );
      $self->xml( $xml_obj );
  } else {
      return undef;
  }

  # set properties for processing
  $self->_initialize_properties();

  return $self;
}

# Method: initialize_properties()
#
# Purpose: Initializes certain properties based on parsed XML
#
# Params: 0
#
# Returns: empty
#
sub _initialize_properties {
  my $self = shift;

  # set site() property
  unless( $self->site( $self->xml()->site() ) == $self->xml()->site() ) {
    $self->error( sprintf( ERROR(),"site() property not set") );
  }

  # set site_settings() property
  unless ( ref $self->site_settings( $self->site() ) eq 'HASH' ) {
      $self->error( sprintf( ERROR(),"site_settings() property not set") );
  }

  # set ibex_root() property
  unless( -d $self->ibex_root( $self->site() ) ) {
    $self->error( sprintf( ERROR(),"ibex_root() directory path property not set") );
  }

  require $self->ibex_root() . "\\root\\" . 'lib06.ibx';

  require $self->ibex_root() . "\\root\\" . 'lib20.ibx';

  # used for posting past history to chart
  require $self->ibex_root() . "\\root\\" . 'lib39.ibx';

  # Get site ORG preferences
  my $org_prefs = IBEX::SitePreferences->new( $self->db(), $self->site() )->{'prefs'}->{IBEX::SitePreferences::ORG_PREFERENCES()};

  # eCTAS flag 'Y' or 'N'
  my $ectas_flag = $org_prefs->{'ectas'};

  # Set is_ectas to true of false
  $self->is_ectas( $ectas_flag );

  # initialize systime and a04time
  unless( $self->system_time() =~ /\d{12}/ ) {
    $self->error( sprintf( ERROR(),"system_time property failed to initialize") );
  }

  unless( $self->a04_time( $self->system_time() ) == $self->system_time() ) {
    $self->error( sprintf( ERROR(),"a04_time property failed to initialize") );
  }

}

# Method: does_patient_exist()
# Purpose: returns boolean value indicating that the patient currently in system.  Either
#          the patient has been found in adt table, pat table or hst table. This will set
#          one of the following properties
#            patient_state - string ( triage, trackingboard or archive )
#            is_in_triage  - boolean
#            is_in_archive - boolean
#            is_on_tracking_board - boolean
#
# Params: 0
#
# Returns: boolean
#
sub does_patient_exist {
  my $self = shift;

  # check for account numbers first
  # check archive first
  if ( $self->is_in_archive() ) {
    $self->patient_state( ARCHIVE() );
    return TRUE();
  } elsif ( $self->is_on_tracking_board() ) {
      # check tracking board second
      $self->patient_state( TRACKING_BOARD() );
      return TRUE();
  } elsif ( $self->is_in_triage() ) {
      # check triage last
      $self->patient_state( TRIAGE() );
      return TRUE();
  }

  # if patient not found by account number search by patient info
  if ( $self->_search_by_personal_info( TRACKING_BOARD_TABLE() ) ) {
    $self->patient_state( TRACKING_BOARD() );
    return TRUE();
  } elsif ( $self->_search_by_personal_info( TRIAGE_TABLE() ) ) {
      # check triage last
      $self->patient_state( TRIAGE() );
      return TRUE();
  }

  return FALSE();
}

# Method: is_in_triage()
# Purpose: returns boolean value indicating patient in triage
#
# Params: 0
#
# Returns: boolean
#
sub is_in_triage {
  my $self = shift;

  # property already set by query simply return value
  return $self->{ 'is_in_triage' } if ( defined $self->{ 'is_in_triage' } );

  if ( defined $self->xml()->account_number() &&
       defined $self->site() ) {
         # try lookup with account number
         my $account_number = '';
         $account_number = $self->db()->select_row( QUERY_ACCTNUM_BY_SITE(), $self->xml()->account_number(), $self->xml()->site() )->{ acctnum };

         if ( defined $account_number && $account_number =~ /\S/ ) {
           $self->{ 'is_in_triage' } = TRUE();
         } else {
             $self->{ 'is_in_triage' } = FALSE();
         }

  } else {
      $self->{ 'is_in_triage' } = FALSE();
  }

  return $self->{ 'is_in_triage' };
}

# Method: is_on_tracking_board()
# Purpose: returns boolean value indicating patient is on tracking board
#
# Params: 0
#
# Returns: boolean
#
sub is_on_tracking_board {
  my $self = shift;

  # property already set by query simply return value
  return $self->{ 'is_on_tracking_board' } if ( defined $self->{ 'is_on_tracking_board' } );

  if (  $self->is_ectas() && defined $self->xml()->alt_visit_number() ){

     my $ibex = $self->db()->select_row( QUERY_IBEX_BY_ECTASID_AND_SITE() , $self->xml()->alt_visit_number(), $self->xml()->site(), ECTAS_TYPE() )->{ 'ibex' };

     if ( defined $ibex && $ibex =~ /\d{14}/ ) {
       $self->ibex( $ibex );
       $self->{ 'is_on_tracking_board' } = TRUE();
     } else {
         $self->{ 'is_on_tracking_board' } = FALSE();
     }

     return $self->{ 'is_on_tracking_board' };
  }

  if ( defined $self->xml()->account_number() &&
       defined $self->site() ) {

         my $ibex = $self->db()->select_row( sprintf( QUERY_IBEX_BY_ACCTNUM_AND_SITE(), TRACKING_BOARD_TABLE() ) , $self->xml()->account_number(), $self->xml()->site() )->{ ibex };

         if ( $ibex =~ /\d{14}/ ) {
           $self->ibex( $ibex );
           $self->{ 'is_on_tracking_board' } = TRUE();
         } elsif ( $self->_search_by_personal_info( TRACKING_BOARD_TABLE() ) ) {
             $self->{ 'is_on_tracking_board' } = TRUE();
         } else {
             $self->{ 'is_on_tracking_board' } = FALSE();
         }
  } else {
      $self->{ 'is_on_tracking_board' } = FALSE();
  }

  return $self->{ 'is_on_tracking_board' };
}

# Method: is_in_archive()
# Purpose: returns boolean value indicating patient is in archive
#
# Params: 0
#
# Returns: boolean
#
sub is_in_archive {
  my $self = shift;

  # property already set by query simply return value
  return $self->{ 'is_in_archive' } if ( defined $self->{ 'is_in_archive' } );

  if ( defined $self->xml()->account_number()
       && $self->xml()->account_number() =~ /\S/
       && defined $self->xml()->site()
       && $self->xml()->site() =~ /\d+/ ) {
         my $ibex = $self->db()->select_row( sprintf( QUERY_IBEX_BY_ACCTNUM_AND_SITE(), ARCHIVE_TABLE() ) , $self->xml()->account_number(), $self->xml()->site() )->{ ibex };

         if ( defined $ibex && $ibex =~ /\d{14}/ ) {
           $self->ibex( $ibex );
           $self->{ 'is_in_archive' } = TRUE();
         } else {
             $self->{ 'is_in_archive' } = FALSE();
         }
  } else {
        $self->{ 'is_in_archive' } = FALSE();
  }

  return $self->{ 'is_in_archive' };
}

# Method: is_ectas()
# Purpose: getter/setter for ectas. Determine if Canadian eCTAS flag is set to Y
#
# Params: Org flag to indicate is Canadian eCTAS falg is Y or N 
#
# Returns: boolean
#
sub is_ectas {
  my ( $self, $value ) = @_;

  if ( defined $value ) {

    if ( $value eq 'Y' ){
      $self->{ 'is_ectas' } = TRUE();
    }
    else{
      $self->{ 'is_ectas' } = FASLE();
    }
  }

  if( defined $self->{ 'is_ectas' } ){
      return $self->{ 'is_ectas' };
  }

  return FALSE();
}

# Method: patient_state()
# Purpose: returns string value indicating where patient current transition is either triage, trackingboard or archive
#
# Params: 0
#
# Returns: boolean only when no value is passed in
#
sub patient_state {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ 'patient_state' } = $value;
    return;
  }
  return $self->{ 'patient_state' };
}

# Method: multiple_patients()
# Purpose: returns boolean indicating matching patients in triage or on tracking board
#
# Params:
#	1. boolean 1|0
#
# Returns: integer or count total of duplicates
# Returns zero 0 indicating no duplicates
#
sub multiple_patients {
  my $self  = shift;
  my $value = shift;

  if ( defined $value ) {
    $self->{ 'multiple_patients' } = $value;
    return;
  }
  return ( $self->{ 'multiple_patients' } =~ /\d/ ? $self->{ 'multiple_patients' } : FALSE() );
}

# Method: ibex()
# Purpose: returns patients ibex number for either tracking board or archive
#
# Params:
#	1. ibex number
#
# Returns: boolean
#
sub ibex {
  my $self  = shift;
  my $value = shift;

  if ( defined $value ) {
    $self->{ 'ibex' } = $value;
    return;
  }
  return $self->{ 'ibex' };
}

# Method: _search_by_personal_info()
# Purpose: This method will do a lookup in either the adt or pat table for a patient by using the
#          first name, last name, dob and gender.  If it finds a unique patient it will return the ibex
#          value of the patient.  If it finds muliple matching entries it will set the property "multiple_patients" to true
#
# Params:
#	1. table name
#
# Returns: boolean
#
sub _search_by_personal_info {
  my $self       = shift;
  my $table_name = shift;

  # only search if all values are present in XML
  if ( defined $self->xml()->first_name() &&
       defined $self->xml()->last_name() &&
       defined $self->dob() &&
       defined $self->xml()->gender() &&
       defined $self->site() ) {
         # only triage or archive will be queried
         my $query = ( $table_name eq TRACKING_BOARD_TABLE() ? QUERY_TB_COUNT_BY_PATIENT_DATA_AND_SITE() : QUERY_TRIAGE_COUNT_BY_PATIENT_DATA_AND_SITE() );

         my $count = $self->db()->select_row( sprintf( $query , $table_name ),
                                        $self->xml()->last_name(),
										$self->xml()->first_name(),
                                        $self->dob(),
                                        $self->xml()->gender(),
                                        $self->site() )->{ 'count' };

        if ( $count && $count == 1 && TRACKING_BOARD_TABLE() eq $table_name ) {
          ## set property ibex
          my $ibex = $self->db()->select_row( sprintf( QUERY_IBEX_BY_PATIENT_DATA_AND_SITE(), $table_name ),
                                        $self->xml()->last_name(),                                        
										$self->xml()->first_name(),
                                        $self->dob(),
                                        $self->xml()->gender(),
                                        $self->site() )->{ 'ibex' };
          $self->ibex( $ibex );
        }

        # if one or more patients found return true to caller after setting property
        if ( $count >= 1 ) {
           $self->multiple_patients( $count );
           return TRUE();
        } else {
            return FALSE();
        }

  } else {
      return FALSE();
  }

}

# Method: ibex_root()
# Purpose: This getter method will return the ibex root from ibex.dbo.org table
#
# Params: none
#
# Returns: directory string
#      Example: \\ibex\\ or c:\\ibex
sub ibex_root {
  my $self = shift;

  if ( defined $self->{ 'ibex_root' } ) {
    return $self->{ 'ibex_root' };
  } else {
     $self->{ 'ibex_root' } = $self->db()->select_row( QUERY_IBEX_ROOT(), $self->site() )->{ root };
  }

    return $self->{ 'ibex_root' };
}

# Method:  set_patient_data
# Purpose: Sets two properties 'current_patient_data' and 'new_patient_data' and only used when
#          a patient resides on tracking board "pat table" or in archive the "hst table".
# Params: 3
#          1. table  - ibex table ( ibex.dbo.pat or ibex.dbo.hst )
#          2. column - column name to be used for search acctnum, medrec, ibex
#          3. value  - value to match from column name
#
# Returns: boolean
#
sub set_patient_data {
  my ( $self, $table, $column, $value ) = @_;

  # validate args
  unless ( $table =~ /\S/ && $column =~ /\S/ && $value =~ /\S/ ) {
    return FAILURE();
  }

  my $query;

  if( $column eq ECTAS_ID_COLUMN_NAME() ){ # Inbound ADT is from eCTAS
    $query = sprintf( QUERY_PATIENT_DATA_ECTAS(), $table, $table, $table, $column);
  }
  else{
    $query = sprintf( QUERY_PATIENT_DATA(), $table, $column);
  }

  my $results = [];

  eval {
        while ( my $res  = $self->db()->select_rows( $query, $self->site(), $value ) ) {
          push( @ { $results }, $res );
        }
  };

  if ( $@ ) {
    $self->error( sprintf( ERROR_MULTIPLE_PATIENTS_FOUND(), $self->site(), $table, $column, $value ) );
    return FAILURE();
  }

  ## If multiple results fail
  if ( ! $results || ! scalar( @{$results} ) || scalar( @{$results} ) > 1 ) {
    $self->error( sprintf( ERROR_NO_PATIENTS_FOUND(), $self->site(), $table, $column, $value ) );
     return FALSE();
  }

  if ( scalar( @{$results} ) ) {
    # set properties directly here
    my %copy_hash = % { $results->[0] };
    $self->{ 'current_patient_data' } = \%copy_hash;
    $self->{ 'new_patient_data' } = $results->[0];
  }

  # make sure both properties were set correctly
  unless ( ref $self->current_patient_data() eq 'HASH' && ref $self->new_patient_data() eq 'HASH' ) {
    return FALSE();
  }

  return TRUE();
}

# Method: current_patient_data
# Purpose: Getter that returns hash of key/value pairs for all patient data from either pat or hist table query
# Params:  0:
# Returns: hash of $self->{current_patient_info}
#
sub current_patient_data {
  my ( $self, $column, $value ) = @_;

  if ( defined $column && defined $value ) {
     $self->{ 'current_patient_data' }->{ $column } = $value;
  }

  $self->{ 'current_patient_data' } = {} unless( ref $self->{ 'current_patient_data' } eq 'HASH' );

  return $self->{ 'current_patient_data' };
}

# Method: new_patient_data
# Purpose: Getter that returns hash of key/value pairs for all patient data updated from either pat or hist table query
# Params:  0:
# Returns: hash of $self->{new_patient_info}
#
sub new_patient_data {
  my ( $self, $column, $value ) = @_;

  if ( defined $column && defined $value ) {
     $self->{ 'new_patient_data' }->{ $column } = $value;
  }

  $self->{ 'new_patient_data' } = {} unless( ref $self->{ 'new_patient_data' } eq 'HASH' );

  return $self->{ 'new_patient_data' };

}

# Method: site_settings()
# Purpose: Getter that returns hash of key/value pairs for all patients site
# Params:  0:
# Returns: hash of $self->{site_settings}
#
sub site_settings {
  my ( $self, $site ) = @_;

  return $self->{ 'site_settings' } if ( ref $self->{ 'site_settings' } eq 'HASH' );

  my $columns = join( ', ', SITE_CONFIG_COLUMNS() );
  my $results = $self->db()->select_row( sprintf( QUERY_SITE_CONFIGURATION(), $columns ), $self->site() );

  if ( ref $results eq 'HASH' ) {
    $self->{ 'site_settings' } =  $results;
  } else {
    $self->{ 'site_settings' } =  {};
  }

  return $self->{ 'site_settings' };
}

# Method: site()
# Purpose: Getter/Setter that returns numeric site id
# Params:  1: value - optional
# Returns: integer
#
sub site {
  my ( $self, $value ) = @_;

  if ( defined $value && $value =~ /\d+/ ) {
    $self->{ 'site' } = $value;
  }

  return $self->{ 'site' };

}

# Method: middle_name()
# Purpose: Getter returns patients full middle name or first letter of middle name determined from site_settings()->{ opts } value
# Params:  0
# Returns: string
#
sub middle_name {
  my $self = shift;

  if ( substr( $self->site_settings()->{ opts }, 238, 1 ) eq 'Y' ) {
    return $self->xml()->middle_name();
  } else {
      # if option is set to blank or N then return first letter only
      return substr( $self->xml()->middle_name(), 0, 1);
  }
}

# build_sql()
#
# Purpose: build the SQL string for update or inserts into archive or tracking board
#
# Parms:
#    0: object
#    1: Table - ibex.dbo.pat or ibex.dbo.hst
#    2: Column List - is a comma separated string to process
#    3: Current DB Table column/field values, hash of all keys and values
#       * Normally property current_patient_data() is used
#
# Returns: hash ref
#             * keys are from column list
#
sub build_sql {
  my ( $self, $column_list, $current ) = @_;

  # this return hash ref has all columns as keys and values
  my $results = {};

  # get hash of current patient data in system from property
  my $current_patient_data = ( ref $current eq 'HASH' ? $current : $self->current_patient_data() );

  for my $column ( sort split( /,/, $column_list ) ) {
      $column = $self->trim_spaces( $column );


      # Set age and ageunits if we have a dob
      if( $self->dob() =~m/\S/ ){

        my ( $age, $age_units ) = IBEX::Age::dob( $self->dob() );

        $self->age( $age );
        $self->age_units( $age_units );
 
      }

      # lookup current mapped value for column
      my $new_column_value = defined $self->map_property_to_column( $column ) ? $self->map_property_to_column( $column ) : '';

      my $old_column_value = exists $current_patient_data->{ $column } && defined $current_patient_data->{ $column } ? $current_patient_data->{ $column } : '';



      # swap multiple spaces for single space
      $old_column_value =~ s/\s+/ /g;
      $new_column_value =~ s/\s+/ /g;

      my $value;
      if ( defined $new_column_value && length( $new_column_value ) ) {
        $value = ( $new_column_value =~ /^\"+$/  ? '' : $new_column_value );
      } else {
          $value = $old_column_value;
      }

      if ( $old_column_value ne $new_column_value ) {

        # set new_patient_info column to value
        unless ( ref $self->new_patient_data( $column, $value ) eq 'HASH' ) {
          $self->error( sprintf( ERROR(), "Failed to set property new_patient_data() with values column: $column and value: $value" ) );
        }
      }

      # add column/value to return hash
      $results->{ $column } = $value;
  }

  # hash of sql table columns as keys and their values
  #   example: 'anycode1' => 'AE'

  return $results;
}

# Method: map_property_to_column()
#
# Purpose: translates db column to either IBEX::WS::RESTAPI::Interfaces::HL7::ADT() object property value or
#          IBEX::WS::RESTAPI::Interfaces::XML::ADT() property value.  The column value being passed in will ONLY
#          exist in one of the following two constants
#            1. MAP_XML_PROPERTY_TO_COLUMN
#            2. MAP_LOCAL_PROPERTY_TO_COLUMN
# Params:
#        0. object
#        1. column name
#
# Returns: string
#
sub map_property_to_column {
  my ( $self, $column ) = @_;

  return '' unless defined $column;

  if ( exists MAP_LOCAL_PROPERTY_TO_COLUMN()->{ $column } ) {
    my $property = MAP_LOCAL_PROPERTY_TO_COLUMN()->{ $column };
    if ( $self->can( $property ) ) {
      return $self->$property;
    } else {
        return '';
    }
  } elsif ( exists MAP_XML_PROPERTY_TO_COLUMN()->{ $column } ) {
      my $property = MAP_XML_PROPERTY_TO_COLUMN()->{ $column };
      if ( $self->xml()->can( $property ) ) {
        return $self->xml()->$property;
      } else {
          return '';
      }
  } else {
      return '';
  }
}

# trim_spaces()
# Purpose: remove space from beginning of value and end of value
#
# Parms:
#    0: object
#    1: value - string
#
# Returns: string
sub trim_spaces {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $value =~ s/^\s+//;
    $value =~ s/\s+$//;
  }

  return $value;
}

# age_units()
# Purpose: getter/setter for age units i.e. (Y)ears, (M)onths, (W)eeks or (D)ays
#
# Parms:
#    0: object
#    1: value - string
#
# Returns: string
sub age_units {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ 'age_units' } = $value;
    return;
  } else {
      return (  exists $self->{ 'age_units' } ? $self->{ 'age_units' } : '' );
  }

}

# age()
# Purpose: getter/setter for age value derived from DOB
#
# Parms:
#    0: object
#    1: value - string
#
# Returns: integer
sub age {
  my ( $self, $value ) = @_;

  #return '' unless defined $value;

  if ( defined $value ) {
    $self->{ 'age' } = $value;
    return;
  } else {
      return (  exists $self->{ 'age' } ? $self->{ 'age' } : '' );
  }
}

# dob()
# Purpose: getter for date of birth parsed from XML class
#
# Parms:
#    0: object
#
# Returns: string
sub dob {
  my ( $self ) = @_;

  if ( defined $self->xml()->dob_year && defined $self->xml()->dob_month && defined $self->xml()->dob_day ) {
    return sprintf( DOB_FORMAT(), $self->xml()->dob_year, $self->xml()->dob_month, $self->xml()->dob_day );
  } else {
      return '';
  }
}

# history()
# Purpose: getter/setter history property
#
# Parms:
#    0: object
#
# Returns: string
sub history {
  my ( $self ) = @_;

  my $string = '';
  # each array ref has three (3) hash key/value pairs code,type and description
  for my $entry ( @ { $self->xml()->past_history() } ) {
    $string .= ' ' . $entry->{ 'Code' } . ' ' . $entry->{ 'Type' } . ' ' . $entry->{ 'Description' } . ' ';
  }

  return $string;
}

# history_title()
# Purpose: getter/setter history_title property
#
# Parms:
#    0: object
#
# Returns: string
sub history_title {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ 'history_title' } = $value;
  }

  return ( defined $self->{ 'history_title' } ? $self->{ 'history_title' } : '' );
}

# system_time()
# Purpose: getter for current system time without seconds
#
# Parms:
#    0: object
#
# Returns: string
sub system_time {
  my ( $self ) = @_;
  return IBEX::Time::timestamp_no_seconds( time() );
}

# a04time()
# Purpose: getter for current system time without seconds
#
# Parms:
#    0: object
#
# Returns: string
sub a04_time {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ 'a04_time' } = $value;
  }

  return ( exists $self->{ 'a04_time' } && $self->{ 'a04_time' } =~ /\d+/ ? $self->{ 'a04_time' } : '' );
}

# greet_time()
# Purpose: getter/setter for registration time
#
# Parms:
#    0: object
#
# Returns: string
sub greet_time {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ 'greet_time' } = $value;
  }

  return ( exists $self->{ 'greet_time' } && $self->{ 'greet_time' } =~ /\d+/ ? $self->{ 'greet_time' } : '' );
}

# is_hie_enabled()
# Purpose: getter to check if HIE inteface is enabled
#
# Parms:
#    0: object
# Returns: boolean
#
sub is_hie_enabled {
  my ( $self ) = @_;

  my $gothie = $self->db()->select_row( QUERY_HIE_SETTING(), $self->site() )->{ gothie };
  return ( defined $gothie && $gothie =~ /y/i ? 1 : 0);
}

# create_hie_triage_trigger()
# Purpose: creates the trigger flat file for HIE Retrieve interface
#
# Params:
#    0: object
#
# Returns: boolean
#
sub create_hie_triage_trigger {
  my ( $self ) = @_;

  # must have these three values to create the trigger
  if (  defined $self->xml()->person_id()
      && defined $self->xml()->site()
      && defined $self->xml()->account_number() ) {

    # create trigger file name
    my $trigger_file_name = sprintf( HIE_TRIGGER_FILE_FORMAT(),
                             $self->xml()->site(),
                             $self->xml()->medical_record_number(),
                             $self->xml()->account_number(),
                             $self->xml()->last_name(),
                             $self->xml()->first_name(),
                             $self->xml()->person_id() );

    # create directory path
    my $trigger_directory = sprintf( HIE_TRIGGER_DIRECTORY(),  $self->ibex_root() );
    unless( -d $trigger_directory ) {
      eval { mkpath( $trigger_directory ); };
      if ( $@ ) {
        $self->logger()->log_entry( LOGGER_ERROR_CODE(), "Unable to create HIE trigger directory $trigger_directory" );
        # no need to continue
        return;
      }
    }

    # combine into string
    my $trigger_file_path = sprintf( HIE_TRIGGER_FILE_PATH(), $trigger_directory, $trigger_file_name );

    # open and write trigger file
    if ( open( FO,">$trigger_file_path" ) ) {
	print FO "\n";
	close FO;
    } else {
        $self->logger()->log_entry( LOGGER_ERROR_CODE(), "Unable to create HIE trigger file $!" );
    }
  }
}

## update_patient_address()
## Purpose: Posts patients address information to the 'ibex.dbo.adr' table
##
## Parameters:
##  0: object
##
## Returns:
##  0: none
##
sub update_patient_address  {
  my ( $self ) = @_;

  # medical record number must be defined
  unless ( defined $self->xml()->medical_record_number() && $self->xml()->medical_record_number() =~ /\S/ ) {
    # if no medical record number defined log TPED error but do not fail
    $self->logger()->log_entry( LOGGER_ERROR_CODE(), "Unable to create patient address missing medical record number" );

    return TRUE();
  }

  # create hash of columns and values
  my $column_values = $self->create_hash_of_mapped_properties( [PATIENT_ADDRESS_FIELDS()], MAP_PROPERTY_TO_PATIENT_ADDRESS_FIELD() );
  my $results  = $self->db()->select_row( QUERY_ADDRESS_TABLE(), $self->site(), $self->xml()->medical_record_number() );
  my $sql_field_values = {};

  # update existing address information
  if ( defined  $results->{ 'medrec' } && $results->{ 'medrec' } =~ /\S/ ) {
    # if the new data is different than old data do update
    if ( $self->has_hash_changed( $results, $column_values ) ) {
      for my $field ( keys % { $column_values } ) {
        if ( length( $column_values->{ $field } ) ) {
          if ( $column_values->{ $field } =~ /^\"+$/ ) {
            $sql_field_values->{ $field . '= ?' } = '';
          } else {
              $column_values->{ $field } = ( $column_values->{ $field } < ' ' ? '' : $column_values->{ $field } );
              $sql_field_values->{ $field . '= ?' } = $self->trim_spaces( $column_values->{ $field } );
          }
        }
      }

      my $status = $self->db()->execute( sprintf( UPDATE_ADDRESS_TABLE(), join( ',', ( keys % { $sql_field_values } ) ) ),
                                         ( values % { $sql_field_values } ), $self->site(), $self->xml()->medical_record_number()
                                       );
      unless ( $status ) {
        $self->logger()->log_entry( LOGGER_ERROR_CODE(), "Unable to update patient address in database" );
        return FAILURE();
      }
    }
    return TRUE();

  } else {
      # insert new address information
      my @values = ();
      my $sql = sprintf( INSERT_ADDRESS_TABLE(), join( ',', ( keys % { $column_values } ) ) );

      # format values
      foreach my $value ( values % { $column_values } ) {
        $value = $self->trim_spaces( $value );
        $value = ( $value < ' ' ? '' : $value );
        push( @values, $value );
      }

      # execute new insert
      my $status  = $self->db()->execute( $sql, @values );

      unless( $status ) {
        $self->logger()->log_entry( LOGGER_ERROR_CODE(), "Unable to insert new patient address in database" );
        return FAILURE();
      }

      return TRUE();
  }
}

## write_obx_data_to_chart()
## Purpose:
##
## Parameters:
##  0: object
##
## Returns:
##  0: boolean
##
## TECHNICAL NOTES:
## Below is data dump of the ChartEntries data structure
## 'Value' can be an ARRAY of HASHES or just a simple HASH
##
##
## $VAR1 = {
##          'ChartEntry' => [
##                           {
##                             'Subsection' => 'PSQ',
##                             'Value' => [
##                                         {
##                                           'CodingSystem' => 'ECTAS',
##                                           'AltCodingSystem' => 'ECTAS',
##                                           'Id' => 'TOC-Q1',
##                                           'AltText' => 'Y',
##                                           'AltId' => 'TOC-R1',
##                                           'Text' => 'Have you travelled outside of Canada/USA in the last 3 weeks?'
##                                         },
##                                         {
##                                         ...
##                                         ...
##                                         ...
##                                         },
##                                        ],
##                            'Section' => '1',
##                            'ClinicalId' => 'ctas_PSQ',
##                            'EnteredBy' => 'ctavares'
##                           },
##                           {
##                             'Subsection' => 'PIQ',
##                             'Value' => {
##                                          'Id' => 'PIQ',
##                                          'Text' => 'Urgent'
##                                        },
##                             'Section' => '1',
##                             'ClinicalId' => 'ctas_PIQ',
##                             'EnteredBy' => 'ctavares'
##                           }
##                        ]
##        };

sub write_obx_data_to_chart{
  my ( $self, $acctnum_or_ibex ) = @_;

  # get the ChartEntries XML data sent inbound by Ensemble
  my $chart_entries =  $self->xml()->chart_entries();

  my %options = (
    'idb' => $self->db(),
  );

  # create a new EMR Chart Object
  my $EMR = IBEX::EMR->new( $self->site(), $self->ibex(), \%options );

  unless( defined $EMR ){
    return FALSE();
  }

  my @chart_lines;

  # process the XML ChartEntries
  foreach my $entry ( @{ $chart_entries->{ 'ChartEntry' } } ){

    my $value = $entry->{ 'Value' };
    my $text = '';

    # see note above on ChartEntries data structure
    if ( ref( $value ) eq 'ARRAY' ){

      foreach my $val ( @{ $entry->{ 'Value' } } ){

        my $text_val = defined $val->{ 'Text' } ? $val->{ 'Text' } : '';
        my $alt_text_val = defined $val->{ 'AltText' } ? $val->{ 'AltText' } : '';

        $text .= $text_val . ' ' . $alt_text_val . '<LF>';
      }
    }
    else{
      $text = $value->{'Text'};
    }

    $text = &scrub_data( $text );

    my $chart_data =  IBEX::EMR::Line::DataSegment->new({
      'type'  => IBEX::EMR::Line::DataSegment::TYPE_TEXT(),
      'value' => $text,
      'clinical_id' => $entry->{ 'ClinicalId' },
    });

    my $line = IBEX::EMR::Line->new( {
        'sys_time' => ($entry->{ 'Timestamp' } || IBEX::Time::timestamp()),
	      'user'     => (IBEX::Drs::lookup_user_by_field('hospid2', $entry->{'EnteredBy'}) || eCTAS_USER),
        'nct'      => IBEX::EMR::NCT_TRIAGE(),
        'section'  => $entry->{ 'Section' },
        'part'     => $entry->{ 'Subsection' },
        'data'     => $chart_data,
      } );

    if( defined $line ){
      push(@chart_lines, $line);
    }
  }

  # Return false if it fails to write to the Chart
  if ( ! $EMR->write_after_pruning_duplicate_and_blank_lines( @chart_lines ) ){
    return FALSE();
  }

  return TRUE();

}

## write_vital_signs_to_chart()
## Purpose: Write Vital Signs to the Chart ( NOTE: by writing to
##          the chart the flowsheet gets populated )
##
## Parameters:
##  0: object
##  1: Triage event flag to indicate Triage section of Chart
##     needs to be populated
##
## Returns:
##  0: boolean
##
sub write_vital_signs_to_chart{
  my ( $self, $triage_event ) = @_;

  my %entry_mapping = (
    'BloodPressure' => [
      {'in' => 'Systolic', 'out' => 'BPS'},
      {'in' => 'Diastolic', 'out' => 'BPD'},
    ],
    'EndTidalCO2' => {'in' => 'EndTidalCO2', 'out' => 'EndTidal'},
    'MeanArterialPressure' => {'in' => 'MAP', 'out' => 'MAP'},
    'O2Saturation' => {'in' => 'O2SAT', 'out' => 'O21'},
    'Pain' => {'in' => 'Pain', 'out' => 'Pain'},
    'Pulse' => {'in' => 'Pulse', 'out' => 'Pulse'},
    'Respiration' => {'in' => 'Respiration', 'out' => 'Resp'},
    'Temperature' => {'in' => 'Temperature', 'out' => 'Temp'},
    'Timestamp' => {'out' => 'Time_val'},
  );

  # Get the VitalSigns XML data sent inbound by Ensemble
  my $vital_signs =  $self->xml()->vitalsigns();
  
  # check for VitalSigns to process 
  if ( ! defined $vital_signs) {
  	return TRUE();
  } 

  my $entered_by;
  my %vitals_to_write;
  foreach my $vital ( @{ $vital_signs } ){
    foreach my $vital_name (keys %{$vital}) {
      if ($vital_name eq 'EnteredBy') {
        $entered_by = $vital->{$vital_name};
        next;
      }
      my @vital_fields = @{ref $entry_mapping{$vital_name} eq ref [] ? $entry_mapping{$vital_name} : [$entry_mapping{$vital_name}]};
      foreach my $vital_field (@vital_fields) {
        next if exists $vitals_to_write{$vital_field->{'out'}};

        my $vital_value = $vitals_to_write{$vital_field->{'out'}} = $vital_field->{'in'} ? $vital->{$vital_name}->{$vital_field->{'in'}} : $vital->{$vital_name};

        unless (defined $vital_value && $vital_value =~ m/\S/) {
          next;
        }

        # Timestamp Attributes don't need a time entry
        if ( $vital_name ne 'Timestamp' ){
          # Process attributes of vital signs e.g. left arm / right arm
          my @attributes;
          foreach my $attribute (@{ $vital->{ $vital_name }->{ 'Attributes' }->{ 'Attribute' } }){
            push @attributes, $attribute;
          }

          $vitals_to_write{'A' . $vital_field->{'out'}} = join( ',', @attributes );
        }
      }
    }
  }

  my $patient = IBEX::Patient->new('site' => $self->site(), 'ibex' => $self->ibex());

  # Return false if it fails to write to the Chart
  if (!$patient->add_vitals(\%vitals_to_write, (IBEX::Drs::lookup_user_by_field('hospid2', $entered_by) || eCTAS_USER), $triage_event)){
    return FALSE();
  }

  return TRUE();
}

## scrub_data()
## Purpose: Remove characters that might break the Chart
##
## Parameters:
##  0: Data to scrub
##
## Returns:
##  0: Cleaned data string
##
sub scrub_data {

  my $data = shift;

  unless( defined $data ){
    return '';
  }

  # scrub data for &
  $data =~s/&/<AMP>/g;

  # Replace with line feeds
  $data =~s/\\\.br\\/<LF>/g;

  # remove trailing <LF>
  $data =~s/<LF>$//;

  return $data;
}

## update_patient_demographics()
## Purpose:
##
## Parameters:
##  0: object
##  1: account number or ibex number
##
## Returns:
##  0: boolean
##
sub update_patient_demographics{
  my ( $self, $acctnum_or_ibex ) = @_;

  my $triaged = YES();

  if( $self->is_in_triage() ){
    $triaged = NO();
  }

  # first hash argument expected by core subroutine set_demographics_by_type
  my %arg1 = (
    'ibex' => $acctnum_or_ibex,
    'site' => $self->site(),
    'type' => RACECODE(),
  );

  # second hash argument expected by core subroutine set_demographics_by_type
  my %arg2 = (
    'id' => $self->xml()->races(),
    'triaged' => $triaged,
  );

  # will return database error code on error / undef on success
  if ( defined IBEX::Demographics::set_demographics_by_type( \%arg1,\%arg2 ) ) {
    return FALSE();
  }

  return TRUE();
}

# create_hash_of_mapped_properties()
# Purpose: Receives an array that will be iterated through and creates a hash ref with the keys
#          being from the array and values comming from the associated properties.
#
# Parameters:
#  0: object
#  1: array ref - list of columns
#  2: hash ref  - usually from a constant setup with columns mapped to properties
#
# Returns:
#  0: hash ref
#
sub create_hash_of_mapped_properties {
  my ( $self, $list, $mapped_hash ) = @_;

  my $results = {};

  foreach my $field ( @ { $list } ) {
    if ( exists $mapped_hash->{ $field } ) {
      my $value = '';
      my $property = $mapped_hash->{ $field };
      if ( $self->can( $property ) ) {
        $value = $self->$property;
      } elsif ( $self->xml()->can( $property ) ) {
          $value = $self->xml()->$property;
      } else {
          $value = '';
      }
      $results->{ $field } = $value;
    }
  }

  return $results;
}

# has_hash_changed()
# Purpose: Compare the key/value pairs between hash arrays.  Receives two hash refs as
#          params and compares the keys and values, if any value is different returns true
#
# Parameters:
#  0: object
#  1: hash ref
#  2: hash ref
#
# Returns: boolean
#  0: no difference
#  1: key/value pair was different
#
sub has_hash_changed {
  my ( $self, $hash1, $hash2 ) = @_;

  my $status = FALSE();

  for my $key1 ( keys % { $hash1 } ) {
    if ( exists $hash2->{ $key1 } ) {
      if ( $hash1->{ $key1 } ne $hash2->{ $key1 } ) {
        $status = TRUE();
      }
    } else {
        $status = TRUE();
    }
  }
  return $status;
}

# create_hsf_session_id_link()
# Purpose: Creates a URL wrapped in javascript, used for log entries
#
# Parameters:
#  0: object
#
# Returns: string
#
sub create_hsf_session_id_link {
  my ( $self ) = @_;

  # all values must be defined
  return '' unless( defined $self->xml()->hsf_session_id()       &&
                    defined $self->xml()->source_host()          &&
                    defined $self->xml()->source_port()          &&
                    defined $self->xml()->source_name_space() );

  my $protocol = ( defined $self->xml()->source_protocol() && $self->xml()->source_protocol() == TRUE() ? 'https' : 'http' );

  # build URL
  my $url = "javascript:void(window.open('" . $protocol .
             '://' . $self->xml()->source_host() . ':' .
             $self->xml()->source_port() . '/csp/healthshare/' .
             $self->xml()->source_name_space() . "/EnsPortal.VisualTrace.zen?SESSIONID=" .
             $self->xml()->hsf_session_id() . "','" . $self->xml()->hsf_session_id() . "'));" ;

  my $link =  '<a href="' . $url . '">' . $self->xml()->hsf_session_id() . '</a>';

  return $link;
}

# add_past_history_to_chart()
#   Purpose: calls method from lib39 to add past medical history to chart
#
# Parameters:
#    0: object
#
# Returns: boolean
#
sub add_past_history_to_chart {
  my ( $self ) = @_;

  return ( defined ibex_stub::post_to_chart( $self->ibex(), NCT_NUMBER(), $self->history_title(), $self->history(), ABNORMAL_YES(), INTERFACE_USER_ID() ) ? TRUE() : FALSE() );
}

# get_losecs_for_patient()
#   Purpose: This method will query the ibex.dbo.trx table for patients losecs value
#
# Parameters:
#    0: object
#
# Returns: none
#
sub get_losecs_for_patient {
  my ( $self ) = @_;

  my $type    = 'S';
  my $service = 1;
  my $status  = 'A';

  my $losecs = $self->db()->select_row( QUERY_PATIENT_LOSECS(), $self->ibex(), $self->site(), $type, $service, $status )->{ 'losecs' };

  return ( defined $losecs ? $losecs : '' );
}

# Method: update_tracking_board_patient()
# Purpose: Creates and executes a SQL statement of all new patient information for ibex.dbo.pat table
#
# Params: none
#
# Returns: boolean
#
sub update_tracking_board_patient {
  my ( $self ) = @_;

  my $status = SUCCESS();

  # create comma separated list of all ibex.dbo.pat columns
  my $columns_string = join( ',' , $self->PAT_TRIAGE_COLUMNS() );
  my $columns_values = $self->build_sql( $columns_string, $self->current_patient_data() );

  # create columns string and values array list
  my ( $columns, @values );
  for my $column ( keys % { $columns_values } ) {
    $columns .= $column . ' = ?, ';
    push( @values, $columns_values->{ $column } );
  }
  $columns =~ s/\,\s+$//;

  # update ibex.dbo.pat table
  if ( ref $columns_values eq 'HASH' ) {
    my $sql    = sprintf( UPDATE_TRACKING_BOARD_TABLE(), $columns );

    my $result = $self->db()->execute( $sql, @values, $self->ibex(), $self->site() );

    if ( $self->db()->error() ) {

      my $db_error = $self->db()->error();
      $self->logger()->log_entry( LOGGER_ERROR_CODE(), "Database update failed: $db_error" );

      $status = FAILURE();
    }
    else{

      $status = $self->update_patient_chart();
    }
  }

  return $status;
}

# Method: update_patient_chart()
# Purpose: Update the patient chart with entry form interface
#
# Params: none
#
# Returns: boolean
#
sub update_patient_chart {
  my ( $self ) = @_;

  my $type = defined $self->xml()->message_type() ? $self->xml()->message_type() : "";
  my $control_id = defined $self->xml()->message_controlid() ? $self->xml()->message_controlid() : "";
  
  my $user_num = INTERFACE_ID();
  
  if ($self->is_ectas() ) {
    $user_num = ECTAS_USER_ID();
  
    if ( defined $self->xml()->sending_user() && $self->xml()->sending_user() =~ /\S+/ ){
      my $sending_user = $self->xml()->sending_user();
      # Lookup 'num' value from the drs table
      $user_num = IBEX::Drs::lookup_user_by_field('hospid2', $sending_user) || ECTAS_USER_ID();
    }
  } 

  eval {
	  IBEX::LIB06::on_data_change( $self->current_patient_data(), $self->new_patient_data(),
      $user_num,INTERFACE_USERNAME() ,"$type $control_id" );
  };

  if ($@) {

    $self->logger()->log_entry( LOGGER_ERROR_CODE(), "Error updating chart: $@" );

    return FAILURE();
  }

  return SUCCESS();

}

# Method: update_insurance()
# Purpose: Updates or creates the \ibex\link\ins HL7 file
#
# Params: none
#
# Returns: boolean
#
sub update_insurance {
  my ( $self ) = @_;

  if ( $self->xml()->account_number() =~ /\S/ ) {
    my $file_directory = sprintf( INS_FILE_DIRECTORY(), $self->ibex_root() );
    my $us_file        = sprintf( UNDERSCORE_FILE(), $file_directory, $self->site(), $self->xml()->account_number() );
    my $no_us_file     = sprintf( NO_UNDERSCORE_FILE(), $file_directory, $self->site(), $self->xml()->account_number() );

    # Which file name type to use ?
    # if the old naming convention exists then use it otherwise use the new naming with underscore
    #
    my $ins_file = -e $no_us_file ? $no_us_file : $us_file;

    open( my $fh, ">$ins_file" ) || $self->logger()->log_entry( INSURANCE_FILE_ERROR_CODE() );
    if ( $fh ) {
      print $fh $self->xml()->rawmessage(), "\n";
      close $fh;
    } else {
        return FAILURE();
    }
  }

  return SUCCESS();
}

# Method: update_followup_doctors()
#
# Purpose: Updates the primary care physician ids for patient using LIB06 call
#
# Params: none
#
# Returns: boolean
#
sub update_followup_doctors {
  my ( $self ) = @_;

  my @doctor_ids;
  for my $type ( keys % { DOCTOR_TYPES_TO_PROPERTIES() } ) {
    my $property = DOCTOR_TYPES_TO_PROPERTIES()->{ $type };
    if ( $self->xml()->can( $property ) ) {
      if ( defined $self->xml()->$property && $self->xml()->$property =~ /\S/ ) {
        my $user = ( $self->xml()->$property =~ /^\"+$/ ? '' : $self->xml()->$property );
        push( @doctor_ids, { 'type' => $type, 'user' => $user } );
      }
    }
  }

  if ( scalar( @doctor_ids ) ) {
    my $status = IBEX::LIB06::followup_doctors(
                \@doctor_ids, $self->site(), $self->ibex(),
                INTERFACE_USER_ID(), 0
    );

    if ( $status && $status != 1 ) {
      $self->logger()->log_entry( DOCTORS_ERROR_CODE() );
      return FAILURE();
    }
  }

  return SUCCESS();
}

1;
