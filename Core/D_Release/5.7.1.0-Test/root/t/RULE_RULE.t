use strict;

use Test::More tests => 15;
use Data::Dumper;
use TestMethods;

our $ROOT = get_root();

require "${ROOT}link\\RulesEngine\\RULE\\RULE.pm";

my ( $rule, $error );

( $rule, $error ) = RULE::RULE->new ();
ok ( ! $rule, 'RULE object not returned' );
is ( $error, 'Invalid rule specification on first parameter (rule)', 'Error from RULE OK' );

my %tmp_rule = ();
( $rule, $error ) = RULE::RULE->new ( \%tmp_rule );
ok ( ! $rule, 'RULE object not returned' );
is ( $error, "'name' parameter required for rule creation", 'Error from RULE OK' );

$tmp_rule{'name'} = "tmprule1";
( $rule, $error ) = RULE::RULE->new (  \%tmp_rule  );
ok ( ! $rule, 'RULE object not returned' );
is ( $error, "'rule' parameter required for rule creation", 'Error from RULE OK' );

$tmp_rule{'rule'} = 'RETURN TRUE';
( $rule, $error ) = RULE::RULE->new (  \%tmp_rule  );
ok ( ! $rule, 'RULE object not returned' );
is ( $error, "'type' parameter required for rule creation", 'Error from RULE OK' );

$tmp_rule{'type'} = 'tmp_rule';
( $rule, $error ) = RULE::RULE->new (  \%tmp_rule  );
ok ( $rule, 'RULE object not returned' );
is ( $error, undef, 'No Error from RULE OK' );
is ( length $rule->{'id'}, 12, 'Length of random ID - OK' );

$tmp_rule{'id'} = '123456789ABC';
( $rule, $error ) = RULE::RULE->new (  \%tmp_rule  );
ok ( $rule, 'RULE object not returned' );
is ( $error, undef, 'No Error from RULE OK' );
is ( length $rule->{'id'}, 12, 'Length of assigned ID - OK' );
is ( $rule->{'id'}, '123456789abc', 'Content of assigned ID - OK' );
