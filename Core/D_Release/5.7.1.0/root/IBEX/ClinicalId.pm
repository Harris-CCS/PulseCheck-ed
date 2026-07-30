use strict;

# Package: IBEX::ClinicalId
#
# Purpose: Associate codes to Clinical IDs
#
# Methods: new
#          extract_all
#          get
#          load
#          lookup_codes
#          lookup_info
#          remove
#          remove_all
#          save
#          search
#          set
#          _changed
#          _init
#          _idb

use IBEX::AUTH;
use IBEX::DB;
use IBEX::Drs;
use IBEX::Time;

package IBEX::ClinicalId;

use constant FIELDS => [
  'clinical_id',
  'description',
  'site',
  'usr',
  'date',
];

use constant CODE_FIELDS => [
  'code',
  'code_system',
];

# Method:  new
# Purpose: Create new IBEX::ClinicalId object
# Params:  0: clinical_id_info.id (optional)
#           or
#          0: hash or hashref of fields (optional)
# Returns: IBEX::ClinicalId object
sub new {
  my $class = shift;
  my $fields = ref $_[0] eq ref {} ? shift : @_ == 1 ? {'id' => shift} : {@_};

  my $self = bless {}, $class;
  $self->_init();

  if (%{$fields}) {
    $self->load($fields);
    $self->set($fields);
  }

  return $self;
}

# Method:  extract_all
# Purpose: extract all clinical ids for a site
# Params:  0: site
# Returns: arrayref of clinical ids
sub extract_all {
  my $self = shift;
  my $site = shift;

  my @all;
  while (my $info = $self->_idb->select_rows('SELECT * FROM clinical_id_info WHERE site=? ORDER BY clinical_id', $site)) {
    push @all, $info;
  }
  foreach my $info (@all) {
    $info->{'codes'} = $self->lookup_codes($info);
  }
  return \@all;
}

# Method:  get
# Purpose: Get all fields or requested field
# Params:  0: field name (optional)
# Returns: Hashref of fields or field value
sub get {
  my $self = shift;
  my $field = shift;

  my @valid_fields = (@{FIELDS()},'id','codes');
  if ($field && grep {$field} @valid_fields) {
    return $self->{$field};
  }
  my $data = {};
  foreach my $field (@valid_fields) {
    $data->{$field} = $self->{$field};
  }
  if ($data->{'usr'} =~ /\d/) {
    my $user = IBEX::Drs->new($data->{'usr'});
    $data->{'user_name'} = $user->get_name();
  }
  if ($data->{'date'}) {
    $data->{'date_string'} = IBEX::Time::date2str($data->{'date'});
  }
  return $data;
}

# Method:  load
# Purpose: Load data from DB
# Params:  0: clinical_id_info.id
#           or
#          0: hash or hashref of fields
# Returns: clinical_id
sub load {
  my $self = shift;
  my $fields = ref $_[0] eq ref {} ? shift : @_ == 1 ? {'id' => shift} : {@_};

  $self->_init();
  if (my $info = $self->lookup_info($fields)) {
    @{$self}{keys %{$info}} = values %{$info};
    my $codes = $self->lookup_codes($info);
    $self->{'codes'} = $codes;
    foreach my $code (@{$codes}) {
      $self->{'_lookup'}->{$code->{'code_system'}.':'.$code->{'code'}} = $code;
    }
  }
  return $self->{'clinical_id'};
}

# Method:  lookup_codes
# Purpose: Lookup associated codes
# Params:  0: clinical_id_info.id
#           or
#          0: hash or hashref of fields
# Returns: Arrayref of code hashrefs
sub lookup_codes {
  my $self = shift;
  my $fields = ref $_[0] eq ref {} ? shift : @_ == 1 ? {'id' => shift} : {@_};

  my $clinical_key;
  if ($fields->{'id'} =~ /^\d+$/) {
    $clinical_key = $fields->{'id'};
  }
  elsif ($fields->{'clinical_id'} =~ /\S/ && $fields->{'site'}) {
    if (my $info = $self->lookup_info($fields)) {
      $clinical_key = $info->{'id'};
    }
  }

  my @codes;
  if ($clinical_key) {
    while (my $code = $self->_idb->select_rows('SELECT * FROM clinical_id_mapping WHERE clinical_key=?', $clinical_key)) {
      push @codes, $code;
    }
  }
  return \@codes;
}

# Method:  lookup_info
# Purpose: Lookup clinical_id info
# Params:  0: clinical_id_info.id
#           or
#          0: hash or hashref of fields
# Returns: hashref of fields
sub lookup_info {
  my $self = shift;
  my $fields = ref $_[0] eq ref {} ? shift : @_ == 1 ? {'id' => shift} : {@_};

  my @lookup;
  if ($fields->{'id'} =~ /^\d+$/) {
    push @lookup, 'id';
  }
  elsif ($fields->{'clinical_id'} =~ /\S/ && $fields->{'site'}) {
    push @lookup, 'clinical_id', 'site';
  }
  my $info;
  if (@lookup) {
    $info = $self->_idb->select_row('SELECT * FROM clinical_id_info WHERE '.join(' AND ', map {$_.'=?'} @lookup), @{$fields}{@lookup});
  }
  return $info->{'id'} ? $info : undef;
}

# Method:  remove
# Purpose: Delete clinical_id
# Params:  none
# Returns: true if deleted
sub remove {
  my $self = shift;

  my $removed;
  if ($self->{'id'}) {
    $removed = $self->_idb->execute('DELETE FROM clinical_id_info WHERE id=?', $self->{'id'});
  }
  return $removed;
}

# Method:  remove_all
# Purpose: Delete all clinical ids for a site
# Params:  0: site
# Returns: number of clinical ids deleted
sub remove_all {
  my $self = shift;
  my $site = shift;

  my $removed = $self->_idb->execute('DELETE FROM clinical_id_info WHERE site=?', $site);
  return $removed;
}

# Method:  save
# Purpose: Save clinical_id
# Params:  0: hash or hashref of fields (optional)
# Returns: true if saved
sub save {
  my $self = shift;
  my $fields = ref $_[0] eq ref {} ? shift : {@_};

  if (exists $fields->{'id'} && $fields->{'id'} =~ /^\d+$/) {
    $self->load($fields->{'id'});
  }
  if (%{$fields}) {
    $self->set($fields);
  }

  my $saved = 1;
  my $changed = $self->_changed();
  if (%{$changed}) {
    my $codes;
    if ($changed->{'codes'}) {
      $codes = delete $changed->{'codes'};
    }
    if ($self->{'id'}) {
      $saved = $self->_idb->execute('UPDATE clinical_id_info SET '.join(', ', map {$_.'=?'} keys %{$changed}).' WHERE id=?', values %{$changed}, $self->{'id'});
    }
    else {
      $saved = $self->_idb->execute('INSERT INTO clinical_id_info ('.join(', ', keys %{$changed}).') VALUES ('.join(', ', map {'?'} values %{$changed}).')', values %{$changed});
      if (my $info = $self->lookup_info({'clinical_id'=>$self->{'clinical_id'},'site'=>$self->{'site'}})) {
        $self->{'id'} = $info->{'id'};
      }
      else {
        $saved = 0;
      }
    }
    if ($saved && $codes) {
      my $changed_codes = $self->{'_changed_codes'};
      foreach my $code (@{$changed_codes->{'add'}}) {
        $code->{'clinical_key'} = $self->{'id'};
        $self->_idb->execute('INSERT INTO clinical_id_mapping ('.join(', ', keys %{$code}).') VALUES ('.join(', ', map {'?'} values %{$code}).')', values %{$code});
      }
      foreach my $code (@{$changed_codes->{'remove'}}) {
        my @fields;
        my $clinical_key;
        if ($code->{'id'} =~ /^\d+$/) {
          push @fields, 'id';
        }
        else {
          $code->{'clinical_key'} = $self->{'id'};
          push @fields, 'clinical_key', 'code', 'code_system';
        }
        $self->_idb->execute('DELETE FROM clinical_id_mapping WHERE '.join(' AND ', map {$_.'=?'} @fields), @{$code}{@fields});
      }
    }

    if ($saved) {
      $self->{'usr'} = $changed->{'usr'};
      $self->{'date'} = $changed->{'date'};
      $self->{'_changed'} = {};
      $self->{'_changed_codes'} = {
        'add'     => [],
        'remove'  => [],
      };
    }
  }
  return $saved;
}

# Method:  search
# Purpose: Find clinical_ids that match search
# Params:  0: clinical_id
#          1: site
# Returns: Arrayref of hashref
sub search {
  my $self = shift;
  my $clinical_id = shift;
  my $site = shift;

  my @starts;
  my @contains;
  my %found;
  my $lookup = <<SQL;
  SELECT TOP 150 *
  FROM (
    SELECT TOP 150 count(m.code) AS codes, c.id, c.usr, c.date, c.clinical_id, c.site, c.description
    FROM clinical_id_info c
    LEFT JOIN clinical_id_mapping m
    ON c.id = m.clinical_key
    WHERE (c.clinical_id LIKE ? OR c.description LIKE ?) AND c.site=? AND c.clinical_id != ''
    GROUP BY c.id, c.usr, c.date, c.clinical_id, c.site, c.description
    UNION ALL
    SELECT TOP 150 0 AS codes, 0 AS id, '' AS usr, '' AS date, m.identifier AS clinical_id, p.site,
      CASE
        WHEN m.wording = '' THEN m.label
        ELSE m.wording
      END AS description
    FROM tpl_part p, tpl_markup m
    WHERE p.id = m.part_id
    AND p.status = 'A'
    AND m.status = 'A'
    AND (m.identifier LIKE ? OR
      CASE
        WHEN m.wording = '' THEN m.label
        ELSE m.wording
      END LIKE ?)
    AND p.site=? AND m.identifier != ''
  ) AS t
  ORDER BY clinical_id, id DESC
SQL
  my $wild_clin_id = '%'.$clinical_id.'%';
  my @params = ($wild_clin_id,$wild_clin_id,$site,$wild_clin_id,$wild_clin_id,$site);
  while (my $match = $self->_idb->select_rows($lookup, @params)) {
    next if $found{lc $match->{'clinical_id'}};
    $found{lc $match->{'clinical_id'}} = 1;
    if ($match->{'clinical_id'} =~ /^$clinical_id/i) {
      push @starts, $match;
    }
    else {
      push @contains, $match;
    }
  }
  return [@starts,@contains];
}

# Method:  set
# Purpose: Set changed fields
# Params:  0: hash or hashref of fields
# Returns: none
sub set {
  my $self = shift;
  my $fields = ref $_[0] eq ref {} ? shift : {@_};

  foreach my $field (keys %{$fields}) {
    if (grep {$field eq $_} @{FIELDS()}) {
      if ($self->{$field} ne $fields->{$field}) {
        $self->{$field} = $fields->{$field};
        $self->{'_changed'}->{$field} = $fields->{$field};
      }
    }
    elsif ($field eq 'codes') {
      my $changed = $self->{'_changed_codes'};
      my $lookup = $self->{'_lookup'};
      $self->{'_lookup'} = {};
      $self->{'codes'} = [];

      foreach my $code (@{$fields->{'codes'}}) {
        my $key = $code->{'code_system'}.':'.$code->{'code'};
        next if exists $self->{'_lookup'}->{$key};
        $self->{'_lookup'}->{$key} = $code;
        push @{$self->{'codes'}}, $code;

        if (exists $lookup->{$key}) {
          delete $lookup->{$key};
        }
        else {
          $self->{'_changed'}->{'codes'}++;
          push @{$changed->{'add'}}, $code;
        }
      }
      foreach my $key (keys %{$lookup}) {
        $self->{'_changed'}->{'codes'}++;
        push @{$changed->{'remove'}}, $lookup->{$key};
      }
    }
  }
  return;
}

# Method:  _changed
# Purpose: Get all changed fields
# Params:  none;
# Returns: hashref of change fields
sub _changed {
  my $self = shift;

  my $changed = $self->{'_changed'};
  if (grep {$_ ne 'usr' && $_ ne 'date'} keys %{$changed}) {
    # Update usr, date, and site if not set
    if ($changed->{'usr'} !~ /^\d+$/) {
      $changed->{'usr'} = $IBEX::AUTH::USER || 0;
    }
    if ($changed->{'date'} !~ /^\d{12}$/) {
      $changed->{'date'} = IBEX::Time::timestamp_no_seconds();
    }
    if ($self->{'site'} !~ /^\d+$/) {
      $changed->{'site'} = $IBEX::AUTH::USER_SITE || 0;
    }
  }
  else {
    $changed = {};
  }

  return $changed;
}

# Method:  _init
# Purpose: Set all default fields
# Params:  none
# Returns: none
sub _init {
  my $self = shift;

  $self->{'id'} = '';
  $self->{'codes'} = [];
  foreach my $field (@{FIELDS()}) {
    $self->{$field} = '';
  }
  $self->{'_changed'} = {};
  $self->{'_changed_codes'} = {
    'add'     => [],
    'remove'  => [],
  };
  $self->{'_lookup'} = {};
  return;
}

# Method:  _idb
# Purpose: Get IBEX::DB object
# Params:  none
# Returns: IBEX::DB object
sub _idb {
  my $self = shift;

  if (!$self->{'_idb'}) {
    $self->{'_idb'} = IBEX::DB->allocate();
  }
  return $self->{'_idb'};
}

1;
