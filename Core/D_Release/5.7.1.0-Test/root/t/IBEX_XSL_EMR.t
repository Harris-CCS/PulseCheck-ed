use strict;


use Test::More qw/no_plan/;

use TestMethods;

my $obj = test_object('IBEX::XSL::EMR');
my $user = IBEX::Drs->new(get_test_user(255));

isa_ok($obj->_get_attrib('user'), 'IBEX::Drs', 'user attribute is an IBEX::Drs object');

$obj = IBEX::XSL::EMR->new($user);
is_deeply($obj->_get_attrib('user'), $user, 'passed-in user is set correctly');

my $file = 'temp_ibex_xsl_emr_test.xsl';
ok($obj->file($file), 'set file to temp one');

isa_ok( $obj->_layout_template(), 'IBEX::RenderObject::Element', '$obj->_layout_template() returns an IBEX::RenderObject::Element object' );

my $output_view = 'i1';## do an output that's not the primary
ok($obj->render_xsl($output_view), 'object rendered');

open my $f, '<', $file;
my $found_seq_var;
while (<$f>) {
  if ($_ =~ $output_view . 'seq') {
    $found_seq_var = 1;
    last;
  } 
}
close $f;
ok($found_seq_var, 'sequence variable properly set');
ok(unlink($file), 'temp file unlinked');