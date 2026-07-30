use strict;

use Test::More qw/no_plan/;
use Test::Exception;
use_ok('IBEX::OrgOptions');

# Create without a grid getting passed in
ok( my $obj = IBEX::OrgOptions->new(), 'can create object IBEX::OrgOptions' );
isa_ok( $obj, 'IBEX::OrgOptions', 'object $obj' );
can_ok( $obj, 'get_option' );

# Create with the default grid
ok( $obj = IBEX::OrgOptions->new(IBEX::OrgOptions::DEFAULT_OPTS_GRID()), 'can create object IBEX::OrgOptions' );
isa_ok( $obj, 'IBEX::OrgOptions', 'object $obj' );
can_ok( $obj, 'get_option' );

my $idx = '';

# And now to test the methods/subroutines.
is( $obj->get_option($idx), '', '$obj->get_option() with empty param returns empty string' );

$idx = IBEX::OrgOptions::SIGN_FORMS_INSTR();
is( $obj->get_option($idx), IBEX::Grid_field::DEFAULT_VALUE(), 'index is not set' );

ok( $obj->set_index($idx, IBEX::OrgOptions::YES()), 'can set index' );
is( $obj->get_option($idx), IBEX::OrgOptions::YES(), 'can get correct index' );

ok( $obj->get_option() !~ /\S/, '$obj->get_option() without params returns empty string' );

ok($obj->is_YES($idx), '$obj->is_YES(index) worked as expected');
ok(!$obj->is_NO($idx), '$obj->is_NO(index) negated worked as expected');
throws_ok(sub { $obj->is_SOMETHING_THATS_NOT_REAL($idx); }, qr/does not exist/i, '$obj->is_* without valid constant dies');
