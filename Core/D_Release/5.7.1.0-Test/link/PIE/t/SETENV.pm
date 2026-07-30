## Used only with test programs to set @INC path
## to set @INC 
##
## Usage:
## use TPED::SETENV;
##
package SETENV;

use strict;
use Win32;
use Win32::TieRegistry( Delimiter=>"/", ArrayValues=>0 );

our $pie_root;

my $setinc = sub {
	my ($root,$ibexroot,$modroot,$tpedroot);
	my $regkey = $Registry->{"LMachine/System/CurrentControlSet/Services"};
	for my $key (keys %$regkey) {
		if ($key =~ /ibex pie/i) {
			$regkey->{$key}->{Parameters}->{AppParameters} =~ /(^.*)?\\link/i;
			$root = $1;
                        $root = Win32::GetFullPathName( $1 );
			$ibexroot = $root."\\root";
			$tpedroot = $root."\\link\\pie";			
			$pie_root = $root."\\link\\pie";			
			$modroot  = $root."\\link\\pie\\modules";
			last;
		}
	}

	push @INC,$ibexroot,$modroot,$tpedroot;
	unshift( @INC,$ibexroot,$modroot,$tpedroot );
};

&$setinc();

1;
