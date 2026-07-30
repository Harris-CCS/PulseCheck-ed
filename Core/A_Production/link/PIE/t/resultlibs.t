# verify access to the program and all modules for resultslibs.pm

use strict; 
use warnings;
use Test::More tests => 5;

use Win32::TieRegistry( Delimiter=>"/", ArrayValues=>0 );
	my ($root,$ibexroot,$modroot,$ibex);
	my $regkey = $Registry->{"LMachine/System/CurrentControlSet/Services"};
	for my $key (keys %$regkey) {
		if ($key =~ /ibex pie/i) {
			$regkey->{$key}->{Parameters}->{AppParameters} =~ /(^.*)?\\link/i;
			$root = $1;
      $ibex = $root."\\";
			$ibexroot = $root."\\root";
			$modroot  = $root."\\link\\pie\\modules";
			last;
		}
	}

	print STDERR "Unable to add ibex root to @INC\r\n" unless(-d "$ibexroot");
	print STDERR "Unable to add pie root to @INC\r\n" unless(-d "$modroot");
	push @INC,$ibexroot,$modroot,$ibex;
	
require_ok('resultlibs.pm') or exit;

my $lib = PIE::RESULTLIBS->new();
isa_ok($lib,'PIE::RESULTLIBS');

can_ok($lib, 'new');
can_ok($lib, 'autoprint');
can_ok($lib, '_build_chart_value');
