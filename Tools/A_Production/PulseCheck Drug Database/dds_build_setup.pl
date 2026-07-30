use strict;
use DBI;

my $DB = DBI->connect('dbi:ODBC:ibex') || die ("Failed to connnect to database: $DBI::errstr");
do_sql("IF EXISTS (SELECT dbid FROM master..sysdatabases WHERE name='dds_build')
          BEGIN
            DROP DATABASE dds_build
          END", '(SQL-24000)');
do_sql("IF NOT EXISTS (SELECT dbid FROM master..sysdatabases WHERE name='dds_build')
          BEGIN
            CREATE DATABASE dds_build
          END", '(SQL-24000)');
do_sql("IF EXISTS (SELECT dbid FROM master..sysdatabases WHERE name='dosing_decision_support')
          BEGIN
            DROP DATABASE dosing_decision_support
          END");

do_sql ( "USE dds_build" );

foreach ( 'Base', 'FDB', 'FDBDosing', 'MULTUM', 'SNOMED' ) {
	my $sql_file = 'dds_files/build SQL/BuildDatabaseSetup_' . $_ . '.sql';
	print "LOAD: '$sql_file'\n";
	open ( my $fp, $sql_file ) or die ( "Can't open '$sql_file'" );
	my @sql_commands;
	foreach my $line ( <$fp> ) {
		if ( $line =~ /^\s*GO/ ) {
			next if $line !~ /\S/;
			do_sql ( join ( '', @sql_commands ), 'There is already an object named' );
			@sql_commands = (); 
		} elsif ( $line =~ /\S/ ) {
			push @sql_commands, $line;
		}
	}
	do_sql ( join ( '', @sql_commands ), 'There is already an object named' ) if @sql_commands;
}

sub do_sql {
  my $sql = shift;
  my $fail_ok = shift;
  
  my $sth = $DB->prepare($sql);
  die ( "Fail on 'prepare' of sql\n$sql\n" . $sth->errstr . "\n" )  if $sth->err;
  $sth->execute();
  if ( $sth->err && $sth->errstr !~ /\Q$fail_ok\E/i ) {
	  die ( "Fail (" . $sth->err . ") on 'execute' of sql\n$sql\n" . $sth->errstr . "\n" );
	}
}
