use strict;
use warnings;

use Test::More qw/no_plan/;
use TestMethods;
use_ok('IBEX::PostScript');
use_ok('IBEX::EMR::Print::Font_constants');

isa_ok(IBEX::EMR::Print::Font_constants::set_postscript_fonts(), 'IBEX::PostScript', 'IBEX::PostScript object returned when setting fonts');

my $boldstring = IBEX::EMR::Print::Font_constants::PS_BOLD_MARKUP();
unlike(IBEX::EMR::Print::Font_constants::escape_ps($boldstring), qr/$boldstring/, 'Bold markup replaced');

my $italstring = IBEX::EMR::Print::Font_constants::PS_ITALIC_MARKUP();
unlike(IBEX::EMR::Print::Font_constants::escape_ps($italstring), qr/$italstring/, 'Italic markup replaced');

my $smallstring = IBEX::EMR::Print::Font_constants::PS_SMALL_MARKUP();
unlike(IBEX::EMR::Print::Font_constants::escape_ps($smallstring), qr/$smallstring/, 'Small markup replaced');

my $normstring = IBEX::EMR::Print::Font_constants::PS_NORM_MARKUP();
unlike(IBEX::EMR::Print::Font_constants::escape_ps($normstring), qr/$normstring/, 'Normal markup removed');
