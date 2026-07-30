# verify access to the program and all modules for Logger.pm

use strict; 
use warnings;
use POE;
use Test::More tests => 11;

use Win32::TieRegistry( Delimiter=>"/", ArrayValues=>0 );
	my ($root,$ibexroot,$modroot,$pieroot);
	my $regkey = $Registry->{"LMachine/System/CurrentControlSet/Services"};
	for my $key (keys %$regkey) {
		if ($key =~ /ibex pie/i) {
			$regkey->{$key}->{Parameters}->{AppParameters} =~ /(^.*)?\\link/i;
			$root = $1;
			$ibexroot = $root."\\root";
			$modroot  = $root."\\link\\pie\\modules";
			$pieroot  = $root."\\link\\pie";
			last;
		}
	}

	print STDERR "Unable to add ibex root to @INC\r\n" unless(-d "$ibexroot");
	print STDERR "Unable to add modules root to @INC\r\n" unless(-d "$modroot");
	print STDERR "Unable to add pie root to @INC\r\n" unless(-d "$pieroot");	
	push @INC,$ibexroot,$modroot,$pieroot;

our %args = (
     'instance_id' => '1',
     'instance_description' => 'Testing',
     'dbh' => '1',
     'ibexdb' => '1',
  );  
  
sub handler_start {
  my ($kernel,$heap,$session) = @_[KERNEL,HEAP,SESSION];
  print "Session ", $session->ID, " has started.\n";
  $kernel->yield('process_tests');
}

sub handler_process_tests {
  my ($kernel,$heap,$session) = @_[KERNEL,HEAP,SESSION];
  print "processing tests...\n";
  require_ok('Logger.pm');
                     
  my $mod = Logger->new(\%args);
  isa_ok($mod,'Logger');

  can_ok($mod, 'new');
  can_ok($mod, 'log');  
  can_ok($mod, 'add_hl7');
  can_ok($mod, 'update_hl7');  
  can_ok($mod, 'update_titletime');
  can_ok($mod, 'add_ack');  
  can_ok($mod, 'add_title');  
  can_ok($mod, 'add_info');  
  can_ok($mod, 'update_hl7_status');  
}

sub handler_stop {
  my ($kernel,$heap,$session) = @_[KERNEL,HEAP,SESSION];
  print "Session ", $session->ID, " has stopped.\n";
}

POE::Session->create (
	inline_states =>  {
		_start        => \&handler_start,
		process_tests => \&handler_process_tests,
		_stop         => \&handler_stop,
		}
	);
	
POE::Kernel->run();
exit;