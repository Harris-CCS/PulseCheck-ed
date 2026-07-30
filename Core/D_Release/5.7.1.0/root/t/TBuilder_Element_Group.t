#!/usr/bin/perl

use strict;
use warnings;

use Test::More qw/no_plan/;

use TestMethods;
use TBuilder_TestMethods;
use IBEX::RenderObject;
use TBuilder::Element::Part;
use TBuilder::Widget;

BEGIN { use_ok('TBuilder::Element::Group'); }

# Start with testing 'TBuilder::Element::Group'
my $obj = make_object('Group');

ok( $obj->find, 'find() returns data' );
ok( $obj->find('part'), 'find(part) returns data' );
check_json( $obj->toJson, 'toJson() returns valid json' );

