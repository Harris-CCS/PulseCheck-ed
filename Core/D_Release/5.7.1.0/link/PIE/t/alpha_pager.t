## alpha_pager.pm
## 
## method unit tests
##
## The process_message() is currently failing
## needs to be fixed to use IBEX::Mail::External()
## package correctly and eliminate lib02()
##
use strict; 
use POESIM;
use TPED::DB;
use Test::More 'no_plan';
use Data::Dumper;

my ($site,$instance,$type,$path) = (1,1,'inbound','adt');

my $dbh    = TPED::DB->new();
my $kernel = POESIM->new($type,$path);  
my $paths  = $kernel->{'paths'};

my $heap   = $kernel->create_heap('',$path,$site,$instance,$type);
my $module = 'alpha_pager';

use_ok($module);
my $obj = $module->new();
ok(! ref $obj ,"new() argument fail test");
$obj = $module->new($paths);
can_ok($obj, 'new');
isa_ok($obj,$module);

can_ok($obj, 'process_message');
$heap->{options}->{alphapageaddress}->{val} = '';
ok(! $obj->process_message($heap,$heap->{'options'}),"process_message() email address not set");

delete $heap->{dbh};
$heap->{options}->{alphapageaddress}->{val} = 'Brad_Harum@optum.com';
ok( ! $obj->process_message($heap,$heap->{'options'}),"process_message() FAILED FOR SMTP MESSAGE SEND");
diag("process_message() CURRENTLY FAILING FOR SMTP MESSAGE FIX ME");
ok( ref $heap->{'dbh'} eq 'TPED::DB',"process_message() DB handle dynamically set");

