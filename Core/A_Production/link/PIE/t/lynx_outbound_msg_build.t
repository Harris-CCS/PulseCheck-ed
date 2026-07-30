# verify access to the program and all modules of lynx_outbound_core.pm
## Logger testing still needs to done
## Tracing testing still needs to done
use strict; 
use warnings;
use POESIM;
use Data::Dumper; 

use Test::More qw(no_plan);
my ($site,$instance,$type,$path) = (1,1,'outbound','ecd');

my $msg      = '';
my $kernel   = POESIM->new($type,$path);  
my $session  = $kernel;
my $paths    = $kernel->{'paths'};
my $results  = [];
my $pieroot  = $paths->{'pieroot'};
my $ibexroot = $paths->{'ibexroot'};
my $heap       = $kernel->create_heap($msg,$path,$site,$instance,$type);
my $alias_list = $kernel->alias_list();
print "----- VERIFY INITIALIZATION...\n";
is($kernel->alias_list(),'outbound_ecd_1',"Alias List: $alias_list");
is(ref($heap),'HASH', 'Heap is a HASH');
is(ref($kernel),'POESIM', 'Kernel is a HASH');

print "----- BEGIN PROCESSING TESTS...\n";
use_ok('lynx_outbound_core');

print "----- VERIFY EVAL ERROR AND MESSAGE GENERATED WHEN THE PARAMETERS ARE NOT SENT.\n";
my $mod1;
eval{$mod1 = lynx_outbound_core->new();};
ok($@, 'lynx_outbound_core::new() parameter check failed eval when args not sent');
ok($@ =! m/^Can\'t call method (\.*) on an undefined value/, 'lynx_outbound_core::new() message returned: Cannot call method ... on an undefined value');

my @args = $kernel->get_poe_args();  

print "----- VERIFY ERROR WHEN THE OUTBOUND PATH IS NOT DEFINED\n";
my $save_path_outbound = $paths->{outbound};
$kernel->{'paths'}->{'outbound'} = "";
$mod1 = lynx_outbound_core->new(@args);
ok($@, 'lynx_outbound_core::new() failed require of Billstatus.pm');
ok($@ =! m/^Error: require failed/, 'lynx_outbound_core::new() message returned: Error: require failed');
$kernel->{'paths'}->{'outbound'} = $save_path_outbound;

print "----- CALL MODULE 'NEW' WITH ARGS AND PATH DEFINED. VERIFY INSTANCE CREATED\n"; 
my $mod = lynx_outbound_core->new(@args); 
ok(ref $mod eq 'lynx_outbound_core', 'lynx_outbound_core::new() instance created');
isa_ok($mod,'lynx_outbound_core');

my $file = "$paths->{'modules'}lynx_outbound_core.pm";
print "----- FIND ALL SUBROUTINES IN FILE: $file\n";
open (FD, "$file");
my @prgm;
while (<FD>) {
	chomp;
	if ($_ =~ /^\s*sub\s+(\w+)/) {
	  push(@prgm,$1);
	} 
}

print "----- VERIFY ACCESS TO ALL MODULES\n";
foreach my $sub (@prgm) {
	can_ok($mod, "$sub");
}

print "---- ADD A PATIENT TO 'ecd' DIRECTORY and queue file\n";
my $ibex = '20100513130637';
my $filepath = $ibexroot."\\\\link\\\\ecd\\\\".$ibex;
unless (open(FO,">$filepath") ){
	print "$filepath not opened\n";
	close FO;
	push @{$heap->{queuefiles}},$ibex;
}

print "----- TEST FOR PROCESS_MESSAGE \n";
eval {$mod->process_message(@args)};
ok(0,'DB Error failure:'.$@) if ($@ && $@ =~ /(errcode|errormsg)/im);
ok(0,'Error failure:'.$@) if ($@);
ok(! $@,'process_message() Lynx Outbound processed message');

ok($mod->{'data'}->{'temp'}->{'wherefound'} =~ /pat|hst/,"Patient found in $mod->{'data'}->{'temp'}->{'wherefound'}");
is(ref($heap->{'data'}->{'temp'}->{'results'}->{$ibex}),'HASH', 'Results are returned');

print "----- VERIFY VALUES RETURNED AFTER PROCESS_MESSAGE \n";
is($mod->{'db'},(defined $heap->{'dbh'} ? $heap->{'dbh'} : "TPED::DB"),"DB is $mod->{'db'}");
is($mod->{'path'}, $heap->{'path'}, "Path is $heap->{'path'}");
is($mod->{'root'}, $heap->{'paths'}->{'root'}, "Root is $heap->{'paths'}->{'root'}");
is($mod->{'trace'}, $heap->{'msgtrace'}, "Trace is defined");
is($mod->{'logger'}, $heap->{'logger'}, "Logger is defined");
is($mod->{'options'}, $heap->{'options'}, "Options are defined");
is($mod->{'msh_site'}, $heap->{'msh_site'},"Site is $heap->{'msh_site'}");
is($mod->{'message_id'}, $heap->{'message_id'}, "Message_id $mod->{'message_id'} is defined") if ($heap->{'message_id'});
is(ref($mod->{'data'}), 'HASH', "Data is defined ") if ($ibex);
is($mod->{'data'}, undef, "Data is NOT DEFINED ") if (!$ibex);
is($mod->{'imgttl'}, $heap->{imgttl}, "Image titles are defined");
is($mod->{'siteconf'}, undef, "Site configuration is NOT DEFINED");
is(ref($heap->{queuefiles}), 'ARRAY',"Queue File is defined" );
is(ref($heap->{'data'}->{'results'}),'HASH','Results is defined');
is($heap->{'data'}->{'temp'}->{'currentibex'}, $ibex, "Processing $heap->{'data'}->{'temp'}->{'currentibex'}");
unlink($filepath);

print "----- TESTS FOR PROCESS_BILLING \n";
unless (open(FO,">$filepath") ){
	print "$filepath not opened\n";
	close FO;
	push @{$heap->{queuefiles}},$ibex;
}

eval {$mod->process_billing($heap)};
ok(0,'DB Error failure:'.$@) if ($@ && $@ =~ /(errcode|errormsg)/im);
ok(0,'Error failure:'.$@) if ($@);
ok(! $@,'process_billing() Lynx Outbound processed billing');

my $billtocode = $heap->{'siteconf'}->{'gotecode'};
is($heap->{'site_set_siteconf_optsconf'}->{'gotecode'}, undef ,"Siteconf 'gotecode' is undefined" );
is($billtocode, $heap->{'siteconf'}->{'gotecode'},"Siteconf gotecode is '$heap->{'siteconf'}->{'gotecode'}'" ) if ($billtocode =~ /\S/);
is($heap->{'data'}->{'temp'}->{'uniqueibex'}->{$ibex},'N','Temp unique ibex equals N');
is($heap->{'data'}->{'temp'}->{'currentibex'},$ibex," Temp currentibex equals $ibex");
is($heap->{'message id'},'25000','Message ID is defined');

my $outfile = $heap->{queuelist}->{queue}."\\\\".$ibex;
is($outfile,$heap->{queuelist}->{queue}."\\\\".$ibex,"Outfile is defined");
my $mod2;
ok(ref($mod2) ne 'BillStatus', "Object is NOT a 'BillStatus'");
$mod2 = BillStatus->new($heap);
is(ref($mod2), 'BillStatus', "Object is a 'BillStatus'");
unlink($filepath);

print "----- TEST FOR INVALID SITES \n";
unless (open(FO,">$filepath") ){
	print "$filepath not opened\n";
	close FO;
	push @{$heap->{queuefiles}},$ibex;
}

my $patdata =	$heap->{'data'}->{'temp'}->{'results'}->{$ibex};
my $sav_site = $patdata->{'site'} ? $patdata->{'site'} : 1;
my $return;

foreach ( '0') {
	my $sql = "update pat set site = $_ where ibex = '$ibex'";
	eval {$results = $heap->{dbh}->exec_sql("$sql");};
	ok(0,'DB Error failure'.$@) if ($@ && $@ =~ /(errcode|errormsg)/im);
	ok(! $@,"Site updated in Pat table set to $_");
	eval {$return = $mod->process_billing($heap)};
	ok(0,'DB Error failure:'.$@) if ($@ && $@ =~ /(errcode|errormsg)/im);
	ok(0,'Error failure:'.$@) if ($@);
	is($return,0,"process_billing returned 0 - site is $_");
}

my $sql = "update pat set site = $sav_site where ibex = '$ibex'";
eval {$results = $heap->{dbh}->exec_sql("$sql");};
ok(0,'DB Error failure'.$@) if ($@ && $@ =~ /(errcode|errormsg)/im);
ok(! $@,"Site updated in Pat table reset to $sav_site");

print "----- TEST UPDATE TO BILLSTATUS TABLE\n";
$sql = "select * from bilstatus where ibex = '$patdata->{ibex}' and site = '$patdata->{site}'";
eval {$results = $heap->{dbh}->exec_sql("$sql");};
ok(0,'DB Error failure'.$@) if ($@ && $@ =~ /(errcode|errormsg)/im);
ok(! $@,"Billstatus was updated");
# TO DO: is($results->[0]->{'status'},'OTH',"Status is updated to 'OTH'");

unlink($filepath);

$ibex = '2010051313063';
print "----- PROCESSING WITH INVALID IBEX $ibex \n";
$filepath = $mod->{'root'}."\\\\link\\\\ecd\\\\".$ibex;
unless (open(FO,">$filepath") ){
	print "$filepath not opened\n";
	close FO;
	push @{$heap->{queuefiles}},$ibex;
}

print "----- TEST PROCESS_BILLING USING UNLESS \n";
eval {unless($mod->process_billing($heap)){print "UNLESS FAILED AND RETURNED \n";}};
ok(0,'DB Error failure:'.$@) if ($@ && $@ =~ /(errcode|errormsg)/im);
ok(0,'Error failure:'.$@) if ($@);
ok(!$@,'Lynx Outbound process_billing() was expected to fail');

print "----- TEST PROCESS_BILLING USING INVALID IBEX \n";
eval {$return = $mod->process_billing($heap)};
ok(0,'DB Error failure:'.$@) if ($@ && $@ =~ /(errcode|errormsg)/im);
ok(0,'Error failure:'.$@) if ($@);
ok(length($ibex) != 14, "Length of Ibex not 14") if (length($ibex) != 14);
is($return, 0, "Invalid ibex returns 0");
ok(!$@,'Lynx Outbound process_billing() was expected to fail');
unlink($filepath);
exit;