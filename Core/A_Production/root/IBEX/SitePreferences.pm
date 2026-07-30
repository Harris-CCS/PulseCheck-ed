use strict;

# Package: IBEX::SitePreferences
#
# Purpose: Object to retrieve data from site preferences table
#
# Methods: new
#          get
#          load
#          save
#          set
#          site
#          _db
#          _init
#          _match
#          _set
#
# Tests:
package IBEX::SitePreferences;

use IBEX::DB;
use IBEX::Escape;

use vars qw($AUTOLOAD);

use constant {
  # site preference constants (+1)
  MED_SVC_TRIGGER_HL7   => 1,
  MED_SVC_TRIGGER_IMAGE => 2,
  MED_SVC_AUTH_STATIC   => 3,
  MED_SVC_AUTH_CUSTOM   => 4,

  ORG_PREFERENCES       => 5,

  # preference types
  SINGLE      => 1, # stores one row with field_val (scalar)
  MULTIPLE    => 2, # stores multiple rows with field_val/field_seq (array)
  PAIR        => 3, # stores multiple rows with field_name/field_val (hash)
  SORTED_PAIR => 4, # stores multiple rows with field_name/field_val/field_seq (ordered hash)

  GOT => 1,
  SET => 2,
};

# preference defintions
use constant SITE_PREF_TABLE => {
  MED_SVC_TRIGGER_HL7()   => PAIR(),
  MED_SVC_TRIGGER_IMAGE() => PAIR(),
  MED_SVC_AUTH_STATIC()   => MULTIPLE(),
  MED_SVC_AUTH_CUSTOM()   => MULTIPLE(),

  ORG_PREFERENCES()       => PAIR(),
};

# The 'Gender' label is recommended to be replaced with 'Birth Sex'.  A new org preference is set up here to handle that.
use constant {
  GENDER    => 'GE',
  BIRTH_SEX => 'BS',
};

use constant {
  HISTORICAL_GENDER_SYSTEM => GENDER(),
  GENDER_SYSTEMS => [GENDER(), BIRTH_SEX()],
  GENDER_SYSTEM_TABLE => {GENDER()    => 'Gender',
                          BIRTH_SEX() => 'Birth Sex',
                         },
};

# Method:  new
# Purpose: Make site preferences object
# Params:  0: db (optional)
#          1: site number (optional)
#          2..*: fields to be loaded (optional)
# Returns: SitePreferences object
sub new {
  my $class = shift;
  my $db = shift;
  my $site = shift;
  my @ids = @_;

  my $self = bless {
    'prefs'  => {},
    'loaded' => {},
  }, $class;

  $self->_db($db);
  $self->site($site);
  $self->load(@ids);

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
# Purpose: load site preference data from table into object
# Params:  0: id to load (optional, defaults to all)
# Returns: none
sub load {
  my $self = shift;
  my @ids = @_;

  my @loaded_ids = $self->_init(@ids);
  @{$self->{'loaded'}}{@loaded_ids} = ((GOT()) x @loaded_ids);

  my $sql = 'SELECT * FROM site_preferences WHERE site=?';
  my @fields = ($self->site());
  if (@ids) {
    $sql .= ' AND field_num IN ('.join(',', (('?') x @ids)).')';
    push @fields, @ids;
  }
  $sql .= ' ORDER BY field_num, field_seq';

  while (my $data = $self->_db->select_rows($sql, @fields)) {
    my $id = $data->{'field_num'};
    my $type = SITE_PREF_TABLE()->{$id};

    my $value = $data->{'field_val'};
    # only load if there is a value
    next unless $value =~ /\S/;
    if ($type == PAIR() || $type == SORTED_PAIR()) {
      my $name = $data->{'field_name'};
      # only load if there is a name
      next if !$name;
      $value = {$name=>$value};
    }
    $self->_set($id,$value,1);
  }

  return;
}

sub build_dropdown {
  my $self = shift;
  my $id = shift;
  my $options = shift;
  my $map = shift || {'value'=>'value','text'=>'text'};

  return if SITE_PREF_TABLE()->{$id} != SINGLE();
  my $selected = $self->get($id);

  my $html = '<select name="pref_'.$id.'">';
  foreach my $option (@{$options}) {
    my $value = $option->{$map->{'value'}};
    my $text = $option->{$map->{'text'}};
    $html .= '<option value="'.$value.'"';
    $html .= ' selected' if $value eq $selected;
    $html .= '>'.IBEX::Escape::html_escape($text).'</option>';
  }
  $html .= '</select>';

  return $html;
}

# Intended for ORG_PREFERENCES where the named preference has a fixed set of possible values, but
# hopefully this will be flexible enough for other pages besides ORG_PREFERENCES.
sub build_pair_dropdown {
  my $self    = shift;
  my $id      = shift;
  my $prefix  = shift; # must explicitly be '' if not used
  my $name    = shift;
  my $options = shift;
  my $map = shift || {'value' => 'value', 'text' => 'text'};

  return unless SITE_PREF_TABLE()->{$id} == PAIR();

  my $selected_item = $self->get($id)->{$name};

  my $dropdown = qq{<SELECT name="$prefix$name">};
  for my $option (@{$options}) {
    my ($value, $text) = @{$option}{@{$map}{'value', 'text'}};
    $text = IBEX::Escape::html_escape($text);
    my $selected = $value eq $selected_item ? ' SELECTED' : '';
    $dropdown .= qq{<OPTION VALUE="$value"$selected>$text</OPTION>\n};
  }
  $dropdown .= qq{</SELECT>\n};

  return $dropdown;
}

sub build_multi_select {
  my $self = shift;
  my $id = shift;
  my $options = shift;
  my $map = shift || {'value'=>'value','text'=>'text'};

  return if SITE_PREF_TABLE()->{$id} != MULTIPLE();

  require IBEX::MultiSelect;
  my $multi_select = IBEX::MultiSelect->new({
    'id'         => 'pref_'.$id,
    'options'    => [map {'value'=>$_->{$map->{'value'}},'text'=>$_->{$map->{'text'}}}, @{$options}],
    'selected'   => $self->get($id),
    'style'      => 'background-color:white;border:1px solid gray;display:inline;cursor:pointer;',
    'data_entry' => 1,
  });
  return $multi_select->get_display()->get_html();
}

# Method:  save
# Purpose: Save changes
# Params:  none
# Returns: true if all successful
sub save {
  my $self = shift;

  my $site = $self->site();
  my $db = $self->_db();
  my @rows;

  foreach my $id (keys %{SITE_PREF_TABLE()}) {
    if ($self->{'loaded'}->{$id} eq SET()) {
      my $type = SITE_PREF_TABLE()->{$id};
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
      $db->execute('DELETE FROM site_preferences WHERE site=? AND field_num=?', $site, $id);
      $self->{'loaded'}->{$id} = GOT();
    }
  }

  my $all_saved = 1;
  foreach my $row (@rows) {
    if (!$db->execute('INSERT INTO site_preferences (site, field_num, field_val, field_name, field_seq) VALUES (?,?,?,?,?)', $site, @{$row})) {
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

# Method:  site
# Purpose: set and get the site number
# Params:  0: site number (optional)
# Returns: site number
sub site {
  my $self = shift;
  my $site = shift;

  if ( $site || !$self->{'site'} ) {
    $self->{'site'} = $site || $IBEX::AUTH::USER_SITE;
  }
  return $self->{'site'};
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
  my @ids = @_ ? @_ : keys %{SITE_PREF_TABLE()};

  foreach my $id (@ids) {
    $self->{'loaded'}->{$id} = 0;
    my $type = SITE_PREF_TABLE()->{$id};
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

  my $type = SITE_PREF_TABLE()->{$id};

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

sub DESTROY {}

sub AUTOLOAD {
  my $self = shift;

  my $method = $AUTOLOAD;
  $method =~ s/.*:://;

  if ($method =~ /^get_(\w+)$/) {
    my $pref = uc $1;
    die 'Object constant "'.__PACKAGE__.'::'.$pref.'" does not exist.'."\n" if !defined &{$pref};
    return $self->get(__PACKAGE__->$pref());
  }
  return;
}

1;
