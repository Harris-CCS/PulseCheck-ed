use strict;
use Test::More 'no_plan';
use Test::Exception;
use TestMethods;

use_ok('IBEX::AUTH');
use_ok('IBEX::DB');
use_ok('IBEX::FDF');
use_ok('IBEX::OrgOptions');
use_ok('IBEX::Print');
use_ok('IBEX::Time');

my $SITE = 255;
my $DB   = IBEX::DB->create();
$IBEX::AUTH::USER_SITE = $SITE;

my $invalid = 10000000;
my $test_medrec = 'ABC8ja89ad2354';

my $PAT = get_test_patient({'site' => $SITE})->get_all_fields();
my $IBEX = $PAT->{'ibex'};
my $DRS = $DB->select_row('SELECT * FROM drs WHERE site=?', $SITE);
my $USER = $DRS->{'num'};

set_field('org', "site=$SITE", 'opts', IBEX::OrgOptions::NO(), IBEX::OrgOptions::MASK_MEDREC());
set_field('pat', "ibex='$IBEX'", {'medrec' => $test_medrec, 'dob' => '', 'vsdate' => '', 'weight' => '10'});

my $PAT = $DB->select_row('SELECT * FROM pat WHERE ibex=? AND site=?', $IBEX, $SITE);

dies_ok { my $fdfobj = IBEX::FDF->new($DB, 1, $invalid, $USER) } "constructor fails with invalid site";
is(IBEX::FDF->new($DB, $invalid, 1, $USER), undef, "constructor returns undef with invalid ibex number");
dies_ok { my $fdfobj = IBEX::FDF->new($DB, $invalid, $invalid, $USER) } "constructor fails with invalid site and ibex number";
dies_ok { my $fdfobj = IBEX::FDF->new($DB, $IBEX, $SITE, $invalid) } "constructor fails with an invalid user number";
{
  local *IBEX::Org::get_field = sub {
    return '';
  };
  is(IBEX::FDF->new($DB, $IBEX, $SITE, $USER), undef, 'No object without org.name');
  
  local *IBEX::Org::new = sub {
    return 0;
  };
  ok(!IBEX::FDF->new($DB, $IBEX, $SITE, $USER), "constructor fails without getting org");
  
  local *IBEX::Patient::new = sub {
    return undef;
  };
  is(IBEX::FDF->new($DB, $IBEX, $SITE, $USER), undef, 'No object without patient');
  
  local *IBEX::FDF::_get_pat_and_org = sub {
    return (1, 0);
  };
  is(IBEX::FDF->new($DB, $IBEX, $SITE, $USER), undef, 'No object with patient but without org');  
}

my $fdfobj = IBEX::FDF->new($DB, $IBEX, $SITE, $USER);
if ($fdfobj) {
  ok(ref($fdfobj), "IBEX::FDF, new() object set successful");
} else {
  diag("Could not create FDF object!");
  exit;
}

my $name = 'pdf_ibex';
my $val  = $IBEX . 'dd4ad4e5d0b4963ef2a2458136d73c0c';

ok($fdfobj->add_fdf($name, $val), "IBEX::FDF, add_fdf() successful");
ok(!$fdfobj->add_fdf($name, ''), "IBEX::FDF, add_fdf() failed");
ok($fdfobj->_drs($DB, 'drs_', 1), "IBEX::FDF, _drs() successful");
{
  local *IBEX::FDF::_drs_lookup = sub {
    return {'num' => 0};
  };
  ok(!$fdfobj->_drs($DB, 'drs_', $invalid), "IBEX::FDF, _drs() failed with invalid user number");
}
is($fdfobj->get_http_header(), IBEX::FDF::FDF_HTTP_HEADER(), "IBEX::FDF, get_http_header() successful");
ok($fdfobj->output(),          "IBEX::FDF, output() successful");
ok($fdfobj->_drs($DB, 'drs_', 1), "IBEX::FDF, _drs() successful again");

my $fdfobj = IBEX::FDF->new($DB, $IBEX, $SITE, $USER);
foreach my $col (sort { lc $a cmp lc $b } keys %{$PAT}) {
  my $expected_val = ($PAT->{$col} =~ /\S/ ? $PAT->{$col} : undef);
  is(find_value($fdfobj, "pat_$col"), $expected_val, "Found expected pat.$col value in FDF output");
}

foreach my $col (qw(num init first last addr1 addr2 addr3 city state zip phone fax email hospid dea mln npi country)) {
  my $expected_val = ($DRS->{$col} =~ /\S/ ? $DRS->{$col} : undef);
  is(find_value($fdfobj, "drs_$col"), $expected_val, "Found expected drs.$col value in FDF output");
}

my $DOB = '19981016';
my $vsdate = '20031127';

set_field('org', "site=$SITE", 'opts', IBEX::OrgOptions::YES(), IBEX::OrgOptions::MASK_MEDREC());
set_field('pat', "ibex='$IBEX'", {'dob' => $DOB, 'vsdate' => $vsdate, 'vsdia' => '', 'vssys' => '', 'weight' => '-10'});

my $fdfobj = IBEX::FDF->new($DB, $IBEX, $SITE, $USER);
is(find_value($fdfobj, 'pat_medrec'), IBEX::Print::mask_medrec($PAT->{'medrec'}), "Found expected masked medrec in FDF output");

{
  my ($SS, $MN, $HH, $DD, $MM, $YY) = IBEX::Time::formatted_times();
  $HH = sprintf('02d', 11);
  local *IBEX::Time::formatted_times = sub {
    return ($SS, $MN, $HH, $DD, $MM, $YY);
  };
  
  my $fdfobj = IBEX::FDF->new($DB, $IBEX, $SITE, $USER);
  is(find_value($fdfobj, 'tme_ampm'), 'AM', "Found expected AM value for hour < 12");  
  
  $HH = 14;
  my $fdfobj = IBEX::FDF->new($DB, $IBEX, $SITE, $USER);
  is(find_value($fdfobj, 'tme_ampm'), 'PM', "Found expected PM value for hour > 12");
}

my %DOB_fields = (
  'pat_dob_ct'   => [0, 2],
  'pat_dob_yy'   => [2, 2],
  'pat_dob_mm'   => [4, 2],
  'pat_dob_dd'   => [6, 2],
  'pat_dob_ctyy' => [0, 4],
);

foreach my $col (keys %DOB_fields) {
  my ($start, $end) = @{$DOB_fields{$col}};
  is(find_value($fdfobj, $col), substr($DOB, $start, $end), "Found expected $col value in FDF output");
}

set_field('pat', "ibex='$IBEX'", 'vsdia', '10');
my $fdfobj = IBEX::FDF->new($DB, $IBEX, $SITE, $USER);
is(find_value($fdfobj, 'vs_bp'), undef, "No BP with vsdia and without vssys");

set_field('pat', "ibex='$IBEX'", {'vsdia' => '', 'vssys' => '10'});
my $fdfobj = IBEX::FDF->new($DB, $IBEX, $SITE, $USER);
is(find_value($fdfobj, 'vs_bp'), undef, "No BP with vssys and without vsdia");

set_field('pat', "ibex='$IBEX'", {'vsdia' => '10', 'vssys' => '11'});
my $fdfobj = IBEX::FDF->new($DB, $IBEX, $SITE, $USER);
is(find_value($fdfobj, 'vs_bp'), '11/10', "Got expected vs_bp with vsdia and vssys");

is(find_value($fdfobj, 'pat_weight'), '10 est.', 'Estimated weight included correctly in FDF output');

sub find_value {
  my ($fdfobj, $field_name) = @_;

  my $output = $fdfobj->output();
  if ($output =~ /<<\Q\/T($field_name)\/V(\E(.*?)\)>>/) {
    return $1;
  } else {
    return undef;
  }
}