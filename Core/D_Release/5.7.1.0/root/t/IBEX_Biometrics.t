use strict;

use Test::More qw/no_plan/;

BEGIN { 
  use_ok('IBEX::Biometrics');
  use_ok('TestMethods');
  use_ok('XML::Simple');
}

# Create some variables with which to test the IBEX::Biometrics objects' methods
# Note: give these some reasonable values.  Then try unreasonable values :)
use constant PARAMETER_MAPPING => {
  'cookie' => { 'value' => 'this is a fake cookie', 'param' => 'Cookie' },
  'mode'   => { 'value' => IBEX::Biometrics::ENROLL(), 'param' => 'Mode' },
  'port'   => { 'value' => '47777', 'param' => 'ServerPort' },
  'server' => { 'value' => '127.0.0.1', 'param' => 'ServerIP' },
  'site'   => { 'value' => 255, 'param' => 'SID' },
  'user'   => { 'value' => 123456, 'param' => 'UID' },
  
  'done_function' => { 'value' => 'loginFromBio' },
  'hidden_js'     => { 'value' => 'someJSFunc()' }
};

my $cookie        = PARAMETER_MAPPING->{'cookie'}->{'value'};
my $done_function = PARAMETER_MAPPING->{'done_function'}->{'value'};
my $hidden_js     = PARAMETER_MAPPING->{'hidden_js'}->{'value'};
my $mode          = PARAMETER_MAPPING->{'mode'}->{'value'};
my $port          = PARAMETER_MAPPING->{'port'}->{'value'};
my $server        = PARAMETER_MAPPING->{'server'}->{'value'};
my $site          = PARAMETER_MAPPING->{'site'}->{'value'};
my $user          = PARAMETER_MAPPING->{'user'}->{'value'};

my $bio = test_object('IBEX::Biometrics');

is($bio->mode(), IBEX::Biometrics::LOGIN(), 'mode() defaults to Login');

# And now to test the methods/subroutines.
is($bio->cookie($cookie), $cookie, 'can set $bio->cookie()');
is($bio->cookie(), $cookie, 'calling $bio->cookie() without params returns the set value');
is($bio->done_function($done_function), $done_function, 'can set $bio->done_function()');
is($bio->hidden_js($hidden_js), $hidden_js, 'can set $bio->hidden_js()');
is($bio->mode($mode), $mode, 'can set $bio->mode()');
is($bio->port($port), $port, 'can set $bio->port()');
is($bio->server($server), $server, 'can set $bio->server()');
is($bio->site($site), $site, 'can set $bio->site()');
is($bio->user($user), $user, 'can set $bio->user()');

test_bio_object($bio, PARAMETER_MAPPING());

my $script = $bio->_get_bio_script();
like($script, qr/'Done', $done_function/, '$bio->_get_bio_script() returns javascript apparently assigning the Done event handler');

ok($bio->get_display(), 'Can get the html display');

## Test to make sure the values were actually set
my $parsed_activex = XMLin($bio->_get_activex_object()->get_html());

foreach my $param (keys %{PARAMETER_MAPPING()}) {
  my $mapped_param = PARAMETER_MAPPING()->{$param}->{'param'};
  if ($mapped_param) {
    if (ok(exists $parsed_activex->{'param'}->{$mapped_param}, "$param appears as $mapped_param in the ActiveX object")) {
      is($parsed_activex->{'param'}->{$mapped_param}->{'value'}, PARAMETER_MAPPING()->{$param}->{'value'}, "$param has the proper value in the ActiveX object");
    }
  }
}

my %params_for_new_obj = map { $_ => PARAMETER_MAPPING()->{$_}->{'value'} } keys %{PARAMETER_MAPPING()};
$bio = test_object('IBEX::Biometrics', \%params_for_new_obj);
test_bio_object($bio, PARAMETER_MAPPING());

## Let's test not having a port and server
$port = 65432;
set_field('org', 'site = 1', 'bio_port', $port);

$server = 'this.is.not.real';
set_field('org', 'site = 1', 'bio_ip', $server);

## test setting neither
$bio = IBEX::Biometrics->new();
test_for_site_1_settings($bio, $port, $server);

## test missing port
$bio = IBEX::Biometrics->new({'server' => PARAMETER_MAPPING->{'port'}->{'value'}});
test_for_site_1_settings($bio, $port, $server);

## test missing server
$bio = IBEX::Biometrics->new({'port' => PARAMETER_MAPPING->{'port'}->{'value'}});
test_for_site_1_settings($bio, $port, $server);

sub test_bio_object {
  my $bio = shift;
  my $settings = shift;
  
  foreach my $param (qw(cookie done_function mode port server site user)) {
    is($bio->$param(), $settings->{$param}->{'value'}, "calling $param() on \$bio without params returns the set value");
  }
  
  return; 
}

sub test_for_site_1_settings {
  my $bio    = shift;
  my $port   = shift;
  my $server = shift;
  
  my $parsed_activex = XMLin($bio->_get_activex_object()->get_html());
  is($parsed_activex->{'param'}->{PARAMETER_MAPPING()->{'port'}->{'param'}}->{'value'}, $port, 'Fell back to using the bio_port from site 1 when it was missing');
  is($parsed_activex->{'param'}->{PARAMETER_MAPPING()->{'server'}->{'param'}}->{'value'}, $server, 'Fell back to using the bio_ip from site 1 when it was missing');
  
  return; 
}