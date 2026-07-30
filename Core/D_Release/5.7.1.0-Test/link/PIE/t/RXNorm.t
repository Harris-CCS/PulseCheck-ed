## RXNorm is used for converting rxnorm codes to
## multum or fdb equivelents.
##
## written by: brad harum
##
## this will do unit testing for all methods
##
use POESIM;
use TPED::DB;
use Data::Dumper;
use Test::More 'no_plan';

my $dbh    = TPED::DB->new();
my $module = 'RXNorm';

use_ok($module);

my $obj = $module->new();
can_ok($obj, 'new');
isa_ok($obj,$module);
ok(ref $obj->{'db'} eq 'TPED::DB',"new() no TPED::DB object argument");

my $obj = $module->new($dbh);
isa_ok($obj,$module);
ok(ref $obj->{'db'} eq 'TPED::DB',"new() with TPED::DB object argument");

can_ok($obj, '_set_error');
$obj->_set_error('this is a test error');
can_ok($obj, 'lasterror');

can_ok($obj,'_init');
ok($obj->_init() && ref $obj->{'db'} eq 'TPED::DB',"_init() no TPED::DB object argument");
ok($obj->_init($dbh) && ref $obj->{'db'} eq 'TPED::DB',"_init() TPED::DB object argument");

can_ok($obj,'_get_drug_id');
my $hash = $dbh->exec_sql("select top 1 drug,multum from multum_denorm where multum <> '' and drug <> ''",'multum')->[0];
ok($obj->_get_drug_id($hash->{'multum'}) eq $hash->{'drug'},"_get_drug_id()");

can_ok($obj,'_get_multum_column_id');
ok($obj->_get_multum_column_id('multum',62509) == 5404,"_get_multum_column_id() type:multum rxcui:62509");

my $args = {
	'to'   => 'rxnorm',
	'from' => 'multum',
	'code' => 5404 
};

$obj->{'args'} = $args;
can_ok($obj,'_translate_to_rxnorm');

my $results = $dbh->exec_sql("select code from rxnconso where sab = 'RXNORM' and suppress = 'N'",'rxnorm');

can_ok($obj,'convert');

my $args = {
	'to'   => 'multum',
	'from' => 'rxnorm',
	'code' => 328161 
};

my $res = $obj->convert($args);
ok($res->{'drug_column_value'} eq 'd00293',"convert() rxnorm:328161 to multum drug column $res->{'drug_column_value'}");
ok($res->{'multum_column_value'} == 2303,"convert() rxnorm:328161 to multum column value $res->{'multum_column_value'}");

