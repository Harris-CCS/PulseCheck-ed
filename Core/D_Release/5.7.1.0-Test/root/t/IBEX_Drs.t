use strict;

use Test::More qw/no_plan/;
use Test::Exception;
use TestMethods;

use_ok('IBEX::AUTH');
use_ok('IBEX::DB');
use_ok('IBEX::Drs');
use_ok('IBEX::Time');

my $db = IBEX::DB->create();
my $site = get_test_site();
my $user = get_test_user($site);

# Default
my $drs = test_object('IBEX::Drs');
ok( $drs->is_invalid_user(), 'is_invalid_user() returns true for empty DRS' );

# Try with invalid user
$IBEX::AUTH::USER = 'foo';
$drs = IBEX::Drs->new('foo');
ok($drs->is_invalid_user(), 'is_invalid_user() returns true for non-numeric DRS');

# Try with user number 0
$drs = IBEX::Drs->new(0);
# TOOD: Should this return true or false?
ok($drs->is_invalid_user(), 'is_invalid_user() returns true for user 0');
is($drs->get_name(), IBEX::Drs::SYSTEM_USER_NAME(), 'Got system name for user 0');
my $ibex = IBEX::Time::timestamp();
is($drs->set_fields('ibex'=>$ibex), undef, 'set_fields() without a user did not change the DB');
is($drs->get_field('ibex'), $ibex, 'get_field() retrieved set value without DB change');

# Try with default user
$IBEX::AUTH::USER = $user;
$drs = test_object('IBEX::Drs');
ok( !$drs->is_invalid_user(), 'is_invalid_user() returns false for populated DRS' );

# Try with a user 
$drs = test_object('IBEX::Drs', $user);

# Try with an invalid user
my $invalid_user = $db->select_row('SELECT TOP 1 num FROM drs ORDER BY num desc')->{'num'}+1;
dies_ok( sub { IBEX::Drs->new($invalid_user) }, 'new with invalid user dies.' );

# Try with drs hashref
my $drs_lookup = $db->select_row('SELECT * FROM drs WHERE num=?',$user);
$drs = test_object('IBEX::Drs', $drs_lookup); 

# Check all the drs fields
foreach my $fld (keys %{$drs_lookup}) {
    is( $drs->get_field($fld), $drs_lookup->{$fld}, 'get_field('.$fld.') returns correctly.' );
}

is( $drs->get_all_fields(), $drs_lookup, 'get_all_fields() returns the correct data.' );

# Check all the drs names
$drs->_init($drs_lookup);
is( $drs->get_name(), $drs_lookup->{'last'}.' '.$drs_lookup->{'first'}, 'returns last and first names');
is( $drs->get_name('Y'), $drs_lookup->{'init'}, 'initials are returned correctly');
$drs_lookup->{'init'} = '';
is( $drs->get_name(1), substr($drs_lookup->{'first'},0,1).'.'.substr($drs_lookup->{'last'},0,1).'.', 'user initials returned correctly');

# Check all display options (drs.shw)
isa_ok( $drs->display_options(), 'IBEX::DisplayOptions', 'display_options()' );
ok( !$drs->get_display_option(), 'get_display_option() returns nothing.' );
my $orig_shw = $drs_lookup->{'shw'};
for (my $i=0; $i<length($drs_lookup->{'shw'}); $i++) {
    is( $drs->get_display_option($i), substr($drs_lookup->{'shw'}, $i, 1), 'get_display_option('.$i.') returns correctly.' );
    
    my $value_to_set = 'Q';   
    ok( $drs->set_display_option($i, $value_to_set), "set_display_option($i,$value_to_set) returns correctly." );
    is( $drs->get_display_option($i), $value_to_set, "set_display_option($i,$value_to_set) set the option." );
}

ok($drs->save_display_options($db), 'save_display_options saves');

# reset to the original drs.shw
for (my $i=0; $i<length($drs_lookup->{'shw'}); $i++) {
    $drs->set_display_option($i, substr($orig_shw, $i, 1));
}
ok($drs->save_display_options($db), 'original shw restored');

# Check all user permissions (drs.grid)
isa_ok( $drs->permissions(), 'IBEX::Permission', 'permissions()' );
ok( !$drs->get_permission(), 'get_permission() returns nothing.' );
for (my $i=0; $i<length($drs_lookup->{'grid'}); $i++) {
    is( $drs->get_permission($i), substr($drs_lookup->{'grid'}, $i, 1), 'get_permission('.$i.') returns correctly.' );
}

my $mail_count = {
  'N' => 0,
  'O' => 0,
};

while (my $mail_row = $db->select_rows('SELECT status, count(mid) AS cnt FROM mal WHERE rec=? AND site=? GROUP BY status', $user, $site)) {
  $mail_count->{ $mail_row->{'status'} } = $mail_row->{'cnt'};
}

is( $drs->get_mail_count(), $mail_count->{'N'}+$mail_count->{'O'}, 'get_mail_count() returns the correct number for all mail.' );
is( $drs->get_mail_count('N'), $mail_count->{'N'}, 'get_mail_count(N) returns the correct number for new mail.' );
is( $drs->get_mail_count('O'), $mail_count->{'O'}, 'get_mail_count(O) returns the correct number for old mail.' );

my @roles = ('D','N','S','A');
ok( $drs->is_type(@roles), 'is_type() on all roles returns true.');
ok( $drs->is_physician(), 'is_physician() returns true.');
ok( !$drs->is_nurse(), 'is_nurse() returns false.');
ok( !$drs->is_associate(), 'is_associate() returns false.');
ok( !$drs->is_administrator(), 'is_administrator() returns false.');

my $ibex = $drs->get_field('ibex');
my $home = $drs->get_field('home');
my $ibex_fake = $ibex+1;
my $home_fake = 'ibex70.mpex?fake=1';
ok( $drs->set_fields({'ibex'=>$ibex_fake,'home'=>$home_fake}), 'set_fields() returns true' );
is( $drs->get_field('ibex'), $ibex_fake, 'drs.ibex is set in the object' );
is( $db->select_row('SELECT ibex FROM drs WHERE num=?',$user)->{'ibex'}, $ibex_fake, 'drs.ibex is set in the db' );
is( $drs->get_field('home'), $home_fake, 'drs.home is set in the object' );
is( $db->select_row('SELECT home FROM drs WHERE num=?',$user)->{'home'}, $home_fake, 'drs.home is set in the db' );

foreach my $field (@{IBEX::Drs::READ_ONLY()}) {
  ok( !$drs->set_fields($field=>1), $field.' in READ_ONLY do not get set' );
}

ok( $drs->set_fields('ibex'=>$ibex,'home'=>$home), 'set_fields() back to original' );
is( $drs->set_fields('ibex'=>$ibex), undef, 'set_fields() with matching values did nothing');
