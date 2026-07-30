#tests IBEX::Utils::get_root
use Test::More 'no_plan';
push(@INC, '..');
use_ok('IBEX::Utils');

TestPackage::test_root();

is(IBEX::Utils::get_root(), $TestPackage::ROOT, 'get_root uses the previously-set $ROOT');


my $root = IBEX::Utils::get_root();
ok($root =~ /ibex/, "get_root is working");

package TestPackage;
	sub test_root {
		our $ROOT = 'ibex2';
		Test::More::like(IBEX::Utils::get_root(), qr/\Q$ROOT/, 'get_root is working for scoped $ROOT');
	}