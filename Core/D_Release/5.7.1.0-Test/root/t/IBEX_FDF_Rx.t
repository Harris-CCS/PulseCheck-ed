use strict;
use Test::More 'no_plan';
use Test::Exception;
use_ok('IBEX::AUTH');
use_ok('IBEX::DB');
use_ok('IBEX::FDF::Rx');
use_ok('IBEX::OrgOptions');
use_ok('IBEX::Print');

END { cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT}     = sub { exit; };
$SIG{BREAK}   = sub { exit; };
$SIG{TERM}    = sub { exit; };

my $SITE = 255;
my $db   = IBEX::DB->create();
$IBEX::AUTH::USER_SITE = $SITE;

my $invalid = 10000000;
my $test_medrec = 'ABC8ja89ad2354';

my $ORG = $db->select_row('SELECT * FROM org WHERE site=?', $SITE);
my $ORIG_PAT = $db->select_row('SELECT * FROM pat WHERE site=?', $SITE);
my $IBEX = $ORIG_PAT->{'ibex'};
my $DRS = $db->select_row('SELECT * FROM drs WHERE site=?', $SITE);
my $USER = $DRS->{'num'};

my $opts = $ORG->{'opts'};
substr($opts, IBEX::OrgOptions::MASK_MEDREC(), 1, 'N');
$db->execute('UPDATE org SET opts=? WHERE site=?', $opts, $SITE);
$db->execute("UPDATE pat SET medrec=?, dob='', vsdate='',weight='10' WHERE ibex=?", $test_medrec, $IBEX);
my $PAT = $db->select_row('SELECT * FROM pat WHERE site=?', $SITE);

dies_ok { my $fdfobj = IBEX::FDF::Rx->new($db, 1, $invalid, $USER) } "constructor fails with invalid site";
is(IBEX::FDF::Rx->new($db, $invalid, 1, $USER), undef, "constructor returns undef with invalid ibex number");
dies_ok { my $fdfobj = IBEX::FDF::Rx->new($db, $invalid, $invalid, $USER) } "constructor fails with invalid site and ibex number";
dies_ok { my $fdfobj = IBEX::FDF::Rx->new($db, $IBEX, $SITE, $invalid) } "constructor fails with an invalid user number";

my $rxtemplatecfg = $ORG->{'root'} . 'inc' . $IBEX::DIR . $SITE . $IBEX::DIR . 'rxtemplate.cfg';
if (-e $rxtemplatecfg) {
  rename($rxtemplatecfg, "$rxtemplatecfg.bak");
}

my %RXL;
my $fdfobj = IBEX::FDF::Rx->new($db, $IBEX, $SITE, $USER, $ORG->{'root'}, \%RXL);
if ($fdfobj) {
  ok(ref($fdfobj), "IBEX::FDF::Rx, new() object set successful");
} else {
  diag("Could not create FDF object!");
  exit;
}

my $name = 'pdf_ibex';
my $val  = $IBEX . 'dd4ad4e5d0b4963ef2a2458136d73c0c';

ok($fdfobj->add_fdf($name, $val), "IBEX::FDF::Rx, add_fdf() successful");
ok(!$fdfobj->add_fdf($name, ''), "IBEX::FDF::Rx, add_fdf() failed");
ok($fdfobj->_drs(IBEX::DB->create(), 'drs_', 1), "IBEX::FDF::Rx, _drs() successful");
ok($fdfobj->output(),          "IBEX::FDF::Rx, output() successful");

my $fdfobj = IBEX::FDF::Rx->new($db, $IBEX, $SITE, $USER);
foreach my $col (sort { lc $a cmp lc $b } keys %{$PAT}) {
  my $expected_val = ($PAT->{$col} =~ /\S/ ? $PAT->{$col} : undef);
  is(find_value($fdfobj, "pat_$col"), $expected_val, "Found expected pat.$col value in FDF output");
}

foreach my $col (qw(num init first last addr1 addr2 addr3 city state zip phone fax email hospid dea mln npi country)) {
  my $expected_val = ($DRS->{$col} =~ /\S/ ? $DRS->{$col} : undef);
  is(find_value($fdfobj, "drs_$col"), $expected_val, "Found expected drs.$col value in FDF output");
}

my %test_adr = (
  'site'    => $SITE,
  'medrec'  => $test_medrec,
  'addr1'   => '9550 W. Higgins Road',
  'addr2'   => 'Suite 1100',
  'city'    => 'Rosemont',
  'state'   => 'IL',
  'zip'     => '60018',
  'county'  => 'Cook',
  'h_phone' => '555-123-4567',
  'w_phone' => '801-616-2011',
  'datechg' => '201108010616',
);
my $added_adr;
my $adr = $db->select_row("SELECT * FROM adr WHERE medrec=? AND site=?", @test_adr{'medrec','site'});
unless($adr->{'medrec'} =~ /\S/) {
  $added_adr = 1;
  $db->execute("INSERT INTO adr(" . join(',', keys %test_adr) . ') VALUES (' . join(',', (('?') x keys %test_adr)) . ')', values %test_adr);
  $adr = \%test_adr;
}

my $fdfobj = IBEX::FDF::Rx->new($db, $IBEX, $SITE, $USER, $ORG->{'root'}, \%RXL);
foreach my $col (qw(addr1 addr2 city state zip county h_phone w_phone)) {
  is(find_value($fdfobj, "adr_$col"), $adr->{$col}, "Found expected adr.$col value in FDF output");
}

%RXL = (
  'value_1' => 'ABCDEF',
  'value_2' => '123456',
);

$db->execute("UPDATE pat SET medrec=NULL,gender='M' WHERE ibex=?", $IBEX);
my $fdfobj = IBEX::FDF::Rx->new($db, $IBEX, $SITE, $USER, $ORG->{'root'}, \%RXL);
is(find_value($fdfobj, 'pat_medrec'), undef, 'Found expected pat.medrec value in FDF output');

foreach my $rxl (keys %RXL) {
  is(find_value($fdfobj, "rxl_$rxl"), $RXL{$rxl}, "Found expected \$RXL{$rxl} value in FDF output");
}

my %cfg;
my $pat = $db->select_row("SELECT * FROM pat WHERE ibex=?", $IBEX);
open my $cfg, '>', $rxtemplatecfg;
while(<DATA>) {
  print $cfg $_;
  my ($name, $value) = split /\s+/, $_, 2;
  eval $value;
  $cfg{$name} = ($value =~ /\S/ ? $value : undef);
}
close $cfg;

my $fdfobj = IBEX::FDF::Rx->new($db, $IBEX, $SITE, $USER, $ORG->{'root'}, \%RXL);
foreach my $cfg (keys %cfg) {
  is(find_value($fdfobj, $cfg), $cfg{$cfg}, "Found expected '$cfg' rxtemplate.cfg value in FDF output");
}

unlink $rxtemplatecfg;
rename("$rxtemplatecfg.bak", $rxtemplatecfg) if (-e "$rxtemplatecfg.bak");

sub cleanup {
  if ($db) {
    $db->execute("UPDATE org SET " . join(',', map { "$_=?" } keys %{$ORG}) . " WHERE site=?", values(%{$ORG}), $SITE);
    $db->execute("UPDATE pat SET " . join(',', map { "$_=?" } keys %{$ORIG_PAT}) . " WHERE ibex=?", values(%{$ORIG_PAT}), $IBEX);
    if ($added_adr) {
      $db->execute("DELETE FROM adr WHERE medrec=? AND site=?", @test_adr{'medrec','site'});
    }
  }
}

sub find_value {
  my ($fdfobj, $field_name) = @_;

  my $output = $fdfobj->output();
  if ($output =~ /<<\Q\/T($field_name)\/V(\E(.*?)\)>>/) {
    return $1;
  } else {
    return undef;
  }
}

__DATA__
name	$value = '';while (my $ref = $db->select_rows("select last,first from drs where first like 'V%' and site = $SITE")) {$value .= "$ref->{'last'}, $ref->{'first'}\n";}
name1	$value = $pat->{'medrec'};
name2	$value = 'Just text';
name3	$value = 4+9;
checkbox	$value = 'X';
checkboxmale	my $ref = $db->select_row("select gender from pat where site = $SITE and medrec='$pat->{'medrec'}'");$value = $ref->{'gender'} eq 'M' ? 'X' : '';
