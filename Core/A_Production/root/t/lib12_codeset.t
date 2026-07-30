#################################################################################
##                                                                             ##
##               This tests the IBEX::OE::Codeset object.                      ##
##                                                                             ##  
##    1 - create an IBEX::OE::Object                                           ##
##    2 - check the site value of the object                                   ##
##    3 - add a single set of values and check for a hash ref                  ##
##    4 - confirm correct values are returned (and correct number of values)   ##
##    5 - confirm object didn't add additional values                          ##
##    6 - add multiple sets of values and check for hash refs                  ##
##    7 - confirm correct number of sets of values exist at this point         ##
##    8 - confirm correct values are returned (and correct number of values)   ##
##    9 - confirm getting values of a non-pre-loaded value                     ##
##   10 - confirm illegal value returns empty hash                             ##
##                                                                             ##
#################################################################################

use strict;
use Test::More 'no_plan';
use TestMethods;

use_ok('IBEX::DB');
use_ok('IBEX::Time');
require_ok('lib12.ibx');

my $user = 9999;
my $site = 255;

my $DB = IBEX::DB->create();
my $now = IBEX::Time::timestamp_no_seconds();

my %codes = (
  'Source' =>   {
    'values' => [
      {'name' => 'blood',     'id' => 'bl'}, 
      {'name' => 'urine',     'id' => 'ur'}, 
      {'name' => 'tap water', 'id' => 'tw'},
    ],
  }, 
                                                    
  'Priority' => {
    'values' => [
      {'name' => 'ASAP',      'id' => 'a'},  
      {'name' => 'Stat',      'id' => 's'}, 
      {'name' => 'Routine',   'id' => 'r'},
    ],
  }, 
                                                    
  'Pregnant' => {
    'values' => [
      {'name' => 'Yes',       'id' => 'Y'}, 
      {'name' => 'No',        'id' => 'N'},
    ],
  }, 
                                                    
  'LMP' => {
    'values' => [
      {'name' => 'LMPA',      'id' => 'LMP_1'},
    ],
  }, 
                                                    
  'Reason' => {
    'values' => [
      {'name' => 'pain',      'id' => 'ouch'}, 
      {'name' => 'I said so', 'id' => 'boss'}, 
      {'name' => 'why not',   'id' => 'eh'},
    ],
  },
);

my %seen;
my $sql = 'SELECT name, typeid FROM ord_code_set WHERE site=?';
while (my $row = $DB->select_rows($sql, $site)) {
  $seen{$row->{'name'}} = 1;
}
foreach my $info (keys %codes){
  next if $seen{$info};

  my $sql = 'INSERT INTO ord_code_set(site, usradd, status, dateadd, flag, datechg, usrchg, name) VALUES (?, ?, ?, ?, ?, ?, ?, ?)';  
  $DB->execute($sql, $site, $user, 'A', $now, 'O', '', 0, $info);

  my $typeid = $DB->select_row('SELECT typeid FROM ord_code_set WHERE site=? AND status=? AND name=?', $site, 'A', $info)->{'typeid'};

  my $sql = 'INSERT INTO ord_codes(site, status, flag, dateadd, usradd, datechg, usrchg, type, id, name) VALUES(?, ?, ?, ?, ?, ?, ?, ?, ?, ?)';
  foreach my $ord_codes (@{$codes{$info}->{'values'}}){
    $DB->execute($sql, $site, 'A', 'O', $now, $user, '', 0, $typeid, @{$ord_codes}{'id','name'});
  }
}

my $codeset = IBEX::OE::Codeset->new();
ok(!$codeset, 'IBEX::OE::Codeset object not created without site');

$codeset = IBEX::OE::Codeset->new($site);

isa_ok($codeset, 'IBEX::OE::Codeset', 'Successfully created an IBEX::OE::Codeset object'); 
is($codeset->{'site'}, $site, 'Codeset site properly set');                                   

# Start off adding one value
my $code = (keys %codes)[3];
$codeset->add_new_values($code);

# Cheat and check $codeset->{'values'}->{$code} for values instead of using
# get_values to better check add_new_values
ok(ref($codeset->{'values'}->{$code}) eq ref {}, 'One value added has inserted a hash reference'); 

my $sourcevals = $codeset->get_values($code);

my $goodget = 1;
my $sourcecount; # Keep track of the number of values in $sourcevals
foreach my $sourcecodes (@{$codes{$code}->{'values'}}){
  if (exists($sourcevals->{$sourcecodes->{'id'}}) && $sourcevals->{$sourcecodes->{'id'}}->{'name'} eq $sourcecodes->{'name'}){
    $sourcecount++;
  } else {
    $goodget = 0;
    last; 
  }
}

ok($goodget && keys %{$sourcevals} == $sourcecount && $sourcecount && $sourcecount == @{$codes{$code}->{'values'}}, 'get_values returned correct number and values with one value in Codeset'); 
is(scalar(keys %{$codeset->{'values'}}), 1, 'Codeset only has one set of values after one set was added'); 

# Now try adding multiple values at once
my @test_codes = (keys %codes)[0..2];
$codeset->add_new_values(@test_codes);
foreach(@test_codes) {
  ok(ref($codeset->{'values'}->{$_}) eq ref {}, "Adding value '$_' created hash reference");
}

ok(!$codeset->add_new_values(''), 'Adding blank value returns nothing');
ok(!$codeset->add_new_values(@test_codes), 'Adding only existing values returns nothing');

$goodget = 1;

foreach my $codename (@test_codes){
  my $threecodes = $codeset->get_values($codename);
  my $goodgetthree = 1;
  my $pplcount;
  foreach my $sourcecodes (@{$codes{$codename}->{'values'}}){
    if (exists($threecodes->{$sourcecodes->{'id'}}) && $threecodes->{$sourcecodes->{'id'}}->{'name'} eq $sourcecodes->{'name'}){
      $pplcount++;
    } else {
      $goodgetthree = 0;
      last; 
    }
  }
  $goodget = $goodgetthree && $pplcount && keys %{$threecodes} == $pplcount && $pplcount == @{$codes{$codename}->{'values'}};
}

is(scalar(keys %{$codeset->{'values'}}), 4, 'Codeset has set correct number and values after one was added followed by multiple being added');
ok($goodget, 'get_values returned correct number of values with multiple values in Codeset');

# Now get a value that has not yet been added
my $code = (keys %codes)[4];
my $reasonvals = $codeset->get_values($code);
$goodget = 1;
my $reasoncount;
foreach my $sourcecodes (@{$codes{$code}->{'values'}}){
  if (exists($reasonvals->{$sourcecodes->{'id'}}) && $reasonvals->{$sourcecodes->{'id'}}->{'name'} eq $sourcecodes->{'name'}){
    $reasoncount++;
  } else {
    $goodget = 0;
    last; 
  }
}

ok($goodget && keys %{$reasonvals} == $reasoncount && $reasoncount, 'get_values returned correct number and values with one value not pre-loaded in Codeset'); 
is(scalar(keys %{$codeset->get_values('no_values')}), 0, 'Incorrect code returned an empty hash');