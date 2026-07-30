# verify access to the program and all modules for billstatus.pm

use strict; 
use warnings;
use Test::More tests => 4;

use Win32::TieRegistry( Delimiter=>"/", ArrayValues=>0 );
	my ($root,$ibexroot,$modroot,$pieroot,$outbndroot);
	my $regkey = $Registry->{"LMachine/System/CurrentControlSet/Services"};
	for my $key (keys %$regkey) {
		if ($key =~ /ibex pie/i) {
			$regkey->{$key}->{Parameters}->{AppParameters} =~ /(^.*)?\\link/i;
			$root = $1;
			$ibexroot = $root."\\root";
			$modroot  = $root."\\link\\pie\\modules";
			$outbndroot  = $root."\\link\\pie\\modules\\outbound";
			$pieroot  = $root."\\link\\pie";					
			last;
		}
	}

	print STDERR "Unable to add ibex root to @INC\r\n" unless(-d "$ibexroot");
	print STDERR "Unable to add pie root to @INC\r\n" unless(-d "$modroot");
	print STDERR "Unable to add pie root to @INC\r\n" unless(-d "$pieroot");		
	push @INC,$ibexroot,$modroot,$pieroot,$outbndroot;

our %paths = (
     'modules' => $root.'\\link\\pie\\modules\\',
     'link' => $root.'\\link',
     'transform' => $root.'\\link\\pie\\transform\\',
     'outbound' => $root.'\\link\\pie\\modules\\Outbound\\',
     'config' => $root.'\\link\\\\pie\\\\config\\\\',
     'root' => $root,
     'output' => $root.'\\link\\\\pie\\\\output\\\\',
     'logs' => $root.'\\link\\\\pie\\\\logs\\\\',
     'validate' => $root.'\\link\\\\pie\\\\validate\\\\'
);

my $heap;
$heap->{'paths'} = \%paths; 
             
require_ok('BillStatus.pm');

my $lib = BillStatus->new($heap);
isa_ok($lib,'BillStatus');

can_ok($lib, 'new');
can_ok($lib, 'update_billstatus');
