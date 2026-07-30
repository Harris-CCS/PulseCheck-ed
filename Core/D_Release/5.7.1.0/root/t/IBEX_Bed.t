# Automated tests for the IBEX::Bed module
use strict;

use Test::More 'no_plan';
use TestMethods;

use_ok('IBEX::AUTH');
use_ok('IBEX::Bed');
use_ok('IBEX::DB');
use_ok('IBEX::EMR');
use_ok('IBEX::Department');
use_ok('IBEX::Time');
use_ok('IBEX::Transaction');
use_ok('IBEX::Utils');
use_ok('IBEX::Ward');

require_ok('lib34.ibx');

END { cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT}     = sub { exit; };
$SIG{BREAK}   = sub { exit; };
$SIG{TERM}    = sub { exit; };

my $DB = IBEX::DB->create();
my $SITE = 255;
my $IBEX = IBEX::Time::timestamp();
my $dummy_user = $IBEX::AUTH::USER = 9999;
my $spec_user = 20;
my $dept_id = 'ED';
my @files;

my $pat = get_test_patient({'site' => $SITE, 'ibex' => $IBEX})->get_all_fields();

my $bed = {
  'dept' => $dept_id,
  'ward' => 'DEF',
  'site' => $SITE,
};

my $user = $DB->select_row('SELECT * FROM drs WHERE site=? AND status=?', $SITE, 'A');

my $dept = {
  'dept'   => $dept_id,
  'site'   => $SITE,
  'status' => IBEX::Department::ACTIVE(),
  'name'   => 'Emergency',
  'user'   => $dummy_user,
  'date'   => '',
};

my $res = $DB->select_row('SELECT * FROM dept WHERE dept=? AND site=?', @{$dept}{'dept','site'});
unless($res->{'dept'}) {
  table_insert('dept', $dept);
}

my $ward = {
  'dept' => $dept_id,
  'ward' => 'ED',
  'site' => $SITE,
  'status' => IBEX::Ward::ACTIVE(),
  'type'   => IBEX::Ward::AREA(),
  'name'   => 'ED',
  'user'   => $dummy_user,
  'date'   => '',
};
$res = $DB->select_row('SELECT * FROM ward WHERE dept=? AND ward=? AND site=?', @{$ward}{'dept','ward','site'});
unless($res->{'ward'}) {
  table_insert('ward', $ward);
}
$ward->{'ward'} = 'FT';
$ward->{'name'} = 'Fast Track Waiting';
$res = $DB->select_row('SELECT * FROM ward WHERE dept=? AND ward=? AND site=?', @{$ward}{'dept','ward','site'});
unless($res->{'ward'}) {
  table_insert('ward', $ward);
}

# Test adding/getting a bed
my $start_count = audit_count();
my $bed_name_1 = 'GHI';
$bed->{'bed'} = $bed_name_1;
set_field('org', "site=$SITE", 'gotextel', 'N');
ok(!IBEX::Bed::add_bed($bed), 'No errors encountered when adding test bed');
like(IBEX::Bed::add_bed(%{$bed}), qr/\S/, 'Message returned when adding a bed failed because it already exists');
is(audit_count(), $start_count, 'No bed audit record created when site is not using Extelligence');

my $bed_info = IBEX::Bed::get_bed($bed);
my $bed_key = join('|', @{$bed}{'dept','ward','bed'});
ok(exists $bed_info->{$bed_key}, 'get_bed() returned recently-added bed');
my $info = $bed_info->{$bed_key};
foreach(keys(%{$bed})) {
  is($bed->{$_}, $info->{$_}, "Provided bed data '$_' stored properly");
}
is($info->{'status'}, IBEX::Bed::EMPTY(), 'New bed defaulted to empty status');
is($info->{'user'}, $IBEX::AUTH::USER, 'New bed defaulted to being creatd by user in $IBEX::AUTH::USER');

# Make sure we can match the bed when specifying statuses to pull back
my %get_info = %{$bed};
$get_info{'status'} = [IBEX::Bed::EMPTY(), IBEX::Bed::AMBULANCE()];
my $bed_info = IBEX::Bed::get_bed(%get_info);
ok(exists $bed_info->{$bed_key}, 'get_bed() returned recently-added bed when status list was specified');

# Or exclude the bed
$get_info{'status'} = IBEX::Bed::AMBULANCE();
my $bed_info = IBEX::Bed::get_bed(%get_info);
ok(!exists $bed_info->{$bed_key}, 'get_bed() did not find bed when bed status did not match status in arguments');

# And exclude invalid statuses from the search
$get_info{'status'} = ' ';
my $bed_info = IBEX::Bed::get_bed(%get_info);
ok(exists $bed_info->{$bed_key}, 'get_bed() returned recently-added bed when status was specified but invalid');

# Check etl_beds_audit insert with Extelligence turned on. Also test some
# provided values for arguments
my $bed_name_2 = $bed_name_1 . 'Z';
set_field('org', "site=$SITE", 'gotextel', 'Y');
$bed->{'bed'} = $bed_name_2;
$bed->{'user'} = $spec_user;
$bed->{'status'} = IBEX::Bed::AMBULANCE();

ok(!IBEX::Bed::add_bed($bed), 'No errors encountered when adding a second test bed');
my $new_count = audit_count();
cmp_ok($new_count, '>', $start_count, 'Bed audit record created when site is using Extelligence');
my $bed_info = IBEX::Bed::get_bed($bed);
my $bed_key = join('|', @{$bed}{'dept','ward','bed'});
my $info = $bed_info->{$bed_key};
is($info->{'user'}, $bed->{'user'}, 'New bed marked as being created by user specified in arguments');
is($info->{'status'},  $bed->{'status'}, 'New bed added with status specified in arguments');

# Add another bed, make sure 'gotextel' in arguments is followed, regardless of actual site 
# setting.
my $bed_name_3 = $bed_name_2 . 'A';
$bed->{'bed'} = $bed_name_3;
$bed->{'gotextel'} = 'N';
ok(!IBEX::Bed::add_bed($bed), 'No errors encountered when adding a third test bed');
ok(!audit_count(), 'Bed audit record NOT created when arguments claim site is not using Extelligence');

# Make sure we get back multiple entries from get_bed at this point.
delete $get_info{'bed'};
my $bed_info = IBEX::Bed::get_bed(\%get_info);
cmp_ok(keys(%{$bed_info}), '>', 1, 'Excluding bed from get_bed() returned multiple dept/ward matches');

# Test bed class and status name routines
like(IBEX::Bed::bed_class(IBEX::Bed::AMBULANCE()), qr/\S/, 'bed_class() for Ambulance returned something');
unlike(IBEX::Bed::bed_class('FOO'), qr/\S/, 'bed_class() for invalid status returned nothing');

like(IBEX::Bed::bed_status_name(IBEX::Bed::AMBULANCE()), qr/\S/, 'bed_status_name() for Ambulance returned something');
unlike(IBEX::Bed::bed_status_name('FOO'), qr/\S/, 'bed_status_name() for invalid status returned nothing');

# Test deleting a bed
$bed->{'bed'} = $bed_name_3;
my $bed_sql = 'SELECT * FROM bed WHERE site=? AND dept=? AND ward=? AND bed=?';
ok(!IBEX::Bed::delete_bed($bed), 'No errors encountered when deleting unoccupied test bed');
my $res = $DB->select_row($bed_sql, @{$bed}{'site','dept','ward','bed'});
ok(!%{$res}, 'Bed no longer exists in the database');

$bed->{'bed'} = $bed_name_2;
my $update_info = {
  'bed'  => $bed->{'bed'},
  'dept' => $bed->{'dept'},
  'ward' => $bed->{'ward'}, 
};
set_field('pat', "site=$SITE AND ibex='$IBEX'", $update_info);
like(IBEX::Bed::delete_bed(%{$bed}), qr/\S/, 'Errors encountered when attempting to delete occupied test bed');
my $res = $DB->select_row($bed_sql, @{$bed}{'site','dept','ward','bed'});
ok(%{$res}, 'Bed still exists in the database');

# Test bed updating
my $start_count = audit_count();
delete $bed->{'gotextel'};
set_field('org', "site=$SITE", 'gotextel', 'N');
$bed->{'new_status'} = IBEX::Bed::INACTIVE();
ok(IBEX::Bed::update_bed($bed), 'No errors encountered when updating bed to inactive');
my $res = $DB->select_row($bed_sql, @{$bed}{'site','dept','ward','bed'});
is($res->{'status'}, $bed->{'new_status'}, 'Bed information updated in database');
is($res->{'user_change'}, $bed->{'user'}, 'Update user stored in database');
is(audit_count(), $start_count, 'Bed audit record not created when site is not using Extelligence');

# No update values provided should do nothing
delete $bed->{'new_status'};
ok(!IBEX::Bed::update_bed(%{$bed}), 'Nothing done by update_bed() when no updates provided');

# Turn on Extelligence and make the bed empty - check for an audit entry
delete $bed->{'user'};
$bed->{'gotextel'} = 'Y';
$bed->{'new_status'} = IBEX::Bed::EMPTY();
ok(IBEX::Bed::update_bed($bed), 'No errors encountered when updating bed to empty');
my $res = $DB->select_row($bed_sql, @{$bed}{'site','dept','ward','bed'});
is($res->{'status'}, $bed->{'new_status'}, 'Bed information updated in database');
is($res->{'user_change'}, $IBEX::AUTH::USER, 'Update user stored in database');
my $new_count = audit_count();
cmp_ok($new_count, '>', $start_count, 'Bed audit record created when site is using Extelligence');

# Switch back to inactive
$bed->{'new_status'} = IBEX::Bed::INACTIVE();
ok(IBEX::Bed::update_bed($bed), 'No errors encountered when updating bed to empty');
my $res = $DB->select_row($bed_sql, @{$bed}{'site','dept','ward','bed'});
is($res->{'status'}, $bed->{'new_status'}, 'Bed information updated in database');
my $updated_count = audit_count();
cmp_ok($updated_count, '>', $new_count, 'Bed audit record created when site is using Extelligence');

# Without a status change, an Extelligence audit should not be created.
delete $bed->{'new_status'};
$bed->{'new_comment'} = 'FOO!';
ok(IBEX::Bed::update_bed($bed), 'No errors encountered when updating bed to empty');
my $res = $DB->select_row($bed_sql, @{$bed}{'site','dept','ward','bed'});
is($res->{'comment'}, $bed->{'new_comment'}, 'Bed information updated in database');
is(audit_count(), $updated_count, 'Bed audit record not created when site is using Extelligence but status was not changed');

# Test bed HTML retrieval
my $html = IBEX::Bed::get_beds_html($bed);
like($html, qr/\S/, 'Got some bed drop down HTML from a hashref'); # TODO: Can we test this better?
$html = IBEX::Bed::get_beds_html(%{$bed});
like($html, qr/\S/, 'Got some bed drop down HTML from a hash');

# Test patient transfers
$DB->execute('UPDATE pat SET dept=? WHERE site=? AND ibex=?', $dept->{'dept'}, $pat->{'site'}, $IBEX);
$bed->{'new_status'} = IBEX::Bed::EMPTY();
IBEX::Bed::update_bed($bed);
my $org = $DB->select_row('SELECT * FROM org WHERE site=?', $pat->{'site'});
$org->{'gottriadt'} = 'N';
my $pat_sql = 'SELECT dept,ward,ward2,bed,ibex,site FROM pat WHERE site=? AND ibex=?';
my $location = $DB->select_row($pat_sql, @{$pat}{'site','ibex'});
$location->{'org'} = $org;

# Cannot transfer into occupied location
my $loc_name = $dept->{'name'} . ' - ' . $bed->{'ward'} . ' - ' . $bed->{'bed'};
my $ret = IBEX::Bed::transfer_patient($location);
like($ret, qr/\S/, "Transfer failed when location is already occupied and not sharing");
like($ret, qr/\Q$loc_name/, "Full location name included in error message");
like($ret, qr/already occupied/i, "Error message mentions that location is already occupied");

# Cannot transfer into inactive location
$bed->{'new_status'} = IBEX::Bed::INACTIVE();
IBEX::Bed::update_bed($bed);
my $ret = IBEX::Bed::transfer_patient($location);
like($ret, qr/\S/, "Transfer failed when location is not available (inactive)");
like($ret, qr/\Q$loc_name/, "Full location name included in error message");
like($ret, qr/not available/i, "Error message mentions that location is not available");

my $dir = $location->{'org'}->{'root'} . 'link\\tri';
IBEX::Utils::create_directory($dir);
@files = (
  $dir . '\\A02' . $location->{'ibex'} . '.txt',
  $dir . '\\88_' . $location->{'ibex'},
);
unlink @files;
my $trx_select = 'SELECT ibex FROM trx WHERE ibex=? AND site=? AND type=? AND service=?';
my $exist_trx_entry = $DB->select_row($trx_select, @{$pat}{'ibex', 'site'}, 'S', '10');

# Initially tri files should not be created
$location->{'share'} = 'Y';
$bed->{'new_status'} = IBEX::Bed::EMPTY();
IBEX::Bed::update_bed($bed);
my $ret = IBEX::Bed::transfer_patient($location);
ok(!$ret, "No errors encountered when transferring patient and sharing bed");
my $new_trx = $DB->select_row($trx_select, @{$pat}{'ibex', 'site'}, 'S', '10');
ok(!keys %{$new_trx}, "No trx entry created because patient started in a bed");
foreach(@files) {
  ok(!-e $_, "File $_ not created when gottriadt<>Y");
}

# Now tri files should be created
$location->{'org'}->{'gottriadt'} = 'Y';
$location->{'user'} = $dummy_user;
my $ret = IBEX::Bed::transfer_patient(%{$location});
ok(!$ret, "No errors encountered when transferring patient and sharing bed");
foreach(@files) {
  ok(-e $_, "File $_ created when gottriadt=Y");
}
unlink @files;

# Force failure
delete $location->{'ibex'};
my $ret = IBEX::Bed::transfer_patient(%{$location});
like($ret, qr/\S/, "Error encountered when attempting to transfer without ibex number");
like($ret, qr/Transaction.+not able to be recorded/i, "Error message mentions transaction failure");

# Now holding the bed, but first the patient is already in the area
$location->{'ibex'} = $pat->{'ibex'};
$location->{'hold_bed'} = 'Y';
delete $location->{'bed'};
set_field('pat', "site=$pat->{'site'} AND ibex='$pat->{'ibex'}'", 'bed', '');
my $ret = IBEX::Bed::transfer_patient(%{$location});
like($ret, qr/\S/, "Error encountered when attempting to hold for patient already in holding");
like($ret, qr/This patient is already in/i, "Error message mentions patient already being located in area");

# Now hold will work
$location->{'ward'} = 'FT';
my $ret = IBEX::Bed::transfer_patient(%{$location});
ok(!$ret, "No errors encountered when attempting to hold for patient");
my $res = $DB->select_row($pat_sql, @{$pat}{'site','ibex'});
is($res->{'ward2'}, $location->{'ward'}, 'pat.ward2 set when holding');

# Now return the patient
delete $location->{'hold_bed'};
$location->{'return'} = 'Y';
my $ret = IBEX::Bed::transfer_patient($location);
ok(!$ret, "No errors encountered when attempting to return patient to bed");
my $res = $DB->select_row($pat_sql, @{$pat}{'site','ibex'});
ok(!$res->{'ward2'}, 'pat.ward2 cleared when returning');

# Now try to transfer to an area that does not exist
delete $location->{'return'};
$location->{'ward'} = 'FOO';
my $ret = IBEX::Bed::transfer_patient($location);
like($ret, qr/\S/, "Error encountered when attempting to transfer to a ward that does not exist");
like($ret, qr/\Q$dept->{'name'}\E.+is not a valid location/i, "Error message mentions location not being valid");

# Now the transfer should work
$location->{'ward'} = 'FT';
my $ret = IBEX::Bed::transfer_patient($location);
ok(!$ret, "No errors encountered when attempting to transfer to a valid area");
my $res = $DB->select_row($pat_sql, @{$pat}{'site','ibex'});
is($res->{'ward'}, $location->{'ward'}, "Proper pat.ward value stored in database");

# Now test trx entry for first time transfer to a bed. 
# First it will fail because of a missing ibex number
delete $location->{'ibex'};
$location->{'ward'} = $bed->{'ward'};
$location->{'dept'} = 'ED';
$location->{'bed'} = $bed_name_2;
set_field('pat', "site=$pat->{'site'} AND ibex='$pat->{'ibex'}'", 'bed', '');
$DB->execute('DELETE FROM trx WHERE ibex=? AND site=? AND type=? AND service=?', @{$pat}{'ibex','site'}, 'S', '10');
my $ret = IBEX::Bed::transfer_patient($location);
like($ret, qr/\S/, "Error encountered when attempting to transfer to a bed without providing ibex number");
like($ret, qr/Transaction.+was not able to be recorded/i, "Error message mentions transaction failure");

# Failure from trx losecs failure
{
  local *IBEX::Transaction::add_transaction = sub {  
    my ($db, $site, $IBEX, $user, $info, $data) = @_;
    if ($data->{'name'} =~ /^Transfer to/i) {
      return 0;
    }
    return 1;
  };
  
  $location->{'ibex'} = $pat->{'ibex'};
  my $ret = IBEX::Bed::transfer_patient($location);
  like($ret, qr/\S/, "Error encountered when attempting to transfer to a bed and trx insert fails");
  like($ret, qr/Transaction.+was not able to be recorded/i, "Error message mentions transaction failure");
}

# Now the transfer should work
my $ret = IBEX::Bed::transfer_patient($location);
ok(!$ret, "No errors encountered when transferring to a bed for the first time");

# Test chart writes for transfers
my @tests = (
  {'start'   => 'Triage', 'newdept' => 'ED',      'newward' => 'ED', 'newbed' => '05'},
  {'remove'  => 1,        'olddept' => 'ED',      'oldward' => 'ED', 'oldbed' => '06'},
  {'return'  => 'Y',      'olddept' => 'ED',      'oldward' => 'ED', 'oldbed' => '07'},
  {'return'  => 'Y',      'olddept' => 'ED',      'oldward' => 'ED', 'newbed' => '10'},  
  {'start'   => 'Triage', 'newdept' => 'FOOBAR!', 'newward' => 'ED', 'newbed' => '05'},
  {'olddept' => 'ED',     'newdept' => 'ED',      'oldward' => 'ED', 'newward' => 'ED', 'oldbed' => '05', 'newbed' => '06'},
  {'olddept' => 'ED',     'newdept' => 'ED',      'oldward' => 'ED', 'newward' => 'FT', 'oldbed' => '06', 'hold_bed' => 'Y'},  
);

my $EMR = IBEX::EMR->new($SITE, $IBEX, { 'for_writing' => 1 });
my $chart = $EMR->{'emr_file'};
my $chart_dir = $chart;
$chart_dir =~ s/\d{14}\.txt$//;
IBEX::Utils::create_directory($chart_dir);

foreach(@tests) {
  $_->{'site'} = $SITE;
  my $beds = get_beds($_);
  
  
  my $line = ($_ eq $tests[-1] ? IBEX::Bed::transfer_event(%{$_}) : IBEX::Bed::transfer_event($_));
  my $data = IBEX::EMR::emr_line($line->get_text())->{'data'};
  $data =~ s/^\^c=\s*//;
  
  my $expected;
  my ($dept, $ward, $bed) = @{$_}{'newdept','newward','newbed'};
  if (exists $_->{'olddept'} && !exists $_->{'newdept'}) {
    $dept = $_->{'olddept'};
    $ward = $_->{'oldward'};
    $bed  = $_->{'oldbed'};
  }

  $ward = $beds->{"$dept|$ward"}  if (exists $beds->{"$dept|$ward"});
  $dept = $beds->{$dept} if (exists $beds->{$dept});  
  if ($_->{'hold_bed'}) {
    $dept = $beds->{$_->{'olddept'}} . ' ' . $_->{'oldward'} . ' ' . $_->{'oldbed'} . ' to';
    $bed .= '(Hold Bed)';
  }  
  if ($_->{'return'} && $_->{'newbed'}) {
    $bed .= $_->{'newbed'};
  }
  if ($_->{'olddept'} eq $_->{'newdept'} && $_->{'oldward'} eq $_->{'newward'}) {
    $bed = $_->{'oldbed'} . ' to ' . $_->{'newbed'}; 
  }

  $expected = ($_->{'start'} ? 'Triage to ' : $_->{'remove'} ? 'Removed from ' : $_->{'return'} ? 'Return to ' : '') . $dept . ' ' . $ward . ' ' . $bed;
  $expected =~ s/\s+$//;
  
  is($data, $expected, 'Line for transfer matches expected');
}

sub audit_count {
  my $audit_sql = 'SELECT COUNT(*) AS cnt FROM etl_beds_audit WHERE site=? AND dept=? AND ward=? AND bed=?';
  return $DB->select_row($audit_sql, @{$bed}{'site','dept','ward','bed'})->{'cnt'};  
}

sub cleanup {
  foreach my $tbl ('dept','ward','bed') {
    $DB->execute("DELETE FROM $tbl WHERE site=? AND ([user] IN(?,?,?) OR user_change IN(?,?,?))", $SITE, $dummy_user, $spec_user, $user->{'num'}, $dummy_user, $spec_user, $user->{'num'}); 
  }
  $DB->execute('DELETE FROM etl_beds_audit WHERE site=? AND dept=? AND ward=?', @{$bed}{'site','dept','ward'});
  $DB->execute('DELETE FROM trx WHERE ibex=? AND site=?', @{$pat}{'ibex','site'});
  if (@files) {
    unlink @files;
  }
}

sub get_beds {
  my $trfr = shift;
  
  my $old_dept = IBEX::Department::get_dept({'site' => $SITE, 'dept' => $trfr->{'olddept'}});
  my $new_dept = IBEX::Department::get_dept({'site' => $SITE, 'dept' => $trfr->{'newdept'}});
  my $old_ward = IBEX::Ward::get_ward({'site' => $SITE, 'dept' => $trfr->{'olddept'}, 'ward' => $trfr->{'oldward'}});
  my $new_ward = IBEX::Ward::get_ward({'site' => $SITE, 'dept' => $trfr->{'newdept'}, 'ward' => $trfr->{'newward'}});
  
  my %full_name;
  foreach my $h ($old_dept, $new_dept, $old_ward, $new_ward) {
    foreach my $key (keys %{$h}) {
      $full_name{$key} = $h->{$key}->{'name'};
    }
  }
  
  return \%full_name;  
}