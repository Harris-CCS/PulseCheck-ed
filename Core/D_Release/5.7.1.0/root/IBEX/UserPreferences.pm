use strict;

# Package: IBEX::UserPreferences
#
# Purpose: Object to retrieve data from user preferences table
#
# Methods: new
#          get
#          load
#          save
#          set
#          user
#          _db
#          _init
#          _match
#          _set
#
# Tests:   

package IBEX::UserPreferences;

use IBEX::DB;

use constant {
  # user preference constants (+1)
  PROBLEM_LIST_CONFIRMED   => 1,
  PROBLEM_LIST_STATUS_CODE => 2,
  LOGIN_STARTPAGE          => 3,
  CHART_CODING_TYPE        => 4,
  CHART_CODING_STATUS      => 5,
  CHART_CODING_SORT        => 6,
  MED_SVC_AUTH_PULSEMAIL   => 7,
  CHART_VIEW               => 8,
  ADMIN_GROUP_ACCORDIONS   => 9,
	ERX_SUBMIT_DEFAULT       => 10,

  # preference types
  SINGLE      => 1, # stores one row with field_val
  MULTIPLE    => 2, # stores multiple rows with field_val/field_seq
  PAIR        => 3, # stores multiple rows with field_name/field_val
  SORTED_PAIR => 4, # stores multiple rows with field_name/field_val/field_seq

  GOT => 1,
  SET => 2,
};

# preference defintions
use constant USER_PREF_TABLE => {
  PROBLEM_LIST_CONFIRMED()   => MULTIPLE(),
  PROBLEM_LIST_STATUS_CODE() => MULTIPLE(),
  LOGIN_STARTPAGE()          => SINGLE(),
  CHART_CODING_TYPE()        => MULTIPLE(),
  CHART_CODING_STATUS()      => MULTIPLE(),
  CHART_CODING_SORT()        => SORTED_PAIR(),
  MED_SVC_AUTH_PULSEMAIL()   => SINGLE(),
  CHART_VIEW()               => SINGLE(),
  ADMIN_GROUP_ACCORDIONS()   => PAIR(),
	ERX_SUBMIT_DEFAULT()       => SINGLE(),
	
};

# Method:  new
# Purpose: Make user preferences object
# Params:  0: db (optional)
#          1: user number (optional)
# Returns: UserPreferences object
sub new {
  my $class = shift;
  my $db = shift;
  my $user = shift;

  my $self = bless {
    'prefs'  => {},
    'loaded' => {},
  }, $class;

  $self->_db($db);
  $self->user($user);
  $self->load();

  return $self;
}

# Method:  get
# Purpose: retrieve preference
# Params:  0: id to get
# Returns: preference, data type depends on preference definition
sub get {
  my $self = shift;
  my $id = shift;

  if (!$self->{'loaded'}->{$id}) {
    $self->load($id);
  }
  return $self->{'prefs'}->{$id};
}

# Method:  load
# Purpose: load user preference data from table into object
# Params:  0: id to load (optional, defaults to all)
# Returns: none
sub load {
  my $self = shift;
  my @ids = @_;

  my @loaded_ids = $self->_init(@ids);
  @{$self->{'loaded'}}{@loaded_ids} = ((GOT()) x @loaded_ids);

  my $sql = 'SELECT * FROM user_preferences WHERE user_num=?';
  my @fields = ($self->user());
  if (@ids) {
    $sql .= ' AND field_num IN ('.join(',', (('?') x @ids)).')';
    push @fields, @ids;
  }
  $sql .= ' ORDER BY field_num, field_seq';

  while (my $data = $self->_db->select_rows($sql, @fields)) {
    my $id = $data->{'field_num'};
    my $type = USER_PREF_TABLE()->{$id};
    
    my $value = $data->{'field_val'};
    # only load if there is a value
    next unless $value =~ /\S/;
    if ($type == PAIR() || $type == SORTED_PAIR()) {
      my $name = $data->{'field_name'};
      # only load if there is a name
      next if !$value;
      $value = {$name=>$value};
    }
    $self->_set($id,$value,1);
  }
  return;
}

# Method:  save
# Purpose: Save changes
# Params:  none
# Returns: true if all successful
sub save {
  my $self = shift;

  my $user = $self->user();
  my $db = $self->_db();
  my @rows;
  foreach my $id (keys %{USER_PREF_TABLE()}) {
    if ($self->{'loaded'}->{$id} eq SET()) {
      my $type = USER_PREF_TABLE()->{$id};
      my $value = $self->get($id);
      if ($type == SINGLE()) {
        push @rows, [$id, $value, '', 0] if $value =~ /\S/;
      }
      elsif ($type == MULTIPLE()) {
        my $i = 0;
        foreach my $row (@{$value}) {
          push @rows, [$id, $row, '', $i++];
        }
      }
      elsif ($type == PAIR()) {
        foreach my $name (keys %{$value}) {
          push @rows, [$id, $value->{$name}, $name, 0];
        }
      }
      elsif ($type == SORTED_PAIR()) {
        my $i = 0;
        foreach my $row (@{$value}) {
          my ($name, $val) = %{$row};
          push @rows, [$id, $val, $name, $i++];
        }
      }
      $db->execute('DELETE FROM user_preferences WHERE user_num=? AND field_num=?', $user, $id);
      $self->{'loaded'}->{$id} = GOT();
    }
  }

  my $all_saved = 1;
  foreach my $row (@rows) {
    if (!$db->execute('INSERT INTO user_preferences (user_num, field_num, field_val, field_name, field_seq) VALUES (?,?,?,?,?)', $user, @{$row})) {
      $self->{'loaded'}->{$row->[0]} = SET();
      $all_saved = 0;
    }
  }
  return $all_saved;
}

# Method:  set
# Purpose: Set preference
# Params:  0: preference id
#          1: preference value
# Returns: none
sub set {
  my $self = shift;
  my $id = shift;
  my $set = shift;

  if (!$self->_match($self->get($id),$set)) {
    $self->_set($id,$set);
    $self->{'loaded'}->{$id} = SET();
  }
  return;
}

# Method:  user
# Purpose: set and get the user number
# Params:  0: user number (optional)
# Returns: user number
sub user {
  my $self = shift;
  my $user = shift;

  if ( $user || !$self->{'user'} ) {
    $self->{'user'} = $user || $IBEX::AUTH::USER; 
  }
  return $self->{'user'};
}

# Method:  _db
# Purpose: set and get the IBEX::DB object
# Params:  0: db object (optional)
# Returns: IBEX::DB object
sub _db {
  my $self = shift;
  my $db = shift;

  if ($db || !$self->{'db'}) {
    $self->{'db'} = $db || IBEX::DB->allocate();
  }
  return $self->{'db'};
}

# Method:  _init
# Purpose: Clear out preferences
# Params:  0: ids to clear (optional, defaults to all)
# Returns: array of ids cleared
sub _init {
  my $self = shift;
  my @ids = @_ ? @_ : keys %{USER_PREF_TABLE()};

  foreach my $id (@ids) {
    $self->{'loaded'}->{$id} = 0;
    my $type = USER_PREF_TABLE()->{$id};
    if ($type == SINGLE()) {
      $self->{'prefs'}->{$id} = '';
    }
    elsif ($type == MULTIPLE() || $type == SORTED_PAIR()) {
      $self->{'prefs'}->{$id} = [];
    }
    elsif ($type == PAIR()) {
      $self->{'prefs'}->{$id} = {};
    }
  }
  return @ids;
}

# Method:  _match
# Purpose: compare 2 preferences
# Params:  0: preference
#          1: preference
# Returns: true if matching
sub _match {
  my $self = shift;
  my $a = shift;
  my $b = shift;

  my $match;
  if (!ref $a && !ref $b) {
    $match = $a eq $b;
  }
  elsif (ref $a eq ref $b) {
    if (ref $a eq ref [] && @{$a} == @{$b}) {
      $match = 1;
      for (my $i=0; $i<@{$a}; $i++) {
        if (!$self->_match($a->[$i], $b->[$i])) {
          $match = 0;
          last;
        }
      }
    }
    elsif (ref $a eq ref {} && %{$a} == %{$b}) {
      $match = 1;
      foreach my $key (keys %{$a}) {
        if (!exists $b->{$key} || !$self->_match($a->{$key}, $b->{$key})) {
          $match = 0;
          last;
        }
      }
    }
  }
  return $match;
}

# Method:  _set
# Purpose: Set internal value for pref
# Params:  0: preference id
#          1: preference value
#          2: append to existing
# Returns: none
sub _set {
  my $self = shift;
  my $id = shift;
  my $value = shift;
  my $append = shift;

  my $type = USER_PREF_TABLE()->{$id};
    
  if ($type == SINGLE()) {
    $self->{'prefs'}->{$id} = $value;
  }
  elsif ($append) {
    if ($type == PAIR()) {
      @{$self->{'prefs'}->{$id}}{keys %{$value}} = values %{$value};
    }
    else {
      push @{$self->{'prefs'}->{$id}}, $value;
    }
  }
  else {
    $self->{'prefs'}->{$id} = ref $value eq ref $self->{'prefs'}->{$id} ? $value :
                              $type == PAIR()                           ? {} : [];
  }
  return;
}

1;
