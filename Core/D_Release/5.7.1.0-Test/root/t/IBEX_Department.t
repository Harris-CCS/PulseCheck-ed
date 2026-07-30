# Automated tests for the IBEX::Department module
use strict;

use Test::More 'no_plan';
use TestMethods;

use_ok('IBEX::AUTH');
use_ok('IBEX::DB');
use_ok('IBEX::Department');
use_ok('IBEX::MasterPage');
use_ok('IBEX::Utils');
use_ok('IBEX::Ward');

END { cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT}     = sub { exit; };
$SIG{BREAK}   = sub { exit; };
$SIG{TERM}    = sub { exit; };

my $DB = IBEX::DB->create();
my $SITE = 255;
my $dept_id = 'DTST';
my $USER = $IBEX::AUTH::USER = 1;

my $log_file = get_root() . 'inc\\' . $SITE .  '\\BedDelete.txt';
my $log_file_backup = $log_file . '.bak';
rename($log_file, $log_file_backup) if (-e $log_file); 

my $dept = {
  'dept'   => $dept_id,
  'site'   => $SITE,
  'status' => IBEX::Department::ACTIVE(),
  'name'   => 'Department Test',
  'user'   => $USER,
  'date'   => '',
};

set_field('org', "site=$SITE", {'gotextel' => 'N', 'maxdepts' => 30});
$IBEX::AUTH::MasterPage->user($USER);
$IBEX::AUTH::MasterPage->site($SITE);
my $start_count = audit_count();

my $rv_sql = 'SELECT count(*) AS cnt FROM bbdep WHERE site=? AND dept=?';

# Test adding/getting a department
ok(!IBEX::Department::add_dept($dept), 'No errors encountered when adding test department');
is(audit_count(), $start_count, "No department audit records created when Extelligence is off");
my $res = $DB->select_row($rv_sql, @{$dept}{'site','dept'})->{'cnt'};
ok($res, "ResourceView department created for new department");
my $ret = IBEX::Department::add_dept(%{$dept});
like($ret, qr/\S/, 'Errors encountered when attempting to add a department that already exists');
like($ret, qr/department already exists/i, 'Error message mentions that department already exists');

my $dept_info = IBEX::Department::get_dept({'site' => $SITE, 'dept' => $dept_id, 'status' => IBEX::Department::INACTIVE()});
ok(!keys(%{$dept_info}), "No department information returned from get_dept() when status does not match");

$dept_info = IBEX::Department::get_dept({'site' => $SITE, 'dept' => $dept_id});
ok(keys(%{$dept_info}) == 1, 'Got one department back from get_dept()');
ok(exists $dept_info->{$dept_id}, 'Expected department information exists');
foreach ('dept','site','status','name','user') {
 is($dept->{$_}, $dept_info->{$dept_id}->{$_}, "Provided department data '$_' stored properly");
}

# Delete test department so we can add it again
my $ret = IBEX::Department::delete_dept($dept);
like($ret, qr/\S/, 'Errors encountered when attempting to delete an active department');
like($ret, qr/cannot delete active department/i, 'Error message mentions that department is active and cannot be deleted');
my $res = $DB->select_row($rv_sql, @{$dept}{'site','dept'})->{'cnt'};
ok($res, "ResourceView department still exists for test department");

# Inactivate department so we can delete it
ok(!IBEX::Department::inactivate_activate_dept({'site' => $dept->{'site'}, 'dept' => $dept_id, 'inactivate' => 1}), 'Successfully inactivated test department');

# Now we can actually delete
$DB->execute('DELETE FROM ward WHERE dept=? AND site=?', @{$dept}{'dept','site'});
ok(!IBEX::Department::delete_dept(%{$dept}), 'No errors encountered when deleting test department');
my $res = $DB->select_row($rv_sql, @{$dept}{'site','dept'})->{'cnt'};
ok(!$res, "ResourceView department for test department removed");

# Add department again, but this time do not provide a user, and turn on
# Extelligence
delete $dept->{'user'};
$dept->{'gotextel'} = 'Y';
set_field('org', "site=$SITE", 'gotextel', $dept->{'gotextel'});
$IBEX::AUTH::MasterPage->org($SITE);
ok(!IBEX::Department::add_dept($dept), 'No errors encountered when adding test department');
my $new_audit_count = audit_count();
cmp_ok($new_audit_count, '>', $start_count, 'Department audit record created when Extelligence is on');
my $dept_info = IBEX::Department::get_dept('site' => $SITE, 'dept' => $dept_id);
ok(keys(%{$dept_info}) == 1, 'Got one department back from get_dept()');
ok(exists $dept_info->{$dept_id}, 'Expected department information exists');
foreach ('dept','site','status','name') {
 is($dept->{$_}, $dept_info->{$dept_id}->{$_}, "Provided department data '$_' stored properly");
}
is($dept_info->{$dept_id}->{'user'}, $IBEX::AUTH::USER, 'New department marked as being created by $IBEX::AUTH::USER when user not provided in arguments');
my $res = $DB->select_row($rv_sql, @{$dept}{'site','dept'})->{'cnt'};
ok($res, "ResourceView department created for test department");

# Inactivate and attempt to delete department, but this time there is
# ResourceView history so we should not be able to delete.
my $test_user = 20;
my $audits = audit_count();
IBEX::Department::inactivate_activate_dept('site' => $dept->{'site'}, 'dept' => $dept_id, 'inactivate' => 1, 'user' => $test_user);
my $dept_info = IBEX::Department::get_dept({'site' => $dept->{'site'}, 'dept' => $dept_id});
is($dept_info->{$dept_id}->{'status'}, IBEX::Department::INACTIVE(), "Department was inactivated");
is($dept_info->{$dept_id}->{'user_change'}, $test_user, "Inactivation attributed to provided user");
cmp_ok(audit_count(), '>', $audits, "Department inactivation audit entry created when Extelligence is on");

IBEX::Department::inactivate_activate_dept('site' => $dept->{'site'}, 'dept' => $dept_id, 'gotextel' => 'Y');
my $dept_info = IBEX::Department::get_dept({'site' => $dept->{'site'}, 'dept' => $dept_id});
is($dept_info->{$dept_id}->{'status'}, IBEX::Department::ACTIVE(), "Department was re-activated");

IBEX::Department::inactivate_activate_dept('site' => $dept->{'site'}, 'dept' => $dept_id, 'inactivate' => 1);
_add_rv_history();
my $ret = IBEX::Department::delete_dept($dept);
like($ret, qr/\S/, 'Errors encountered when attempting to delete a department with ResourceView history');
like($ret, qr/\Q$dept->{'name'}\E.+ResourceView history/i, 'Error message mentions full department name and that department has ResourceView history');

# Test get_reached_maxdepts
ok(!IBEX::Department::get_reached_maxdepts($SITE), "Site has not yet reached its maximum number of departments");
set_field('org', "site=$SITE", 'maxdepts', 1);
ok(IBEX::Department::get_reached_maxdepts($SITE), "Site has now reached its maximum number of departments");
set_field('org', "site=$SITE", 'maxdepts', 30);

# Now add a ward to this department and make sure the delete won't work
# because of the ward.
my $audits = audit_count();
my $log_size = (-s $log_file);
$DB->execute('DELETE FROM bbtrx WHERE site=? AND dept=?', @{$dept}{'site','dept'});
my %ward = %{$dept};
$ward{'type'} = IBEX::Ward::HOLDING_AREA();
$ward{'name'} = 'Test Ward';
$ward{'ward'} = 'WTST';
$ward{'status'} = IBEX::Ward::ACTIVE();
ok(!IBEX::Ward::add_ward(\%ward), "Added test ward to department");
my $ret = IBEX::Department::delete_dept($dept);
like($ret, qr/\S/, 'Errors encountered when attempting to delete a department with wards');
like($ret, qr/delete all areas.+/i, 'Error message mentions need to delete wards in department');

# Test changing the name of the department
my $new_name = 'D Test';
$dept->{'new_name'} = $dept->{'name'};
$dept->{'current_name'} = $new_name;
my $ret = IBEX::Department::update_dept($dept);
like($ret, qr/\S/, 'Errors encountered when attempting to change department name when name already exists');
like($ret, qr/description already exists/i, 'Error message mentions that department name already exists');

$dept->{'new_name'} = $new_name;
$dept->{'current_name'} = $dept->{'name'};
ok(!IBEX::Department::update_dept(%{$dept}), 'No errors encountered when changing department name');
my $dept_info = IBEX::Department::get_dept({'site' => $SITE, 'dept' => $dept_id})->{$dept_id};
is($dept_info->{'name'}, $new_name, "New department name set properly");

$dept->{'new_name'} .= 'A';
$test_user = 25;
$dept->{'user'} = $test_user;
ok(!IBEX::Department::update_dept(%{$dept}), 'No errors encountered when changing department name again');
my $dept_info = IBEX::Department::get_dept({'site' => $SITE, 'dept' => $dept_id})->{$dept_id};
is($dept_info->{'name'}, $dept->{'new_name'}, "New department name set properly");
is($dept_info->{'user_change'}, $test_user, "Change attributed to provided user");

# Force an update failure and check it.
{
  my ($failure, $type);
  local *IBEX::Utils::dtfl = sub {
    $failure = 1; 
  };
  local *IBEX::Utils::wlr = sub {
    $type = shift;    
  };
  $dept->{'new_name'} = 'This is a super duper long name! It will fail!';
  IBEX::Department::update_dept(%{$dept});
  ok($failure, "IBEX::Utils::dtfl() called by SQL failure");
  is($type, 'F', 'IBEX::Utils::wlr() called with expected type on SQL failure');
};

# Finally, we can delete the ward and department
ok(!IBEX::Ward::delete_ward(\%ward), "Removed test ward from department");
ok(!IBEX::Department::delete_dept($dept), "Removed test department");
cmp_ok(audit_count(), '>', $audits, "Department delete audit entry created when Extelligence is on");
cmp_ok((-s $log_file), '>', $log_size, "Department delete information written to $log_file");

sub audit_count {
  my $audit_sql = 'SELECT COUNT(*) AS cnt FROM etl_beds_audit WHERE site=? AND dept=?';
  return $DB->select_row($audit_sql, @{$dept}{'site','dept'})->{'cnt'};  
}

sub cleanup {
  foreach my $tbl ('dept','bbdep','etl_beds_audit','bbtrx') {
    $DB->execute("DELETE FROM $tbl WHERE site=? AND dept=?", @{$dept}{'site','dept'});
  }

  unlink $log_file;
  rename($log_file_backup, $log_file) if (-e $log_file_backup);
}

sub _add_rv_history {
  my $history = {
    'res44' => '',
    'ctr3' => '1',
    'ctr44' => '0',
    'ctr12' => '0',
    'res34' => '',
    'res33' => '',
    'mins' => '0',
    'ctr5' => '0',
    'res13' => '',
    'ctr11' => '0',
    'res12' => '',
    'res11' => '',
    'ctr31' => '0',
    'res42' => '',
    'ctr19' => '0',
    'res20' => '',
    'res46' => '',
    'res40' => '',
    'res43' => '',
    'ctr45' => '0',
    'ctr46' => '0',
    'ctr42' => '0',
    'ctr10' => '0',
    'ctr32' => '0',
    'res41' => '',
    'res8' => '',
    'res1' => '',
    'ctr43' => '0',
    'ctr34' => '0',
    'ctr23' => '0',
    'ctr8' => '0',
    'trxdate' => '20030724152109',
    'ctr0' => '10',
    'ctr33' => '0',
    'color' => '40g',
    'res36' => '',
    'ctr24' => '0',
    'thrudate' => '',
    'ctr20' => '0',
    'ctr6' => '0',
    'res27' => '',
    'ctr16' => '0',
    'res30' => '',
    'assessment' => '0|Staff to Census|0&1|Staff to Census|0&2',
    'res26' => '',
    'ctr4' => '0',
    'ctr13' => '0',
    'res4' => '',
    'ctr14' => '0',
    'ctr27' => '0',
    'cmt' => ' ',
    'ctr37' => '0',
    'ctr9' => '0',
    'res25' => '',
    'ctr38' => '0',
    'ctr29' => '0',
    'ctr28' => '0',
    'site' => $SITE,
    'res19' => '',
    'ctr18' => '0',
    'res31' => '',
    'res28' => '',
    'res17' => '',
    'res7' => '',
    'ctr15' => '0',
    'ctr26' => '0',
    'res29' => '',
    'res47' => '',
    'ctr25' => '0',
    'res14' => '',
    'trxday' => '4',
    'ctr40' => '0',
    'ctr39' => '0',
    'ctr7' => '0',
    'ctr30' => '0',
    'res3' => '',
    'ctr36' => '0',
    'res39' => '',
    'res5' => '',
    'ctr41' => '0',
    'res38' => '',
    'ctr17' => '0',
    'res9' => '',
    'ctr47' => '0',
    'dept' => $dept_id,
    'ctr22' => '0',
    'res37' => '',
    'res15' => '',
    'res6' => '',
    'res22' => '',
    'res45' => '',
    'res10' => '',
    'res16' => '',
    'res18' => '',
    'ctr1' => '7',
    'res32' => '',
    'usr' => '166',
    'res35' => '',
    'res21' => '',
    'ctr35' => '0',
    'res0' => 'g',
    'ctr2' => '0',
    'pts' => '0',
    'res2' => '',
    'res24' => '',
    'res23' => '',
    'ctr21' => '0',
  };
  table_insert('bbtrx', $history);
}