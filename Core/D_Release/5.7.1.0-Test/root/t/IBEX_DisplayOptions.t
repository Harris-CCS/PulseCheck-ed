use strict;

use Test::More qw/no_plan/;
use Test::Exception;
use TestMethods;
use_ok('IBEX::AUTH');
use_ok('IBEX::DB');
use_ok('IBEX::DisplayOptions');

my $db = IBEX::DB->create();
my $site = get_test_site();
my $user = get_test_user($site);

my $shw = $db->select_row('SELECT shw FROM drs WHERE num=?', $user)->{'shw'};

# Create a DisplayOptions object
my $do = test_object('IBEX::DisplayOptions', $shw);

ok( !$do->get_option({}), 'get_option({}) returns nothing.' );

for (my $i=0; $i<length($shw); $i++) {
    is( $do->get_option($i), substr($shw, $i, 1), 'get_option('.$i.') returns correctly.' );
    my $value_to_set = 'Q';
    ok( $do->set_option($i, $value_to_set), 'set_option returns true');
    is( $do->get_option($i), $value_to_set, "set_option($i,$value_to_set) actually set the value." ); 
}

ok($do->save_options($user), 'save_options saved without a db handle');
my $new_shw = $db->select_row('SELECT shw FROM drs WHERE num=?', $user)->{'shw'};
is($new_shw, $do->get_string(), 'options had been saved correctly without db');
ok($db->execute('update drs set shw = ? where num = ?', $shw, $user), 'orig shw restored');

ok($do->save_options($user, $db), 'save_options saved with a db handle');
$new_shw = $db->select_row('SELECT shw FROM drs WHERE num=?', $user)->{'shw'};
is($new_shw, $do->get_string(), 'options had been saved correctly with db');
ok($db->execute('update drs set shw = ? where num = ?', $shw, $user), 'orig shw restored');