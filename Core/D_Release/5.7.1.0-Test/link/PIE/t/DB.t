## checks all methods in TPED::DB abstract class
## \ibex\link\pie\TPED\DB.pm
##
## tests all public and private methods
##

BEGIN {
	## Sets TPED paths on @INC
	##
	use SETENV;
};

use strict;
use File::Path;
use Test::More qw(no_plan);
use Data::Dumper;

my $results = [];
my $tped_db_object;

open(STDERR,"> c:\\test_stderr.log");
use_ok('TPED::DB');

ok($tped_db_object = TPED::DB->new(),"new() IBEX::DB Object created");
ok($tped_db_object->test_connection(), 'test_connection() Test Connection to database');
ok(! scalar(@{$tped_db_object->exec_sql('BEGIN TRANSACTION')}), 'exec_sql() BEGIN TRANSACTION');
ok(! scalar(@{$tped_db_object->exec_sql('ROLLBACK')}), 'exec_sql() ROLLBACK TRANSACTION');
ok(! scalar(@{$tped_db_object->exec_sql('COMMIT')}), 'exec_sql() COMMIT TRANSACTION');
eval {$results = $tped_db_object->exec_sql("select TOP 1 ibex from pat");};
my $ibex = $results->[0]->{'ibex'};
ok($tped_db_object->test_connection(), 'test_connection()');
eval {$tped_db_object->exec_sql("select TOP 1 ibex from trx",'multum');};
ok( $tped_db_object->Error(),'Error() error status');
ok( $tped_db_object->{'dber'},'TPED::DB Attribute dber ');
ok( $tped_db_object->{'erc'},'TPED::DB Attribute erc error code');
ok( $tped_db_object->{'ern'},'TPED::DB Attribute ern error message');
eval {$tped_db_object->exec_sql("select TOP 1 ibex from trx");};
ok( ! $tped_db_object->Error(),'Error() error status');
ok( ! $tped_db_object->{'dber'},'TPED::DB Attribute dber flag');
ok( ! $tped_db_object->{'erc'},'TPED::DB Attribute erc error code');
ok( ! $tped_db_object->{'ern'},'TPED::DB Attribute ern error message');
ok( sub {eval {$tped_db_object->{'dbh'} = TPED::DB->allocate()};$@},'new() IBEB::DB Object created'.$@);
ok($tped_db_object->test_connection(), '_test_connection() new object');
ok( scalar(@{$tped_db_object->exec_sql("select * from org")}),'exec_sql() - SQL query test');
ok($tped_db_object->exec_sql('BEGIN TRANSACTION'),'exec_sql() SQL BEGIN Transaction');
diag("***** test ibex = $ibex *****");
ok($tped_db_object->exec_sql("update pat set comment = 'TEST SQL' where ibex = '$ibex'"),"exec_sql() Updating comment for IBEX $ibex");
ok($tped_db_object->exec_sql("select comment from pat where ibex = '$ibex'")->[0]->{'comment'} == 'TEST SQL',"exec_sql() Checking BEGIN update");
ok($tped_db_object->exec_sql('ROLLBACK'),'exec_sql() SQL Transaction ROLLBACK');
ok(! $tped_db_object->exec_sql("select comment from pat where ibex = '$ibex' and comment = 'TEST SQL'")->[0]->{'comment'},"exec_sql() ROLLBACK VERIFIED");

ok($tped_db_object->exec_sql('BEGIN TRANSACTION'),'exec_sql() SQL BEGIN Transaction');
ok($tped_db_object->exec_sql("update pat set comment = 'TEST SQL COMMENT' where ibex = '$ibex'"),"exec_sql() Updating comment for IBEX $ibex");
my $cmt = $tped_db_object->exec_sql("select comment from pat where ibex = '$ibex'")->[0]->{'comment'};
ok( $cmt ne 'TEST SQL', "column not updated prior to COMMIT");
$tped_db_object->exec_sql("COMMIT");
my $cmt = $tped_db_object->exec_sql("select comment from pat where ibex = '$ibex'")->[0]->{'comment'};
ok( $cmt eq 'TEST SQL COMMENT', "column updated after to COMMIT");

$tped_db_object->DESTROY();
ok(! defined $tped_db_object,'DESTROY() Object set to undef');

my $tped_db_object  = TPED::DB->new();
my $tped_db_object2 = TPED::DB->new();
ok($tped_db_object eq $tped_db_object2,'new() Only one singleton instance allowed');
diag("-- CHECKING ALL PRIVATE METHODS --");
ok($tped_db_object->test_connection(), 'test_connection() Connection restored');
ok(ref $tped_db_object->_get_dbh() eq 'IBEX::DB', '_get_dbh() Check');
$tped_db_object->_set_dsn();
ok($tped_db_object->_get_dsn() eq 'ibex', '_get_dsn() Check for ibex');
$tped_db_object->_set_dsn('multum');
ok($tped_db_object->_get_dsn() eq 'multum', '_set_dsn() Check set to multum');
$tped_db_object->_set_dsn('ibex');
ok($tped_db_object->_get_dsn() eq 'ibex', '_set_dsn() Check for re-set to ibex');
$tped_db_object->_set_db_error(1,'Error test message');
ok($tped_db_object->{'dber'} && $tped_db_object->{'erc'} && $tped_db_object->{'ern'}, '_set_db_error() attributes set ern,erc,dber');
$tped_db_object->_reset_db_error();
ok(! $tped_db_object->{'dber'} && ! $tped_db_object->{'erc'} && ! $tped_db_object->{'ern'}, '_reset_db_error() attributes reset');
ok($tped_db_object->test_connection(), 'recovered from error');
$tped_db_object = undef;

my $tped_db_object  = TPED::DB->new();

ok(scalar(@{$tped_db_object->exec_sql("select TOP 5 * from multum_denorm",'multum')}), '_set_use_dsn() multum query successful');
ok(scalar(@{$tped_db_object->select_rows("select TOP 5 * from pat where ibex > ?",['1'],'ibex')}), 'multiple rows select_rows() call with place holder');
my $res = $tped_db_object->select_row("select TOP 1 * from pat where ibex > ?",['1'],'ibex');
ok(ref $res eq 'HASH' && $res->{'ibex'} =~ /\d{14}/, 'single row select_row() call with place holder');

diag("testing ascii special characters from 0 to 126 filtered out a-zA-Z and 0-9 characters");
for my $i ( 0..126 ) {
 next unless (  ( $i > 31 && $i < 48 )  || ( $i > 57 && $i < 65 ) || ( $i > 90 && $i < 97 )  || $i > 122 );
 ok( $tped_db_object->execute("update pat set comment = ? where ibex = ?",['test'.chr($i).'comment', $ibex],'' ),"ascii dec value $i character ".chr($i)." execute() update with place holder" );
 my $cmt = $tped_db_object->select_row("select comment from pat where ibex = ?",[$ibex])->{'comment'};
 ok( $cmt eq 'test'.chr($i).'comment',"ascii decimal value $i character was updated in table");
}

