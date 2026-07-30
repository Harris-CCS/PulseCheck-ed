# This module provides methods for installing database objects on the target SQL Server.
# Only non-data objects are created here (no tables). Procedures, functions, views, triggers
#   are created using this module by first dropping the object if it exists, then creating it.

package DBUtils;

use strict;
use warnings;

use DBI;
use File::Basename;

use constant CREATE => 'CREATE';
use constant PC     => 'PC';

use constant DB_OBJECT_TYPE => {
  PROCEDURE => 'PROCEDURE',
  FUNCTION => 'FUNCTION',
  VIEW => 'VIEW',
  TABLE => 'TABLE',
  SCRIPT => 'SCRIPT',
};

# Params: 1 SQL script path (required)
sub new {
  my ($class, $args) = @_;

  my $self = {};
  bless $self, $class;

  # SQL path is required.
  return unless $args->{'sql_script_path'} && $args->{'sql_script_path'} =~ /\S/;

  $self->{'sql_script_path'} = $args->{'sql_script_path'};

  return $self;
}

# Main install routine.
sub install_db_objects {
  my $self = shift;

  $self->_connect_db(0);
  if ( my $sth = $self->{db}->prepare( "SELECT name FROM sys.databases WHERE name IN ('fdb_ca','fdb','vantagerx')" ) ) {
    $sth->{ChopBlanks} = 1;
    if ( $sth->execute() ) {
      while ( my $res = $sth->fetchrow_hashref() ) {
        print "Drug Database '$res->{'name'}' is installed\n";
        $self->{'installed_db'}->{lc $res->{'name'}} = 1;
      }
      $sth->finish();
    }
  }
  $self->{db}->disconnect();

  $self->_connect_db(1);
  $self->{db}->do( 'USE ibex' );

  my $error;
  my $skip_error = 0;
  eval {
    print "Writing CREATE tables:\n";
    print $self->_write_object_files(DB_OBJECT_TYPE->{TABLE}, PC());

    print "Writing functions:\n";
    print $self->_write_object_files(DB_OBJECT_TYPE->{FUNCTION}, PC());

    print "Writing views:\n";
    print $self->_write_object_files(DB_OBJECT_TYPE->{VIEW}, PC());

    print "Executing scripts:\n";
    print $self->_write_object_files(DB_OBJECT_TYPE->{SCRIPT}, PC());

    print "Writing CREATE procedures:\n";
    print $self->_write_object_files(DB_OBJECT_TYPE->{PROCEDURE}, CREATE());

    print "Executing CREATE procedures:\n";
    $self->_run_create_db_objects();

    # Write core procedures
    print "Writing PC procedures:\n";
    print $self->_write_object_files(DB_OBJECT_TYPE->{PROCEDURE}, PC());

    print "Done.\n";
  } or do {
    $error = $@;
    $skip_error = 1 if $error =~ /SQL-42S22/i;
    unless ($skip_error) {
      $self->{db}->rollback();
    }
  };

  # Disconnect
  print "An error occurred, so a rollback was performed:\n$error" if $error && ! $skip_error;
  print "Disconnecting from db...\n";
  $self->{db}->disconnect();

  return $self->{log};
}

# Main execution of Sql create procedures.
sub _run_create_db_objects {
  my $self = shift;

  for my $sel (_get_all_files($self->{'sql_script_path'} . '/procedures')) {
    next if $sel !~ /create_(\w*)_search.sql$/;
    if ( $self->{'installed_db'}->{ lc $1 } ) {
      print "Process '$1' info create\n";
      $self->{db}->do('EXECUTE dbo.create_'.$1.'_search');
    }
    else {
      print "Skip '$1' info create - database is not installed\n";
    }
  }
}


# Connect to database.
sub _connect_db {
  my $self = shift;
  my $raise_error = shift;

  my $db_opts = {
    PrintError => 1,
    PrintWarn => 1,
    RaiseError => $raise_error,
    AutoCommit => 1, # $raise_error ? 0 : 1, # was failing to commit tables changes so that e.g. procedures could see them; just commit everything
  };

  $self->{db} = DBI->connect("dbi:ODBC:ibex", undef, undef, $db_opts);

  # Set database
  $self->{db}->do('USE ibex');
  # Set options
  $self->{db}->do('SET ANSI_NULLS ON');
  $self->{db}->do('SET QUOTED_IDENTIFIER ON');
}

# Reads each object file, drops it in the database if it exists, and creates the object in the database.
# If an error occurs, rollback the transaction.
sub _write_object_files {
  my $self = shift;
  my $type = shift;
  my $action = shift;

  # Path under the SQL root where each type of DDL script exists.
  # Functions, procedures, views, triggers.
  my $path;

  if ($type eq DB_OBJECT_TYPE->{FUNCTION}) {
    $path = '/functions';
  }
  if ($type eq DB_OBJECT_TYPE->{PROCEDURE}) {
    $path = '/procedures';
  }
  if ($type eq DB_OBJECT_TYPE->{VIEW}) {
    $path = '/views';
  }
  if ($type eq DB_OBJECT_TYPE->{TABLE}) {
    $path = '/tables';
  }
  if ($type eq DB_OBJECT_TYPE->{SCRIPT}) {
    $path = '/scripts';
  }

  for my $file (_get_all_files($self->{'sql_script_path'} . $path)) {
    # Make sure this is a .sql file.
    next if -d $file || $file !~ /\.sql$/;


    my $obj_name = basename($file);
    $obj_name =~ s/\.sql$//;
    next if $action eq CREATE() && $obj_name !~ /^create_/;
    next if $action ne CREATE() && $obj_name =~ /^create_/;

    print "\tWriting $obj_name\n";

    my $execute_lines = 0;
    open my $fh, '<', $file or print "Can't open $file: $!\n";
    my $lines;
    for my $line (<$fh>) {
      if ($type ne DB_OBJECT_TYPE->{TABLE} && $type ne DB_OBJECT_TYPE->{SCRIPT}) {
          $execute_lines = 1 if $line =~ m/CREATE $type/i;
          next unless $execute_lines == 1;
      }
      # Remove \n line ending and append with windows style \r\n.
      chomp $line;
      $lines .= $line . "\n";
    }
    close $file;

    if ($type eq DB_OBJECT_TYPE->{VIEW}) {
      my $view_name = $obj_name;
      my $qualified_name = $obj_name;
      if ($obj_name =~ /^api_(.*)$/) {
        $view_name = $1;
        $qualified_name = "[api].[$1]";
      }
      $self->{db}->do("IF EXISTS (SELECT * FROM sys.views WHERE name = '$view_name') DROP $type $qualified_name");
    }
    elsif ($type ne DB_OBJECT_TYPE->{TABLE} && $type ne DB_OBJECT_TYPE->{SCRIPT}) {
      my $routine_name = $obj_name;
      my $schema = '';
      if ($obj_name =~ /^api[._](.*)$/) {
        $routine_name = $1;
        $schema = 'api.';
      }
      $self->{db}->do("IF EXISTS (SELECT NULL FROM INFORMATION_SCHEMA.ROUTINES WHERE ROUTINE_NAME = '$routine_name' AND ROUTINE_TYPE = '$type') DROP $type $schema$routine_name");
    }

    $self->{db}->do($lines);
  }
}

# Get all files recursively for the given path.
sub _get_all_files {
  my $path = shift;

  # Open the directory and get the initial directory listing.
  opendir my $dir, $path or die "Unable to open $path: $!\n";
  # Append the full path, remove ./..
  my @files = map { $path . '/' . $_ } grep { !/^\.{1,2}$/ } readdir ($dir);
  closedir ($dir);

  # Check each item and recurse if it's a directory.
  for (@files) {
    if (-d $_) {
      push @files, _get_all_files($_);
    }
  }

  return sort{$a cmp $b} @files;
}

1;
