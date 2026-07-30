# Test script for ODBC.pm

use strict;
use Test::More 'no_plan';
use_ok('DBI');
use_ok('Win32::ODBC');

my $DBI = DBI->connect('dbi:ODBC:ibex',undef,undef, {PrintError=>0, RaiseError=>0});
ok($DBI, "Create DBI object");

my $DB = new Win32::ODBC('ibex');
ok($DB, "Create ODBC object");
tests($DB);

sub tests {
  my $DB = shift;
  my $name = ref($DB);
  $DB->Sql("SELECT count(*) AS cnt FROM drs");
  $DB->FetchRow();
  ok($DB->Data('cnt'),$name . ' $DB->Data()');
  
  $DB->Sql("SELECT TOP 3 num,first,last FROM drs");
  while($DB->FetchRow()){
  	my %hash = $DB->DataHash();
  	ok($hash{'num'}, $name . ' $DB->DataHash()');
  }
  
  {
  	my $flds = join('',sort $DB->FieldNames());
  	ok($flds eq 'firstlastnum', $name . ' $DB->FieldNames()');
  }
  
  $DB->Sql("SELECT TOP 3 um,first,last FROM drs");
  ok($DB->Error(),$name . ' $DB->Error()' );
  
  $DB->Sql("SELECT TOP 3 num,first,last FROM drs");
  ok(! $DB->Error(), $name . ' invalid $DB->Error()');
  
  {
    $DB->Sql('SELECT count(*) AS cnt FROM drs');
    $DB->FetchRow();
    my $cnt = ($DB->Data('cnt') - 1);
    if ($cnt) {
      my (%grab, %grab2);
      $DB->Sql("SELECT TOP $cnt num,first,last FROM drs");
      while($DB->FetchRow()){
      	my %hash = $DB->DataHash();
      	$grab{$hash{'num'}}++;
      	$grab2{$DB->Data('num')} = 1;
      }
    	ok(scalar(keys(%grab)) == $cnt, $name . ' DataHash storage 1');
    	ok(scalar(keys(%grab2)) == $cnt, $name . ' DataHash storage 2');
    }
  }
}