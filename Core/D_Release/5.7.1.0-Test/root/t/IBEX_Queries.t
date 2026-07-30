use strict;
use Test::More 'no_plan';
use IBEX::Queries;

my %order_query = (
                    'query_num' => '1',
                    'sequence' => '100',
                    'req' => 'Y',
                    'losecs' => '22972882',
                    'value' => '0',
                    'description' => 'numtest description',
                    'display_value' => '0',
                    'timestamp' => '20110621115944',
                    'usr' => '70826',
                    'mnemonic' => 'numtest',
					'status' => 'A',
                  );

my %inactive_order_query = (
                    'query_num' => '2',
                    'sequence' => '101',
                    'req' => 'Y',
                    'losecs' => '22972883',
                    'value' => '0',
                    'description' => 'numtest description',
                    'display_value' => '0',
                    'timestamp' => '20110621115944',
                    'usr' => '70826',
                    'mnemonic' => 'numtest',
					'status' => 'I',
                  );				  
				  
my $ord = IBEX::Queries->new();
ok(ref($ord) eq undef, 'Empty constructor call failed');

my @test_array, 
my $test_scalar;
my %empty_hash;
my $false_params = \@test_array;
my $ord = IBEX::Queries->new($false_params);
ok(ref($ord) eq undef, 'Invalid parameters passed to constructor 1');
$false_params = \$test_scalar;
my $ord = IBEX::Queries->new($false_params);
ok(ref($ord) eq undef, 'Invalid parameters passed to constructor 2');
				  
my $query = IBEX::Queries->new(\%order_query);
isa_ok($query, ref {}, 'Get expected ord_queries');
is($query->get_display_value(), $order_query{'display_value'}, 'Display value returns as expected');
is($query->get_mnemonic(), $order_query{'mnemonic'}, 'mnemonic returns as expected');
is($query->get_sequence(), $order_query{'sequence'}, 'sequence returns as expected');
is($query->get_value(), $order_query{'value'}, 'value returns as expected');
is($query->get_description(), $order_query{'description'}, 'description returns as expected');
ok($query->is_active(), 'query status is active');

$query = IBEX::Queries->new(\%inactive_order_query);
ok(!$query->is_active(), 'query status is inactive');