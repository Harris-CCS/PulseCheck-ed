use strict;
use Test::More 'no_plan';

use_ok('IBEX::SOAP');

my $soap = IBEX::SOAP->new();
isa_ok($soap, 'IBEX::SOAP', 'New IBEX::SOAP created with no params');

my %soap_params = (service => 'test_service',
                   uri     => 'test_uri',
                   retries => 1,
                   timeout => 10,
                  );

my $soap = IBEX::SOAP->new('fake_attr' => 123);
isa_ok($soap, 'IBEX::SOAP', 'New IBEX::SOAP created with fake params');
ok(!exists $soap->{'fake_attr'}, 'Fake attribute is not set');

$soap = IBEX::SOAP->new(%soap_params);
isa_ok($soap, 'IBEX::SOAP', 'New IBEX::SOAP created with good params');

is($soap->timed_out, 0, 'Timed-out flag starts as zero');
$soap->{'timed_out'} = 1;
is($soap->timed_out, 1, 'Timed-out flag is properly returned');

foreach (keys %soap_params) {
  is($soap->{$_}, $soap_params{$_}, "object parameter $_ properly set in new()");
  $soap_params{$_} .= '2';
}

$soap->set_service($soap_params{'service'});
$soap->set_retries($soap_params{'retries'});
$soap->set_timeout($soap_params{'timeout'});
$soap->set_uri($soap_params{'uri'});

foreach (keys %soap_params) {
  is($soap->{$_}, $soap_params{$_}, "object parameter $_ properly set in set_$_()");
}

my @errors;
my $error = 'I am an error';
add_to_error_list($error);
is($soap->get_last_error(), $error, 'With one error, last error is properly returned');

##let's add some filler errors
for (1 .. 3) {
  add_to_error_list($_);
}
add_to_error_list($error);
is($soap->get_last_error(), $error, 'With more than one error, last error is properly returned');

is_deeply([$soap->get_errors], \@errors, 'List of all errors is properly returned as an array');

my $err = $soap->get_errors;
is_deeply([$soap->get_errors], \@errors, 'List of all errors is properly returned as an array ref');

my $call = 'this is a test call';
my $function_params = {'test' => $call};
is($soap->create_xml_string($function_params), 
   IBEX::SOAP::create_xml_string($function_params), 
   'create_xml_string works the same OO as non-OO');

$soap->call('fake_function', $function_params);
my $msg = $soap->get_last_message();
like($msg, qr/<soapMessage><sent>\Q$call\E<\/sent><received>.+<\/soapMessage>/s, 'get_last_message() returned correctly.');

foreach (qw(service uri)) {
  $soap->{$_} = '';
  ok(!$soap->call('fake_function', $function_params), "call returns with $_ empty");
  like($soap->get_last_error, qr/$_ is required/i, "Error properly set from call when $_ is missing");
  
  $soap->{$_} = $soap_params{$_};
}

$soap->call('fake_function', $function_params);

sub add_to_error_list {
  my $err = $_[0];
  $soap->_add_error($err);
  push @errors, $err;
}