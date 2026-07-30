#!/usr/bin/perl

use strict;
use warnings;

use Test::More qw/no_plan/;

use lib '..';

BEGIN { use_ok('IBEX::DataItems'); }
eval { my $obj = IBEX::DataItems->new(); };
like( $@, qr/Data items not found/, 'parameters required to create object IBEX::DataItems' );

my $data_items = 'x' x 400;

my @params = (
    $data_items,
    { 'data_items' => $data_items },
    { 'org'        => { 'data_items' => $data_items } },
    { 'site'       => 1 },
    { 'org'        => { 'site'       => 1 } },
);

foreach my $param (@params) {
    foreach my $page (keys %{IBEX::DataItems::ITEMS()}) {
        if (ref $param) {
            $param->{'page'} = $page;
        }
        ok( my $obj = IBEX::DataItems->new($param), 'can create object IBEX::DataItems' );
        isa_ok( $obj, 'IBEX::DataItems', 'object $obj' );
        if (!ref $param) {
            isnt( $obj->_valid_page, 1, '_valid_page() returns false' );
            isnt( $obj->_valid_item, 1, '_valid_item() returns false' );
            isnt( $obj->_valid_item('none'), 1, '_valid_item(none) returns false' );
            isnt( $obj->page, $page, 'Does not have a page set' );
            ok( $obj->get_hash, 'Returns empty hash' );
            eval { $obj->get; };
            like( $@, qr/is not a valid page/, 'Send an empty get dies.' );
            is( $obj->page($page), $page, 'Sets page' );
        }
        ok( $obj->_valid_page($page), '_valid_page('.$page.') returns true' );
        ok( $obj->get_hash($page), 'get_hash with param returns hash' );
        is( $obj->page, $page, 'Returns page' );
        ok( my $hash = $obj->get_hash, 'Returns hash' );
        foreach my $item (keys %{IBEX::DataItems::ITEMS->{$page}}) {
            ok( $obj->_valid_item($item), '_valid_item('.$item.') returns true' );
            ok( $hash->{$item}, "$page: $item found in hash." );
            ok( $obj->get($item), "$page: $item found in object." );
        }
        eval { $obj->get('none'); };
        like( $@, qr/is not a valid item for/, 'not a valid data item' );
        eval { $obj->get('none','none'); };
        like( $@, qr/is not a valid page/, 'not a valid page' );
    }
}
