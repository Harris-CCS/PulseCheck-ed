# verify access to the program and all modules for outbound_billstatus.pm

use strict; 
use warnings;
use Test::More tests => 6;

use Win32::TieRegistry( Delimiter=>"/", ArrayValues=>0 );
	my ($root,$ibexroot,$modroot,$outbndroot);
	my $regkey = $Registry->{"LMachine/System/CurrentControlSet/Services"};
	for my $key (keys %$regkey) {
		if ($key =~ /ibex pie/i) {
			$regkey->{$key}->{Parameters}->{AppParameters} =~ /(^.*)?\\link/i;
			$root = $1;
			$ibexroot = $root."\\root";
			$modroot  = $root."\\link\\pie\\modules";
			$outbndroot  = $root."\\link\\pie\\modules\\outbound";				
			last;
		}
	}

	print STDERR "Unable to add ibex root to @INC\r\n" unless(-d "$ibexroot");
	print STDERR "Unable to add pie root to @INC\r\n" unless(-d "$modroot");
	push @INC,$ibexroot,$modroot,$outbndroot;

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
my @subs = qw(local_rfc3164 local_rfc5424 sync utc);
             
require_ok('HIE\Time.pm');
use_ok('HIE::Time',@subs);

## verify all methods can be processed
foreach my $method (@subs) {
  can_ok('HIE::Time',$method);
}
