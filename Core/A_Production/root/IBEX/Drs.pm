use strict;

# Package: IBEX::Drs
#
# Purpose: Object to retrieve DRS row settings
#
# Methods: new
#          display_options
#          get_all_fields
#          get_display_option (deprecated)
#          get_field
#          get_mail_count
#          get_name
#          get_permission (deprecated)
#          is_administrator
#          is_associate
#          is_invalid_user
#          is_nurse
#          is_physician
#          is_type
#          permissions
#          save_display_options (deprecated)
#          set_display_option (deprecated)
#          set_fields
#          user
#          _idb
#          _init
#
# Tests:   IBEX_Drs.t

package IBEX::Drs;

use IBEX::DB;
use IBEX::AUTH;
use IBEX::Permission;
use IBEX::DisplayOptions;
use IBEX::Constants;

use constant {
  # timeout settings
  TIMEOUT_ALL         => 'N',
  TIMEOUT_NONE        => 'A',
  TIMEOUT_NON_REFRESH => 'Y',

  # special user definitions
  SYSTEM_USER_NAME => 'System',
  SYSTEM_USER_NUM  => 0,

  # user number test
  DRS_NUM => qr/^-?\d+$/,
};

# read only fields
use constant READ_ONLY => [
  'num',
  'site',
];

# Method:  new
# Purpose: Create a drs(user) object
# Params:  0: hashref of table row or user number (optional)
#               defaults to $IBEX::AUTH::USER or an empty object
# Returns: self
sub new {
  my $class = shift;
  my $data = ref $_[0] eq ref {} ? shift : '';
  my $user = $_[0] =~ DRS_NUM() ? shift : $IBEX::AUTH::USER;

  my $self = bless {
    '_fields' => {},
    '_params' => {},
  }, $class;
  $self->user($user) if $user =~ DRS_NUM();
  $self->_init($data);
  return $self;
}

# Method:  display_options
# Purpose: Retrieve a DisplayOptions object based on drs->shw
# Params:  none
# Returns: DisplayOptions object
sub display_options {
  my $self = shift;

  if (!ref $self->{'_params'}->{'IBEX::DisplayOptions'}) {
    $self->{'_params'}->{'IBEX::DisplayOptions'} = IBEX::DisplayOptions->new($self->get_field('shw'));
  }
  return $self->{'_params'}->{'IBEX::DisplayOptions'};
}

# Method:  get_all_fields
# Purpose: Return a hashref of all the fields
# Params:  none
# Returns: drs hashref
sub get_all_fields {
  my $self = shift;
  return $self->{'_fields'};
}

# Method:  get_display_option
# Purpose: Retrieve a display option (deprecated, just call $drs->display_options->get_option())
# Params:  0: Display option index
# Returns: Display option
sub get_display_option {
  my $self = shift;
  my $index = shift;

  return if $index !~ /^\d+$/;
  return $self->display_options->get_option($index);
}

# Method:  get_field
# Purpose: Retrieve the field requested
# Params:  0: field name to retrieve
# Returns: field requested
sub get_field {
  my $self = shift;
  my $field = shift;

  return $self->{'_fields'}->{$field};
}

# Method:  get_mail_count {
# Purpose: Get the user's mail count
# Params:  0: mail status (optional)
# Returns: number of PulseMails
sub get_mail_count {
  my $self = shift;
  my $status = shift;

  my $sql = 'SELECT count(mid) as cnt FROM mal WHERE rec=? AND site=?';
  my @params = ($self->user, $self->get_field('site'));
  if ($status) {
    $sql .= ' AND status=?';
    push @params, $status;
  }
  return $self->_idb->select_row($sql, @params)->{'cnt'};
}

sub get_direct_message_count {
  my $self = shift;
  my $status = shift;

  return 0 unless $self->get_field('direct_address');

  my $sql = "SELECT COUNT(id) AS message_count FROM message_folders" .
            " WHERE folder = 'inbox' AND status = ? AND (user_id = ? OR direct_address = ?)";
  return $self->_idb->select_row($sql, $status, $self->user, $self->get_field('direct_address'))->{'message_count'};
}

# Method:  get_name
# Purpose: Get the user name
# Params:  0: boolean for returning initials
#          1: boolean to have the name as First Last instead of Last First
# Returns: user name
sub get_name {
  my $self = shift;
  my $init = shift;
  my $first_then_last = shift;

  my $name;
  if ($self->user() == SYSTEM_USER_NUM()) {
    $name = SYSTEM_USER_NAME();
  }
  elsif (!$init) {
    $name = $first_then_last ?  $self->get_field('first').' '.$self->get_field('last') : $self->get_field('last').' '.$self->get_field('first');
  }
  elsif ($self->get_field('init') =~ /\S/) {
    $name = $self->get_field('init');
  }
  else {
    $name = substr($self->get_field('first'),0,1).'.'.substr($self->get_field('last'),0,1).'.';
  }
  return $name;
}

# Method:  get_permission
# Purpose: Retrieve a permission (deprecated, just call $drs->permissions->get_perm())
# Params:  0: field index
# Returns: Permission
sub get_permission {
  my $self = shift;
  my $index = shift;

  return if $index !~ /^\d+$/;
  return $self->permissions->get_perm($index);
}

# Method:  is_administrator
# Purpose: Check drs type for administrator
# Params:  none
# Returns: boolean
sub is_administrator {
  my $self = shift;
  return $self->is_type(IBEX::Constants::ROLE_ADMIN());
}

# Method:  is_associate
# Purpose: Check drs type for associate
# Params:  none
# Returns: boolean
sub is_associate {
  my $self = shift;
  return $self->is_type(IBEX::Constants::ROLE_ASSOC());
}

# Method:  is_invalid_user
# Purpose: Checks if object has a grid field
#          Not to be used for patient_id_type users
# Params:  none
# Returns: boolean
sub is_invalid_user {
  my $self = shift;
  return !$self->get_field('grid');
}

# Method:  is_nurse
# Purpose: Check drs type for nurse
# Params:  none
# Returns: boolean
sub is_nurse {
  my $self = shift;
  return $self->is_type(IBEX::Constants::ROLE_NURSE());
}


# Method:  is_ordering_only
# Purpose: Determine if user is ordering only
# Params:  none
# Returns: boolean
sub is_ordering_only {
  my $self = shift;

  if ($self->get_field('ordonly') eq 'Y') {
    return 1;
  } else {
    return 0;
  }
}


# Method:  is_physician
# Purpose: Check drs type for physician
# Params:  none
# Returns: boolean
sub is_physician {
  my $self = shift;
  return $self->is_type(IBEX::Constants::ROLE_PHYSC());
}

# Method:  is_type
# Purpose: Check if the drs type matches any in the list
# Params:  0+: list of drs types
# Returns: boolean
sub is_type {
  my $self = shift;
  my @types = @_;

  foreach my $type (@types) {
    return 1 if $self->get_field('type') eq $type;
  }
  return;
}

# Method:  lookup_user_by_field
# Purpose: Get a user (or users) by a specific field in the drs table
# Params:  0 - name of the drs firled
#          1 - value of the field
#          2 (optional) - site for the lookup
#          3 (optional) - IBEX::DB object
# Returns: user number, or an array of user numbers, that match up to the field
sub lookup_user_by_field {
  shift if ref $_[0] eq __PACKAGE__;
  my $field_name = shift;
  my $field_val = shift;
  my $site = shift;
  my $idb = shift || IBEX::DB->allocate();

  my $sql = "select num from drs where $field_name=?";
  my @sql_params = $field_val;
  if ($site) {
    $sql .= ' and site=?';
    push @sql_params, $site;
  }

  if (wantarray) {
    my @results;
    while (my $res = $idb->select_rows($sql, @sql_params)) {
      push @results, $res->{'num'};
      return @results;
    }
  }
  else {
    return $idb->select_row($sql, @sql_params)->{'num'};
  }
}

# Method:  permissions
# Purpose: Retrive a Permission object based on drs->grid
# Params:  none
# Returns: Permission object
sub permissions {
  my $self = shift;

  if (!ref $self->{'_params'}->{'IBEX::Permission'}) {
    $self->{'_params'}->{'IBEX::Permission'} = IBEX::Permission->new($self->get_field('grid'));
  }
  return $self->{'_params'}->{'IBEX::Permission'};
}

# Method:  save_display_options
# Purpose: Save the display options for the user (deprecated, just call $drs->display_options->save_options())
# Params:  0: an IBEX::DB object (optional)
# Returns: result from updating the options
sub save_display_options {
  my $self = shift;
  my $idb  = shift;

  return $self->display_options->save_options($self->user, $self->_idb($idb));
}

# Method:  set_display_option
# Purpose: Update a display option (deprecated, just call $drs->display_options->set_option())
# Params:  0: Display option index
#          1: Display option value
# Returns: Display option
sub set_display_option {
  my $self = shift;
  my $index = shift;
  my $value = shift;

  return $self->display_options->set_option($index, $value);
}

# Method:  set_fields
# Purpose: Set specified fields that are not read only
# Params:  0: hash or hashref of drs fields
# Returns: true if updated
sub set_fields {
  my $self = shift;
  my $fields = ref $_[0] eq ref {} ? shift : {@_};

  my @fields;
  my @values;
  foreach my $field (keys %{$fields}) {
    next if grep {$_ eq $field} @{READ_ONLY()};
    next if $self->get_field($field) eq $fields->{$field};
    push @fields, $field.'=?';
    push @values, $fields->{$field};
    $self->{'_fields'}->{$field} = $fields->{$field};
  }
  if (@fields && $self->user) {
    return $self->_idb->execute('UPDATE drs SET '.join(', ',@fields).' WHERE num=?', @values, $self->user);
  }
  return;
}

# Method:  user
# Purpose: Set and get the user number
# Params:  0: user number (optional)
# Returns: user number
sub user {
  my $self = shift;
  my $user = shift;

  if ($user =~ DRS_NUM()) {
    $self->{'num'} = $user;
  }
  return $self->{'num'};
}

# Method:  _idb
# Purpose: Set and get an IBEX::DB object
# Params:  0: IBEX::DB object (optional)
# Returns: IBEX::DB object
sub _idb {
  my $self = shift;
  my $idb = shift;

  if (!$self->{'_idb'}) {
    $self->{'_idb'} = IBEX::DB->allocate($idb);
  }
  return $self->{'_idb'};
}

# Method:  _init
# Purpose: Set the fields given or retrieve from the DB
# Params:  0: hashref of drs row (optional)
# Returns: none
sub _init {
  my $self = shift;
  my $data = shift;

  if ($data || $self->user) {
    if (ref $data ne ref {}) {
      $data = $self->_idb->select_row('SELECT * FROM drs WHERE num=?', $self->user);
      die "User number is invalid or missing.\n" if !$data->{'num'};
    }
    $self->user($data->{'num'});
    $self->{'_fields'} = $data;
  }
  return;
}

1;
