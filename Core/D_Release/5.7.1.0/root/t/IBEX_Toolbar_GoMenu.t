# Test methods in IBEX::Toolbar::GoMenu - GoMenu links creation
# library
#
# THIS TEST DOES NOT TEST THE ACTUAL CONTENT OF THE GENERATED FILES TO VERIFY
# PERMISSIONS/SITE SETTING CHANGES (YET).

use strict;
use Test::More 'no_plan';
use Test::Exception;
use TestMethods;

use_ok('IBEX::DB');
use_ok('IBEX::Permission');
use_ok('IBEX::Toolbar');
use_ok('IBEX::Toolbar::GoMenu');
use_ok('IBEX::Utils');
use_ok('IBEX::External_Links');

my $SITE = 255;

# set up common scalars
my $DB = IBEX::DB->create();
my $ROOT = $DB->select_row('SELECT root FROM org WHERE site=?', $SITE)->{'root'};
my $USER = get_test_user($SITE);
my $drs = $DB->select_row('SELECT * FROM drs WHERE num=?', $USER);
my $org = $DB->select_row('SELECT * FROM org WHERE site=?', $SITE);
my $drs_orig = $drs;
my $tb = $drs->{'tb'};
# put user toolbar ids into array
my @tbs = split/,/,$tb;

# add chart link value if needed
if ( !grep { $_ == IBEX::Toolbar::Constants::CHART() } @tbs ) {
  $drs->{'tb'} .= ',' . IBEX::Toolbar::Constants::CHART();
}

# add preview link value if needed - it has javascript!
if ( !grep { $_ == IBEX::Toolbar::Constants::PREVIEW() } @tbs ) {
  $drs->{'tb'} .= ',' . IBEX::Toolbar::Constants::PREVIEW();
}

# add Orders link value to make sure we have a patient-specific link
if ( !grep { $_ == IBEX::Toolbar::Constants::ORDERS() } @tbs ) {
  $drs->{'tb'} .= ',' . IBEX::Toolbar::Constants::ORDERS();
}

my $dir = $ROOT . '\\inc\\' . $SITE . '\\';
my $path = $dir . 'gomenu\\' . $USER;
my $file = '.txt';

# prepare clean slate (no toolbar file)
remove_file($path, $file);
ok(no_file($path, $file), 'No GO menu file exists before testing');

my ($toolbar,$go_html);

## make sure the user has permission to everything when making the toolbar
$drs->{'grid'} = IBEX::Permission::WRITE_PERM() x IBEX::Permission::PERM_GRID_SIZE();

# make Go Menu and validate each item
$toolbar = IBEX::Toolbar->new( $DB, {'drs' => $drs, 'org' => $org} );
is(ref $toolbar, 'IBEX::Toolbar', 'Could create Toolbar object with valid input');
$toolbar->make_user_links();
ok(@{$toolbar->{'user_links'}} > 0, 'Could make user links');
foreach my $link (@{$toolbar->{'user_links'}}) {
    next unless ( ( $link->href =~ /\$\$/ || $link->javascript =~ /\$\$/ || $link->id == IBEX::Toolbar::DCI() )
                   && $link->id != IBEX::Toolbar::MY_PATIENTS() );
    next unless ( substr($link->id, 0, 1) ne 'x' );
    my $href = ($link->id != IBEX::Toolbar::DCI()) ? $link->href : ($link->href . '?p='); 
    my $gm_obj = IBEX::Toolbar::GoMenu->new({'href' => $href, 'display' => $link->display, 'javascript' => $link->javascript});
    is(ref $gm_obj, 'IBEX::Toolbar::GoMenu', 'Could create GoMenu object for ' . $link->display);
    my $html = $gm_obj->get_html;
    my $display = $gm_obj->display;
    like($html, qr/display="${display}"/i, 'get_html() got proper data');
}

# Typical call - chart link test
my $grid = $drs->{'grid'};
# make certain all charting options available for user
$drs->{'grid'} = (IBEX::Permission::WRITE_PERM() x 2) . substr($drs->{'grid'},2);
ok($toolbar = IBEX::Toolbar->new( $DB, {'drs' => $drs, 'org' => $org} ), 'Created object with valid data');
ok($go_html = $toolbar->get_gomenu(), "get_gomenu() retrieved a valid GO menu with typical call");
ok($go_html =~ /ibex70\.mpex/, 'Chart link was found');
ok(!no_file($path, $file), "Created GO menu file for user number $USER");
#  second get_gomenu call reads from file instead of creating the file
ok($go_html = $toolbar->get_gomenu(), "get_gomenu() retrieved a valid GO menu with typical call");
like($go_html, qr/ibex70\.mpex\?f=d/, 'Chart link was found');
my $start_size = file_size($path, $file);
remove_file($path, $file);

# call get_gomenu with external links
ok($toolbar = IBEX::Toolbar->new( $DB, {'drs' => $drs, 'org' => $org} ), 'Created object with valid data');
my $elo = IBEX::External_Links->new( $SITE );
my $myid;
foreach my $id (keys %{$elo}) {
  next if ( $elo->{$id}->{'link'} !~ /\$\$IBEX\$\$/ );
  $myid = $id;
}
unless ( $myid ) {
  $elo->add_external_link('site' => $SITE,'user' => $USER,'link' => 'ibex7u.ibx?p=$$IBEX$$','description' => 'CCD');
  my $sql = 'SELECT id FROM external_links WHERE site = ? and description = ?';
  $myid = $DB->select_row($sql,$SITE,'CCD')->{'id'};  
}
my @ex_lnk = grep {/^x/} @tbs;
unless ( @ex_lnk ) {
  set_field('drs', "site=$SITE AND num=$USER", 'tb', $tb . ',x' . $myid);
}
ok($go_html = $toolbar->get_gomenu(), "get_gomenu() retrieved a valid GO menu with typical call");
ok($go_html =~ /ibex70\.mpex/, 'Chart link was found');
ok(!no_file($path, $file), "Created GO menu file for user number $USER");
remove_file($path, $file);

# drs.grid wo charting
$drs->{'grid'} = (IBEX::Permission::EXCLUDE_PERM() x 2) . substr($drs->{'grid'},2,119) . IBEX::Permission::EXCLUDE_PERM() . substr($drs->{'grid'},122,IBEX::Permission::PERM_GRID_SIZE() - 122);
ok($toolbar = IBEX::Toolbar->new( $DB, {'drs' => $drs, 'org' => $org} ), 'Created object without charting');
# permissions were changed, so clear out old go menu file
remove_file($path, $file);
isnt($toolbar->get_gomenu(), '', 'get_gomenu() retrieved a valid GO menu without charting');
unlike($toolbar->get_gomenu(), qr/ibex70\.mpex\?f=d/, 'Chart link was not found');
ok(!no_file($path, $file), "Created link file for user number $USER");
$drs->{'grid'} = $grid;
# verify file size changed
my $new_file_size = file_size($path, $file);
my $changed;
foreach(keys(%{$start_size})) {
  $changed++ if ($start_size->{$_} != $new_file_size->{$_});
}
ok($changed, "At least one GO menu file changed size when drs.grid was changed");
remove_file($path, $file);

## Take away permission to everything and make sure they don't have a go menu
$drs->{'grid'} =  IBEX::Permission::EXCLUDE_PERM() x IBEX::Permission::PERM_GRID_SIZE();
$toolbar = IBEX::Toolbar->new( $DB, {'drs' => $drs_orig, 'org' => $org} );
# permissions were changed, so clear out old go menu file
remove_file($path, $file);
is($toolbar->get_gomenu(), '', 'No GO menu exists with all Exclude permissions');
remove_file($path, $file);

# After testing, restore toolbar file for test user
$toolbar = IBEX::Toolbar->new( $DB, {'drs' => $drs_orig, 'org' => $org} );

## check that a GO menu can be restored, but see if it's defined in case their GO menu was blank
ok(defined($toolbar->get_gomenu()), "Used original data to remake the user's original GO menu");

remove_file($path, $file);

# remove file - after they were created
sub remove_file {
  my ($path, $file) = @_;

  return if no_file($path,$file);
  my $file_loc = $path . $file;
  ok(unlink($file_loc), "removed $file_loc");

  return;
}

# check if there is not a file ( 0: exist, 1: no exist)
sub no_file {
  my ($path, $file) = @_;

  if (-e $path . $file) {
    return 0;
  } else {
    return 1;
  }
}

# store the file size in a hash
sub file_size {
  my ($path, $file) = @_;

  my %size;
  if (-e $path . $file) {
    $size{$path . $file} = (-s $path . $file);
  }

  return \%size;
}
