use strict;
use Test::More qw(no_plan);
use TestMethods;

BEGIN {
  *CORE::GLOBAL::exit = sub { if ((caller())[1] =~ /\Q$0/) { exit } };
}

END{ cleanup(); }
$SIG{__DIE__} = undef;
$SIG{INT} = sub { exit; };
$SIG{BREAK} = sub { exit; };
$SIG{TERM} = sub { exit; };

use_ok('IBEX::DB');
use_ok('IBEX::Time');
require_ok('lib12.ibx');

isa_ok(IBEX::OE::open_database(), 'IBEX::DB', 'open_database returns an IBEX::DB object without parameters');
isa_ok(IBEX::OE::open_database('fake page'), 'IBEX::DB', 'open_database returns an IBEX::DB object with parameters');

my $site = 1;

my $DB = IBEX::DB->create();

# Test format_time
my $t = IBEX::Time::timestamp();
my $formatted_time = IBEX::OE::format_time($t);
my $expected = int(substr($t, 8, 2)) . ':' . substr($t, 10, 2);
is($formatted_time, $expected, "Got expected result from format_time('$t')");

# Test get_indicator
my @interface_types = qw(A Z C N E L M Q D H X R);
foreach (@interface_types) {
  my $expected = IBEX::OE::INDICATOR_TEXT()->{$_} ?
                 IBEX::OE::INDICATOR_TEXT()->{$_} : $_;
  is(IBEX::OE::get_indicator($_), $expected, "Got expected result from get_indicator('$_')");
}

# Test load_codes
# TODO: This needs better testing
my $type = 'specimen';
my $sample_code = {
  'site'   => $site,
  'type'   => IBEX::OE::TYPE_CODES()->{$type},
  'status' => 'A',
  'id'     => 'OETS',
  'name'   => 'IBEX_OE Specimen',
  'misc'   => '',
  'misc2'  => '',
  'misc3'  => '',
  'misc4'  => '',
};
table_insert('idx', $sample_code);

my $codes = IBEX::OE::load_codes(0, $type);
is($codes, 0, 'No codes from load_codes() without site');

my $codes = IBEX::OE::load_codes($site);
is($codes, 0, 'No codes from load_codes() without type');

my $codes = IBEX::OE::load_codes($site, $type);
ok(%{$codes}, 'Got codes from load_codes() with site and type');

$DB->execute('DELETE FROM idx WHERE site=? AND id=? AND name=?', @{$sample_code}{'site','id','name'});

# Test doctor initials
my %initials = IBEX::OE::load_doctor_initials($site);
ok(%initials, 'Got doctor initials hash from load_doctor_initials()');
foreach my $num (sort { $a <=> $b } keys %initials) {
  my $init = $DB->select_row('SELECT init FROM drs WHERE site=? AND status=? AND num=?', $site, 'A', $num)->{'init'};
  is($init, $initials{$num}, "Initials for user $num seem correct");
}

# Test debug routines
my $root = get_root();
$IBEX::OE::config = {
  'debug' => 0,
};

$site = 255;
my $debug_file = $root . '\\inc\\' . $site . '\\debug.txt';

unlink $debug_file if -e $debug_file;
IBEX::OE::close_debug();
ok(!-e $debug_file, 'No debug file yet');

IBEX::OE::open_debug($root, $site);
ok(!-e $debug_file, 'Still no debug file without debug flag set in config');

$IBEX::OE::config->{'debug'} = 1;
IBEX::OE::open_debug($root, $site);
ok(-e $debug_file, 'Debug file created when debug flag set in config');
ok(!-s $debug_file, 'Debug file is currently empty');

my $debug_message = 'This is a debug message';
$IBEX::OE::config->{'debug'} = 0;
IBEX::OE::debug($debug_message);
ok(!-s $debug_file, 'Debug file is still empty');

$IBEX::OE::config->{'debug'} = 1;
IBEX::OE::debug($debug_message);
ok(-s $debug_file, 'Debug file now has content');

ok(!unlink($debug_file), 'Debug file is still open for writing');

open my $f, '<', $debug_file;
my @lines = grep { /\S/ } <$f>;
close $debug_file;

like($lines[0], qr/\[.+\]/i, 'Debug file has timestamp');
like($lines[0], qr/Process ID:\s+\d+/i, 'Debug file has process ID');
like($lines[0], qr/File Name:\s+\QIBEX_OE.t/i, 'Debug file has file name');
like($lines[0], qr/Line:\s+\d+/i, 'Debug file has line number');
like($lines[-1], qr/\Q$debug_message/, 'Debug message found in debug file');

IBEX::OE::close_debug();
ok(!unlink($debug_file), 'Debug file was closed and could be removed');

# Test redirect
my $out = redirect_stdout();
my $location = 'index.mpex';
IBEX::OE::redirect($location);
like(${$out}, qr/Location: $location\nContent\-type: text\/html/, 'Found expected redirect header');

# Test load_user_settings
my $user = 1;
my $full_settings = $DB->select_rows('SELECT * FROM drs WHERE num=?', $user);
my %settings = IBEX::OE::load_user_settings($user);
is(keys(%settings), keys(%{$full_settings}), 'load_user_settings returned all columns without columns specified');
foreach(keys %{$full_settings}) {
  is($full_settings->{$_}, $settings{$_}, "Got expected value for drs.$_");
}
my %settings = IBEX::OE::load_user_settings($user, 'shw', 'grid');
is(keys(%settings), 2, 'load_user_settings returned a subset of columns with columns provided');
foreach(keys %settings) {
  is($full_settings->{$_}, $settings{$_}, "Got expected value for drs.$_");
}

# Test load_site_settings
my $full_settings = $DB->select_rows('SELECT * FROM org WHERE site=?', $site);
my %settings = IBEX::OE::load_site_settings($site);
is(keys(%settings), keys(%{$full_settings}), 'load_site_settings returned all columns without columns specified');
foreach(keys %{$full_settings}) {
  is($full_settings->{$_}, $settings{$_}, "Got expected value for org.$_");
}
my %settings = IBEX::OE::load_site_settings($site, 'name', 'staymed');
is(keys(%settings), 2, 'load_site_settings returned a subset of columns with columns provided');
foreach(keys %settings) {
  is($full_settings->{$_}, $settings{$_}, "Got expected value for org.$_");
}

# Test load_instructions
my $instructions_file = join('\\', $root, 'inc', $site, 'orderinstructions.txt');
my $instructions_file_bak = $instructions_file . '.bak';
if (-e $instructions_file) {
  rename($instructions_file, $instructions_file_bak);  
}
unlink $instructions_file;
ok(!-e $instructions_file, 'Instructions file does not exist');
my $instructions = IBEX::OE::load_instructions($root, $site);
is_deeply($instructions, {}, 'No instructions returned when file is does not exist');

my %test_instructions = (
  'instruction 1' => 'do something',
  'instruction 2' => 'dont kill anybody',
  'instruction 3' => '',
  '' => 'this has nothing!',
);
open my $f, '>', $instructions_file;
print $f join("\n", map { $_ . '|' . $test_instructions{$_} } keys(%test_instructions));
close $f;

$instructions = IBEX::OE::load_instructions($root, $site);
is_deeply($instructions, \%test_instructions, 'Got expected instructions back');

unlink $instructions_file;

if (-e $instructions_file_bak) {
  rename($instructions_file_bak, $instructions_file);
}

# Test load_prompts
my $prompts_file = join('\\', $root, 'inc', $site, 'prompt.txt');
my $prompts_file_bak = $prompts_file . '.bak';

if (-e $prompts_file) {
  rename($prompts_file, $prompts_file_bak);  
}
unlink $prompts_file;
ok(!-e $prompts_file, 'Prompts file does not exist');

is(IBEX::OE::load_prompts(), 0, '0 return without root or site');
is(IBEX::OE::load_prompts($root), 0, '0 return without site');
is(IBEX::OE::load_prompts(undef, $site), 0, '0 return without root');

my %possible_prompts;
my $sql = "SELECT id, name FROM idx WHERE type=? AND status=? AND site=?";
while (my $res = $DB->select_rows($sql, 'G', 'A', $site)) {
  $possible_prompts{$res->{'id'}} = $res->{'name'};
}

is_deeply(IBEX::OE::load_prompts($root, $site), \%possible_prompts, 'Got prompts from database without prompts file');

my @test_prompts = (
  ['test 1', 'I', 'do something'],
  ['test 2', 'A', 'active do something'],
  ['',       '',  'empty'],
  [' ',      'A', 'empty and active'],
  ['test 3', 'A', ' '],
);

open my $f, '>', $prompts_file;
print $f join("\n", map { join('|', @{$_}) } @test_prompts);
close $f;

my %should_see_prompts = (map { $_->[0] => $_->[2] } (grep { $_->[1] eq 'A' } @test_prompts));
is_deeply(IBEX::OE::load_prompts($root, $site), \%should_see_prompts, 'Got prompts from prompts file');

unlink $prompts_file;

if (-e $prompts_file_bak) {
  rename($prompts_file_bak, $prompts_file);
}

# Test load_query_instructions
is(IBEX::OE::load_query_instructions(), undef, 'undef return without site or db');
is(IBEX::OE::load_query_instructions($site), undef, 'undef return without db');
is(IBEX::OE::load_query_instructions(undef, $DB), undef, 'undef return without site');

my @test_instructions = (
  {
    'site'                => $site,
    'mnemonic'            => 'OE_mnem1',
    'description'         => 'test instruction 1',
    'maxlength'           => 10,
    'displaytype'         => 'instruction',
    'position'            => 0,
    'orderspage'          => 'Y',
    'ordersonce'          => 'N',
    'genderdefaults'      => 'N',
    'codeset'             => '',
    'instruction'         => 'Be careful!',
    'ord_or_adreq'        => 'O',
    'adreq_default'       => undef,
    'adreq_maledefault'   => undef,
    'adreq_femaledefault' => undef,
    'req'                 => 'N',
    'status'              => 'A',
    'display_on_chart'    => 'N',
  },
  {
    'site'                => $site,
    'mnemonic'            => 'OE_mnem2',
    'description'         => 'test instruction 2',
    'maxlength'           => 10,
    'displaytype'         => 'instruction',
    'position'            => 0,
    'orderspage'          => 'Y',
    'ordersonce'          => 'N',
    'genderdefaults'      => 'N',
    'codeset'             => '',
    'instruction'         => 'Be really careful!',
    'ord_or_adreq'        => 'O',
    'adreq_default'       => undef,
    'adreq_maledefault'   => undef,
    'adreq_femaledefault' => undef,
    'req'                 => 'N',
    'status'              => 'A',
    'display_on_chart'    => 'N',
  },
  {
    'site'                => $site,
    'mnemonic'            => 'OE_mnem3',
    'description'         => 'test instruction 3',
    'maxlength'           => 10,
    'displaytype'         => 'instruction',
    'position'            => 0,
    'orderspage'          => 'Y',
    'ordersonce'          => 'N',
    'genderdefaults'      => 'N',
    'codeset'             => '',
    'instruction'         => 'Good insurance?! Lots of tests!',
    'ord_or_adreq'        => 'O',
    'adreq_default'       => undef,
    'adreq_maledefault'   => undef,
    'adreq_femaledefault' => undef,
    'req'                 => 'N',
    'status'              => 'I',
    'display_on_chart'    => 'N',
  },    
);

foreach my $instruction (@test_instructions) {
  table_insert('query_info', $instruction);
}

my $instructions = IBEX::OE::load_query_instructions($site, $DB);
cmp_ok(keys %{$instructions}, '>=', @test_instructions, 'Got some instruction queries from the DB');

my $ti = $test_instructions[0];
my $single_instruction = IBEX::OE::load_query_instructions($site, $DB, [$ti->{'mnemonic'}]);
is(keys %{$single_instruction}, 1, 'Got only one instruction instruction query when single mnemonic sent');
is($single_instruction->{$ti->{'mnemonic'}}, $ti->{'instruction'}, 'Got expected instruction value back');

# Test get_restricted_codeset_list
my @test_restricted = (
  {
    'site'      => $site,
    'svccode'   => 'ABC',
    'mnemonic'  => 'OERmnem1',
    'codevalue' => 'A',
    'gender'    => 'M',
  },
  {
    'site'      => $site,
    'svccode'   => 'ABC',
    'mnemonic'  => 'OERmnem2',
    'codevalue' => 'B',
    'gender'    => 'M',
  },
  {
    'site'      => $site,
    'svccode'   => 'ABC',
    'mnemonic'  => 'OERmnem3',
    'codevalue' => 'C',
    'gender'    => 'M',
  },
  {
    'site'      => $site,
    'svccode'   => 'TestOER',
    'mnemonic'  => 'OERmnem4',
    'codevalue' => 'ATEST',
    'gender'    => 'M',
  },
);

foreach my $restricted (@test_restricted) {
  table_insert('query_restricted_codeset', $restricted);
}

is_deeply(IBEX::OE::get_restricted_codeset_list($DB, $site), {}, 'Got nothing back without mnemonic list');
my $single = $test_restricted[0];
my $res = IBEX::OE::get_restricted_codeset_list($DB, $site, [$single]);
is(keys %{$res}, 1, 'Got one restricted codeset entry back');

# Test load_ord_defaults
my $ord_defaults_file = join('\\', $root, 'inc', $site, 'ORDdefaults.txt');
my $ord_defaults_file_bak = $ord_defaults_file . '.bak';

if (-e $ord_defaults_file) {
  rename($ord_defaults_file, $ord_defaults_file_bak);  
}
unlink $ord_defaults_file;
ok(!-e $ord_defaults_file, 'ord defaults file does not exist');
is(IBEX::OE::load_ord_defaults(), 0, '0 return without root or site');
is(IBEX::OE::load_ord_defaults(undef, $site), 0, '0 return without root');
is(IBEX::OE::load_ord_defaults($root, undef), 0, '0 return without site');
is(IBEX::OE::load_ord_defaults($root, $site), 0, '0 return without file');

my @test_defaults = (
  ['serv1', 'alienkey1', 'record2', 'default_value', 'required1', 'male1', 'female1'],
  ['serv2', 'alienkey2', 'record3', 'defval2',       'required2', 'MALE',  'FEMALE'],
);

open my $f, '>', $ord_defaults_file;
print $f join("\n", map { join("|", @{$_}) } @test_defaults);
close $f;

my $ret = IBEX::OE::load_ord_defaults($root, $site);
foreach(@test_defaults) {
  ok((exists $ret->{$_->[1]} && ref $ret->{$_->[1]} eq ref {}), 'Found expected alienkey in return');
  ok((exists $ret->{$_->[1]}->{$_->[2]}), 'Found expected alienkey->record in return');
  my $def = $ret->{$_->[1]}->{$_->[2]};
  my $expected = {'default_value_male' => $_->[5], 'default_value_female' => $_->[6], 'required' => $_->[4], 'default_value' => $_->[3], 'service_id' => $_->[0]};
  is_deeply($def, $expected, 'Got expected ord default hashref information back');
}
my $alienkey = {$test_defaults[0]->[1] => 1};
my $ret = IBEX::OE::load_ord_defaults($root, $site, $alienkey);
is(keys %{$ret}, (@test_defaults - 1), 'Got fewer defaults when alienkey was provided');

if (-e $ord_defaults_file_bak) {
  rename($ord_defaults_file_bak, $ord_defaults_file);
}

# Test load_order_defaults
my $order_defaults_file = join('\\', $root, 'inc', $site, 'orderdefaults.txt');
my $order_defaults_file_bak = $order_defaults_file . '.bak';

if (-e $order_defaults_file) {
  rename($order_defaults_file, $order_defaults_file_bak);  
}
unlink $order_defaults_file;
ok(!-e $order_defaults_file, 'order defaults file does not exist');
is(IBEX::OE::load_order_defaults(), 0, '0 return without root or site');
is(IBEX::OE::load_order_defaults(undef, $site), 0, '0 return without root');
is(IBEX::OE::load_order_defaults($root, undef), 0, '0 return without site');
is(IBEX::OE::load_order_defaults($root, $site), 0, '0 return without file');

my @test_defaults = (
  ['record1', 'name1', 'charge_codes1', 'maxlen1', 'js1', 'type:type_options', 'prio1', 'dis_site01', 'display_once', 'gender_defaults'],
);

open my $f, '>', $order_defaults_file;
print $f join("\n", map { join("|", @{$_}) } @test_defaults);
close $f;

my $ret = IBEX::OE::load_order_defaults($root, $site);
is(keys %{$ret}, @test_defaults, 'Got expected number of order defaults');
ok((exists $ret->{$test_defaults[0]->[0]} && ref $ret->{$test_defaults[0]->[0]} eq ref{}), 'Got expected return for load_order_defaults');

if (-e $order_defaults_file_bak) {
  rename($order_defaults_file_bak, $order_defaults_file);
}

# Test time_elapsed
my @test_times = (
  [undef,      undef,            undef,            '0'],
  ['days',     undef,            undef,            '0'],
  ['days',     1,                undef,            '0'],
  ['days',     undef,            1,                '0'],
  [undef,      1,                1,                '0'],
  [undef,      1,                undef,            '0'],
  ['days',     '20120430235959', '20120431235959', '0'],
  ['days',     '20120431235959', '20120430235959', '0'],  
  ['days',     '20120429235959', '20120430235959', '1'], 
  ['hours',    '20120429235959', '20120430235959', '24'], 
  ['minutes',  '20120429235959', '20120430235959', '1440'],     
  ['seconds',  '20120429235959', '20120430235959', '86400'], 
  ['years',    '20120429235959', '20120430235959', ''],   
);

foreach my $test (@test_times) {
  my @args = @{$test}[0..2];
  my $expected = $test->[3];
  is(IBEX::OE::time_elapsed(@args), $expected, 'Expected val from time_elapsed(' . join(',', @args) . ')');
}

# Test failures from load_query_defaults
is(IBEX::OE::load_query_defaults(), undef, 'undef return from load_query_defaults without site and db');
is(IBEX::OE::load_query_defaults(undef, $DB), undef, 'undef return from load_query_defaults without site');
is(IBEX::OE::load_query_defaults($site), undef, 'undef return from load_query_defaults without db');
ok(IBEX::OE::load_query_defaults($site, $DB), 'Success return from load_query_defaults with proper params');

# Test failures from load_query_info
is(IBEX::OE::load_query_info(), undef, 'undef return from load_query_info without site and db');
is(IBEX::OE::load_query_info(undef, $DB), undef, 'undef return from load_query_info without site');
is(IBEX::OE::load_query_info($site), undef, 'undef return from load_query_info without db');
ok(IBEX::OE::load_query_info($site, $DB, undef, 1), 'Success return from load_query_info with proper params');

# Test failures from update_order_indicators
is(IBEX::OE::update_order_indicators(), 0, '0 return from update_order_indicators without ibex and site and interfaces');
is(IBEX::OE::update_order_indicators($t), 0, '0 return from update_order_indicators without site and interfaces');
is(IBEX::OE::update_order_indicators(undef, $site), 0, '0 return from update_order_indicators without ibex and interfaces');
is(IBEX::OE::update_order_indicators(undef, undef, 1), 0, '0 return from update_order_indicators without ibex and site');
is(IBEX::OE::update_order_indicators(undef, $site, 1), 0, '0 return from update_order_indicators without ibex');
is(IBEX::OE::update_order_indicators($t, undef, 1), 0, '0 return from update_order_indicators without site');
is(IBEX::OE::update_order_indicators($t, $site), 0, '0 return from update_order_indicators without interfaces');

sub cleanup {
  if ($debug_file =~ /\S/ && -e $debug_file) {
    ok(unlink($debug_file), 'Removed test debug file');
  }
  if (@test_instructions) {
    foreach my $instruction (@test_instructions) {
      $DB->execute('DELETE FROM query_info WHERE site=? AND mnemonic=?', $instruction->{'site'}, $instruction->{'mnemonic'});   
    }
  }
  if (@test_restricted) {
    foreach my $restricted (@test_restricted) {
      $DB->execute('DELETE FROM query_restricted_codeset WHERE site=? AND mnemonic=?', $restricted->{'site'}, $restricted->{'mnemonic'});   
    }    
  }
}
