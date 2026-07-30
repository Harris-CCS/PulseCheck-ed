use strict;

use Test::More qw/no_plan/;
use TestMethods;

use_ok('IBEX::Patient::Field');
use_ok('IBEX::Patient::Value');

my $field = IBEX::Patient::Field->new({'cell' => 1});
is($field->cell(), 1, 'Got expected cell result');

my $field = test_object('IBEX::Patient::Field',);
check_html( $field->get_display('html'), 'get_display(html) returns valid html.' );

# test that the object gets created with inputs
foreach my $input (keys %{$field->DEFAULT()}) {
    if (ref $field->DEFAULT()->{$input} eq ref []) {
        test_object( 'IBEX::Patient::Field', $input=>['1'] );
    }
    if (ref $field->DEFAULT()->{$input} eq ref {}) {
        test_object( 'IBEX::Patient::Field', $input=>{'data'=>'1'} );
    }
    else {
        test_object( 'IBEX::Patient::Field', $input=>'1' );
    }
}

# test cell()
ok( !$field->cell(0), 'cell(0) does not set data.' );
is( $field->cell(), '', 'cell() returns empty.' );
is( $field->get_colspan(), 1, 'get_colspan() returns 1.' );
foreach my $cell (1,2,3) {
    is( $field->cell($cell), $cell, 'cell('.$cell.') sets data.' );
    is( $field->cell(), $cell, 'cell() returns '.$cell.'.' );
    is( $field->get_colspan(), (3*$cell)-2, 'get_colspan() returns correct data.' );
}
check_html( $field->get_display('html'), 'get_display(html) returns valid html.' );

# test class()
ok( !$field->class(' '), 'class(\' \') does not set data.' );
is( $field->class(), '', 'class() returns empty.' );
foreach my $class ('data','class','Another class') {
    ok( $field->class($class) =~ /$class/, 'class('.$class.') sets data.' );
    like( $field->class(), qr/$class/, 'class() contains "'.$class.'".' );
    is( $field->value_tag(), 'span', 'value_tag() returns "span".' );
}
check_html( $field->get_display('html'), 'get_display(html) returns valid html.' );

# test label()
foreach my $label ('', 'field', 'label') {
    is( $field->label($label), $label, 'label('.$label.') sets data.' );
    is( $field->label(), $label, 'label() returns "'.$label.'".' );
}
check_html( $field->get_display('html'), 'get_display(html) returns valid html.' );

# test not_table
foreach my $not_table (0,1) {
    ok( $field->not_table($not_table) == $not_table, 'not_table('.$not_table.') sets data.' );
    ok( $field->not_table() == $not_table, 'not_table() returns "'.$not_table.'".' );
    my $tag = $not_table ? 'span': 'td';
    is( $field->this_tag(), $tag, 'this_tag() returns "'.$tag.'".' );
}
check_html( $field->get_display('html'), 'get_display(html) returns valid html.' );

# test params
foreach my $param ({'id'=>'junk'},{'name'=>'field','junk'=>' '}) {
    foreach (0,1) {
        if ($_) {
            # test as hashref
            ok( $field->params($param), 'params(hashref) sets data.' );
        }
        else {
            # test as hash
            ok( $field->params(%{$param}), 'params(hash) sets data.' );
        }
        ok( my $hash = $field->params(), 'params() returns data.' );
        foreach my $key (keys %{$param}) {
            is( $hash->{$key}, $param->{$key}, 'params() returns the proper value.' );
        }
    }
}
check_html( $field->get_display('html'), 'get_display(html) returns valid html.' );

# test value_tag()
foreach my $tag ('','div','a') {
    my $get = $tag || 'span';
    is( $field->value_tag($tag), $get, 'value_tag('.$tag.') sets data.' );
    is( $field->value_tag(), $get, 'value_tag() returns "'.$get.'".' );
}
check_html( $field->get_display('html'), 'get_display(html) returns valid html.' );

# test values()
ok( my $list = $field->values(''), 'values() should not add data.' );
ok( !@{$list}, 'no data added.' );
foreach my $value ('text','br',IBEX::Patient::Value->new('value object')) {
    ok( $field->values($value), 'values("'.$value.'") sets data.' );
    ok( $list = $field->values(), 'values() returns data.' );
    ok( @{$list}, 'data added.' );
}

# validate output
check_html( $field->get_display('html'), 'get_display(html) returns valid html.' );
check_json( $field->get_display('json'), 'get_display(json) returns valid json.' );
ok( my $returns = $field->get_display(), 'get_display() returns data.' );
isa_ok( $returns, ref [], 'get_display() returns' );
foreach my $return (@{$returns}) {
    isa_ok( $return, 'IBEX::RenderObject::Element', 'each item' );
}
