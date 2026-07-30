use strict;

# Package: IBEX::CodeSystem
#
# Purpose: Object to retrieve data from code_systems table
#
# Methods: new
#          get_display
#          get_id
#          get_name
#          get_oid
#          load
#
# Tests:

package IBEX::CodeSystem;

use IBEX::CodeSystem::Searcher;

## define the hard-coded ids for the different systems
use constant {
  ICD9_DIAG  => 1,
  ICD10_DIAG => 2,
  SNOMED     => 3,
  ICD9_PROC  => 4,
  ICD10_PROC => 5,
  CPT4       => 6,
  ICD10_CA_DIAG =>7,
  LOINC     => 20,
  CUSTOM_DIAGNOSIS => 21
};

# Method:  new
# Purpose: Make code system object
#           if id is not passed it, it will return an empty object.
#           if id is passed in, IBEX::CodeSystem::Searcher will try to reuse an existing object if available
# Params:  0: id (optional)
# Returns: CodeSystem object
sub new {
  my $class = shift;
  my $id = shift;

  if ($id) {
    return IBEX::CodeSystem::Searcher::find_by_id($id);
  }
  my $self = bless {
    'data' => {},
  }, $class;
  return $self;
}

# Method:  get_display
# Purpose: return the display name for the code system
# Params:  none
# Returns: display name
sub get_display {
  my $self = shift;
  return $self->{'data'}->{'display'};
}

# Method:  get_id
# Purpose: return the code system id (table primary key)
# Params:  none
# Returns: id
sub get_id {
  my $self = shift;
  return $self->{'data'}->{'id'};
}

# Method:  get_name
# Purpose: return the full code system name
# Params:  none
# Returns: full name
sub get_name {
  my $self = shift;
  return $self->{'data'}->{'name'};
}

# Method:  get_oid
# Purpose: return the code system oid
# Params:  none
# Returns: oid
sub get_oid {
  my $self = shift;
  return $self->{'data'}->{'oid'};
}

# Method:  load
# Purpose: load table data
# Params:  0: hashref of code_systems row
# Returns: none
sub load {
  my $self = shift;
  my $data = shift;

  $self->{'data'} = $data;
  return;
}


1;
