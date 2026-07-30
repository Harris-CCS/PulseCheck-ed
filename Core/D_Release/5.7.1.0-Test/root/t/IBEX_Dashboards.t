use strict;

use Test::More 'no_plan';
use Test::Exception;

use_ok('File::Copy');
use_ok('IBEX::Dashboards');
use_ok('IBEX::Utils');
use_ok('TestMethods');

END { cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT}     = sub { exit; };
$SIG{BREAK}   = sub { exit; };
$SIG{TERM}    = sub { exit; };

my $site = 255;
my $root = get_root();
my $org = {'root' => $root, 'site' => $site};

# Constructor called incorrectly should get errors
my $dashboards = IBEX::Dashboards->new();
isa_ok($dashboards, 'IBEX::Dashboards');
ok($dashboards->get_errors(), 'Errors stored from constructor w/o input hashref');

$dashboards = IBEX::Dashboards->new({'root' => 'foo'});
isa_ok($dashboards, 'IBEX::Dashboards');
ok($dashboards->get_errors(), 'Errors stored from constructor w/o valid $ROOT');

$dashboards = IBEX::Dashboards->new({'root' => $root});
isa_ok($dashboards, 'IBEX::Dashboards');
ok($dashboards->get_errors(), 'Errors stored from constructor w/o valid $SITE');

$dashboards = IBEX::Dashboards->new($org);
isa_ok($dashboards, 'IBEX::Dashboards');
ok(!$dashboards->get_errors(), 'No errors stored from valid constructor call');

# Make sure config-related failures are stored in DTFL
my $config_file = $dashboards->get_config_file();
my $config_file_backup = $config_file . '.bak';

my $dtfl_file = $root . '\\inc\\' . $site . '\\dtfl.txt';
my $dtfl_file_backup = $dtfl_file . '.bak';

rename($dtfl_file, $dtfl_file_backup) if (-e $dtfl_file);
ok(!-e $dtfl_file, 'Current DTFL file removed');

rename($config_file, $config_file_backup);
$dashboards = IBEX::Dashboards->new($org);
isa_ok($dashboards, 'IBEX::Dashboards');
ok($dashboards->get_errors(), 'Errors stored when config file is missing');
ok(!-e $dtfl_file, 'No DTFL entry stored when configuration file is missing');

# Test some routines here that should return something even if the config
# file is missing/corrupt. They will be tested again later.
is($dashboards->get_dashboard_height(), IBEX::Dashboards::DEFAULT_DASHBOARD_HEIGHT(), 'Default height used when missing');
is($dashboards->get_dashboard_width(), IBEX::Dashboards::DEFAULT_DASHBOARD_WIDTH(), 'Default width used when missing');
is($dashboards->get_dashboard_max(), IBEX::Dashboards::DEFAULT_MAX_DASHBOARDS(), 'Default max used when missing');
is($dashboards->get_dashboards_per_tab(), IBEX::Dashboards::DEFAULT_DASHBOARDS_PER_TAB(), 'Default dashboards per tab used when missing');
if(lives_ok(sub { $dashboards->get_tab_names() }, 'get_tab_names did not blow up when missing config XML')) {
  my $names = $dashboards->get_tab_names();
  isa_ok($names, ref [], 'Expected return from get_tab_names');
}

open my $config, '<', $config_file_backup;
my @config_lines = <$config>;
close $config;

copy($config_file_backup, $config_file);
open my $config, '>', $config_file;
print $config '<foo><bar></foo>';
close $config;
$dashboards = IBEX::Dashboards->new($org);
isa_ok($dashboards, 'IBEX::Dashboards');
ok($dashboards->get_errors(), 'Errors stored when config file contains invalid XML');

# Write out config XML with 1 values for certain options, and test failover again.
open my $config, '>', $config_file;
foreach(@config_lines) {
  if ($_ =~ /<(?:dashboard_height|dashboard_width|dashboards_per_tab|max_dashboards)>/) {
    s/\d+/1/;
  }
  print $config $_;
}
close $config;
$dashboards = IBEX::Dashboards->new($org);
isa_ok($dashboards, 'IBEX::Dashboards');
ok(!$dashboards->get_errors(), 'No errors stored - valid config re-written');
is($dashboards->get_dashboard_height(), 1, 'Expected height returned from get_dashboard_height');
is($dashboards->get_dashboard_width(), 1, 'Expected width returned from get_dashboard_width');
is($dashboards->get_dashboard_max(), 1, 'Expected max returned from get_dashboard_max');
is($dashboards->get_dashboards_per_tab(), 1, 'Expected dashboards per tab returned from get_dashboards_per_tab');

rename($config_file_backup, $config_file);

ok(-e $dtfl_file, 'DTFL entries stored when configuration XML is invalid');
unlink($dtfl_file);

# Test get_date_range
my @range_specifiers = (map { $_->{'value'} } @{IBEX::Dashboards::DATE_RANGE_OPTIONS()});
push(@range_specifiers, 'FOO'); # Add invalid specifier to the end to check failover

foreach(@range_specifiers) {
  my $ts = IBEX::Time::timestamp();
  my ($from, $thru) = IBEX::Dashboards::get_date_range($_);
  my $expected_from = IBEX::Time::subtract_days($_, $ts);
  if ($_ =~ /^\d+/) {
    cmp_ok(IBEX::Time::diff_seconds($from, $expected_from), '<', 2, 'get_date_range from date matches expected');
  }
  if ($_ eq $range_specifiers[-1]) {
    my ($test_from, $test_thru) = $dashboards->get_date_range(IBEX::Dashboards::DEFAULT_DATE_RANGE());
    cmp_ok(IBEX::Time::diff_seconds($test_from, $from), '<', 2, 'get_date_range from date failed over to default when invalid');
    cmp_ok(IBEX::Time::diff_seconds($test_thru, $thru), '<', 2, 'get_date_range thru date failed over to default when invalid');
  }
}

my $day_range = 7;
my $thru_date = IBEX::Time::subtract_days($day_range);
my $from_date = IBEX::Time::subtract_days($day_range, $thru_date);
my ($from, $thru) = IBEX::Dashboards::get_date_range($day_range, $thru_date);
is($thru, $thru_date, 'Thru date matches when end date is not today');
is($from, $from_date, 'From date matches when end date is not today');

my $dashboards_path = $dashboards->get_dashboards_path();
my $created_path;
unless(-d $dashboards_path) {
  IBEX::Utils::create_directory($dashboards_path);
  $created_path = 1;
}

my @active_dbs = active_dbs($dashboards_path);
my @inactive_dbs = inactive_dbs($dashboards_path);

is(@{$dashboards->get_dashboard_files()}, @active_dbs, 'Got expected number of active dashboards');
is(@{$dashboards->get_dashboard_files(1)}, (@active_dbs + @inactive_dbs), 'Got expected total number of dashboards');

# Check for active dashboards
my $dashboard_file = 'Chief%20Complaint.xml';
my $dashboard_file_backup = $dashboard_file . '.bak';

if (-e $dashboards_path . '\\' . $dashboard_file) {
  rename($dashboards_path . '\\' . $dashboard_file, $dashboards_path . '\\' . $dashboard_file_backup);
}
opendir my $d, $dashboards_path;
foreach (readdir($d)) {
  next unless /\.xml$/;
  rename($dashboards_path . '\\' . $_, $dashboards_path . '\\' . $_ . 'dbak');
}
close $d;


ok(!-e $dashboards_path . '\\' . $dashboard_file, 'Test dashboard file does not exist');
open my $test_db, '>', $dashboards_path . '\\' . $dashboard_file;
while(<DATA>) {
  print $test_db $_;
}
close $test_db;
ok(-s $dashboards_path . '\\' . $dashboard_file, 'Test dashboard file exists');
my @remove_files = ($dashboards_path  . '\\' . $dashboard_file);

$dashboards = IBEX::Dashboards->new($org);
my $current_dashboards = $dashboards->get_dashboard_files();
ok(@{$current_dashboards}, 'Found dashboards in the filesystem');

my @active_dbs = active_dbs($dashboards_path);
my @inactive_dbs = inactive_dbs($dashboards_path);

is(@{$current_dashboards}, @active_dbs, 'Got expected number of active dashboards');
is(@{$dashboards->get_dashboard_files(1)}, (@active_dbs + @inactive_dbs), 'Got expected total number of dashboards');

# Check for copied dashboards
my $copy_file = $dashboard_file;
$copy_file =~ s/\./~002./;
copy($dashboards_path . '\\' . $dashboard_file, $dashboards_path . '\\' . $copy_file);
push(@remove_files, $dashboards_path . '\\' . $copy_file);
$dashboards = IBEX::Dashboards->new($org);
my $copies = $dashboards->get_dashboard_copies;
foreach(keys %{$copies}) {
  delete $copies->{$_}->{'001'};
}
my %copied_dbs = copied_dbs($dashboards_path);
is_deeply($copies, \%copied_dbs, 'Got expected results for dashboard copies');
my $copy_key = $dashboard_file;
$copy_key =~ s/\.xml.*$//;
is($copies->{$copy_key}->{'002'}, 1, 'Found expected copy structure');

# Check for inactive dashboards
copy($dashboards_path . '\\' . $dashboard_file, $dashboards_path . '\\' . $dashboard_file . '.inactive');
my @active_dbs = active_dbs($dashboards_path);
my @inactive_dbs = inactive_dbs($dashboards_path);
$dashboards = IBEX::Dashboards->new($org);
my $current_dashboards = $dashboards->get_dashboard_files(1);
is(@{$current_dashboards}, (@active_dbs + @inactive_dbs), 'Got expected number of active dashboards');
is(@{$dashboards->get_dashboard_files(1)}, (@active_dbs + @inactive_dbs), 'Got expected total number of dashboards');
push(@remove_files, $dashboards_path . '\\' . $dashboard_file . '.inactive');

# Test dashboard config retrieval. TODO: Actually test content of results.
my $config = $dashboards->get_dashboard_config('file_dne');
ok(!keys(%{$config}), 'Got empty config from file that does not exist');

$config = $dashboards->get_dashboard_config($dashboard_file);
ok(keys(%{$config}), 'Got dashboard configuration from file without path');

$config = $dashboards->get_dashboard_config($dashboards_path . '\\' . $dashboard_file, 1);
ok(keys(%{$config}), 'Got dashboard configuration from file with path');

# Test get_tab_config
foreach my $config_option (qw(dashboard_height dashboard_tab_name_prefix dashboard_width dashboards_per_tab max_dashboards)) {
  my $res = $dashboards->get_tab_config($config_option);
  ok(!ref $res, 'Got a scalar result from get_tab_config()');
  like($res, qr/\S/, 'Tab config option has content');
}

# Test get_tab_names, set_tab_names, and save_base_config
copy($config_file, $config_file_backup);
my @tab_names = @{$dashboards->get_tab_names()};
my $tab_name = "Test Tab, Foo!";
my $new_tab = {'site' => $site, 'num' => 1, 'name' => $tab_name};
$dashboards->set_tab_names([$new_tab]);
$dashboards->save_base_config();

$dashboards = IBEX::Dashboards->new($org);
my @new_tab_names = @{$dashboards->get_tab_names()};

is($new_tab_names[0], $tab_name, 'Stored new tab name');
is(@tab_names, @new_tab_names, 'Same number of tab names after tab name change');

$dashboards->set_tab_names([{'site' => $site, 'num' => 1000, 'name' => $tab_name}]);
$dashboards->save_base_config();
$dashboards = IBEX::Dashboards->new($org);
my @tab_names = @{$dashboards->get_tab_names()};
is(@tab_names, @new_tab_names, 'Same number of tab names after tab name change');

my $i = 0;
foreach(@tab_names) {
  is($tab_names[$i], $new_tab_names[$i], 'Same tab name remains after attempt to save out-of-range tab name');
  $tab_names[$i] = {'site' => $site, 'num' => ($i + 1), 'name' => $_};
  $i++;
}
$dashboards->set_tab_names(\@tab_names);
$tab_names[0]->{'name'} .= ' - New';
my $res = $dashboards->set_tab_names(\@tab_names);
is($res, 1, 'Got expected return from attempt to save tab names when name really changes');

$tab_names[0]->{'name'} = lc($tab_names[0]->{'name'});
my $res = $dashboards->set_tab_names(\@tab_names);
is($res, 1, 'Got expected return from attempt to save tab names when only name case changes');

$res = $dashboards->set_tab_names(\@tab_names);
ok(!$res, 'Got expected return from attempt to save unchanged tab names');

$dashboards->{IBEX::Dashboards::CONFIG_KEY()} = 'a';
ok(!$dashboards->save_base_config(), 'Expected result from errors encountered during XML save');
like(($dashboards->get_errors())[-1], qr/\S/, 'Error message stored');

unlink($config_file);
rename($config_file_backup, $config_file);

sub active_dbs {
  my (@ret, $d);
  opendir($d, shift);
  foreach (readdir($d)) {
    push(@ret, $_) if /\.xml$/;
  }
  close $d;

  return @ret;
}

sub cleanup {
  opendir my $d, $dashboards_path;
  foreach (readdir($d)) {
    next unless /\.xmldbak$/;
    my $new_file = $_;
    $new_file =~ s/dbak$//;
    rename($dashboards_path . '\\' . $_, $dashboards_path . '\\' . $new_file);
  }
  close $d;
  rename($config_file_backup, $config_file) if (-e $config_file_backup);
  rename($dtfl_file_backup, $dtfl_file) if (-e $dtfl_file_backup);
  foreach(@remove_files) {
    ok(unlink($_), "$_ removed");
  }
  rename($dashboards_path . '\\' . $dashboard_file_backup, $dashboards_path . '\\' . $dashboard_file) if (-e $dashboards_path . '\\' . $dashboard_file_backup);
  rmdir($dashboards_path) if ($created_path);
};

sub copied_dbs {
  my (%ret, $d);
  opendir($d, shift);
  foreach (readdir($d)) {
    if (/(.+)~(\d+)\.xml(?:\.inactive)?$/) {
      $ret{$1}->{$2} = 1;
    }
  }
  close $d;

  return %ret;
}

sub inactive_dbs {
  my (@ret, $d);
  opendir($d, shift);
  foreach (readdir($d)) {
    push(@ret, $_) if /\.xml\.inactive$/;
  }
  close $d;

  return @ret;
}

__DATA__
<dashboard>
  <sql>select complaint AS [Chief Complaint], count(complaint) as [Total with Complaint] from hst where site=1  and ibex BETWEEN ? AND ?  group by complaint</sql>
  <autoscale>1</autoscale>
  <basefontcolor>000000</basefontcolor>
  <basefontsize>8</basefontsize>
  <bgalpha>50</bgalpha>
  <bgcolor>FF0000</bgcolor>
  <canvasbgcolor>FFFFFF</canvasbgcolor>
  <caption>Chief Complaint</caption>
  <charttype>bar</charttype>
  <columns>
    <column display="Chief Complaint" value="Chief Complaint" />
    <column display="Total with Complaint" value="Total with Complaint" />
  </columns>
  <date_range>390</date_range>
  <defaultanimation>1</defaultanimation>
  <dispo_type_filter></dispo_type_filter>
  <origh>300</origh>
  <origw>400</origw>
  <showdatavalues>0</showdatavalues>
  <status>A</status>
  <subcaption></subcaption>
  <tab>4</tab>
  <xaxisname>Chief Complaint</xaxisname>
  <yaxisname>Total with Complaint</yaxisname>
</dashboard>
