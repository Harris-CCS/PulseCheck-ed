#test assumptinos about how 'local' works

use Test::Simple tests => 8;

our $var1;
our $var2;

ok(! $var1, "original blank value var1");
ok(! $var2, "original blank value var2");
set_vars();
ok($var1 == 1, "original value var1");
ok($var2 == 2, "original value var2");
localized_vars();
ok($var1 == 1, "original value var1 after local call");
ok($var2 == 2, "original value var2 after local call");


sub set_vars{
	$var1 = 1;
	$var2 = 2;
}

sub localized_vars{
	local ($var1,$var2) = (100,200) if(1);
	ok($var1 == 100, "localized package 'our' var1 is ok");
	ok($var2 == 200, "localized package 'our' var2 is ok");
}