# Tests the functionality in IBEX::DRUG::SEARCH (lib51)
#
# R. Rarey 06/21/2010
use strict;

use Test::More 'no_plan';
use_ok('lib51');
use_ok('IBEX::DB');
use_ok('IBEX::DrugDB');
use_ok('IBEX::HTML::TEMPLATE');
use_ok('IBEX::OrgOptions');
use_ok('IBEX::Permission');
use_ok('JSON');
use_ok('TestMethods');

END{ cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT} = sub { exit; };
$SIG{BREAK} = sub { exit; };
$SIG{TERM} = sub { exit; };

my $DB = IBEX::DB->create();
my $SITE = 255;

foreach my $type ('rx', 'med') {
  set_field('org', "site=$SITE", "${type}exactmatch", 'N');
  set_field('org', "site=$SITE", "${type}inpat", 'N');
  set_field('org', "site=$SITE", "${type}outpat", 'N');
  set_field('org', "site=$SITE", "${type}pyxis", 'N');
}

my $ORG = $DB->select_row("SELECT * FROM org WHERE site=?", $SITE);
my %ORG_ORIG = %{$ORG};

my $IBEX    = '21000101010105';
my $DATE    = substr($IBEX, 0, 12);
my $MEDREC  = '75937508';
my $ACCTNUM = '0123948';
my $PERSON  = '89123k9a';

# Create the test patient
# The first patient from any site will do - just get all the item names
my %PAT = %{$DB->select_row("SELECT * FROM pat WHERE site=1")};
$PAT{'ibex'} = $IBEX;
$PAT{'medrec'} = $MEDREC;
$PAT{'acctnum'} = $ACCTNUM;
$PAT{'person'} = $PERSON;
$PAT{'site'} = $SITE;
$PAT{'lname'} = 'Test';
$PAT{'fname'} = 'IBEX_DRUG';
$PAT{'mname'} = '';
$DB->execute("INSERT INTO pat (".join(",",keys %PAT).") VALUES ('".join("','",values %PAT)."')");

my $DRS = $DB->select_row("SELECT TOP 1 * FROM drs WHERE site=?", $SITE);
my %DRS_ORIG = %{$DRS};

# Test constructor
my %args = ('ibex' => $IBEX);
my $drug_search = IBEX::DRUG::SEARCH->new(%args);
is($drug_search->{'ibex'}, $IBEX, 'Found expected ibex argument');

# Test get_category_list
my $drugdb  = IBEX::DrugDB->new($ORG, $DB);
### Need to add more data to @opts
my @opts = ( { 'opt' => undef, 'txt' => 'with undef options' },
             { 'opt' => {}, 'txt' => 'with empty options' },
             { 'opt' => { 'formulary' => 'rx' }, 'txt' => 'with formulary option' },
           );
foreach my $drug_db (IBEX::OrgOptions::MULTUM(), IBEX::OrgOptions::FDB(), IBEX::OrgOptions::CAN_FDB()) {
  my $opts = substr($ORG_ORIG{'opts'}, 0, IBEX::OrgOptions::DRUG_DB_VENDOR()) . $drug_db . substr($ORG_ORIG{'opts'}, IBEX::OrgOptions::DRUG_DB_VENDOR() + 1);
  $ORG->{'opts'} = $opts;
  my $drugdb  = IBEX::DrugDB->new($ORG, $DB);           
  foreach my $opt (@opts) {
    my $categories = $drugdb->get_categories($opt->{'opt'});
    ok($#{$categories} > 0, "Found $drug_db categories " . $opt->{'txt'});
  }
}
$ORG->{'opts'} = $ORG_ORIG{'opts'};

my $tmpl = IBEX::HTML::TEMPLATE::create(get_root_root() . '\\lib51_step1_bar.tmpl');
%args = (
  'template'    => $tmpl,
  'ibex'        => $IBEX,
  'mode'        => 'M',
  'cat'         => '1',
  'search_goto' => '73',
  'submit_goto' => '73',
  'formulary'   => $ORG->{ 'rxexactmatch' } eq 'Y' ? 1 : 0,
  'inpat'       => $ORG->{ 'rxinpat' },
  'outpat'      => $ORG->{ 'rxoutpat' },
  'pyxis'       => $ORG->{ 'rxpyxis' },
  'site'        => $ORG->{ 'frmcs' },
  'load_form'   => 1,
);


# Test step1_bar_search
### Need to add more test cases here
delete $args{'mode'};
my $tmpl = IBEX::HTML::TEMPLATE::create(get_root_root() . '\\lib51_step1_bar.tmpl');
$args{'template'} = $tmpl;
my $drug_search = IBEX::DRUG::SEARCH->new(%args);
$drug_search->step1_bar_search();
my $output = $tmpl->output();
like($output, qr/Search/, "step1_bar_search is showing header");
like($output, qr/&f=rx/, "step1_bar_search created f_val parameter");

my $tmpl = IBEX::HTML::TEMPLATE::create(get_root_root() . '\\lib51_step1_bar.tmpl');
$args{'mode'} = 'cd';
$args{'hide_header'} = 1;
$args{'template'} = $tmpl;
my $drug_search = IBEX::DRUG::SEARCH->new(%args);
$drug_search->step1_bar_search();
my $output = $tmpl->output();
unlike($output, qr/Search/, "step1_bar_search is not showing header");
like($output, qr/&f=cd/, "step1_bar_search created f_val parameter");

my @searches = ('s', "'", '[', undef, '&', '%', "A'B]");

# Test step2_bar
my $drug_search = IBEX::DRUG::SEARCH->new(%args);
foreach my $search (@searches) {
  my $match = sql_escape($search);
  my $test = $DB->select_row("SELECT DISTINCT brand,drugcat FROM multum..multum_denorm WHERE brand LIKE '%$match%' OR active LIKE '$match%' (active LIKE '$match%' OR active like '%/$match%') ORDER BY brand");
  @{$drug_search}{'brand', 'cat'} = @{$test}{'brand', 'drugcat'};
  my $ret = $drug_search->step2_bar($search);
  if ($test->{'brand'} =~ /\S/ && $test->{'drugcat'} =~ /\S/) {
    is($ret, $test->{'brand'}, "Got matched brand back from step2_bar('$search')");
  } else {
    ok(!$ret, 'No return from step2_bar() without matched brand');
  }
}

sub cleanup {
  if ($DB) {
    $DB->execute("USE ibex");
    $DB->execute("DELETE FROM pat WHERE ibex=?", $IBEX);
    $DB->execute("UPDATE drs SET " . join(',', map { "$_=?" } keys(%DRS_ORIG)) . " WHERE num=?", values(%DRS_ORIG), $DRS_ORIG{'num'});
    $DB->execute("UPDATE org SET " . join(',', map { "$_=?" } keys(%ORG_ORIG)) . " WHERE site=?", values(%ORG_ORIG), $SITE);
  }
}

sub sql_escape {
  my $val = shift;

  $val =~ s/'/''/g;
  $val =~ s/([%\[\]_])/\[$1\]/g;

  return $val;
}