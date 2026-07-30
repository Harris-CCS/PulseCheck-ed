use strict;
use Test::More 'no_plan';
use_ok('IBEX::PostScript::Barcode');

my $h = 72;
my $v = 465;
my $out = IBEX::PostScript::Barcode::barcode39($h, $v, 0000050000, 1);
ok($out, "IBEX::PostScript::Barcode, rotated barcode39() output successful");
like($out, qr/$v $h moveto/, 'Rotation found in output');

$out = IBEX::PostScript::Barcode::barcode39($h, $v, 0000050000);
ok($out, "IBEX::PostScript::Barcode, standard barcode39() output successful");
like($out, qr/$h $v moveto/, 'Rotation not found in output');
like($out, qr/1 setlinewidth/, 'Standard line width found for short enough line');

$out = IBEX::PostScript::Barcode::barcode39($h, $v, '00000000005000000000');
ok($out, "IBEX::PostScript::Barcode, standard barcode39() output with long line successful");
like($out, qr/\Q0.75 setlinewidth/, 'Longer line width found for long line');

$out = IBEX::PostScript::Barcode::barcode39($h, $v, 0000050000, 0, 1);
ok($out, "IBEX::PostScript::Barcode, standard barcode39() output with value successful");
like($out, qr/show stroke/, 'Found output code for value');

my @a = [ 'n', 'w', 'n', 'n', 'w', 'n', 'w', 'n', 'n' ];
my $val = 465;

$out = IBEX::PostScript::Barcode::b392ps(@a, \$val, 72, 1, '*', 1);
ok($out, "IBEX::PostScript::Barcode, rotated b392ps() successful");
like($out, qr/\Q-25 0 rlineto/, 'Rotation found in output');

$out = IBEX::PostScript::Barcode::b392ps(@a, \$val, 72, 1, '*', 0);
ok($out, "IBEX::PostScript::Barcode, standard b392ps() successful");
like($out, qr/\Q0 -25 rlineto/, 'Rotation not found in output');

$out = IBEX::PostScript::Barcode::b392ps(undef, \$val, 72, 1, '*', 0);
ok(!$out, "No output without reference to array of data for output");

ok(!IBEX::PostScript::Barcode::code39(), 'No return from code39 without input');