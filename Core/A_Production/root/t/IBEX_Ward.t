# Automated tests for the IBEX::Ward module
use strict;

use Test::More 'no_plan';
use TestMethods;

use_ok('IBEX::AUTH');
use_ok('IBEX::Bed');
use_ok('IBEX::DB');
use_ok('IBEX::Department');
use_ok('IBEX::MasterPage');
use_ok('IBEX::Time');
use_ok('IBEX::Utils');
use_ok('IBEX::Ward');

END { cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT}     = sub { exit; };
$SIG{BREAK}   = sub { exit; };
$SIG{TERM}    = sub { exit; };

my $DB = IBEX::DB->create();
my $SITE = 255;
my $dept_id = 'ED';
my $ward_id = 'WTST';
my $USER = 1;
my $IBEX = IBEX::Time::timestamp();

my $log_file = get_root() . 'inc\\' . $SITE .  '\\BedDelete.txt';
my $log_file_backup = $log_file . '.bak';
rename($log_file, $log_file_backup) if (-e $log_file);

my $ward = {
  'site' => $SITE,
  'dept' => $dept_id,
  'ward' => $ward_id,
  'name' => 'W Test',
};

my %bed = %{$ward};
$bed{'bed'} = '01';
$bed{'name'} .= ' Bed';
$bed{'status'} = IBEX::Bed::EMPTY();
IBEX::Bed::add_bed(\%bed);
  
set_field('org', "site=$SITE", {'gotextel' => 'N', 'maxdepts' => 30});
$IBEX::AUTH::MasterPage->user($USER);
$IBEX::AUTH::MasterPage->site($SITE);
my $start_count = audit_count();

# Test adding/getting a ward
ok(!IBEX::Ward::add_ward($ward), 'No errors encountered when adding test ward');
is(audit_count(), $start_count, "No ward audit records created when Extelligence is off");
my $ret = IBEX::Ward::add_ward(%{$ward});
like($ret, qr/\S/, 'Errors encountered when attempting to add a ward that already exists');
like($ret, qr/area already exists/i, 'Error message mentions that area already exists');

my $ward_info = IBEX::Ward::get_ward($ward);
my $key = join('|', @{$ward}{'dept','ward'});
ok(exists $ward_info->{$key}, "Got ward info in return from get_ward()");
foreach ('dept','site','ward','name') {
 is($ward->{$_}, $ward_info->{$key}->{$_}, "Provided ward data '$_' stored properly");
}

# Various types of get_ward tests
my $ward_info = IBEX::Ward::get_ward({'dept' => $ward->{'dept'}, 'ward' => $ward->{'ward'}, 'site' => $ward->{'site'}, 'status' => [IBEX::Ward::INACTIVE()]});
ok(!keys(%{$ward_info}), "Did not find ward when requesting inactive wards but ward is active");

my $ward_info = IBEX::Ward::get_ward({'dept' => $ward->{'dept'}, 'ward' => $ward->{'ward'}, 'site' => $ward->{'site'}, 'status' => [IBEX::Ward::DEFAULT()]});
ok(!keys(%{$ward_info}), "Did not find ward when requesting default wards but ward is active");

my $ward_info = IBEX::Ward::get_ward({'dept' => $ward->{'dept'}, 'ward' => $ward->{'ward'}, 'site' => $ward->{'site'}, 'status' => [IBEX::Ward::ACTIVE()]});
ok(keys(%{$ward_info}), "Found ward when requesting active wards and ward is active");

my $ward_info = IBEX::Ward::get_ward({'dept' => $ward->{'dept'}, 'ward' => $ward->{'ward'}, 'site' => $ward->{'site'}, 'status' => ['F']});
ok(keys(%{$ward_info}), "Found ward info when invalid status was requested - status criteria removed");

my $ward_info = IBEX::Ward::get_ward({'dept' => $ward->{'dept'}, 'ward' => $ward->{'ward'}, 'site' => $ward->{'site'}, 'type' => [IBEX::Ward::HOLDING_AREA()]});
ok(!keys(%{$ward_info}), "Did not find ward info when requesting holding areas but ward is just an area");

my $ward_info = IBEX::Ward::get_ward({'dept' => $ward->{'dept'}, 'ward' => $ward->{'ward'}, 'site' => $ward->{'site'}, 'type' => ['F']});
ok(keys(%{$ward_info}), "Found ward info when invalid type was requested - type criteria removed");

my $ward_info = IBEX::Ward::get_ward({'dept' => $ward->{'dept'}, 'ward' => '', 'site' => $ward->{'site'}});
ok(keys(%{$ward_info}), "Found ward info when empty ward specified");

# Temporarily mark the department as inactive, and make sure get_ward behaves
# properly, not returning the ward when the department is inactive.
$DB->execute('UPDATE dept SET status=? WHERE site=? AND dept=?', IBEX::Department::INACTIVE(), @{$ward}{'site','dept'});
my $ward_info = IBEX::Ward::get_ward('dept' => $ward->{'dept'}, 'ward' => $ward->{'ward'}, 'site' => $ward->{'site'});
ok(!exists $ward_info->{$key}, "Did not get ward back from get_ward when department is inactive and inactives were not requested");

my $ward_info = IBEX::Ward::get_ward('dept' => $ward->{'dept'}, 'ward' => $ward->{'ward'}, 'site' => $ward->{'site'}, 'inactive_dept' => 1);
ok(exists $ward_info->{$key}, "Got ward back from get_ward when department is inactive and inactives were requested");
$DB->execute('UPDATE dept SET status=? WHERE site=? AND dept=?', IBEX::Department::ACTIVE(), @{$ward}{'site','dept'});

# Make sure we cannot delete an active ward
my $ret = IBEX::Ward::delete_ward($ward);
like($ret, qr/\S/, 'Errors encountered when attempting to delete an active ward');
like($ret, qr/cannot delete active area.+\Q$ward->{'name'}/i, 'Error message mentions that area is active and includes name');

# Now inactivate the ward
my $ward_sql = 'SELECT * FROM ward WHERE site=? AND dept=? AND ward=?';
$ward->{'status'} = IBEX::Ward::INACTIVE();
ok(!IBEX::Ward::update_status_ward($ward), 'No errors encountered when inactivating test ward');
my $ward_info = IBEX::Ward::get_ward('site' => $ward->{'site'}, 'dept' => $ward->{'dept'}, 'ward' => $ward->{'ward'});
my $res = $ward_info->{$key};
is($res->{'status'}, IBEX::Ward::INACTIVE(), 'Ward marked as inactive in database');
is($res->{'user_change'}, $IBEX::AUTH::USER, 'Ward inactivation attributed to user in $IBEX::AUTH::USER');

# Now put a patient into this ward and make sure it cannot be deleted
my $pat = get_test_patient({'site' => $SITE, 'ibex' => $IBEX})->get_all_fields();
set_field('pat', "site=$SITE AND ibex='$IBEX'", {'dept' => $ward->{'dept'}, 'ward' => $ward->{'ward'}});
my $ret = IBEX::Ward::delete_ward($ward);
like($ret, qr/\S/, 'Errors encountered when attempting to delete an inactive ward that still has patients');
like($ret, qr/cannot delete occupied beds or beds with ambulance status.+\Q$ward->{'name'}/i, 'Error message mentions that area has patients');

# Now remove that patient but mark a bed as having an ambulance status.
# Still should not be able to delete the bed.
set_field('pat', "site=$SITE AND ibex='$IBEX'", {'dept' => $pat->{'dept'}, 'ward' => $pat->{'ward'}});
$bed{'new_status'} = IBEX::Bed::AMBULANCE();
IBEX::Bed::update_bed(\%bed);
my $ret = IBEX::Ward::delete_ward($ward);
like($ret, qr/\S/, 'Errors encountered when attempting to delete an inactive ward that has ambulance patients');
like($ret, qr/cannot delete occupied beds or beds with ambulance status.+\Q$ward->{'name'}/i, 'Error message mentions that area has ambulance patients');
$bed{'new_status'} = IBEX::Bed::EMPTY();
IBEX::Bed::update_bed(\%bed);

# Now we should be able to delete
ok(!IBEX::Ward::delete_ward(%{$ward}), 'No errors encountered when deleting inactive test ward');
my $ward_info = IBEX::Ward::get_ward('site' => $ward->{'site'}, 'dept' => $ward->{'dept'}, 'ward' => $ward->{'ward'});
ok(!exists $ward_info->{$key}, 'Ward is no longer in the database');

# Now add the ward again but this time try to make it an invalid type, and turn
# on Extelligence
$start_count = audit_count();
my $test_user = 20;
$ward->{'user'} = $test_user;
$ward->{'type'} = 'FOO';
$ward->{'gotextel'} = 'Y';
set_field('org', "site=$SITE", 'gotextel', $ward->{'gotextel'});
$IBEX::AUTH::MasterPage->org($SITE);
ok(!IBEX::Ward::add_ward(%{$ward}), 'No errors encountered when adding a test ward with invalid type');
my $res = $DB->select_row($ward_sql, @{$ward}{'site','dept','ward'});
is($res->{'type'}, IBEX::Ward::AREA(), 'Added ward failed over to "Area" type from invalid type');
is($res->{'user'}, $test_user, 'Provided user number used when adding new ward');
is(audit_count(), $start_count, 'Ward addition audit entry not created when Extelligence is on but ward is not a holding area');

# Inactivate again
$ward->{'type'} = IBEX::Ward::AREA();
$ward->{'status'} = IBEX::Ward::INACTIVE();
ok(!IBEX::Ward::update_status_ward($ward), 'No errors encountered when inactivating test ward');

# Now re-activate the ward
$ward->{'status'} = IBEX::Ward::ACTIVE();
ok(!IBEX::Ward::update_status_ward($ward), 'No errors encountered when re-activating test ward');
my $ward_info = IBEX::Ward::get_ward('site' => $ward->{'site'}, 'dept' => $ward->{'dept'}, 'ward' => $ward->{'ward'});
my $res = $ward_info->{$key};
is($res->{'status'}, IBEX::Ward::ACTIVE(), 'Ward marked as active in database');

# Now make it a holding area and check for an audit entry
$ward->{'status'} = IBEX::Ward::INACTIVE();
$ward->{'type'} = $res->{'type'};
IBEX::Ward::update_status_ward(%{$ward});
IBEX::Ward::delete_ward(%{$ward});
$ward->{'status'} = IBEX::Ward::ACTIVE();
$ward->{'type'} = IBEX::Ward::HOLDING_AREA();
ok(!IBEX::Ward::add_ward(%{$ward}), 'No errors encountered when adding a test holding area');
cmp_ok(audit_count(), '>', $start_count, 'Ward addition audit entry created when Extelligence is on and ward is a holding area');

# Test update_ward
my $new_name = $ward->{'name'} . 'A';
$ward->{'new_name'} = $ward->{'name'};
$ward->{'current_name'} = $new_name;
my $ret = IBEX::Ward::update_ward($ward);
like($ret, qr/\S/, 'Errors encountered when attempting to update ward to a name that already exists');
like($ret, qr/description already exists/i, 'Error message mentions that area already exists');

$test_user = 25;
$ward->{'current_name'} = $ward->{'name'};
$ward->{'new_name'} = $new_name;
$ward->{'user'} = $test_user;
ok(!IBEX::Ward::update_ward(%{$ward}), 'No errors encountered when updating ward to a name that does not exist');
my $ward_info = IBEX::Ward::get_ward('site' => $ward->{'site'}, 'dept' => $ward->{'dept'}, 'ward' => $ward->{'ward'})->{$key};
is($ward_info->{'name'}, $ward->{'new_name'}, 'Ward name updated in database');
is($ward_info->{'user_change'}, $ward->{'user'}, 'Ward marked as being changed by provided user number');

my $test_user_2 = 30;
$ward->{'current_name'} = $ward->{'new_name'} = $ward->{'name'};
$ward->{'user'} = $test_user_2;
ok(!IBEX::Ward::update_ward(%{$ward}), 'No errors encountered when updating ward without any actual changes');
my $ward_info = IBEX::Ward::get_ward('site' => $ward->{'site'}, 'dept' => $ward->{'dept'}, 'ward' => $ward->{'ward'})->{$key};
is($ward_info->{'user_change'}, $test_user, 'Ward not marked as being changed by provided user');

$ward->{'new_name'} .= 'AB';
$ward->{'current_status'} = $ward->{'status'};
$ward->{'new_status'} = IBEX::Ward::DEFAULT();
delete $ward->{'user'};
ok(!IBEX::Ward::update_ward(%{$ward}), 'No errors encountered when updating ward with new status');
my $ward_info = IBEX::Ward::get_ward('site' => $ward->{'site'}, 'dept' => $ward->{'dept'}, 'ward' => $ward->{'ward'})->{$key};
is($ward_info->{'user_change'}, $IBEX::AUTH::USER, 'Ward marked as being changed by user in $IBEX::AUTH::USER');

$ward->{'name'} = $ward->{'current_name'} = $ward->{'new_name'};
$ward->{'current_name'} = 'A';
$ward->{'new_status'} = IBEX::Ward::DEFAULT();
ok(!IBEX::Ward::update_ward(%{$ward}), 'No errors encountered when updating ward with new status');

sub audit_count {
  my $audit_sql = 'SELECT COUNT(*) AS cnt FROM etl_beds_audit WHERE site=? AND dept=? AND ward=?';
  return $DB->select_row($audit_sql, @{$ward}{'site','dept','ward'})->{'cnt'};  
}

sub cleanup {
  foreach my $tbl ('bed','ward','etl_beds_audit') {
    $DB->execute("DELETE FROM $tbl WHERE site=? AND dept=? AND ward=?", @{$ward}{'site','dept','ward'});
  }

  unlink $log_file;
  rename($log_file_backup, $log_file) if (-e $log_file_backup);  
}