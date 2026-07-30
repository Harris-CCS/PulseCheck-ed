# verify access to the program and all modules for transform_action.pm

use strict; 
use warnings;
use POE;
use Test::More tests => 7;

use Win32::TieRegistry( Delimiter=>"/", ArrayValues=>0 );
	my ($root,$ibexroot,$transroot);
	my $regkey = $Registry->{"LMachine/System/CurrentControlSet/Services"};
	for my $key (keys %$regkey) {
		if ($key =~ /ibex pie/i) {
			$regkey->{$key}->{Parameters}->{AppParameters} =~ /(^.*)?\\link/i;
			$root = $1;
			$ibexroot = $root."\\root";
			$transroot  = $root."\\link\\pie\\transform";
			last;
		}
	}

	print STDERR "Unable to add ibex root to @INC\r\n" unless(-d "$ibexroot");
	print STDERR "Unable to add pie root to @INC\r\n" unless(-d "$transroot");
	push @INC,$ibexroot,$transroot;
 
sub handler_start {
  my ($kernel,$heap,$session) = @_[KERNEL,HEAP,SESSION];
  print "Session ", $session->ID, " has started.\n";
  $kernel->yield('process_tests');
}

sub handler_process_tests {
  my ($kernel,$heap,$session) = @_[KERNEL,HEAP,SESSION];
  print "processing tests...\n";
  require_ok('transform_actions.pm');

  my $lib = Transform_Actions->new();
  isa_ok($lib,'Transform_Actions');

  can_ok($lib, 'new');
  can_ok($lib, 'substring');
  can_ok($lib, 'concatenate');
  can_ok($lib, 'strip');
  can_ok($lib, 'script');  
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