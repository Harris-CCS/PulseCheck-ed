use strict;
use warnings;

use Test::More tests => 28;

use lib '..';

BEGIN { use_ok('IBEX::Permission'); }

ok( my $obj = IBEX::Permission->new(), 'can create object IBEX::Permission' );
isa_ok( $obj, 'IBEX::Permission', 'object $obj' );
can_ok( $obj, 'get_perm', 'valid_value' );

my $grid = IBEX::Permission::DEFAULT_PERM_GRID;
ok( $grid ne '', 'IBEX::Permission::DEFAULT_PERM_GRID defined' );
ok( $obj = IBEX::Permission->new( $grid ), 'can create object IBEX::Permission with grid' );
# Create some variables with which to test the IBEX::Permission objects' methods
# Note: give these some reasonable values.  Then try unreasonable values :)
my $idx   = IBEX::Permission::PERMISSIONS;
my $value = IBEX::Permission::READ_PERM;

# And now to test the methods/subroutines.
ok( $obj->get_perm($idx),                       'can call $obj->get_perm()'                                       );
is( $obj->get_perm(), '',                       '$obj->get_perm() without params returns empty string'            );
 
ok( $obj->valid_value(),                        'can call $obj->valid_value() without params'                     );
ok( $obj->valid_value($value),                  'can call $obj->valid_value()'                                    );
ok( $obj->valid_value($value) == 1,             '$obj->valid_value() returns true for valid value'                );
ok( $obj->valid_value( '*' ) != 1,              '$obj->valid_value() returns false for invalid value'             );

ok( IBEX::Permission::valid_value(),            'can call IBEX::Permission::valid_value() without params'         );
ok( IBEX::Permission::valid_value($value),      'can call IBEX::Permission::valid_value()'                        );
ok( IBEX::Permission::valid_value($value) == 1, 'IBEX::Permission::valid_value() returns true for valid value'    );
ok( IBEX::Permission::valid_value( '*' ) != 1,  'IBEX::Permission::valid_value() returns false for invalid value' );

##setting the value to make sure the is_* methods work
$obj->set_index($idx, IBEX::Permission::EXCLUDE_PERM);
ok( $obj->is_exclude($idx), "is_exclude($idx) correctly returns true with EXCLUDE_PERM" );
ok( !$obj->is_read($idx), "is_read($idx) correctly returns false with EXCLUDE_PERM" );
ok( !$obj->is_write($idx), "is_write($idx) correctly returns false with EXCLUDE_PERM" );
ok( !$obj->is_at_least_read($idx), "is_at_least_read($idx) correctly returns false with EXCLUDE_PERM" );

$obj->set_index($idx, IBEX::Permission::READ_PERM);
ok( !$obj->is_exclude($idx), "is_exclude($idx) correctly returns false with READ_PERM" );
ok( $obj->is_read($idx), "is_read($idx) correctly returns true with READ_PERM" );
ok( !$obj->is_write($idx), "is_write($idx) correctly returns false with READ_PERM" );
ok( $obj->is_at_least_read($idx), "is_at_least_read($idx) correctly returns true with READ_PERM" );

$obj->set_index($idx, IBEX::Permission::WRITE_PERM);
ok( !$obj->is_exclude($idx), "is_exclude($idx) correctly returns false with WRITE_PERM" );
ok( !$obj->is_read($idx), "is_read($idx) correctly returns false with WRITE_PERM" );
ok( $obj->is_write($idx), "is_write($idx) correctly returns true with WRITE_PERM" );
ok( $obj->is_at_least_read($idx), "is_at_least_read($idx) correctly returns true with WRITE_PERM" );