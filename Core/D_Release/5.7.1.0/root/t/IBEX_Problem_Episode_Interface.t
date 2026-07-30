use strict;
use Test::More tests => 35; 
use TestMethods;

END {
  cleanup();
}

use_ok('IBEX::DB');
use_ok('IBEX::EMR');
use_ok('IBEX::Patient');
use_ok('IBEX::Problem::Episode');
use_ok('IBEX::Time');

my $db = IBEX::DB->allocate();
my $site = get_test_site;
my $ibex = '12345678901234';
my $account_number = 'IBEX_PEI_test';
my $external_id = 'fake external id';
my $problem_code = '123.45';
my $problem_name = 'testing the problem name';
my $status = 'Active';
my $entered_by = 'Automated test';
my $modify_date = IBEX::Time::sql_datetime;
my $diag_code_system = 1;##ICD-9
my $ccd_indicator = IBEX::Patient::CCD_PROBLEM_LIST();

my $patient = get_test_patient({'site' => $site});

$ibex = $patient->ibex();

my $fake_episode_data = {
  IBEX::Problem::Episode::DATABASE() => $db,
  'site' => $site, 
  'account_number' => $account_number,
  'entered_by' => $entered_by, 
  'external_id' => $external_id,
  'modify_date' => $modify_date,
  'problem_code' => $problem_code,
  'problem_code_system' => $diag_code_system,
  'problem_name' => $problem_name,
  'status_display' => $status,
};

my $time_add = 0;

## Finding all of the columns in adt so I don't need to manually set them
my $adt_info;
while (my $res = $db->select_rows('select COLUMN_NAME, DATA_TYPE from INFORMATION_SCHEMA.COLUMNS where TABLE_NAME = ? and IS_NULLABLE = ? ', 'adt', 'NO')) {
  $adt_info->{$res->{'COLUMN_NAME'}} = $res->{'DATA_TYPE'} =~ /int/ ? 0 : ''; 
}

# Don't use indentity in the insert statement
delete $adt_info->{'adt_id'};

## set the columns used for identifying the patient
$adt_info->{'acctnum'} = $account_number;
$adt_info->{'site'} = $site;
unless(ok($db->execute('insert into adt (' . (join ',', keys %{$adt_info}) . ') Values(' . (join ',', ('?') x values %{$adt_info}) . ')', values %{$adt_info}), 'Added patient to adt table')) {
  diag($db->error->text); 
}
my $patient = 
my $interface_episode = test_object('IBEX::Problem::Episode::Interface', $fake_episode_data);
is($interface_episode->site, $site, 'Site was properly set when creating a new object');
is($interface_episode->account_number, $account_number, 'Account number was properly set when creating a new object');

unless(ok($interface_episode->save(), 'Saved the episode for a patient that does not exist yet')) {
  diag($db->error->text); 
}
my $current_ccd_confirmation = $db->select_row('select ccd_confirmation from adt where site = ? and acctnum = ?', $site, $account_number)->{'ccd_confirmation'} || '';

unlike($current_ccd_confirmation, qr/$ccd_indicator/, 'CCD indicator was not set when episode was not marked as CCD');

is($interface_episode->interface_type(IBEX::Problem::Episode::Interface::CCD()), IBEX::Problem::Episode::Interface::CCD(), 'Can set the interface type');
unless(ok($interface_episode->save(), 'Saved the episode for a patient that does not exist yet')) {
  diag($db->error->text); 
}
like($db->select_row('select ccd_confirmation from adt where site = ? and acctnum = ?', $site, $account_number)->{'ccd_confirmation'}, qr/$ccd_indicator/, 'CCD indicator was set when episode was marked as CCD');

ok($interface_episode->delete(), 'Deleted the episode for a pre-triage patient');

is($interface_episode->ibex($ibex), $ibex, 'ibex number was properly set');

unless(ok($interface_episode->save(), 'Saved the episode for an existing patient')) {
	diag($db->error->text); 
}

like($db->select_row('select ccd_confirmation from pat where ibex = ?', $ibex)->{'ccd_confirmation'}, qr/$ccd_indicator/, 'CCD indicator was set when episode was marked as CCD');

$interface_episode->add_ccd_indicator();
like($db->select_row('select ccd_confirmation from pat where ibex = ?', $ibex)->{'ccd_confirmation'}, qr/$ccd_indicator/, 'CCD indicator is still set after uselessly calling add_ccd_indicator again when episode was marked as CCD');

$interface_episode->comment('I want a comment so I can save');
$interface_episode->action_date(get_new_time());

ok($interface_episode->save(), 'Saved after changing the internal status and comment');

ok(!$interface_episode->save(), 'Did not save without newer info.');
like($interface_episode->get_warning_message(), qr/${\IBEX::Problem::Episode::Interface::WARN_OLD_ACTION_DATE()}/, 'Got appropriate warning about an old action date');

## cheat to blank out the action date
$interface_episode->_property_value('action_date', '');
ok(!$interface_episode->save(), 'Did not save without newer info.');
like($interface_episode->get_warning_message(), qr/${\IBEX::Problem::Episode::Interface::WARN_MISSING_ACTION_DATE()}/, 'Got appropriate warning about an no action date');

## convert the episode to an IBEX::Problem::Episode object temporarily so we can save it with a different user
bless $interface_episode, 'IBEX::Problem::Episode';
$interface_episode->action_date(get_new_time());
$interface_episode->modify_user(1);
$interface_episode->comment('A new comment!');
ok($interface_episode->save(), 'Saved with new action date and modify user');
bless $interface_episode, 'IBEX::Problem::Episode::Interface';

$interface_episode->comment('An even newer comment!!');
$interface_episode->modify_user(IBEX::Problem::Episode::SYSTEM_USER());
$interface_episode->action_date(get_new_time());
ok(!$interface_episode->save(), 'Could not save after the problem has been edited by a PulseCheck user');
like($interface_episode->get_warning_message(), qr/${\IBEX::Problem::Episode::Interface::WARN_PC_USER_EDIT()}/, 'Got appropriate warning about an a PulseCheck user modifying');

sub cleanup {
  ok($db->execute('delete from interface_problem_episode where account_number = ? and site = ?', $account_number, $site), 'Deleted the test data');
  ok($db->execute('delete from problem_episode where ibex = ?', $ibex), 'Deleted episode from problem_episode');
  ok($db->execute('delete from problem_episode_history where ibex = ?', $ibex), 'Deleted episode from problem_episode_history');
  ok($db->execute('delete from adt where site = ? and acctnum = ?', $site, $account_number), 'Deleted patient data from adt');
}

## add time so we aren't trying to do a bunch of modifications to the same episode in the same second
sub get_new_time {
  return IBEX::Time::timestamp() + $time_add++; 
}
