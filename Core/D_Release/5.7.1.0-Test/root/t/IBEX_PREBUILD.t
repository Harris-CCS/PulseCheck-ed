# Test methods in IBEX::PREBUILD/lib23 - Toolbar/My Patients links creation
# library
#
# THIS TEST DOES NOT TEST THE ACTUAL CONTENT OF THE GENERATED FILES TO VERIFY
# PERMISSIONS/SITE SETTING CHANGES (YET).

use strict;
use Test::More 'no_plan';
use Test::Exception;
use_ok('IBEX::DB');
use_ok('IBEX::Utils');
use_ok('IBEX::AUTH');
use_ok('IBEX::Drs');
use_ok('IBEX::Org');
use_ok('IBEX::OrgOptions');
use_ok('IBEX::Permission');
use_ok('IBEX::Permission::Admin');
use_ok('TestMethods');

require_ok('lib23.ibx');

# set test site and user initial's
my $SITE = 255;
my $init = 'TEST';

# set up common scalars
my $DB = IBEX::DB->create();
my $ROOT = $DB->select_row("SELECT root FROM org WHERE site=?", $SITE)->{'root'};
# org table hash ref for test site
my $org = $DB->select_row("SELECT * FROM org WHERE site=?", $SITE);
# org object for test site
my $orgObj = IBEX::Org->new($org);
# drs table hash ref for test user
my $drs = $DB->select_row("SELECT TOP 1 * FROM drs WHERE site=? AND status=?", $SITE, 'A');
# drs object for test user
my $drsObj = IBEX::Drs->new($drs);
# check if test id exists - create if it doesn't
my $id = $DB->select_row("SELECT TOP 1 id FROM idx WHERE site=? AND status=? AND type=? AND id=?", $SITE, 'A', '7', $init)->{'id'};
if ( !$id ) {
  $DB->execute("INSERT INTO idx (type,site,id,status,name) VALUES ('7',$SITE,'$init','A','Test Role')");
  # rewrite the test user's grid file to open up permissions
  my $gridfile = $ROOT . 'inc' . $IBEX::DIR . $org->{ 'rolecs' } . $IBEX::DIR . 'grid' . $init . '.txt';
  open my $gfile,'>'.$gridfile;
  print $gfile 'W' x 120;
  close $gfile;
}
my %drs_orig = %{$drs};
my $USER = $drs->{'num'};
my $type = $drs->{'type'};
# set up roles hash
my %roles = ( 'A' => 'Admin', 'D' => 'Physc', 'N' => 'Nurse', 'S' => 'Assoc', '*TEST' => 'SubRole' );
# define IBEX::AUTH globals for site and user
$IBEX::AUTH::USER_SITE = $SITE;
$IBEX::AUTH::USER = $USER;

my %drs_no_site = %{$drs};
delete $drs_no_site{'site'};

my %org_no_site = %{$org};
delete $org_no_site{'site'};

my $dir = $ROOT . '\\inc\\' . $SITE . '\\';
# set up directory paths for each file type
my @path = ($dir . $USER, $dir . 'toolbar\\' . $USER, $dir . 'gomenu\\' . $USER);
my @path_no_user = ($dir, $dir . 'toolbar\\', $dir . 'gomenu\\');
# set up directory paths for my patients file type
my @mypat_path = ($dir . $USER);
# set up file names
my @files = (['ibex33new.txt',
             'ibex33newpat.txt'],
             ['.txt'],
             ['.txt']
            );
# set up file names for my patient's files
my @mypat_files = (['ibex33new.txt',
                    'ibex33newpat.txt']);

# start with a clean slate
remove_files(\@path, \@files);
ok(no_files(\@path, \@files), 'No link files exist before testing');

# Invalid DB
dies_ok{IBEX::PREBUILD::links('A', $USER)} 'Cannot use an invalid DB handle';
ok(no_files(\@path, \@files), "No link files for user number $USER with invalid DB");

# undef'd USER
ok(IBEX::PREBUILD::links($DB), "links() works without user");
remove_files(\@path, \@files);
ok(no_files(\@path, \@files), 'No link files exist after removal');

# Invalid USER
dies_ok{IBEX::PREBUILD::links($DB, 100000)} "links() does nothing with an invalid user number";
ok(no_files(\@path, \@files), "No link files for user number $USER with invalid user");

# 0 USER
ok(IBEX::PREBUILD::links($DB, 0), "links() works with user 0");
remove_files(\@path, \@files);
ok(no_files(\@path, \@files), 'No link files exist after removal');

# Typical call
my $now = time();
$DB->execute("DELETE FROM ath WHERE usr=$USER");
my $SessRand = IBEX::Utils::crand( 32 );
$DB->execute("INSERT INTO ath VALUES('$SessRand',$USER,'127.0.0.1','$now','Y')");
$DB->execute("UPDATE drs SET lastlogin=$now WHERE num=$USER");
ok(IBEX::PREBUILD::links($DB, $USER), "links() works with typical call");
ok(all_files(\@path, \@files), "Created link files for user number $USER");
remove_files(\@path, \@files);

# invalid drs
ok(IBEX::PREBUILD::links($DB, $USER, []), "links() works with drs parameter of improper type");
ok(all_files(\@path, \@files), "Created link files for user number $USER");
remove_files(\@path, \@files);

# Valid drs ref without site
ok(IBEX::PREBUILD::links($DB, $USER, \%drs_no_site), "links() works when drs hashref doesn't have a site");
ok(no_files(\@mypat_path, \@mypat_files), "No mypat files created");

# No org ref
ok(IBEX::PREBUILD::links($DB, $USER, $drs), "links() works without org hashref parameter");
ok(all_files(\@path, \@files), "Created link files for user number $USER");
remove_files(\@path, \@files);

# Valid org ref without site
ok(IBEX::PREBUILD::links($DB, $USER, $drs, \%org_no_site), "links() works when org hashref doesn't have a site");
ok(all_files(\@path, \@files), "Created link files for user number $USER");
remove_files(\@path, \@files);

# Valid org ref without drs ref
ok(IBEX::PREBUILD::links($DB, $USER, undef, $org), "links() works when org hashref but not drs hash ref");
ok(all_files(\@path, \@files), "Created link files for user number $USER");
remove_files(\@path, \@files);

# Valid drs obj
ok(IBEX::PREBUILD::links($DB, $USER, $drsObj), "links() works when drs object but not org object");
ok(all_files(\@path, \@files), "Created link files for user number $USER");
remove_files(\@path, \@files);

# Valid org obj
ok(IBEX::PREBUILD::links($DB, $USER, undef, $orgObj), "links() works when org object but not drs object");
ok(all_files(\@path, \@files), "Created link files for user number $USER");
remove_files(\@path, \@files);

# Valid org with CareBridge eq 'Y'
$org->{'opts'} = substr($org->{'opts'},0,IBEX::OrgOptions::CAREBRIDGE()) . IBEX::OrgOptions::YES() . substr($org->{'opts'},IBEX::OrgOptions::CAREBRIDGE()+1);
ok(IBEX::PREBUILD::links($DB, $USER, $drs, $org), "links() works with CareBridge option");
ok(all_files(\@path, \@files), "Created link files for user number $USER");
remove_files(\@path, \@files);

# Valid org with CallInSort eq 'N'
$org->{'opts'} = substr($org->{'opts'},0,IBEX::OrgOptions::CALL_IN_SORT()) . IBEX::OrgOptions::NO() . substr($org->{'opts'},IBEX::OrgOptions::CALL_IN_SORT()+1);
ok(IBEX::PREBUILD::links($DB, $USER, $drs, $org), "links() works wo CallInSort option");
ok(all_files(\@path, \@files), "Created link files for user number $USER");
remove_files(\@path, \@files);

# Valid drs with PhysicianChart eq 'W' and NurseChart eq 'W'
$drs->{'grid'} = 'WW' . substr($drs->{'grid'},2);
ok(IBEX::PREBUILD::links($DB, $USER, $drs, $org), "links() works with charting perms 'WW'");
ok(all_files(\@path, \@files), "Created link files for user number $USER");
remove_files(\@path, \@files);

# Valid drs with PhysicianChart eq 'X' and NurseChart eq 'X'
$drs->{'grid'} = 'XX' . substr($drs->{'grid'},2);
ok(IBEX::PREBUILD::links($DB, $USER, $drs, $org), "links() works with charting perms 'XX'");
ok(all_files(\@path, \@files), "Created link files for user number $USER");
remove_files(\@path, \@files);

# Valid drs with PhysicianChart eq 'W' and NurseChart eq 'X'
$drs->{'grid'} = 'WX' . substr($drs->{'grid'},2);
ok(IBEX::PREBUILD::links($DB, $USER, $drs, $org), "links() works with charting perms 'WX'");
ok(all_files(\@path, \@files), "Created link files for user number $USER");
remove_files(\@path, \@files);

# Valid drs with PhysicianChart eq 'X' and NurseChart eq 'W'
$drs->{'grid'} = 'XW' . substr($drs->{'grid'},2);
ok(IBEX::PREBUILD::links($DB, $USER, $drs, $org), "links() works with charting perms 'XW'");
ok(all_files(\@path, \@files), "Created link files for user number $USER");
remove_files(\@path, \@files);
$drs = \%drs_orig;

# ORG.gotrx eq 'Y'
# also collect file size data for comparison
$org->{'gotrx'} = 'Y';
ok(IBEX::PREBUILD::links($DB, $USER, $drs, $org), "links() works with all correct parameters");
ok(all_files(\@path, \@files), "Created link files for user number $USER");
my $start_sizes = file_sizes(\@path, \@files);
remove_files(\@path, \@files);

# ORG.gotrx ne 'Y'
# collect file size data for comparison to previous test
# expect that file sizes will now be different
$org->{'gotrx'} = 'N';
ok(IBEX::PREBUILD::links($DB, $USER, $drs, $org), "links() works with all correct parameters");
ok(all_files(\@path, \@files), "Created link files for user number $USER");
my $new_file_sizes = file_sizes(\@path, \@files);
my $changed;
foreach(keys(%{$start_sizes})) {
  $changed++ if ($start_sizes->{$_} != $new_file_sizes->{$_});
}
ok($changed, "At least one link file changed size when org.gotrx was changed");
remove_files(\@path, \@files);

# Test delete_user_tb_files
ok(IBEX::PREBUILD::links($DB, $USER, $drs, $org), "links() works with all correct parameters");
ok(all_files(\@path, \@files), "Created link files for user number $USER");

# Test parameter input failure cases
# no user
ok(!IBEX::PREBUILD::delete_user_tb_files($ROOT, $SITE), "delete_user_tb_files() works without user");
ok( -e $dir . 'toolbar\\' . $USER . '.txt', "toolbar file not deleted");

# no site
ok(!IBEX::PREBUILD::delete_user_tb_files($ROOT, undef, $USER ), "delete_user_tb_files() works without site");
ok( -e $dir . 'toolbar\\' . $USER . '.txt', "toolbar file not deleted");

# no root
ok(!IBEX::PREBUILD::delete_user_tb_files( undef, $SITE, $USER ), "delete_user_tb_files() works without root");
ok( -e $dir . 'toolbar\\' . $USER . '.txt', "toolbar file not deleted");

# Test individual file deletion cases
# flag set to 0
ok(!IBEX::PREBUILD::delete_user_tb_files($ROOT, $SITE, $USER, 0), "delete_user_tb_files() works when deleting toolbar file");
ok( (!-e $dir . 'toolbar\\' . $USER . '.txt' and
     !-e $dir . 'gomenu\\' . $USER . '.txt'), "toolbar files deleted");

# flag set to toolbar
ok(IBEX::PREBUILD::links($DB, $USER, $drs, $org), "links() works with all correct parameters");
ok(all_files(\@path, \@files), "Created link files for user number $USER");
ok(!IBEX::PREBUILD::delete_user_tb_files($ROOT, $SITE, $USER, IBEX::Toolbar::Constants::TB_FILE_NUM() ), "delete_user_tb_files() works when deleting toolbar file");
ok( !-e $dir . 'toolbar\\' . $USER . '.txt', "toolbar file deleted");

# flag set to Go menu
ok(!IBEX::PREBUILD::delete_user_tb_files($ROOT, $SITE, $USER, IBEX::Toolbar::Constants::GO_FILE_NUM() ), "delete_user_tb_files() works when deleting gomenu file");
ok( !-e $dir . 'gomenu\\' . $USER . '.txt', "toolbar file deleted");
remove_files(\@path, \@files);

# Test get_logged_in_users
# First test all roles
ok(my $user_ref = IBEX::PREBUILD::get_logged_in_users($DB, $SITE), "called get_logged_in_users() successfully");
my $found_me = 0;
foreach ( @{$user_ref} ) {
  if ( $_->{'num'} == $USER ) {
    $found_me = 1;
    last;
  }
}
ok( $found_me, "Found the user through get_logged_in_users()" );

# next test specific role
ok($user_ref = IBEX::PREBUILD::get_logged_in_users($DB, $SITE, $type), "called get_logged_in_users() with $roles{$type} role");
$found_me = 0;
foreach ( @{$user_ref} ) {
  if ( $_->{'num'} == $USER ) {
    $found_me = 1;
    last;
  }
}
ok( $found_me, "Found the user through get_logged_in_users()" );

# next test invalid role
ok($user_ref = IBEX::PREBUILD::get_logged_in_users($DB, $SITE, 'X'), "called get_logged_in_users() with unknown role");
$found_me = 0;
foreach ( @{$user_ref} ) {
  if ( $_->{'num'} == $USER ) {
    $found_me = 1;
    last;
  }
}
ok( $found_me, "Found the user through get_logged_in_users()" );

# test all role types
foreach my $role (keys %roles) {
  next if $role eq $type;
  my $rawRole = $role;
  my $where = '';
  my $subrole;
  my @roleArr = ( $role );
  if ( substr($role,0,1) eq '*' ) {
    $where = 'AND role=?';
    $subrole = substr($role,1);
    $role = 'S';
    @roleArr = ( $role, $subrole );
  }
  my $num;
  if ( !$subrole ) {
    $num = get_test_user($SITE, $role);
  } else {
    my $res = $DB->select_row("SELECT TOP 1 * FROM drs WHERE site=? AND status=? AND type=? $where", $SITE, 'A', @roleArr);
    $num = $res->{'num'} ? $res->{'num'} : add_test_user_with_role( $DB, $SITE, $init );
  }
  $DB->execute("DELETE FROM ath WHERE usr=$num");
  $SessRand = IBEX::Utils::crand( 32 );
  $DB->execute("INSERT INTO ath VALUES('$SessRand',$num,'127.0.0.1','$now','Y')");
  $DB->execute("UPDATE drs SET lastlogin=$now WHERE num=$num");
  if ( $role eq 'S' ) {

  }
  ok($user_ref = IBEX::PREBUILD::get_logged_in_users($DB, $SITE, $rawRole), "called get_logged_in_users() with $roles{$role} role");
  $found_me = 0;
  foreach ( @{$user_ref} ) {
    if ( $_->{'num'} == $num ) {
      $found_me = 1;
      last;
    }
  }
  ok( $found_me, "Found the user through get_logged_in_users()" );
}

# Test links_all()
my $one_day = time() - 86400;
my @change_users;
my $sql = "SELECT * FROM drs WHERE site=? AND lastlogin > ?";
while (my $res = $DB->select_rows($sql, $SITE, $one_day)) {
  push(@change_users, $res);
}
unless(@change_users) {
  my $new_login = $one_day + 10;
  $DB->execute("UPDATE drs SET lastlogin=? WHERE num=?", $new_login, $drs->{'num'});
  push(@change_users, $drs);
}

# repeat for each user logged in
foreach(@change_users) {
  my $num  = $_->{'num'};
  my @paths = ($dir . $num, $dir . 'toolbar\\' . $num);
  remove_files(\@paths, \@files);
  ok(no_files(\@paths, \@files), "No link files exist for user number $num");
  $DB->execute("DELETE FROM ath WHERE usr=$num");
  IBEX::PREBUILD::links_all($DB, $SITE);
  ok(no_files(\@paths, \@files), "No link files were created because user $num is not in ath");
  my $SessRand = IBEX::Utils::crand( 32 );
  $DB->execute("INSERT INTO ath VALUES('$SessRand',$num,'127.0.0.1','$now','Y')");
  IBEX::PREBUILD::links_all($DB, $SITE);
  ok(!no_files(\@paths, \@files), "A link file was created for user number $num");
}

# links_all() failure cases
# Invalid DB
dies_ok{IBEX::PREBUILD::links_all('A', $SITE)} 'links_all() Cannot use an invalid DB handle';
ok(no_files_all(\@path, \@files, \@change_users), "No link files for user number $USER with invalid DB");

# Invalid site
ok(!IBEX::PREBUILD::links_all($DB, 'Q'), 'links_all() Cannot use an invalid site');
ok(no_files_all(\@path, \@files, \@change_users), "No link files for user number $USER with invalid site");

# Remove fake ath table entries
$DB->execute("DELETE FROM ath WHERE usr IN(" . join(',', ($USER, (map {$_->{'num'}} @change_users))) . ")");

# Call get_logged_in_users without any logged in users
ok(my $liu = IBEX::PREBUILD::get_logged_in_users($DB, $SITE), "called get_logged_in_users() without logged in users");
is(@{$liu}, 0, "No logged in users where found");

# After testing, restore toolbar files for test user
IBEX::PREBUILD::links($DB, $USER);

# remove files - after they were created
sub remove_files {
  my ($paths, $files) = @_;

  my $cnt;
  foreach my $path (@{$paths}) {
    IBEX::Utils::create_directory($path);
    unlink($path . $_) foreach(@{$files->[$cnt]});
    $cnt++;
  }

  return;
}

# check if there are not any files ( 0: some exist, 1: none exist)
sub no_files {
  my ($paths, $files) = @_;

  my $cnt;
  foreach my $path (@{$paths}) {
    foreach (@{$files->[$cnt]}) {
      return 0 if (-e $path . $_);
    }
    $cnt++;
  }

  return 1;
}

# check if there are not any files ( 0: some exist, 1: none exist)
sub no_files_all {
  my ($paths, $files, $users) = @_;

  my $cnt;
  foreach my $user (@{$users}) {
    foreach my $path (@{$paths}) {
      foreach (@{$files->[$cnt]}) {
        return 0 if (-e $path . $user . $_);
      }
      $cnt++;
    }
  }

  return 1;
}

# check if all the expected files exist ( 0: don't exist, 1: do exist)
sub all_files {
  my ($paths, $files) = @_;

  my $cnt;
  foreach my $path (@{$paths}) {
    foreach (@{$files->[$cnt]}) {
      return 0 unless (-e $path . $_);
    }
    $cnt++;
  }

  return 1;
}

# store the file sizes in a hash
sub file_sizes {
  my ($paths, $files) = @_;

  my %sizes;
  my $cnt;
  foreach my $path (@{$paths}) {
    foreach (@{$files->[$cnt]}) {
      if (-e $path . $_) {
        $sizes{$_} = (-s $path . $_);
      }
    }
    $cnt++;
  }

  return \%sizes;
}

# add a test user of a specfic role
sub add_test_user_with_role {
    my $DB   = shift;
    my $site = shift;
    my $init = shift;
    my $type = 'S';

    return if ($DB->select_row("SELECT num FROM drs WHERE site=? AND init=?",$site,$init)->{'num'});

    my $admin = TestMethods::get_admin_user_num($site);
    return if !$admin;
    my $grid = $DB->select_row("SELECT grid FROM drs WHERE site=? AND num=?",$site,$admin)->{'grid'};
    my $perm_obj = IBEX::Permission->new( $grid );
    if ( $perm_obj->get_perm( IBEX::Permission::ASSOCIATES() ) ne IBEX::Permission::WRITE_PERM() ) {
      my $permobj  = IBEX::Permission::Admin->new( $grid );
      $permobj->set_perm( IBEX::Permission::ASSOCIATES(), IBEX::Permission::WRITE_PERM() );
    }

    my $data = $DB->select_row('SELECT generic FROM org WHERE site=?',$site)->{'generic'};
    my ($cookie, $glhawk) = IBEX::AUTH::setcookie('u', $admin, $data);
    $ENV{'HTTP_COOKIE'} = $cookie;
    my %query = (
        't'       => $type,
        'init'    => $init,
        'loginid' => $init,
        'first'   => TestMethods::USER_NAME()->{$type} . $init,
        'last'    => 'Test',
        'tmout'   => 'N',
        'addr1'   => '',
        'addr2'   => '',
        'addr3'   => '',
        'city'    => '',
        'state'   => '',
        'zip'     => '',
        'phone'   => '',
        'fax'     => '',
        'email'   => '',
        'role'    => $init,
    );
    $ENV{'QUERY_STRING'} = join '&', map {"$_=$query{$_}"} keys %query;
    my $path = TestMethods::get_root_root();
    my $run = 'perl -I' . TestMethods::get_root_root() . ' '
              . TestMethods::get_root_root() . 'ibex26.ibx';
    my $next = `$run`;
    if ($next =~ /ibex48/) {
        return $DB->select_row("SELECT * FROM drs WHERE site=? AND init=?",$site,$init);
    }
    return;
}
