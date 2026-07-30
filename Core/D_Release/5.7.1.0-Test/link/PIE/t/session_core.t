# verify access to the program and all modules for session_core.pm

use strict; 
use warnings;
use POE;
use Test::More tests => 14;

use Win32::TieRegistry( Delimiter=>"/", ArrayValues=>0 );
	my ($root,$ibexroot,$modroot);
	my $regkey = $Registry->{"LMachine/System/CurrentControlSet/Services"};
	for my $key (keys %$regkey) {
		if ($key =~ /ibex pie/i) {
			$regkey->{$key}->{Parameters}->{AppParameters} =~ /(^.*)?\\link/i;
			$root = $1;
			$ibexroot = $root."\\root";
			$modroot  = $root."\\link\\pie\\modules";
			last;
		}
	}

	print STDERR "Unable to add ibex root to @INC\r\n" unless(-d "$ibexroot");
	print STDERR "Unable to add pie root to @INC\r\n" unless(-d "$modroot");
	push @INC,$ibexroot,$modroot;

sub handler_start {
  my ($kernel,$heap,$session) = @_[KERNEL,HEAP,SESSION];
  print "Session ", $session->ID, " has started.\n";
  $kernel->yield('process_tests');
}

sub handler_process_tests {
  my ($kernel,$heap,$session) = @_[KERNEL,HEAP,SESSION];
  print "processing tests...\n";
  require_ok('session_core.pm');
                     
  my $mod = PIE::SESSIONINFO->new();
  isa_ok($mod,'PIE::SESSIONINFO');

  can_ok($mod, 'new');
  can_ok($mod, 'send_request');
  can_ok($mod, '_get_cmd_path');
  can_ok($mod, '_info_session');
  can_ok($mod, '_stopstart_session'); 
  can_ok($mod, '_update_session');
  can_ok($mod, '_update_sessioninfo');
  can_ok($mod, '_get_info_files');
  can_ok($mod, '_get_hostname');
  can_ok($mod, '_format_path');
  can_ok($mod, '_format_uncpath'); 
  can_ok($mod, 'remove_attributes');            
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