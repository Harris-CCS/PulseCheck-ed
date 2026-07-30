use strict;

# Package: IBEX::CodeSystem::Drug
#
# Purpose: Object to retrieve data from code_systems and drug_code_system table
#
# Methods: new
#          get_drug_code_system_id
#          get_drug_column
#          get_format
#          get_interface_tag
# Tests: IBEX_CodeSystem_Drug.t 

package IBEX::CodeSystem::Drug;

use base 'IBEX::CodeSystem';

use constant {
  
  FDB    => 'FDB',
  MNEMONIC => 'MNEMONIC',
  MULTUM => 'MULTUM',
  NDC    => 'NDC',
  RXNORM => 'RXNORM',
  
  FALSE => 0,
  TRUE  => 1,
};

# Method:  new
# Purpose: Make drug code system object
# Params:  none
# Returns: IBEX::CodeSystem::Drug object
sub new {
  my $class = shift;

  my $self = bless {
    'data' => {},
  }, $class;
  
  return $self;
}

# Method:  get_drug_code_system_id
# Purpose: Retrieves drug code system id
# Params:  none
# Returns: drug system id
sub get_drug_code_system_id {
  my $self = shift;
  return $self->{'data'}->{'drug_code_system_id'};
}

# Method:  get_drug_column
# Purpose: Retrieves drug column.  This will be used by the interface to
#          populate the correct columns in the allergy and medications tables.
# Params:  none
# Returns: id
sub get_drug_column {
  my $self = shift;
  return $self->{'data'}->{'drug_column'};
}

# Method:  get_format
# Purpose: Retrieves format.  This format will be applied to any drug ids.
# Params:  none
# Returns: full name
sub get_format {
  my $self = shift;
  
  # Return undef if format is not defined
  # or blank
  return unless defined $self->{'data'}->{'format'};
  return unless $self->{'data'}->{'format'} =~ /\S/;
  
  return $self->{'data'}->{'format'};
}

# Method:  get_interface_tag
# Purpose: Retrieves interface tag for oid.  The tag is the name of the option
#          in the interface configuration file
# Params:  none
# Returns: interface_tag
sub get_interface_tag {
  my $self = shift;
  
  # Return undef if format is not defined
  # or blank
  return unless defined $self->{'data'}->{'interface_tag'};
  return unless $self->{'data'}->{'interface_tag'} =~ /\S/;
  
  return $self->{'data'}->{'interface_tag'};
}

# Method:  get_vendor
# Purpose: Retrieves vendor for oid. 
# Params:  none
# Returns: interface_tag
sub get_vendor {
  my $self = shift;
  
  # Return undef if format is not defined
  # or blank
  return unless defined $self->{'data'}->{'vendor'};
  return unless $self->{'data'}->{'vendor'} =~ /\S/;
  
  return $self->{'data'}->{'vendor'};
}

# Method:  is_fdb
# Purpose: Returns true if drug code system is First Data Bank (FDB)
# Params:  none
# Returns: boolean
sub is_fdb {
  my $self = shift;
  
  if ( defined ( my $vendor = $self->get_vendor() )) {
    if ( $vendor eq FDB() ) {
        return TRUE();
    } 
  }
  
  return FALSE();
}

# Method:  is_mnemonic
# Purpose: Returns true if drug code system is menmonic
# Params:  none
# Returns: boolean
sub is_mnemonic {
  my $self = shift;
  
  if ( defined ( my $vendor = $self->get_vendor() )) {
    if ( $vendor eq MNEMONIC() ) {
        return TRUE();
    } 
  }
  
  return FALSE();
}


# Method:  is_multum
# Purpose: Returns true if drug code system is Multum
# Params:  none
# Returns: boolean
sub is_multum {
  my $self = shift;
  
  if ( defined ( my $vendor = $self->get_vendor() )) {
    if ( $vendor eq MULTUM() ) {
        return TRUE();
    } 
  }
  
  return FALSE();
}

# Method:  is_ndc
# Purpose: Returns true if drug code system is NDC
# Params:  none
# Returns: boolean
sub is_ndc {
  my $self = shift;
  
  if ( defined ( my $vendor = $self->get_vendor() )) {
    if ( $vendor eq NDC() ) {
        return TRUE();
    } 
  }
  
  return FALSE();
}

# Method:  is_rxnorm
# Purpose: Returns true if drug code system is RxNorm
# Params:  none
# Returns: boolean
sub is_rxnorm {
  my $self = shift;
  
  if ( defined ( my $vendor = $self->get_vendor() )) {
    if ( $vendor eq RXNORM() ) {
        return TRUE();
    } 
  }
  
  return FALSE();
}

1;



