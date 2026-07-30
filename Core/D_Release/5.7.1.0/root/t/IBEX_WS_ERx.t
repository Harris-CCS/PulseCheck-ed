# Automated tests for the IBEX::WS::ERx module
use strict;

use Test::More 'no_plan';
use TestMethods;

use_ok('IBEX::WS::ERx');
use_ok('IBEX::Org');

my $DB = IBEX::DB->create();
my $SITE = 255;
my $IBEX = IBEX::Time::timestamp();
my $erx_url = 'http://192.168.224.77:3800';
my $version = 'ver';
my $mversion = 'mver';
my $erx_practicename = 'pi98981';
my $erx_station = 'STATION 2 TEST  555';

my $pat = get_test_patient({'site' => $SITE, 'ibex' => $IBEX});

set_field('org', 
  "site=$SITE",
  { 'erx_url' => $erx_url, 
    'version' => $version, 
    'mversion' => $mversion, 
    'erx_practicename' => $erx_practicename,
    'erx_station' => $erx_station,
  }
);

my $org = IBEX::Org->new(get_test_site($SITE));

my $erx = test_object('IBEX::WS::ERx', $DB, {'org' => $org, 'patients' => [$pat]});

my $result = $erx->send_command('send_patient');
ok(ref $result eq ref {} and keys %{$result}, 'Got a populated hash back from the command of "send_patient"');
delete $result->{'PatientList'}->{'Patient'}->{'Status'};

$erx = IBEX::WS::ERx->new($DB, {'org' => $org->get_all_fields(), 'patients' => [$pat->get_all_fields()]});
my $result_from_refs = $erx->send_command('send_patient');
delete $result_from_refs->{'PatientList'}->{'Patient'}->{'Status'};
is_deeply($result_from_refs, $result, 'The command "send_patient" returned the same response when the object was made from hash references.');

my $dataset_test = 'garbage_test';
$erx->dataset({'garbage' => $dataset_test});
is($erx->data('garbage'), $dataset_test, 'dataset set a key/value correctly');