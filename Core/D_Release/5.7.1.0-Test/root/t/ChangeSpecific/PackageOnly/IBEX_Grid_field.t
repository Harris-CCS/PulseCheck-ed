#!/usr/bin/perl

use strict;
use warnings;

use Test::More tests => 19;
use Test::Exception;

use lib '..';

BEGIN { use_ok('IBEX::Grid_field'); }

my $grid       = 'X' x 100;
my $max_length = 150;

ok( !(my $badobj = IBEX::Grid_field->new()),                  'cannot create object IBEX::Grid_field without params'     );
ok( !($badobj = IBEX::Grid_field->new( $grid )),              'cannot create object IBEX::Grid_field without max_length' );
ok( !($badobj = IBEX::Grid_field->new( undef, $max_length )), 'cannot create object IBEX::Grid_field without grid'       );
ok( my $obj = IBEX::Grid_field->new( $grid, $max_length ),    'can create object IBEX::Grid_field'                       );
isa_ok( $obj, 'IBEX::Grid_field',                             'object $obj'                                              );
can_ok( $obj, 'get_index', 'get_max_length', 'get_string', 'set_index' );

# Create some variables with which to test the IBEX::Grid_field objects' methods
# Note: give these some reasonable values.  Then try unreasonable values :)
my $idx   = 20;
my $value = 'R';

# And now to test the methods/subroutines.
ok( $obj->get_index($idx),                                    'can call $obj->get_index()'                               );
is( $obj->get_index(), '',                                    'can call $obj->get_index() without params'                );
is( $obj->get_index($value), '',                              '$obj->get_index() return empty string on bad param'       );

ok( $obj->get_max_length(),                                   'can call $obj->get_max_length() without params'           );

ok( $obj->get_string(),                                       'can call $obj->get_string() without params'               );
is( $obj->get_string(), $grid,                                '$obj->get_string() returns ' . $grid                      );

ok( $obj->set_index( $idx, $value ),                          'can call $obj->set_index()'                               );
is( $obj->get_index($idx), 'R',                               '$obj->get_index() returns R'                              );
ok( ! $obj->set_index(),                                      'cannot call $obj->set_index() without params'             );
ok( ! $obj->set_index( 'x' ),                                 'cannot call $obj->set_index() without numeric params'     );
ok( ! $obj->set_index( $idx, '' ),                            'value has no length in call $obj->set_index()'            );
dies_ok { $obj->set_index( 300, $value ) }                    'index out of bounds in call $obj->set_index()';
