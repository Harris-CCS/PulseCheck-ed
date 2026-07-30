use strict;
use warnings;

use Test::More tests => 19;

use lib '..';

BEGIN { use_ok('IBEX::Print_settings'); }

ok( my $obj = IBEX::Print_settings->new(), 'can create object IBEX::Print_settings' );
isa_ok( $obj, 'IBEX::Print_settings', 'object $obj' );
can_ok( $obj, 'get_print_setting', 'get_print_setting' );
can_ok( $obj, 'is_selected', 'is_selected' );

my $grid = IBEX::Print_settings::DEFAULT_PRT_SET_GRID;
ok( $grid ne '', 'IBEX::Print_settings::DEFAULT_PRT_SET_GRID defined' );
ok( $obj = IBEX::Print_settings->new( $grid ), 'can create object IBEX::Print_settings with grid' );

my $idx   = IBEX::Print_settings::FAX_BOLDING;

# And now to test the methods/subroutines.
ok( $obj->get_print_setting($idx), 'can call $obj->get_print_setting()'                            );
is( $obj->get_print_setting(), '', '$obj->get_print_setting() without params returns empty string' );

is( $obj->get_print_setting($idx), IBEX::Print_settings::NOT_SET(), '$obj->get_print_setting() is correct when value not set' );
ok(! $obj->is_selected($idx), '$obj->is_selected() when not set is false' );

ok( $obj->set_index($idx, IBEX::Print_settings::NO()), 'can set index to no' );
is( $obj->get_print_setting($idx), IBEX::Print_settings::NO(), '$obj->get_print_setting() is correct when value set to no' );
ok(! $obj->is_selected($idx), '$obj->is_selected() when not selected is false' );

ok( $obj->set_index($idx, IBEX::Print_settings::YES()), 'can set index to yes' );
is( $obj->get_print_setting($idx), IBEX::Print_settings::YES(), '$obj->get_print_setting() is correct when value set to yes' );
ok( $obj->is_selected($idx), '$obj->is_selected() when selected is true' );
 
isnt( $obj->is_selected(), 1,      '$obj->is_selected() without params is false'    );
isnt( $obj->is_selected( '*' ), 1, '$obj->is_selected() with invalid params is false' );