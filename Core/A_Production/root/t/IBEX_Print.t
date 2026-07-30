use strict;

use Test::More 'no_plan';
use TestMethods;
use_ok('IBEX::AUTH');
use_ok('IBEX::DB');
use_ok('IBEX::OrgOptions');
use_ok('IBEX::Print');

END { cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT}     = sub { exit; };
$SIG{BREAK}   = sub { exit; };
$SIG{TERM}    = sub { exit; };

my $DB   = IBEX::DB->create();
my $USER = 9999;
my $SITE = 255;
$IBEX::AUTH::USER_SITE = $SITE;
my $IBEX = 20030128111945;

my $PAT = get_test_patient({'site' => $SITE, 'ibex' => $IBEX})->get_all_fields();
set_field('org', "site=1", 'psfont', 'Times');
my $ORG = $DB->select_row('SELECT * FROM org WHERE site=?', $SITE);

substr($ORG->{'opts'}, 63, 1) = 'X';
my @lines      = ('This is a test', 'This is only a test', "And nothing\nBut a test\n");
my $nameline   = "patient info";
my $prepline   = "prepared by info";
my $hospital   = "hospital info";
my $title      = "title";
my $copywright = 'COPYWRIGHT';
my $patline    = 'Name: ' . $PAT->{'lname'} . ', ' . $PAT->{'fname'} . ' ' . $PAT->{'mname'} . '  Age: ' . $PAT->{'age'} . $PAT->{'ageunits'} . '  Gender: ' . $PAT->{'gender'} . '  File: ' . $IBEX;
my $text       = 'Just Some Test Text';

my @data_B = IBEX::Print::text2ps(\@lines, $nameline, $prepline, $hospital, $title);
ok((scalar(@data_B) == 9), "Successful test2ps() array return number of items=[" . scalar(@data_B) . "]");

my $tmpfile = "test2ps.txt";

open(FO, '>', $tmpfile);
map { print FO $_; } @data_B;
close FO;

open(FI, "$tmpfile");
my @tmp = <FI>;
close FI;

ok((scalar(@tmp) == 75), "Successful text2ps() File read/write return number of items=[" . scalar(@tmp) . "]");

substr($ORG->{'opts'}, 63, 1) = 'T';
my @data_B = IBEX::Print::text2ps(\@lines, $nameline, $prepline, $hospital, $title, $ORG, $PAT);
ok((scalar(@data_B) == 9), "Successful test2ps() ORG HASH 63rd placement equals T");

ok(IBEX::Print::_ps_eop(1, 1) =~ /times/i, "IBEX::Print::_ps_eop(), Successful value return");
my $line = @lines;

our $copyright;
my $long_note = 'Now is the time for all good men to come to the aid of their country. Long live the King';
ok(IBEX::Print::_pcl_head($title, $hospital, \$line) !~ /^\n}/, "IBEX::Print::_pcl_head() Successful value return");
is($line, 3, "IBEX::Print::_pcl_head() Successful line count adjustment");
ok(IBEX::Print::_pcl_head($title, $hospital, \$line, { 'top_margin' => 3 }) =~ /^\n{3,}/, "IBEX::Print::_pcl_head() Successful value return");
is($line, 6, "IBEX::Print::_pcl_head() Successful line count adjustment");
ok(IBEX::Print::_pcl_eop($patline, $prepline, $copyright, $line), "IBEX::Print::_pcl_eop(), successful value return");
ok(IBEX::Print::text2pcl([$text], $patline, $prepline, $copyright, $hospital, $line), "text2pcl(), successful value return");
ok(IBEX::Print::_get_prog(), "get_prog(), Successful value return");

my %settings;
ok(IBEX::Print::text2pcl([$text], $patline, $prepline, $copyright, $hospital, $line, \%settings), "text2pcl(), successful value return");
is($settings{'top_margin'},     3, "Default 'top_margin' OK" );
is($settings{'bottom_margin'},  0, "Default 'bottom_margin' OK" );
is($settings{'left_margin'},    4, "Default 'left_margin' OK" );
is($settings{'right_margin'},   2, "Default 'right_margin' OK" );
is($settings{'pcl_width'},     74, "Default 'pcl_width'  OK" );
is($settings{'pcl_length'},    53, "Default 'pcl_length' OK" );
is($settings{'landscape'},      0, "Default 'landscape'  OK" );
is($settings{'pitch'},          0, "Default 'pitch' OK" );
is($settings{'footer_height'},  3, "Default 'footer_height' OK" );

%settings = ( 'top_margin' => 0, 'bottom_margin' => 0, 'left_margin' => 0, 'right_margin' => 0 );
ok(IBEX::Print::text2pcl([$text], $patline, $prepline, $copyright, $hospital, $line, \%settings), "text2pcl(), successful value return");
is($settings{'top_margin'},     0, "Set 'top_margin' OK" );
is($settings{'bottom_margin'},  0, "Set 'bottom_margin' OK" );
is($settings{'left_margin'},    0, "Set 'left_margin' OK" );
is($settings{'right_margin'},   0, "Set 'right_margin' OK" );
is($settings{'pcl_width'},     80, "Base 'pcl_width'  OK" );
is($settings{'pcl_length'},    56, "Base 'pcl_length' OK" );

ok(IBEX::Print::text2pcl([$text], $patline, $prepline, $long_note, $hospital, $line, \%settings), "text2pcl(), successful value return");
is($settings{'footer_height'},  4, "Adjusted 'footer_height' OK" );

unlink $tmpfile;

# Test IBEX::Print::wrap
# Printer types:
#  P = PS
#  C = PCL
#  X = XML

# PostScript is not wrapped, but the indent is applied
for (0, 2, 4, 8) {

  # do a check with the text shorter than the wrap length
  my $text = IBEX::Print::wrap('P', ('A' x 60), 78, $_);
  my @lines = split /\n/, $text;
  ok((length $text) == (60 + $_), 'PS  - length of returned text = ' . (length $text));
  ok($text eq (' ' x $_) . ('A' x 60), 'indentation text');

  # do a check with the text longer than the wrap length
  $text = IBEX::Print::wrap('P', ('B' x 300), 78, $_);
  @lines = split /\n/, $text;
  ok((length $text) == (300 + $_), 'PS  - length of returned text = ' . (length $text));
  ok($text eq (' ' x $_) . ('B' x 300), 'indentation text');
}

# The last line length being 1 longer is correct as there is no wrap to remove the trailing blank.
for ('Aaaa ', 'Bbbb ', 'Cccc ') {
  my $text = IBEX::Print::wrap('X', $_ x 60, 78, 0);
  my @lines = split /\n/, $text;
  ok(length $text == 300,    'XML  - length of returned text = ' . length $text);
  ok(scalar @lines == 4,     'XML - lines of split text = ' . scalar @lines);
  ok(length $lines[0] == 74, 'XML - length of first line = ' . length $lines[0]);
  ok(length $lines[3] == 74, 'XML - length of last line = ' . length $lines[3]);
}

# test the wrap length and of the lines in each format for PCL
for ('Aaaa ', 'Bbbb ', 'Cccc ') {
  my $text = IBEX::Print::wrap('C', ($_ x 60), 72, 0);
  my @lines = split /\n/, $text;
  ok(length $text == 300,    'PCL - length of returned text = ' . length $text);
  ok(scalar @lines == 5,     'PCL - lines of split text = ' . scalar @lines);
  ok(length $lines[0] == 69, 'PCL - length of first line = ' . length $lines[0]);
  ok(length $lines[4] == 19, 'PCL - length of last line = ' . length $lines[4]);
}

# check indent wrapping on multiple lines
my $text = IBEX::Print::wrap('C', ('Abcd ' x 60), 64, 8);
my @lines = split /\n/, $text;
ok(length $text == 340,    'PCL multi lint wrap - length of returned text = ' . length $text);
ok(scalar @lines == 5,     'PCL multi lint wrap - lines of split text = ' . scalar @lines);
ok(length $lines[0] == 72, 'PCL multi lint wrap - length of first line = ' . length $lines[0]);
for (0 .. 4) {
  ok(substr($lines[$_], 0, 9) eq (' ' x 8) . 'A', 'PCL multi lint wrap - indent text of line = ' . $_);
}
ok(length $lines[4] == 47, 'PCL multi lint wrap - length of last line = ' . length $lines[4]);

# Test IBEX::Print::_ps_eop
$IBEX::Print::lib03_pshoffset = undef;
$IBEX::Print::lib03_PSNORMS = undef;
$IBEX::Print::PSHEADING = undef;
$IBEX::Print::lib03_PREP = undef;
$IBEX::Print::COPYWRIGHT = undef;
$IBEX::Print::lib03_NAME = undef;
$IBEX::Print::lib03_PAGES = undef;

our $lib03_PSNORMS = '/Helvetica findfont 8 scalefont setfont';
our($PSHEADING, $lib03_PREP, $COPYWRIGHT, $lib03_NAME, $lib03_PAGES);

our $ROOT = get_root();
ok($ROOT,    '$ROOT has value');
ok(-e $ROOT, '$ROOT exists');

my $file = $ROOT . 'inc' . $IBEX::DIR . $SITE . $IBEX::DIR . 'lib03-test-pcl2ps.txt';

my @text = ();

my $prep = '';
my $cw;
my $n;

# Check the base format of the end of page
set_indents();
do_test(1, undef, '', '%stop body view', ' 20 520 40 rectstroke ', '', '30 48 moveto', "($n) show stroke", '30 38 moveto', "($prep 0 of 0) show stroke", '30 28 moveto', "($cw) show stroke");

# Supply PSHEADING and lib03_PSNAME
$PSHEADING = 'HEADING';
set_indents();
do_test(2, undef, '', '%stop body view', ' 20 520 40 rectstroke ', '', '30 48 moveto', '(' . (' ' x 119) . ') show stroke', '30 38 moveto', "($prep 1 of 1) show stroke", '30 28 moveto', "($cw) show stroke");

# Supply lib03_PSNAME and no PSHEADING
$PSHEADING = '';
set_indents();
do_test(3, undef, '', '%stop body view', ' 20 520 40 rectstroke ', '', '30 48 moveto', '(' . (' ' x 119) . ') show stroke', '30 38 moveto', "($prep 2 of 2) show stroke", '30 28 moveto', "($cw) show stroke");

# Supply COPYRIGHT
$PSHEADING  = '';
$lib03_NAME = '';
set_indents();
do_test(4, undef, '', '%stop body view', ' 20 520 40 rectstroke ', '', '30 48 moveto', "($prep) show stroke", '30 38 moveto', "($prep 3 of 3) show stroke", '30 28 moveto', "($cw$COPYWRIGHT) show stroke");

# Supply lib03_PREP
$PSHEADING  = '';
$COPYWRIGHT = '';
set_indents();
do_test(5, undef, '', '%stop body view', ' 20 520 40 rectstroke ', '', '30 48 moveto', "($n) show stroke", '30 38 moveto', "($prep 4 of 4) show stroke", '30 28 moveto', "($cw) show stroke");

# Supply a value for $lib03_PAGES with flag for total pages
$PSHEADING   = '';
$lib03_NAME  = '';
$COPYWRIGHT  = '';
$lib03_PREP  = '';
$lib03_PAGES = 3;
do_test(
  6,
  1,                          # flag to use 'Total Pages'
  '',
  '%stop body view',
  ' 20 520 40 rectstroke ',
  '',
  '30 48 moveto',
  "($n) show stroke",
  '30 38 moveto',
  '(' . (' ' x 119) . ' 5 of ~~TOTPAGES~~) show stroke',
  '30 28 moveto',
  "($cw) show stroke"
);

# Test IBEX::Print::make_print
my $incdir  = $ROOT . 'inc' . $IBEX::DIR . '255' . $IBEX::DIR;
my $tempdir = $ROOT . 'temp' . $IBEX::DIR;
my $file    = $ROOT . 'inc' . $IBEX::DIR . '255' . $IBEX::DIR . 'lib03-test-make_print.txt';

# Make sure the printer is defined to allow testing
my $dname = 'lib03test';
my %printer = %{ $DB->select_row('SELECT num,dname FROM dvc WHERE site=? AND dname=?', $SITE, $dname) };
is($printer{'dname'}, $dname, "'$dname' printer found");
my $pnum = $printer{'num'};

# Make sure the 'org' entry exists'
my $org_sql = 'SELECT * FROM org WHERE site=?';
my %ORG = %{ $DB->select_row($org_sql, $SITE) };
if ($ORG{'site'} ne '255') {
  %ORG = %{ $DB->select_row($org_sql, 1) };
  delete $ORG{'repid'};
  $ORG{'name'}   = "Test Site 255";
  $ORG{'site'}   = $SITE;
  $ORG{'status'} = 'I';
  substr $ORG{'opts'}, IBEX::OrgOptions::PRINT_QUEUE(), 1, IBEX::OrgOptions::NO();
  table_insert('org', \%ORG);
  %ORG = %{ $DB->select_row($org_sql, $SITE) };
}
unless(is($ORG{'site'}, $SITE, "Test site $SITE set up")) {
  exit;
}

# A single test of the '_get_prog' function
is(IBEX::Print::_get_prog(), 'IBEX_Print.t', 'get_prog = ' . IBEX::Print::_get_prog());

# Prepare device entry - this will not be deleted to avoid using up too many entries in the database.
set_field('org', "site=$SITE", 'opts', IBEX::OrgOptions::NO(), IBEX::OrgOptions::PRINT_QUEUE());
set_field('org', "site=$SITE", 'opts', IBEX::OrgOptions::YES(), IBEX::OrgOptions::SWAP_BARCODES());
set_field('dvc', "num=$printer{'num'}", {'ptype' => 'P', 'type' => 'W', 'address' => $tempdir});

# Verify that a make_print can be created
open FP, '>' . $ROOT . 'inc' . $IBEX::DIR . $SITE . $IBEX::DIR . 'lib03-test-input.txt';
print FP "<PRINT DATA>\n";
close FP;
IBEX::Print::make_print($pnum, $ROOT . 'inc' . $IBEX::DIR . $SITE . $IBEX::DIR . 'lib03-test-input.txt', 1);
ok(-e $tempdir . 'lib03-test-input.txt.2', "make_print file output stored");
unlink $tempdir . 'lib03-test-input.txt.2';
ok(!-e $tempdir . 'lib03-test-input.txt.2', "make_print file output NOT stored");

# Cleanup
sub cleanup {
  unlink $file;
  unlink $ROOT . 'inc' . $IBEX::DIR . $SITE . $IBEX::DIR . 'lib03-test-input.txt';
  unlink $tempdir . 'lib03-test-input.txt.2';
}

sub do_test() {
  my $test     = shift;
  my $eop_parm = shift;
  my @exp      = @_;

  my @act = split /\n/, IBEX::Print::_ps_eop($eop_parm);

  ok(scalar @exp == scalar @act, "$test   - Line Count = " . scalar @act . '/' . scalar @exp);

  for my $step (0 .. scalar @exp) {

    #print "ABC\t",$exp[$step],"\t##\t",@act[$step],"\n";
    if (!ok($exp[$step] eq @act[$step], "$test.$step - text")) {
      diag("exp='$exp[$step]'");
      diag("act='$act[$step]'");
    }
    $step++;
  }
}

# The prep calculation needs to match the one in the source
sub set_indents() {
  $prep = ' ' x (119 - (length($lib03_PREP) * .75));
  $cw   = ' ' x (119 - (length($COPYWRIGHT) * .72));
  $n    = ' ' x (119 - (length($lib03_NAME) * .72));
}