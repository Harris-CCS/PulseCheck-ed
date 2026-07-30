#!/bin/perl
use strict;
use warnings;
use DBI;
use Devmsg;
use Data::Dumper; $Data::Dumper::Sortkeys = 1;

## Make sure the proper code system is marked (keyed off ibex..code_systems)
## 1 = ICD-9
## 2 = ICD-10
## 7 = ICD-10 Canada
use constant ICD_CODE_SYSTEM => 2;
use constant ICD_SQL_FILE    => 'icd10_%4d.sql';
use constant ICD_INI_FILE    => 'icd10_%4d.ini';
use constant ICD_VERSION     => 'ICD-10 %4d';

use constant MAX_ICD_NAME        => 76;
use constant MAX_ICD_ALT_NAME    => 300;
use constant ICD_TABLE_NAME      => 'dbo.icd';
use constant ALTER_COLUMN        => "Alter table %s alter column %s\nGO\n";

use constant ICD_TABLE_STRUCTURE => {
  'code'           => { 'type' => 'varchar', 'size' => 10,                'not_nullable' => 1 },
  'type'           => { 'type' => 'char',    'size' => 1,                 'not_nullable' => 1 },
  'name'           => { 'type' => 'varchar', 'size' => MAX_ICD_NAME,      'not_nullable' => 1 },
  'status'         => { 'type' => 'char',    'size' => 1                                      },
  'valid'          => { 'type' => 'char',    'size' => 1                                      },
  'code_system'    => { 'type' => 'int',                                  'not_nullable' => 1 },
  'alternate_name' => { 'type' => 'varchar', 'size' => MAX_ICD_ALT_NAME                       },
};

# Get DB handle for quote() function
my $dbh = DBI->connect('dbi:ODBC:ibex') or die DBI::errstr;

my $datafile = shift;
die "Datafile $datafile does not exist: $!" unless -e $datafile;
open my $datafh, '<', $datafile or die "Cannot open datafile $datafile: $!";

my $year;
if ($ARGV[0]) {
  $year = $ARGV[0] if $ARGV[0] =~ /^\d{4}$/;
} else {
  if ($datafile =~ /(\d{4})/) {
    $year = $1;
  }
}
die "No ICD-10 year given: $!" unless $year;

my $icd_sql_file = sprintf ICD_SQL_FILE, $year;
open my $icdfh, '>', $icd_sql_file or die "Cannot open $icd_sql_file for output: $!";

my $maint_count;

my $version = sprintf ICD_VERSION, $year;
my ($day, $mon, $yr) = (localtime)[3..5];
my $created = sprintf '%04d%02d%02d0000', $yr + 1900, ++$mon, $day;

# Create new content version table if it does not exist and populate it with appropriate info
print $icdfh <<"EOSQL";
IF (NOT EXISTS (SELECT * FROM sysobjects WHERE id=object_id('content_version') AND OBJECTPROPERTY(id, 'IsUserTable') = 1))
  BEGIN
    CREATE TABLE [dbo].[content_version] (
      [vendor] [char](1),
      [date_loaded] [datetime] not null default current_timestamp,
      [date_created] [char](12),
      [version] [varchar](255)
    ) ON [PRIMARY]
  END
GO
IF EXISTS (select * from content_version where vendor = '0')
  BEGIN
    update content_version set version = '$version', date_created = '$created' where vendor = '0'
  END
ELSE
  BEGIN
    insert into content_version (vendor, date_created, version)
    values ('0', '$created', '$version')
  END
GO
EOSQL

$maint_count += 2;
## Don't execute anything if the site is not on a version 5.2 or greater
print $icdfh "if ((select mversion from org where site = 1) < '0502') BEGIN SET NOEXEC ON; END\nGO\n";
$maint_count++;

## Check if the alternate_name column exists, which would be from a 5.2 CV entry
## If it does not exist, add alternate_name and code_system
printf $icdfh "Delete from %s where code_system = %d\nGO\n",
              ICD_TABLE_NAME, ICD_CODE_SYSTEM;
$maint_count++;
printf $icdfh "IF EXISTS (SELECT * FROM sys.indexes " .
              "WHERE object_id = OBJECT_ID('%s') AND name = 'icdkey') ".
              "DROP INDEX [icdkey] ON %s WITH (ONLINE = OFF)\nGO\n",
              ICD_TABLE_NAME, ICD_TABLE_NAME;
$maint_count++;

## Make sure the columns for the icd table are correct
foreach my $column_name (keys %{ICD_TABLE_STRUCTURE()}) {
  print $icdfh alter_icd_column($column_name), "\nGO\n";
  $maint_count++;
}

## Make sure the dxs name column is big enough
print $icdfh "ALTER TABLE dbo.dxs alter column name varchar(300) NOT NULL\nGO\n";

printf $icdfh "CREATE UNIQUE CLUSTERED INDEX icdkey ON %s (code, code_system)\nGO\n", ICD_TABLE_NAME;
$maint_count++;

my $statement_count;
while (<$datafh>) {
#00001 A00     0 Cholera                                                      Cholera
#00002 A000    1 Cholera due to Vibrio cholerae 01, biovar cholerae           Cholera due to Vibrio cholerae 01, biovar cholerae
  my $icd = trim(substr($_, 6, 7));
  my $validity = substr($_, 14, 1) eq '1' ? 'C' : 'I';
  my $short_desc = trim(substr($_, 16, 60));
  my $full_desc = trim(substr($_, 77));
  $short_desc = substr escape_sql($short_desc), 0, MAX_ICD_NAME;
  $full_desc  = substr escape_sql($full_desc),  0, MAX_ICD_ALT_NAME;
  
  printf $icdfh 'INSERT INTO %s (code, type, name, status, valid, code_system, alternate_name) ' .
                "VALUES('%s', 'I', '%s', 'A', '%s', %d, '%s')\nGO\n",
                ICD_TABLE_NAME,
                escape_sql( icd_fmt($icd) ),
                uc($short_desc),
                $validity,
                ICD_CODE_SYSTEM,
                $full_desc;
  $statement_count++;
}

print $icdfh "SET NOEXEC OFF\nGO\n";
$maint_count++;
close $icdfh;

my $icd_ini_file = sprintf ICD_INI_FILE, $year;
open my $ini, '>', $icd_ini_file or die "Cannot open INI file: $!";
print $ini "title=ICD10 ($year)\n";
print $ini "keyword=GO\n";
print $ini "file=$icd_sql_file\n";
print $ini "code_count=" . $statement_count . "\n";
print $ini "record_count=" . ($statement_count + $maint_count) . "\n";
close $ini;

## Method: alter_icd_column
##
## Purpose: create the sql statement for altering a column in the icd table
##
## Parameters: 0 - the column that should get altered
##
## Returns: The sql for altering the column
sub alter_icd_column {
  my $column_name = shift;
  my $column_definition = ICD_TABLE_STRUCTURE->{$column_name};
  my $column = $column_name . ' ' . $column_definition->{'type'};
  $column .= " ($column_definition->{'size'})" if exists $column_definition->{'size'};
  $column .= $column_definition->{'not_nullable'} ? ' NOT NULL' : ' NULL';
  return 'ALTER TABLE ' . ICD_TABLE_NAME . " alter column $column";
}

## Method: escape_sql
##
## Purpose: escape a value suitable for an SQL insert
##
## Parameters: 0 - the value that shuld get escaped
##
## Returns: The value, escaped
sub escape_sql {
  my ($value) = @_;
  if (defined($value)) {
    $value = $dbh->quote( $value );
    $value =~ s/^\s*'//;
    $value =~ s/'\s*$//;
  } else {
    $value = '';
  }
  return $value;
}

sub trim {
  my $str = shift;
  $str =~ s/^\s*//; # trim trailing spaces
  $str =~ s/\s*$//; # trim leading spaces
  return $str;
}

sub icd_fmt {
  my $icd10 = shift;
  if (length($icd10) > 3) {
    my $a = substr($icd10, 0, 3);
    my $b = substr($icd10, 3);
    $icd10 = "$a.$b";
  }
  return $icd10;
}
