use strict;
use Test::More 'no_plan';
use_ok('JSON');
use_ok('HTML::Lint');
use_ok('TestMethods');
use_ok('IBEX::RenderObject');

ok(
  my $obj = IBEX::RenderObject->new(),
  'can create object IBEX::RenderObject'
);
isa_ok( $obj, 'IBEX::RenderObject', 'object $obj' );
can_ok(
  $obj,            '_add_action', 'add_message',    'add_status',
  'append',        'append_tree', 'create_element', 'delete',
  'get_html',      'get_json',    'get_tree',       'insert_after',
  'insert_before', 'send_json',   'update'
);

my $element;

ok( $element = $obj->insert_before('test_id_1', 'div', {'id' => 'insertb', 'class'=>'fakeclass'}), 'Insert Before');
isa_ok( $element, 'IBEX::RenderObject::Element', 'Return from RenderObject::insert_before');

ok( $element = $obj->insert_after('test_id_2', 'div', {'id' => 'inserta', 'class'=>'fakeclass'}), 'Insert After');
isa_ok( $element, 'IBEX::RenderObject::Element', 'Return from RenderObject::insert_after');

ok( $element = $obj->update('test_id_3', {'id' => 'update', 'class'=>'fakeclass'}), 'Update');
isa_ok( $element, 'IBEX::RenderObject::Element', 'Return from RenderObject::update');

ok( $element = $obj->delete('test_id_4'), 'Delete');
isa_ok( $element, 'IBEX::RenderObject::Element', 'Return from RenderObject::delete');

ok( $element = $obj->append('test_id_5', 'div', {'id' => 'append', 'class'=>'fakeclass'}), 'Append');
isa_ok( $element, 'IBEX::RenderObject::Element', 'Return from RenderObject::append');

ok( $element = $obj->append($element, 'div', {'id'=> 'appendon', 'class'}), 'Append on existing element' );
isa_ok( $element, 'IBEX::RenderObject::Element', 'Return from RenderObject::append');

ok( my $json = $obj->get_json(), 'Get JSON');
my $ref = from_json($json);
isa_ok( $ref, 'HASH', 'Returned parsable JSON');

my @msgs = ('message 0', 'message 1');
$obj->add_message($msgs[0], [$msgs[1]]);

ok( $json = $obj->get_json(), 'Get JSON');
$ref = from_json($json);
isa_ok( $ref, 'HASH', 'Returned parsable JSON');
for (my $i=0; $i<@msgs; $i++) {
  is($ref->{'messages'}->[$i], $msgs[$i], $msgs[$i].' included');
}

my $status = {
  'pass' => ['pass',1,'PASS'],
  'fail' => [undef,'fail',0,'FAIL'],
  'test' => ['test','TEST'],
};
while (my ($k,$v) = each %{$status}) {
  foreach my $s (@{$v}) {
    $obj->add_status($s);
    my $json = $obj->get_json();
    my $ref = from_json($json);
    is($ref->{'status'}, $k, 'Status '.$s.' returned '.$k);
  }
}

ok( $element = $obj->create_element('div', {'id' => 'create1', 'class'=>'fakeclass'}), 'Create' );
isa_ok( $element, 'IBEX::RenderObject::Element', 'Return from RenderObject::create_element' );

ok( $element = $obj->create_element('div', {'id' => 'create2', 'class'=>'fakeclass'}), 'Create' );
isa_ok( $element, 'IBEX::RenderObject::Element', 'Return from RenderObject::create_element' );

ok( $obj->update($element, {'id' => 'create3'}), 'directly update element' );
ok( $obj->get_element_by_id('create1'), 'get_element_by_id found create1' );
ok( !$obj->get_element_by_id('create2'), 'get_element_by_id not found create2' );

ok( my $tree = $obj->get_tree(), 'get_tree' );
isa_ok( $tree, 'ARRAY', 'Return from RenderObject::get_tree');
foreach my $item (@{$tree}) {
  isa_ok( $item, 'IBEX::RenderObject::Element', 'Return item from RenderObject::get_tree');
}

my $obj2 = IBEX::RenderObject->new();
$obj2->append_tree($element);
ok( @{$obj2->{'actions'}} == 0 , 'append_tree did not add the element');

$obj2->append_tree($tree);
is_deeply( $obj2->{'actions'}, $tree, 'append_tree added the tree');

my $out = redirect_stdout();
$obj2->send_json;

my $lib14 = get_root_root() . 'lib14.ibx';
require $lib14;
my @header = ('Content-type: application/json', (split "\n", IBEX::HEADER::HTTP_CACHE()));

my @out = split(/\n/, ${$out});
for (my $i=0; $i<@header; $i++) {
  is( $out[$i], $header[$i], $header[$i] );
}

$json = pop @out;
$ref = from_json($json);
isa_ok( $ref, 'HASH', 'Returned parsable JSON');

my $lint = HTML::Lint->new;
$lint->parse($obj->get_html());
unless (ok( !$lint->errors, 'validate_html' )) {
  foreach my $error ($lint->errors) {
    diag($error->as_string);
  }
}
