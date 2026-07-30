use strict;
use Test::More 'no_plan';
use_ok('TestMethods');
use_ok('File::Copy');
use_ok('IBEX::DB');
use_ok('IBEX::PostScript::Template');

my %ORDTEMPLATE = (
  '_hard7'    => '12.3#3.3##TRIAGE DATE: 04/03/2006 09:49',
   '_hard11'   => '9.5#2.0##PULSECHECK HOSPITAL',
   '_hard6'    => '0.9#5.3##REASON FOR TEST: ',
   '_line1'    => '0.7#6.1#20',
   '_hard2'    => '1.5#3.7##IBEX: 20060403094923',
   '_left'     => '0.7',
   '_hard10'   => '12.4#4.9##ENTERED BY: Brad Harum',
   '_hard5'    => '0.7#4.9##ORDERING DOCTOR: Gregory Augustine',
   '_hard8'    => '12.6#3.7##PRINT DATE: 11/08/2006 10:58',
   '_fontsize' => '10',
   '_width'    => '21.7',
   '_hard4'    => '0.7#4.5##MED REC: 0000067630',
   '_hard3'    => '1.6#4.1##BED: TRAUMA 7',
   '_hard1'    => '0.8#3.3##PATIENT: Madison Donna X',
   '_hard9'    => '12#4.5##ACCOUNT NUM: 0000167630',
   '_hard12'   => '9.5#2.4##',
);

my $PAT = {
  'ibex'         => '20060403094923',
  'bed'          => '7',
  'medrec'       => '0000067630',
  'complaint'    => 'Shortness of Breath',
  'dept'         => 'ED',
  'ward'         => 'TRAUMA',
  'fname'        => 'Donna',
  'mname'        => 'X',
  'extender'     => '793',
  'primarynurse' => '0',
  'lname'        => 'Madison',
  'resident'     => '0',
  'acctnum'      => '0000167630',
  'drextender'   => '0',
  'gender'       => 'F',
};

my %user_settings = (
  'grid'    => 'WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWRWWWXWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWRWWWWWWWWWWWWWWWWWWWWWWWWWXXXXXXXXXXXXXXXXXXX',
  'first'   => 'Test',
  'num'     => '671',
  'ip'      => '192.168.224.7',
  'last'    => 'test',
  'sess'    => '52f0fa49449b4ddf',
  'init'    => 'tt',
  'tb'      => '22,21,0,39,e5,42,13,19,31,18,n18',
  'site'    => '1',
  'timeout' => 'N',
  'type'    => 'A',
  'shw'     => 'AllYN0ALAS21YD 00NXYIFNXXYXXXXXXXXXXXXXX',
  'home'    => 'index.ibx',
);

my $DB = IBEX::DB->create();
my $site = 1;
# TODO: need to add device info to pstemplate and pdftemplate sub calls
my $dvc = $DB->select_row("SELECT TOP 1 num,type,ptype FROM dvc WHERE site=? AND status=?", $site,'Y');
my $prn = $dvc->{'num'};

ok(IBEX::PostScript::Template::pstemplate(undef, undef, \%ORDTEMPLATE, $PAT, \%user_settings), "IBEX::PostScript::Template, pstemplate() successful");

my %tmp1 = ();
my %tmp2 = ();
my %tmp3 = ();

ok(!IBEX::PostScript::Template::pstemplate(undef, undef, \%tmp1, \%tmp2, \%tmp3), "IBEX::PostScript::Template, pstemplate(), Successful failure");

my $h = 12.3;
my $v = 3.3;
my $f;
my $val = 'TRIAGE DATE: 04/03/2006 09:49';

ok(IBEX::PostScript::Template::pstemplate(undef, undef, \%ORDTEMPLATE, $PAT, \%user_settings), "IBEX::PostScript::Template, pstemplate() successful");

is(IBEX::PostScript::Template::pstemplate_entry('j#k#A#D'), undef, 'Undef return from invalid params for pstemplate_entry');
is(IBEX::PostScript::Template::pstemplate_entry('j#0#B#E'), undef, 'Undef return from invalid params for pstemplate_entry');
is(IBEX::PostScript::Template::pstemplate_entry('1#k#C#F'), undef, 'Undef return from invalid params for pstemplate_entry');

my $test_val = 'ABC';
like(IBEX::PostScript::Template::pstemplate_entry('1#2#3', $test_val), qr/\Q($test_val) show/, 'Found expected value in PS output');

delete $ORDTEMPLATE{'_width'};
ok(IBEX::PostScript::Template::pstemplate(undef, undef, \%ORDTEMPLATE, $PAT, \%user_settings), "IBEX::PostScript::Template, pstemplate() successful");
like(IBEX::PostScript::Template::pstemplate_entry('1#2#3', $val), qr/\Q($val) show/, 'Found expected value in PS output');

$ORDTEMPLATE{'_width'} = '21.7';
delete $ORDTEMPLATE{'_left'};
ok(IBEX::PostScript::Template::pstemplate(undef, undef, \%ORDTEMPLATE, $PAT, \%user_settings), "IBEX::PostScript::Template, pstemplate() successful");
like(IBEX::PostScript::Template::pstemplate_entry('1#2#3', $val), qr/\Q($val) show/, 'Found expected value in PS output');

delete $ORDTEMPLATE{'_width'};
ok(IBEX::PostScript::Template::pstemplate(undef, undef, \%ORDTEMPLATE, $PAT, \%user_settings), "IBEX::PostScript::Template, pstemplate() successful");
like(IBEX::PostScript::Template::pstemplate_entry('1#2#3', $val), qr/\Q($val) show/, 'Found expected value in PS output');

$IBEX::PostScript::Template::ctr = 1;
$ORDTEMPLATE{'_width'} = '21.7';
$ORDTEMPLATE{'_left'} = '0.7';
is($IBEX::PostScript::Template::ctr, 1, '$ctr is currently set to 1');
like(IBEX::PostScript::Template::pstemplate_entry('1#2#3B#$IBEX::PostScript::Template::ctr=2', $val), qr/\Q($val) show/, 'Found expected value in PS output');
is($IBEX::PostScript::Template::ctr, 2, 'Specified code for eval() was run');

ok(IBEX::PostScript::Template::pstemplate_entry($h . '#' . $v . '#' . $f, $val, 'nowrap'), "IBEX::PostScript::Template, pstemplate_entry(), successful");
ok(IBEX::PostScript::Template::pstemplate_entry($h . '#' . $v . '#' . $f, $val), "IBEX::PostScript::Template, pstemplate_entry(), successful");

$val = 'This is a very long string and it should probably wrap across multiple lines if the page margins are large enough, or the page is too narrow.';
ok(IBEX::PostScript::Template::pstemplate_entry($h . '#' . $v . '#' . $f, $val), "IBEX::PostScript::Template, pstemplate_entry(), successful");

foreach my $font_size (10 .. 14) {
  foreach my $len (10 .. 20) {
    ok(IBEX::PostScript::Template::psconv($len, $font_size), "Got PS length for length $len, font size $font_size");
  }
}

# TODO: This sets $errs in IBEX::PostScript::Template, but $errs is not
# retrievable by calling code. WTF.
my @flds = ({'1' => 'Test Dr'});
$ORDTEMPLATE{'_1'} = 'Test Field';
ok(IBEX::PostScript::Template::pstemplate(undef, undef, \%ORDTEMPLATE, $PAT, \%user_settings, @flds), "IBEX::PostScript::Template, pstemplate() successful");
delete $ORDTEMPLATE{'_1'};

# TODO: This sets $errs in IBEX::PostScript::Template, but $errs is not
# retrievable by calling code. WTF.
$ORDTEMPLATE{'_WTF'} = 'Test Field';
ok(IBEX::PostScript::Template::pstemplate(undef, undef, \%ORDTEMPLATE, $PAT, \%user_settings, @flds), "IBEX::PostScript::Template, pstemplate() successful");
delete $ORDTEMPLATE{'_WTF'};

push(@flds, '', '');
$ORDTEMPLATE{'_0'} = 'Test Field 2';
$ORDTEMPLATE{'dr_1'} = 1;
$ORDTEMPLATE{'att_1'} = 1;
$ORDTEMPLATE{'complaint'} = 1;
$ORDTEMPLATE{'medrec'} = 1;
$ORDTEMPLATE{'_line1'} = 'H#V#L';
$ORDTEMPLATE{'_line2'} = '1#V#L';
$ORDTEMPLATE{'_line3'} = 'H#1#L';
$ORDTEMPLATE{'_line4'} = '1#1#L';
$ORDTEMPLATE{'_date'} = 1;
$ORDTEMPLATE{'_rect1'} = 'AB';
$ORDTEMPLATE{'_rect2'} = '10#20#30#40';
$ORDTEMPLATE{'_left'} = 0;

ok(IBEX::PostScript::Template::pstemplate(undef, undef, \%ORDTEMPLATE, $PAT, \%user_settings, @flds), "IBEX::PostScript::Template, pstemplate() successful");

my $file = get_root_root() . '\\t\\IBEX_PostScript_Template.out';
ok(!IBEX::PostScript::Template::pstemplate($file, $prn, \%ORDTEMPLATE, $PAT, \%user_settings, @flds), "IBEX::PostScript::Template, pstemplate() successful");
ok(-e $file, 'Ouput file was created after successful call to pstemplate');
# file is not removed after successful pstemplate sub call
unlink $file;

my $pat = $DB->select_row("SELECT TOP 1 * FROM pat WHERE site=$site ORDER BY ibex DESC");
my $ibex = $pat->{'ibex'};
my $user = 1;
my $root = get_root();

my $fdffilename = $root . '\\temp\\rx' . $ibex . '_' . $user . '.fdf';
unlink $fdffilename;

my $rxtemplate = $root . '\\inc\\' . $site . '\\rxtemplate.pdf';
my $copied_rxtemplate;

if (!-e $rxtemplate) {
  copy($root . '\\root\\t\\rxtemplate.pdf', $rxtemplate);
  $copied_rxtemplate = 1;
}

ok(-e $rxtemplate, 'PDF Rx Template exists');
ok(!-e $fdffilename, 'FDF file does not exist yet');
IBEX::PostScript::Template::pdftemplate($DB, $file, undef, get_root(), $ibex, 'Tylenol', '1', '2', 'g', 'Daily', 'Some Notes', 'Oral', 1, $user);
ok(-e $fdffilename, 'FDF file exists after call to pdftemplate()');
unlink $file;
unlink($rxtemplate) if $copied_rxtemplate;