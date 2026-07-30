# Automated tests for the new chart/EMR library

use strict;
use Test::Exception;
use Test::More 'no_plan';
use TestMethods;

END{ cleanup(); }
$SIG{INT} = sub { exit; };
$SIG{BREAK} = sub { exit; };
$SIG{TERM} = sub { exit; };

use_ok('IBEX::DB');
use_ok('IBEX::EMR');
use_ok('IBEX::EMR::Line');
use_ok('IBEX::EMR::Line::DataSegment');
use_ok('IBEX::Utils');
use_ok('Data::Dumper');
require_ok('lib34.ibx');

my $db        = IBEX::DB->allocate();
my $site      = 1;
my $timestamp = IBEX::Time::timestamp();
our %inserts;

# Get org table information and patient information
my $ORG = $db->select_row('SELECT * FROM org WHERE site=?', $site);
unless (ok($ORG->{'site'}, 'Found org table information')) {
  diag("Could not retrieve org table information for site $site.  Cannot continue.");
  exit;
}

my $PAT;
my $SQL = 'SELECT * FROM pat WHERE site=? AND ibex BETWEEN ? AND ? ORDER BY ibex DESC';
while (my $res = $db->select_rows($SQL, $site, $ORG->{'firstnct'}, $timestamp)) {
  my $emr = IBEX::EMR->new($site, $res->{'ibex'});
  my $chart_file = $emr->{'emr_file'};
  if (-e $chart_file) {
    $PAT = $res;
    $db->finish();
    last;
  }
}
unless (ok($PAT->{'ibex'}, 'Found pat table information')) {
  diag("Could not retrieve pat table information for a usable patient in site $site.  Cannot continue.");
  exit;
}

diag("Using patient $PAT->{'ibex'}");

ok(IBEX::EMR::_is_invalid_site(583),  'Three-digit, more-than-255 site is bad');
ok(IBEX::EMR::_is_invalid_site(1583), 'Four-digit, more-than-255 site is bad');
ok(!IBEX::EMR::_is_invalid_site(21),  'Valid site is good');

ok(IBEX::EMR::_is_invalid_db(583), 'Non-IBEX::DB db handle is bad');
use DBI;
ok(IBEX::EMR::_is_invalid_db(DBI->connect('dbi:ODBC:ibex')), 'DBI db handle is bad');
ok(!IBEX::EMR::_is_invalid_db($db),                          'IBEX::DB db handle is good');

# Test constructor
my $failed_ref = undef;
my $EMR        = IBEX::EMR->new('a');
ok(ref($EMR) eq $failed_ref, 'Constructor failed with incorrect parameters');
ok(IBEX::EMR::get_last_error() =~ /\S/, "Package errors set");

$EMR = IBEX::EMR->new('a', 'b');
ok(ref($EMR) eq $failed_ref, 'Constructor failed with incorrect parameters');

$EMR = IBEX::EMR->new('a', 'b', 'c');
ok(ref($EMR) eq $failed_ref, 'Constructor failed with incorrect parameters');

$EMR = IBEX::EMR->new($PAT->{'ibex'});
ok(ref($EMR) eq $failed_ref, 'Constructor failed without site number parameter');

$EMR = IBEX::EMR->new($PAT->{'ibex'}, $PAT->{'site'}, {'idb' => $db});
ok(ref($EMR) eq $failed_ref, 'Constructor failed with reversed site and ibex number parameters');
ok(IBEX::EMR::get_last_error() =~ /\S/, 'Package errors set');

$EMR = IBEX::EMR->new($PAT->{'site'} * 1000, $PAT->{'ibex'}, {'idb' => $db});
ok(ref($EMR) eq $failed_ref, 'Constructor failed with site number that way too high');
ok(IBEX::EMR::get_last_error() =~ /\S/, 'Package errors set');

$EMR = IBEX::EMR->new($PAT->{'site'} + 300, $PAT->{'ibex'}, {'idb' => $db});
ok(ref($EMR) eq $failed_ref, 'Constructor failed with site number that is three digits and more than 255');
ok(IBEX::EMR::get_last_error() =~ /\S/, 'Package errors set');

$EMR = IBEX::EMR->new($PAT->{'site'}, substr($PAT->{'ibex'}, 0, 12), {'idb' => $db});
ok(ref($EMR) eq $failed_ref, 'Constructor failed with ibex number that is not a full 14 digits');

$EMR = IBEX::EMR->new($PAT->{'site'}, $PAT->{'ibex'}, {'idb' => $PAT->{'site'}});
is(IBEX::EMR::get_last_error(), IBEX::EMR::INVALID_DB_OBJ(), 'Constructor failed with invalid idb');

$EMR = IBEX::EMR->new($PAT->{'site'}, $PAT->{'ibex'}, 'a');
ok(ref($EMR) eq $failed_ref, 'Constructor failed with incorrect database handle parameter');

# Should not be able to lock chart - it doesn't exist.
my $test_ibex = $PAT->{'ibex'} + 1;
$EMR = IBEX::EMR->new($PAT->{'site'}, $test_ibex, {'idb' => $db});
ok(IBEX::EMR::get_last_error() =~ /\S/, 'Package errors set');

$EMR = IBEX::EMR->new($PAT->{'site'}, $PAT->{'ibex'}, {'idb' => $db});
isa_ok($EMR, 'IBEX::EMR', 'Return with correct ibex number and site number');
my $raw_lines = $EMR->get_raw_lines();
is(ref $raw_lines, ref [], 'get_raw_lines returns array ref when keep_raw_lines not specified');
ok(!@{$raw_lines}, 'get_raw_lines returns empty array ref when keep_raw_lines not specified');

$EMR = IBEX::EMR->new($PAT->{'site'}, $PAT->{'ibex'}, {'idb' => $db, 'keep_raw_lines' => 1});
isa_ok($EMR, 'IBEX::EMR', 'Return with correct ibex number and site number');

$raw_lines = $EMR->get_raw_lines();
is(ref $raw_lines, ref [], 'get_raw_lines returns array ref when keep_raw_lines is specified');
ok(@{$raw_lines}, 'get_raw_lines returns a populated array ref');

ok($EMR->{'site'} eq $PAT->{'site'}, 'Site number attribute was set correctly');
ok($EMR->{'ibex'} eq $PAT->{'ibex'}, 'Ibex number attribute was set correctly');

my @file_lines;
my $expected_file = IBEX::EMR->new($PAT->{'site'}, $PAT->{'ibex'})->{'emr_file'};
if (can_ok($EMR, 'get_emr_file')) {
  
  my $got_file = $EMR->get_emr_file();
  is($got_file, $expected_file, 'EMR file path was set correctly');
  ok(-e $got_file, 'EMR path points to an existing file');
  ok(-s $got_file, 'EMR has content');
  
  open my $f, '<', $got_file;
  @file_lines = <$f>;
  close($f);
  
  @file_lines = @{$EMR->{'emr_lines'}};
}

$EMR->reset_phrase_count('test');
ok($EMR->{'last_phrase'} eq 'test', 'Last phrase is set properly.');
$EMR->{'phrase_count'}++;
add_data('idx');
my $spl = $db->select_row(
  'SELECT TOP 1 len(name) AS l FROM idx WHERE site=? AND type=? AND status=? ORDER BY l', $ORG->{'nctcs'}, 'AV', 'A'
)->{'l'};

$EMR->setup_repeating_phrases($ORG->{'nctcs'});
ok($EMR->{'shortest_phrase_length'} eq $spl, 'Shortest phrase length is properly set');
ok(!$EMR->{'last_phrase'},  'Last phrase is cleared properly.');
ok(!$EMR->{'phrase_count'}, 'Phrase count is cleared properly.');

# Just pull 10 repeating phrases
my @drop_phrases = map { $_->{'name'} } grep { $_->{'type'} eq 'AV' } @{$inserts{'idx'}};
foreach my $phrase (@drop_phrases) {
  ok((grep { $phrase } @{$EMR->{'drop_phrases'}->{substr($phrase, 0, $spl)}}), "Added the phrase '$phrase' to repeating phrases to drop");
}

my @random_phrases = ('34ergdsfgewrt', 'sadffdgdsfgsdfgadsfasdgh', 'fdasfasdf sdfasdf sadfsd');
foreach my $drop_phrase (@drop_phrases) {
  my $full_string = '';
  foreach my $extra (@random_phrases) {
    my $phrase = $drop_phrase . ' ' . $extra;
    if (  !$EMR->{'last_phrase'}
        || $EMR->{'last_phrase'} eq $drop_phrase
    ) {
      ok(!$EMR->remove_repeating_phrases($phrase), 'Match found, keep going.');
    } else {
      ok($EMR->remove_repeating_phrases($phrase), 'New match found, return true.');
    }
    $full_string .= $phrase . ', ';
  }
  ok($full_string !~ /, \Q$drop_phrase /, 'Repeated phrase only appears once');
}

# Test adding new lines to the object
$EMR->{'emr_lines'} = [];
my @new_lines = ({'a', 'b'}, {'c', 'd'}, {'e', 'f'});
$EMR->add_new_lines(@new_lines);
my $c;
foreach (@{$EMR->get_emr_lines()}) {
  is_deeply($_, $new_lines[$c], 'Properly added new line');
  $c++;
}

##we'll just use the hash keys as values to make it easy to test
my $name_markup;
foreach (qw(chart_writer javascript cbd risk clinical_id)) {
  $name_markup .= '^' . $_;
  is(IBEX::EMR::parse_data_markup($name_markup)->{$_}, $_, "Chart data name markup is properly processed for $_");
}
my $name_value_markup = $name_markup . '=';
foreach (qw(value cbd2 abnormal clinical_id2)) {
  $name_value_markup .= $_ . '^';
  my $hash_key = $_;
  $hash_key =~ s/\d$//;    ##get rid of the ending digit so we can verify the value entry beats the name entry (cbd and clinical_id)
  is(IBEX::EMR::parse_data_markup($name_value_markup)->{$hash_key}, $_, "Chart data value markup is properly processed for $hash_key");
}

is_deeply($EMR->parse_data_markup($name_value_markup), IBEX::EMR::parse_data_markup($name_value_markup), 'OO works the same as non-OO for parse_data_markup');

# Test reloading the file
$EMR->{'emr_lines'} = [];
ok(!@{$EMR->get_emr_lines()}, 'Removed EMR lines from object');
$EMR->reload_emr();
ok(@{$EMR->get_emr_lines()}, 'Reloaded EMR lines');

# Test loading user names
my @bad_user_nums = ('a', '5a', '--', ' ');
my %start_names;
if (%{$EMR->{'users'}}) {
  $EMR->load_user_names();
  %start_names = %{$EMR->{'user_names'}};
  my $users = $EMR->{'user_names'};
  
  foreach my $usernum (keys(%{$EMR->{'user_names'}})) {
    ok($users->{$usernum} eq $EMR->{'user_names'}->{$usernum}, 'Properly loaded existing user name read from EMR');
  }
}

my %good_user_nums;
while (my $res = $db->select_rows('SELECT top 20 num,last,first FROM drs')) {
  $good_user_nums{$res->{'num'}} = "$res->{'last'}, $res->{'first'}";
}
$EMR->{'user_names'} = {};
$EMR->load_user_names(@bad_user_nums);
my %new_names = %{$EMR->{'user_names'}};
ok(keys(%start_names) == keys(%new_names), 'Did not load user names when no numbers were provided');
$EMR->load_user_names(keys(%good_user_nums));
%new_names = %{$EMR->{'user_names'}};
ok(%new_names, 'Loaded some user names when good numbers were provided');

foreach my $k (keys(%good_user_nums)) {
  is($good_user_nums{$k}, $new_names{$k}, 'Properly loaded new user name read from database');
}

# Start line testing
my @initial_lines;
if (@file_lines) {
  my $lines = $EMR->get_emr_lines();
  @initial_lines = @{$lines};
  
  ok(@initial_lines, 'Got EMR lines');
}

# Test line writing of various types
open my $chart, '<', $EMR->{'emr_file'};
my @chart_lines = <$chart>;
close $chart;

# First an invalid file... Check for error.
my $emr_file = delete $EMR->{'emr_file'};
$EMR->{'emr_file'} = 'A:\\bad_file';
ok(!$EMR->write_lines('Test'), 'write_lines() failure for EMR file that cannot be accessed');
$EMR->{'emr_file'} = $emr_file;

my $test_scalar_line  = IBEX::Time::timestamp() . ':1:TRIAGE|PATIENT|^sNAME:=EMR TEST';
my %line_info = (
  'sys_time'  => IBEX::Time::timestamp(),
  'user'      => 1,
  'losecs'    => 50,
  'user_time' => substr(IBEX::Time::subtract_days(3), 0, 8) . '115959',
  'nct'       => 12,
  'section'   => 'HPI FOO',
  'part'      => 'BAR',
  'data'      => '^dInput=No&A=B',
);
my %hashref_info = %line_info;
my $test_hashref_line = \%hashref_info;

$line_info{'section'} = 'Another section';
$line_info{'user'} = 12;
my $test_obj_line_1 = IBEX::EMR::Line->new(\%line_info);

my %line2_info = %line_info;
my $test_obj_line_2 = IBEX::EMR::Line->new(\%line2_info);
$test_obj_line_2->data({'type' => IBEX::EMR::Line::DataSegment::TYPE_TEXT(), 'chart_writer' => 'Foo', 'value' => 'A&B'});

my $start_size = -s $EMR->{'emr_file'};
ok($EMR->write_lines($test_scalar_line), 'write_lines() success for scalar');
my $new_size = -s $EMR->{'emr_file'};
cmp_ok($new_size, '>', $start_size, 'New content written to chart file by write_lines() for scalar');
is(last_chart_line(), $test_scalar_line, 'Expected line written to chart file by write_lines() for scalar');

ok($EMR->write_lines($test_hashref_line), 'write_lines() success for hashref');
my $current_size = -s $EMR->{'emr_file'};
cmp_ok($current_size, '>', $new_size, 'New content written to chart file by write_lines() for hashref');
is(last_chart_line(), $EMR->change_to_emr_line($test_hashref_line), 'Expected line written to chart file by write_lines() for hashref');

ok($EMR->write_lines($test_obj_line_1), 'write_lines() success for IBEX::EMR::Line object');
my $new_size = -s $EMR->{'emr_file'};
cmp_ok($new_size, '>', $current_size, 'New content written to chart file by write_lines() for IBEX::EMR::Line object');
is(last_chart_line(), $test_obj_line_1->get_text(), 'Expected line written to chart file by write_lines() for IBEX::EMR::Line object');

ok($EMR->write_lines($test_obj_line_2), 'write_lines() success for IBEX::EMR::Line object with object data segment');
my $current_size = -s $EMR->{'emr_file'};
cmp_ok($current_size, '>', $new_size, 'New content written to chart file by write_lines() for IBEX::EMR::Line object with object data segment');
is(last_chart_line(), $test_obj_line_2->get_text(), 'Expected line written to chart file by write_lines() for IBEX::EMR::Line object with object data segment');

ok($EMR->write_lines(200, '  ', ''), 'write_lines() success for numeric entry');
my $new_size = -s $EMR->{'emr_file'};
cmp_ok($new_size, '>', $current_size, 'New content written to chart file by write_lines() for numeric entry');
like(last_chart_line(), qr/^\d{14}:\d+:.*-1\|+200$/, 'Inactivation entry written by write_lines() for numeric entry, no empty lines written');

# Test inactivate()
my @inactives = (300, '', ' ', 'A', 301);
ok($EMR->inactive(@inactives), 'inactive() success');
like(last_chart_line(), qr/^\d{14}:\d+:.*-1\|+301$/, 'Inactivation entry written by inactive() for numeric entries only');

open my $chart, '>', $EMR->{'emr_file'};
print $chart @chart_lines, "\n";
close $chart;

# Test is_nct_present.  The test that follows the get_nct_nums test below
# tests the inverse of this logic (making sure that EMR did not manage to
# store nct nums that are not actually present in the chart.)
my %checked;
foreach (@initial_lines) {
  next unless ($_->{'nct'} && !$checked{$_->{'nct'}}++);
  ok($EMR->is_nct_present($_->{'nct'}), 'is_nct_present returned true for ' . $_->{'nct'});
}

# Test NCT num retrieval
my @nums = $EMR->get_nct_nums();
ok(@nums, 'Got NCT nums');
my %known_nums = map { $_->{'nct'} => 1 } grep { $_->{'nct'} > 0 } @initial_lines;
foreach my $n (keys(%known_nums)) {
  unless (ok((grep { $_ == $n } @nums), "Found number $n")) {
    diag("Could not find $n in 'nct' values returned from EMR");
  }
}
foreach my $n (@nums) {
  next if ($n == 209 || $n == 216 || $n == 15);
  unless (ok($known_nums{$n}, "Found number $n")) {
    diag("Could not find $n in 'nct' values from lines");
  }
}

# Test sorting and indexing
my (%NCTs, $prev_time, $test_counter);
$EMR->sort_emr_lines(IBEX::EMR::USER_TIME());
$test_counter = -1;
is($EMR->get_current_index(), $test_counter, "emr_index starts at $test_counter");
while (my $line = $EMR->read_emr_lines()) {
  my $cur_time = $line->{'user_time'};
  unless ($line->{'nct'} == -1 || $line->{'status'} eq IBEX::EMR::INACTIVE()) {    ##don't keep track of the inactive
    $NCTs{$line->{'nct'}}++;
    if ($prev_time && $cur_time) {
      cmp_ok($cur_time, '>=', $prev_time, 'EMR lines sorted by user time appear correct');
    } else {
      ok((($EMR->get_current_index() - @initial_lines) <= 3), 'EMR lines sorted by user time appear correct');
    }
  }
  $test_counter++;
  ok($EMR->get_current_index() == $test_counter, 'Current index appears to be incrementing properly');
  next if $line->{'nct'} == 210;
  $prev_time = $cur_time;
}

# Make sure reset works properly
$EMR->reset_index();
is($EMR->get_current_index(), -1, 'Current index was properly reset');

# Test another form of sorting
$EMR->sort_emr_lines(IBEX::EMR::SYS_TIME());
$prev_time = undef;
while (my $line = $EMR->read_emr_lines()) {
  my $cur_time = $line->{'sys_time'};
  next if $line->{'nct'} == 210;
  if ($prev_time && $cur_time) {
    cmp_ok($cur_time, '>=', $prev_time, 'EMR lines sorted by system time appear correct');
  } else {
    ok((($EMR->get_current_index() - @initial_lines) <= 3), 'EMR lines sorted by system time appear correct');
  }
  $prev_time = $cur_time;
}
$EMR->reset_index();

# Make sure read active only returns active lines
while (my $line = $EMR->read_active_emr_lines()) {
  ok($line->{'status'} ne 'I', 'Active status read did not return an inactive status line');
}
$EMR->reset_index();

# Make sure we can grab lines by NCT, and that we only get those NCTs back
foreach my $nct (keys(%NCTs)) {
  my @bad_lines = (grep { $_->{'nct'} ne $nct } @{$EMR->get_emr_lines(0, $nct)});
  ok(!@bad_lines, "Retrieved correct line based on NCT $nct");
  
  @bad_lines = (grep { $_->{'nct'} ne $nct || $_->{'status'} eq 'I' } @{$EMR->get_active_emr_lines($nct)});
  ok(!@bad_lines, "Retrieved correct active line based on NCT $nct");
}

my @some_keys      = (keys(%NCTs))[0 .. int(%NCTs / 2)];
my @some_more_keys = (keys(%NCTs))[int(%NCTs / 2) .. %NCTs - 1];

my @nct_lines = @{$EMR->get_emr_lines(0, @some_keys)};
my %seen;
foreach my $line (@nct_lines) {
  ok((grep { $line->{'nct'} } @some_keys), 'Retrieved correct line based on smaller list of NCTs');
  $seen{$line->{'nct'}}++;
}
foreach (@some_keys) {
  ok($seen{$_}, "Found expected line(s) for NCT $_");
}

@nct_lines = @{$EMR->get_active_emr_lines(@some_more_keys)};
%seen = ();
foreach my $line (@nct_lines) {
  ok($line->{'status'} ne 'I', 'Line is not inactive');
  ok((grep { $line->{'nct'} } @some_keys), 'Retrieved correct line based on other smaller list of NCTs');
  $seen{$line->{'nct'}}++;
}
foreach (@some_more_keys) {
  ok($seen{$_}, "Found expected line(s) for NCT $_ for patient $PAT->{'ibex'}");
}

# Same tests as above, but using the iterator
foreach my $nct (keys(%NCTs)) {
  while (my $line = $EMR->read_emr_lines(0, $nct)) {
    ok($line->{'nct'} eq $nct, "Retrieved correct line based on NCT $nct in while loop");
  }
  $EMR->reset_index();
  while (my $line = $EMR->read_active_emr_lines($nct)) {
    ok($line->{'nct'} eq $nct && $line->{'status'} ne 'I', "Retrieved correct active line based on NCT $nct in while loop");
  }
  $EMR->reset_index();
}
$EMR->reset_index();

while (my $line = $EMR->read_emr_lines(0, @some_keys)) {
  ok((grep { $line->{'nct'} } @some_keys), 'Retrieved correct line based on NCT list in while loop');
}
$EMR->reset_index();
while (my $line = $EMR->read_active_emr_lines(@some_keys)) {
  ok((grep { $line->{'nct'} } @some_keys) && $line->{'status'} ne 'I', 'Retrieved correct active line based on NCT list in while loop');
}
$EMR->reset_index();

# Test filtering.
$EMR->reload_emr();
my @current_users = $EMR->get_users();
my @current_ncts  = $EMR->get_nct_nums();

test_filter($EMR, \@current_users, 'apply_filter_users',        'user');
test_filter($EMR, \@current_ncts,  'apply_filter_nct_sections', 'nct');

foreach my $k (keys %{IBEX::EMR::NCT_DISPLAY}) {
  $EMR->apply_filter_nct_display($k);
  $EMR->reload_emr();
}

# Test get_nct_value and load_nct
my @default_columns = qw(num doctype forcechronoprt forceparagraphprt);
my @extra_columns   = qw(
  site dseq fname status gender age lvl macro readonly
  pseq aseq nseq sseq iseq rwx fseq dview nview sview aview
  p2seq p3seq triageview lvlpts nextnum nopart i2seq
  chartview clin lvlptsskip p4seq p5seq p6seq p7seq p8seq i3seq i4seq lynxnote
  custom
 );
$EMR->load_nct($site);

##I'm going to cheat and access the nct hash directly to properly compare
my $orig_nct = $EMR->{'nct'};
$EMR->set_nct([values %{$orig_nct}]);
is_deeply($orig_nct, $EMR->{'nct'}, 'set_nct updated the nct to be the same as load_nct');

# Why am I doing this?  Because of the way load_nct works.  I need to get the
# results in the same order as load_nct, but I am only checking against the
# values in the very last row retrieved.  And modifying the ordering within the
# SQL does not seem to work properly.  :super duper sad face:  The behavior of
# these calls lead me to believe that Gerg has possibly made a huge oversight
# in his design of these methods.
$SQL = 'SELECT * FROM nct WHERE site=?';
my %nct_result;
while (my $res = $db->select_rows($SQL, $site)) {
  $nct_result{$res->{'num'}} = $res unless ($nct_result{$res->{'num'}});
}
foreach my $val (keys %nct_result) {
  foreach (@default_columns) {
    ok(exists($EMR->{'nct'}->{$val}->{$_}), $_ . ' was selected by load_nct');
    is($EMR->get_nct_value($val, $_), $nct_result{$val}->{$_}, $_ . ' has the correct value returned from get_nct()');
  }
}
$EMR->{'nct'} = ();
my @col_list = @extra_columns;
$EMR->load_nct($site, @col_list);

my $backtrack;
foreach my $val (keys %nct_result) {
  foreach (@col_list) {
    unless (ok(exists($EMR->{'nct'}->{$val}->{$_}), $_ . ' was selected by load_nct when loading extra columns ' . join(',', @col_list))) {
      $backtrack = 1;
      last;
    }
    is($EMR->get_nct_value($val, $_), $nct_result{$val}->{$_}, $_ . ' has the correct value returned from get_nct()');
  }
}
$EMR->{'nct'} = ();
if ($backtrack) {
  foreach (0 .. $#extra_columns) {
    my @col_list = @extra_columns[0 .. $_];
    $EMR->load_nct($site, @col_list);
    foreach my $val (keys %nct_result) {
      foreach (@col_list) {
        ok(exists($EMR->{'nct'}->{$val}->{$_}), $_ . ' was selected by load_nct when loading extra columns ' . join(',', @col_list));
        is($EMR->get_nct_value($val, $_), $nct_result{$val}->{$_}, $_ . ' has the correct value returned from get_nct()');
      }
    }
    $EMR->{'nct'} = ();
  }
}

# Make sure conversion from hash ref line to chart line works properly
my ($position, %users);
foreach (@initial_lines) {
  $users{$_->{'user'}}++;
  $users{$_->{'inactive_user'}}++;
  
  my $new_line = IBEX::EMR::change_to_emr_line($_);
  chomp(my $expected_line = $file_lines[$position]);
  
  compare_lines($expected_line, $new_line, 'Data structure -> Chart line worked properly');
  
  $position++;
}

# Make sure we got the correct list of users
my @emr_user_list = sort { $a <=> $b } $EMR->get_users();
my @user_list = sort { $a <=> $b } grep { /^\d+$/ } keys(%users);
is_deeply(\@emr_user_list, \@user_list);

# Make sure the get_users routine does not return non-digit entries.
$EMR->{'users'}->{'abc'} = 1;
$EMR->{'users'}->{''}    = 1;
$EMR->{'users'}->{'  1'} = 1;
@emr_user_list = sort { $a <=> $b } $EMR->get_users();
is_deeply(\@emr_user_list, \@user_list);

# TODO: After testing with existing patient data, create a new chart file using
# provided data and test EMR data structure

# Check conversion from chart lines to EMR structure
my @provided_lines = <DATA>;
foreach my $line (@provided_lines) {
  chomp $line;
  my @DATS = split(/\|/, $line);
  my @SUBS = split(/:/,  $DATS[0]);
  $SUBS[12] ||= $SUBS[0];
  
  my $emr_line = IBEX::EMR::emr_line($line);
  
  is($emr_line->{'header'},        $DATS[0],  'Header attribute created properly');
  is($emr_line->{'nct'},           $DATS[1],  'NCT attribute created properly');
  is($emr_line->{'section'},       $DATS[2],  'Section attribute created properly');
  is($emr_line->{'part'},          $DATS[3],  'Part attribute created properly');
  is($emr_line->{'data'},          $DATS[4],  'Data attribute created properly');
  is($emr_line->{'sys_time'},      $SUBS[0],  'System time attribute created properly');
  is($emr_line->{'user'},          $SUBS[1],  'User attribute created properly');
  is($emr_line->{'losecs'},        $SUBS[2],  'Losecs attribute created properly');
  is($emr_line->{'level'},         $SUBS[3],  'Level attribute created properly');
  is($emr_line->{'status'},        $SUBS[4],  'Status attribute created properly');
  is($emr_line->{'doc_id'},        $SUBS[5],  'Doc ID attribute created properly');
  is($emr_line->{'no_link'},       $SUBS[6],  'No link attribute created properly');
  is($emr_line->{'inactive_time'}, $SUBS[7],  'Inactive time attribute created properly');
  is($emr_line->{'inactive_user'}, $SUBS[8],  'Inactive user attribute created properly');
  is($emr_line->{'table_xref'},    $SUBS[9],  'Table xref attribute created properly');
  is($emr_line->{'audio'},         $SUBS[10], 'Audio attribute created properly');
  is($emr_line->{'chart_xref'},    $SUBS[11], 'Chart xref attribute created properly');
  is($emr_line->{'user_time'},     $SUBS[12], 'User time attribute created properly');
  
  my $new_line = IBEX::EMR::change_to_emr_line($emr_line);
  compare_lines($line, $new_line, 'Chart line -> Data structure -> Chart line worked properly');
  
  $new_line = $EMR->change_to_emr_line($emr_line);
  compare_lines($line, $new_line, 'Chart line -> Data structure -> Chart line worked properly when called as an object method');
}

# make chart file from attached DATA
my $pat = '20080430061028';
my $pat_nct =
  IBEX::Utils::get_root() . $IBEX::DIR . 'inc' . $IBEX::DIR . '1' . $IBEX::DIR . 'nct' . $IBEX::DIR . '2008' . $IBEX::DIR . '04' . $IBEX::DIR . $pat . '.txt';

# check if file exists
if (-e $pat_nct) {
  
  # probably don't need to do anything as no one (?) has this file
} else {
  open my $nct, '>', $pat_nct;
  foreach my $line (@provided_lines) {
    print $nct $line, "\n";
  }
  close $nct;
}

my ($pend_line, $proc_line);
my $emr = IBEX::EMR->new(1, $pat, {'idb' => $db});
foreach my $emr_line (@{$emr->{'emr_lines'}}) {
  if ($emr_line->{'nct'} == 6 and $emr_line->{'losecs'} == 2271270) {
    if ($emr_line->{'data'} =~ /SIGNATURE PENDING/) {
      $pend_line = $emr_line;
    } else {
      $proc_line = $emr_line;
    }
  }
}

# check if proper timestamp is used
is($proc_line->{'user_time'}, $pend_line->{'sys_time'}, 'Timestamp is the time that the digital signature was requested');

unlink($pat_nct) if (-e $pat_nct);

# Test setting IDB handle...  Going to break object-oriented methodologies here.
# Thanks, Gerg.
my $start_db = $EMR->{'idb'};
$EMR->set_idb_handle('a');
ok($start_db eq $EMR->{'idb'}, 'Setting IDB handle to an invalid handle accomplished nothing');
ok(@{$EMR->get_errors()}, 'Object errors set');

my $new_db = IBEX::DB->create();
$EMR->set_idb_handle($new_db);
ok($start_db ne $EMR->{'idb'}, 'Setting IDB handle to a new, valid handle worked');

$EMR = IBEX::EMR->new($site, $timestamp, {'for_writing' => 1});
ok(!$EMR->{'idb'}, 'Started without a DB handle');
$EMR->set_idb_handle($new_db);
isa_ok($EMR->{'idb'}, ref $new_db, 'Setting IDB handle to a new, valid handle seems to have worked');

my $res = $EMR->{'idb'}->select_row('SELECT top 1 ibex FROM pat WHERE site=?', $site);
ok($res->{'ibex'} =~ /\S/, 'New IDB handle seems to work properly');

# Time to start testing 'magic' sections
open my $nct, '>', $pat_nct;
foreach my $line (@provided_lines) {
  print $nct $line, "\n";
}
close $nct;

my $alg_patient;
while (my $res = $db->select_rows('SELECT ibex FROM alg WHERE site=? ORDER BY ibex DESC', 1)) {
  my $chart_file = IBEX::EMR->new(1, $res->{'ibex'})->{'emr_file'};
  if (-e $chart_file) {
    $alg_patient = $res->{'ibex'};
    $db->finish();
    last;
  }
}
my $EMR_with_db = IBEX::EMR->new(1, $alg_patient, {'idb' => $db});
my $EMR_without_db = IBEX::EMR->new($PAT->{'site'}, $PAT->{'ibex'});

my @start_lines       = @{$EMR_with_db->get_active_emr_lines()};
my $current_last_line = $start_lines[-1];

# Check allergies magic section
$EMR_with_db->add_magic_allergy($PAT->{'medrec'});
my $new_last_line = (@{$EMR_with_db->get_active_emr_lines()})[-1];

isnt($current_last_line, $new_last_line, 'Added magic section for ' . IBEX::EMR::NCT_KNOWN_ALLERGY());
ok($new_last_line->{'nct'} == IBEX::EMR::NCT_KNOWN_ALLERGY(), 'New magic section has correct NCT number');
check_keys($new_last_line, 'nct', 'section', 'data', 'empty_label');

# Check orders magic section
my $orderssection = '_CNELQDHXR';
my $visitsvc = '11046';
my $mdvisitsvc = '19187';
my $org = {
  'orderssection' => $orderssection,
  'visitsvc'      => $visitsvc,
  'mdvisitsvc'    => $mdvisitsvc,
};

my $visitlevels = join ',', grep { $_ } ($org->{'visitsvc'}, $org->{'mdvisitsvc'});
my $svctype     = "AND svctype not in ($visitlevels)" if $visitlevels;

add_data('trx');
add_data('ord_queries');

# Check output from orders magic section
%users = ();
my @users = $EMR_with_db->get_users();
ok(@users, 'Users were stored for magic orders section');
$SQL = "SELECT last + ', ' + first as name,num FROM drs WHERE num in (" . join(',', @users) . ")";
while (my $res = $db->select_rows($SQL)) {
  $users{$res->{'num'}} = $res;
}
my $user_keys = [keys(%users)];

$EMR_with_db = IBEX::EMR->new(1, $pat, {'idb' => $db});

@start_lines       = @{$EMR_with_db->get_active_emr_lines()};
$current_last_line = $start_lines[-1];
$EMR_with_db->add_magic_orders($org);
$EMR_with_db->get_magic_orders_output($org->{'orderssection'}, \%users);
$new_last_line = (@{$EMR_with_db->get_active_emr_lines()})[-1];

isnt($current_last_line, $new_last_line, 'Added magic section for ' . IBEX::EMR::NCT_ORDERS());
ok($new_last_line->{'nct'} == IBEX::EMR::NCT_ORDERS(), 'New magic section has correct NCT number');

check_keys($new_last_line, 'nct', 'section', 'empty_label', 'sys_time', 'part', 'user_time', 'status', 'data', 'user', 'other_users');

my $user_regex = '(?:' . join('|', map { quotemeta($_->{'name'}) } values(%users)) . ')';
$user_regex = qr/$user_regex/;

$EMR_with_db->get_magic_orders_output($org->{'orderssection'}, \%users, {'users_to_display' => $user_keys, 'use_line_feed' => 1});
my $lf_output = IBEX::EMR::change_to_emr_line((@{$EMR_with_db->get_active_emr_lines()})[-1]);
if ($lf_output =~ /\S/) {
  like($lf_output, qr/Ordered by:/, 'Output contains ordered by statement');
  like($lf_output, qr/Ordered for:/, 'Output contains ordered for statement');
} else {
  diag('Unable to test magic orders output for line feeds.  It appears to be blank.');
}

my %orders = %{$EMR_with_db->get_orders()};
ok(%orders, "Got orders");
$SQL = "SELECT DISTINCT losecs FROM trx WHERE ibex=? AND site=? AND type=? AND service IN (?,?,?) $svctype";
while (my $res = $db->select_rows($SQL, $pat, 1, 'Q', '210', '230', '220')) {
  unless (ok(ref $orders{$res->{'losecs'}} eq ref {}, 'Found order in hash')) {
    diag('Did not find order for losecs value ' . "'$res->{'losecs'}'" . ' in hash returned by get_orders()');
  }
}

my $no_users_output = $EMR_with_db->get_magic_orders_output($org->{'orderssection'}, \%users, {'users_to_display' => [], 'use_line_feed' => 1});
ok($no_users_output !~ /\S/, 'Output is not generated when users list is empty');

my ($test_comment, $test_qty, $test_doctor, $test_reason, $test_reason_2);
my @all_orders = (grep { $_->{'losecs'} && $_->{'service'} != 220 } (values(%{$EMR_with_db->{'orders'}})));
my ($base_order, $base_order_2) = @all_orders[0, 1];
$base_order->{'face'}   = substr($org->{'orderssection'}, 0, 1);
$base_order_2->{'face'} = substr($org->{'orderssection'}, 0, 1);

foreach (values(%{$EMR_with_db->{'orders'}})) {
  if ($_->{'riskred'} && !$test_comment) {
    $test_comment = $_;
  }
  if ($_->{'qty'} > 1 && !$test_qty) {
    $test_qty = $_;
  }
  if ($_->{'doctor'} && !$test_doctor) {
    $test_doctor = $_;
  }
  if ($_->{'riskgreen'} && !$test_reason) {
    $test_reason = $_;
  } elsif ($test_reason) {
    $test_reason_2 = $_;
  }
}
unless ($test_comment) {
  $base_order->{'riskred'}          = 'This is a comment';
  $base_order->{'comment_on_chart'} = 'Y';
  $test_comment                     = $base_order;
}
unless ($test_qty) {
  $base_order->{'qty'} = 2;
  $test_qty = $base_order;
}
unless ($test_doctor) {
  $base_order->{'doctor'} = (@{$user_keys})[0];
  $test_doctor = $base_order;
}
unless ($test_reason) {
  $base_order->{'riskgreen'}       = 'This is a reason';
  $base_order->{'reason_on_chart'} = 'Y';
  $test_reason                     = $base_order;
}
unless ($test_reason_2) {
  $base_order_2->{'riskgreen'}       = 'This is a reason';
  $base_order_2->{'reason_on_chart'} = 'Y';
  $test_reason_2                     = $base_order_2;
}

if ($test_comment) {
  $EMR_with_db->{'orders'} = {$test_comment->{'losecs'} => $test_comment};
  $EMR_with_db->get_magic_orders_output($org->{'orderssection'}, \%users, {'users_to_display' => $user_keys});
  my $output = IBEX::EMR::change_to_emr_line((@{$EMR_with_db->get_active_emr_lines()})[-1]);
  my $regex  = 'Comment: ' . $test_comment->{'riskred'};
  like($output, qr/\Q$regex/, 'Comment output appears correct');
}

if ($test_qty) {
  $EMR_with_db->{'orders'} = {$test_qty->{'losecs'} => $test_qty};
  $EMR_with_db->get_magic_orders_output($org->{'orderssection'}, \%users, {'users_to_display' => $user_keys});
  my $output = IBEX::EMR::change_to_emr_line((@{$EMR_with_db->get_active_emr_lines()})[-1]);
  my $regex  = 'Quantity: ' . $test_qty->{'qty'};
  like($output, qr/\Q$regex/, 'Quantity output appears correct (quantity > 1 is present)');
  
  $test_qty->{'qty'} = 1;
  $EMR_with_db->get_magic_orders_output($org->{'orderssection'}, \%users, {'users_to_display' => $user_keys});
  $output = IBEX::EMR::change_to_emr_line((@{$EMR_with_db->get_active_emr_lines()})[-1]);
  unlike($output, qr/\Q$regex/, 'Quantity output appears correct (quantity == 1 is not present)');
  
  $test_qty->{'qty'} = 0;
  $EMR_with_db->get_magic_orders_output($org->{'orderssection'}, \%users, {'users_to_display' => $user_keys});
  $output = IBEX::EMR::change_to_emr_line((@{$EMR_with_db->get_active_emr_lines()})[-1]);
  unlike($output, qr/\Q$regex/, 'Quantity output appears correct (quantity < 1 is not present)');
}

if ($test_doctor) {
  $EMR_with_db->{'orders'} = {$test_doctor->{'losecs'} => $test_doctor};
  $EMR_with_db->get_magic_orders_output($org->{'orderssection'}, \%users, {'users_to_display' => $user_keys});
  my $output = IBEX::EMR::change_to_emr_line((@{$EMR_with_db->get_active_emr_lines()})[-1]);
  my $regex  = ' for: ' . $users{$test_doctor->{'doctor'}}->{'name'};
  like($output, qr/\Q$regex/, 'Doctor output appears correct');
}

if ($test_reason && $test_reason_2) {
  $EMR_with_db->{'orders'} = {$test_reason->{'losecs'} => $test_reason};
  $EMR_with_db->get_magic_orders_output($org->{'orderssection'}, \%users, {'users_to_display' => $user_keys});
  my $output = IBEX::EMR::change_to_emr_line((@{$EMR_with_db->get_active_emr_lines()})[-1]);
  my $regex  = 'Reason: ' . $test_reason->{'riskgreen'};
  like($output, qr/\Q$regex/, 'Reason output appears correct (single reason, single order)');
  
  $EMR_with_db->{'orders'} = {
    $test_reason->{'losecs'}   => $test_reason,
    $test_reason_2->{'losecs'} => $test_reason_2,
  };
  $EMR_with_db->get_magic_orders_output($org->{'orderssection'}, \%users, {'users_to_display' => $user_keys});
  $output = IBEX::EMR::change_to_emr_line((@{$EMR_with_db->get_active_emr_lines()})[-1]);
  my @reason_count = ($output =~ /\Q$regex\E/g);
  is(@reason_count, 1, 'Reason output appears correct (single reason, multiple orders)');
  
  $test_reason_2->{'riskgreen'} = 'Meh.  Test.';
  $EMR_with_db->get_magic_orders_output($org->{'orderssection'}, \%users, {'users_to_display' => $user_keys});
  $output =
    IBEX::EMR::change_to_emr_line((@{$EMR_with_db->get_active_emr_lines()})[-1]) . IBEX::EMR::change_to_emr_line((@{$EMR_with_db->get_active_emr_lines()})[-2]);
  @reason_count = ($output =~ /Reason:/g);
  is(@reason_count, 2, 'Reason output appears correct (multiple reasons, multiple orders)');
}

# Check medication administration summary magic section
my $meds_patient = $db->select_row("SELECT TOP 1 ibex FROM med WHERE site=1 GROUP BY ibex ORDER BY count(ibex) DESC")->{'ibex'};
$EMR_with_db = IBEX::EMR->new(1, $meds_patient, {'idb' => $db});

@start_lines       = @{$EMR_with_db->get_emr_lines()};
$current_last_line = $start_lines[-1];
$EMR_with_db->add_magic_med_admin(1, $org);
$new_last_line = (@{$EMR_with_db->get_emr_lines()})[-1];

isnt($current_last_line, $new_last_line, 'Added magic section for ' . IBEX::EMR::NCT_MED_ADMIN());
ok($new_last_line->{'nct'} == IBEX::EMR::NCT_MED_ADMIN(), 'New magic section has correct NCT number');

# Check medication entry reordering
my @all_lines = @{$EMR_with_db->get_emr_lines()};
@start_lines = @{$EMR_with_db->get_emr_lines(IBEX::EMR::NCT_MED_REC(), IBEX::EMR::NCT_MED_SVC())};

$EMR_with_db->_reorder_med_entries();
@new_lines = @{$EMR_with_db->get_emr_lines(IBEX::EMR::NCT_MED_REC(), IBEX::EMR::NCT_MED_SVC())};
my @all_new_lines = @{$EMR_with_db->get_emr_lines()};
ok(@start_lines == @new_lines,
  'Same number of med entries exist after reordering: ' . scalar(@start_lines) . ' = ' . scalar(@new_lines) . " for ibex=$EMR_with_db->{'ibex'}"
);
ok(@all_lines == @all_new_lines, 'Same number of chart entries exist after reordering: ' . scalar(@all_lines) . ' = ' . scalar(@all_new_lines));

foreach my $nl (@new_lines) {
  unless (ok((grep { IBEX::EMR::change_to_emr_line($nl) eq IBEX::EMR::change_to_emr_line($_) } @start_lines), 'Line exists in both new and old lists')) {
    diag("Did not find '" . IBEX::EMR::change_to_emr_line($nl) . "' in start list for ibex=$EMR_with_db->{'ibex'}.");
  }
}
foreach my $nl (@start_lines) {
  unless (ok((grep { IBEX::EMR::change_to_emr_line($nl) eq IBEX::EMR::change_to_emr_line($_) } @new_lines), 'Line exists in both new and old lists')) {
    diag("Did not find '" . IBEX::EMR::change_to_emr_line($nl) . "' in new list for ibex=$EMR_with_db->{'ibex'}.");
  }
}

# Test actual order of lines
my (@meds_cncl, @meds, @recs, @notes, %followup_entries);
foreach my $line (@{$EMR_with_db->{'emr_lines'}}) {
  if ($line->{'nct'} eq IBEX::EMR::NCT_MED_SVC()) {
    my $followupls = (split /&/, $line->{'chart_xref'})[0];
    my $line_info = { 'data' => $line, 'sort_key' => uc($line->{'part'}) };
    if ($followupls =~ /\S/) {
      push @{$followup_entries{$followupls}}, $line_info->{'data'};
    } elsif (substr($line->{'part'}, 0, 11) =~ /\(CANCELL?ED\)/) {
      push @meds_cncl, $line_info;
    } else {
      push @meds, $line_info;
    }
  } elsif ($line->{'nct'} eq IBEX::EMR::NCT_MED_REC()) {
    my $sort_start;
    if ($line->{'data'} =~ /\^m=([^&]+)/) {
      $sort_start = $1;
    }
    my $line_info = {
      'data'     => $line,
      'sort_key' => uc("$sort_start - $line->{'part'}"),
    };
    
    if ($line->{'table_xref'}) {
      push @recs, $line_info;
    } else {
      push @notes, $line_info;
    }
  }
}

my @check_lines;
@all_lines = ();
push(@all_lines, (
  map { $_->{'data'} } (sort { $a->{'sort_key'} cmp $b->{'sort_key'} } @meds),
  (sort { $a->{'sort_key'} cmp $b->{'sort_key'} } @meds_cncl),
  (sort { $a->{'sort_key'} cmp $b->{'sort_key'} } @recs),
  (sort { $a->{'sort_key'} cmp $b->{'sort_key'} } @notes)
));

foreach my $newline (@all_lines) {
  push @check_lines, $newline;
  if (exists $followup_entries{$newline->{'losecs'}} && $newline->{'status'} ne 'I') {
    push @check_lines, @{$followup_entries{$newline->{'losecs'}}};
    delete $followup_entries{$newline->{'losecs'}};
  }
}

$c = 0;
foreach (@check_lines) {
  is(IBEX::EMR::change_to_emr_line($_), IBEX::EMR::change_to_emr_line($new_lines[$c]), "Line Is In correct order for ibex=$EMR_with_db->{'ibex'}");
  $c++;
}

$EMR_with_db->{'emr_lines'} = [@new_lines];## do an anonymous array ref so we don't change @new_lines
$EMR_with_db->_reorder_med_entries();
my @new_new_lines = @{$EMR_with_db->get_emr_lines(IBEX::EMR::NCT_MED_REC(), IBEX::EMR::NCT_MED_SVC())};

$c = 0;
foreach my $nl (@new_new_lines) {
  if (values %{$new_lines[$c]}) {
    is(IBEX::EMR::change_to_emr_line($nl), IBEX::EMR::change_to_emr_line($new_lines[$c]), 'Lines are still the same');
  }
  $c++;
}
check_keys($new_last_line, 'nct', 'section', 'sys_time', 'data', 'user_time', 'empty_label');

# TODO: Bring over appropriate tests from lib34.t to test duplicated
# IBEX::EMR functionality

# TODO: Come up with save routines for EMR
# Create new chart file
$EMR = IBEX::EMR->new($site, $timestamp, {'idb' => $db, 'for_writing' => 1});

# Make sure this doesn't die when there are no orders entered
is_deeply($EMR->get_orders(), {}, 'Able to get proper data structure from get_orders() even when orders are not present');

sub cleanup {
  if ($pat && %inserts) {
    foreach my $tbl (keys %inserts) {
      foreach my $data (@{$inserts{$tbl}}) {
        my ($where, @params);
        if ($tbl eq 'trx' || $tbl eq 'ord_queries') {
          $where = "WHERE site=? AND ibex=? AND losecs=?";
          push(@params, @{$data}{'site','ibex','losecs'});
        } elsif ($tbl eq 'alg') {
          $where = "WHERE site=? AND ibex=? AND type=? AND name=?";
          push(@params, @{$data}{'site','ibex','type','name'});
        } elsif ($tbl eq 'idx') {
          $where = "WHERE site=? AND type=? AND name=? AND id=?";
          push(@params, @{$data}{'site','type','name','id'});
        }
        next unless $where;
        $db->execute("DELETE FROM $tbl $where", @params);   
      }
    }
  }
  if ($pat_nct) {
    unlink $pat_nct;
  }
}

sub compare_lines {
  my $line_from_chart = shift;
  my $emr_line        = shift;
  my $msg             = shift;
  
  my @expected_parts = split(/\|/, $line_from_chart);
  
  # Creation routine may insert more subs than we currently have
  my $s_count = ($expected_parts[0] =~ tr/://);
  $line_from_chart = quotemeta($line_from_chart);
  if ($s_count < 12) {
    $line_from_chart =~ s/\\\|/\.+\\|/;
  }
  $line_from_chart =~ s/\\:/\\:I\?/g;
  $line_from_chart .= '|' unless $line_from_chart =~ /\|$/;
  like($emr_line, qr/^$line_from_chart$/, $msg);
}

sub check_keys {
  my $line = shift;
  my @keys = @_;
  my $nct  = $line->{'nct'};
  
  foreach my $key (@keys) {
    delete($line->{$key});
  }
  unless (ok(!keys(%{$line}), 'No extra data found in magic section for ' . $nct)) {
    diag('Remaining hash keys: ' . join(',', keys(%{$line})));
  }
}

sub test_filter {
  my ($EMR, $list_ref, $method, $name) = @_;
  
  my @start_lines = @{$EMR->{'emr_lines'}};
  my $line_count  = @start_lines;
  
  my @list = @{$list_ref};
  foreach my $i (0 .. $#list) {
    my @partial_list = @list[0 .. $i];
    my $list_regex = '(?:' . join('|', @partial_list) . ')';
    
    $EMR->$method(@partial_list);
    if ($i != $#list) {
      ok((grep { defined $_->{'user'} } @{$EMR->{'emr_lines'}}) < $line_count, 'Filtering removed lines');
    } else {
      unless (ok(@{$EMR->{'emr_lines'}} == $line_count, 'Filtering with all ' . $name . 's provided accomplished nothing')) {
        diag('EMR currently has ' . @{$EMR->{'emr_lines'}} . ' lines, but I think it should have ' . $line_count . ' lines');
        foreach my $s (@start_lines) {
          if (!grep { IBEX::EMR::change_to_emr_line($s) eq IBEX::EMR::change_to_emr_line($_) } @{$EMR->{'emr_lines'}}) {
            diag("Line " . Dumper($s) . " is not present in new lines, but it should be.");
          }
        }
      }
    }
    
    my @mismatched_lines = grep { $_->{$name} !~ /^$list_regex/ && !$_->{'empty_label'} } @{$EMR->{'emr_lines'}};
    unless (ok(!@mismatched_lines, 'Filtering on ' . $name . ' ' . join(',', @partial_list) . ' seems to work')) {
      diag('Mismatched lines:');
      diag(Dumper(@mismatched_lines));
    }
    $EMR->reload_emr();
  }
}

sub last_chart_line {
  open my $chart, '<', $EMR->{'emr_file'};
  my @lines = <$chart>;
  close $chart;
  chomp $lines[-1];
  
  return $lines[-1];
}

sub add_data {
  my $tbl = shift;
  
  %inserts = (
    'idx' => [
      {
        'status' => 'A',
        'name' => 'Complaint is EMR',
        'site' => $ORG->{'nctcs'},
        'misc2' => undef,
        'misc' => undef,
        'type' => 'AV',
        'id' => 'CI',
      },
      {
        'status' => 'A',
        'name' => 'Area most affected EMR',
        'site' => $ORG->{'nctcs'},
        'misc2' => '',
        'misc' => '',
        'type' => 'AV',
        'id' => '1AMA',
      },
      {
        'status' => 'A',
        'name' => 'Bleeding EMR',
        'site' => $ORG->{'nctcs'},
        'misc2' => '',
        'misc' => '',
        'type' => 'AV',
        'id' => '1B',
      },
      {
        'status' => 'A',
        'name' => 'Behavior after fever EMR',
        'site' => $ORG->{'nctcs'},
        'misc2' => '',
        'misc' => '',
        'type' => 'AV',
        'id' => '1BAF',
      },
      {
        'status' => 'A',
        'name' => 'Behavior with fever EMR',
        'site' => $ORG->{'nctcs'},
        'misc2' => '',
        'misc' => '',
        'type' => 'AV',
        'id' => '1BWF',
      },
      {
        'status' => 'A',
        'name' => 'Complicated by EMR',
        'site' => $ORG->{'nctcs'},
        'misc2' => '',
        'misc' => '',
        'type' => 'AV',
        'id' => '1CB',
      },
      {
        'status' => 'A',
        'name' => 'hip EMR',
        'site' => $ORG->{'nctcs'},
        'misc2' => '',
        'misc' => '',
        'type' => 'AV',
        'id' => '1H',
      },
      {
        'status' => 'A',
        'name' => 'Healing injury to EMR',
        'site' => $ORG->{'nctcs'},
        'misc2' => '',
        'misc' => '',
        'type' => 'AV',
        'id' => '1HIT',
      },
      {
        'status' => 'A',
        'name' => 'Immunocompromised due to EMR',
        'site' => $ORG->{'nctcs'},
        'misc2' => '',
        'misc' => '',
        'type' => 'AV',
        'id' => '1ID',
      },
      {
        'status' => 'A',
        'name' => 'Intermediate repair EMR',
        'site' => $ORG->{'nctcs'},
        'misc2' => '',
        'misc' => '',
        'type' => 'AV',
        'id' => '1IR',
      },
    ],
    'trx' => [
      {
        'sysdate' => '20111107095104',
        'bed' => '',
        'extender' => '0',
        'lmrp' => 'N',
        'mins' => '0',
        'cr' => 'N',
        'rvu' => '.00',
        'cpt' => '',
        'usrchg' => '0',
        'svctype' => '51',
        'amt' => '.00',
        'apc' => '',
        'trxday' => '1',
        'name' => 'Labs',
        'datechg' => '',
        'service' => '210',
        'riskgreen' => '',
        'type' => 'Q',
        'resident' => '0',
        'ibex_dt' => '2011-09-06 18:59:41.000',
        'nurse' => '0',
        'trxdate' => '201111070951',
        'dept' => 'ED',
        'status' => 'A',
        'losecs' => '5327492',
        'ward' => 'WAIT',
        'tid' => 'LAB',
        'face' => 'L',
        'thrudate' => '',
        'usr' => '2542',
        'alienkey' => '10921',
        'ibex' => $pat,
        'lvlpts' => '0',
        'dispense' => '',
        'qty' => '1',
        'losecslink' => '0',
        'riskred' => '',
        'site' => '1',
        'doctor' => '800',
        'drextender' => '0'
      },
      {
        'sysdate' => '20111107094917',
        'bed' => '',
        'extender' => '0',
        'lmrp' => 'N',
        'mins' => '0',
        'cr' => 'N',
        'rvu' => '.00',
        'cpt' => '',
        'usrchg' => '0',
        'svctype' => '51',
        'amt' => '.00',
        'apc' => '',
        'trxday' => '1',
        'name' => '321',
        'datechg' => '',
        'service' => '210',
        'riskgreen' => '',
        'type' => 'Q',
        'resident' => '0',
        'ibex_dt' => '2011-09-06 18:59:41.000',
        'nurse' => '0',
        'trxdate' => '201111070949',
        'dept' => 'ED',
        'status' => 'A',
        'losecs' => '5327515',
        'ward' => 'WAIT',
        'tid' => 'LAB',
        'face' => 'L',
        'thrudate' => '',
        'usr' => '2542',
        'alienkey' => '32131',
        'ibex' => $pat,
        'lvlpts' => '0',
        'dispense' => '',
        'qty' => '1',
        'losecslink' => '0',
        'riskred' => '',
        'site' => '1',
        'doctor' => '800',
        'drextender' => '0'
      },
    ],
    'ord_queries' => [
      {
        'query_num' => '1',
        'query_ts' => '20111107095104',
        'ibex' => $pat,
        'display_on_chart' => 'Y',
        'sequence' => '815',
        'req' => 'Y',
        'value' => '0950',
        'status' => 'A',
        'losecs' => '5327492',
        'description' => 'Lab - Time Only Query',
        'display_value' => '09:50',
        'site' => '1',
        'usr' => '2542',
        'mnemonic' => 'TIMEONLY'
      },
      {
        'query_num' => '2',
        'query_ts' => '20111107095104',
        'ibex' => $pat,
        'display_on_chart' => 'Y',
        'sequence' => '813',
        'req' => 'Y',
        'value' => '1',
        'status' => 'A',
        'losecs' => '5327492',
        'description' => 'Lab - Numeric Query',
        'display_value' => '1',
        'site' => '1',
        'usr' => '2542',
        'mnemonic' => 'NUMERIC'
      },
      {
        'query_num' => '3',
        'query_ts' => '20111107095104',
        'ibex' => $pat,
        'display_on_chart' => 'Y',
        'sequence' => '810',
        'req' => 'Y',
        'value' => 'every 6 hours',
        'status' => 'A',
        'losecs' => '5327492',
        'description' => 'Lab - Drop Down or Other Query',
        'display_value' => 'every 6 hours',
        'site' => '1',
        'usr' => '2542',
        'mnemonic' => 'DROPDOWNOROTHER'
      },
      {
        'query_num' => '1',
        'query_ts' => '20111107094917',
        'ibex' => $pat,
        'display_on_chart' => 'Y',
        'sequence' => '815',
        'req' => 'N',
        'value' => '0949',
        'status' => 'A',
        'losecs' => '5327515',
        'description' => 'Lab - Time Only Query',
        'display_value' => '09:49',
        'site' => '1',
        'usr' => '2542',
        'mnemonic' => 'TIMEONLY'
      },
      {
        'query_num' => '2',
        'query_ts' => '20111107094917',
        'ibex' => $pat,
        'display_on_chart' => 'Y',
        'sequence' => '3',
        'req' => 'N',
        'value' => '',
        'status' => 'A',
        'losecs' => '5327515',
        'description' => 'Reason for test',
        'display_value' => '',
        'site' => '1',
        'usr' => '2542',
        'mnemonic' => 'REASON'
      },
      {
        'query_num' => '3',
        'query_ts' => '20111107094917',
        'ibex' => $pat,
        'display_on_chart' => 'Y',
        'sequence' => '813',
        'req' => 'N',
        'value' => '1',
        'status' => 'A',
        'losecs' => '5327515',
        'description' => 'Lab - Numeric Query',
        'display_value' => '1',
        'site' => '1',
        'usr' => '2542',
        'mnemonic' => 'NUMERIC'
      },
      {
        'query_num' => '4',
        'query_ts' => '20111107094917',
        'ibex' => $pat,
        'display_on_chart' => 'Y',
        'sequence' => '812',
        'req' => 'N',
        'value' => 'This is a long instruction, WTF.',
        'status' => 'A',
        'losecs' => '5327515',
        'description' => 'Lab - Instruction Query',
        'display_value' => 'This is a long instruction, WTF.',
        'site' => '1',
        'usr' => '2542',
        'mnemonic' => 'INSTRUCTION'
      },
    ],
  );
  
  return unless exists $inserts{$tbl};
  
  my @inserts = @{$inserts{$tbl}};
  foreach (@inserts) {
    table_insert($tbl, $_); 
  }
}

# Mocked up chart data
__DATA__
20080430061028:2542:|1|TRIAGE|COMPLAINT|^sCOMPLAINT:^TRIAGEHEADER0=Ankle Sprain, Unspecified
20080430061028:2542:|1|TRIAGE|ADMISSION|^sURGENCY:^TRIAGEHEADER6=Emergent&^sTRANSPORT:^TRIAGEHEADER5=Carried&^sDEPT:^TRIAGEHEADER10=Emergency&^sBED:^TRIAGEHEADER11=ED 01
20080430061028:2542:|1|TRIAGE|PATIENT|^sNAME:=Test Dx&^sAGE:^TRIAGEHEADER1=4W&^sGENDER:^TRIAGEHEADER2=female&^sDOB:=Tue Apr 01, 2008&^sLANGUAGE:=English&^sLatex allergy:=Maybe
20080430061028:2542:::I|1|TRIAGE|PATIENT|^sIBEX NUMBER:=20080430061028
20080430061028:2542|10|FLOWSHEET|VITAL SIGNS|BP^PULSE^RESP^TEMP^PAIN^O2 SAT^TIME
20080430061029:2542:::::::::::20080430061029|221|PRESENTING PROBLEM||^s=Presenting problems: Groin Pain, Oliguria or Anuria
20080430061121:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=Salmonella infection^^U&^SADDITIONAL:=Amebiasis infection, Shigellosis infection, UNSPEC SITE ANKLE SPRAIN&STRAIN^^U
20080430061121:2542|16|DISPOSITION|PATIENT|^s=Disposition: Admit to ICU&^s=Condition: Guarded
20080430061142:2542|5|ADMIN|CHART VIEW|
20080430061243:2542|5|ADMIN|CHART VIEW|
20080430061351:3249|-1|||6
20080430061351:3249|18|DIAGNOSIS|FINAL|^SPRIMARY:=Ankle sprain^^U&^SADDITIONAL:=Amebiasis infection, Salmonella infection, Shigellosis infection, UNSPEC SITE ANKLE SPRAIN&STRAIN^^U
20080430061356:2542|5|ADMIN|CHART VIEW|
20080430061502:2542|-1|||10
20080430061502:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=Ankle sprain^^U&^SADDITIONAL:=Amebiasis infection, Shigellosis infection, UNSPEC SITE ANKLE SPRAIN&STRAIN^^U
20080430061548:3249|-1|||12
20080430061548:3249|18|DIAGNOSIS|FINAL|^SPRIMARY:=Ankle sprain^^U&^SADDITIONAL:=Amebiasis infection, Shigellosis infection, UNSPEC SITE ANKLE SPRAIN&STRAIN^^U
20080430061711:3034|-1|||13
20080430061711:3034|18|DIAGNOSIS|FINAL|^SPRIMARY:=UNSPEC SITE ANKLE SPRAIN^^U&^SADDITIONAL:=Amebiasis infection, Ankle sprain, Shigellosis infection^^U
20080430061801:2542|-1|||14
20080430061801:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=Ankle sprain^^U&^SADDITIONAL:=Amebiasis infection, Shigellosis infection, UNSPEC SITE ANKLE SPRAIN^^U
20080430061944:3034|18|DIAGNOSIS|FINAL|^SPRIMARY:=Amebiasis infection^^U&^SADDITIONAL:=Ankle sprain, Shigellosis infection, UNSPEC SITE ANKLE SPRAIN^^U
20080430061948:3034|5|ADMIN|CHART VIEW|
20080430062110:3034|5|ADMIN|CHART VIEW|
20080430062121:2542|5|ADMIN|CHART VIEW|
20080430062201:2542|5|ADMIN|CHART VIEW|
20080430064713:2542|-1|||15
20080430064713:2542|-1|||16
20080430064713:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=None^^U&^SADDITIONAL:=Ankle sprain, Ankle sprain, Shigellosis infection, UNSPEC SITE ANKLE SPRAIN^^U
20080430064715:2542|-1|||21
20080430064715:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=None^^U&^SADDITIONAL:=Shigellosis infection^^U
20080430064717:2542|-1|||22
20080430064717:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=None^^U
20080430064725:2542|-1|||23
20080430064725:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=None^^U
20080430064727:2542|-1|||24
20080430064727:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=None^^U
20080430064735:2542|5|ADMIN|CHART VIEW|
20080430064751:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=Salmonella infection^^U
20080430064834:2542|-1|||25
20080430064834:2542|-1|||27
20080430064834:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=Salmonella infection^^U&^SADDITIONAL:=Food Poisoning - botulism^^U
20080430064846:2542|-1|||28
20080430064846:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=Salmonella infection^^U&^SADDITIONAL:=Food Poisoning - botulism, Giardiasis^^U
20080430064851:2542|5|ADMIN|CHART VIEW|
20080430064956:3249|5|ADMIN|CHART VIEW|
20080430065024:3249|-1|||29
20080430065024:3249|18|DIAGNOSIS|FINAL|^SPRIMARY:=Salmonella infection^^U&^SADDITIONAL:=Giardiasis^^U
20080430065028:3249|5|ADMIN|CHART VIEW|
20080430065052:2542|5|ADMIN|CHART VIEW|
20080430065206:3034|-1|||32
20080430065206:3034|18|DIAGNOSIS|FINAL|^SPRIMARY:=Salmonella infection^^U&^SADDITIONAL:=Food Poisoning - Salmonella, Giardiasis^^U
20080430065212:3034|-1|||35
20080430065212:3034|18|DIAGNOSIS|FINAL|^SPRIMARY:=Salmonella infection^^U&^SADDITIONAL:=Food Poisoning - Salmonella, Giardiasis^^U
20080430065219:3034|-1|||36
20080430065219:3034|18|DIAGNOSIS|FINAL|^SPRIMARY:=Giardia infection^^U&^SADDITIONAL:=Food Poisoning - Salmonella, Giardiasis, Salmonella infection, Salmonella infection^^U
20080430065249:3034|5|ADMIN|CHART VIEW|
20080430065350:3034:3241|6|ADMIN|DIGITAL SIGNATURE|^C=Rarey (Phys), Ray&07f2392c632ff26bb0a5e6cccec16b901e46bbfc
20080430065350:3034|5|ADMIN|CHART VIEW|
20080430065511:3249|18|DIAGNOSIS|FINAL|^SPRIMARY:=Giardia infection^^U&^SADDITIONAL:=Food Poisoning - Salmonella, Salmonella infection, Salmonella infection^^U
20080430065513:3249|-1|||41
20080430065513:3249|18|DIAGNOSIS|FINAL|^SPRIMARY:=Giardia infection^^U
20080430065521:3249|-1|||42
20080430065521:3249|18|DIAGNOSIS|FINAL|^SPRIMARY:=None^^U
20080430065526:3249|-1|||43
20080430065526:3249|18|DIAGNOSIS|FINAL|^SPRIMARY:=Salmonella infection^^U
20080430065532:3249|-1|||44
20080430065532:3249|18|DIAGNOSIS|FINAL|^SPRIMARY:=Food poisoning^^U&^SADDITIONAL:=Salmonella infection^^U
20080430065537:3249|-1|||45
20080430065537:3249|18|DIAGNOSIS|FINAL|^SPRIMARY:=Food poisoning^^U&^SADDITIONAL:=Food Poisoning - Shigella, Salmonella infection^^U
20080430065543:3249|-1|||46
20080430065543:3249|18|DIAGNOSIS|FINAL|^SPRIMARY:=Food poisoning^^U&^SADDITIONAL:=Food Poisoning - botulism, Food Poisoning - Shigella, Salmonella infection^^U
20080430065557:3249|-1|||47
20080430065557:3249|18|DIAGNOSIS|FINAL|^SPRIMARY:=Food poisoning^^U&^SADDITIONAL:=Food Poisoning - botulism, Salmonella infection^^U
20080430065600:3249|-1|||48
20080430065600:3249|18|DIAGNOSIS|FINAL|^SPRIMARY:=Food poisoning^^U&^SADDITIONAL:=Food Poisoning - botulism^^U
20080430065602:3249|-1|||49
20080430065602:3249|18|DIAGNOSIS|FINAL|^SPRIMARY:=Food poisoning^^U
20080430065605:3249|-1|||50
20080430065605:3249|18|DIAGNOSIS|FINAL|^SPRIMARY:=None^^U
20080430065620:2542|-1|||51
20080430065620:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=Salmonella infection^^U
20080430065625:2542|-1|||52
20080430065625:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=Botulism^^U&^SADDITIONAL:=Salmonella infection^^U
20080430065629:2542|-1|||53
20080430065629:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=Giardia infection^^U&^SADDITIONAL:=Botulism, Salmonella infection^^U
20080430065635:2542|-1|||54
20080430065635:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=Giardia infection^^U&^SADDITIONAL:=Botulism, Food Poisoning - Shigella, Salmonella infection^^U
20080430065641:2542|-1|||55
20080430065641:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=Giardia infection^^U&^SADDITIONAL:=Botulism, Food Poisoning - Shigella, Salmonella infection, Tuberculosis (TB)^^U
20080430065647:2542|-1|||56
20080430065647:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=Giardia infection^^U&^SADDITIONAL:=Botulism, Food Poisoning - Shigella, Giardiasis, Salmonella infection, Tuberculosis (TB)^^U
20080430065702:2542|-1|||57
20080430065702:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=Giardia infection^^U&^SADDITIONAL:=Botulism, Diarrhea - infectious, Food Poisoning - Shigella, Giardiasis, Salmonella infection, Tuberculosis (TB)^^U
20080430065835:3034|-1|||58
20080430065835:3034|18|DIAGNOSIS|FINAL|^SPRIMARY:=Giardia infection^^U&^SADDITIONAL:=Botulism, Diarrhea - infectious, Giardiasis, Salmonella infection, Tuberculosis (TB)^^U
20080430065851:3034|-1|||59
20080430065851:3034|18|DIAGNOSIS|FINAL|^SPRIMARY:=Giardia infection^^U&^SADDITIONAL:=Botulism, Diarrhea - infectious, Salmonella infection, Tuberculosis (TB)^^U
20080430065902:3034|-1|||60
20080430065902:3034|18|DIAGNOSIS|FINAL|^SPRIMARY:=Giardia infection^^U&^SADDITIONAL:=Botulism, Diarrhea - infectious, Tuberculosis (TB)^^U
20080430065904:3034|-1|||61
20080430065904:3034|18|DIAGNOSIS|FINAL|^SPRIMARY:=Giardia infection^^U&^SADDITIONAL:=Botulism, Tuberculosis (TB)^^U
20080430065907:3034|-1|||62
20080430065907:3034|18|DIAGNOSIS|FINAL|^SPRIMARY:=None^^U&^SADDITIONAL:=Botulism, Tuberculosis (TB)^^U
20080430065909:3034|-1|||63
20080430065909:3034|18|DIAGNOSIS|FINAL|^SPRIMARY:=None^^U&^SADDITIONAL:=Tuberculosis (TB)^^U
20080430065911:3034|-1|||64
20080430065911:3034|18|DIAGNOSIS|FINAL|^SPRIMARY:=None^^U
20080430065938:3034|18|DIAGNOSIS|FINAL|^SPRIMARY:=Salmonella infection^^U&^SADDITIONAL:=Clostridium difficile (C diff) colitis, Food Poisoning - botulism, Giardiasis, Shigellosis infection^^U
20080430070125:2542|5|ADMIN|CHART VIEW|
20080430070334:2542|5|ADMIN|CHART VIEW|
20080430070348:2542|-1|||65
20080430070348:2542|-1|||66
20080430070348:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=Salmonella infection^^U&^SADDITIONAL:=Clostridium difficile (C diff) colitis, Giardiasis, Shigellosis infection^^U
20080430070351:2542|-1|||69
20080430070351:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=Salmonella infection^^U&^SADDITIONAL:=Giardiasis, Shigellosis infection^^U
20080430070353:2542|-1|||70
20080430070353:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=Salmonella infection^^U&^SADDITIONAL:=Giardiasis^^U
20080430070355:2542|-1|||71
20080430070355:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=Salmonella infection^^U
20080430070357:2542|-1|||72
20080430070357:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=None^^U
20080430070602:2542|16|DISPOSITION|PATIENT|^s=Remove from ER
20080430071042:2542|-1|||73
20080430071042:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=Salmonella infection^^U
20080430071048:2542|-1|||75
20080430071048:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=Salmonella infection^^U&^SADDITIONAL:=Acute Enteritis - bacterial^^U
20080430071052:2542|-1|||76
20080430071052:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=Salmonella infection^^U&^SADDITIONAL:=Acute Enteritis - bacterial, Food poisoning^^U
20080430071057:2542|-1|||77
20080430071057:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=Salmonella infection^^U&^SADDITIONAL:=Acute Enteritis - bacterial, Amebiasis infection, Food poisoning^^U
20080430071103:2542|-1|||78
20080430071103:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=Pulmonary Tuberculosis^^U&^SADDITIONAL:=Acute Enteritis - bacterial, Amebiasis infection, Food poisoning, Salmonella infection^^U
20080430071109:2542|-1|||79
20080430071109:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=Pulmonary Tuberculosis^^U&^SADDITIONAL:=Acute Enteritis - bacterial, Amebiasis infection, Balanitis - candidiasis, Food poisoning, Salmonella infection^^U
20080430071115:2542|-1|||80
20080430071115:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=Pulmonary Tuberculosis^^U&^SADDITIONAL:=Acute Enteritis - bacterial, Acute pharyngitis - gonococcal, Amebiasis infection, Balanitis - candidiasis, Food poisoning, Salmonella infection^^U
20080430071129:2542|-1|||81
20080430071129:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=Pulmonary Tuberculosis^^U&^SADDITIONAL:=Acute Enteritis - bacterial, Acute pharyngitis - gonococcal, Amebiasis infection, Balanitis - candidiasis, Food poisoning, Salmonella infection^^U
20080430071158:2542|9|ADMIN|PATIENT DATA CHANGE|^s=KG Weight: 41(est.)&^s=Acuity: 8&^s=Medical Record Number: 2341234&^s=Account Number: 12342134
20080430071220:2542|-1|||82
20080430071220:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=test^^U&^SADDITIONAL:=Acute Enteritis - bacterial, Acute pharyngitis - gonococcal, Amebiasis infection, Balanitis - candidiasis, Food poisoning, Pulmonary Tuberculosis, Salmonella infection^^U
20080430071227:2542|-1|||84
20080430071227:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=None^^U&^SADDITIONAL:=Acute Enteritis - bacterial, Acute pharyngitis - gonococcal, Amebiasis infection, Balanitis - candidiasis, Food poisoning, Pulmonary Tuberculosis, Salmonella infection^^U
20080430071233:2542|-1|||85
20080430071233:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=None^^U&^SADDITIONAL:=Acute Enteritis - bacterial, Acute pharyngitis - gonococcal, Balanitis - candidiasis, Food poisoning, Pulmonary Tuberculosis, Salmonella infection^^U
20080430071235:2542|-1|||86
20080430071235:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=None^^U&^SADDITIONAL:=Acute Enteritis - bacterial, Acute pharyngitis - gonococcal, Food poisoning, Pulmonary Tuberculosis, Salmonella infection^^U
20080430071237:2542|-1|||87
20080430071237:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=None^^U&^SADDITIONAL:=Acute Enteritis - bacterial, Acute pharyngitis - gonococcal, Pulmonary Tuberculosis, Salmonella infection^^U
20080430071239:2542|-1|||88
20080430071239:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=None^^U&^SADDITIONAL:=Acute Enteritis - bacterial, Acute pharyngitis - gonococcal, Salmonella infection^^U
20080430071241:2542|-1|||89
20080430071241:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=None^^U&^SADDITIONAL:=Acute Enteritis - bacterial, Acute pharyngitis - gonococcal^^U
20080430071243:2542|-1|||90
20080430071243:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=None^^U&^SADDITIONAL:=Acute pharyngitis - gonococcal^^U
20080430071245:2542|-1|||91
20080430071245:2542|18|DIAGNOSIS|FINAL|^SPRIMARY:=None^^U
20080430071250:2542|5|ADMIN|CHART VIEW|
20080430071251:2542:2271270|6|ADMIN|DIGITAL SIGNATURE|^C=Hoos, Jim&SIGNATURE PENDING
20080430071252:2542|5|ADMIN|CHART VIEW|
20080430071400:|-1|||94
20080430071400:2542:2271270:::::::::2271270|6|ADMIN|DIGITAL SIGNATURE|^C=Hoos, Jim&7fa0d0a03f02137d995b8ee2053e78e0f44da3f6
20080430071401:2542|5|ADMIN|CHART VIEW|
