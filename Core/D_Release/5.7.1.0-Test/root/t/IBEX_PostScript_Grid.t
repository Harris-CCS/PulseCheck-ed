use strict;
use Test::More 'no_plan';
use Data::Dumper;
use_ok('IBEX::PostScript::Grid');
use_ok('IBEX::DB');

my $DB = IBEX::DB->allocate();
my $SITE = 1;
my $font = $DB->select_row( 'SELECT psfont FROM org WHERE site=1' )->{'psfont'};
$DB->execute( 'UPDATE org SET psfont=? WHERE site=?', 'Arial', $SITE );

my $g = new IBEX::PostScript::Grid(horizontal => 10, vertical => 20, fontsize => 10, landscape => 1);
ok(ref($g), "IBEX::PostScript::Grid->new(), object created");
is($g->{'page_width'}, 792, 'default landscape page width OK');
is($g->{'table_width'}, 0, 'table_width OK');

my $g = new IBEX::PostScript::Grid(horizontal => 10, vertical => 20, fontsize => 10, paper => 'executive');
ok(ref($g), "IBEX::PostScript::Grid->new(), object created");
is($g->{'page_width'}, 522, 'executive profile page width OK');
is($g->{'table_width'}, 0, 'table_width OK');

my $g = new IBEX::PostScript::Grid(vertical => 100, horizontal => 10);
is(IBEX::PostScript::Grid::char_length('aa'),       11.2896,  '(aa)           - char_length(), successful');
is(IBEX::PostScript::Grid::char_length('aaaa', 10), 22.5792,  '(aaaa)         - char_length(), successful');
is(IBEX::PostScript::Grid::char_length('aaaa', 8),  18.06336, '(aaaa) size 8  - char_length(), successful');
is(IBEX::PostScript::Grid::char_length('aaaa', 12), 27.09504, '(aaaa) size 12 - char_length(), successful');
is(IBEX::PostScript::Grid::char_length('aaaa', 14), 31.61088, '(aaaa) size 14 - char_length(), successful');

$g->{'table_width'} = 68.0272108843537;
$g->{'data_bold'} = [1,0,0,0];
$g->{'last_bottom_line'} = 0;
$g->{'settings'}->{'landscape'} = 0;
my $fontsize  = 10;
my $fontface  = undef;
my $drawlines = 1;
my $hline     = IBEX::PostScript::Grid::TOP_HLINE();
my %vals = (
  '184.319727891156' => 'head3',
  '258.724489795918' => 'head4',
  '96.3095238095238' => 'head2',
  '10'               => 'head1',
);

ok($g->_ps_row($fontsize, $fontface, 0, $drawlines, $hline, \%vals), '_ps_row() line 0, successful');
my @line = split ( /\n/, $g->get_row(0) );
ok ( $line[0] =~ /Arial/,   'default (Arial) fontface - OK' );
ok ( $line[0] =~ /Bold/,    'bold output - OK' );
ok ( $line[6] =~ /rlineto/, 'horizantal top cell border - OK' );
ok ( $line[8] =~ /rmoveto/, 'no horizantal bottom cell border - OK' );

my $fontface  = 'TimesNewRoman';
my $drawlines = 1;
my $hline     = IBEX::PostScript::Grid::NO_HLINE();
ok($g->_ps_row($fontsize, $fontface, 1, $drawlines, $hline, \%vals), '_ps_row() line 0, successful');
my @line = split ( /\n/, $g->get_row(1) );
ok ( $line[0] =~ /TimesNewRoman/, 'supplied (TimesNewRoman) fontface - OK' );
ok ( $line[0] !~ /Bold/,          'normal output - OK' );
ok ( $line[6] =~ /rmoveto/,       'no horizantal top cell border - OK' );
ok ( $line[8] =~ /rmoveto/,       'no horizantal bottom cell border - OK' );

my $hline     = IBEX::PostScript::Grid::BOTTOM_HLINE();
ok($g->_ps_row($fontsize, $fontface, 2, $drawlines, $hline, \%vals), '_ps_row() line 0, successful');
my @line = split ( /\n/, $g->get_row(2) );
ok ( $line[6] =~ /rmoveto/, 'no horizantal top cell border - OK' );
ok ( $line[8] =~ /rlineto/, 'no horizantal bottom cell border - OK' );

my $hline     = IBEX::PostScript::Grid::BOTH_HLINE();
ok($g->_ps_row($fontsize, $fontface, 3, $drawlines, $hline, \%vals), '_ps_row() line 0, successful');
my @line = split ( /\n/, $g->get_row(3) );
ok ( $line[6] =~ /rlineto/, 'horizantal top cell border - OK' );
ok ( $line[8] =~ /rlineto/, 'horizantal bottom cell border - OK' );


my $g = new IBEX::PostScript::Grid(horizontal => 10, vertical => 20, fontsize => 10, colwidths => [40, 80]);
ok(ref($g), "IBEX::PostScript::Grid->new(), object created");
is($g->{'page_width'},        612, 'default profile page width OK');
is($g->{'last_col'},            1, 'last_col value OK');
is($g->{'col_fixed'}->[0],  352.8, 'col_fixed[0] OK');
is($g->{'col_fixed'}->[1],  705.6, 'col_fixed[0] OK');
is($g->{'table_width'},    1068.4, 'table_width OK');


$g->add_row([ 'head1', 'head2', 'head3', 'head4' ], 1);
ok( !$g->_render(0, 'fontface', 8), "_render(), Failure with invalid arguments");
ok(  $g->_render(1, 'fontface', 0), "_render(), Successful with valid arguments");

my $g = new IBEX::PostScript::Grid(horizontal => 10, vertical => 100);
is($g->add_row([ 'head1', 'head2', 'head3', 'head4' ], 1),              0, "1 add_row(), successful");
is($g->add_row([ 'DATA1HAPPY', 'DATA2HAPPY', 'DATA3SAD', 'DATA4SAD' ]), 1, "2 add_row(), successful");
is($g->add_row([ 'AA',         'BB',         'Cc',       'dD' ]),       2, "3 add_row(), successful");
is($g->add_row([ 'Ab',         'cd',         'EF',       'gH' ]),       3, "4 add_row(), successful");

my @line1 = (
  '10 100 moveto',
  '10 87 moveto',
  '10 74 moveto',
  '10 61 moveto',
);
my @line20 = (
  '12 100 moveto',
  '12 87 moveto',
  '12 74 moveto',
  '12 61 moveto',
);
my @vert = ( 0, 87, 74, 61, 48 ); 
my $row=0;
for ( 1 .. 5 ) {
  my $render = $g->render_next(1, 'TimesNewRoman');
  if ( $_ == 5 ) {
    ok( ! $render, "render_next() returns no data for row $_ - OK");
    last;
  }
  ok($render, "render_next() for row $_ - OK");
  @line = split /\n/, $render;
  is (scalar @line, 28, "rendered output lines for row $_ OK");
  if ( $_ == 1 ) {
    is($line[0], '/TimesNewRoman-Bold-ISO findfont 10 scalefont setfont', 'line 1 OK' );
  } else {
    is($line[0], '/TimesNewRoman-ISO findfont 10 scalefont setfont', 'line 1 OK' );
  }
  is($line[1], $line1[$row], "cell indent and row spacing for row $row OK" );
  is($line[2], '0.5 setlinewidth', 'setlinewidth OK');
  is($line[20], $line20[$row], "text indent for first cell in row $row OK");
  my $res = $g->get_row();
  ok($res, 'get_row(),successful');
  is($render, $res, 'Render / get_row results match');
  my $res1 = $g->get_vertical();
  is($res1, $vert[$_], "get_vertical() of $vert[$_] - OK");
  $row++;
}

ok($g->set_vertical(640),          "set_vertical(), successful");
is($g->{'vertical'}, 640,          "set_vertical(), value is set to 640");
ok($g->rowcount(),                 "rowcount(), successful, rows=" . $g->rowcount());

ok($g->reset(),                    "reset(), successful");
ok($g->{'render_count'} == 0,      "render_count set to zero from reset()");
ok($g->{'LAST_BOTTOM_LINE'} == '', "LAST_BOTTOM_LINE set to NULL from reset()");
ok($g->{'data_count'} == 0,        "data_count set to zero from reset()");
ok($g->reset(),                    "reset() successful");
ok(!defined($g->{'OUTPUT'}),       "reset() success, OUTPUT reset to undefined");
ok(!defined($g->{'VERT_TRACK'}),   "reset() success, VERT_TRACK reset to undefined");

$DB->execute( 'UPDATE org SET psfont=? WHERE site=?', $font, $SITE );
