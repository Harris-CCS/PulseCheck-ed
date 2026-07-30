## Unit test for pat_lookup in order_num_core.pm
##
## The process_message() is tested in order_num_core_process.t,
## only testing pat_lookup().
##
## written by: brad harum
##
##
use strict;
use POESIM;
use TPED::DB; 
use Test::More 'no_plan';

my ($site,$instance,$type,$path) = (1,1,'inbound','order');
my $kernel = POESIM->new($type,$path);

my $dbh = TPED::DB->new();
my $ibex_hst = $dbh->exec_sql("SELECT TOP 1 ibex FROM hst where medrec > '' AND acctnum > '' AND fname > '' AND lname > '' AND site = '1'")->[0]->{'ibex'};
my $ibex_pat = $dbh->exec_sql("SELECT TOP 1 ibex FROM pat where medrec > '' AND acctnum > '' AND fname > '' AND lname > '' AND site = '1'")->[0]->{'ibex'};

use_ok('order_num_core');
my $mod = order_num_core->new($kernel->{'paths'});
$mod->{'db'}       = $dbh;
$mod->{'msh_site'} = 1;

isa_ok($mod,'order_num_core');
can_ok($mod,'new');
can_ok($mod,'pat_lookup');
can_ok($mod,'process_message');

my $results;
eval{$results = shift(@{$mod->pat_lookup('ibex',$ibex_hst)});};
ok(! $@,"pat_lookup() call for $ibex_hst");
for my $key (keys %{$results}) {
	ok($results->{$key} =~ /\S/,"HST query field:$key for ibex: $ibex_hst");
}

eval{$results = shift(@{$mod->pat_lookup('ibex',$ibex_pat)});};
ok(! $@,"pat_lookup() call for $ibex_pat");

for my $key (keys %{$results}) {
	ok($results->{$key} =~ /\S/,"HST query field:$key for ibex: $ibex_hst");
}
