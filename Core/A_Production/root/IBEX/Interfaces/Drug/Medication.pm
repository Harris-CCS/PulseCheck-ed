use strict;

# Package: IBEX::Interfaces::Drug::Medication
#
# Purpose: Object to process current medication information that is received using
#          the TouchPoint interfaces.
#
# Methods: dose
#          is_multum_allergy_category_id
#          is_multum_main_drug_code
#          parse_hie
#          route
#          sched
#          strength
#          taken
#          type
#          unit
#          _parse_hie_unit
# Tests: TPED_Drug_Medication.t 

package IBEX::Interfaces::Drug::Medication;

use base 'IBEX::Interfaces::Drug';
use IBEX::AlgMed;

use constant {
  TRUE  => __PACKAGE__->SUPER::TRUE(),
  FALSE => __PACKAGE__->SUPER::FALSE(),
};

# Default arguments
use constant DEFAULT_ARGUMENTS => {
  %{ __PACKAGE__->SUPER::DEFAULT_ARGUMENTS() },
  'dose'     => '',
  'route'    => '',
  'sched'    => '',
  'strength' => '',
  'taken'    => '',
  'unit'     => '',
};

# Map values from IBEX::Interfaces::Drug::Medication
# to a hashref that will be passed to IBEX::AlgMed.
# These will be combined with the map from IBEX::Drug::ALGMED_HASH
use constant ALGMED_HASH => {
  %{ __PACKAGE__->SUPER::ALGMED_HASH() },
  'dose'           => 'dose',
  'route'          => 'route',
  'sched'          => 'sched',
  'source'         => 'source',
  'taken'          => 'taken',
  'unit'           => 'unit',
};

# Algmed file (IBEX\link\alg\$SITE$_$ACCTNUM$.txt) property order
# for medication entries. Values that are undef will be populated with
# a blank space.  An algmed file is created when a message is received
# with medications and the patient has not been triaged.  Core processes
# this file at time of triage.
use constant ALGMED_FILE_ORDER => (
  'type',         'class',    'cat',     'drug',
  'name',         undef,      'comment', 'dose',
  'unit',         'route',    'sched',   'taken',
  undef,          'status',   'vendor',  'vendor_oid',
  'rxcui',        'ndc',      'form_id', 'alg_drug_id',
  'entered_name', 'entered_drug_id', 'mnemonic'
);

# Method:  dose
# Purpose: Getter/Setter for dose
#          Dosage quantity
# Params:  dosage (optional)
# Returns: dosage
sub dose {
  my ($self, $dose) = @_;
  $self->{ 'dose' } = $dose if defined $dose;
  
  return $self->{ 'dose' };
}

# Method:  is_multum_allergy_category_id
# Purpose: Return false if the code provided is a multum allergy category id
# Params:  code
# Returns: False
sub is_multum_allergy_category_id {
  my ($self, $code) = @_;
  
  # Only IBEX::Interfaces::Drug::Allergy can 
  # have a valid Multum allergy catergory.
  return FALSE();
  
}

# Method:  is_multum_main_drug_code
# Purpose: Return true if a code provided is
#          a multum main drug code.  It
#          must be all digits and a Medication
# Params:  code
# Returns: boolean
sub is_multum_main_drug_code {
  my ($self, $code) = @_;
  
  # No code defined
  return FALSE() if $self->is_blank($code);
  
  # Code can only be numeric
  if ($code =~ /^\d+$/ ) {
    return TRUE();
  }
  
  return FALSE();
}

# Method:  parse_hie
# Purpose: 
# Params:  
# Returns: 
sub parse_hie {
  my ($self, $sections) = @_;
  
  # Parse drug information (name, vendor, vendor oid, entered_drug_id ...)
  if ( defined (my $section = $sections->{'manufacturedmaterial'} )) {
    $self->_parse_hie_drug($section);    
  }
  
  # Status
  if ( defined (my $section = $sections->{'status'} )) {
    if (defined (my $status = $self->_get_key_value($section, 'code') )) {
      if ( exists IBEX::Interfaces::Drug::STATUS_CODES()->{ uc($status) } ) {
        $self->status( IBEX::Interfaces::Drug::STATUS_CODES()->{ uc($status) } ); 
      } else {
        $self->status( IBEX::Interfaces::Drug::STATUS_CODES()->{ IBEX::Interfaces::Drug::UNKNOWN() } ); 
      }
    }
  }

  # Status date and timestamp
  if ( defined (my $section = $sections->{'effectivetime'} )) {
    # If low is defined, set to statusdt but truncate to 12 digits
    if ( defined( my $statusdt = $self->_get_key_value( $section, 'low' ) ) )
    {
      $self->statusdt( substr( $statusdt, 0, 12 ) );
    }
  }
  
  ## dose, unit, route, comment
  if ( defined (my $section = $sections->{'instruction'} )) {
    
    $self->comment( $self->_get_key_value($section, 'comment') );
    $self->dose( $self->_get_key_value($section, 'dose') );
    $self->route( $self->_get_key_value($section, 'route') );
    $self->unit( $self->_parse_hie_unit($section) );
    
    
    if ( defined( my $precondition = $self->_get_key_value($section, 'precondition') ) ) {
      $precondition .= defined $self->comment() ? $self->comment() : '';
      $self->comment( $precondition ); 
    }
   
  }

}

# Method:  route
# Purpose: Getter/Setter for route
#          Route code
# Params:  route (optional)
# Returns: route
sub route {
  my ($self, $route) = @_;
  $self->{ 'route' } = $route if defined $route;
  
  return $self->{ 'route' };
}

# Method:  sched
# Purpose: Getter/Setter for sched
#          Schedule code
# Params:  sched (optional)
# Returns: sched
sub sched {
  my ($self, $sched) = @_;
  $self->{ 'sched' } = $sched if defined $sched;
  
  return $self->{ 'sched' };
}

# Method:  strength
# Purpose: Getter/Setter for strength
#          Medication strength
# Params:  strength (optional)
# Returns: strength
sub strength {
  my ($self, $strength) = @_;
  $self->{ 'strength' } = $strength if defined $strength;
  
  return $self->{ 'strength' };
}

# Method:  taken
# Purpose: Getter/Setter for taken
#          Last time medication was taken
# Params:  taken (optional)
# Returns: taken
sub taken {
  my ($self, $taken) = @_;
  $self->{ 'taken' } = $taken if defined $taken;
  
  return $self->{ 'taken' };
}

# Method:  type
# Purpose: Return'M' for medications.
#          This is used by the IBEX::AlgMed::CurrentMeds to identify a medication
# Params:  None
# Returns: M - IBEX::Interfaces::Drug::Medication
sub type {
  my $self = shift;

  return IBEX::AlgMed::CURRENT_MEDICATIONS();
}


# Method:  unit
# Purpose: Getter/Setter for unit
#          Administrative unit code
# Params:  unit (optional)
# Returns: unit
sub unit {
  my ($self, $unit) = @_;
  $self->{ 'unit' } = $unit if defined $unit;
  
  return $self->{ 'unit' };
}

## Method: _parse_hie_unit 
##
## Purpose: Parses the mapped unit section for
##          the unit value
## Parameters: 0: mapped unit hashref
sub _parse_hie_unit {
  my ( $self, $entry ) = @_;

  my $unit = $self->_get_key_value( $entry, 'doseunit' );

  if ( !defined $unit ) {
    $unit = $self->_get_key_value( $entry, 'admindoseunit' );
  }

  return $unit;

}




1;