use strict;

use Test::More qw/no_plan/;
use TestMethods;

use_ok('IBEX::InterfaceUpdate');

my $updater = test_object('IBEX::InterfaceUpdate');

## fake it out to be the interface server, so that more things can be tested
local *IBEX::InterfaceUpdate::_is_this_the_interface_server = sub { return 1; };

## test the object is created when it thinks it's the interface server
$updater = IBEX::InterfaceUpdate->new();
isa_ok($updater, 'IBEX::InterfaceUpdate', 'Created a new object when the routine thinks it is on the interface server');
is($updater->get_user(), 1, 'User is set to 1 when not passed in.');

$updater = IBEX::InterfaceUpdate->new({});
isa_ok($updater, 'IBEX::InterfaceUpdate', 'Created a new object when the routine thinks it is on the interface server');

ok(!$updater->fake_parameter(), 'Calling fake_parameter returned nothing');
