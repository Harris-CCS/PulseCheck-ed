use strict;

# Package: IBEX::Interfaces::Drug::Allergy
#
# Purpose: Object to process allergy information that is received using
#          the TouchPoint interfaces.
#
# Methods: algmed_file_key
#          algtype
#          entered_parent_id
#          entered_parent_name
#          has_entered_parent_info
#          is_multum_allergy_category_id
#          is_multum_main_drug_code
#          lookup_hash
#          parent_id
#          parent_name
#          parent_rxcui
#          parent_vendor
#          parent_vendor_oid
#          parse_hie
#          populate_drug_columns
#          populate_parent_drug_columns
#          reaction_code
#          reaction_name
#          sensitive
#          sensitive_desc
#          severity
#          severity_desc
#          type
#          valid_parent_code
# Tests: TPED_Drug_Allergy.t 

package IBEX::Interfaces::Drug::Allergy;

use base 'IBEX::Interfaces::Drug';
use IBEX::AlgMed;

use constant {
  TRUE  => __PACKAGE__->SUPER::TRUE(),
  FALSE => __PACKAGE__->SUPER::FALSE(),
};

# Default arguments
use constant DEFAULT_ARGUMENTS => {
  %{ __PACKAGE__->SUPER::DEFAULT_ARGUMENTS() },
  'algtype'             => '',
  'entered_parent_id'   => '',
  'entered_parent_name' => '',
  'parent_id'           => '',
  'parent_mnemonic'     => '',
  'parent_name'         => '',
  'parent_rxcui'        => 0,
  'parent_vendor'       => '',
  'parent_vendor_oid'   => '',
  'reaction_code'       => '',
  'reaction_name'       => '',
  'sensitive'           => '',
  'sensitive_desc'      => '',
  'severity'            => '',
  'severity_desc'       => '',
};

# Keys that will be added to the hashref that is
# sent to IBEX::AlgMed::alg_lookup to lookup an
# allergy or medication. NOTE: These are additional
# to the ones that are provided by IBEX::Interfaces::Drug::LOOKUP_KEYS
use constant LOOKUP_KEYS => (
  'parent_rxcui', 'parent_id', 'parent_mnemonic',
);

# Properties used to make a unique identifier when comparing
# entries in the patient's algmed file.  These are additional
# to the ones that are provided by IBEX::Drug::ALGMED_FILE_KEY
use constant ALGMED_FILE_KEY =>
( 'entered_parent_id', 'entered_parent_name', 'parent_mnemonic');

# Map values from IBEX::Interfaces::Drug::Allergy
# to a hashref that will be passed to IBEX::AlgMed.
# These will be combined with the map from IBEX::Drug::ALGMED_HASH
use constant ALGMED_HASH => {
  %{ __PACKAGE__->SUPER::ALGMED_HASH() },
  'entered_parent_id'   => 'entered_parent_id',
  'entered_parent_name' => 'entered_parent_name',
  'parent_id'           => 'parent_id',
  'parent_mnemonic'     => 'parent_mnemonic',
  'parent_name'         => 'parent_name',
  'parent_rxcui'        => 'parent_rxcui',
  'parent_vendor'       => 'parent_vendor',
  'reaction'            => 'reaction_name',
  'severity'            => 'severity',
  'source'              => 'source',
};

# Algmed file (IBEX\link\alg\$SITE$_$ACCTNUM$.txt) property order
# for allergy entries. Values that are undef will be populated with
# a blank space.  An algmed file is created when a message is received
# with allergies and the patient has not been triaged.  Core processes
# this file at time of triage.
use constant ALGMED_FILE_ORDER => (
  'type',                'class',
  'cat',                 'drug',
  'name',                undef,
  'comment',             'reaction_name',
  'severity',            'source',
  undef,                 undef,
  'status',              'vendor',
  'vendor_oid',          'rxcui',
  'ndc',                 'form_id',
  'alg_drug_id',         'entered_name',
  'entered_drug_id',     undef,
  undef,                 undef,
  'parent_name',         'parent_id',
  'parent_vendor',       'parent_rxcui',
  'entered_parent_name', 'entered_parent_id',
  'mnemonic',            'parent_mnemonic',
);

# Map values from drug_code_systems.drug_column
# to Allergy parent properties (parent_id, parent_rxcui)
use constant PARENT_DRUG_COLUMN_MAP => {
  'alg_drug_id' => 'parent_id',
  'cat'         => 'parent_id',
  'drug'        => 'parent_id',
  'form_id'     => 'parent_id',
  'rxcui'       => 'parent_rxcui',
  'mnemonic'    => 'parent_mnemonic',
};

# Method:  algmed_file_key
# Purpose: Creates a unique key by concatenating medication/allergy information.
#          This key is compared to existing keys in the algmed file (IBEX\link\alg\%SITE%_%ACCTNUM%)
#          to prevent duplicate entries.
# Params:  None
# Returns: key
sub algmed_file_key {
  my $self = shift;
  
  # Create initial key from IBEX::Interfaces::Drug 
  my $key = $self->SUPER::algmed_file_key();
  
  # Add Allergy only values
  foreach my $property ( ALGMED_FILE_KEY) {
    $key .= sprintf('%s|%s', $property, defined $self->$property() ? $self->$property() : '');
  }
  
  return $key;
}


# Method:  algtype
# Purpose: Text describing allergy type
#          
# Params:  algtype (optional)
# Returns: algtype
sub algtype {
  my ($self, $algtype) = @_;
  $self->{ 'algtype' } = $algtype if defined $algtype;
  
  return $self->{ 'algtype' };
}

# Method:  entered_parent_id
# Purpose: Parent drug code/id sent to inteface
#          
# Params:  0: entered_parent_id(optional)
# Returns: entered_parent_id
sub entered_parent_id {
  my ( $self, $entered_parent_id ) = @_;
  
  $self->{ 'entered_parent_id' } = $entered_parent_id if defined $entered_parent_id;
  
  return $self->{ 'entered_parent_id' };
}

# Method:  entered_parent_name
# Purpose: Parent drug name sent to interface
#          
# Params:  0: entered parent name
# Returns: entered parent name
sub entered_parent_name {
  my ( $self, $entered_parent_name ) = @_;
  
  if (defined $entered_parent_name) {
    $self->{ 'entered_parent_name' } = $entered_parent_name;
    
    # If parent_name has not been set yet,
    # use entered_parent_name
    if ($self->is_blank( $self->parent_name() ) ) {
      $self->parent_name($entered_parent_name);
    }
  }
  
  return $self->{ 'entered_parent_name' };
}

# Method:  has_entered_parent_info
# Purpose: Returns true if the drug contains entered
#          parent informaton.
# Params:  none
# Returns: parent_id
sub has_entered_parent_info {
  my $self = shift;
  
  # Return true if the drug has an entered_parent_id or
  # entered_parent_name
  return TRUE() unless $self->is_blank( $self->entered_parent_id() );
  return TRUE() unless $self->is_blank( $self->entered_parent_name() );
  
  return FALSE();

}

# Method:  is_multum_allergy_category_id
# Purpose: Return true if a code provided is
#          a multum allergy category id.
# Params:  code
# Returns: boolean
sub is_multum_allergy_category_id {
  my ($self, $code) = @_;
  
  # No code defined
  return FALSE() if $self->is_blank($code);

  # Code can only be numeric
  if ($code =~ /^\d+$/ ) {
    return TRUE();
  }
  
  return FALSE();
}

# Method:  is_multum_main_drug_code
# Purpose: Return true if a code provided is
#          a multum main drug code.  It
#          must be all digits and a Medication
# Params:  code
# Returns: False
sub is_multum_main_drug_code {
  my ($self, $code) = @_;

  # Only IBEX::Interfaces::Drug::Medication can 
  # have a valid Multum main drug code. All other
  # types default to false.
  return FALSE();
  
}

# Method:  lookup_hash
# Purpose: Creates hash to pass to IBEX::AlgMed::alg_lookup
#          NOTE:  This only creates the keys to help identify the
#          allergy/medication.  Additional values (ibex, site ..) will
#          need to be added before passing to alg_lookup.
# Params:  0: name
# Returns: name
sub lookup_hash {
  my $self = shift;
  
  # Create initial hash from IBEX::Interfaces::Drug 
  my $hash = $self->SUPER::lookup_hash();
  
  # Additional Allergy keys to correctly identify parent information
  foreach my $key ( LOOKUP_KEYS() ) {
    if ( ! $self->is_blank( $self->$key() ) &&  $self->$key() ne '0') {
      $hash->{ $key } = $self->$key();
    } else {
      $hash->{ $key } = undef;
    }
  }
  
  return $hash;
}

# Method:  parent_id
# Purpose: Parent drug's name
#          
# Params:  parent_id (optional)
# Returns: parent_id
sub parent_id {
  my ($self, $parent_id) = @_;
  $self->{ 'parent_id' } = $parent_id if defined $parent_id;
  
  return $self->{ 'parent_id' };
}

# Method:  parent_mnemonic
# Purpose: Parent mnemonic name
#          
# Params:  parent_mnemonic (optional)
# Returns: parent_mnemonic
sub parent_mnemonic {
  my ($self, $parent_mnemonic) = @_;
  $self->{ 'parent_mnemonic' } = $parent_mnemonic if defined $parent_mnemonic;

  return $self->{ 'parent_mnemonic' };
}

# Method:  parent_name
# Purpose: Parent drug's name
#          
# Params:  parent_name (optional)
# Returns: parent_name
sub parent_name {
  my ($self, $parent_name) = @_;
  $self->{ 'parent_name' } = $parent_name if defined $parent_name;
  
  return $self->{ 'parent_name' };
}

# Method:  parent_rxcui
# Purpose: Parent drug's rxcui
#          
# Params:  parent_rxcui (optional)
# Returns: parent_rxcui
sub parent_rxcui {
  my ($self, $parent_rxcui) = @_;
  $self->{ 'parent_rxcui' } = $parent_rxcui if defined $parent_rxcui;
  
  return $self->{ 'parent_rxcui' };
}

# Method:  parent_vendor
# Purpose: Parent drug's vendor name
#          
# Params:  parent_vendor (optional)
# Returns: parent_vendor
sub parent_vendor {
  my ($self, $parent_vendor) = @_;
  $self->{ 'parent_vendor' } = $parent_vendor if defined $parent_vendor;
  
  return $self->{ 'parent_vendor' };
}

# Method:  parent_vendor_oid
# Purpose: Parent drug's vendor oid
#          
# Params:  parent_vendor_oid (optional)
# Returns: parent_vendor_oid
sub parent_vendor_oid {
  my ($self, $parent_vendor_oid) = @_;
  $self->{ 'parent_vendor_oid' } = $parent_vendor_oid if defined $parent_vendor_oid;
  
  return $self->{ 'parent_vendor_oid' };
}


# Method:  parse_hie
# Purpose: Parses the mapped sections from a patient's CCD
#          and populates any allergy information
# Params:  0: mapped sections from CCD
# Returns: None
sub parse_hie {
  my ( $self, $sections ) = @_;

  # Parse drug information (name, vendor, vendor oid, entered_drug_id ...)
  # Allergies section 'playingentity' contains a reference to an array.
  # We only use the first entry.
  if ( defined( $sections->{ 'playingentity' } )
    && ref( $sections->{ 'playingentity' } ) eq 'ARRAY'
    && ( defined( my $section = $sections->{ 'playingentity' }->[0] ) ) )
  {
    $self->_parse_hie_drug($section);
  }

  # Status
  $self->status( IBEX::Interfaces::Drug::STATUS_CODES()->{ IBEX::Interfaces::Drug::UNKNOWN() } );
  if ( defined( my $section = $sections->{ 'status' } ) ) {
    if ( defined( my $status = $self->_get_key_value( $section, 'displayname' )))
    {
      if ( exists IBEX::Interfaces::Drug::STATUS_CODES()->{ uc($status) } ) {
        $self->status( IBEX::Interfaces::Drug::STATUS_CODES()->{ uc($status) } );
      }
    }
  }

  # Status date and timestamp
  # Allergies section 'effectivetime' contains a reference to an array.
  # We only use the first entry.
  if ( defined( $sections->{ 'effectivetime' } )
    && ref( $sections->{ 'effectivetime' } ) eq 'ARRAY'
    && ( defined( my $section = $sections->{ 'effectivetime' }->[0] ) ) )
  {

    # If low is defined, set to statusdt but truncate to 12 digits
    if ( defined( my $statusdt = $self->_get_key_value( $section, 'low' ) ) )
    {
      $self->statusdt( substr( $statusdt, 0, 12 ) );
    }
  }

  # Severity code and description
  if ( defined( my $section = $sections->{ 'severity' } ) ) {

    $self->severity( $self->_get_key_value( $section, 'code' ) );
    $self->severity_desc( $self->_get_key_value( $section, 'displayname' ) );

  }

  # Allergy Type (algtype)
  if ( defined( $sections->{ 'allergytype' } )
    && ref( $sections->{ 'allergytype' } ) eq 'ARRAY'
    && ( defined( my $section = $sections->{ 'allergytype' }->[0] ) ) )
  {
    $self->algtype( $self->_get_key_value( $section, 'displayname' ) );
  } 
  
  # Allergy Comment
  if ( defined( $sections->{ 'allergyact' } )
    && ref( $sections->{ 'allergyact' } ) eq 'ARRAY'
    && ( defined( my $section = $sections->{ 'allergyact' }->[0] ) ) )
  {
    $self->comment( $self->_get_key_value( $section, 'comment' ) );
  }

  # Reaction
  if ( defined( my $section = $sections->{ 'reaction' } ) ) {
    $self->reaction_code( $self->_get_key_value( $section, 'code' ) );
    $self->reaction_name( $self->_get_key_value( $section, 'displayname' ) );
  }

}

# Method:  populate_drug_columns
# Purpose: Using information from the drug_code_systems
#          table, it will populate the correct drug field
#          (ndc, alg_drug_id, rxcui) according to the 
#          vendor's oid.  
# Params:  none
# Returns: true if drug column is populated
sub populate_drug_columns {
  my $self = shift;
  
  # Lookup parent information
  if ( $self->has_entered_parent_info() ) {
    
    # If unable to populate parent drug information, 
    # make drug free text and return false
    unless ( $self->populate_parent_drug_columns() ) {
      
      # Make drug freetext
      $self->drug( IBEX::AlgMed::FREE_TEXT );
      
      return FALSE();
    }
    
  }
  
  return $self->SUPER::populate_drug_columns();
  
}

# Method:  populate_parent_drug_columns
# Purpose: Using information from the drug_code_systems
#          table, it will populate the correct parent
#          drug field (parent_id, parent_rxcui)
#          according to the parent vendor's oid.  
# Params:  none
# Returns: true if drug column is populated
sub populate_parent_drug_columns {
  my $self = shift;
  
  # Set entered_parent_id
  my $parent_code = $self->entered_parent_id();
  
  # If no entered_parent_id exists or drug is a freetext value
  # do not lookup oid and populate drug columns
  if ($self->is_blank($parent_code) || $parent_code eq IBEX::AlgMed::FREE_TEXT ) {
    return FALSE();
  }
  
  # Set default return value of false
  my $result = FALSE();

  # If OID is defined, search for matching drug code system.
  if ( defined( my $system = $self->_get_code_system( $self->parent_vendor_oid() ) ) ) {
    
    # Only valid parent codes are allowed
    if ( $self->valid_parent_code($system) ) {
      
      # Format drug code
      if ( defined( my $format = $system->get_format() ) ) {
        $parent_code = sprintf( $format, $parent_code );
      }

      if ( defined( my $drug_columns = $system->get_drug_column() ) ) {
        my @columns = split( ',', $drug_columns );
        foreach my $column (@columns) {
          next unless defined PARENT_DRUG_COLUMN_MAP()->{ $column };
          $self->{ PARENT_DRUG_COLUMN_MAP()->{ $column } } = $parent_code;
          $result = TRUE();
        }
      }
      
    }
  }
  
  return $result;
}

# Method:  reaction_code
# Purpose: Allergy reaction code
#          
# Params:  reaction_code (optional)
# Returns: reaction_code
sub reaction_code {
  my ( $self, $reaction_code ) = @_;
  $self->{ 'reaction_code' } = $reaction_code if defined $reaction_code;
  
  return $self->{ 'reaction_code' };
}

# Method:  reaction_name
# Purpose: Allergy reaction name
#          
# Params:  reaction_name (optional)
# Returns: reaction_name
sub reaction_name {
  my ( $self, $reaction_name ) = @_;
  $self->{ 'reaction_name' } = $reaction_name if defined $reaction_name;
  
  return $self->{ 'reaction_name' };
}

# Method:  sensitive
# Purpose: Allergy sensitivity text
#          
# Params:  sensitive (optional)
# Returns: sensitive
sub sensitive {
  my ($self, $sensitive) = @_;
  $self->{ 'sensitive' } = $sensitive if defined $sensitive;
  
  return $self->{ 'sensitive' };
}

# Method:  sensitive_desc
# Purpose: Description of allergy sensitivity
#          
# Params:  sensitive_desc (optional)
# Returns: sensitive_desc
sub sensitive_desc {
  my ($self, $sensitive_desc) = @_;
  $self->{ 'sensitive_desc' } = $sensitive_desc if defined $sensitive_desc;
  
  return $self->{ 'sensitive_desc' };
}

# Method:  severity
# Purpose: Allergy severity text
#          
# Params:  severity (optional)
# Returns: severity
sub severity {
  my ($self, $severity) = @_;
  $self->{ 'severity' } = $severity if defined $severity;
  
  return $self->{ 'severity' };
}

# Method:  severity_desc
# Purpose: Description of allergy sensitivity
#          
# Params:  severity_desc (optional)
# Returns: severity_desc
sub severity_desc {
  my ($self, $severity_desc) = @_;
  $self->{ 'severity_desc' } = $severity_desc if defined $severity_desc;
  
  return $self->{ 'severity_desc' };
}

# Method:  type
# Purpose: This is used by the IBEX::AlgMed::Allergies to identify an allergy
#
# Params:  None
# Returns: A - IBEX::Interfaces::Drug::Allergy
sub type {
  my $self = shift;

  return IBEX::AlgMed::ALLERGIES();
}


## Method: valid_parent_code
##
## Purpose: A parent drug code is only valid when
##          it's coding system is RxNORM or
##          matches the install drug database type
## Parameters: none
sub valid_parent_code {
  my ( $self, $system ) = @_;

  # Any RxNorm is considered a valid parent
  return TRUE() if $system->is_rxnorm();
  
  # Any Mnemonic is considered a valid parent
  return TRUE() if $system->is_mnemonic();

  # If install drug database is a multum db and the parent
  # code is multum, parent code is valid
  if ( $self->drug_database() eq IBEX::Interfaces::Drug::MULTUM_DB()
    && $system->is_multum() )
  {
    return TRUE();
  }

  # If install drug database is a FDB db and the parent
  # code is FDB, parent code is valid
  if ( $self->drug_database() eq IBEX::Interfaces::Drug::FDB_DB() && $system->is_fdb() ) {
    return TRUE();
  }

  return FALSE();
}

1;