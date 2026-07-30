use strict;
use Test::More 'no_plan';
use_ok('IBEX::PostScript');

my $psobj = IBEX::PostScript->new();
ok(ref($psobj),                "IBEX::PostScript, new() object set successfully");
ok($psobj->_get_server_font(), "IBEX::PostScript,_get_server_font() object set successfully");

my $fc   = 'face_iso';
my $size = 10;
ok($psobj->_ps_font($fc, $size), "IBEX::PostScript, _ps_font() successful");
ok($psobj->ps_font($size),              "IBEX::PostScript, ps_font() successful");
ok($psobj->ps_font_bold($size),         "IBEX::PostScript, ps_font_bold() successful");
ok($psobj->ps_font_italic($size),       "IBEX::PostScript, ps_font_italic() successful");
ok($psobj->ps_font_bold_italic($size),  "IBEX::PostScript, ps_font_bold_italic() successful");
ok($psobj->ps_start(),                  "IBEX::PostScript, ps_start() successful");
ok($psobj->escape('()\A') == '\(\)\\A', "IBEX::PostScript, escape(), successful");