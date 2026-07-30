use strict;

# Package: IBEX::CodeSystem::Searcher
#
# Purpose: Object to search for code system from code_systems table
#
# Methods: new
#          find_by_diagnosis
#          find_by_id
#          find_by_drug_id
#          find_by_oid
#          _db
#
# Tests:   

package IBEX::CodeSystem::Searcher;

use IBEX::CodeSystem;
use IBEX::CodeSystem::Drug;
use IBEX::DB;

use constant DIAGNOSIS_LOOKUP => {
  'dxs' => 'code_system',
  'grp' => 'svctype',
  'icd' => 'code_system',
};


# Keep already found code systems
our $CACHE = {};
our $DRUG_CACHE = {};

# Method:  new
# Purpose: Create a new Searcher object
# Params:  none
# Returns: new Searcher object
sub new {
  my $class = shift;
  return bless {}, $class;
}

# Method:  find_by_diagnosis
# Purpose: Find the code system from a diagnosis (method or function)
# Params:  0: diagnosis hashref, needs either
#             - code_system(oid) or 
#             - code and description
# Returns: IBEX::CodeSystem object
sub find_by_diagnosis {
  my $self = ref $_[0] eq __PACKAGE__ ? shift : __PACKAGE__->new();
  my $diagnosis = shift;

  my $code_system;
  if (my $oid = $diagnosis->{'code_system'}) {
    $code_system = $self->find_by_oid($oid);
  }
  elsif ($diagnosis->{'code'} && $diagnosis->{'description'}) {
    my $db = $self->_db();
    foreach my $table (keys %{DIAGNOSIS_LOOKUP()}) {
      if (my $id = $db->select_row('SELECT '.DIAGNOSIS_LOOKUP()->{$table}.' AS id FROM '.$table.' WHERE code=? AND name=?', $diagnosis->{'code'}, $diagnosis->{'description'})->{'id'}) {
        $code_system = $self->find_by_id($id);
        last;
      }
    }
  }
  return $code_system ? $code_system : IBEX::CodeSystem->new();
}

# Method:  find_by_id
# Purpose: Find the code system with the id (method or function)
#           reuses existing object if id is cached
# Params:  0: id
# Returns: IBEX::CodeSystem object
sub find_by_id {
  my $self = ref $_[0] eq __PACKAGE__ && shift;
  my $id = shift;

  if (!exists $CACHE->{$id}) {
    $self = __PACKAGE__->new() if !$self;



    my $data = $self->_db->select_row('SELECT * FROM code_systems WHERE id=?', $id);

    if ($id == IBEX::CodeSystem::CUSTOM_DIAGNOSIS()) {
      # Update the title
      require IBEX::Settings::Site;
      my $site_settings = IBEX::Settings::Site->new({
          'site' => 0, # Canadian custom dx settings is not site specific
          'db' => $self->_db(),
        });
      
      $data->{'name'} = $site_settings->get("custom_diagnosis_title");
      $data->{'display'} = $site_settings->get("custom_diagnosis_title");
      $data->{'oid'} = '';
    }

    my $code_system = IBEX::CodeSystem->new();
    $code_system->load($data);
    $CACHE->{$id} = $code_system;
  }
  return $CACHE->{$id};
}

# Method:  find_by_drug_oid
# Purpose: Find the drug code system with the oid (method or function)
#           reuses existing object if oid matches one in cache
# Params:  0: oid
# Returns: IBEX::CodeSystem::Drug object
sub find_by_drug_oid {
  my $self = ref $_[0] eq __PACKAGE__ && shift;
  my $oid = shift;

  # look for the OID in $CACHE
  my $code_system;
  foreach my $id (keys %{$DRUG_CACHE}) {
    if ($DRUG_CACHE->{$id}->get_oid() eq $oid) {
      $code_system = $DRUG_CACHE->{$id};
      last;
    }
  }
  if (!$code_system) {
    $self = __PACKAGE__->new() if !$self;
    my $query = <<QUERY;
    SELECT cs.*, dcs.id as drug_code_system_id, dcs.drug_column, dcs.format, dcs.interface_tag, dcs.vendor
    FROM code_systems cs, drug_code_systems dcs 
    WHERE cs.oid = ?
    AND cs.id = dcs.code_system_id;
QUERY

    my $data = $self->_db->select_row($query, $oid);
    $code_system = IBEX::CodeSystem::Drug->new();
    $code_system->load($data);
    if ($data->{'id'}) {
      $DRUG_CACHE->{$data->{'id'}} = $code_system;
    }
  }
  return $code_system;
}

# Method:  find_by_oid
# Purpose: Find the code system with the oid (method or function)
#           reuses existing object if oid matches one in cache
# Params:  0: oid
# Returns: IBEX::CodeSystem object
sub find_by_oid {
  my $self = ref $_[0] eq __PACKAGE__ && shift;
  my $oid = shift;

  # look for the OID in $CACHE
  my $code_system;
  foreach my $id (keys %{$CACHE}) {
    if ($CACHE->{$id}->get_oid() eq $oid) {
      $code_system = $CACHE->{$id};
      last;
    }
  }
  if (!$code_system) {
    $self = __PACKAGE__->new() if !$self;
    my $data = $self->_db->select_row('SELECT * FROM code_systems WHERE oid=?', $oid);
    $code_system = IBEX::CodeSystem->new();
    $code_system->load($data);
    if ($data->{'id'}) {
      $CACHE->{$data->{'id'}} = $code_system;
    }
  }
  return $code_system;
}

# Method:  find_all_drug_oids
# Purpose: Retrieves all drug oids
# Params:  0: oid
# Returns: IBEX::CodeSystem object
sub find_all_drug_oids {
  my $self = ref $_[0] eq __PACKAGE__ && shift;
  
  # Intialize self if not defined
  $self = __PACKAGE__->new() if !$self;
  
  my $query = <<QUERY;
    SELECT cs.*, dcs.id as drug_code_system_id, dcs.drug_column, dcs.format, dcs.interface_tag, dcs.vendor 
    FROM code_systems cs, drug_code_systems dcs 
    WHERE cs.id = dcs.code_system_id;
QUERY

  my @code_systems;
  while(my $data = $self->_db->select_rows($query)){
    
    my $code_system = IBEX::CodeSystem::Drug->new();
    $code_system->load($data);
    $DRUG_CACHE->{$data->{'id'}} = $code_system;
    push @code_systems, $code_system;
  }
  
  return @code_systems;
}

# Method:  _db
# Purpose: Retrive an IBEX::DB object
# Params:  none
# Returns: IBEX::DB object
sub _db {
  my $self = shift;

  if (!$self->{'_db'}) {
    $self->{'_db'} = IBEX::DB->allocate();
  }
  return $self->{'_db'};
}

1;
