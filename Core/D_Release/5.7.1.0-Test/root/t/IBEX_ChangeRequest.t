use strict;

use IBEX::die_handler;
use Test::More qw/no_plan/;

use constant SITE => 255;

use_ok('IBEX::DB');
use_ok('TestMethods');
my $db = IBEX::DB->allocate();
my $test_enterer = get_test_user(SITE(), 'A');
my $test_documenter = get_test_user(SITE(), 'D');
my $ibex_number = '12345678901234';
my $row = $db->select_row("SELECT mailroot FROM org WHERE site = ?", SITE());
my $mail_root = $row->{'mailroot'};
my $test_request = {
  'ibex' => $ibex_number,
  'site' => SITE(),
  'documenter' => $test_documenter,
  'requester' => 'legal department',
  'request_description' => "please remove the offensive items from patient's chart",
  'entered_by' => $test_enterer
};
my $request = test_object('IBEX::ChangeRequest', $db, get_root(), $mail_root, $test_request);
ok(!defined($request->{'error'}), 'No errors during object creation');
$row = $db->select_row("SELECT * FROM change_requests WHERE id = ?", $request->{'id'});
foreach my $key (keys %{$test_request}) {
  ok($test_request->{$key} eq $row->{$key}, "Stored value is correct for $key");
}
$test_request->{'response'} = "documentation updated";
$test_request->{'response_by'} = $test_documenter;
$test_request->{'request_status'} = IBEX::ChangeRequest::CLOSED();
ok($request->respond($test_request), 'updated request response');
my $request2 = IBEX::ChangeRequest->new($db, get_root(), $mail_root, {'id' => $request->{'id'}});
foreach my $key (keys %{$test_request}) {
  ok($test_request->{$key} eq $request2->{$key}, "Loaded value is correct for $key");
}