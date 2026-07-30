use strict;

use DBI;
use Cwd;
use Time::Local;
use Archive::Zip qw(:ERROR_CODES :CONSTANTS);

use Data::Dumper;

# Logging functions

my $log_fp;
my %db;
my %sth;
my %prep_sql;
my $run_date_time;
my $multum_mdb_path;

sub create_log_file {
  mkdir 'Logs' unless -e 'Logs';
  # get formatted time in the pattern YYYYMMDDHHmm
  my $run_date_time = formatted_time();
  my $log_file = 'Logs/FDB ' . $run_date_time . '.log';
  open $log_fp, '>'.'Logs/FDB ' . $run_date_time . '.log' or my_die( "Cannot open log file '$log_file'", $! );
  select $log_fp;
  $! = 1;
  select STDOUT;
}

sub logit {
  my $message = scalar(localtime()) . ' : ' . join ( "\n - ", @_ ) . "\n";
  print $message;
  die( "Failed writing to log" ) unless print $log_fp $message;
}


# # Sql functions

sub sql_connect {
  my $odbc = shift;
  my $location = shift;  
  logit ( "Create the '$odbc' ODBC connection" );
  my $rxn_conn = $location ? "driver={SQL Server};Server=$location;Database=$odbc;" : $odbc;
  return DBI->connect('dbi:ODBC:'.$rxn_conn) or my_die ( "Cannot connect to FDB database (odbc=$odbc): ", $DBI::errstr );
}

sub sql_column_info {
  my $db = shift;
  my $tablename = shift;
  my $sth = $db->column_info( '', '', $tablename, '' ) or my_die ( "Cannot get info on table $tablename: " . $db->errstr );
  return $sth;
}

sub sql_do {
  my ( $db, $sql ) = @_;
  $db->do( $sql ) or my_die ( "Fail on 'do' of sql", $sql, $db->errstr );
}

sub sql_execute {
  my $sth = shift;
  unless ( $sth->execute( @_ ) ) {
    my @extra;
    push @extra, join ( ', ', map { "'$_'" } @_ ) if @_;
    push @extra, $sth->errstr;
    my_die ( "Fail on 'execute' of sql", $prep_sql{$sth}, @extra );
  }
  sql_finish ( $sth ) unless $prep_sql{$sth} && $prep_sql{$sth} =~ /^\s*SELECT/;
}


sub sql_finish {
  my $sth = shift;
  delete $prep_sql{$sth};
  $sth->finish();
}

sub sql_prepare {
  my $db = shift;
  my $sql = shift;
  $sql =~ s/^\s*//;
  my $sth = $db->prepare( $sql ) or my_die ( "Fail on 'prepare' of sql\n$sql\n", $db->errstr );
  $prep_sql{$sth} = $sql;
  return $sth;
}

sub sql_fetchrow {
  my $sth = shift;
  my $href =  $sth->fetchrow_hashref();
  if ( $sth->err ) {
    my @extra;
    push @extra, join ( ', ', map { "'$_'" } @_ ) if @_;
    push @extra, $sth->errstr;
    my_die ( "Fail on 'execute' of sql", $prep_sql{$sth}, @extra );
  }
  return $href;
}

sub install_sql {
  my $db = shift;
  my $install_sql = shift;
  my $sql = shift;
  push @{$install_sql}, [ $sql, @_ ];  
  return unless $db;
  my $sth = sql_prepare ( $db, $sql );
  sql_execute ( $sth, @_ );
  sql_finish ( $sth );
}

sub install_sql_safe_drop {
  my ( $db, $install_sql, $table ) = @_;
  my $sql = sprintf (
    "IF EXISTS (SELECT * from sysobjects WHERE id = object_id('%s') and OBJECTPROPERTY(id, 'IsUserTable') = 1) DROP TABLE %s",
    $table, $table );
  install_sql ( $db, $install_sql, $sql );
}

sub process_sql_file {
  my ( $db, $sqlfile, $install_sql, $tables ) = @_;
  
  # Open SQL file
  open ( my $fh, '<', $sqlfile ) or my_die ( "Cannot open $sqlfile: $!" );
  
  # SQL statements are multi-line and end with 'go'
  my $cmd;
  while (my $line = <$fh>) {
    next if $line =~ /^\s*--/ or $line =~ /^\s*$/;  # Skip SQL comments and blank lines
    # End of command found
    if ($line =~ /^\s*go\s*$/i) {
      $cmd =~ s/\s*$//;
      install_sql( $db, $install_sql, $cmd );
      $cmd = ''; # prepare for next command
      next;
    }
    # If statement is a CREATE TABLE, save the table name for later to warn of duplicates and to correlate to data file
    if ($line =~ /CREATE TABLE (\w+)/) {
      my $table = $1;
      $table =~ s/\(.*//;
      if ( $tables ) {
        logit ( "table exists: $table" ) if exists $tables->{ $table };
        $tables->{ $table } = 0; # the value will be the number of rows created
      }
      # Drop the in the table to allow the create
      install_sql_safe_drop ( $db, $install_sql, $table );
    }
    $cmd .= $line;
  }
}


sub formatted_time {
  return ( $run_date_time ) if $run_date_time;
  #get formatted time in the pattern YYYYMMDDHHmmSS
  my ($SS, $MN, $HH, $DD, $MM, $YY) = (localtime( time ))[0..5];
  my $format = $_[0] ? "%04d%02d%02d" : "%04d%02d%02d%02d%02d";
  return sprintf ( $format, $YY + 1900, $MM + 1, $DD, $HH, $MN );
}

sub my_die {
  logit ( @_ );
  exit;
}


#
# Code for creating the Drug Database Updater .zip file
#

sub create_package {
  my $db = shift;
  my $dds_ini_info = shift;
  my $DDB_ini_info = shift;
  my $db_name      = shift;
  my $db_vendor    = shift;

  # the base files that comprise the DDBU
  use constant DRUG_DB_FILES => qw(
    multumdb.gif
    ready.gif
    stop.gif
    install.bat
    install.ibx
    cvshortupd.ibx
    cvrestore.ibx
    updater.vsn
  );

  my $sth = sql_prepare ( $db, 'SELECT * FROM database_info' );
  sql_execute ( $sth );
  my $database_info = sql_fetchrow ( $sth );
  sql_finish ( $sth );
  $database_info->{'data_version'} = int $database_info->{'data_version'};
  if ( lc $database_info->{'domain_name'} eq 'united states' ) {
    $database_info->{'domain_name'} = 'US';
  } else {
    $database_info->{'domain_name'} = 'Ca';
  }
  
  #
  # Prepare for the Database Creation
  #
  # create folders to contain the bcp and .ini files
  foreach my $dir ( 
        ( 'tables', 
          "tables/$db_name", "tables/$db_name/dbo",
          'tables/dosing_decision_support', 'tables/dosing_decision_support/mds', 'tables/dosing_decision_support/dbo')) {
    mkdir $dir unless -e $dir;
  }
  #
  # create the install.ini and associated <table>.bcp files
  #
  open  my $ini, '>', 'tables/install.ini' or my_die( "Cannot create install.ini file" );
  for my $ini_info ( $dds_ini_info, $DDB_ini_info ) {
    logit ( "Create 'install.ini' file and bcp .dat files" );
    for my $table ( sort keys %{$ini_info} ) {
      logit ( "Create the bcp data for table '$table' - $ini_info->{$table} rows" );
      print $ini "$table=$ini_info->{$table}\n";
      my $bcp_file = $table;
      $bcp_file =~ s/\./\//g;
      logit ( "bcp $table out tables/${bcp_file}.dat -T -n -E > NUL" );
      system ( "bcp $table out tables/${bcp_file}.dat -T -n -E > NUL" );
    }
  }
  close $ini;

  my $run_date_time = formatted_time();
  my $package_name = "${db_vendor}_$database_info->{'domain_name'}_$database_info->{'data_version'}_updater_$run_date_time.zip";
  logit ( "Create '$package_name' package\n" );

  # create the Updater Version file
  print "vendor='$database_info->{'vendor'}'\n";
  print "version='$database_info->{'data_version'}'\n";
  print "domain='$database_info->{'domain_name'}'\n";

  open my $fp, '>', 'updater.vsn';
  # Warning: the ' - ' separators are used in install.ibx - make sure changes do not affect the installer
  print $fp  "DDBU 1.1 - $database_info->{'vendor'} - $database_info->{'data_version'} - $database_info->{'domain_name'}\n";
  close $fp;

  print "Preparing to zip files to '$package_name'\n";
  my $zip = Archive::Zip->new();
  foreach my $afile ( DRUG_DB_FILES ) {
    my $member = $zip->addFile($afile);
    if ( $member ) {
      $member->desiredCompressionLevel( COMPRESSION_LEVEL_BEST_COMPRESSION );
    } else {
      die "Error adding $afile";
    }
  }
  
  $zip->addTree( 'Leaflets', 'Leaflets', sub { -f && -r } ) if -e 'Leaflets';
  $zip->addTree( 'tables', 'tables', sub { -f && -r } );

  print "Writing to '$package_name'\n";
  if ( $zip->writeToFileNamed($package_name) != AZ_OK ) {
    my_die ( "Write error writing zip file $package_name" );
  }

  print "Success writing $package_name\n";

  system ( 'rd /S /Q tables' );
  system ( 'rd /S /Q leaflets' )if -e leaflets;
  unlink 'updater.vsn';
}

1;
