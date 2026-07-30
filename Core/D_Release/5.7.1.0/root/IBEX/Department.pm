use strict;

## Package: IBEX::Department
##
## Purpose: Department handling
##
## Methods: add_dept
##          delete_dept
##          get_dept
##          get_reached_maxdepts
##          inactivate_activate_dept
##          update_dept
##          _dept_exists
##          _error_check
##
## Tests:   IBEX_Department.t

package IBEX::Department;
use IBEX::DB;
use IBEX::Time;

use constant {
  # Department status constant
  ACTIVE            => 'A',
  INACTIVE          => 'I',
  
  # ResourceView constants
  ASSESSMENTS_VALUE => 'NNNNNNNNNNNNNNNNNNNNNNNN',
  RESOURCES_VALUE   => 'NNNNNNNNNNNNNNNNNNNNNNNN',
  STATS_VALUE       => 'NNNNNNNNNNNNNNNNNNNNNNNN',
};

## Method:  add_dept
##
## Purpose: Add a new department to the system
##
## Params:  0 - hash or hash reference of department information with the
##              following:
##              REQUIRED:
##                'dept' - Department ID
##                'name' - Department name
##                'site' - Site number
##
##              OPTIONAL:
##                'gotextel' - org.gotextel value
##                             (will be looked up if not provided)
##                'user'     - User responsible for adding the department
##                             (defaults to $IBEX::AUTH::USER)
##
## Returns: undef on success or a message on error
sub add_dept {
  my %arg = (ref $_[0] eq ref {}) ? %{$_[0]} : @_;

  my @msg = _dept_exists(@arg{'dept', 'site', 'name'});
  return join '<br>', @msg if @msg;

  if (!defined $arg{'user'}) {
    require IBEX::AUTH;
    $arg{'user'} = $IBEX::AUTH::USER;
  }  
  
  my $db = IBEX::DB->allocate();
  my $insert = 'INSERT INTO dept (site, dept, name, [user], date, status) values (?, ?, ?, ?, ?, ?)';
  $db->execute('BEGIN TRANSACTION');
  $db->execute($insert, @arg{'site', 'dept', 'name', 'user'}, IBEX::Time::timestamp_no_seconds(), ACTIVE);

  _error_check($db, $insert, 1);
  
  $insert = 'INSERT INTO bbdep (site, dept, status, grnpts, yelpts, orgpts, redpts, name, trxdate,
                                  chgdate, chguser, resources, stats, assessments, legend, alerts)
		       VALUES (?, ?, ?, ? , ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)';
  $db->execute($insert, @arg{'site', 'dept'},
                'A', 20, 40, 60, 80, $arg{'name'}, '', '', 0, RESOURCES_VALUE, STATS_VALUE, ASSESSMENTS_VALUE, '', '');

  _error_check($db, $insert, 1);

  unless(exists $arg{'gotextel'}) {
    $arg{'gotextel'} = $db->select_row('SELECT gotextel FROM org WHERE site=?', $arg{'site'})->{'gotextel'};
  }
  if ($arg{'gotextel'} eq 'Y') {
    $insert = 'INSERT INTO etl_beds_audit(site, dept, ward, bed, change, type, time) VALUES(?, ?, ?, ?, ?, ?, ?)';
    $db->execute($insert, @arg{'site', 'dept'}, ' ', ' ', 'I', 'D', IBEX::Time::sql_datetime());
    _error_check($db, $insert, 1);
  }
  $db->execute('COMMIT TRANSACTION');

  return;
}

## Method:  delete_dept
##
## Purpose: Remove a department from the system
##
## Params:  0 - hash or hash reference of department information with the
##              following:
##              REQUIRED:
##                'dept' - Department ID
##                'site' - Site number
##
##              OPTIONAL:
##                'gotextel' - org.gotextel value
##                             (will be looked up if not provided)
##
##
## Returns: undef on success or a message on error
sub delete_dept {
  my %arg = (ref $_[0] eq ref {}) ? %{$_[0]} : @_;

  my $cur_info = get_dept({'site' => $arg{'site'}, 'dept' => $arg{'dept'}})->{$arg{'dept'}};
  if ($cur_info->{'status'} ne INACTIVE) {
    return "Cannot delete active department '$arg{'dept'}'"; 
  }

  my $db = IBEX::DB->allocate();  

  ## Check to see if there is ResourceView history associated with the department.
  ## If it does return error meassage.
  my $bbtrx = 'SELECT COUNT(dept) AS cnt FROM bbtrx WHERE site=? AND dept=?';
  if($db->select_row($bbtrx, @arg{'site', 'dept'})->{'cnt'}) {
    return "Cannot delete department '$cur_info->{'name'}' because it has ResourceView history";
  }

  ## Check to see if there are any wards in the department
  my $ward = 'SELECT COUNT(ward) AS cnt FROM ward WHERE site=? AND dept=?';
  my $ward_check = $db->select_row($ward, @arg{'site', 'dept'})->{'cnt'};
  if ($ward_check) {
    return "Delete all areas in department '$cur_info->{'name'}', then delete department '$cur_info->{'name'}'";
  }

  require IBEX::AUTH;
  my $MP  = $IBEX::AUTH::MasterPage;
  my $org = $MP->org();
  my $drs = $MP->drs();

  $db->execute('BEGIN TRANSACTION');
  foreach my $tbl ('dept', 'bbasm', 'bbdep') {
    my $delete  = "DELETE $tbl WHERE site=? AND dept=?";
    $db->execute($delete, @arg{'site', 'dept'});
    _error_check($db, $delete, 1);
  }
  
  if ($org->get_field('gotextel') eq 'Y') {
    my $insert = 'INSERT INTO etl_beds_audit(site, dept, ward, bed, change, type, time) VALUES (?, ?, ?, ?, ?, ?, ?)';
    $db->execute($insert, @arg{'site', 'dept'}, ' ', ' ', 'D', 'D', IBEX::Time::sql_datetime());
    _error_check($db, $insert, 1);
  }

  my $sql_log = "DELETE dept WHERE site=$arg{'site'} AND dept='$arg{'dept'}'";
  my $username = $drs->get_field('first') . ' ' . $drs->get_field('last');
  my $out_file = $org->get_field('root') . 'inc' . $IBEX::DIR . $arg{'site'} . $IBEX::DIR . 'BedDelete.txt';
  open my $LOG, '>>', $out_file;
  print $LOG IBEX::Time::timestamp(), '|', $drs->get_field('num'), '|', $username, '|', $sql_log, "\n";
  close $LOG;

  $db->execute('COMMIT TRANSACTION');

  return;
}

## Method:  get_dept
##
## Purpose: Retrieve department information from the database
##
## Params:  0 - hash or hash reference of department information with the
##              following:
##              REQUIRED:
##                'site' - Site number
##
##              OPTIONAL:
##                'dept'   - Department ID
##                'name'   - Department name
##                'status' - A status constant from this package
##
## Returns: Reference to a hash of department information, where the keys
##          are the department IDs and the values contain all department
##          information.
sub get_dept {
  my %arg = (ref $_[0] eq ref {}) ? %{$_[0]} : @_;

  my $sql = 'SELECT * FROM dept WHERE site=?';
  my @params;
  foreach('status','dept','name') {
    next unless $arg{$_} =~ /\S/;
    $sql .= " AND $_=?";
    push(@params, $arg{$_}); 
  }
  my $db = IBEX::DB->allocate();
  my %depts;
  while (my $res = $db->select_rows($sql, $arg{'site'}, @params)) {
    $depts{$res->{'dept'}} = $res;
  }
  
  return \%depts;
}

## Method:  get_reached_maxdepts
##
## Purpose: Determine whether a site has reached its maximum number of
##          departments
##
## Params:  0 - Site number
##
## Returns: 1 if maximum departments have been reached, 0 otherwise.
sub get_reached_maxdepts {
  my $site = shift;

  my $db  = IBEX::DB->allocate();
  my $max = $db->select_row(
    'SELECT maxdepts FROM org WHERE site=?', $site
  )->{'maxdepts'};
  my $tot = $db->select_row(
    'SELECT COUNT(dept) AS cnt FROM dept WHERE site=?', $site
  )->{'cnt'};

  return ($tot >= $max) ? 1 : 0
}

## Method:  inactivate_activate_dept
##
## Purpose: Inactivate or activate a department
##
## Params:  0 - hash or hash reference of department information with the
##              following:
##              REQUIRED:
##                'site' - Site number
##                'dept' - Department ID
##
##              OPTIONAL:
##                'inactivate' - If specified, department will be inactivated
##                'gotextel'   - org.gotextel value
##                               (will be looked up if not provided)
##                'user'       - User responsible for changing the department
##                               (defaults to $IBEX::AUTH::USER)
##
## Returns: None
sub inactivate_activate_dept {
  my %arg = (ref $_[0] eq ref {}) ? %{$_[0]} : @_;

  if (!defined $arg{'user'}) {
    require IBEX::AUTH;
    $arg{'user'} = $IBEX::AUTH::USER;
  }  
  
  my $update = 'UPDATE dept SET status=?, date_change=?, user_change=? WHERE site=? AND dept=?';

  my $db = IBEX::DB->allocate();
  $db->execute('BEGIN TRANSACTION');
  $db->execute($update, ($arg{'inactivate'} ? INACTIVE : ACTIVE),
                IBEX::Time::timestamp_no_seconds(), @arg{'user', 'site', 'dept'});

  _error_check($db, $update, 1);

  unless(exists $arg{'gotextel'}) {
    $arg{'gotextel'} = $db->select_row('SELECT gotextel FROM org WHERE site=?', $arg{'site'})->{'gotextel'};
  }
  if ($arg{'gotextel'} eq 'Y') {
    my $insert = 'INSERT INTO etl_beds_audit(site, dept, ward, bed, change, type, time) VALUES (?, ?, ?, ?, ?, ?, ?)';
    my $change = $arg{'inactivate'} ? 'D' : 'I';
    $db->execute($insert, @arg{'site', 'dept'}, ' ', ' ', $change, 'D', IBEX::Time::sql_datetime());
    _error_check($db, $insert, 1);
  }

  $update = 'UPDATE bbdep SET status=? WHERE site=? AND dept=?';
  $db->execute($update, $arg{'inactivate'} ? INACTIVE : ACTIVE, @arg{'site', 'dept'});

  _error_check($db, $update, 1);
  
  $db->execute('COMMIT TRANSACTION');

  return;
}

## Method:  update_dept
##
## Purpose: Change the name of the department
##
## Params:  0 - hash or hash reference of department information with the
##              following:
##              REQUIRED:
##                'site'         - Site number
##                'current_name' - Current name of the department
##                'dept'         - Department ID
##                'new_name'     - New name of the department
## 
##              OPTIONAL:
##                'user'       - User responsible for changing the department
##                               (defaults to $IBEX::AUTH::USER)
##
## Returns: undef on success or a mesage on error
sub update_dept {
  my %arg = (ref $_[0] eq ref {}) ? %{$_[0]} : @_;

  my @msg = _dept_exists(@arg{'dept', 'site', 'new_name', 'current_name'}, 1);
  return join '<br>', @msg if @msg;

  if (!defined $arg{'user'}) {
    require IBEX::AUTH;
    $arg{'user'} = $IBEX::AUTH::USER;
  }

  my $db = IBEX::DB->allocate();
  $db->execute('BEGIN TRANSACTION');

  my $update = 'UPDATE dept SET date_change=?, name=?, user_change=? WHERE site=? AND dept=?';
  $db->execute($update, IBEX::Time::timestamp_no_seconds(), @arg{'new_name', 'user', 'site', 'dept'});
  _error_check($db, $update, 1);

  $update = 'UPDATE bbdep SET name=? WHERE site=? AND dept=?';
  $db->execute($update, @arg{'new_name', 'site', 'dept'});
  _error_check($db, $update, 1);
  
  $db->execute('COMMIT TRANSACTION');

  return;
}

## Method:  _dept_exists
##
## Purpose: Determine if a certain department already exists
##
## Params:  0 - Department ID
##          1 - Site number
##          2 - New department name
##          3 - Current department name
##          4 - Boolean flag for whether this query is for a name update
##
## Returns: An array of messages. If empty, department does not currently exist
sub _dept_exists {
  my ($dept, $site, $new_name, $current_name, $update) = @_;
  
  my @msg;

  my $db = IBEX::DB->allocate();
  my $sql;
  if (!$update) {
    $sql = 'SELECT COUNT(*) AS cnt FROM dept WHERE site=? AND dept=?';
    if ($db->select_row($sql, $site, $dept )->{'cnt'}) {
      push @msg, 'This department already exists.';
    }
  }

  $sql = 'SELECT COUNT(dept_id) AS cnt FROM dept WHERE site=? AND name=?';
  my @params = ($site, $new_name);
  if ($update) {
    $sql .= ' AND name  <> ?';
    push(@params, $current_name);
  }
  
  if($db->select_row($sql, @params)->{'cnt'}) {
    push @msg, 'This department description already exists.';
  }

  return @msg;
}

sub _error_check {
  my ($db, $sql, $rollback) = @_;
 
  my $data_error = $db->error();
  if ($data_error) {
    require IBEX::AUTH;
    require IBEX::Utils;
    $db->execute('ROLLBACK TRANSACTION') if $rollback;
    IBEX::Utils::dtfl($sql, $data_error, '', $IBEX::AUTH::USER_SITE);
    IBEX::Utils::wlr('F'); 
  }
  
  return;
}

1;
