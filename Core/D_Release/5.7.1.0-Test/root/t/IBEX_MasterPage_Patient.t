use strict;

use Test::More qw/no_plan/;
use Test::Exception;
use TestMethods;
use IBEX::DB;
use IBEX::Time;

my $db = IBEX::DB->create();
my $site = get_test_site();
my $user = get_test_user($site);

use_ok('IBEX::MasterPage::Patient');

my $mp = test_object('IBEX::MasterPage::Patient');

is( $mp->page('test'), 'test', 'page(test) is set' );
is( $mp->site($site), $site, 'site('.$site.') is set' );
is( $mp->user($user), $user, 'user('.$user.') is set' );

my $pat_hash = $db->select_row('SELECT TOP 1 * FROM pat WHERE site=?', $site);
my $ibex = $pat_hash->{'ibex'};

my $set_ibex = IBEX::Time::timestamp();
is( $mp->ibex($ibex), $ibex, 'ibex('.$ibex.') sets properly' );
is( $mp->ibex(), $ibex, 'ibex() gets properly' );
check_ibex($ibex, 'drs.ibex set after call to ibex() w/o no_update flag');

my $drs_sql = 'UPDATE drs SET ibex=? WHERE num=?'; 
$db->execute($drs_sql, $set_ibex, $user);
is( $mp->ibex($ibex, 1), $ibex, 'ibex('.$ibex.', 1) sets properly' );
check_ibex($set_ibex, 'drs.ibex unchanged after call to ibex() w/ no_update flag');

my $mp = test_object('IBEX::MasterPage::Patient');
is( $mp->page('test'), 'test', 'page(test) is set' );
is( $mp->site($site), $site, 'site('.$site.') is set' );
is( $mp->user($user), $user, 'user('.$user.') is set' );
is( $mp->ibex($ibex), $ibex, 'ibex('.$ibex.') sets properly' );

isa_ok( $mp->pat(), 'IBEX::Patient', 'pat() returns IBEX::Patient' );
isa_ok( $mp->pat($ibex), 'IBEX::Patient', 'pat('.$ibex.') returns IBEX::Patient' );
check_ibex($ibex, 'drs.ibex set after call to pat() w/o no_update flag');

$db->execute($drs_sql, $set_ibex, $user);
isa_ok( $mp->pat($ibex, 1), 'IBEX::Patient', 'pat('.$ibex.', 1) returns IBEX::Patient' );
check_ibex($set_ibex, 'drs.ibex unchanged after call to pat() w/ no_update flag');

isa_ok( my $patient = $mp->pat($pat_hash), 'IBEX::Patient', 'pat(hash) returns IBEX::Patient' );
is( $mp->pat($patient), $patient, 'pat(IBEX::Patient) returns IBEX::Patient' );
is( $patient->ibex(), $ibex, 'IBEX::Patient has proper ibex' );
dies_ok( sub { $mp->pat([]); }, 'pat(array) dies' );
dies_ok( sub { $mp->pat({'ibex'=>{'site'=>$site+1}}); }, 'patient from different site dies' );

ok( $mp->onload_functions(), 'onload_functions() returns a list' );

isa_ok( $mp->get_patient_bar(), 'IBEX::RenderObject::Element', 'get_patient_bar returns IBEX::RenderObject::Element' );

# TODO: change to check_html when lib23 gets fixed
ok( $mp->user_toolbar(), 'user_toolbar() returns html' );

sub check_ibex {
  my $ibex = shift;
  my $msg = shift;
  
  my $drs = $db->select_row('SELECT * FROM drs WHERE num=?', $user);
  is ($drs->{'ibex'}, $ibex, $msg);
  
  return;
}