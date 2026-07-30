# Test methods in IBEX::Toolbar - Toolbar links creation
# library
#
# THIS TEST DOES NOT TEST THE ACTUAL CONTENT OF THE GENERATED FILES TO VERIFY
# PERMISSIONS/SITE SETTING CHANGES (YET).

use strict;
use Test::More 'no_plan';
use Test::Exception;
use_ok('IBEX::AUTH');
use_ok('IBEX::DB');
use_ok('IBEX::Utils');
use_ok('IBEX::Drs');
use_ok('IBEX::Org');
use_ok('IBEX::Toolbar');
use_ok('IBEX::Toolbar::Constants');
use_ok('IBEX::External_Links');

# set test site and related global
my $SITE = 255;
$IBEX::AUTH::USER_SITE = $SITE;

# create IBEX::DB object
my $DB = IBEX::DB->create();
# get ROOT
my $ROOT = $DB->select_row("SELECT root FROM org WHERE site=?", $SITE)->{'root'};
# drs hash ref for main test user
my $drs = $DB->select_row("SELECT TOP 1 * FROM drs WHERE site=? AND status=?", $SITE, 'A');
# drs object for test user
my $drsObj = IBEX::Drs->new($drs);
# assign USER
my $USER = $drs->{'num'};

# special hash refs for failure tests
my %drs_no_site = %{$drs};
delete $drs_no_site{'site'};
my %drs_bad_num = %{$drs};
delete $drs_bad_num{'num'};

# org hash ref for test site
my $org = $DB->select_row("SELECT * FROM org WHERE site=?", $SITE);
# org object for test site
my $orgObj = IBEX::Org->new($org);
# org hash ref w/o site
my %org_no_site = %{$org};
delete $org_no_site{'site'};

# set up dir, path, and file ext
my $dir = $ROOT . '\\inc\\' . $SITE . '\\';
my $path = $dir . 'toolbar\\' . $USER;
my $file = '.txt';

# start with a clean slate
remove_file($path, $file);
ok(no_file($path, $file), 'No toolbar file exists before testing');

# common toolbar scalars
my ($toolbar,$tb_html);

# Invalid DB
ok($toolbar = IBEX::Toolbar->new( 'A', {'drs' => $drs, 'org' => $org} ), 'Created object with invalid DB');
dies_ok{ $tb_html = $toolbar->get_toolbar() } 'Cannot use an invalid DB handle';
ok(no_file($path, $file), "Still no toolbar file for user number $USER");

# undef'd USER
ok($toolbar = IBEX::Toolbar->new( $DB, {'drs' => \%drs_bad_num, 'org' => $org} ), 'Created object with undefined user number');
ok($tb_html = $toolbar->get_toolbar(), "get_toolbar() works with an undefined user");

# Invalid USER
$drs_bad_num{'num'} = 100000;
ok($toolbar = IBEX::Toolbar->new( $DB, {'drs' => \%drs_bad_num, 'org' => $org} ), 'Created Object with invalid user number');
ok($tb_html = $toolbar->get_toolbar(), "get_toolbar() works with an invalid user");

# 0 USER
$drs_bad_num{'num'} = 0;
ok($toolbar = IBEX::Toolbar->new( $DB, {'drs' => \%drs_bad_num, 'org' => $org} ), 'Created object with user number 0');
ok($tb_html = $toolbar->get_toolbar(), "get_toolbar() works with an 0 user number");

# Typical call
ok($toolbar = IBEX::Toolbar->new( $DB, {'drs' => $drs, 'org' => $org} ), 'Created object with valid data from hashrefs');
ok($tb_html = $toolbar->get_toolbar(), "get_toolbar() retrieved a valid toolbar with typical call");
ok(!no_file($path, $file), "Created link file for user number $USER");
ok($tb_html = $toolbar->get_toolbar(), "get_toolbar() was used to retrieve from file");
ok( $tb_html =~ /View or Add/, 'Chart link was found');
remove_file($path, $file);

# Called using objects
ok($toolbar = IBEX::Toolbar->new( $DB, {'drs' => $drsObj, 'org' => $orgObj} ), 'Created object with valid data from objects');
ok($tb_html = $toolbar->get_toolbar(), "get_toolbar() retrieved a valid toolbar with typical call");
ok(!no_file($path, $file), "Created link file for user number $USER");
ok( $tb_html =~ /View or Add/, 'Chart link was found');
remove_file($path, $file);

# drs.grid wo charting
my $grid = $drs->{'grid'};
$drs->{'grid'} = 'XX' . substr($drs->{'grid'},2);
ok($toolbar = IBEX::Toolbar->new( $DB, {'drs' => $drs, 'org' => $org} ), 'Created object without charting');
ok($tb_html = $toolbar->get_toolbar(), "get_toolbar() retrieved a valid toolbar without charting");
ok( $tb_html !~ /View or Add/, 'Chart link was not found');
ok(!no_file($path, $file), "Created link file for user number $USER");
remove_file($path, $file);
$drs->{'grid'} = $grid;

# Valid org ref without site
ok($toolbar = IBEX::Toolbar->new( $DB, {'drs' => $drs, 'org' => \%org_no_site} ), 'Created object with invalid site');
ok(no_file($path, $file), "No link file created");

# ORG.gotrx eq 'Y'
$org->{'gotrx'} = 'Y';
ok($toolbar = IBEX::Toolbar->new( $DB, {'drs' => $drs, 'org' => $org} ), 'Created object with all correct parameters');
ok($tb_html = $toolbar->get_toolbar(), "get_toolbar() retrieved a valid toolbar with typical call");
ok(!no_file($path, $file), "Created link file for user number $USER");
my $start_sizes = file_size($path, $file);
remove_file($path, $file);

# ORG.gotrx ne 'Y'
$org->{'gotrx'} = 'N';
ok($toolbar = IBEX::Toolbar->new( $DB, {'drs' => $drs, 'org' => $org} ), 'Created object with all correct parameters');
ok($tb_html = $toolbar->get_toolbar(), "get_toolbar() retrieved a valid toolbar with typical call");
ok(!no_file($path, $file), "Created link file for user number $USER");
my $new_file_size = file_size($path, $file);
my $changed;
foreach(keys(%{$start_sizes})) {
  $changed++ if ($start_sizes->{$_} != $new_file_size->{$_});
}
ok($changed, "At least one link file changed size when org.gotrx was changed");
ok($toolbar->get_toolbar, 'Retrieved from toolbar file');

# successful get_display_by_id() call
is($toolbar->get_display_by_id(IBEX::Toolbar::CHART()), IBEX::Toolbar::LINKS()->{IBEX::Toolbar::CHART()}->{'display'}, 'get_display_by_id() works properly');

# unsuccessful get_display_by_id() call
isnt($toolbar->get_display_by_id(IBEX::Toolbar::CHART()), IBEX::Toolbar::LINKS()->{IBEX::Toolbar::TIMERS()}->{'display'}, 'get_display_by_id() cannot match display values');

# get_display_by_id() can't use invalid constant
is($toolbar->get_display_by_id(100), '', 'get_display_by_id() cannot find constant');

# get_links() call
my $links = $toolbar->get_links();
ok(((ref $links eq ref []) and $links->[0]->{'display'}), 'get_links() called successfully');

# get_user_links() call
my $ulinks = $toolbar->get_user_links();
ok(((ref $ulinks eq ref []) and $ulinks->[0]->{'display'}), 'get_user_links() called successfully');

# save the drs attr
my $drsAttr = $toolbar->drs();
delete $toolbar->{'drs'};
ok(ref $toolbar->drs() eq 'IBEX::Drs', 'drs can be called without any arg');
ok(ref $toolbar->drs($drsAttr) eq 'IBEX::Drs', 'drs can be called with an IBEX::Drs arg');

remove_file($path, $file);

# make_links()
$toolbar = IBEX::Toolbar->new( $DB, {'drs' => $drs, 'org' => $org} );
ok(!$toolbar->make_links, 'Called make_links()');
$links = $toolbar->get_links();
ok(((ref $links eq ref []) and $links->[0]->{'display'}), 'get_links() called successfully');
ok(!$toolbar->make_links, 'Called make_links()');
$links = $toolbar->get_links();
ok(((ref $links eq ref []) and $links->[0]->{'display'}), 'get_links() called successfully');

# make_user_links()
$toolbar = IBEX::Toolbar->new( $DB, {'drs' => $drs, 'org' => $org} );
ok(!$toolbar->make_user_links, 'Called make_user_links()');
$ulinks = $toolbar->get_user_links();
ok(((ref $ulinks eq ref []) and $ulinks->[0]->{'display'}), 'get_user_links() called successfully');
my $opts = $org->{'opts'};
# test with admission request set to 'Y' (gotbbd)
$org->{'opts'} = substr($org->{'opts'},0,204) . 'Y' . substr($org->{'opts'},205);
$toolbar = IBEX::Toolbar->new( $DB, {'drs' => $drs, 'org' => $org} );
ok(!$toolbar->make_user_links, 'Called make_user_links()');
$ulinks = $toolbar->get_user_links();
ok(((ref $ulinks eq ref []) and $ulinks->[0]->{'display'}), 'get_user_links() called successfully with gotbbd');
# test with database results set to 'N'
$org->{'opts'} = substr($org->{'opts'},0,21) . 'N' . substr($org->{'opts'},22);
$toolbar = IBEX::Toolbar->new( $DB, {'drs' => $drs, 'org' => $org} );
ok(!$toolbar->make_user_links, 'Called make_user_links()');
$ulinks = $toolbar->get_user_links();
ok(((ref $ulinks eq ref []) and $ulinks->[0]->{'display'}), 'get_user_links() called successfully with database results off');
# test with results config set to 'N'
$org->{'opts'} = substr($org->{'opts'},0,203) . 'N' . substr($org->{'opts'},204);
$toolbar = IBEX::Toolbar->new( $DB, {'drs' => $drs, 'org' => $org} );
ok(!$toolbar->make_user_links, 'Called make_user_links()');
$ulinks = $toolbar->get_user_links();
ok(((ref $ulinks eq ref []) and $ulinks->[0]->{'display'}), 'get_user_links() called successfully with results config off');
# test with order entry to 'Y'
$org->{'orderentry'} = substr($org->{'orderentry'},0,3) . 'Y' . substr($org->{'orderentry'},4);
$toolbar = IBEX::Toolbar->new( $DB, {'drs' => $drs, 'org' => $org} );
ok(!$toolbar->make_user_links, 'Called make_user_links()');
$ulinks = $toolbar->get_user_links();
ok(((ref $ulinks eq ref []) and $ulinks->[0]->{'display'}), 'get_user_links() called successfully with custom order entry on');
$org->{'opts'} = $opts;

remove_file($path, $file);

# make_all_links()
$toolbar = IBEX::Toolbar->new( $DB, {'drs' => $drs, 'org' => $org} );
ok(!$toolbar->make_all_links, 'Called make_all_links()');
$links = $toolbar->get_links();
ok(((ref $links eq ref []) and $links->[0]->{'display'}), 'get_links() called successfully');

# remove the user_links and remake
$toolbar->{'user_links'} = [];
ok(!$toolbar->make_all_links, 'Called make_all_links() w/o user_links');
$ulinks = $toolbar->get_user_links();
ok(((ref $ulinks eq ref []) and $ulinks->[0]->{'display'}), 'get_user_links() called successfully');

# remove the links and remake
$toolbar->{'links'} = [];
ok(!$toolbar->make_all_links, 'Called make_all_links() w/o links');
$links = $toolbar->get_links();
ok(((ref $links eq ref []) and $links->[0]->{'display'}), 'get_links() called successfully');

# remake
ok(!$toolbar->make_all_links, 'Called make_all_links() w/o links');
$links = $toolbar->get_links();
ok(((ref $links eq ref []) and $links->[0]->{'display'}), 'get_links() called successfully');

remove_file($path, $file);

# test a long display ( > IBEX::Toolbar::Constants::MAX_TB_LABEL_LEN() )
my $tname = 'THIS IS A TEST OF THE EMERGENCY BROADCAST SYSTEM';
my $id = $DB->select_row("SELECT id FROM nct WHERE site=? AND tname=?",$org->{'nctcs'},$tname)->{'id'};
if ( !$id ) {
  $DB->execute("INSERT INTO nct (num,site,tname,dseq,hname,hseq,fname,status,gender,age,lvl,doctype,macro,readonly,rwx) VALUES(9999,$org->{'nctcs'},'$tname',0,'HNAME',0,'FNAME','A','M','A','LVL','CORE','DNSA','N','0')");
}
$drs->{'grid'} = 'W' . substr($drs->{'grid'},1);
$toolbar = IBEX::Toolbar->new( $DB, {'drs' => $drs, 'org' => $org} );
# make_all_links()
ok(!$toolbar->make_all_links, 'Called make_all_links() with a long display');
$links = $toolbar->get_links();
ok(((ref $links eq ref []) and $links->[0]->{'display'}), 'get_links() called successfully');
# check label
is(uc $toolbar->get_display_by_id('n9999'), substr($tname, 0, IBEX::Toolbar::Constants::LINK_LABEL_LEN()) . IBEX::Toolbar::Constants::LABEL_TRUNCATION_TEXT(), 'get_display_by_id() label trucated properly');
$toolbar->{'links'} = [];
# make_links()
ok(!$toolbar->make_links, 'Called make_links() with a long display');
$links = $toolbar->get_links();
ok(((ref $links eq ref []) and $links->[0]->{'display'}), 'get_links() called successfully');
$DB->execute("DELETE FROM nct WHERE site=$org->{'nctcs'} AND tname='$tname'");

# test external_links()
# add new link
my $elo = IBEX::External_Links->new( $SITE );
my $found = 0;
foreach my $ex_lnk (keys %{$elo}) {
  if ( $elo->{$ex_lnk}->{'site'} == $SITE &&
       $elo->{$ex_lnk}->{'description'} == 'CCD' ) {
    $found = 1;
  }
}
if ( !$found ) {
  my %eladd = (
              site        => $SITE,
              user        => $USER,
              link        => 'ibex7u.ibx?p=',
              description => 'CCD',
              new_window  => 0
              );
  $elo->add_external_link( %eladd );
}

# test external_links() w/o arg
$toolbar->{'external_links'} = undef;
my $ext_links = $toolbar->external_links();
ok((ref $ext_links eq 'IBEX::External_Links'), 'external_links() called w/o arg');
# test external_links() w bad arg
$toolbar->{'external_links'} = undef;
$ext_links = $toolbar->external_links({});
ok((ref $ext_links eq 'IBEX::External_Links'), 'external_links() called with bad arg');

remove_file($path, $file);

# test org() w/o arg
$toolbar->{'org'} = undef;
my $org_obj = $toolbar->org();
ok((ref $org_obj eq 'IBEX::Org'), 'org() called w/o arg');
# test org() w bad arg
$toolbar->{'org'} = undef;
$org_obj = $toolbar->org({});
ok((ref $org_obj eq 'IBEX::Org'), 'org() called with bad arg');
# test org() w org but w/o site
$toolbar->{'org'} = undef;
$org_obj = $toolbar->org(\%org_no_site);
ok((ref $org_obj eq 'IBEX::Org'), 'org() called wo site');
# test org() w/o site
$org_obj->{'site'} = 0;
$toolbar->{'org'} = undef;
$org_obj = $toolbar->org($org_obj);
ok((ref $org_obj eq 'IBEX::Org'), 'org() called wo site');

remove_file($path, $file);

# test _add_external_links() failure
is($toolbar->_add_external_links(), undef, '_add_external_links() returned undef for invalid param');

# test _add_nct_links() failure
is($toolbar->_add_nct_links(), undef, '_add_nct_links() returned undef for invalid param');

# test _options() with existing value
ok($toolbar->_options(), '_options() called with existing value');

# After testing, restore toolbar file for test user
$toolbar = IBEX::Toolbar->new( $DB, {'drs' => $drs, 'org' => $org} );
$tb_html = $toolbar->get_toolbar();

# remove file - after they were created
sub remove_file {
  my ($path, $file) = @_;

  unlink($path . $file);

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
