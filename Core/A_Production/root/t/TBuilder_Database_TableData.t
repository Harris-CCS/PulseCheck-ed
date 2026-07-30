#!/usr/bin/perl

use strict;
use warnings;

use Test::More qw/no_plan/;

use TestMethods;
use TBuilder_TestMethods;

BEGIN { use_ok('TBuilder::Database::TableData'); }

my $obj;
# Run some creation scenarios
$obj = test_object('TBuilder::Database::TableData');
$obj = test_object('TBuilder::Database::TableData', {'site'=>'1','table'=>'org','fields'=>['opts','root'],'order'=>'site'});

ok( $obj->get_table(), 'can call $obj->get_table() without params' );
ok( $obj->get_table({'fields'=>['webroot']}), 'can call $obj->get_table()' );

ok( $obj->select_row(), 'can call $obj->select_row() without params' );

# skip $obj->update_rows()
# skip $obj->insert_row()
# skip $obj->run()

ok( $obj->fields(), 'can call $obj->fields() without params' );
ok( $obj->fields('webroot'), 'can call $obj->fields() with field string' );
ok( $obj->fields(['root','webroot']), 'can call $obj->fields() with field array' );
ok( $obj->fields({'fields'=>[{'req'=>1}]}), 'can call $obj->fields() with options hash' );

is( $obj->table(), 'org', 'table() returns saved org' );
is( $obj->table({'table'=>'nct'}), 'nct', 'table({table=>nct}) returns nct' );

ok( $obj->where(), 'can call $obj->where() without params' );
