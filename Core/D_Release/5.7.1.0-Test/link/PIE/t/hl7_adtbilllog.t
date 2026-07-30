# verify access to the program and all modules for hl7_adtbillog.pm

use strict; 
use warnings;
use POE;
use Test::More tests => 4;

use Win32::TieRegistry( Delimiter=>"/", ArrayValues=>0 );
	my ($root,$ibexroot,$modroot,$pieroot,$outbndroot,$output,$ibex);
	my $regkey = $Registry->{"LMachine/System/CurrentControlSet/Services"};
	for my $key (keys %$regkey) {
		if ($key =~ /ibex pie/i) {
			$regkey->{$key}->{Parameters}->{AppParameters} =~ /(^.*)?\\link/i;
			$root = $1;
			$ibex = $root."\\";
			$ibexroot = $root."\\root";
			$modroot  = $root."\\link\\pie\\modules";
			$pieroot  = $root."\\link\\pie";			
			$outbndroot  = $root."\\link\\pie\\modules\\outbound";
			$output   = $root."\\link\\pie\\output";			
			last;
		}
	}

	print STDERR "Unable to add ibex root to @INC\r\n" unless(-d "$ibexroot");
	print STDERR "Unable to add modules root to @INC\r\n" unless(-d "$modroot");
	print STDERR "Unable to add pie root to @INC\r\n" unless(-d "$pieroot");	
	push @INC,$ibexroot,$modroot,$pieroot,$outbndroot,$output,$ibex;
	
my %paths = (
     'outbound' => $root.'\\link\\pie\\modules\\outbound\\',
     'root' => $root.'\\',
);   
  
sub handler_start {
  my ($kernel,$heap,$session) = @_[KERNEL,HEAP,SESSION];
  print "Session ", $session->ID, " has started.\n";
  $heap->{'paths'} = \%paths; 
  $kernel->yield('process_tests');
}

sub handler_process_tests {
  my ($kernel,$heap,$session) = @_[KERNEL,HEAP,SESSION];
  print "processing tests...\n";
  require_ok('hl7_adtbilllog.pm');

  my $mod = hl7_adtbilllog->new($_[HEAP]);
  isa_ok($mod,'hl7_adtbilllog');

  can_ok($mod, 'new');
  can_ok($mod, 'print_message');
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