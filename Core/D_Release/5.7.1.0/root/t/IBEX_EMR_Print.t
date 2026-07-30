# Automated tests for IBEX::EMR::Print

use strict;

use Test::More qw(no_plan);
use_ok('IBEX::DB');
use_ok('IBEX::AUTH');
use_ok('IBEX::EMR');
use_ok('IBEX::EMR::Print') or die 'Cannot use the IBEX::EMR::Print module';
use_ok('IBEX::Print_settings');
use_ok('IBEX::Print_settings::Admin');
use_ok('IBEX::EMR::Print::Font_constants');
use_ok('IBEX::Time');
use_ok('IBEX::OrgOptions');
use_ok('TestMethods');

require_ok('lib34.ibx');

END{ cleanup(); }
$SIG{INT}   = sub { exit; };
$SIG{BREAK} = sub { exit; };
$SIG{TERM}  = sub { exit; };

our %charts;

my $site = 255;
my $user = {'num' => 1};
my $idb = IBEX::DB->create();
my $root = get_root();

$IBEX::AUTH::USER_SITE = $site;

my $orig_org = $idb->select_row("select * from org where site=$site");
my $orig_prtset = $orig_org->{'prtset'};
my $orig_opts = $orig_org->{'opts'};
my $orig_nctcs = $orig_org->{'nctcs'};

substr($orig_opts, IBEX::OrgOptions::LOG_CHART_VIEWS(), 1, 'Y');
set_field('org', "site=$site", 'opts', $orig_opts);

my $site1_prtset = $idb->select_row("select prtset from org where site=1")->{'prtset'};
my $test_prtset = substr($orig_prtset,0,2).(substr($site1_prtset,2,1) eq 'Y' ? 'N' : 'Y').substr($orig_prtset,3);
set_field('org', "site=$site", 'prtset', $test_prtset);
set_field('org', "site=$site", 'nctcs', $site);

my $formats = $idb->select_row("SELECT TOP 1 short_date_fmt, long_date_fmt FROM drs WHERE site=?", $site);
set_field('drs', "site=$site", 'short_date_fmt', '');
set_field('drs', "site=$site", 'long_date_fmt', '');

my $print_obj = IBEX::EMR::Print->new();
isnt(ref $print_obj, 'IBEX::EMR::Print', 'Could not create an object with no parameters');
is(IBEX::EMR::Print::get_last_error(), IBEX::EMR::INVALID_PARAMS(), 'Proper error returned with no parameters');

$print_obj = IBEX::EMR::Print->new($idb, '');
isnt(ref $print_obj, 'IBEX::EMR::Print', 'Could not create an object with invalid site');

$print_obj = IBEX::EMR::Print->new($idb, 'a');
isnt(ref $print_obj, 'IBEX::EMR::Print', 'Could not create an object with invalid site');

$print_obj = IBEX::EMR::Print->new($idb, 3000);
isnt(ref $print_obj, 'IBEX::EMR::Print', 'Could not create an object with invalid site');

$print_obj = IBEX::EMR::Print->new($idb, 256);
isnt(ref $print_obj, 'IBEX::EMR::Print', 'Could not create an object with invalid site');

$print_obj = IBEX::EMR::Print->new($idb, $site, []);
isnt(ref $print_obj, 'IBEX::EMR::Print', 'Could not create an object with invalid user');

$print_obj = IBEX::EMR::Print->new($idb, $site, 1);
isnt(ref $print_obj, 'IBEX::EMR::Print', 'Could not create an object with invalid user');

$print_obj = IBEX::EMR::Print->new($idb, $site, '');
isnt(ref $print_obj, 'IBEX::EMR::Print', 'Could not create an object with invalid user');

$print_obj = IBEX::EMR::Print->new($idb, $site, $user, 1);
isnt(ref $print_obj, 'IBEX::EMR::Print', 'Could not create an object with invalid options');

$print_obj = IBEX::EMR::Print->new($idb, $site, $user, {'patient_site' => 's'});
isnt(ref $print_obj, 'IBEX::EMR::Print', 'Could not create an object with invalid options');

$print_obj = IBEX::EMR::Print->new($idb, $site, $user, {'patient_site' => 256});
isnt(ref $print_obj, 'IBEX::EMR::Print', 'Could not create an object with invalid options');

$print_obj = IBEX::EMR::Print->new('s', $site, $user);
isnt(ref $print_obj, 'IBEX::EMR::Print', 'Could not create an object with invalid db handle');

$print_obj = IBEX::EMR::Print->new({}, $site, $user);
isnt(ref $print_obj, 'IBEX::EMR::Print', 'Could not create an object with invalid db handle');

$print_obj = IBEX::EMR::Print->new($idb, $site, $user);
is(ref $print_obj, 'IBEX::EMR::Print', 'Could create object with valid db, site, and user');

$print_obj = IBEX::EMR::Print->new($idb, $site, $user, {'patient_site' => $site});
is(ref $print_obj, 'IBEX::EMR::Print', 'Could create object with valid db, site, user, and options');

$print_obj = IBEX::EMR::Print->new($idb, $site, $user, {'random' => 1});
is(ref $print_obj, 'IBEX::EMR::Print', 'Could create object with valid db, site, user, and options (without patient_site)');

$print_obj = IBEX::EMR::Print->new($idb, $site, $user, undef);
is(ref $print_obj, 'IBEX::EMR::Print', 'Could create object with valid db, site, and user');
my $org = $print_obj->get_org;

$print_obj->set_org($site);
is_deeply($print_obj->get_org, $org, 'org is automatically set to patient site');

my $fake_inits = 'faker';
$print_obj->set_orig_prep($fake_inits);
like($print_obj->get_orig_prep, qr/$fake_inits$/, 'Preparation line contains user initials when OO');
is(IBEX::EMR::Print::get_orig_prep(), $print_obj->get_orig_prep, 'OO and non-OO preparation lines match');

$fake_inits = 'faker2';
IBEX::EMR::Print::set_orig_prep($fake_inits);
like(IBEX::EMR::Print::get_orig_prep(), qr/$fake_inits$/, 'Preparation line contains user initials when non-OO');
isnt(IBEX::EMR::Print::get_orig_prep(), $print_obj->get_orig_prep, 'Non-OO preparation line does not set OO');

$print_obj->set_page_footer($root, $site);
ok(exists $print_obj->{'page_footer'}, 'Page footer exists');
is(IBEX::EMR::Print::get_page_footer(), $print_obj->get_page_footer, 'OO and non-OO page footers match');

# Test audit_view
my $type = 'P';
my $ibex = '20101008020403';
my $TRXDAY = ( localtime )[6];
IBEX::EMR::Print::audit_view($type, $idb, $site, $user->{'num'}, $ibex);
my $res = $idb->select_row("SELECT TOP 1 * FROM vue WHERE ibex='$ibex' ORDER BY vuedate DESC");
ok(keys(%{$res}), 'audit_view inserted a record');
is($res->{'type'}, $type, 'Got expected type result back from vue');
is($res->{'vueday'}, $TRXDAY, 'Got expected date back from vue');
is($res->{'usr'}, $user->{'num'}, 'Got expected user number back from vue');
$idb->execute("DELETE FROM vue WHERE ibex='$ibex' AND site=$site");

my @all_pats;
while (my $res = $idb->select_rows("SELECT ibex FROM pat WHERE site=$site AND ibex<'20500101000000'")) {
  my $emr = IBEX::EMR->new($site, $res->{'ibex'});
  next if !defined $emr;
  next unless -s $emr->{'emr_file'};
  push @all_pats, $res->{'ibex'};
}

my @hst_pats;
while (my $res = $idb->select_rows("SELECT top 50 ibex FROM hst WHERE site=$site AND ibex<'20500101000000' ORDER BY ibex DESC")) {
  my $emr = IBEX::EMR->new($site, $res->{'ibex'});
  next if !defined $emr;
  next unless -s $emr->{'emr_file'};
  push @hst_pats, $res->{'ibex'};
}

$print_obj->set_print_settings_site(1); ## we'll use site 1, which has settings
my $res = $idb->select_row('select prtset from org where site = 1');
is_deeply($print_obj->get_print_settings(), IBEX::Print_settings->new($res->{'prtset'}), 'print settings properly set to different site');

my $prt_set_obj = IBEX::Print_settings::Admin->new($test_prtset);
my @line_lengths = ('a', 76);##a bad line length and a good one

my $font_obj = IBEX::EMR::Print::Font_constants::set_postscript_fonts();

# Test format_date
my $ibex;
foreach(@all_pats) {
  store_chart($_, $site);
  if ($print_obj->load_pat($_) && IBEX::Time::is_sane_date($_)) {
    $ibex = $_;
    last;
  }
}
my $match = substr($ibex, 0, 8) . '101010';
my $other_ibex = IBEX::Time::add_days(10, $ibex) . '59';
my @dates = (
  ['0',         undef],
  [$ibex,       IBEX::Time::date2str($ibex)],
  [$match,      IBEX::Time::short_time($match)],
  [$other_ibex, IBEX::Time::date2str($other_ibex)],
);

my $view_obj = $print_obj->{'view_obj'};
foreach(@dates) {
  is($view_obj->format_date($_->[0]), $_->[1], 'Got expected result from format_date');
}

# Test margin routines
$view_obj->set_max_margins('51515151');
my %max_margins = (
  _patient_chart_view::TOP_MARGIN()    => 20,
  _patient_chart_view::BOTTOM_MARGIN() => 20,
  _patient_chart_view::LEFT_MARGIN()   => 20,
  _patient_chart_view::RIGHT_MARGIN()  => 50,
);
foreach(keys(%max_margins)) {
  is(length($view_obj->get_margin_indent($_)), $max_margins{$_}, "Set and retrieved expected $_ margin");
}

my %margins = (
  _patient_chart_view::TOP_MARGIN()    => 10,
  _patient_chart_view::BOTTOM_MARGIN() => 12,
  _patient_chart_view::LEFT_MARGIN()   => 14,
  _patient_chart_view::RIGHT_MARGIN()  => 16,
);
my $margin = '10121416';
$view_obj->set_max_margins($margin);
foreach(keys(%max_margins)) {
  is($view_obj->get_max_margins($_), $margins{$_}, "Set and retrieved expected $_ margin");
}
is(join('', $view_obj->get_max_margins()), $margin, "Got expected margin list from get_max_margins()");

# Test reset routines and associated routines
$view_obj->{'shown_users'} = {843 => 1};
$view_obj->{'prts'} = [{},{},{}];
is($view_obj->get_lines(), 0, "get_lines() returned 0 lines");
$view_obj->reset_lines();
is(keys(%{$view_obj->{'shown_users'}}), 0, "reset_lines() cleared shown_users");
is(@{$view_obj->{'prts'}}, 0, "reset_lines() cleared prts");
is($view_obj->get_lines(), 0, "get_lines() returned 0 lines");
$view_obj->{'prts'} = [undef];
is($view_obj->get_lines(), 0, "get_lines() returned 0 lines");
$view_obj->{'prts'} = [{'data' => 1}];
is($view_obj->get_lines(), 1, "get_lines() returned 1 line");
$view_obj->reset_lines();

$view_obj->{'pages'} = 100;
is($view_obj->increment_pages(), 101, "Page number incremented by increment_pages()");
is($view_obj->get_page_number(), 101, "Page number retrieved by get_page_number()");
$view_obj->reset_pages();
is($view_obj->get_page_number(), 0, "Page number reset by reset_pages, and retrieved by get_page_number()");

# Test ordering routines
$view_obj->set_chrono_by_entrytime();
is($view_obj->{'chrono'}, IBEX::EMR::USER_TIME(), 'Chronological by user-entered time set');
$view_obj->set_chrono_by_systemtime();
is($view_obj->{'chrono'}, IBEX::EMR::SYS_TIME(), 'Chronological by system time set');

# org testing
$view_obj->set_org($org);
is_deeply($view_obj->get_org(), $org, 'org is set in $view_obj');
is($view_obj->get_org('site'), $org->{'site'}, 'Can retrieve specific column value through get_org');

# User display testing
my $line = {'user' => $user->{'num'}};
my $drs_res = $idb->select_row("SELECT * FROM drs WHERE num=?", $line->{'user'});
my $inits = $drs_res->{'init'};
my $username = $drs_res->{'first'} . ' ' . $drs_res->{'last'};

my $users = {
  843  => {'init' => 'RPR',  'name' => 'Ray Rarey'},
  2000 => {'init' => 'WTF',  'name' => 'WTF is this'},
  900  => {                  'name' => 'Mr. No initials'},
  100  => {'init' => 'JK',   'name' => 'Janet Klepic'},
  101  => {'init' => 'TAN',  'name' => 'Nurse Terry'},
  102  => {'init' => 'YD',   'name' => 'Your Doctor'},
  $user->{'num'} => {'init' => $inits, 'name' => $username},
};

my $shown_users = {
  843  => 1,  2000 => 1,  900  => 1,  0    => 1,
  ' '  => 1,  ''   => 1,  1    => 1,  2    => 1,
  100  => 1,  101  => 1,  102  => 1,
};

$view_obj->{'users'} = {};
$view_obj->{'shown_users'} = {};

$view_obj->add_user_key();

$view_obj->{'users'} = $users;
$view_obj->{'shown_users'} = $shown_users;
my $expected = join(' ', map { $_->{'init'} . '=' . $_->{'name'} } sort { lc $a->{'init'} cmp lc $b->{'init'} } grep { $_->{'init'} =~ /\S/ } values(%{$users}));
my $actual = join(' ', $view_obj->get_user_key());
is($actual, $expected, "Got expected initials=name values from get_user_key()");

$view_obj->add_user_key();
$view_obj->{'org_opts'}->{'grid'}->{IBEX::OrgOptions::TRIAGE_DAY_TIMESTAMP()} = IBEX::OrgOptions::TIMESTAMP_NEVER();
my $match = join('', $view_obj->{'prts'}->[-2]->{'data'}, $view_obj->{'prts'}->[-1]->{'data'});
$match =~ s/^\s+//;
$match =~ s/\s+$//;
$match =~ tr/ //s;
like($match, qr/\Q$expected/, "Found expected user key lines added to print");

my $entry_timestamp = $ibex;
my $update_timestamp = IBEX::Time::add_minutes(10, $ibex);

my @tests = (
  {'inputs' => [$entry_timestamp, {'user' => 1, 'inactive_time' => $update_timestamp, 'inactive_user' => 843}], 'expected' => IBEX::Time::date2str($entry_timestamp) . ' ' . $users->{1}->{'init'} . ' Updated: ' . IBEX::Time::short_time($update_timestamp) . ' ' . $users->{843}->{'init'}},
  {'inputs' => [$entry_timestamp, {'user' => 0}],                         'expected' => IBEX::Time::date2str($entry_timestamp)},
  {'inputs' => [$entry_timestamp, {'user' => 1, 'inactive_time' => $update_timestamp}],      'expected' => IBEX::Time::date2str($entry_timestamp) . ' ' . $users->{1}->{'init'} . ' Updated: ' . IBEX::Time::short_time($update_timestamp)},
);

foreach(@tests) {
  is($view_obj->init_time_stamp(@{$_->{'inputs'}}), $_->{'expected'}, "Got expected result from init_time_stamp()");
}

# Test get_setting, check_med_rec and should_print_med_rec
delete $view_obj->{'output_settings'}->{IBEX::EMR::Print::MED_RECON()};
is($view_obj->get_setting(IBEX::EMR::Print::MED_RECON()), undef, 'undef received from get_setting without setting existence');

$view_obj->{'format_type'} = 'N';
is($view_obj->get_setting(IBEX::EMR::Print::SHOW_DELETED()), IBEX::Print_settings::NO(), 'NO received for SHOW_DELETED when not postscript');

$view_obj->{'format_type'} = 'P';
is($view_obj->get_setting(IBEX::EMR::Print::SHOW_DELETED()), undef, 'undef received for SHOW_DELETED when postscript but not set');

$view_obj->{'output_settings'}->{IBEX::EMR::Print::SHOW_DELETED()} = 2;
$view_obj->{'print_settings'}->{'grid'}->{2} = IBEX::Print_settings::YES();
is($view_obj->get_setting(IBEX::EMR::Print::SHOW_DELETED()), IBEX::Print_settings::YES(), 'YES received for SHOW_DELETED when postscript and set');

$view_obj->{'format_type'} = 'N';
is($view_obj->get_setting(IBEX::EMR::Print::SHOW_DELETED()), IBEX::Print_settings::NO(), 'NO received for SHOW_DELETED when not postscript and set');

$view_obj->{'output_settings'}->{IBEX::EMR::Print::MED_RECON()}  = 71;
$view_obj->{'print_settings'}->{'grid'}->{71} = IBEX::Print_settings::NO();
is($view_obj->get_setting(IBEX::EMR::Print::MED_RECON()), IBEX::Print_settings::NO(), 'NO received for MED_RECON when not set');

my $emr = IBEX::EMR->new($site, $ibex, {'idb' => $idb});
delete $emr->{'nct_nums'}->{IBEX::EMR::NCT_MED_REC()};
foreach(@{$emr->{'emr_lines'}}) {
  if ($_->{'nct'} == IBEX::EMR::NCT_MED_REC()) {
    $_ = undef;
  }
}
$view_obj->{'emr'} = $emr;

ok(!$view_obj->check_med_rec(), "view_obj->check_med_rec() returned expected (false) result");
ok(!$print_obj->check_med_rec(), "print_obj->check_med_rec() returned expected (false) result");
ok(!$view_obj->should_print_med_rec(), "view_obj->should_print_med_rec() returned expected (false) result");

$view_obj->{'print_settings'}->{'grid'}->{71} = IBEX::Print_settings::YES();
is($view_obj->get_setting(IBEX::EMR::Print::MED_RECON()), IBEX::Print_settings::YES(), 'YES received for MED_RECON when set');
ok(!$view_obj->should_print_med_rec(), "view_obj->should_print_med_rec() returned expected (false) result");

$emr->add_new_lines({
  'nct'       => IBEX::EMR::NCT_MED_REC(),
  'data'      => 'Reconciliation performed',
  'section'   => 'Medication',
  'part'      => 'Reconciliation',
  'sys_time'  => IBEX::Time::timestamp(),
  'user_time' => IBEX::Time::timestamp(),
});
$emr->{'nct_nums'}->{IBEX::EMR::NCT_MED_REC()} = 1;

ok($view_obj->check_med_rec(), "view_obj->check_med_rec() returned expected (true) result");
ok($print_obj->check_med_rec(), "print_obj->check_med_rec() returned expected (true) result");
ok($view_obj->should_print_med_rec(), "view_obj->should_print_med_rec() returned expected (true) result");

# Test should_show_date
ok(!$view_obj->should_show_date(), 'should_show_date returned false');
$view_obj->{'output_settings'}->{IBEX::EMR::Print::TIME_PERSON()} = 1;
$view_obj->{'print_settings'}->{'grid'}->{1} = IBEX::Print_settings::SYS_TIME();
ok($view_obj->should_show_date(), 'should_show_date returned true');
$view_obj->{'print_settings'}->{'grid'}->{1} = IBEX::Print_settings::USER_TIME();
ok($view_obj->should_show_date(), 'should_show_date returned true');
$view_obj->{'print_settings'}->{'grid'}->{1} = 'F';
ok(!$view_obj->should_show_date(), 'should_show_date returned false');

# Test entry_audit_display
my $sys_time = IBEX::Time::subtract_days(10) . substr(IBEX::Time::timestamp(), -2);
my $sys_time_print = IBEX::Time::date2str($sys_time);
my $user_time = IBEX::Time::timestamp();
my $user_date_print = IBEX::Time::date2str($user_time);
my $user_time_print = substr ( $user_date_print, -5 );

$view_obj->{'date_index'} = undef;
is($view_obj->entry_audit_display(), undef, 'No return from entry_audit_display without params');
is($view_obj->entry_audit_display($line), undef, 'No return from entry_audit_display without date_index');

$view_obj->{'date_index'} = IBEX::EMR::SYS_TIME();
is($view_obj->entry_audit_display($line), undef, 'No return from entry_audit_display without line data');
$line->{'sys_time'} = 0;
is($view_obj->entry_audit_display($line), undef, 'No return from entry_audit_display without valid line data');
$line->{'sys_time'} = $sys_time;
like($view_obj->entry_audit_display($line), qr/\s+\Q($sys_time_print\E\s+\Q$inits)/, 'Got expected return from entry_audit_display with line data');

$view_obj->{'date_index'} = IBEX::EMR::USER_TIME();
is($view_obj->entry_audit_display($line), undef, 'No return from entry_audit_display without line data');
$line->{'user_time'} = 0;
is($view_obj->entry_audit_display($line), undef, 'No return from entry_audit_display without valid line data');
$line->{'user_time'} = 1;
$line->{'user'} = -$line->{'user'};
is($view_obj->entry_audit_display($line), undef, 'No return from entry_audit_display without valid line data');
$line->{'user'} = -$line->{'user'};
$line->{'user_time'} = $user_time;

my $save_ibex = $view_obj->{'pat'}->{'ibex'};
$view_obj->{'pat'}->{'ibex'} = IBEX::Time::subtract_minutes(1, $user_time);
$view_obj->{'org_opts'}->{'grid'}->{IBEX::OrgOptions::TRIAGE_DAY_TIMESTAMP()} = IBEX::OrgOptions::TIMESTAMP_ALWAYS();
like($view_obj->entry_audit_display($line), qr/\s+\Q($user_date_print\E\s+\Q$inits)/, 'Date-time/init return from entry_audit_display with line data - force long ALWAYS for triage 1 minute ago');
$view_obj->{'org_opts'}->{'grid'}->{IBEX::OrgOptions::TRIAGE_DAY_TIMESTAMP()} = IBEX::OrgOptions::TIMESTAMP_NEVER();
like($view_obj->entry_audit_display($line), qr/\s+\Q($user_time_print\E\s+\Q$inits)/, 'Time/init return from entry_audit_display with line data - force long NEVER for triage 1 minute ago');
$view_obj->{'pat'}->{'ibex'} = IBEX::Time::subtract_days(1, $user_time);
like($view_obj->entry_audit_display($line), qr/\s+\Q($user_date_print\E\s+\Q$inits)/, 'Date-time/init return from entry_audit_display with line data for triage 1 day ago');
$view_obj->{'pat'}->{'ibex'} = IBEX::Time::subtract_days(1000, $user_time);
like($view_obj->entry_audit_display($line), qr/\s+\Q($user_date_print\E\s+\Q$inits)/, 'Date-time/init return from entry_audit_display with line data for triage 1000 days ago');
like($view_obj->entry_audit_display($line, 'foo', 'bar'), qr/foo\s+\Q($user_date_print\E\s+\Q$inits)bar/, 'Date-time/init return from entry_audit_display with line data and full markup');
like($view_obj->entry_audit_display($line, 'foo'), qr/\Q($user_date_print\E\s+\Q$inits)/, 'Date-time/init return from entry_audit_display with line data and partial markup');
$view_obj->{'pat'}->{'ibex'} = $save_ibex;

# Test get_triage_order
my $triage_order_file = $root . '\\inc\\' . $site . '\\triageorder.txt';
my $triage_order_file_backup;
if (-e $triage_order_file) {
  $triage_order_file_backup = $triage_order_file . '.bak';
  rename($triage_order_file, $triage_order_file_backup);
}
is($view_obj->get_triage_order(), undef, 'get_triage_order() returned undef without triage order file');
my $content = 'Triage order content';
open my $f, '>', $triage_order_file;
print $f $content;
close $f;
like($view_obj->get_triage_order(), qr/\s+\Q$content\E\n/, 'get_triage_order() returned expected content');
unlink $triage_order_file;
rename($triage_order_file_backup, $triage_order_file) if $triage_order_file_backup;

# Test set_page_footer
my $page_footer_file = $root . '\\inc\\' . $site . '\\pfooter.txt';
my $page_footer_file_backup;
if (-e $page_footer_file) {
  $page_footer_file_backup = $page_footer_file . '.bak';
  rename($page_footer_file, $page_footer_file_backup);
}
$IBEX::EMR::Print::page_footer = '';
IBEX::EMR::Print::set_page_footer($root, $site);
is($IBEX::EMR::Print::page_footer, '', 'page_footer package variable not set');
my $content = 'Triage order content';
open my $f, '>', $page_footer_file;
print $f $content;
close $f;
IBEX::EMR::Print::set_page_footer($root, $site);
is($IBEX::EMR::Print::page_footer, $content, 'page_footer package variable set with correct content');
$print_obj->set_page_footer($root, $site);
is($print_obj->{'page_footer'}, $content, 'page_footer object attribute set with correct content');
unlink $page_footer_file;
rename($page_footer_file_backup, $page_footer_file) if $page_footer_file_backup;

## Test make_table
#my @make_table_tests = (
#  ['a=b&c=d',        'a=bc=d'],
#  ['^G=a&c=d',       '^G=ac=d'],
#  ['^G=a&^g=c',      '^G=a^g=c^G='],
#  ['^G=a&^g=c&h=i',  '^G=a^g=c^G='],
#  ['^G=a&^g=c&^G=d', '^G=a^g=c^G=d'],
#);
#
#foreach(@make_table_tests) {
#  is(join('', _patient_chart_view::make_table($_->[0])), $_->[1], 'Got expected return from make_table');
#}

# Test log_chart_print
my $chart = IBEX::EMR->new($view_obj->{'org'}->{'site'}, $view_obj->get_patient_field('ibex'))->{'emr_file'};
my $orig_lines = chart_lines($chart)->{'total_lines'};
$print_obj->log_chart_print();

my $ret = chart_lines($chart);
is($ret->{'total_lines'}, ($orig_lines + 1), 'Added a line');
like($ret->{'last_line'}->{'part'}, qr/CHART PRINT/, 'New line is a chart print line');
unlike("$ret->{'last_line'}->{'data'}", qr/by text interface/, 'New line is not attributed to interface');

$print_obj->log_chart_print([]);
my $ret = chart_lines($chart);
is($ret->{'total_lines'}, ($orig_lines + 2), 'Added a line');
like($ret->{'last_line'}->{'part'}, qr/CHART PRINT/, 'New line is a chart print line');
unlike("$ret->{'last_line'}->{'data'}", qr/by text interface/, 'New line is not attributed to interface');

my $orig = substr($print_obj->{'org'}->{'opts'},221,1);
substr($print_obj->{'org'}->{'opts'},221,1,'N');
$print_obj->log_chart_print({});
my $ret = chart_lines($chart);
is($ret->{'total_lines'}, ($orig_lines + 3), 'Added a line');
like($ret->{'last_line'}->{'part'}, qr/CHART PRINT/, 'New line is a chart print line');
unlike("$ret->{'last_line'}->{'data'}", qr/by text interface/, 'New line is not attributed to interface');

$print_obj->log_chart_print({'interface' => 1});
my $ret = chart_lines($chart);
is($ret->{'total_lines'}, ($orig_lines + 4), 'Added a line');
like($ret->{'last_line'}->{'part'}, qr/CHART PRINT/, 'New line is a chart print line');
like($ret->{'last_line'}->{'data'}, qr/by text interface/, 'New line is attributed to interface');

$idb->execute("DELETE FROM vue WHERE ibex='$ibex' AND site=$site");
substr($print_obj->{'org'}->{'opts'},221,1,'Y');
$print_obj->log_chart_print({'print_preview' => 1});
my $ret = chart_lines($chart);
is($ret->{'total_lines'}, ($orig_lines + 5), 'Added a line');
like($ret->{'last_line'}->{'part'}, qr/CHART VIEW/, 'New line is a chart view line');

my $res = $idb->select_row("SELECT TOP 1 * FROM vue WHERE ibex='$ibex' ORDER BY vuedate DESC");
ok(keys(%{$res}), "vue record inserted by log_chart_print");
is($res->{'type'}, 'W', "Got expected type result back from vue");
is($res->{'vueday'}, $TRXDAY, "Got expected date back from vue");
is($res->{'usr'}, $print_obj->{'user'}->{'num'}, "Got expected user number back from vue");
$idb->execute("DELETE FROM vue WHERE ibex='$ibex' AND site=$site");

$print_obj->log_chart_print({'print_preview' => 1, 'current_site_name' => 'Test Site'});
my $ret = chart_lines($chart);
is($ret->{'total_lines'}, ($orig_lines + 6), 'Added a line');
like($ret->{'last_line'}->{'part'}, qr/CHART VIEW/, 'New line is a chart view line');
unlike("$ret->{'last_line'}->{'data'}", qr/.+/, 'New line has no content in data');

$print_obj->log_chart_print({'print_preview' => 1, 'user_name' => 'Foo'});
my $ret = chart_lines($chart);
is($ret->{'total_lines'}, ($orig_lines + 7), 'Added a line');
like($ret->{'last_line'}->{'part'}, qr/CHART VIEW/, 'New line is a chart view line');
unlike("$ret->{'last_line'}->{'data'}", qr/.+/, 'New line has no content in data');

$print_obj->log_chart_print({'print_preview' => 1, 'current_site_name' => 'Test Site', 'user_name' => 'Foo'});
my $ret = chart_lines($chart);
is($ret->{'total_lines'}, ($orig_lines + 8), 'Added a line');
like($ret->{'last_line'}->{'part'}, qr/CHART VIEW/, 'New line is a chart view line');
like($ret->{'last_line'}->{'data'}, qr/\QFoo (Test Site)/, 'New line has user name and site name in data');

substr($print_obj->{'org'}->{'opts'},221,1,$orig);

# Test section_header
my $heading_date = IBEX::Time::timestamp();
my $heading_date_print = IBEX::Time::date2str($heading_date);
$view_obj->{'prts'} = [];
$view_obj->{'format_type'} = 'N';

my $line = {'sys_time' => $heading_date, 'user_time' => $heading_date, 'user' => 1};

$view_obj->section_header('Section 1', 0, 1, $heading_date, $line);
is(@{$view_obj->{'prts'}}, 1, 'Only one line was added to prts');
like($view_obj->{'prts'}->[0]->{'data'}, qr/Section 1/, 'Section header printed');
ok($view_obj->{'prts'}->[0]->{'section_header'}, 'section_header flag set');

$view_obj->{'prts'} = [];
$view_obj->section_header('Section 1', 1, 1, $heading_date, $line);
is(@{$view_obj->{'prts'}}, 2, 'Two lines were added to prts');
like($view_obj->{'prts'}->[1]->{'data'}, qr/Section 1/, 'Section header printed');
ok($view_obj->{'prts'}->[1]->{'section_header'}, 'section_header flag set');

$view_obj->{'pat'}->{'ibex'} = $user_time - 10;
$view_obj->{'org_opts'}->{'grid'}->{IBEX::OrgOptions::TRIAGE_DAY_TIMESTAMP()} = IBEX::OrgOptions::TIMESTAMP_ALWAYS();
$view_obj->{'prts'} = [];
$view_obj->{'format_type'} = 'P';
$view_obj->section_header('Section 1', 0, 1, $heading_date, $line);
is(@{$view_obj->{'prts'}}, 2, 'Two lines were added to prts');
like($view_obj->{'prts'}->[1]->{'data'}, qr/Section 1/, 'Section header printed');
ok($view_obj->{'prts'}->[1]->{'section_header'}, 'section_header flag set');
like($view_obj->{'prts'}->[1]->{'data'}, qr/\Q($heading_date_print $inits\)/, 'Entry audit display content present');

$view_obj->{'prts'} = [];
$view_obj->section_header('Section 1', 0, IBEX::EMR::NCT_KNOWN_ALLERGY(), $heading_date, $line);
is(@{$view_obj->{'prts'}}, 2, 'Two lines were added to prts');
like($view_obj->{'prts'}->[1]->{'data'}, qr/Section 1/, 'Section header printed');
ok($view_obj->{'prts'}->[1]->{'section_header'}, 'section_header flag set');
$view_obj->{'pat'}->{'ibex'} = $save_ibex;

$view_obj->{'prts'} = [];
$view_obj->section_header('Section 1', 0, IBEX::EMR::NCT_KNOWN_ALLERGY(), undef, $line);
is(@{$view_obj->{'prts'}}, 2, 'Two lines were added to prts');
like($view_obj->{'prts'}->[1]->{'data'}, qr/Section 1/, 'Section header printed');
ok($view_obj->{'prts'}->[1]->{'section_header'}, 'section_header flag set');

# Test set_line
$view_obj->{'prts'} = [];
$view_obj->set_line(0, "New line");
is($view_obj->{'prts'}->[0]->{'data'}, 'New line', 'New line set at position 0');
$view_obj->set_line(0, "New line 2");
is($view_obj->{'prts'}->[0]->{'data'}, 'New line 2', 'New line set at position 0');
$view_obj->set_line(1, "New line 3");
is($view_obj->{'prts'}->[1]->{'data'}, 'New line 3', 'New line set at position 1');

# Test prepend_line;
$view_obj->{'prts'} = [];
$view_obj->prepend_line("New line");
is($view_obj->{'prts'}->[0]->{'data'}, 'New line', 'New line prepended');

$view_obj->prepend_line("New line 2");
is($view_obj->{'prts'}->[0]->{'data'}, 'New line 2', 'New line prepended');
is($view_obj->{'prts'}->[1]->{'data'}, 'New line', 'Original line moved down');

$view_obj->prepend_line("New line 3", 1);
is($view_obj->{'prts'}->[0]->{'data'}, 'New line 3', 'New line prepended');
ok($view_obj->{'prts'}->[0]->{'bold'}, 'Bold flag set for prepended line');

$view_obj->prepend_line("New line 3.1", 'Y');
is($view_obj->{'prts'}->[0]->{'data'}, 'New line 3.1', 'New line prepended');
ok($view_obj->{'prts'}->[0]->{'bold'}, 'Bold flag set for prepended line');

$view_obj->prepend_line("New line 3.2", 'N');
is($view_obj->{'prts'}->[0]->{'data'}, 'New line 3.2', 'New line prepended');
ok(!$view_obj->{'prts'}->[0]->{'bold'}, 'Bold flag not set for prepended line');

$view_obj->prepend_line("New line 3.3", 0);
is($view_obj->{'prts'}->[0]->{'data'}, 'New line 3.3', 'New line prepended');
ok(!$view_obj->{'prts'}->[0]->{'bold'}, 'Bold flag not set for prepended line');

$view_obj->prepend_line("New line 3.4", 'F');
is($view_obj->{'prts'}->[0]->{'data'}, 'New line 3.4', 'New line prepended');
ok(!$view_obj->{'prts'}->[0]->{'bold'}, 'Bold flag not set for prepended line');
ok(!$view_obj->{'prts'}->[0]->{'normal_font'}, 'Normal font flag not set for prepended line');
is($view_obj->{'prts'}->[0]->{'font_flag'}, 'F', 'Font flag set for prepended line');

$view_obj->prepend_line("New line 4", 0, 1);
is($view_obj->{'prts'}->[0]->{'data'}, 'New line 4', 'New line prepended');
ok(!$view_obj->{'prts'}->[0]->{'bold'}, 'Bold flag not set for prepended line');
ok($view_obj->{'prts'}->[0]->{'inactive'}, 'Inactive flag set for prepended line');

$view_obj->prepend_line("New line 5", 0, 0, 1);
is($view_obj->{'prts'}->[0]->{'data'}, 'New line 5', 'New line prepended');
ok(!$view_obj->{'prts'}->[0]->{'bold'}, 'Bold flag not set for prepended line');
ok(!$view_obj->{'prts'}->[0]->{'inactive'}, 'Inactive flag not set for prepended line');
ok($view_obj->{'prts'}->[0]->{'shade'}, 'Shade flag set for prepended line');

$view_obj->prepend_line("New line 6", 0, 0, 0, 1);
is($view_obj->{'prts'}->[0]->{'data'}, 'New line 6', 'New line prepended');
ok(!$view_obj->{'prts'}->[0]->{'bold'}, 'Bold flag not set for prepended line');
ok(!$view_obj->{'prts'}->[0]->{'inactive'}, 'Inactive flag not set for prepended line');
ok(!$view_obj->{'prts'}->[0]->{'shade'}, 'Shade flag not set for prepended line');
ok($view_obj->{'prts'}->[0]->{'normal_font'}, 'Normal font flag set for prepended line');

$view_obj->prepend_line("New line 7", 0, 0, 0, 0, 1);
is($view_obj->{'prts'}->[0]->{'data'}, 'New line 7', 'New line prepended');
ok(!$view_obj->{'prts'}->[0]->{'bold'}, 'Bold flag not set for prepended line');
ok(!$view_obj->{'prts'}->[0]->{'inactive'}, 'Inactive flag not set for prepended line');
ok(!$view_obj->{'prts'}->[0]->{'shade'}, 'Shade flag not set for prepended line');
ok(!$view_obj->{'prts'}->[0]->{'normal_font'}, 'Normal font flag not set for prepended line');
ok($view_obj->{'prts'}->[0]->{'section_header'}, 'Section header flag set for prepended line');

# Do some exception load_pat testing
substr($org->{'opts'}, IBEX::OrgOptions::PS_HEADER_LOC(), 1, IBEX::OrgOptions::TOP_RIGHT());
set_field('org', "site=$site", 'opts', $org->{'opts'});
my $idb2 = IBEX::DB->create();
my (%tested_eun, %tested_weight, %tested_height);
my %org_opts_cache; # cache org data
#while (my $res = $idb->select_rows("SELECT * FROM hst WHERE site>0 ORDER by site,ibex DESC")) {
while (my $res = $idb->select_rows("SELECT * FROM hst WHERE site>0 ORDER by site,ibex DESC")) {
  my $opts;
  my $site = $res->{'site'};
  if (defined $org_opts_cache{$site}) {
    $opts = $org_opts_cache{$site};
  } else {
    $opts = $idb2->select_row("SELECT opts FROM org WHERE site=?", $site)->{'opts'};
  }
  my $new_opts = $opts;
  substr($new_opts, IBEX::OrgOptions::PS_HEADER_LOC(), 1, IBEX::OrgOptions::TOP_RIGHT());
  set_field('org', "site=$site", 'opts', $new_opts);
  my $p = IBEX::EMR::Print->new($idb2, $site, $user);
  if ($p->load_pat($res->{'ibex'})) {
    $tested_weight{($res->{'weight'} < 0 ? 'negative' : $res->{'weight'} > 0 ? 'positive' : '0')}++;
    $tested_height{($res->{'height'} > 0 ? 'positive' : '0')}++;
    $tested_eun{($res->{'eun'} =~ /\S/ ? 'yes' : 'no')}++;
  }
  set_field('org', "site=$site", 'opts', $opts);
  
  if ($res->{'eun'}) {
    ok($p->{'pat'}->{'urgency'}, "Urgency set for patient with eun");
  } else {
    ok(!$p->{'pat'}->{'urgency'}, "Urgency not set for patient without eun");
  }
  
  my $weight = $res->{'weight'};
  if ($res->{'weight'} > 0) {
    ok((grep { /Wt\/Ht: $weight Kg/ } @{$p->{'pat'}->{'_psheading'}}), "Found expected weight"),
  } elsif ($res->{'weight'} < 0) {
    $weight = sprintf('%0.1f', -$weight);
    ok((grep { /Wt\/Ht: $weight Kg \(est\.\)/ } @{$p->{'pat'}->{'_psheading'}}), "Found expected estimated weight"),
  }
  
  my $height = $res->{'height'};
  if ($res->{'height'} > 0) {
    ok((grep { /$height cm\./ } @{$p->{'pat'}->{'_psheading'}}), "Found expected height"),
  } else {
    ok((!grep { /$height cm\./ } @{$p->{'pat'}->{'_psheading'}}), "Did not find empty height"),
  }
  if (keys(%tested_eun) == 2 && keys(%tested_weight) == 3 && keys(%tested_height) == 2) {
    $idb->{'sth'}->finish();
    
    $p = IBEX::EMR::Print->new($idb2, $site, $user);
    my $wlr_type;
    *IBEX::Utils::wlr = sub { $wlr_type = $_[0] };
    $p->load_pat('11111111111111');
    is($wlr_type, 'K', 'IBEX::Utils::wlr(\'K\') called for invalid patient');
    last;
  }
}
substr($org->{'opts'}, IBEX::OrgOptions::PS_HEADER_LOC(), 1, substr($orig_opts, IBEX::OrgOptions::PS_HEADER_LOC(), 1));
set_field('org', "site=$site", 'opts', $org->{'opts'});

# Test overflow
$view_obj->{'format_type'} = 'N';
my $line = "This is a line that's not too long";
test_overflow($view_obj, $line);
test_overflow($view_obj, $line, undef, 1);

$view_obj->{'format_type'} = 'P';
$line = "Thisisalinethatiskindoflonganddo|esnothaveanyspacesorpunctuati|onwhichistotallyweird";
test_overflow($view_obj, $line, undef, undef, 60);

$line = "A B|C D E F G H I J K L M N O P Q|R S T U V W|X Y Z";
test_overflow($view_obj, $line, undef, undef, 10);

# Test paragraph_write
$line = "A B C D E F G H I J K L M N O P Q R S T|U V W X Y Z";
test_paragraph_write($view_obj, $line);

$line = "Thisisalinethatiskindoflonganddoesnothav|eanyspacesorpunctuationwhichistotallywe|ird";
test_paragraph_write($view_obj, $line);

$line = "This is a line that's not too long";
test_paragraph_write($view_obj, $line);

foreach my $ibex (@all_pats, @hst_pats) {
  next unless $print_obj->load_pat($ibex);##if we don't have a chart file, go to the next patient
  
  store_chart($ibex, $site);
  
  is($print_obj->get_patient()->{'ibex'}, $ibex, "Patient $ibex appears to have been properly set");
  my $view_obj = $print_obj->{'view_obj'};
  
  is($view_obj->get_patient_field('ibex'), $ibex, "Patient $ibex is set in view_obj");
  
  my $sql = "SELECT count(*) AS cnt FROM trx WHERE site=? AND ibex=? AND type='K' AND status='A'";
  my $images = $idb->select_row($sql, $site, $ibex)->{'cnt'};
  is(@{$view_obj->get_images()}, $images, "get_images() returned expected number of results");
  
  my $current_img = $view_obj->{'doimg'};
  if($images) {
    $view_obj->{'doimg'} = 1;
    ok($view_obj->should_print_images(), "should_print_images() returned true");
  }
  $view_obj->{'doimg'} = 0;
  ok(!$view_obj->should_print_images(), "should_print_images() returned false");
  $view_obj->{'doimg'} = $current_img;
  
  ok($view_obj->should_do_triageheader(), 'Triage header has not been done on a new view obj');
  $view_obj->mark_triageheader_complete;
  ok(!$view_obj->should_do_triageheader(), 'Triage header is properly marked as done');
  
  my $temp_file = $root . "\\temp\\emr_print_testing_$ibex.txt";
  $print_obj->set_print_file($temp_file);
  is($print_obj->get_print_file, $temp_file, 'print_file was properly set in print object');
  $view_obj->set_print_file($temp_file);
  is($view_obj->{'print_file'}, $temp_file, 'print_file was properly set in view object');
  
  open my $f, '<', $temp_file;
  my $current_fh = $view_obj->{'file_handle'};
  $view_obj->set_file_handle($f);
  is($view_obj->{'file_handle'}, $f, 'File handle was set by set_file_handle');
  close $f;
  $view_obj->set_file_handle($current_fh);
  
  $view_obj->set_font_obj($font_obj);
  is_deeply($view_obj->get_font_obj, $font_obj, 'Font constants object properly set');
  
  ok(!$print_obj->send_chart(), 'Cannot send chart without settings');
  
  my $current_hf = $view_obj->get_headerfooter_exclude();
  $view_obj->set_headerfooter_exclude(1);
  is($view_obj->get_headerfooter_exclude(), 1, 'get_headerfooter_exclude() returned expected result');
  $view_obj->set_headerfooter_exclude($current_hf);
  
  my $current_li = $view_obj->get_left_indent();
  $view_obj->set_left_indent(100);
  is($view_obj->get_left_indent(), 100, 'get_left_indent() returned expected result');
  $view_obj->set_left_indent($current_li);
  
  my $current_ps = $view_obj->get_postscript_position();
  $view_obj->set_postscript_position(5);
  is($view_obj->get_postscript_position(), 5, 'get_postscript_position() returned expected result');
  $view_obj->set_postscript_position($current_ps);
  
  foreach my $print_view (keys %{IBEX::EMR::Print::PRINT_VIEW_SETTINGS()}) {##Let's test all the print views!
    next unless substr($print_view, 0, 1) eq 's';##only test the regular print views, for now
    my $view = IBEX::EMR::Print::PRINT_VIEW_SETTINGS()->{$print_view};
    
    foreach my $yes_no (IBEX::Print_settings::YES(), IBEX::Print_settings::NO()) {
      foreach my $print_view_setting (values %{$view}) {
      
        ##Let's test all the settings for all the print views!
        $prt_set_obj->set_setting($print_view_setting, $yes_no);
        $prt_set_obj->save_print_settings($idb, $site);
        
        foreach my $format_type ('P', 'C') {##check both PS and PCL formats
          $view_obj->set_format_type($format_type);
          ok(($format_type eq 'C' ? $view_obj->is_pcl() : $view_obj->is_postscript()), "format $format_type properly set");
          my $title = "This is the title for $format_type";
          
          ##Get some settings and set them
          my $chart_settings = {'settings' => $view, 'title' => $title};
          $chart_settings->{'line_length'} = $line_lengths[int(rand(@line_lengths))] if $format_type eq 'P';##we'll set the length for ps
          $print_obj->_prepare_chart_view($chart_settings);
          is($view_obj->get_title(), uc($title), 'Title properly set');
          
          my $failed_lines = 0;
          foreach my $line (@{$print_obj->{'emr'}->get_active_emr_lines()}) {
            my $ret_line_data = $view_obj->process_chart_markup($line->{'data'});
            next unless $ret_line_data;##if the data was something that wouldn't display, move on
            if ($ret_line_data !~ /\.$/) {
              $failed_lines++;
              last;
            }
          }
          ok(!$failed_lines, "All chart lines end with a period");
        }
      }
    }
  }
  
  ##test faxing once per patient, instead of once per print view setting
  #open my $test_file, '>', $temp_file;
  #ok(!$print_obj->send_chart({'file_handle' => $test_file, 'fax_num' => 0000000000}), 'Bad fax number does not send');
  #ok(!$print_obj->send_chart({'file_handle' => $test_file, 'fax_num' => 0000000000, 'fax_summary' => 1}), 'Bad fax number does not send a summary');
  #close $test_file;
}

sub cleanup {
  # Restore original chart files
  foreach my $site (keys %charts) {
    foreach my $ibex (keys %{$charts{$site}}) {
      open my $f, '>', $charts{$site}->{$ibex}->{'file'};
      print $f @{$charts{$site}->{$ibex}->{'content'}};
      close $f;
    }
  }
}

sub chart_lines {
  my $chart_file = shift;
  
  open my $f, '<', $chart_file;
  my @content = <$f>;
  close $f;
  my $last_line = $content[-1] ? $content[-1] : '';
  
  return {'total_lines' => scalar(@content), 'last_line' => IBEX::EMR::emr_line($last_line)};
}

sub store_chart {
  my ($ibex, $site) = @_;
  
  my $emr = IBEX::EMR->new($site, $ibex);
  return if !defined $emr;
  my $chart_file = $emr->{'emr_file'};
  return unless -e $chart_file;
  
  unless(exists $charts{$site}->{$ibex}) {
    open my $f, '<', $chart_file;
    my @chart_lines = <$f>;
    close $f;
  
    $charts{$site}->{$ibex} = {'file' => $chart_file, 'content' => \@chart_lines};
  }
}

sub test_overflow {
  my ($view_obj, $line, $status, $bold, $len) = @_;
  
  $view_obj->{'prts'} = [];
  my $test_line = $line;
  my $replace = ($test_line =~ /\s/) ? ' ' : '';
  
  $test_line =~ s/\|/$replace/g;
  
  $view_obj->overflow($test_line, $status, $bold, $len);
  
  my @line_parts = split(/\|/, $line);
  is(@{$view_obj->{'prts'}}, @line_parts, @line_parts . " lines added to print output");
  
  my $c = 0;
  my $wrap_indent = '  ' . $view_obj->get_margin_indent(_patient_chart_view::LEFT_MARGIN()) . ( ' ' x $view_obj->get_left_indent());
  foreach(@line_parts) {
    is($view_obj->{'prts'}->[$c]->{'data'}, ($c > 0 ? $wrap_indent . $line_parts[$c] : $line_parts[$c]), "Found expected partial line at print position $c");
    if ($bold) {
      ok($view_obj->{'prts'}->[$c]->{'bold'}, "Bold flag set for added line");
    }
    $c++;
  }
}

sub test_paragraph_write {
  my ($view_obj, $line) = @_;
  
  my $test_line = $line;
  my $replace = ($test_line =~ /\s/) ? ' ' : '';
  
  $test_line =~ s/\|/$replace/g;
  
  $view_obj->{'prts'} = [];
  
  $view_obj->paragraph_write();
  ok(!@{$view_obj->{'prts'}}, "paragraph_write without params did nothing");
  
  $view_obj->paragraph_write(\$test_line);
  my @line_parts = split(/\|/, $line);
  is(@{$view_obj->{'prts'}}, @line_parts, @line_parts . " lines added to print output");
  is($test_line, '', 'Line sent to paragraph_write was cleared out');
  
  my $c = 0;
  my $wrap_indent = '  ' . $view_obj->get_margin_indent(_patient_chart_view::LEFT_MARGIN()) . ( ' ' x $view_obj->get_left_indent());
  foreach(@line_parts) {
    is($view_obj->{'prts'}->[$c]->{'data'}, ($c > 0 ? $wrap_indent . $line_parts[$c] : $line_parts[$c]), "Found expected partial line at print position $c");
    $c++;
  }
}
