# verify access to the program and all modules for liblynx.pm

use strict; 
use warnings;
use Test::More tests => 4;

use POESIM;
	
# Create Test HEAP
my ($site,$instance,$type,$path) = (1,1,'outbound','ecd');
my @args     = ();
my $kernel   = POESIM->new($type,$path); 
my $session  = $kernel; 
my $paths    = $kernel->{'paths'};
my $pieroot  = $paths->{'pieroot'};
my $ibexroot = $paths->{'ibexroot'};
my $heap     = $kernel->create_heap('',$path,$site,$instance,$type);

require_ok('liblynx.pm') or exit;

my $lib = PIE::LIBLYNX->new($heap);
isa_ok($lib,'PIE::LIBLYNX');

can_ok($lib, 'new');
can_ok($lib, 'mail_status');
