# verify access to the program and all modules for printformat.pm

use strict; 
use warnings;
use Test::More tests => 27;

use Win32::TieRegistry( Delimiter=>"/", ArrayValues=>0 );
	my ($root,$ibexroot,$modroot,$pieroot,$outbndroot,$ibex);
	my $regkey = $Registry->{"LMachine/System/CurrentControlSet/Services"};
	for my $key (keys %$regkey) {
		if ($key =~ /ibex pie/i) {
			$regkey->{$key}->{Parameters}->{AppParameters} =~ /(^.*)?\\link/i;
			$root = $1;
			$ibex = $root.'\\';
			$ibexroot = $root."\\root\\";
			$modroot  = $root."\\link\\pie\\modules";
			$pieroot  = $root."\\link\\pie";				
			$outbndroot  = $root."\\link\\pie\\modules\\outbound";
			last;
		}
	}

	print STDERR "Unable to add ibex root to @INC\r\n" unless(-d "$ibexroot");
	print STDERR "Unable to add modules root to @INC\r\n" unless(-d "$modroot");
	print STDERR "Unable to add pie root to @INC\r\n" unless(-d "$pieroot");	
	push @INC,$ibexroot,$modroot,$pieroot,$outbndroot,$ibex;

our %paths = (
     'modules' => $root.'\\link\\pie\\modules\\',
     'link' => $root.'\\link',
     'transform' => $root.'\\link\\pie\\transform\\',
     'outbound' => $root.'\\link\\pie\\modules\\Outbound\\',
     'config' => $root.'\\link\\\\pie\\\\config\\\\',
     'root' => $root.'\\',
     'output' => $root.'\\link\\\\pie\\\\output\\\\',
     'logs' => $root.'\\link\\\\pie\\\\logs\\\\',
     'validate' => $root.'\\link\\\\pie\\\\validate\\\\'
);

my $heap;
$heap->{'paths'} = \%paths; 
                     
require_ok('PrintFormat.pm') or exit;

my $lib = PrintFormat->new($heap);
isa_ok($lib,'PrintFormat');

can_ok($lib, 'new');
can_ok($lib, 'process_chart');
can_ok($lib, '_check_copy');
can_ok($lib, '_set_cold_header');
can_ok($lib, 'process_lynxpat');
can_ok($lib, 'process_images');
can_ok($lib, 'build_logs');
can_ok($lib, 'process_sign_log');
can_ok($lib, 'build_hl7');
can_ok($lib, 'send_log');
can_ok($lib, 'print_to_directory');
can_ok($lib, 'set_all_siteconf_opts');
can_ok($lib, 'process_icdcodes');
can_ok($lib, 'process_cptcodes');
can_ok($lib, 'process_svccodes');
can_ok($lib, 'process_height_weight');
can_ok($lib, 'build_header');
can_ok($lib, 'essence_file');
can_ok($lib, '_format_time');
can_ok($lib, 'send_record');
can_ok($lib, 'print_patdocs');
can_ok($lib, '_file_val');
can_ok($lib, 'remove_file');
can_ok($lib, 'remove_attributes');
can_ok($lib, 'process_hie_alternate');


