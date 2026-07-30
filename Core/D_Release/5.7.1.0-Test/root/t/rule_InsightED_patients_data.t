use strict;
use warnings;

use Test::More tests => 108;
use Test::Exception;
use TestMethods;
use Data::Dumper;

use_ok('IBEX::AlgMed');
use_ok('IBEX::DB');
use_ok('IBEX::EMR');
use_ok('IBEX::Escape');
use_ok('IBEX::Utils');
require_ok('lib34.ibx');

cleanup();
END{ cleanup(); }

$SIG{__DIE__} = undef;
$SIG{INT} = sub { exit; };
$SIG{BREAK} = sub { exit; };
$SIG{TERM} = sub { exit; };

my $key = 'HKEY_LOCAL_MACHINE\\SYSTEM\\CurrentControlSet\\Services\\';
my $end = '\\Parameters\\AppParameters';
use Win32::TieRegistry( TiedHash => '%reg' );
my $rules_root = $reg{$key.'InSight ED Rules Engine'.$end};
if (!$rules_root) {
  $rules_root = get_root();
}
$rules_root =~ s/[\\\/]+$//;
$rules_root =~ s^\/+^\\^g;
$rules_root =~ s/\\+link\\+.*/\\/;
$rules_root .= '\\link\\RulesEngine';
ok ( -d $rules_root, "Location of InSight ED rules folder found ($rules_root)" );
push @INC, $rules_root;

my %inserts;
my $dateadd = IBEX::Time::timestamp_no_seconds();
my $out = redirect_stderr();
$ENV{'INSIGHT_ED_LOCAL_ROOT'} = $rules_root;
use_ok('RULE::LOGGING');
use_ok('InSightED::patients_data');

my $log = RULE::LOGGING->new({
  'config_set' => 'Automated Test',
  'debug'      => 0,
  'log_id'     => 'auto_rul',
  'trace'      => 0,
});

my %args = ('log' => $log);

my $site = 255;
my $user = 1;
my $DB = IBEX::DB->create();
set_field('org', "site=$site", 'status', 'A');
my $org_opts = get_field ( 'org', "site=$site", 'opts' )->{'opts'};
substr($org_opts, 54, 1, 'M');
substr($org_opts, 214, 1, 'P');
set_field('org', "site=$site", 'opts', $org_opts);

# Initial notify call without data
my $data = IBEX::PATIENT->new(\%args);
$data->{'log'} = $args{'log'};
is($data->notify(), 1, 'Success return from notify() without site');
is($data->{'site'},  1, 'Failed over to default site number without site provided');

# Now with a site number but no patient
my $xml = get_xml({'site' => $site});
is($data->notify($xml), 1, 'Success return from notify() with site and no ibex number');
is($data->{'site'}, $site, 'Provided site set from notify() call');

# Now with a site number and a bad ibex number
my $bad_ibex = 'foobar';
$xml = get_xml({'site' => $site, 'ibex' => $bad_ibex});
throws_ok(sub { $data->notify($xml) }, qr/\QPatient ($bad_ibex) not found/i, 'notify() dies with expected message on bad ibex number');

my $pat = get_test_patient({'site' => $site})->get_all_fields();
my $ibex = $pat->{'ibex'};

cleanup();

# Make sure that an inactive site throws a "not configured" error.
set_field('org', "site=$site", 'status', 'I');
$xml = get_xml({'site' => $site, 'ibex' => $ibex});
throws_ok(sub { $data->notify($xml) }, qr/\QSite $site is not configured/i, 'notify() dies with expected message when site is inactive');

# Make sure that an iactive site not set for department rules throws a "not configured" error.
set_field('org', "site=$site", 'status', 'A');
substr($org_opts, 214, 1, 'D');
set_field('org', "site=$site", 'opts', $org_opts);
$xml = get_xml({'site' => $site, 'ibex' => $ibex});
throws_ok(sub { $data->notify($xml) }, qr/\QSite $site is not configured/i, 'notify() dies with expected message when site is inactive');
substr($org_opts, 214, 1, 'P');
set_field('org', "site=$site", 'opts', $org_opts);

# Make sure site info can be cleared out
my $check_info = {'site' => $site};
$data->{'site_info'} = $check_info;
$xml = get_xml({'site' => $site, 'ibex' => $ibex, 'entry' => 1});
$data->notify($xml);
isnt($data->{'site_info'}, $check_info, 'site_info removed');

# Now actually do something!
$xml = get_xml({'site' => $site, 'ibex' => $ibex, 'entry' => 2});
$data->notify($xml);
ok(keys(%{$data->{$ibex}}), "Patient information for $ibex stored");

my $tries = 0;
my $new_ibex = $ibex;
while($new_ibex eq $ibex && $tries < 20) {
  $new_ibex = get_test_patient({'site' => $site})->get_field('ibex');
  $tries++;
}
$xml = get_xml({'site' => $site, 'ibex' => $new_ibex, 'delete' => $ibex});
$data->notify($xml);
ok(!keys(%{$data->{$ibex}}), "Patient information for $ibex removed");
ok(keys(%{$data->{$new_ibex}}), "Patient information for $new_ibex stored");

# Make sure database handle can be recreated when necessary
delete $data->{'db'};
$xml = get_xml({'site' => $site, 'ibex' => $ibex, 'entry' => 1});
$data->notify($xml);
isa_ok($data->{'db'}, 'IBEX::DB', 'DB handle recreated when needed');
my $res = $data->{'db'}->select_row('SELECT TOP 1 * FROM org');
ok(keys(%{$res}), 'New DB handle appears to work');

# Test some patient data
$xml = get_xml({'site' => $site, 'ibex' => $ibex, 'delete' => $ibex});
$data->notify($xml);
my $timestamp_now = IBEX::Time::timestamp(IBEX::Time::site_time($site));
my $tb_los = IBEX::Time::diff_minutes($pat->{'deptdate'}, $timestamp_now);
is($data->{$ibex}->{'los'}, $tb_los, 'LOS for tracking board patient looks correct');
is($data->{$ibex}->{'complaint'}, uc($pat->{'complaint'}), 'Complaint looks correct');
is($data->{$ibex}->{'name'}, $pat->{'lname'} . ', ' . $pat->{'fname'}, 'Name looks correct');

my $archive_pat = get_test_patient({'site' => $site}, 1)->get_all_fields();
$xml = get_xml({'site' => $site, 'ibex' => $archive_pat->{'ibex'}});
$data->notify($xml);
is($data->{$archive_pat->{'ibex'}}->{'los'}, $archive_pat->{'losmins'}, 'LOS for archive patient looks correct');

# Add some timers and check them.
my $losecs = IBEX::Time::diff_seconds($ibex) + int(rand(1000));
my @timers = (
  {
    'bed' => '',
    'extender' => '0',
    'lmrp' => 'N',
    'mins' => '74',
    'cr' => 'N',
    'rvu' => '.00',
    'cpt' => '',
    'usrchg' => '0',
    'svctype' => '262',
    'amt' => '.00',
    'apc' => '1',
    'trxday' => '0',
    'name' => 'Timer 1',
    'datechg' => '',
    'service' => '200',
    'riskgreen' => '',
    'type' => 'S',
    'resident' => '0',
    'nurse' => '0',
    'trxdate' => $dateadd,
    'dept' => 'ED',
    'status' => 'A',
    'losecs' => ($losecs + int(rand(1000))),
    'ward' => 'TREAT',
    'tid' => '',
    'face' => '',
    'thrudate' => IBEX::Time::timestamp_no_seconds(),
    'usr' => '15',
    'alienkey' => '',
    'ibex' => $ibex,
    'lvlpts' => '0',
    'dispense' => '',
    'qty' => '1',
    'losecslink' => '0',
    'riskred' => '',
    'site' => $site,
    'doctor' => '0',
    'drextender' => '0',    
  },
  {
    'bed' => '',
    'extender' => '0',
    'lmrp' => 'N',
    'mins' => '12',
    'cr' => 'N',
    'rvu' => '.00',
    'cpt' => '',
    'usrchg' => '0',
    'svctype' => '262',
    'amt' => '.00',
    'apc' => '1',
    'trxday' => '0',
    'name' => 'Timer 2',
    'datechg' => '',
    'service' => '200',
    'riskgreen' => '',
    'type' => 'T',
    'resident' => '0',
    'nurse' => '0',
    'trxdate' => $dateadd,
    'dept' => 'ED',
    'status' => 'A',
    'losecs' => ($losecs + int(rand(1000))),
    'ward' => 'TREAT',
    'tid' => '',
    'face' => '',
    'thrudate' => IBEX::Time::timestamp_no_seconds(),
    'usr' => '15',
    'alienkey' => '',
    'ibex' => $ibex,
    'lvlpts' => '0',
    'dispense' => '',
    'qty' => '1',
    'losecslink' => '0',
    'riskred' => '',
    'site' => $site,
    'doctor' => '0',
    'drextender' => '0',    
  },  
  {
    'bed' => '',
    'extender' => '0',
    'lmrp' => 'N',
    'mins' => '2',
    'cr' => 'N',
    'rvu' => '.00',
    'cpt' => '',
    'usrchg' => '0',
    'svctype' => '262',
    'amt' => '.00',
    'apc' => '1',
    'trxday' => '0',
    'name' => 'Timer 3',
    'datechg' => '',
    'service' => '200',
    'riskgreen' => '',
    'type' => 'T',
    'resident' => '0',
    'nurse' => '0',
    'trxdate' => $dateadd,
    'dept' => 'ED',
    'status' => 'A',
    'losecs' => ($losecs + int(rand(1000))),
    'ward' => 'TREAT',
    'tid' => '',
    'face' => '',
    'thrudate' => '',
    'usr' => '15',
    'alienkey' => '',
    'ibex' => $ibex,
    'lvlpts' => '0',
    'dispense' => '',
    'qty' => '1',
    'losecslink' => '0',
    'riskred' => '',
    'site' => $site,
    'doctor' => '0',
    'drextender' => '0',    
  },    
);
foreach(@timers) {
  push(@{$inserts{'trx'}}, $_);
  table_insert('trx', $_); 
}

$xml = get_xml({'site' => $site, 'ibex' => $ibex, 'delete' => $ibex});
$data->notify($xml);
foreach(@timers) {
  my $timer_name = uc $_->{'name'};
  ok(exists $data->{$ibex}->{'timer'}->{$timer_name}, "Found data stored for timer '$timer_name'");
  if($_->{'thrudate'}) {
    ok(exists $data->{$ibex}->{'timer_elapsed'}->{$timer_name}, "Found elapsed time information for timer '$timer_name'");
  } else {
    ok(!exists $data->{$ibex}->{'timer_elapsed'}->{$timer_name}, "Did not find elapsed time information for timer '$timer_name'");
  }
}

my $ord_1_losecs = $losecs + int(rand(10000));
my $ord_2_losecs = $losecs + int(rand(10000));
my @orders = (
  {
    'site'         => $site, 
    'ibex'         => $ibex,
    'losecs'       => $ord_1_losecs,
    'face'         => 'L',
    'status'       => '30',
    'alienkey'     => 1000,
    'chgcode'      => 'A',
    'name'         => 'Lab Orders',
    'department'   => 'LAB',
    'doctor'       => $user,
    'hospid'       => 'A',
    'dteorder'     => $dateadd,
    'usrorder'     => $user,
    'prompt'       => 'A',
    'promptreq'    => 'N',
  },
  {
    'site'         => $site, 
    'ibex'         => $ibex,
    'losecs'       => $ord_2_losecs,
    'face'         => 'L',
    'status'       => '40',
    'alienkey'     => 1001,
    'chgcode'      => 'A',
    'name'         => 'Lab Orders 2',
    'department'   => 'LAB',
    'doctor'       => $user,
    'hospid'       => 'A',
    'dteorder'     => $dateadd,
    'usrorder'     => $user,
    'prompt'       => 'A',
    'promptreq'    => 'N',
  },
);
my @queries = (
  {
    'site'             => $site,
    'ibex'             => $ibex,
    'losecs'           => $ord_1_losecs,
    'status'           => 'A',
    'mnemonic'         => 'REASON',
    'description'      => 'Reason for test',
    'value'            => 'Because',
    'display_value'    => 'Great insurance',
    'req'              => 'N',
    'usr'              => $user,
    'query_ts'         => IBEX::Time::timestamp(),
    'sequence'         => 0,
    'display_on_chart' => 'Y',
    'query_num'        => 1,
  },
  {
    'site'             => $site,
    'ibex'             => $ibex,
    'losecs'           => $ord_1_losecs,
    'status'           => 'A',
    'mnemonic'         => 'INST',
    'description'      => 'Instructions',
    'value'            => 'Do it',
    'display_value'    => 'Yes',
    'req'              => 'N',
    'usr'              => $user,
    'query_ts'         => IBEX::Time::timestamp(),
    'sequence'         => 1,
    'display_on_chart' => 'Y',
    'query_num'        => 2,
  },
  {
    'site'             => $site,
    'ibex'             => $ibex,
    'losecs'           => $ord_2_losecs,
    'status'           => 'A',
    'mnemonic'         => 'INST',
    'description'      => 'Instructions',
    'value'            => 'Do it',
    'display_value'    => 'Yes',
    'req'              => 'N',
    'usr'              => $user,
    'query_ts'         => IBEX::Time::timestamp(),
    'sequence'         => 1,
    'display_on_chart' => 'Y',
    'query_num'        => 1,
  },
);

foreach(@orders) {
  push(@{$inserts{'ord_info'}}, $_);
  table_insert('ord_info', $_);
}
foreach(@queries) {
  push(@{$inserts{'ord_queries'}}, $_);
  table_insert('ord_queries', $_); 
}


$data->notify($xml);
my @alienkeys = map { uc $_->{'alienkey'} } @orders;
foreach(@alienkeys) {
  ok(exists $data->{$ibex}->{'svc_count'}->{$_}, "Found SVC count for order alienkey '$_'");
}
my @remove;
my $act = $data->{$ibex}->{'template_nct'}->{'205'};
foreach my $q (@queries) {
  my $order = (grep { $_->{'losecs'} eq $q->{'losecs'} } @orders)[0];
  if ($order) {
    my $match = $order->{'name'};
    if ($q->{'mnemonic'} eq 'REASON') {
      $match .= " Reason: $q->{'display_value'}";
    }
    $match = uc $match;
    push(@remove, $match);
  }
}
foreach (sort { length($b) <=> length($a) } @remove) {
  $act =~ s/\Q$_\E//; 
}
$act =~ s/^\s+//;
$act =~ s/\s+$//;
is($act, '', 'Found all expected order name/reason information set');

# Test chart loading, which actually loads more than just the chart.
# But start with the chart.
my $EMR = IBEX::EMR->new($site, $ibex, {'for_writing' => 1});
my $chart_file = $EMR->{'emr_file'};
my $chart_dir = $chart_file;
$chart_dir =~ s/\d{14}\.txt$//;
my @chart_lines;
if (-e $chart_file) {
  open my $chart_fh, '<', $chart_file;
  @chart_lines = <$chart_fh>;
  close $chart_fh;
}
unlink $chart_file;
IBEX::Utils::create_directory($chart_dir);

open my $chart_fh, '>', $chart_file;
close $chart_fh;

# Initial chart load has no data
$xml = get_xml({'site' => $site, 'delete' => $ibex, 'ibex' => $ibex, 'load_chart' => 1});
delete $data->{$ibex}->{'template_nct'}->{'205'}; # These are always populated if the new orders package can be loaded.
delete $data->{$ibex}->{'template_nct'}->{'230'};
ok(!keys(%{$data->{$ibex}->{'template_nct'}}), 'No chart template data loaded yet');
$data->notify($xml);

# Now load some data. Start with a patient that does not have an age
set_field('pat', "ibex='$ibex'", 'age', 0);
set_field('pat', "ibex='$ibex'", 'ageunits', '');
open $chart_fh, '>', $chart_file;
while(<DATA>) {
  print $chart_fh $_;
}
close $chart_fh;
$data->notify($xml);
delete $data->{$ibex}->{'template_nct'}->{'205'};
delete $data->{$ibex}->{'template_nct'}->{'230'};
ok(keys(%{$data->{$ibex}->{'template_nct'}}), 'Chart template data loaded');
ok(!exists $data->{$ibex}->{'last_vs_flags'}, 'VS flags not stored for patient without age');

# Now give the patient an age and check age-related stuff.
set_field('pat', "ibex='$ibex'", 'age', 2);
set_field('pat', "ibex='$ibex'", 'ageunits', 'W');

{
  local *IBEX::VITALS::vscompare = sub {
    die '';
  };
  $data->notify($xml);
  ok(exists $data->{$ibex}->{'last_vs_flags'}, 'VS flags stored for patient with age when vscompare dies');  
}

$data->notify($xml);
ok(exists $data->{$ibex}->{'last_vs_flags'}, 'VS flags stored for patient with age when vscompare does not die');

# TODO: Check data parsing from the chart

# Check Risk/SNOMED/Final diagnosis stuff
my $diagnosis_name = 'Abdominal Pain - Super Severe';
my $diag = {
  'bed' => '',
  'extender' => '0',
  'lmrp' => 'N',
  'mins' => '0',
  'cr' => 'N',
  'rvu' => '.00',
  'cpt' => '',
  'usrchg' => '0',
  'svctype' => '262',
  'amt' => '.00',
  'apc' => '1',
  'trxday' => '0',
  'name' => $diagnosis_name,
  'datechg' => '',
  'service' => '201',
  'riskgreen' => '',
  'type' => 'Q',
  'resident' => '0',
  'nurse' => '0',
  'trxdate' => $dateadd,
  'dept' => 'ED',
  'status' => 'A',
  'losecs' => ($losecs + int(rand(1000))),
  'ward' => 'TREAT',
  'tid' => '',
  'face' => '',
  'thrudate' => '',
  'usr' => '15',
  'alienkey' => 'k58dha',
  'ibex' => $ibex,
  'lvlpts' => '0',
  'dispense' => '',
  'qty' => '1',
  'losecslink' => '0',
  'riskred' => '',
  'site' => $site,
  'doctor' => '0',
  'drextender' => '0',
};
my @trx_entries = (
  $diag,
  {
    'bed' => '',
    'extender' => '0',
    'lmrp' => 'N',
    'mins' => '0',
    'cr' => 'N',
    'rvu' => '.00',
    'cpt' => '',
    'usrchg' => '0',
    'svctype' => '262',
    'amt' => '.00',
    'apc' => '1',
    'trxday' => '0',
    'name' => 'ICD Trx',
    'datechg' => '',
    'service' => '200',
    'riskgreen' => '',
    'type' => 'Q',
    'resident' => '0',
    'nurse' => '0',
    'trxdate' => $dateadd,
    'dept' => 'ED',
    'status' => 'A',
    'losecs' => ($losecs + int(rand(1000))),
    'ward' => 'TREAT',
    'tid' => '',
    'face' => '',
    'thrudate' => '',
    'usr' => '15',
    'alienkey' => '2345a',
    'ibex' => $ibex,
    'lvlpts' => '0',
    'dispense' => '',
    'qty' => '1',
    'losecslink' => '0',
    'riskred' => '',
    'site' => $site,
    'doctor' => '0',
    'drextender' => '0',    
  },
  {
    'bed' => '',
    'extender' => '0',
    'lmrp' => 'N',
    'mins' => '0',
    'cr' => 'N',
    'rvu' => '.00',
    'cpt' => '',
    'usrchg' => '0',
    'svctype' => '262',
    'amt' => '.00',
    'apc' => '1',
    'trxday' => '0',
    'name' => 'ICD Trx',
    'datechg' => '',
    'service' => '203',
    'riskgreen' => '',
    'type' => 'Q',
    'resident' => '0',
    'nurse' => '0',
    'trxdate' => $dateadd,
    'dept' => 'ED',
    'status' => 'A',
    'losecs' => ($losecs + int(rand(1000))),
    'ward' => 'TREAT',
    'tid' => '',
    'face' => '',
    'thrudate' => '',
    'usr' => '15',
    'alienkey' => 'adf2345sfgs',
    'ibex' => $ibex,
    'lvlpts' => '0',
    'dispense' => '',
    'qty' => '1',
    'losecslink' => '0',
    'riskred' => '',
    'site' => $site,
    'doctor' => '0',
    'drextender' => '0',    
  },  
  {
    'bed' => '',
    'extender' => '0',
    'lmrp' => 'N',
    'mins' => '0',
    'cr' => 'N',
    'rvu' => '.00',
    'cpt' => '',
    'usrchg' => '0',
    'svctype' => '262',
    'amt' => '.00',
    'apc' => '1',
    'trxday' => '0',
    'name' => 'Chart Entry',
    'datechg' => '',
    'service' => '200',
    'riskgreen' => '',
    'type' => 'I',
    'resident' => '0',
    'nurse' => '0',
    'trxdate' => $dateadd,
    'dept' => 'ED',
    'status' => 'A',
    'losecs' => ($losecs + int(rand(1000))),
    'ward' => 'TREAT',
    'tid' => '',
    'face' => '',
    'thrudate' => '',
    'usr' => '15',
    'alienkey' => '',
    'ibex' => $ibex,
    'lvlpts' => '0',
    'dispense' => '',
    'qty' => '1',
    'losecslink' => '0',
    'riskred' => '849',
    'site' => $site,
    'doctor' => '0',
    'drextender' => '0',    
  },  
  {
    'bed' => '',
    'extender' => '0',
    'lmrp' => 'N',
    'mins' => '0',
    'cr' => 'N',
    'rvu' => '.00',
    'cpt' => '',
    'usrchg' => '0',
    'svctype' => '262',
    'amt' => '.00',
    'apc' => '1',
    'trxday' => '0',
    'name' => 'Chart Entry 2',
    'datechg' => '',
    'service' => '200',
    'riskgreen' => ',,48,1,20,18,10,8,a',
    'type' => 'I',
    'resident' => '0',
    'nurse' => '0',
    'trxdate' => $dateadd,
    'dept' => 'ED',
    'status' => 'A',
    'losecs' => ($losecs + int(rand(1000))),
    'ward' => 'TREAT',
    'tid' => '',
    'face' => '',
    'thrudate' => '',
    'usr' => '15',
    'alienkey' => '',
    'ibex' => $ibex,
    'lvlpts' => '0',
    'dispense' => '',
    'qty' => '1',
    'losecslink' => '0',
    'riskred' => '849,,1,,asd,,a',
    'site' => $site,
    'doctor' => '0',
    'drextender' => '0',    
  },
  {
    'bed' => '',
    'extender' => '0',
    'lmrp' => 'N',
    'mins' => '0',
    'cr' => 'N',
    'rvu' => '.00',
    'cpt' => '',
    'usrchg' => '0',
    'svctype' => '262',
    'amt' => '.00',
    'apc' => '1',
    'trxday' => '0',
    'name' => 'Chart Entry 3',
    'datechg' => '',
    'service' => '200',
    'riskgreen' => '5ja,a4,4,6',
    'type' => 'I',
    'resident' => '0',
    'nurse' => '0',
    'trxdate' => $dateadd,
    'dept' => 'ED',
    'status' => 'A',
    'losecs' => ($losecs + int(rand(1000))),
    'ward' => 'TREAT',
    'tid' => '',
    'face' => '',
    'thrudate' => '',
    'usr' => '15',
    'alienkey' => '',
    'ibex' => $ibex,
    'lvlpts' => '0',
    'dispense' => '',
    'qty' => '1',
    'losecslink' => '0',
    'riskred' => '',
    'site' => $site,
    'doctor' => '0',
    'drextender' => '0',    
  },
  {
    'bed' => '',
    'extender' => '0',
    'lmrp' => 'N',
    'mins' => '0',
    'cr' => 'N',
    'rvu' => '.00',
    'cpt' => '',
    'usrchg' => '0',
    'svctype' => '262',
    'amt' => '.00',
    'apc' => '1',
    'trxday' => '0',
    'name' => 'CPT Trx',
    'datechg' => '',
    'service' => '220',
    'riskgreen' => ',,a,hd,21,,,,',
    'type' => 'Q',
    'resident' => '0',
    'nurse' => '0',
    'trxdate' => $dateadd,
    'dept' => 'ED',
    'status' => 'A',
    'losecs' => ($losecs + int(rand(1000))),
    'ward' => 'TREAT',
    'tid' => '',
    'face' => '',
    'thrudate' => '',
    'usr' => '15',
    'alienkey' => '',
    'ibex' => $ibex,
    'lvlpts' => '0',
    'dispense' => '',
    'qty' => '1',
    'losecslink' => '0',
    'riskred' => 'a,b,c,39,1',
    'site' => $site,
    'doctor' => '0',
    'drextender' => '0',    
  },  
  {
    'bed' => '',
    'extender' => '0',
    'lmrp' => 'N',
    'mins' => '0',
    'cr' => 'N',
    'rvu' => '.00',
    'cpt' => '',
    'usrchg' => '0',
    'svctype' => '262',
    'amt' => '.00',
    'apc' => '1',
    'trxday' => '0',
    'name' => 'NO-OP Trx',
    'datechg' => '',
    'service' => '240',
    'riskgreen' => ',',
    'type' => 'Q',
    'resident' => '0',
    'nurse' => '0',
    'trxdate' => $dateadd,
    'dept' => 'ED',
    'status' => 'A',
    'losecs' => ($losecs + int(rand(1000))),
    'ward' => 'TREAT',
    'tid' => '',
    'face' => '',
    'thrudate' => '',
    'usr' => '15',
    'alienkey' => '',
    'ibex' => $ibex,
    'lvlpts' => '0',
    'dispense' => '',
    'qty' => '1',
    'losecslink' => '0',
    'riskred' => '',
    'site' => $site,
    'doctor' => '0',
    'drextender' => '0',    
  },  
);
my (@rr, @rg, %matches);
foreach(@trx_entries) {
  my $k = uc($_->{'alienkey'});
  if ($_->{'type'} eq 'Q' && $k) {
    my $SVC = $_->{'service'};
    if ($SVC == 200 || $SVC == 201 || $SVC == 203) {
      $matches{'icd'}->{$k} = 1;
    } elsif ($SVC == 210) {
      $matches{'svc'}->{$k} = 1;
    } elsif ($SVC == 220) {
      $matches{'cpt'}->{$k} = 1;
    }
  }
  if ($_->{'type'} eq 'I') {
    push @rg, IBEX::PATIENT::_risk_list($_->{'riskgreen'}) if ($_->{'riskgreen'});
    push @rr, IBEX::PATIENT::_risk_list($_->{'riskred'})   if ($_->{'riskred'});
  }

  push(@{$inserts{'trx'}}, $_);
  table_insert('trx', $_);
}

$data->notify($xml);
is($data->{$ibex}->{'fd_text'}, $diag->{'name'}, 'Expected diagnosis was set');
is($data->{$ibex}->{'fd_code'}, $diag->{'alienkey'}, 'Expected diagnosis alienkey was set');
foreach my $match_type (keys %matches) {
  my %matched = %{$matches{$match_type}};
  my $attr = $match_type . '_list';
  unless(is_deeply(\%matched, $data->{$ibex}->{$attr}, "Expected data set for $match_type list - " . join(', ', keys %{$matches{$match_type}}))) {
    diag("Data stored:");
    diag(Dumper($data->{$ibex}->{$attr}));
  }
} 
foreach my $rr (@rr) {
  $rr = undef if (grep { $_ eq $rr } @rg); 
}
@rr = grep { defined } @rr;
my @act_rr = sort { $a <=> $b } @{$data->{$ibex}->{'rr'}};
my @exp_rr = sort { $a <=> $b } @rr;
my @act_rg = sort { $a <=> $b } @{$data->{$ibex}->{'rg'}};
my @exp_rg = sort { $a <=> $b } @rg;
is_deeply(\@act_rr, \@exp_rr, 'Stored expected riskred values - ' . join(',', @exp_rr));
is_deeply(\@act_rg, \@exp_rg, 'Stored expected riskgreen values - ' . join(',', @exp_rg));


# Add some current meds and check the results.
my @alg_inserts = (
  {
    'ibex'         => $ibex,
    'class'        => 160,
    'cat'          => 220,
    'drug'         => 'd04299',
    'usrchg'       => 0,
    'usr'          => 0,
    'dateadd'      => $dateadd,
    'datechg'      => '',
    'status'       => IBEX::AlgMed::ACTIVE(),
    'site'         => $site,
    'name'         => 'Tylenol',
    'med_name'     => 'Tylenol',
    'type'         => IBEX::AlgMed::CURRENT_MEDICATIONS(),
    'recstat'      => 'STOP',
    'unit'         => 'g',
    'route'        => 'rte',
    'sched'        => 'daily',
    'actionstatus' => IBEX::AlgMed::CONFIRMED(),
  },
  {
    'ibex'         => $ibex,
    'class'        => 0,
    'cat'          => 0,
    'drug'         => 'd00749',
    'usrchg'       => 0,
    'usr'          => 0,
    'dateadd'      => $dateadd,
    'datechg'      => '',
    'status'       => IBEX::AlgMed::ACTIVE(),
    'site'         => $site,
    'name'         => 'Acetaminophen',
    'med_name'     => 'Acetaminophen',
    'type'         => IBEX::AlgMed::CURRENT_MEDICATIONS(),
    'recstat'      => 'FOO',
    'unit'         => '',
    'route'        => '',
    'sched'        => '',
    'actionstatus' => IBEX::AlgMed::UNCONFIRMED(),
  },
  {
    'ibex'         => $ibex,
    'class'        => 0,
    'cat'          => 0,
    'drug'         => IBEX::AlgMed::FREE_TEXT(),
    'usrchg'       => 0,
    'usr'          => 0,
    'dateadd'      => $dateadd,
    'datechg'      => '',
    'status'       => IBEX::AlgMed::ACTIVE(),
    'site'         => $site,
    'name'         => 'FT MED!',
    'type'         => IBEX::AlgMed::CURRENT_MEDICATIONS(),
    'recstat'      => '',
    'unit'         => '',
    'route'        => '',
    'sched'        => '',
    'actionstatus' => IBEX::AlgMed::CONFIRMED(),
  },      
  {
    'ibex'         => $ibex,
    'class'        => 0,
    'cat'          => 0,
    'drug'         => 'd00088',
    'usrchg'       => 0,
    'usr'          => 0,
    'dateadd'      => $dateadd,
    'datechg'      => '',
    'status'       => IBEX::AlgMed::INACTIVE(),
    'site'         => $site,
    'name'         => 'Inactive Med',
    'med_name'     => 'Inactive Med',    
    'type'         => IBEX::AlgMed::CURRENT_MEDICATIONS(),
    'recstat'      => '',
    'unit'         => '',
    'route'        => '',
    'sched'        => '',
    'actionstatus' => IBEX::AlgMed::CONFIRMED(),
  },      
  {
    'ibex'         => $ibex,
    'class'        => 0,
    'cat'          => 0,
    'drug'         => 'd00537',
    'usrchg'       => 0,
    'usr'          => 0,
    'dateadd'      => $dateadd,
    'datechg'      => '',
    'status'       => IBEX::AlgMed::ACTIVE(),
    'site'         => $site,
    'name'         => 'Rejected med',
    'med_name'     => 'Rejected med',    
    'type'         => IBEX::AlgMed::CURRENT_MEDICATIONS(),
    'recstat'      => '',
    'unit'         => '',
    'route'        => '',
    'sched'        => '',
    'actionstatus' => IBEX::AlgMed::REJECTED(),
  },        
);

for my $alg_insert ( @alg_inserts ) {
  push @{$inserts{'alg'}}, $alg_insert;
  table_insert('alg', $alg_insert); 
}

# Add some problem list entries
my @problem_inserts = ( 
  {
    'ibex'                => $ibex,
    'problem_code'        => '12.34.56',
    'problem_code_system' => 'SNOMED',
    'problem_name'        => 'My Problem',
    'problem_display'     => '',
    'status_code'         => 'ACT',
    'status_display'      => 'Active',
    'status_code_system'  => 'PC',
    'onset_date'          => '',
    'resolution_date'     => '',
    'entered_by'          => '',
    'comment'             => '',
    'modify_date'         => '2000-06-01 08:59:26.000',
    'modify_user'         => 0,
    'internal_status'     => 'A',
    'action'              => 'E',
    'confirm_status'      => 'C',
    'external_id'         => '',
    'action_date'         => '2000-06-01 08:59:26.000',
    'ccd_count'           => 1,
    'snomed_code'         => '',
  },
  {
    'ibex'                => $ibex,
    'problem_code'        => '123.456',
    'problem_code_system' => 'ICD-10',
    'problem_name'        => 'Another Problem',
    'problem_display'     => '',
    'status_code'         => 'RES',
    'status_display'      => 'Resolved',
    'status_code_system'  => 'PC',
    'onset_date'          => '',
    'resolution_date'     => '',
    'entered_by'          => '',
    'comment'             => '',
    'modify_date'         => '2000-06-01 08:59:26.000',
    'modify_user'         => 0,
    'internal_status'     => 'R',
    'action'              => 'N',
    'confirm_status'      => 'U',
    'external_id'         => '',
    'action_date'         => '2000-06-01 08:59:26.000',
    'ccd_count'           => 1,
    'snomed_code'         => '54321',
  }
);
for my $problem_insert ( @problem_inserts ) {
  push @{$inserts{'problem_episode'}}, $problem_insert;
  table_insert('problem_episode', $problem_insert); 
}

$data->notify($xml);
ok(@{$data->{$ibex}->{'current_meds_drugs'}}, 'Current meds drugs stored');
my @matches = (map { $_->{'drug'} } grep { $_->{'actionstatus'} eq IBEX::AlgMed::CONFIRMED() && $_->{'status'} eq IBEX::AlgMed::ACTIVE() && $_->{'type'} eq IBEX::AlgMed::CURRENT_MEDICATIONS() } @{$inserts{'alg'}});
foreach my $drug_id (@matches) {
  ok((grep { $_ eq $drug_id } @{$data->{$ibex}->{'current_meds_drugs'}}), "Found drug id '$drug_id' in data store");
}

{
  my $snomed_oid = '2.16.840.1.113883.6.96';
  my $problem = $data->{$ibex}->{'problem'};
  
  ok( $problem->{'exists'} == 2, "Problem List exists and count = 2" );
  
  ok( $problem->{'name_count'}->{'MY PROBLEM'}      == 1, "Problem List for 'My Problem' exists and count = 1" );
  ok( $problem->{'name_count'}->{'ANOTHER PROBLEM'} == 1, "Problem List for 'Another Problem' exists and count = 1" );
  
  ok( $problem->{'name_status'}->{'MY PROBLEM'}->{'ACTIVE'}        == 1, "Problem List status for 'My Problem' / ACTIVE exists and count = 1" );
  ok( $problem->{'name_status'}->{'MY PROBLEM'}->{'ACT'}           == 1,    "Problem List statys for 'My Problem' / ACT exists and count = 1" );
  ok( $problem->{'name_status'}->{'ANOTHER PROBLEM'}->{'RESOLVED'} == 1, "Problem List status for 'Another Problem' / RESOLVED exists and count = 1" );
  ok( $problem->{'name_status'}->{'ANOTHER PROBLEM'}->{'RES'}      == 1, "Problem List status for 'Another Problem' / RES exists and count = 1" );
  
  ok( $problem->{'system_code_status'}->{'ICD-10'}->{'123.456'}->{'RESOLVED'} == 1, "Problem List code_system for 'ICD-10' / 123.456 / RESOLVED exists and count = 1" );
  ok( $problem->{'system_code_status'}->{'ICD-10'}->{'123.456'}->{'RES'}      == 1, "Problem List code_system for 'Another Problem' / 123.456 / RES exists and count = 1" );
  ok( $problem->{'system_code_status'}->{'SNOMED'}->{'12.34.56'}->{'ACTIVE'}  == 1, "Problem List code_system for 'SNOMED' / 12.34.56 / ACTIVE exists and count = 1" );
  ok( $problem->{'system_code_status'}->{'SNOMED'}->{'12.34.56'}->{'ACT'}     == 1, "Problem List code_system for 'SNOMED' / 12.34.56 / ACT exists and count = 1" );

  ok( $problem->{'system_code_status'}->{$snomed_oid}->{'54321'}->{'RES'}     == 1, "Problem List code_system for 'SNOMED' oid='$snomed_oid' / 54321 / ACT from snomed_code field" );
  ok( $problem->{'system_code_exists'}->{$snomed_oid}->{'54321'}              > 0,  "Problem List code_system for 'SNOMED' oid='$snomed_oid' / 54321 / exists value" );
}

# Add some medication services and check them
my $given_medsvc_name  = 'Amoxicillin (As Trihydrate)';
my $ordered_medsvc_name = 'Ibuprofen (As L-Lysine)';
my $ft_medsvc_name = 'Fluffy Puff Marshmallows';
my $ft_medsvc_notes = 'The fluffiest of all marshmallows';
my $ft_medsvc_route = 'BONFIRE!';
my $acknowledged_medsvc_name = 'Nitro-Bid';
my $held_medsvc_name = 'PredniSONE';
my $inactive_medsvc_name = 'Vicodin';
my $combo_medsvc_name = 'Banana Bag';
my $combo_medsvc_comp_1_name = 'Dextrose';
my $combo_medsvc_comp_2_name = 'Sodium Chloride';

push(@{$inserts{'med'}},
  {
    'ibex'          => $ibex,
    'site'          => $site,
    'losecs'        => $losecs, 
    'status'        => 'A',
    'type'          => 'M',
    'name'          => '',
    'route'         => '',
    'unit'          => '',
    'schedule'      => '',
    'dose'          => '',
    'med_time'      => '',
    'med_repeat'    => '',
    'med_notes'     => '',
    'med_barcode'   => '',
    'order_for_usr' => 1,
    'order_usr'     => 1,
    'give_usr'      => 2,    
    'give_date'     => $dateadd,
  },
  {
    'ibex'          => $ibex,
    'site'          => $site,
    'losecs'        => ($losecs + 1), 
    'status'        => 'A',
    'type'          => 'M',
    'name'          => '',
    'route'         => '',
    'unit'          => '',
    'schedule'      => '',
    'dose'          => '',
    'med_time'      => '',
    'med_repeat'    => '',
    'med_notes'     => '',
    'med_barcode'   => '',
    'order_for_usr' => 1,
    'order_usr'     => 1,
  },
  {
    'ibex'          => $ibex,
    'site'          => $site,
    'losecs'        => ($losecs + 2), 
    'status'        => 'A',
    'type'          => 'M',
    'name'          => $ft_medsvc_name,
    'route'         => $ft_medsvc_route,
    'unit'          => '',
    'schedule'      => '',
    'dose'          => '',
    'med_time'      => '',
    'med_repeat'    => '',
    'med_notes'     => $ft_medsvc_notes,
    'med_barcode'   => '',
    'order_for_usr' => 1,
    'order_usr'     => 1,
    'give_date'     => $dateadd,
  },
  {
    'ibex'          => $ibex,
    'site'          => $site,
    'losecs'        => ($losecs + 3), 
    'status'        => 'A',
    'type'          => 'M',
    'name'          => $acknowledged_medsvc_name,
    'route'         => '',
    'unit'          => '',
    'schedule'      => '',
    'dose'          => '',
    'med_time'      => '',
    'med_repeat'    => '',
    'med_notes'     => '',
    'med_barcode'   => '',
    'order_for_usr' => 1,
    'order_usr'     => 1,
    'give_date'     => $dateadd,
    'ack_date'      => $dateadd,
  },
  {
    'ibex'          => $ibex,
    'site'          => $site,
    'losecs'        => ($losecs + 4), 
    'status'        => 'A',
    'type'          => 'M',
    'name'          => $held_medsvc_name,
    'route'         => '',
    'unit'          => '',
    'schedule'      => '',
    'dose'          => '',
    'med_time'      => '',
    'med_repeat'    => '',
    'med_notes'     => '',
    'med_barcode'   => '',
    'order_for_usr' => 1,
    'order_usr'     => 1,
    'hold_date'     => $dateadd,
  },    
  {
    'ibex'          => $ibex,
    'site'          => $site,
    'losecs'        => ($losecs + 5), 
    'status'        => 'I',
    'type'          => 'M',
    'name'          => $inactive_medsvc_name,
    'route'         => '',
    'unit'          => '',
    'schedule'      => '',
    'dose'          => '',
    'med_time'      => '',
    'med_repeat'    => '',
    'med_notes'     => '',
    'med_barcode'   => '',
    'order_for_usr' => 1,
    'order_usr'     => 1,
  },    
  {
    'ibex'          => $ibex,
    'site'          => $site,
    'losecs'        => ($losecs + 6), 
    'status'        => 'A',
    'type'          => 'M',
    'name'          => $combo_medsvc_name,
    'route'         => '',
    'unit'          => '',
    'schedule'      => '',
    'dose'          => '',
    'med_time'      => '',
    'med_repeat'    => '',
    'med_notes'     => '',
    'med_barcode'   => '',
    'order_for_usr' => 1,
    'order_usr'     => 1,
  },     
);

my %med_info;
    while ( my $res = $data->{'db'}->select_rows('
    SELECT
      n.brand_description,
      n.drug_id,
      c.multum_category_id AS subcat,
      s.multum_category_id AS cat
    FROM vantagerx..ndc_denorm n 
    LEFT JOIN vantagerx..multum_category_drug_xref c ON c.drug_id = n.drug_id
    LEFT JOIN vantagerx..multum_category_sub_xref s ON s.sub_category_id = c.multum_category_id
    WHERE brand_description IN (?,?,?,?,?,?,?)',
  'Amoxil', 'Motrin', $acknowledged_medsvc_name, $held_medsvc_name, $inactive_medsvc_name, $combo_medsvc_comp_1_name, $combo_medsvc_comp_2_name
) ) {
  $med_info{$res->{'brand_description'}} = $res;
}

push(@{$inserts{'med_details'}},
  {
    'ibex'             => $ibex,
    'site'             => $site,
    'losecs'           => $losecs,
    'entered_dose'     => '',
    'entered_unit'     => '',
    'brand_name'       => 'Amoxil',
    'active_name'      => $given_medsvc_name,
    'drug_route'       => 'Oral',
    'drug_form'        => 'Capsule',
    'drug_strength'    => '500 mg',
    'drug_db_type'     => 'M',
    'active_id'        => '12',
    'drug_id'          => $med_info{'Amoxil'}->{'drug_id'},
    'packaging_id'     => '',
    'drug_category_id' => $med_info{'Amoxil'}->{'subcat'},
  },
  {
    'ibex'             => $ibex,
    'site'             => $site,
    'losecs'           => ($losecs + 1),
    'entered_dose'     => '',
    'entered_unit'     => '',
    'brand_name'       => 'Motrin',
    'active_name'      => $ordered_medsvc_name,
    'drug_route'       => 'Nasal',
    'drug_form'        => 'Tablet',
    'drug_strength'    => '400 mg',
    'drug_db_type'     => 'M',
    'active_id'        => '8',
    'drug_id'          => $med_info{'Motrin'}->{'drug_id'},
    'packaging_id'     => '',
    'drug_category_id' => $med_info{'Motrin'}->{'subcat'},
  },
  {
    'ibex'             => $ibex,
    'site'             => $site,
    'losecs'           => ($losecs + 3),
    'entered_dose'     => '',
    'entered_unit'     => '',
    'brand_name'       => $acknowledged_medsvc_name,
    'active_name'      => $acknowledged_medsvc_name,
    'drug_route'       => 'Rectal',
    'drug_form'        => 'Suppository',
    'drug_strength'    => '40000 G',
    'drug_db_type'     => 'M',
    'active_id'        => '5',
    'drug_id'          => $med_info{$acknowledged_medsvc_name}->{'drug_id'},
    'packaging_id'     => '',
    'drug_category_id' => $med_info{$acknowledged_medsvc_name}->{'subcat'},
  },
  {
    'ibex'             => $ibex,
    'site'             => $site,
    'losecs'           => ($losecs + 4),
    'entered_dose'     => '',
    'entered_unit'     => '',
    'brand_name'       => $held_medsvc_name,
    'active_name'      => $held_medsvc_name,
    'drug_route'       => 'Ear',
    'drug_form'        => 'mist',
    'drug_strength'    => '1 g/l',
    'drug_db_type'     => 'M',
    'active_id'        => '15',
    'drug_id'          => $med_info{$held_medsvc_name}->{'drug_id'},
    'packaging_id'     => '21',
    'drug_category_id' => $med_info{$held_medsvc_name}->{'subcat'},
  },    
  {
    'ibex'             => $ibex,
    'site'             => $site,
    'losecs'           => ($losecs + 5),
    'entered_dose'     => '',
    'entered_unit'     => '',
    'brand_name'       => $inactive_medsvc_name,
    'active_name'      => $inactive_medsvc_name,
    'drug_route'       => 'IV',
    'drug_form'        => 'liquid',
    'drug_strength'    => '1 mg/mL',
    'drug_db_type'     => 'M',
    'active_id'        => '145',
    'drug_id'          => $med_info{$inactive_medsvc_name}->{'drug_id'},
    'packaging_id'     => '',
    'drug_category_id' => $med_info{$inactive_medsvc_name}->{'subcat'},
  },     
  {
    'ibex'             => $ibex,
    'site'             => $site,
    'losecs'           => ($losecs + 6),
    'entered_dose'     => '',
    'entered_unit'     => '',
    'brand_name'       => $combo_medsvc_comp_1_name,
    'active_name'      => $combo_medsvc_comp_1_name,
    'drug_route'       => 'IV',
    'drug_form'        => 'liquid',
    'drug_strength'    => '1 mg/mL',
    'drug_db_type'     => 'M',
    'active_id'        => '13',
    'drug_id'          => $med_info{$combo_medsvc_comp_1_name}->{'drug_id'},
    'packaging_id'     => '',
    'drug_category_id' => $med_info{$combo_medsvc_comp_1_name}->{'subcat'},
  },     
  {
    'ibex'             => $ibex,
    'site'             => $site,
    'losecs'           => ($losecs + 6),
    'entered_dose'     => '',
    'entered_unit'     => '',
    'brand_name'       => $combo_medsvc_comp_2_name,
    'active_name'      => $combo_medsvc_comp_2_name,
    'drug_route'       => 'IV',
    'drug_form'        => 'liquid',
    'drug_strength'    => '1 mg/mL',
    'drug_db_type'     => 'M',
    'active_id'        => '90',
    'drug_id'          => $med_info{$combo_medsvc_comp_2_name}->{'drug_id'},
    'packaging_id'     => '',
    'drug_category_id' => $med_info{$combo_medsvc_comp_2_name}->{'subcat'},
  },         
);

foreach my $tbl ('med', 'med_details') {
  foreach my $entry (@{$inserts{$tbl}}) {
    table_insert($tbl, $entry); 
  }
}
$data->notify($xml);
@matches = grep { $_->{'status'} eq 'A' && $_->{'name'} ne $ft_medsvc_name } @{$inserts{'med'}};
foreach my $med (@matches) {
  my @components = grep { $_->{'losecs'} == $med->{'losecs'} } @{$inserts{'med_details'}};
  foreach(@components) {
    diag ( $_->{'brand_name'} );
    my $active = $_->{'active_id'};
    my $cat    = $_->{'drug_category_id'};
    my $class  = $med_info{$_->{'brand_name'}}->{'cat'};
    ok((grep { $_ eq $active } @{$data->{$ibex}->{'med_svc_meds_ordered'}}),  "Found active id '$active' in ordered meds info");
    ok((grep { $_ eq $cat }    @{$data->{$ibex}->{'med_svc_cats_ordered'}}),  "Found category id '$cat' in ordered meds info");
    ok((grep { $_ eq $class }  @{$data->{$ibex}->{'med_svc_class_ordered'}}), "Found class id '$class' in ordered meds info");

    if ($med->{'give_date'}) {
      ok((grep { $_ eq $active } @{$data->{$ibex}->{'med_svc_meds_given'}}),  "Found active id '$active' in given meds info");
      ok((grep { $_ eq $cat }    @{$data->{$ibex}->{'med_svc_cats_given'}}),  "Found category id '$cat' in given meds info");            
      ok((grep { $_ eq $class }  @{$data->{$ibex}->{'med_svc_class_given'}}), "Found class id '$class' in given meds info");            
    } else {
      ok(!(grep { $_ eq $active } @{$data->{$ibex}->{'med_svc_meds_given'}}),  "Did not find active id '$active' in given meds info");
      ok(!(grep { $_ eq $cat }    @{$data->{$ibex}->{'med_svc_cats_given'}}),  "Did not find category id '$cat' in given meds info");                  
      ok(!(grep { $_ eq $class }  @{$data->{$ibex}->{'med_svc_class_given'}}), "Did not find class id '$class' in given meds info");            
    }
  }
}

# TODO: Add allergies and check those through 'load_chart'.

# Test lab result loading
ok(!keys(%{$data->{$ibex}->{'lab_results'}}), 'No lab result data stored without requesting it');

# Patient without account number
set_field('pat', "ibex='$ibex'", 'acctnum', '');
$xml = get_xml({'site' => $site, 'delete' => $ibex, 'ibex' => $ibex, 'load_lab' => 1});
ok(!exists $data->{'lab_results'}, 'No lab result data stored without account number');

# Patient with account number but no results file
my $acctnum = 'rIEDt3st';
set_field('pat', "ibex='$ibex'", 'acctnum', $acctnum);
ok(!exists $data->{'lab_results'}, 'No lab result data stored without results file');

# Patient with account number and lab results file in new format
my $results_file = get_root() . '\\link\\ord\\' . $pat->{'site'} . '-' . $acctnum . '.txt';
my $test_1_name = "RNC34007";
my $test_2_name = "GLUCOSE";
my $exclude_name = "DATA WE CARE NOT TO SEE";
open my $f, '>', $results_file;
print $f "
MSH|^~\&|RAD|site_11|CHP|C|201205100842||ORU|755135|P|2.1
PID|1|0040435|72878426||Testing^AMY|||||||||||||072402123
OBR||00001^001|0003571295C3400734007|^NUS PREG UTERUS 2/3 TRIMESTER^^^^|||200802090935|200802091023||||||||WILSON-COLEMAN, MARCIETTA^||||||||RNC-UN||||||WA
OBX|1|TX|$exclude_name^|1| ||||||Z|||200802090935
OBX|2|TX|$exclude_name^|1| ||||||Z|||200802090935
OBX|3|TX|^$test_1_name^|1|      Fetal Sonogram -  Twin A||||||Z|||200802090935
OBX|4|TX|^$test_1_name^|1|      ||||||Z|||200802090935
OBX|5|TX|^$test_1_name^|1|Fetal#   Presentation     GS    CRL   BPD   Wks      HC    Wks||||||Z|||200802090935
OBX|6|TX|^$test_1_name^|1|A        TRV                          3.2   16       12.8  16.4||||||Z|||200802090935
OBX|7|TX|^$test_1_name^|1|                                   ||||||Z|||200802090935
OBX|8|TX|^$test_1_name^|1|  AC     Wks      FL      Wks      HC/AC||||||Z|||200802090935
OBX|9|TX|^$test_1_name^|1|10.8     16.5     2.1     16.1     1.19||||||Z|||200802090935
OBX|10|TX|^$test_1_name^|1| ||||||Z|||200802090935
OBX|11|TX|^$test_1_name^|1|      Fetal Anatomy||||||Z|||200802090935
OBX|12|TX|^$test_1_name^|1| ||||||Z|||200802090935
OBX|13|TX|^$test_1_name^|1|Cerebral            N||||||Z|||200802090935
OBX|14|TX|^$test_1_name^|1|Ventricles||||||Z|||200802090935
OBX|15|TX|^$test_1_name^|1|Posterior Fossa     N||||||Z|||200802090935
OBX|16|TX|^$test_1_name^|1|Spinal Column       N||||||Z|||200802090935
OBX|22|TX|^$test_1_name^|1|Stomach             N||||||Z|||200802090935
OBX|23|TX|^$test_1_name^|1|Cord Insertion      N||||||Z|||200802090935
OBX|24|TX|^$test_1_name^|1|3 Vessel Cord       N||||||Z|||200802090935
OBX|6|NM|^$test_2_name^^^^|1|123 - H|mg/dL|70-99|H|||F|||200701180002|R^ROUTINE LAB|20752^MULLER^JOHANNA||||||||^^^^
OBX|6|CE|^$test_2_name^^^^|2|-------------------------------------|||||||||200701180002|R^ROUTINE LAB|20752^MULLER^JOHANNA||||||||^^^^
OBX|6|CE|^$test_2_name^^^^|3|FASTING GLUCOSE INTERPRETATION|||||||||200701180002|R^ROUTINE LAB|20752^MULLER^JOHANNA||||||||^^^^
OBX|6|CE|^$test_2_name^^^^|4|-------------------------------------|||||||||200701180002|R^ROUTINE LAB|20752^MULLER^JOHANNA||||||||^^^^
OBX|6|CE|^$test_2_name^^^^|5|70-99           NORMAL|||||||||200701180002|R^ROUTINE LAB|20752^MULLER^JOHANNA||||||||^^^^
OBX|6|CE|^$test_2_name^^^^|6|100-125         IMPAIRED FASTING GLUCOSE|||||||||200701180002|R^ROUTINE LAB|20752^MULLER^JOHANNA||||||||^^^^
OBX|6|CE|^$test_2_name^^^^|7|>/=126          ABNORMAL|||||||||200701180002|R^ROUTINE LAB|20752^MULLER^JOHANNA||||||||^^^^
OBX
";
close $f;
$data->notify($xml);
ok(exists $data->{$ibex}->{'lab_results'}->{$test_1_name}, "Lab result data for test '$test_1_name' stored from new format file");
ok(exists $data->{$ibex}->{'lab_results'}->{$test_2_name}, "Lab result data for test '$test_2_name' stored from new format file");
ok(!exists $data->{$ibex}->{'lab_results'}->{$exclude_name}, "Lab result data for test '$exclude_name' not stored from new format file");

# Results file in old format
delete $data->{$ibex}->{'lab_results'};
my $results_file_2 = get_root() . '\\link\\ord\\' . $pat->{'site'} . $acctnum . '.txt';
rename($results_file, $results_file_2);
$data->notify($xml);
ok(exists $data->{$ibex}->{'lab_results'}->{$test_1_name}, "Lab result data for test '$test_1_name' stored from old format file");
ok(exists $data->{$ibex}->{'lab_results'}->{$test_2_name}, "Lab result data for test '$test_2_name' stored from old format file");
ok(!exists $data->{$ibex}->{'lab_results'}->{$exclude_name}, "Lab result data for test '$exclude_name' not stored from old format file");

# Test get_all_notify
my @notify = (28, 8, 10, 28, 4, 0, -10);
$data->{$ibex}->{'notify'} = \@notify;
$data->{$ibex}->{'failure'} = 89;
my %expected = map { $_ => 1 } (grep { $_ > 0 } @notify);
my @act = sort { $a <=> $b } $data->get_all_notify('notify', 'failure');
my @exp = sort { $a <=> $b } keys %expected;
is_deeply(\@act, \@exp, "Got expected notify list back from get_all_notify");

# Test _risk_list
my $str = 'A,B,0,-10,5,C';
@exp = (grep { $_ && !/\D/ } split(/\,/, $str));
@act = IBEX::PATIENT::_risk_list($str);
is_deeply(\@act, \@exp, "Got expected risk list back from _risk_list");

sub cleanup {
  if ($results_file && -e $results_file) {
    unlink $results_file;
  }
  if ($results_file_2 && -e $results_file_2) {
    unlink $results_file_2;
  }
  if ($chart_file && @chart_lines) {
    open my $chart_fh, '>', $chart_file;
    print $chart_fh @chart_lines;
    close $chart_fh;
  }
  
  if ($DB) {
    if ($site && $ibex) {
      $DB->execute('DELETE FROM trx WHERE site=? AND ibex=?', $site, $ibex);
    }
    foreach my $tbl (keys %inserts) {
      foreach (@{$inserts{$tbl}}) {
        if ($tbl eq 'idx') {
          $DB->execute("DELETE FROM $tbl WHERE site=? AND type=? AND id=?", $_->{'site'}, $_->{'type'}, $_->{'id'});
        } else {
          $DB->execute("DELETE FROM $tbl WHERE site=? AND ibex=?", $_->{'site'}, $_->{'ibex'}); 
        }
      }
    }    
  }  
}

sub get_xml {
  my $attr = shift;
  my $xml = '<root>';
  foreach (keys %{$attr}) {
    $xml .= '<' . $_ . '>' . IBEX::Escape::xml_escape($attr->{$_}) . '</' . $_ . '>' . "\n"; 
  } 
  $xml .= '</root>';
}

# Sample chart file
__DATA__
20121004084913:2542:|1|TRIAGE|ADMISSION|^sTRANSPORT:^TRIAGEHEADER5=Carried&^sDEPT:^TRIAGEHEADER10=Emergency&^sBED:^TRIAGEHEADER11=WAIT
20121004084913:2542:|1|TRIAGE|PATIENT|^sNAME:=Wwwww, Wwww Www W&^sGENDER:^TRIAGEHEADER2=male&^sDOB:=Fri Feb 27, 1903&^sTIME OF GREET:=&^sTIME OF CALL IN:=&^sLANGUAGE:=Other&^sRACE:=Eastern Indian&^sZip Code:=5423534523&^sMEDICAL RECORD NUMBER:=344656f&^sPERSON ID:=sgfsdsdfgsdt3453245
20121004084913:2542:|1|TRIAGE|PREVIOUS VISIT ALLERGIES|^D=4-aminoquinolines, A-Mantle, ABC to Z - Entered brand: abcdef, Absorbine Jr. Pain Patch, Acetaminophen, Acetaminophen-Codeine Phosphate, Acetaminophen-Propoxyphene Napsylate, Acne-10, Adrenalin, Topical, Advil Junior Strength, Afluria Preservative-Free 2010-2011, Albatussin SR, Belladonna, Benzoyl peroxide topical, Chlorpheniramine, Ciprofloxacin, Codeine, Dextromethorphan, GuaiFENesin, Nafazair, Opium, Phenylephrine, Propoxyphene, Secura Personal Cleanser, This is simply the greatest drug known to man, Ultiva, Urea topical, ZoDerm Redi-Pads
20121004084913:2542:865|3|PAST MEDICAL HISTORY|MEDICAL HISTORY|^D^^QS12=Triage assessment performed
20121004084913:2542:::I|1|TRIAGE|PATIENT|^sIBEX NUMBER:=20121004084913
20121004084913:2542|10|FLOWSHEET|VITAL SIGNS|BP^PULSE^RESP^TEMP^PAIN^O2 SAT^TIME
20121004084913:2542::::e442::::::0:20121004084852|11|FLOWSHEET||5/5^5^5^5^5^5^10/4/2012 08:48
20121004084913:2542::::e442::::::0:20121004084852|11|FLOWSHEET ATTRIBUTES||(Sitting Down)^(Wrist)^(Mouth)^(A)^^on Room Air
20121004084913:2542::::e442::::::0:20121004084852|1|TRIAGE|VITAL SIGNS|^sBP^TRIAGEHEADER12=5/5&^s^TRIAGEHEADER19=(Sitting Down)&^sPulse^TRIAGEHEADER13=5&^s^TRIAGEHEADER20=(Wrist)&^sResp^TRIAGEHEADER14=5&^s^TRIAGEHEADER21=(Mouth)&^sTemp^TRIAGEHEADER15=5&^s^TRIAGEHEADER22=(A)&^sPain^TRIAGEHEADER16=5&^sO2 Sat^TRIAGEHEADER17=5&^s^TRIAGEHEADER17=on Room Air&^sTime^TRIAGEHEADER18=10/4/2012 08:48
20121004084914:2542::::::::::0:20121004084912|1|TRIAGE|NO PART|
