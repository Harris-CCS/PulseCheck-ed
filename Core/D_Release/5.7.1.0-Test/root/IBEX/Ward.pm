use strict;

## Package: IBEX::Ward
##
## Purpose: Ward/area handling
##
## Methods: add_ward
##          delete_ward
##          get_ward
##          update_status_ward
##          update_ward
##          _ward_exists
##
## Tests:   IBEX_Ward.t

package IBEX::Ward;
use IBEX::DB;
use IBEX::Department;
use IBEX::Time;

use constant {
  # Ward status constants
  ACTIVE       => 'A',
  INACTIVE     => 'I',
  DEFAULT      => 'D',
  
  # Ward type constants
  HOLDING_AREA => 'H',
  AREA         => 'A',
};

## Method:  add_ward
##
## Purpose: Add a new ward to the system
##
## Params:  0 - hash or hash reference of ward information with the following:
##              REQUIRED:
##                'dept' - Department ID
##                'name' - Ward name
##                'site' - Site number
##                'ward' - Ward ID
##
##              OPTIONAL:
##                'gotextel' - org.gotextel value
##                             (will be looked up if not provided)
##                'status'   - Ward status. Will default to active.
##                'type'     - Ward type. Will default to regular area.
##                'user'     - User responsible for adding the ward
##                             (defaults to $IBEX::AUTH::USER)
##
## Returns: undef on success or a message on error
sub add_ward {
  my %arg = (ref $_[0] eq ref {}) ? %{$_[0]} : @_;

  my @msg = _ward_exists(@arg{'dept', 'ward', 'site', 'name'});
  return join '<br>', @msg if @msg;

  $arg{'type'} = AREA unless ($arg{'type'} eq AREA || $arg{'type'} eq HOLDING_AREA);
  if (($arg{'status'} eq DEFAULT && $arg{'type'} ne HOLDING_AREA) || (!$arg{'status'})) {
    $arg{'status'} = ACTIVE;
  }

  if (!defined $arg{'user'}) {
    require IBEX::AUTH;
    $arg{'user'} = $IBEX::AUTH::USER;
  }

  my $db = IBEX::DB->allocate();
  my $insert = 'INSERT INTO ward (dept, ward, site, name, type, [user], date, status) values (?, ?, ?, ?, ?, ?, ?, ?)';
  $db->execute('BEGIN TRANSACTION');
  $db->execute($insert, @arg{'dept', 'ward', 'site', 'name', 'type', 'user'}, IBEX::Time::timestamp_no_seconds(), $arg{'status'});
  IBEX::Department::_error_check($db, $insert, 1);

  unless(exists $arg{'gotextel'}) {
    $arg{'gotextel'} = $db->select_row('SELECT gotextel FROM org WHERE site=?', $arg{'site'})->{'gotextel'};
  }
  if ($arg{'gotextel'} eq 'Y' && $arg{'type'} eq HOLDING_AREA) {
    my $insert = 'INSERT INTO etl_beds_audit(site,dept,ward,bed,change,type,time) VALUES (?, ?, ?, ?, ?, ?, ?)';
    $db->execute($insert, @arg{'site', 'dept', 'ward'}, ' ', INACTIVE, HOLDING_AREA, IBEX::Time::sql_datetime());
    IBEX::Department::_error_check($db, $insert, 1);
  }
  $db->execute('COMMIT TRANSACTION');

  return;
}

## Method:  delete_ward
##
## Purpose: Remove a ward from the system
##
## Params:  0 - hash or hash reference of ward information with the following:
##              REQUIRED:
##                'dept' - Department ID
##                'site' - Site number
##                'ward' - Ward ID
##
##              OPTIONAL:
##                'gotextel' - org.gotextel value
##                             (will be looked up if not provided)
##
## Returns: undef on success or a message on error
sub delete_ward {
  my %arg = (ref $_[0] eq ref {}) ? %{$_[0]} : @_;

  my $db = IBEX::DB->allocate();
  
  my $dept_ward = join('|', @arg{'dept','ward'});
  my $dept_info = IBEX::Department::get_dept(\%arg)->{$arg{'dept'}};
  my $ward_info = get_ward(\%arg)->{$dept_ward};
  
  if (exists $ward_info->{'status'} && $ward_info->{'status'} ne INACTIVE) {
    return "Cannot delete active area '$ward_info->{'name'}'"; 
  }  
  
  require IBEX::Bed;
    
  ## Check to see if the ward has any beds that are occupied
  my $sql = 'SELECT COUNT(pat_id) AS cnt FROM pat WHERE site=? AND dept=? AND ward=?';
  my $bed_occupied = $db->select_row($sql, @arg{'site', 'dept', 'ward'})->{'cnt'};
  $arg{'status'} = IBEX::Bed::AMBULANCE();
  my $ambulance_beds = IBEX::Bed::get_bed(\%arg);
  if ($bed_occupied || %{$ambulance_beds}) {
    return "Cannot delete occupied beds or beds with ambulance status in department '$dept_info->{'name'}' - area '$ward_info->{'name'}'.";
  }

  $db->execute('BEGIN TRANSACTION');
  $sql  = 'DELETE ward WHERE site=? AND ward=? AND dept=?';  
  $db->execute($sql, @arg{'site', 'ward', 'dept'});
  IBEX::Department::_error_check($db, $sql, 1);

  require IBEX::AUTH;
  my $MP  = $IBEX::AUTH::MasterPage;
  my $org = $MP->org();
  my $drs = $MP->drs();

  if ($org->get_field('gotextel') eq 'Y') {
    my $bed = IBEX::Bed::get_bed(\%arg); # TODO: This is almost certainly wrong, but the original code did not make sense either.
    my $type = $bed->{'type'};
    my $insert = 'INSERT INTO etl_beds_audit(site, dept, ward, bed, change, type, time) VALUES (?, ?, ?, ?, ?, ?, ?)';
    $db->execute($insert, @arg{'site', 'dept', 'ward'}, ' ', DEFAULT, $type, IBEX::Time::sql_datetime());
    IBEX::Department::_error_check($db, $insert, 1);
  }

  my $sql_log = "DELETE ward WHERE site=$arg{'site'} AND ward= $arg{'ward'}' AND dept='$arg{'dept'}'";
  my $username = $drs->get_field('first') . ' ' . $drs->get_field('last');
  my $out_file = $org->get_field('root') . 'inc' . $IBEX::DIR . $arg{'site'} . $IBEX::DIR . 'BedDelete.txt';
  open my $LOG, '>>', $out_file;
  print $LOG IBEX::Time::timestamp(), '|', $drs->get_field('num'), '|', $username, '|', $sql_log, "\n";
  close $LOG;

  $db->execute('COMMIT TRANSACTION');

  return;
}

## Method:  get_ward
##
## Purpose: Retrieve ward information from the database
##
## Params:  0 - hash or hash reference of ward information with the following:
##              REQUIRED:
##                'site' - Site number
##
##              OPTIONAL:
##                'dept'          - Department ID
##                'inactive_dept' - Boolean flag. If specified, wards in
##                                  inactive departments will be included
##                'name'          - Ward name
##                'status'        - Scalar or reference to a list of statuses to
##                                  pull, containing status constants from this
##                                  package
##                'type'          - Scalar or reference to a list of types to 
##                                  pull, containing type constants from this
##                                  package
##                'ward'          - Ward ID
##
## Returns: Reference to a hash of ward information, where the keys are of the
##          format "dept|ward" and the values are references to hashes
##          containing all ward information
sub get_ward {
  my %arg = (ref $_[0] eq ref {}) ? %{$_[0]} : @_;

  my $sql = 'SELECT * FROM ward WHERE site=?';
  my @params;
  if (ref $arg{'status'} ne ref []) {
    $arg{'status'} = [$arg{'status'}];
  }
  my @status;
  foreach(@{$arg{'status'}}) {
    if ($_ eq ACTIVE || $_ eq INACTIVE || $_ eq DEFAULT) {
      push(@status, $_);
    }
  }
  if (@status) {
    $sql .= ' AND status IN(' . join(',', ('?') x @status) . ')';
    push(@params, @status);
  }
  
  if (ref $arg{'type'} ne ref []) {
    $arg{'type'} = [$arg{'type'}];
  }
  my @type;
  foreach(@{$arg{'type'}}) {
    if ($_ eq AREA || $_ eq HOLDING_AREA) {
      push(@type, $_); 
    } 
  }
  if (@type) {
    $sql .= ' AND type IN(' . join(',', ('?') x @type) . ')';
    push(@params, @type);
  }
 
  foreach('ward', 'dept', 'name') {
    next unless $arg{$_} =~ /\S/;
    $sql .= " AND $_=?";
    push(@params, $arg{$_});
  }

  my $inactive_depts = {};
  if (!$arg{'inactive_dept'}) {
    $inactive_depts = IBEX::Department::get_dept(
      {'site' => $arg{'site'}, 'status' => IBEX::Department::INACTIVE()},
    );
  }

  my $db = IBEX::DB->allocate();
  my %wards;
  while (my $res = $db->select_rows($sql, $arg{'site'}, @params)) {
    next if (exists $inactive_depts->{$res->{'dept'}});
    $wards{"$res->{'dept'}|$res->{'ward'}"} = $res;
  }
  
  return \%wards;
}

## Method:  update_status_ward
##
## Purpose: Update the status of a ward
##
## Params:  0 - hash or hash reference of ward information with the following:
##              REQUIRED:
##                'dept'   - Department ID
##                'site'   - Site number
##                'status' - New ward status
##                'ward'   - Ward ID
##
##              OPTIONAL:
##                'gotextel' - org.gotextel value
##                             (will be looked up if not provided)
##                'type'     - Ward type. Only necessary if using Extelligence
##                'user'     - User responsible for changing the ward
##                             (defaults to $IBEX::AUTH::USER)
##
## Returns: None
sub update_status_ward {
  my %arg = (ref $_[0] eq ref {}) ? %{$_[0]} : @_;

  if (!defined $arg{'user'}) {
    require IBEX::AUTH;
    $arg{'user'} = $IBEX::AUTH::USER;
  }

  my $db = IBEX::DB->allocate();
  my $update = 'UPDATE ward SET date_change=?, status=?, user_change=? WHERE site=? AND dept=? AND ward=?';
  $db->execute('BEGIN TRANSACTION');
  $db->execute($update, IBEX::Time::timestamp_no_seconds(), @arg{'status', 'user', 'site', 'dept', 'ward'});

  IBEX::Department::_error_check($db, $update, 1);

  unless(exists $arg{'gotextel'}) {
    $arg{'gotextel'} = $db->select_row('SELECT gotextel FROM org WHERE site=?', $arg{'site'})->{'gotextel'};
  }

  if ($arg{'status'} ne DEFAULT && $arg{'gotextel'} eq 'Y') {
    my $insert = 'INSERT INTO etl_beds_audit(site, dept, ward, bed, change, type, time) VALUES (?, ?, ?, ?, ?, ?, ?)';
    my $change = ($arg{'status'} eq INACTIVE ? 'D' : 'I');
    $db->execute($insert, @arg{'site', 'dept', 'ward'}, ' ', $change, $arg{'type'}, IBEX::Time::sql_datetime());
    IBEX::Department::_error_check($db, $insert, 1);
  }
  $db->execute('COMMIT TRANSACTION');

  return;
}

## Method:  update_ward
##
## Purpose: Update ward information
##
## Params:  0 - hash or hash reference of ward information with the following:
##              REQUIRED:
##                'dept' - Department ID
##                'site' - Site number
##                'ward' - Ward ID
##
##              OPTIONAL:
##                'current_name'   - Current name of ward
##                'current_status' - Current status of ward
##                'new_name'       - New name of ward
##                'new_status'     - New status of ward
##                'user'           - User responsible for changing the ward
##                                   (defaults to $IBEX::AUTH::USER)
##
## Returns: undef on success or a message on error
sub update_ward {
  my %arg = (ref $_[0] eq ref {}) ? %{$_[0]} : @_;

  my %changes;
  foreach('name','status') {
    if (exists $arg{"current_$_"} && exists $arg{"new_$_"} && 
        $arg{"current_$_"} ne $arg{"new_$_"}) {
      $changes{$_} = $arg{"new_$_"};
    }
  }
  
  # If changing name and ward already exists, return with error if name was the
  # only thing being changed. If status is being changed, just don't change the
  # name.
  if ($changes{'name'}) {
    my @msg = _ward_exists(@arg{'dept', 'ward', 'site', 'new_name', 'current_name'}, 1);
    if (@msg) {
      if (!$changes{'status'}) {
        return join '<br>', @msg;
      } else {
        delete $changes{'name'};
      }
    }
  }
    
  if (%changes) {
    if (!defined $arg{'user'}) {
      require IBEX::AUTH;
      $arg{'user'} = $IBEX::AUTH::USER;
    }    
    $changes{'user_change'} = $arg{'user'};
    $changes{'date_change'} = IBEX::Time::timestamp_no_seconds();
    my $update = 'UPDATE ward SET ' . join(',', (map { "$_=?" } keys %changes)) . ' WHERE site=? AND dept=? AND ward=?';
  
    my $db = IBEX::DB->allocate();
    $db->execute($update, values %changes, @arg{'site', 'dept', 'ward'});
  
    IBEX::Department::_error_check($db, $update);
  }
  
  return;
}

## Method:  _ward_exists
##
## Purpose: Determine if a certain ward already exists
##
## Params:  0 - Department ID
##          1 - Ward ID
##          2 - Site number
##          3 - New ward name
##          4 - Current ward name
##          5 - Boolean flag for whether this query is for a name update
##
## Returns: An array of messages. If empty, ward does not currently exist
sub _ward_exists {
  my ($dept, $ward, $site, $new_name, $current_name, $update) = @_;
  
  my @msg;

  my $db = IBEX::DB->allocate();
  my $sql;
  if (!$update) {
    $sql = 'SELECT COUNT(ward_id) AS cnt FROM ward WHERE site=? AND dept=? AND ward=?';
    if ($db->select_row($sql, $site, $dept, $ward)->{'cnt'}) {
      push @msg, 'This area already exists.';
    }
  }

  $sql = 'SELECT COUNT(ward_id) AS cnt FROM ward WHERE site=? AND dept=? AND name=?';
  my @params = ($site, $dept, $new_name);
  if ($update) {
    $sql .= ' AND name <> ?';
    push(@params, $current_name);
  }
  if ($db->select_row($sql, @params)->{'cnt'}) {
    push @msg, 'This area description already exists.';
  }

  return @msg;
}

1;
