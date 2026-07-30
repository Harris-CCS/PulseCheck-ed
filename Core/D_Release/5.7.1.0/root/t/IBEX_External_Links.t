################################################################################
##
##  Name: External_Links.t
##
##  Author: Nick D'Andrea
##
##  Description: Test script for the External_Links.pm which is used for external links
##
################################################################################
use strict;
use Test::More 'no_plan';
use File::Copy;

use_ok('IBEX::External_Links');
use_ok('IBEX::DB');
use TestMethods;

my $SITE = 1;
my $USER = 1;

my $root = get_root();

## check to see if a dtfl.txt exists
my $dtfl       = "${root}inc\\$SITE\\dtfl.txt";
my $saved_dtfl = "${root}inc\\$SITE\\dtfl.txt_saved";
move( $dtfl, $saved_dtfl ) if -e $dtfl;

use_ok('IBEX::External_Links');
my $ext_obj = IBEX::External_Links->new($SITE);
ok( keys %{$ext_obj}, 'External Link object created and contans data' );
sub IBEX::Utils::wlr { return 1; }

## test for bad sql on call to new
my $bad_ext_obj = IBEX::External_Links->new(9999999999);
ok( !keys %{$bad_ext_obj}, "External Link object created and doesn't contans data" );

## modify the link with bad data so the sql fails
my %eladd_same_window = (
  'site'        => $SITE,
  'user'        => $USER,
  'link'        => 'http://www.test.com',
  'new_window'  => '',
  'description' => 'Test Desc way too many characters for the sql to even work',
);

my $add_bad_sql = $ext_obj->add_external_link(%eladd_same_window);
ok( $add_bad_sql == 1, "Add external Link with bad sql" );

## delete the link
my %eldelete_bad = (
  'site' => 9999999999,
  'id'   => 9999999999,
);

my $delete_bad_sql = $ext_obj->delete_external_link(%eldelete_bad);
ok( $delete_bad_sql == 1, "Delete external Link with bad sql" );

## add a new external link that opens in a new window
my %eladd_new_window = (
  'site'        => $SITE,
  'user'        => $USER,
  'link'        => 'http://www.testlink.com',
  'description' => 'Test Desc NEW',
  'new_window'  => 1,
);

$ext_obj->add_external_link(%eladd_new_window);

## check to see if the link was added correctly
my $new_descr = $eladd_new_window{'description'};
$new_descr =~ s/\W//g;
my $new_link = "javascript:void(window.open('$eladd_new_window{'link'}','$new_descr'));" if $eladd_new_window{'new_window'} == 1;

check_ext_link( $new_link, $eladd_new_window{'description'}, $eladd_new_window{'new_window'}, 'add' );

## delete the link
my $DB = IBEX::DB->create();

my $id = $DB->select_row( "SELECT id FROM external_links WHERE link = ? AND description = ? AND add_user = $USER AND site = $SITE",
                          $new_link, $eladd_new_window{'description'} )->{'id'};

my %eldelete = (
  'site' => $SITE,
  'id'   => $id,
);

$ext_obj->delete_external_link(%eldelete);

## check to see if the link was deleted
check_ext_link( $new_link, $eladd_new_window{'description'}, $eladd_new_window{'new_window'}, 'delete' );

## add anew link with that opens in the same window
%eladd_same_window = (
  'site'        => $SITE,
  'user'        => $USER,
  'link'        => 'http://www.testlink.com',
  'description' => 'Test Desc SAME',
  'new_window'  => '',
);

$ext_obj->add_external_link(%eladd_same_window);

## check that the link was added corretly
check_ext_link( $eladd_same_window{'link'}, $eladd_same_window{'description'}, $eladd_same_window{'new_window'}, 'add' );

## modify the link also changing it so it opens in anew window
$id = $DB->select_row( "SELECT id FROM external_links WHERE link = ? AND description = ? AND add_user = $USER AND site = $SITE",
                       $eladd_same_window{'link'},
                       $eladd_same_window{'description'} )->{'id'};

my %elmodify_new_window = (
  'site'        => $SITE,
  'user'        => $USER,
  'id'          => $id,
  'link'        => 'http://www.test.com',
  'new_window'  => 1,
  'description' => 'Test Desc',
);

$ext_obj->modify_external_link(%elmodify_new_window);

## check to see if the link was modified
$new_descr = $elmodify_new_window{'description'};
$new_descr =~ s/\W//g;
$new_link = "javascript:void(window.open('$elmodify_new_window{'link'}','$new_descr'));" if $elmodify_new_window{'new_window'} == 1;

check_ext_link( $new_link, $elmodify_new_window{'description'}, $elmodify_new_window{'new_window'}, 'modify' );

## modify the link so it opens in the same window
my %elmodify_same_window = (
  'site'        => $SITE,
  'user'        => $USER,
  'id'          => $id,
  'link'        => 'http://www.test.com',
  'new_window'  => '',
  'description' => 'Test Desc',
);

$ext_obj->modify_external_link(%elmodify_same_window);

## check to see if the link was modified
$new_descr = $elmodify_same_window{'description'};
$new_descr =~ s/\W//g;

check_ext_link( $elmodify_same_window{'link'}, $elmodify_same_window{'description'}, $elmodify_same_window{'new_window'}, 'modify' );

## modify the link with bad data so the sql fails
%elmodify_same_window = (
  'site'        => $SITE,
  'user'        => $USER,
  'id'          => $id,
  'link'        => 'http://www.test.com',
  'new_window'  => '',
  'description' => 'Test Desc way too many characters for the sql to even work',
);

my $modify_bad_sql = $ext_obj->modify_external_link(%elmodify_same_window);
ok( $modify_bad_sql == 1, "Modify external Link with bad sql" );

## delete the link
%eldelete = (
  'site' => $SITE,
  'id'   => $id,
);

$ext_obj->delete_external_link(%eldelete);

## check to see if the link was deleted
check_ext_link( $new_link, $elmodify_same_window{'description'}, $elmodify_same_window{'new_window'}, 'delete' );

{
  my $error = "It's broken!";
  local *IBEX::DB::error = sub {
    return $error;
  };
  my $start_size = -s $dtfl;
  my $ext_obj = IBEX::External_Links->new($SITE);
  my $end_size = -s $dtfl;
  cmp_ok($start_size, '<', $end_size, 'Entry written to DTFL from constructor when error occurs');
  open my $dtfl_fh, '<', $dtfl;
  my @lines = <$dtfl_fh>;
  close $dtfl_fh;
  ok((grep { /\Q$error\E/ } @lines), "Found error message '$error' written in DTFL");
}

## remove the dtfl that was created when test bad sql and move
unlink $dtfl;
move( $saved_dtfl, $dtfl ) if -e $saved_dtfl;

################################################################################
##
##  Name: check_ext_link
##
##  Author: Nick D'Andrea
##
##  Input: 0 - url link for site
##         1 - description of the link
##         2 - flag for new window
##         3 - the action being taken (add, modify, delete)
##
##  Description: Verifies that the action taken for the external link was successful
##
################################################################################
sub check_ext_link {
  my( $link, $description, $new_window, $action ) = @_;

  my $found;
  my $elobj = IBEX::External_Links->new($SITE);
  ok( $elobj, "External Links Object Created" );

  foreach ( keys %{$elobj} ) {
    my $window = 1 if $elobj->{$_}{'link'} =~ /^javascript:void\(window.open/;

    $found++ if $elobj->{$_}{'link'} eq $link && $elobj->{$_}{'description'} eq $description && $window eq $new_window;
  }

  if ( $new_window == 1 && ( $action eq 'add' || $action eq 'modify' ) ) {
    ok( $found == 1, "External Link using a new window failed to be $action" );
  }
  elsif ( $new_window != 1 && ( $action eq 'add' || $action eq 'modify' ) ) {
    ok( $found == 1, "External Link using the same window failed to be $action" );
  }
  elsif ( $action eq 'delete' ) {
    ok( $found < 1, 'External Link was deleted properly' );
  }
  else {
    ok( $found > 1, 'More than one entry was found' );
  }
}
