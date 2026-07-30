use strict;

# Package: IBEX::Medication::Rights
#
# Purpose: Control med rights popup settings
#
# Methods: new
#          get_active
#          get_all
#          is_empty
#          save
#          _idb
#          _load
#          _org

package IBEX::Medication::Rights;

use IBEX::DB;
use IBEX::Org;
use IBEX::Time;

use constant DEFAULT_RIGHTS => [
  {'status' => 'A', 'name' => 'Patient name',                 'description' => 'Patient',       'altcode' => '000'},
  {'status' => 'A', 'name' => 'Medication name',              'description' => 'Medication',    'altcode' => '001'},
  {'status' => 'A', 'name' => 'Dosage and Units',             'description' => 'Dose',          'altcode' => '002'},
  {'status' => 'A', 'name' => 'Route',                        'description' => 'Route',         'altcode' => '003'},
  {'status' => 'A', 'name' => 'Schedule',                     'description' => 'Schedule',      'altcode' => '004'},
  {'status' => 'I', 'name' => 'Acknowledged Date and User',   'description' => 'Acknowledged',  'altcode' => '005'},
  {'status' => 'I', 'name' => 'Held Date and User',           'description' => 'Held',          'altcode' => '006'},
  {'status' => 'I', 'name' => 'IV type',                      'description' => 'IV type',       'altcode' => '007'},
  {'status' => 'I', 'name' => 'Free text notes',              'description' => 'Notes',         'altcode' => '008'},
  {'status' => 'I', 'name' => 'Repeat',                       'description' => 'Repeat',        'altcode' => '009'},
  {'status' => 'I', 'name' => 'Ordered Date and User',        'description' => 'Ordered',       'altcode' => '010'},
  {'status' => 'I', 'name' => 'User that ordered medication', 'description' => 'Entered By',    'altcode' => '011'},
  {'status' => 'I', 'name' => 'Unheld Date and User',         'description' => 'Hold Canceled', 'altcode' => '012'},
];

# Method:  new
# Purpose: Create new object
# Params:  0: site number or org object
# Returns: self
sub new {
  my $class= shift;
  my $org = shift;

  my $self = bless {}, $class;
  $self->_org($org);

  $self->_load();

  return $self;
}

# Method:  get_active
# Purpose: get active rights
# Params:  none
# Returns: arrayref of hashrefs
sub get_active {
  my $self = shift;

  my @rights = grep {$_->{'status'} eq 'A'} @{$self->{'_rights_list'}};
  return \@rights;
}

# Method:  get_all
# Purpose: get all rights
# Params:  none
# Returns: arrayref of hashrefs
sub get_all {
  my $self = shift;
  
  my @rights = sort {$a->{'name'} cmp $b->{'name'}} @{$self->{'_rights_list'}};
  return \@rights;
}

# Method:  is_empty
# Purpose: check if fields are populated
# Params:  none
# Returns: true if empty
sub is_empty {
  my $self = shift;

  return !$self->{'_rights_list'}->[0]->{'num'};
}

# Method:  save
# Purpose: insert or update cde entries
# Params:  0: arrayref of hashrefs of rights
# Returns: entries saved
sub save {
  my $self = shift;
  my $rights = shift;
  my $user = shift;

  my $date = IBEX::Time::timestamp_no_seconds();

  my $idb = $self->_idb();
  my $site = $self->_org()->site();
  my $saved = 0;
  if ($self->is_empty()) {
    foreach my $right (@{$rights}) {
      my $sql = 'INSERT INTO cde (type, status, site, name, dateadd, datechg, usradd, usrchg, altcode, description) VALUES (?,?,?,?,?,?,?,?,?,?)';
      $saved += $idb->execute($sql, 'V', $right->{'status'}, $site, $right->{'name'}, $date, '', $user, 0, $right->{'altcode'}, $right->{'description'});
    }
  }
  else {
    foreach my $right (@{$rights}) {
      my $num = $right->{'num'};
      my $right_stored = $self->{'_rights'}->{$num};
      my @changed;
      foreach my $field ('status','description','altcode') {
        if ($right->{$field} ne $right_stored->{$field}) {
          push @changed, $field;
        }
      }
      if (@changed) {
        my $sql = 'UPDATE cde SET usrchg=?, datechg=?, '.join(', ', map {"$_=?"} @changed).' WHERE site=? AND type=? AND num=?';
        $saved += $idb->execute($sql, $user, $date, @{$right}{@changed}, $site, 'V', $num);
      }
    }
  }
  return $saved;
}

# Method:  _idb
# Purpose: get IBEX::DB object
# Params:  none
# Returns: IBEX::DB object
sub _idb {
  my $self = shift;

  if (!exists $self->{'_idb'}) {
    $self->{'_idb'} = IBEX::DB->allocate();
  }
  return $self->{'_idb'};
}

# Method:  _load
# Purpose: load med rights
# Params:  none
# Returns: none
sub _load {
  my $self = shift;

  my $idb = $self->_idb();
  my $site = $self->_org()->site();
  my @rights_list;
  my $rights = {};
  while (my $right = $idb->select_rows('SELECT * FROM cde WHERE site=? AND type=? ORDER BY altcode', $site, 'V')) {
    push @rights_list, $right;
    $rights->{$right->{'num'}} = $right;
  }
  if (!@rights_list) {
    @rights_list = @{DEFAULT_RIGHTS()};
  }

  $self->{'_rights_list'} = \@rights_list;
  $self->{'_rights'} = $rights;
  return;
}

# Method:  _org
# Purpose: set and get IBEX::Org object
# Params:  0: site number or org object
# Returns: IBEX::Org object
sub _org {
  my $self = shift;
  my $org = shift;

  if ($org) {
     if (!ref $org || ref $org eq ref {}) {
       $org = IBEX::Org->new($org);
     }
     die "Invalid parameter for org().\n" if ref $org ne 'IBEX::Org';
     $self->{'_org'} = $org;
  }
  return $self->{'_org'};
}

1;
