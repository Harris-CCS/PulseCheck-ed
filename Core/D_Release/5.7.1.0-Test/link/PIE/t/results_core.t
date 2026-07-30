# verify access to the program and all modules for results_core.pm

use strict;
use POESIM; 
use Test::More 'no_plan';

my $kernel = POESIM->new('inbound','results');  
my $paths  = $kernel->{'paths'};

use_ok('results_core');
                     
my $mod = results_core->new($paths);
isa_ok($mod,'results_core');
can_ok($mod, 'new');
can_ok($mod, 'process_message');
can_ok($mod, 'mail_results');  

