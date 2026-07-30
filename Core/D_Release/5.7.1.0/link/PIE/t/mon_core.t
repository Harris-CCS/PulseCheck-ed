# verify access to the program and all modules for mon_core.pm

use strict;
use POESIM; 
use Test::More 'no_plan';

my ($site,$instance,$type,$path) = (1,1,'inbound','monitor');
my $kernel = POESIM->new($type,$path);  
my $paths  = $kernel->{'paths'};

use_ok('mon_core');
my $mod = mon_core->new($paths);
isa_ok($mod,'mon_core');
can_ok($mod, 'new');
can_ok($mod, 'process_message');     
can_ok($mod, 'print_vitals');
can_ok($mod, 'crand');      

