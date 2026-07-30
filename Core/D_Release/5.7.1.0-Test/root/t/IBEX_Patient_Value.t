use strict;

use Test::More qw/no_plan/;
use TestMethods;

use_ok('IBEX::Patient::Value');

my $value = test_object('IBEX::Patient::Value',);
check_html( $value->get_display('html'), 'get_display(html) returns valid html.' );

# test that the object gets created with inputs
foreach my $input (keys %{$value->DEFAULT()}) {
    if (ref $value->DEFAULT()->{$input} eq ref []) {
        test_object( 'IBEX::Patient::Value', $input=>['1'] );
    }
    if (ref $value->DEFAULT()->{$input} eq ref {}) {
        test_object( 'IBEX::Patient::Value', $input=>{'data'=>'1'} );
    }
    else {
        test_object( 'IBEX::Patient::Value', $input=>'1' );
    }
}

foreach my $class ('data','class','Another class') {
    ok( $value->class($class) =~ /$class/, 'class('.$class.') sets data.' );
    ok( $value->class() =~ /$class/, 'class() returns "'.$value->class().'".' );
}
check_html( $value->get_display('html'), 'get_display(html) returns valid html.' );

foreach my $data ('field', 'label') {
    is( ref $value->data($data), ref {}, 'data('.$data.') sets data.' );
    is( $value->data()->{'innerHTML'}, $data, 'data() returns "'.$data.'".' );
}

check_html( $value->get_display('html'), 'get_display(html) returns valid html.' );

foreach my $param (['id'=>'junk'],{'name'=>'field','junk'=>' '}) {
    my @fields = ($param);
    if (ref $param eq ref []) {
        @fields = @{$param};
    }
    ok( my $hash = $value->params(@fields), 'params("'.@fields.'") sets data.' );
    ok( $value->params() == $hash, 'params() returns the same hash' );
}

check_html( $value->get_display('html'), 'get_display(html) returns valid html.' );

foreach my $title ('', 'field', 'label') {
    is( $value->title($title), $title, 'title('.$title.') sets data.' );
    is( $value->title(), $title, 'title() returns "'.$title.'".' );
}

check_html( $value->get_display('html'), 'get_display(html) returns valid html.' );

foreach my $type ('invalid', 'img', 'span') {
    if ( exists $value->TYPE_MAP->{$type} ) {
        is( $value->type($type), $type, 'type('.$type.') sets data.' );
        is( $value->type(), $type, 'type() returns "'.$type.'".' );
    }
    else {
        isnt( $value->type($type), $type, 'type('.$type.') does not set data.' );
        isnt( $value->type(), $type, 'type() does not return "'.$type.'".' );
    }
}

check_html( $value->get_display('html'), 'get_display(html) returns valid html.' );
check_json( $value->get_display('json'), 'get_display(json) returns valid json.' );
ok( my $return = $value->get_display(), 'get_display() returns data.' );
ok( ref $return eq 'IBEX::RenderObject::Element', 'get_display() returns IBEX::RenderObject::Element.' );
