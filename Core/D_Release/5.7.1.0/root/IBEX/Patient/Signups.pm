use strict;
package IBEX::Patient::Signups;

# Package: IBEX::Patient::Signups
#
# Purpose: Retrieve patient signups
#
# Methods: new
#          drs
#          get_all_roles
#          get_role
#          get_user_name
#          get_valid_users
#          idb
#          pat
#          preload
#          validate_user
#          _cache_drs


use IBEX::DB;
use IBEX::Drs;
use IBEX::Patient;
use IBEX::Patient::Signups::Constants qw(:all);

use constant PARAMS => {
  'idb'   => OPTIONAL(),
  'pat'   => REQUIRED(),
  'drs'   => OPTIONAL(),
};

# Method:  new
# Purpose: create new
# Params:  0: params hashref (See PARAMS constant)
# Returns: self
sub new {
  my $class = shift;
  my $params = shift;

  my $self = bless {
    'drs'          => '',
    'pat'          => '',
    '_drs_cache'   => {},
    '_roles_cache' => {},
  }, $class;

  my $PARAMS = $self->PARAMS();
  foreach my $param (keys %{$PARAMS}) {
    if (exists $params->{$param}) {
      $self->$param($params->{$param});
    }
    elsif ($PARAMS->{$param} == REQUIRED()) {
      die "$param is a required parameter!\n";
    }
  }

  return $self;
}

# Method:  drs
# Purpose: store and return current user
# Params:  0: IBEX::Drs or user number (optional)
# Returns: IBEX::Drs
sub drs {
  my $self = shift;
  my $drs = shift;

  if (defined $drs) {
    $self->{'drs'} = $self->_cache_drs($drs);
  }
  return $self->{'drs'};
}

# Method:  get_all_roles
# Purpose: get all roles assigned to current patient
# Params:  0: flag to return IBEX::Drs instead of user numbers
# Returns: hashref of roles to user numbers or IBEX::Drs
sub get_all_roles {
  my $self = shift;
  my $full_drs = shift;

  my $signups = {};
  foreach my $role (keys %{ROLES()}) {
    $signups->{$role} = $self->get_role($role, $full_drs);
  }
  return $signups;
}

# Method:  get_role
# Purpose: get role assigned to current patient
# Params:  0: role constant
#          1: flag to return IBEX::Drs instead of user number
# Returns: user number or IBEX::Drs
sub get_role {
  my $self = shift;
  my $role = shift;
  my $full_drs = shift;

  my $drs;
  if (my $role_def = ROLES()->{$role}) {
    $drs = $self->pat()->get_field($role_def->{'field'}) || 0;
    if ($full_drs) {
      $drs = $self->_cache_drs($drs);
    }
  }
  return $drs;
}

# Method:  get_user_name
# Purpose: get formatted user name
# Params:  0: user number or IBEX::Drs
# Returns: name
sub get_user_name {
  my $self = shift;
  my $drs = shift;

  my $drs = $self->_cache_drs($drs);
  return $drs->user() ? $drs->get_name() : '(none)';
}

# Method:  get_valid_users
# Purpose: get list of valid users for role
# Params:  0: role constant
# Returns: arrayref of IBEX::Drs
sub get_valid_users {
  my $self = shift;
  my $role = shift;

  if (my $role_def = ROLES()->{$role}) {
    if (!$self->{'_roles_cache'}->{$role}) {
      $self->preload($role);
    }
    return $self->{'_roles_cache'}->{$role};
  }
  return;
}

# Method:  idb
# Purpose: store and return IBEX::DB
# Params:  0: IBEX::DB (optional)
# Returns: IBEX::DB
sub idb {
  my $self = shift;
  my $idb = shift;

  if (defined $idb || !exists $self->{'idb'}) {
    $self->{'idb'} = IBEX::DB->allocate($idb);
  }
  return $self->{'idb'};
}

# Method:  pat
# Purpose: set and return IBEX::Patient
# Params:  0: ibex number or IBEX::Patient (optional)
# Returns: IBEX:Patient
sub pat {
  my $self = shift;
  my $pat = shift;

  if (defined $pat) {
    if (!ref $pat || ref $pat eq ref {}) {
      $pat = IBEX::Patient->new($pat);
    }
    if (ref $pat ne 'IBEX::Patient') {
      die "Need a valid Patient\n";
    }
    $self->{'pat'} = $pat;
  }
  return $self->{'pat'};
}

# Method:  preload
# Purpose: preload valid users
# Params:  0: role constant (optional)
# Returns: none
sub preload {
  my $self = shift;
  my $role = shift;

  my $signed_up = $self->get_all_roles();
  my @wheres;
  my @params;
  my @roles = $role ? ($role) : keys %{ROLES()};
  foreach my $r (@roles) {
    my $role_def = ROLES()->{$r};
    next if !$role_def;

    my @ands = ('status=?', 'ordonly != ?');
    push @params, 'A', 'Y';
    if (my $types = $role_def->{'type'}) {
      $types = [$types] if !ref $types;
      push @ands, 'type IN ('.join(',', ('?') x @{$types}).')';
      push @params, @{$types};
    }

    if ($role_def->{'not_subord'}) {
      push @ands, 'subord != ?';
      push @params, 'Y';
    }

    my $is_perm = $role_def->{'permission'} || {};
    foreach my $perm (keys %{$is_perm}) {
      push @ands, 'substring(grid, '.($perm+1).', 1) = ?';
      push @params, $is_perm->{$perm};
    }
    foreach my $perm (keys %{NOT_PERM()}) {
      if (!exists $is_perm->{$perm}) {
        push @ands, 'substring(grid, '.($perm+1).', 1) != ?';
        push @params, NOT_PERM()->{$perm};
      }
    }

    my $where = '('.join(' AND ', @ands).')';
    if (my $user = $signed_up->{$role}) {
      $where = '('.$where.' OR num=?)';
      push @params, $user;
    }
    push @wheres, $where;
  }

  my $site = $self->pat()->get_field('site');
  my $idb = $self->idb();
  my $sql = 'SELECT * FROM drs WHERE site=? AND ('.join(' OR ', @wheres).') ORDER BY last, first';
  while (my $data = $idb->select_rows($sql, $site, @params)) {
    my $drs = $self->_cache_drs($data);
    foreach my $role (@roles) {
      if (!exists $self->{'_roles_cache'}->{$role}) {
        $self->{'_roles_cache'}->{$role} = [];
      }
      my $role_def = ROLES()->{$role};
      if ($signed_up->{$role} == $drs->user() || $self->validate_user($role, $drs)) {
        push @{$self->{'_roles_cache'}->{$role}}, $drs;
      }
    }
  }
  return;
}

# Method:  validate_user
# Purpose: validate user for role
# Params:  0: role constant
#          1: user number or IBEX::Drs
# Returns: true if valid user
sub validate_user {
  my $self = shift;
  my $role = shift;
  my $user = shift;

  # only allow numbers
  return if !ref $user && $user !~ /^\d+$/;

  if (my $role_def = ROLES()->{$role}) {
    my $drs = $self->_cache_drs($user);

    # explicitly set user to 0 to clear the signup
    return $drs if $drs->user() eq '0';
    
    return if $drs->get_field('status') ne 'A';
    return if $drs->get_field('ordonly') eq 'Y';

    # type check
    if (my $types = $role_def->{'type'}) {
      if (!ref $types) {
        $types = [$types];
      }
      my $type_valid = 0;
      foreach my $type (@{$types}) {
        if ($drs->is_type($type)) {
          $type_valid = 1;
          last;
        }
      }
      return if !$type_valid;
    }

    # subordinate check
    if ($role_def->{'not_subord'}) {
      return if $drs->get_field('subord') eq 'Y';
    }

    # permissions check
    my $permissions = $drs->permissions();
    my $is_perm = $role_def->{'permission'} || {};
    foreach my $perm (keys %{$is_perm}) {
      return if $permissions->get_perm($perm) ne $is_perm->{$perm};
    }
    foreach my $perm (keys %{NOT_PERM()}) {
      if (!exists $is_perm->{$perm}) {
        return if $permissions->get_perm($perm) eq NOT_PERM()->{$perm};
      }
    }

    # All passed
    return $drs;
  }
  return;
}

# Method:  _cache_drs
# Purpose: cache IBEX::Drs
# Params:  0: user number or IBEX::Drs
# Returns: IBEX::Drs
sub _cache_drs {
  my $self = shift;
  my $drs = shift;

  my $user = ref $drs eq ref {}      ? $drs->{'num'} :
             ref $drs eq 'IBEX::Drs' ? $drs->user() : $drs;

  my $drs_cache = $self->{'_drs_cache'};
  if (!exists $drs_cache->{$user} || ref $drs) {
    if (!ref $drs || ref $drs eq ref {}) {
      $drs = IBEX::Drs->new($drs);
    }
    $drs_cache->{$user} = $drs;
  }
  return $drs_cache->{$user};
}

1;
