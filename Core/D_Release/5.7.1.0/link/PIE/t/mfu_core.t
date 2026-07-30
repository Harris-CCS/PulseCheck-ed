# verify access to the program and all modules for mfu_core.pm

use strict; 
use POESIM;
use Test::More 'no_plan';

# new
# process_message 
# mfn_frm 
# update_order_defaults 
# update_ord_defaults 
# update_order_codes 
# clean_up_old_queries

my ($site,$instance,$type,$path,$msg,$mod) = (1,1,'inbound','mfu','','');

use_ok('mfu_core');

my $kernel = POESIM->new($type,$path);
my $paths  = $kernel->{'paths'};
my $mod = mfu_core->new($paths);

can_ok($mod,'new');
can_ok($mod,'mfn_frm');  
can_ok($mod,'update_order_defaults');
can_ok($mod,'update_ord_defaults');
can_ok($mod,'update_order_codes');
can_ok($mod,'clean_up_old_queries');
