use strict;

# Package: IBEX::Interfaces::Drug
#
# Purpose: Base object for IBEX::Interfaces::Drug::Allergy and IBEX::Interfaces::Drug::Medication that processes
#          allergy/medication information that is received using the TouchPoint interfaces.
#
# Methods: new
#          actionstatus
#          alg_drug_id
#          algmed_file
#          algmed_file_key
#          algmed_hash
#          cat
#          class
#          comment
#          drug
#          drug_database
#          entered_drug_id
#          entered_name
#          form_id
#          is_blank
#          is_freetext
#          is_multum_drug_id
#          is_valid
#          lookup_hash
#          name
#          ndc
#          num
#          parse_algmed_file
#          populate_drug_columns
#          rxcui
#          source
#          status
#          statusdt
#          type
#          vendor
#          vendor_oid
#          write_to_chart
#          _get_code_system
#          _get_key_value
#          _init
#          _parse_hie_drug
#          _parse_hie_name
#
# Tests: IBEX_Interfaces_Drug_Allergy.t 
#        IBEX_Interfaces_Drug_Medication.t

package IBEX::Interfaces::Drug;

use Scalar::Util qw(blessed);
use IBEX::AlgMed;
use IBEX::CodeSystem::Searcher;

use constant {

  # Statuses
  ACTIVE    => 'ACTIVE',
  ABORTED   => 'ABORTED',
  CANCELLED => 'CANCELLED',
  COMPLETED => 'COMPLETED',
  HELD      => 'HELD',
  NEW       => 'NEW',
  INACTIVE  => 'INACTIVE',
  SUSPENDED => 'SUSPENDED',
  UNKNOWN   => 'UNKNOWN',
  
  # Database types
  MULTUM_DB  => 'MULTUM',
  FDB_DB     => 'FDB',
  UNKNOWN_DB => 'UNKNOWN',
  
  TRUE  => 1,
  FALSE => 0,
  YES   => 'Y',
  NO    => 'N',

};

# Default argument
use constant DEFAULT_ARGUMENTS => {
  'actionstatus'    => '',
  'alg_drug_id'     => '',
  'cat'             => 0,
  'class'           => 0,
  'comment'         => '',
  'drug'            => 0,
  'drug_database'   => UNKNOWN_DB(),
  'entered_drug_id' => '',
  'entered_name'    => '',
  'form_id'         => '',
  'mnemonic'        => '',
  'name'            => '',
  'num'             => undef,
  'ndc'             => '',
  'rxcui'           => '',
  'source'          => '',
  'status'          => IBEX::AlgMed::ACTIVE,
  'statusdt'        => '',
  'vendor'          => '',
  'vendor_oid'      => '',
  'write_to_chart'  => YES(),
};

# Lookup table for status codes
use constant STATUS_CODES => {
  ACTIVE()    => IBEX::AlgMed::ACTIVE(),
  ABORTED()   => IBEX::AlgMed::ABORTED(),
  CANCELLED() => IBEX::AlgMed::CANCELLED(),
  COMPLETED() => IBEX::AlgMed::COMPLETED(),
  HELD()      => IBEX::AlgMed::HELD(),
  NEW()       => IBEX::AlgMed::NEW(),
  INACTIVE()  => IBEX::AlgMed::INACTIVE(),
  SUSPENDED() => IBEX::AlgMed::SUSPENDED(),
  UNKNOWN()   => 'U',
};

# Map values from IBEX::Interfaces::Drug
# to a hashref that will be passed to IBEX::AlgMed.
use constant ALGMED_HASH => {
  'alg_drug_id'     => 'alg_drug_id',
  'cat'             => 'cat',
  'class'           => 'class',
  'cmt'             => 'comment',
  'drug'            => 'drug',
  'entered_name'    => 'entered_name',
  'entered_drug_id' => 'entered_drug_id',
  'form_id'         => 'form_id',
  'mnemonic'        => 'mnemonic',
  'name'            => 'name',
  'ndc'             => 'ndc',
  'num'             => 'num',
  'rxcui'           => 'rxcui',
  'vendor',         => 'vendor', 
  'vendor_oid'      => 'vendor_oid',
  'write_to_chart'  => 'write_to_chart',
};

# Delimiter for algmed file 
use constant { ALGMED_FIELD_SEPARATOR => '|', };

# Properties used to make a unique identifier when comparing
# entries in the patient's algmed file.
use constant ALGMED_FILE_KEY =>
( 'name', 'alg_drug_id', 'cat', 'drug', 'form_id', 'ndc', 'rxcui', );

# Keys that will be added to the hashref that is
# sent to IBEX::AlgMed::alg_lookup to lookup an
# allergy or medication.
use constant LOOKUP_KEYS =>
  ( 'alg_drug_id', 'cat', 'drug', 'form_id', 'ndc', 'rxcui', 'mnemonic');
  
## Method: new
##
## Purpose: Constructor
## Parameters:
sub new {
  my $class = shift;

  # Bless and initialize class
  my $self = bless {}, $class;
  $self->_init(@_);

  return $self;

}

# Method:  actionstatus
# Purpose: Initialized to U on loading. Used to signal action taken on this record. U = Unconfirmed, C = Confirmed, R = Rejected, V = Viewed
#          
# Params:  0: action status (optional)
# Returns: action status
sub actionstatus {
  my ( $self, $actionstatus ) = @_;
  $self->{ 'actionstatus' } = $actionstatus if defined $actionstatus;

  return $self->{ 'actionstatus' };
}

# Method:  algmed_file
# Purpose: Creates a string of the current medication/allergy
#          values that will be processed by IBEX::AlgMed::algmed_file
# Params:  none
# Returns: string
sub algmed_file {
  my $self = shift;
  
  # Get values in proper order
  my @values;
  foreach my $property (  $self->ALGMED_FILE_ORDER() ) {
   if ( defined $property  ) {
      push @values, $self->$property(); 
    } else {
      push @values, ''; 
    }
  }
  
  return join( ALGMED_FIELD_SEPARATOR(), @values ); 
}


# Method:  algmed_file_key
# Purpose: Creates a unique key by concatenating medication/allergy information.
#          This key is compared to existing keys in the algmed file (IBEX\link\alg\%SITE%_%ACCTNUM%)
#          to prevent duplicate entries.
# Params:  None
# Returns: key
sub algmed_file_key {
  my $self = shift;
  
  my $key;
  foreach my $property ( ALGMED_FILE_KEY) {
    $key .= sprintf('%s|%s', $property, defined $self->$property() ? $self->$property() : '');
  }
  
  return $key;
}

# Method:  algmed_hash
# Purpose: Creates a hashref of values that
#          can be sent to IBEX::AlgMed 
# Params:  none
# Returns: hashref
sub algmed_hash {
  my $self = shift;
  
  # Empty Hash
  my $hash = {};
  
  # Populate with allergy properties
  foreach my $key ( keys %{ $self->ALGMED_HASH() } ) {
    $hash-> { $key } =   $self->{ $self->ALGMED_HASH()->{$key} };
  }
  
  # Get type
  $hash->{ 'type' } = $self->type();
  
  return $hash;
  
}

# Method:  alg_drug_id
# Purpose: Allergy drug ID property to the installed drug database
#          
# Params:  0: Allergy Drug ID (optional)
# Returns: Allergy Drug ID
sub alg_drug_id {
  my ( $self, $alg_drug_id ) = @_;
  $self->{ 'alg_drug_id' } = $alg_drug_id if defined $alg_drug_id;

  return $self->{ 'alg_drug_id' };
}

# Method:  cat
# Purpose: Drug category property to the installed drug database
#          
# Params:  0: drug category (optional)
# Returns: drug category
sub cat {
  my ($self, $cat) = @_;
  $self->{ 'cat' } = $cat if defined $cat;
  
  return $self->{ 'cat' };
}

# Method:  class
# Purpose: Drug class property to the installed drug database
#          
# Params:  0: Drug class (optional)
# Returns: drug class
sub class {
  my ($self, $class) = @_;
  $self->{ 'class' } = $class if defined $class;
  
  return $self->{ 'class' };
}

# Method:  comment
# Purpose: Comments regarding the medication
#          
# Params:  0: comment (optional)
# Returns: comment
sub comment {
  my ( $self, $comment ) = @_;
  $self->{ 'comment' } = $comment if defined $comment;

  return $self->{ 'comment' };
}

# Method:  drug
# Purpose: Drug ID property to the installed drug database
#          
# Params:  0: drug (optional)
# Returns: drug
sub drug {
  my ( $self, $drug ) = @_;
  $self->{ 'drug' } = $drug if defined $drug;

  return $self->{ 'drug' };
}

# Method:  drug_database
# Purpose: Type of drug database installed
#          
# Params:  0: drug database (optional)
# Returns: drug database
sub drug_database {
  my ( $self, $drug_database ) = @_;
  $self->{ 'drug_database' } = $drug_database if defined $drug_database;

  return $self->{ 'drug_database' };
}

# Method:  entered_drug_id
# Purpose: Drug code/id sent to inteface
#          
# Params:  0: drug id (optional)
# Returns: drug id
sub entered_drug_id {
  my ( $self, $entered_drug_id ) = @_;
  $self->{ 'entered_drug_id' } = $entered_drug_id
      if defined $entered_drug_id;

  return $self->{ 'entered_drug_id' };
}

# Method:  entered_name
# Purpose: Drug name sent to interface
#          
# Params:  0: drug name
# Returns: drug name
sub entered_name {
  my ( $self, $entered_name ) = @_;
  
  if (defined $entered_name) {
    $self->{ 'entered_name' } = $entered_name;
    
    # If name has not been set yet,
    # use entered_name
    if ($self->is_blank( $self->name() ) ) {
      $self->name($entered_name);
    }
  }
  
  return $self->{ 'entered_name' };
}

# Method:  form_id
# Purpose: Formulation ID property to the installed drug database
#          
# Params:  0: form_id
# Returns: form_id
sub form_id {
  my ( $self, $form_id ) = @_;
  $self->{ 'form_id' } = $form_id if defined $form_id;

  return $self->{ 'form_id' };
}

# Method:  is_valid
# Purpose: Validates current medication/allergy
# Params:  none
# Returns: true if valid
sub is_valid {
  my $self = shift;
  
  # If name is not defined return false
  return FALSE() if $self->is_blank($self->name());
  
  return TRUE();
}

# Method:  is_blank
# Purpose: Return true if a scalar is not defined or
#          contains only whitespace
# Params:  string
# Returns: boolean
sub is_blank {
  my ($self, $value) = @_;
  
  return TRUE() unless defined $value;
  return TRUE() unless $value =~ /\S/;
  
  return FALSE();
}

# Method:  is_freetext
# Purpose: Return true if the current allergy/medication
#          is a freetext drug.  A drug is considered freetext
#          when it has no value code.
# Params:  Mone
# Returns: boolean
sub is_freetext {
  my $self = shift;
  
  if (defined $self->drug() && ($self->drug() eq IBEX::AlgMed::FREE_TEXT)) {
    return TRUE();
  }
  
  my @drug_columns = qw(drug cat class form_id rxcui ndc alg_drug_id);
  foreach my $column (@drug_columns) {
   next if $self->is_blank($self->$column());
   next if $self->$column() eq '0';
   return FALSE();
  }

  return TRUE();
}

# Method:  is_multum_drug_id
# Purpose: Return true if a code provided is
#          a multum drug id (d#####)
# Params:  code
# Returns: boolean
sub is_multum_drug_id {
  my ($self, $code) = @_;
  
  # No code defined
  return FALSE() if $self->is_blank($code);
  
  # Code can only be d######
  if ($code =~ /^d\d{5}$/ ) {
    return TRUE();
  }
  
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
  
  my $hash = {
    'type' => $self->type(),
    'name' => $self->name(),
  };  
  
  # Only keys that have values (defined and not '0') will be populated
  my @keys = LOOKUP_KEYS();
  foreach my $key (@keys) {
    if ( ! $self->is_blank( $self->$key() ) &&  $self->$key() ne '0') {
      $hash->{ $key } = $self->$key();
    }
  }
  
  return $hash;
}

# Method:  mnemonic
# Purpose: Mnemonic code
#          
# Params:  0: mnemonic (optional)
# Returns: mnemonic
sub mnemonic {
  my ( $self, $mnemonic) = @_;
  $self->{ 'mnemonic' } = $mnemonic if defined $mnemonic;

  return $self->{ 'mnemonic' };
}

# Method:  name
# Purpose: Full drug name
#          
# Params:  0: name
# Returns: name
sub name {
  my ( $self, $name ) = @_;
  $self->{ 'name' } = $name if defined $name;

  return $self->{ 'name' };
}

# Method:  ndc
# Purpose: National Drug Code
#          
# Params:  0: ndc
# Returns: 0: ndc
sub ndc {
  my ( $self, $ndc ) = @_;
  $self->{ 'ndc' } = $ndc if defined $ndc;

  return $self->{ 'ndc' };
}

# Method:  num
# Purpose: Identity id for alg table
#          
# Params:  0: ndc
# Returns: 0: ndc
sub num {
  my ( $self, $num ) = @_;
  $self->{ 'num' } = $num if defined $num;

  return $self->{ 'num' };
}

# Method:  parse_algmed_file
# Purpose: Populates allergy/current medication with values
#          from an algmed file 
# Params:  array - values from an algmed file entry
# Returns: nothing
sub parse_algmed_file {
  my ($self, @values) = @_;
  
  my $index = -1;
  foreach my $property ( $self->ALGMED_FILE_ORDER() ) {
    $index++;
    next unless defined $property;
    next if $property eq 'type';
    
    $self->$property( $values[$index] );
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
  
  # Set entered_drug_id
  my $drug_code = $self->entered_drug_id();
  
  # If no entered_drug_id exists or drug is a freetext value
  # do not lookup oid and populate drug columns
  if ($self->is_blank($drug_code) || $drug_code eq IBEX::AlgMed::FREE_TEXT ) {
    return TRUE();
  }
  
  # Set default return value of false
  my $result = FALSE();

  # If OID is defined, search for matching drug code system.
  if ( defined( my $system = $self->_get_code_system( $self->vendor_oid() ) ) ) {
    
    # Format drug code
    if ( defined( my $format = $system->get_format() ) ) {
      $drug_code = sprintf( $format, $drug_code );
    }

    if ( defined( my $drug_columns = $system->get_drug_column() ) ) {
      my @columns = split( ',', $drug_columns );
      foreach my $column (@columns) {
        $self->{ $column } = $drug_code;
        
        $result = TRUE();
      }
    }

  }
  
  return $result;
}

# Method:  rxcui
# Purpose: RxNorm concept unique identifier
#          
# Params:  0: rxcui (optional)
# Returns: rxcui
sub rxcui {
  my ( $self, $rxcui ) = @_;
  $self->{ 'rxcui' } = $rxcui if defined $rxcui;

  return $self->{ 'rxcui' };
}

# Method:  source
# Purpose: Source for HIE record
#          
# Params:  0: source (optional)
# Returns: source
sub source {
  my ( $self, $source ) = @_;
  $self->{ 'source' } = $source if defined $source;

  return $self->{ 'source' };
}

# Method:  status
# Purpose: Status code
#          
# Params:  0: status code (optional)
# Returns: status code
sub status {
  my ( $self, $status ) = @_;
  $self->{ 'status' } = $status if defined $status;

  return $self->{ 'status' };
}

# Method:  statusdt
# Purpose: YYYYMMDDHHMM date of medication
#          
# Params:  statusdt (optional)
# Returns: statusdt
sub statusdt {
  my ( $self, $statusdt ) = @_;
  $self->{ 'statusdt' } = $statusdt if defined $statusdt;

  return $self->{ 'statusdt' };
}

# Method:  type
# Purpose: This method should be defined in the child class.
# Params:  None
# Returns: die
sub type {
  my $self = shift;
  
  die "Unable to identify allergy or medication.  Unknown object.";
}

# Method:  vendor
# Purpose: Drug vendor (ie RxNorm, First DataBank Ingredient List Identifier ... )
#          
# Params:  0: drug vendor
# Returns: drug vendor
sub vendor {
  my ( $self, $vendor ) = @_;
  $self->{ 'vendor' } = $vendor if defined $vendor;

  return $self->{ 'vendor' };
}

# Method:  vendor_oid
# Purpose: Drug vendors oid
#          
# Params:  0: drug vendors oid
# Returns: drug vendors
sub vendor_oid {
  my ( $self, $vendor_oid ) = @_;
  $self->{ 'vendor_oid' } = $vendor_oid if defined $vendor_oid;

  return $self->{ 'vendor_oid' };
}

# Method:  write_to_chart
# Purpose: Yes/No to write allergy/med to chart file when submitted to IBEX::AlgMed
#          
# Params:  0: write to chart (optional)
# Returns: write to chart
sub write_to_chart {
  my ( $self, $write_to_chart) = @_;
  
  if (defined $write_to_chart) {
    if ($write_to_chart ne YES && $write_to_chart ne NO) {
      die "Unable to set write_to_chart. Invalid value: $write_to_chart (Must be Y or N).";
    }
    $self->{ 'write_to_chart' } = $write_to_chart;
  }

  return $self->{ 'write_to_chart' };
}

# Method:  _get_code_system
# Purpose: Retrieves the code system using its oid
# Params:  0: vendor's oid
# Returns: IBEX::CodeSystem::Drug
sub _get_code_system {
  my ( $self, $oid) = @_;
  
  # Make sure oid is defined
  return unless defined $oid;

  return IBEX::CodeSystem::Searcher::find_by_drug_oid( $oid );
  
}

# Method:  _get_key_value
# Purpose: Helper utility to return the value for a hash key
#          if it is defined and is not an empty string
# Params:  0: hashref
#          1: key
# Returns: hashref key
sub _get_key_value {
  my ( $self, $hashref, $key ) = @_;
  
  # Verify $hashref is a hash reference
  if (ref($hashref) ne 'HASH') {
    die "Unable to lookup hash key. Value passed is not a hash reference.";
  }

  # Return undef if key is not defined
  return unless defined $hashref->{ $key };

  # Return undef is key is empty string
  return unless $hashref->{ $key } =~ /\S/;

  # Return value
  return $hashref->{ $key };
}

## Method: _init
##
## Purpose: Intialize object
## Parameters: none
sub _init {
  my $self = shift;

  my $args_ref = ref $_[0] eq 'HASH' ? shift : { @_ };

  # Unpack optional arguments and set defaults ...
  %{ $self } = ( %{ $self->DEFAULT_ARGUMENTS() }, %{ $args_ref } );

  return;
}

# Method:  _parse_hie_drug
# Purpose: Parses the mapped drug information from a ccd 
#          document.  It will attempt to set the name, 
#          vendor, vendor oid and the entered drug id and name.
#          If the vendor oid is defined and exists in the
#          drug_code_systems table, it will also populate
#          it's drug column (ndc, rxcui, alg_drug_id ...)
# Params:  0: mapped ccd section
# Returns: nothing
sub _parse_hie_drug {
  my ( $self, $section ) = @_;

  # Parse and set drug name
  $self->name( $self->_parse_hie_name($section) );
  $self->entered_name( $self->name() );

  # Set vendor and vendor oid
  $self->vendor( $self->_get_key_value( $section, 'codesystemname' ) );
  $self->vendor_oid( $self->_get_key_value( $section, 'codesystem' ) );

  # Set drug code
  $self->entered_drug_id( $self->_get_key_value( $section, 'code' ) );

  # Map the the drug column (if vendor oid is defined)
  $self->populate_drug_columns();
  
  return;
  
}

# Method:  _parse_hie_name
# Purpose: Parses the mapped drug name information.  It searches
#          for either displayname, name, or originaltext
# Params:  0: mapped named hash
# Returns: none
sub _parse_hie_name {
  my ( $self, $entry ) = @_;

  my $name = $self->_get_key_value( $entry, 'displayname' );

  if ( !defined $name ) {
    $name = $self->_get_key_value( $entry, 'name' );
  }

  if ( !defined $name ) {
    $name = $self->_get_key_value( $entry, 'originaltext' );
  }

  return $name;

}

1;

