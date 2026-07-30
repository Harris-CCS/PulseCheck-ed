use strict;
use warnings;

use Test::More qw/no_plan/;
use TestMethods;

BEGIN { use_ok('IBEX::RenderObject::Element'); }

my $obj;
my $jsonable;
$obj = test_object('IBEX::RenderObject::Element');


ok( $jsonable = $obj->get_jsonable, 'get_jsonable on an empty object');
isa_ok($jsonable, 'HASH', 'Returned ref');
ok( !keys(%{$jsonable}), 'should be empty' );
my $elem = {
    'tag'     => 'div',
    'attribs' => {
        'id'    => 'testdiv',
        'class' => 'testclass'
    }
};
ok(
    $obj = IBEX::RenderObject::Element->new($elem->{'tag'},$elem->{'attribs'}),
    'can create object IBEX::RenderObject::Element with params'
);
isa_ok( $obj, 'IBEX::RenderObject::Element', 'object $obj' );
ok( $jsonable = $obj->get_jsonable, 'get_jsonable on an object');
isa_ok($jsonable, 'HASH', 'Returned ref');
is_deeply($jsonable, $elem, 'tag and attribs match');
is( $obj->get_parent, 0, 'no parent');
is($obj->get_tag(), $elem->{'tag'}, 'tag is correct');


# create some actions
my @actions = (
    {
        'action' => 'insertBefore',
        'params' => ['testdiv', 'span', {
            'id'    => 'testIB',
            'class' => 'IAclass',
        }],
        'match'  => {
            'action'   => 'insert',
            'location' => 'before',
        }
    },
    {
        'action' => 'insertAfter',
        'params' => ['testdiv', 'span', {
            'id'    => 'testIA',
            'class' => 'IAclass',
        }],
        'match'  => {
            'action'   => 'insert',
            'location' => 'after',
        }
    },
    {
        'action' => 'insertAfter',
        'params' => [$obj, 'script', {
            'id'    => 'testIA',
            'text'  => 'alert();',
        }],
        'match'  => {
            'action'   => 'insert',
            'location' => 'after',
        }
    },
    {
        'action' => 'append',
        'params' => ['testdiv', 'span', {
            'id'    => 'testA',
            'class' => 'Aclass',
        }],
    },
    {
        'action' => 'append',
        'params' => ['testdiv', $obj],
    },
    {
        'action' => 'update',
        'params' => ['testdiv', {
            'id'    => 'testU',
            'class' => 'Uclass',
        }],
    },
    {
        'action' => 'delete',
        'params' => ['testU'],
    }
);
foreach my $a (@actions) {
    my $each = IBEX::RenderObject::Element->new();
    ok( $each->action($a->{'action'}, @{$a->{'params'}}), 'Action: '.$a->{'action'}.' created' );
    if (exists $a->{'match'}) {
        foreach my $p (keys %{$a->{'match'}}) {
            is( $each->{$p}, $a->{'match'}->{$p}, 'Stored '.$p.': '.$each->{$p});
        }
    }
    else {
        is( $each->{'action'}, $a->{'action'}, 'Stored action: '.$each->{'action'});
    }
}

ok( $obj->action(), 'can call $obj->action() without params' );

ok( $obj->append_child(), 'can call $obj->append_child() without params' );
ok( $obj->append_child({}), 'can call $obj->append_child({}) does not append' );
ok( $obj->append_child('script', {'text'=>'run();'}), 'test append works with script' );

ok( my $div = $obj->append_child('div', {'innerHTML'=>'text'}), 'can call $obj->append_child()' );

ok( $div->insert_before('img', {'id'=>'added','className'=>'imgclass'}), 'can call $obj->insert_before()' );
ok( $div->insert_after('input', {'className'=>'inputclass'}), 'can call $obj->insert_after()' );
ok( !$div->insert_after({'div'=>{'id'=>'notadded','class'=>'broken'}}), 'this will not insert' );

ok( $obj->create(), 'can call $obj->create() without params' );

ok( $obj->get_children(), 'can call $obj->get_children() without params' );

ok( $obj->get_html(), 'can call $obj->get_html() without params' );

ok( $obj->get_jsonable(), 'can call $obj->get_jsonable() without params' );

ok( $obj->get_element_by_id('added'), 'get_element_by_id found added.' );
ok( !$obj->get_element_by_id('notadded'), 'get_element_by_id did not find notadded.' );

# test set_attribs
my @cases = (
    {
        'params' => [
        {
            'id'  => 'newID',
        }
        ],
        'match'  => {
            'id'  => 'newID',
        }
    },
    {
        'params' => [
        'id',
        'newID'
        ],
        'nomatch' => {
            'id'  => 'newID',
        },
    },
    {
        'params' => [
        {
            'children' => [
            $obj,
            $div
            ]
        }
        ],
    },
    {
        'params' => [
        {
            'children' => $obj,
        },
        ],
        'match' => {
            'children' => $obj,
        }
    },
    {
        'params' => [
        {
            'newline' => 1,
        },
        ],
    },
    {
        'params' => [
        {
            'newline' => 0,
        },
        ],
    },
    {
        'params' => [
        {
            'children' => [{'id'=>'wrong'}],
        },
        ],
        'nomatch' => {
            'children' => 1,
        }
    }
);
foreach my $case (@cases) {
    my $each = IBEX::RenderObject::Element->new();
    ok( $each->set_attribs(@{$case->{'params'}}), 'set some attributes');
    if ( exists $case->{'match'} ) {
        foreach my $match (keys %{$case->{'match'}}) {
            is($each->{'attribs'}->{$match}, $case->{'match'}->{$match}, 'match '.$match);
        }
    }
    if ( exists $case->{'nomatch'} ) {
        foreach my $match (keys %{$case->{'nomatch'}}) {
            isnt($each->{'attribs'}->{$match}, $case->{'nomatch'}->{$match}, 'not match '.$match);
        }
    }
}

# Test display of content of '0'.
my $tag = 'span';
$obj = IBEX::RenderObject::Element->new($tag, {'innerHTML' => 0});
is($obj->get_html, "<$tag>0</$tag>", "0 innerHTML displayed");

$obj = IBEX::RenderObject::Element->new($tag, {'text' => 0});
is($obj->get_html, "<$tag>0</$tag>", "0 text displayed");
