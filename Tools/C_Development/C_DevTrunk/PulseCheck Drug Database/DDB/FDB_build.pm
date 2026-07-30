#!/usr/bin/perl
use strict;
use warnings;

use File::Copy;
use File::Find;
use File::Basename;
use Data::Dumper;
use Cwd;
use Archive::Zip qw( :ERROR_CODES );

use DDB::utils;

use constant {
  US => 'United States',
  CA => 'Canadian',
  COPYRIGHT => 'Copyright.txt',
  MED => 'Med',
  ORDER => 'Order',
  INTEROP => 'Interop',
  RXNORM => 'Rxnorm',
};

my ( $FDB_Files, $FDB_net_location, $FDB_locale, $FDB_db_name, $FDB_prod_info, $FDB_trim, @DB_INFO );

sub initialize {
  my $db_name = shift;

  $FDB_db_name = $db_name;

  if ( $db_name eq 'fdb' ) {
    $FDB_Files  = 'FDB_US_files/';
    # Remove the colon for now.
    # Later on, when we put the sourcedrive and this together, we'll see if we need it or not.
    # Winston Murdock, 05/06/2019.
    $FDB_net_location  = '\\Drug Databases\\FDB\\Downloads\\';
    $FDB_locale = US();
    $FDB_prod_info = 'NDDF_PRODUCT_INFO.TXT';
    $FDB_trim = 26;
    @DB_INFO = (
      [
        MED(),
        'NDDF Plus DB',
        'NDDF Plus DDL',
        $FDB_prod_info
      ],
      [
        ORDER(),
        'ORDERVIEW DB',
        'ORDERVIEW DDL',
        'OVW_PRODUCT_INFO.TXT'
      ],
    );
  }
  elsif ( $db_name eq 'fdb_ca' ) {
    $FDB_Files = 'FDB_Ca_files/';
    # Remove the colon for now.
    # Later on, when we put the sourcedrive and this together, we'll see if we need it or not.
    # Winston Murdock, 05/06/2019.
    $FDB_net_location  = '\\Drug Databases\\FDB_ca\\Downloads\\';
    $FDB_locale = CA();
    $FDB_prod_info = 'IDDF_PRODUCT_INFO.TXT';
    $FDB_trim = 24;
    @DB_INFO = (
      [
        MED(),
        'IDDF-CA DB',
        'IDDF-CA DDL',
        $FDB_prod_info
      ],
    );
  }
  elsif ( $db_name eq 'fdb_interop' ) {
    $FDB_Files = 'FDB_interop_files/';
    $FDB_net_location  = ':\\Drug Databases\\TRITON\\Downloads\\Interoperability - TEL248518D\\';
    $FDB_locale = US();
    $FDB_prod_info = '';
    $FDB_trim = 21;
    @DB_INFO = (
      # [
        # INTEROP(),
        # 'NDDF Plus DB',
        # 'NDDF Plus DDL',
        # COPYRIGHT(),
      # ],
      [
        RXNORM(),
        'NDDF Plus DB',
        'NDDF Plus DDL',
        '',
      ],
    );
  }
}

sub extract_files {
  my $sourcedrive = shift;

  my ( $DB_TYPE, $DB_LOC, $DDL_LOC, $INFO_FILE );

  my $USE_EXISTING = '';
  if ( -e $FDB_Files . COPYRIGHT() ) {
    $DB_TYPE = $DB_INFO[0]->[0];
    $DB_TYPE .= '/' . $DB_INFO[1]->[0] if $DB_INFO[1] && -e $FDB_Files . $DB_INFO[1]->[3];
    if ( $FDB_prod_info ) {
      open my $fp, '<', $FDB_Files . $FDB_prod_info;
      my $version = <$fp>;
      close $fp;
      chomp $version;
      print "Current data version = '$version'\n";
    }
    while ( $USE_EXISTING ne 'y' && $USE_EXISTING ne 'n' ) {
      print "Do you want to use the existing $FDB_locale '$DB_TYPE Knowledge' ('y' or 'n')? ";
      $USE_EXISTING = lc readline STDIN;
      chomp $USE_EXISTING;
    }
  } else {
    $USE_EXISTING = 'n';
  }

  my $USE_VERSION;
  if ( $USE_EXISTING eq 'n' ) {
    # locate the FDB files and allow the user to select which one to run
    my @version;
    # After "upgrading" this server to Windows Server 2012 (per Harris CIT requirements),
    # this does not list the available updated on F: anymore.
    # Greg and I tested this out.  If we use the full path (\\ros-fs-p01.harriscomputer.com\common$)
    # rather than F: to access the files, we're good.
    # Thusly, we need to edit this.  If the length of sourcedrive is one,
    # then it's just a drive letter, and we'll need to append the colon.
    # If the length is greater than one, then it's a fullly qualified path
    # and we won't need to specify the colon.
    # Winston Murdock, 05/06/2019.
    # print "sourcedrive = $sourcedrive$FDB_net_location\n";
    # if ( opendir ( my $dp, $sourcedrive . $FDB_net_location ) ) {
    my $dirtoopen = "";
    if (length($sourcedrive) eq 1)
    {
      # drive letter, need to use the colon.
      $dirtoopen = $sourcedrive . ":" . $FDB_net_location;
    }
    else
    {
      # Full path, do not need to use the colon.
      $dirtoopen = $sourcedrive . $FDB_net_location;
    } # end if (length sourcedrive)
    print "sourcedrive = $dirtoopen\n";
    if ( opendir ( my $dp, $dirtoopen ) ) {
      @version = grep { /^[^\.]/i } readdir $dp;
      closedir $dp;
    }
    $USE_VERSION = 1;
    for ( @version ) {
      printf "%2d - %s\n", $USE_VERSION, $version[$USE_VERSION-1];
      $USE_VERSION++;
    }
    while ( $USE_VERSION < 1 || $USE_VERSION > @version ) {
      print "Select FDB 'Med/Order Knowledge' $FDB_locale package to process: ";
      $USE_VERSION = readline STDIN;
      chomp $USE_VERSION;
      $USE_VERSION =  $USE_VERSION =~ /^(\d*)$/ ? $1 : 0;
    }
    $USE_VERSION = $version[$USE_VERSION-1];


    system( 'rd /S /Q "' . $FDB_Files . '"' );
    mkdir $FDB_Files or my_die ( "Failed folder creation for '$FDB_Files'" );

    my $DB_BASE = $sourcedrive . $FDB_net_location . $USE_VERSION . '\\';

    for my $sel ( @DB_INFO ) {
      my ( $DB_TYPE, $DB_LOC, $DDL_LOC, $INFO_FILE ) = @{$sel};

      my_die( $FDB_locale . "'$DB_TYPE Knowledge'  $USE_VERSION\\$INFO_FILE file not found" ) unless -e $DB_BASE . $INFO_FILE;

      # Get the list of files and content
      for my $LOC_SEL ( $DB_LOC, $DDL_LOC ) {
        my $NET_SEL = $LOC_SEL;
       # $NET_SEL =~ s/ /_/g;
        mkdir $FDB_Files . $LOC_SEL;
        my $NET_ZIP = $DB_BASE . ( -e $DB_BASE . $NET_SEL  . '.zip' ? '' : "$NET_SEL\\" )  . $NET_SEL  . '.zip';
        my $LOC_ZIP = $FDB_Files . $LOC_SEL . '/' . $LOC_SEL . '.zip';
        logit ( "Copying '$LOC_SEL.zip' file" );
        print "copy $NET_ZIP, $LOC_ZIP;\n";
        copy $NET_ZIP, $LOC_ZIP;
        logit ( "Processing '$LOC_ZIP' file" );
        my $zip = Archive::Zip->new( $LOC_ZIP ) || my_die( "Cannot open FDB $DB_TYPE Knowledge $LOC_ZIP' archive" );
        $zip->extractTree( $LOC_SEL, $FDB_Files . $LOC_SEL );
      #  unlink $LOC_ZIP;
      }
      copy $DB_BASE . $INFO_FILE, $FDB_Files . $INFO_FILE;
    }

    # do last to show that all other extracts are complete
    copy $DB_BASE . $FDB_prod_info, $FDB_Files . 'IDDF DB' . 'IDDF.CEC' if $FDB_db_name eq 'fdb_ca_demo';
    copy $DB_BASE . COPYRIGHT(), $FDB_Files . COPYRIGHT();
  }

  # kludge to fix path name for Canadian content
  if ( $FDB_locale eq CA() ) {
    unless ( -d $FDB_Files.'IDDF-CA DB/MinMax/MINMAX 2.1/MinMax Pediatric Dosing' ) {
      my $current_folder = cwd();
      chdir $FDB_Files.'IDDF-CA DB/MinMax/MINMAX 2.1';
      unless ( rename ( 'Pediatric Dosing', 'MinMax Pediatric Dosing' ) ) {
        my_die ( "Missing '${FDB_Files}IDDF-CA DB/MinMax/MINMAX 2.1/MinMax Pediatric Dosing' - rename the file");
      }
      chdir $current_folder;
    }
  }
}


our @install_sql;

sub create_tables {
print "create_tables\n";
  my $db = $_[0];

  # only include the sql adjusting 'ibex' table for the updater package
  process_sql_file ( undef, '.\\DDB\\IBEX_adjust.sql', \@install_sql );

  # The 'ibex' ajustments did a 'USE ibex' - return to the propcer database
  install_sql ( $db, \@install_sql, 'USE ' . $FDB_db_name );

  for ( @DB_INFO ) {
    create_fdb( @_,  @{$_} );
  }

  exit if $FDB_db_name eq 'fdb_interop';

  create_rxnorm( @_ );

  create_database_info( @_ );

  open my $install_sql, '>', 'tables\install.sql' or my_die( "Cannot create 'install.sql' file" );
  print $install_sql Dumper ( \@install_sql );
  close $install_sql;
}

our @found_files;
our @needed_files;
our @datafiles;
our %tables;

sub create_fdb {
  my ( $db, $rxn_location, $ini_info, $db_type, $db_loc, $ddl_loc, $info_file ) = @_;

  @needed_files = ();
  @found_files  = ();
  @datafiles    = ();
  %tables       = ();

  logit ( "Start table creation for $FDB_locale '$db_type Knowledge'" );

  # Find all SQL files in the 'NDDF Plus DDL' directory
  find( \&sql_server_files, $FDB_Files . $ddl_loc );
  if ( $db_type eq MED() || $db_type eq INTEROP() || $db_type eq RXNORM() ) {
    #
    # FDB 'Med Knowledge' directory structure definition:
    #
    # {feature}/{subfeature}/*SQL_SERVER.SQL
    #
    # where {feature} is the main FDB feature (e.g., "Dosage Range Check" or "NDDF Descriptive and Pricing"
    #       {subfeature} is composed of a mnemonic and version number (e.g., "DRCM 3.1" or "NDDF BASICS 3.0"
    #
    # Build list of SQL files by feature, mnemonic and version
    #
    my %files_by_version;
    for my $file (@found_files) {
      my ($feature, $subfeature, $datafile );
      if ( $FDB_db_name eq 'fdb_ca_demo' ) {
        ($feature, $subfeature, $datafile) = (split /\//, $file)[1, 2, -1];
      }
      else {
        ($feature, $subfeature, $datafile) = (split /\//, $file)[2, 3, -1];
      }
      logit ( "Feature '$feature' - id/version '$subfeature' - datafile - '$datafile'" );
      my ($mnemonic, $version) = (substr( $subfeature, 0, rindex( $subfeature, ' ' ) ), substr( $subfeature, rindex( $subfeature, ' ') + 1 ));
      push @{ $files_by_version{ $feature }{ $mnemonic }{ $version } }, $file;
    }
    #
    # Now get the SQL file for the newest version
    #
    for my $feature (keys %files_by_version) {
      for my $mnemonic (keys %{ $files_by_version{ $feature } }) {
        my $latest_ver = (sort { $b <=> $a } keys %{ $files_by_version{ $feature }{ $mnemonic } })[0];
        push @needed_files, @{ $files_by_version{ $feature }{ $mnemonic }{ $latest_ver } };
      }
    }
  } else { # Order View
    @needed_files = @found_files;
  }

  my @datafile_dirs;
  for my $sqlfile (@needed_files) {
    # Retain datafile directories for later
    my $tfile = $sqlfile;
    $tfile =~ s| DDL/| DB/|;
    $tfile =~ s|[^/]+\.SQL$||i;
    push @datafile_dirs, $tfile;
    process_sql_file ( $db, $sqlfile, \@install_sql, \%tables );
  }

  if ( $FDB_db_name eq 'fdb_ca_demo' ) {
    push @datafiles, sort map { $FDB_Files . $db_loc . '/' . $_ } keys %tables;
  }
  else {
    # Find all data files for all feature/sub-feature
    for my $subdir (@datafile_dirs) {
      find( \&data_files, $subdir );
    }
  }

  if ( $info_file ) {
    my $fh;
    my $datafile = $FDB_Files . $info_file;
    unless ( open $fh, '<', $datafile ) {
      my_die ( "Cannot open datafile $datafile: $!" );
    }
    my $production_date = <$fh>;
    chomp $production_date;
    $production_date = sprintf '%04d-%02d-%02d', unpack 'A4A2A2', $production_date;
    my $sql = "INSERT INTO $FDB_db_name.." . substr ( $info_file, 0, -4 ) . ' VALUES (?)';
    my $sth = sql_prepare( $db, $sql );
    sql_execute( $sth, $production_date );
    sql_finish( $sth );
  }

  logit ( 'Loading data into the tables' );
  my @mismatch_errors;
  sql_do( $db, 'SET DATEFORMAT ymd' );
  for my $datafile ( @datafiles ) {
    my $tablename = my $filename = basename $datafile;
    my $full_tablename = $FDB_db_name . '.dbo.' . $tablename;

    #
    # Get type information for all columns for the current table
    #
    # Store column name and type by defined order
    # Will need column type to determine if we need to handle datetime data type
    my @columns;
    my $has_datetime;
    my $sth = $db->column_info( '', '', $tablename, ''  ) or my_die ( "Failed 'column_info' of table '$tablename'", $db->errstr );
    while (my $href = $sth->fetchrow_hashref() ) {
      @{ $columns[ $href->{'ORDINAL_POSITION'} - 1 ] }{ 'type', 'column', 'nullable' } = ($href->{'TYPE_NAME'}, $href->{'COLUMN_NAME'}, $href->{'NULLABLE'});
    }
    $sth->finish();
    for my $sel ( @columns ) {
      if ( $sel->{'type'} eq 'datetime' ) {
        $has_datetime = 1;
        last;
      }
    }

    if ( $FDB_db_name eq 'fdb_ca_demo' ) {
      $datafile = $FDB_Files . $db_loc . '/' . substr ( $tablename, 0, ( index $tablename, '_' ) ) . '.CEC';
      logit ( $tablename . '.CEC' );
    }
    else {
     print "$datafile\n";
      logit ( substr ( $datafile, $FDB_trim ) );
    }

    if ( 1 ) {

      $has_datetime = 1 if $FDB_db_name eq 'fdb_ca_demo';

      my $full_datafile = cwd() . '/' . $datafile;

      if ( $has_datetime ) {
        # Write a temp file that formats the datetime so that it will bulk load and use it
        $full_datafile .= '.tmp';
        open my $fh_out, '>', $full_datafile || my_die ( "Cannot open output datafile $full_datafile: $!" );
        open my $fh_in,  '<', $datafile      || my_die ( "Cannot open input datafile $datafile: $!" );

        while (my $row = <$fh_in>) {
          chomp $row;
          $row =~ s/[^\w ~!@#\$\%&\*()_\-+={}\[\]\|\\:;"'<,>\.\?\/]//g; # strip non-printable characters
          $row =~ s/\s*$//;
          next unless $row;
          # Due to the limitations of the split command, we must append a ' ' to handle NULL values on the end of the list
          $row .= ' ' if substr ($row, -1) eq '|';
          # Get data - empty values should be 'undef'
          my @data = map { length $_ && $_ ne ' ' ? $_ : ''; } grep !/^\|$/, split /(\|)/, $row;
          my_die ( "Column number mismatch ($tablename) data:" . scalar @data . " table def:" . scalar @columns ) unless @data == @columns;
          # Find and adjust date columns to allow the bulk load
          for (my $i = 0; $i < @data; $i++) {
            $data[$i] =~ s/\s*$// if $data[$i];
            if ($columns[$i]->{'type'} eq 'datetime' ) {
              $data[$i] = $data[$i] =~ /^\d{8}$/ && int $data[$i] > 0 ?  sprintf ( '%04d-%02d-%02d', unpack ( 'A4A2A2', $data[$i] ) ): '';
            }
          }
          # Write out the info th the temp file
          print $fh_out '', join ( '|', @data ), "\n";
        }
        close $fh_out;
        close $fh_in;
      }

      # fdb_ca.dbo.RCANPCL0_PRODUCT_COMP_LINK
      # Trapping for that.
      # Winston Murdock, 05/08/2019.
      if ($full_tablename eq "fdb_ca.dbo.RCANPCL0_PRODUCT_COMP_LINK")
      {
        logit ("Skipping fdb_ca.dbo.RCANPCL0_PRODUCT_COMP_LINK.");
      }
      else
      {
        my $bulk_sql =
          "BULK INSERT $full_tablename
           FROM '$full_datafile'
           WITH (FIELDTERMINATOR='|', KEEPNULLS)";
        sql_do( $db, $bulk_sql );
        my $sth = sql_prepare( $db, "SELECT count(*) AS cnt FROM $full_tablename" );
        sql_execute ( $sth );
        my $href = sql_fetchrow( $sth );
        sql_finish( $sth );
        $ini_info->{$full_tablename} = $href->{'cnt'};
      } # end if (fdb_ca.dbo.RCANPCL0_PRODUCT_COMP_LINK)

      unlink $full_datafile if $has_datetime; # remove the temporary copy.
      next;
    }


    # Create insert SQL statement with full checking of column types
    my $sql = "INSERT INTO $full_tablename\n" .
              ' (' . (join ',', map { $_->{'column'} } @columns) . ")\n" .
              ' VALUES (' . (join ',', (('?') x @columns) ) . ')';

    my $sth1 = $db->prepare( $sql ) or logit ( "Failed 'prepare' of Sql\n", $sql, $db->errstr );

    my $fh;
    unless (open $fh, '<', $datafile) {
      if ( $FDB_db_name eq 'fdb_ca_demo' ) {
        logit ( "Table '$tablename': Cannot open datafile $datafile : $!" );
        next;
      }
      else {
        my_die ( "Cannot open datafile $datafile: $!" );
      }
    }

    # Process the data file
    #
    # Each line contains a set of pipe-separated values

    $ini_info->{$full_tablename} = 0;
    while (my $data = <$fh>) {
      chomp $data;
      $data =~ s/[^&|\\ \w\$\-\.]//g;
      $data =~ s/\s*$//;
      next unless $data;

      # Due to the limitations of the split command, we must append a ' ' to handle NULL values on the end of the list
      $data .= ' ' if substr ($data, -1) eq '|';

      # Get data - empty values should be 'undef'
      my @data = map { length $_ && $_ ne ' ' ? $_ : undef; } grep !/^\|$/, split /(\|)/, $data;

      unless (@data == @columns) {
        my_die ( "Column number mismatch ($tablename) data:" . scalar @data . " table def:" . scalar @columns );
      }
      for (my $i = 0; $i < @data; $i++) {
        $data[$i] =~ s/\s*$// if $data[$i];
        if ( $data[$i] ) {
          # Guard against a 0 or invalid datetime field
          if ($columns[$i]->{'type'} eq 'datetime' ) {
            $data[$i] = $data[$i] =~ /^\d{8}$/ && int $data[$i] > 0 ?  sprintf ( '%04d-%02d-%02d', unpack ( 'A4A2A2', $data[$i] ) ): undef;
          }
          # Guard against a float value conversion error
          if ($columns[$i]->{'type'} eq 'numeric') {
            $data[$i] = $data[$i] * 1; # scalar leaves the value as a string if it has a '.', multiply by 1 doesn't
          }
        } else {
          # Guard against a nullable datetime that has all spaces in the string (it must be nullable)
          if ($columns[$i]->{'type'} eq 'datetime' ) {
            $data[$i] = undef;
          }
          # Guard against a NULL where a NULL is not allowed
          if ($columns[$i]->{'type'} eq 'numeric') {
            $data[$i] = 0 unless $columns[$i]->{'nullable'};
          }
          if ($columns[$i]->{'type'} eq 'varchar') {
            $data[$i] = '' unless $columns[$i]->{'nullable'};
          }
        }
      }
      $sth1->execute( @data ) or logit ( "Failed 'execute' of Sql\n", $sql, Dumper ( \@data ), $db->errstr );

      $ini_info->{$full_tablename}++;
    }

    $sth1->finish();

    $sth = sql_prepare( $db, 'SELECT count(*) AS cnt FROM ' . $full_tablename );
    sql_execute( $sth );
    my $count = sql_fetchrow( $sth )->{'cnt'};
    sql_finish( $sth );

    $ini_info->{$full_tablename} = $count if $FDB_db_name eq 'fdb_ca_demo';

    unless ( $ini_info->{$full_tablename} == $count ) {
      my_die ( "Count mismatch on table '$tablename'", "written = $ini_info->{$full_tablename}", "stored  = $count" );
    }
  }
}

#
# Define subroutine for File::Find
#
#   This subroutine will find data files (filenames correspond to table names)
#
sub data_files {
  if (-f) {
    my $bnm = basename $File::Find::name;
    # Remove tablename from known table list or warn that it was not found
    if (exists $tables{ $bnm }) {
      delete $tables{ $bnm };
    }
    else {
      # This is one of the two places that we error on the RCANPCL0_PRODUCT_COMP_LINK table.
      # We have a data file for it, but there is no SQL CREATE TABLE call.
      # We want to just skip over this file and continue with the next.
      # Winston Murdock, 05/08/2019.
      if ($bnm eq "RCANPCL0_PRODUCT_COMP_LINK")
      {
        logit("Skipping RCANPCL0_PRODUCT_COMP_LINK");
      }
      else
      {
        my_die ( "Data file '$bnm' not found" );
      } # end if RCANPCL0_PRODUCT_COMP_LINK?
    }
    push @datafiles, $File::Find::name;
  }
}

#
# Define subroutine for File::Find
#
#   This subroutine will find only SQL Server SQL files
#
sub sql_server_files {
  # Only look at SQL Server files
   if (/SQL_SERVER\.SQL$/i) {
    # Include the file in the list unless it is part of the PCAUTION directory branch
    # The files in the PCAUTION branch are duplicated elsewhere
    my $filepath = $File::Find::name;
    push @found_files, $filepath unless $filepath =~ /PCAUTION/;
  }
}


sub create_database_info {
  my $db = shift;
  my $rxn_locaion = shift;
  my $ini_info = shift;

  my $fh;
  my $datafile = $FDB_Files . $FDB_prod_info;
  unless ( open $fh, '<', $datafile ) {
    my_die ( "Cannot open datafile $FDB_prod_info: $!" );
  }
  my $production_date = <$fh>;
  chomp $production_date;

  my $full_table_name = $FDB_db_name . '.dbo.database_info';
  install_sql_safe_drop ( $db, \@install_sql, $full_table_name );
  install_sql ( $db, \@install_sql, 'SET ANSI_NULLS ON' );
  install_sql ( $db, \@install_sql, 'SET QUOTED_IDENTIFIER ON' );
  install_sql ( $db, \@install_sql, 'SET ANSI_PADDING ON' );
  install_sql ( $db, \@install_sql, "CREATE TABLE $full_table_name (
    [vendor]       [varchar](40) NOT NULL,
    [data_version] [varchar](20) NOT NULL,
    [change_date]  [varchar](20) NOT NULL,
    [domain_name]  [varchar](30) NOT NULL,
    [date_loaded]  [datetime] NULL,
    [disclaimer]   [varchar](2000) NULL
  ) ON [PRIMARY]" );
  install_sql ( $db, \@install_sql, 'SET ANSI_PADDING OFF' );
  my $sql = "INSERT INTO $full_table_name (vendor,data_version,change_date,domain_name) VALUES (?,?,?,?)";
  my $sth = sql_prepare( $db, $sql );
  sql_execute( $sth, 'FDB', $production_date, formatted_time(), $FDB_locale );
  sql_finish( $sth );
  $ini_info->{$full_table_name} = 1;
}

sub create_rxnorm {
  my $db         = shift;
  my $rxn_location = shift;
  my $ini_info     = shift;

  logit ( "Start 'RXNorm' Table creation" );

  #
  # Connect to the Sql Server that provides the generic RXNorm information
  #
  my $rxn_db = sql_connect( 'rxnorm', $rxn_location );
  sql_do ( $rxn_db, 'USE rxnorm' );

  #
  # Except where specified, the 'tty' is identifier from the generic RXNorm database
  #
  # The 'GN' tty will represent the HICL selector which is equivalent to the 'dnum' in Multum and
  # could change if the generic RXNorm starts including codes for HICL values using a different tty
  #
  logit ( 'Create the rxn_xref table' );
  my $full_rxn_xref = $FDB_db_name . '.dbo.rxn_xref';
  install_sql_safe_drop ( $db, \@install_sql, $full_rxn_xref );
  install_sql ( $db, \@install_sql, 'CREATE TABLE ' . $full_rxn_xref . ' (
    tty VARCHAR(16),
    code_type VARCHAR(20),
    preference INT)'
  );
  my $sth = sql_prepare ( $db, 'INSERT INTO ' . $full_rxn_xref . ' VALUES(?,?,?)' );
  sql_execute ( $sth, 'CDA',         'form_id',     1 ); # GCNseqno
  sql_execute ( $sth, 'CDC',         'form_id',     2 ); # GCNseqno
  sql_execute ( $sth, 'CDD',         'form_id',     3 ); # GCNseqno
  sql_execute ( $sth, 'MTH_RXN_CDC', 'form_id',     4 ); # GCNseqno
  sql_execute ( $sth, 'IN',          'alg_drug_id', 5 ); # HIC
  $sth->finish;
  $ini_info->{$full_rxn_xref} = 5;

  logit ( 'Create the rxn_map table' );
  my $full_rxn_map = $FDB_db_name . '.dbo.rxn_map';
  install_sql_safe_drop ( $db, \@install_sql, $full_rxn_map );
  install_sql ( $db, \@install_sql, 'CREATE TABLE ' . $full_rxn_map . ' (
    rxcui INT,
    tty VARCHAR(16),
    rxn_description VARCHAR(2048),
    drug_id VARCHAR(20),
    name_id INT)'
  );
  install_sql ( $db, \@install_sql, '
    CREATE NONCLUSTERED INDEX rxcui ON ' . $full_rxn_map . ' (
      rxcui ASC
    ) WITH (PAD_INDEX  = OFF, STATISTICS_NORECOMPUTE  = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS  = ON, ALLOW_PAGE_LOCKS  = ON) ON [PRIMARY]'
  );
  install_sql ( $db, \@install_sql, '
    CREATE CLUSTERED INDEX tty_drugid ON ' . $full_rxn_map . ' (
      tty ASC,
      drug_id ASC
    ) WITH (PAD_INDEX  = OFF, STATISTICS_NORECOMPUTE  = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS  = ON, ALLOW_PAGE_LOCKS  = ON) ON [PRIMARY]'
  );

  $sth = sql_prepare( $db, 'INSERT INTO ' . $full_rxn_map . ' VALUES(?,?,?,?,?)' );
  my $rxn_sth = sql_prepare( $rxn_db, 'SELECT * FROM RXNCONSO WHERE sab=?' );
  sql_execute( $rxn_sth, 'NDDF' );
  my %gcnseqno_rxcui;
  while ( my $rxn_info = sql_fetchrow( $rxn_sth ) ) {
    next if $rxn_info->{'TTY'} eq 'DF';
    if ( $rxn_info->{'TTY'} =~ /CD[ACD]/ ) {
      $gcnseqno_rxcui{int $rxn_info->{'CODE'}} = $rxn_info->{'RXCUI'};
    }

    # Ingredients and drug codes need proper formatting,
    # GCNSeqno values need to be treated as integers.
    # Currently, there are no HICL values in the generic RXNorm database, and
    # if they become available, we will have to evaluate the actual implementation.
    if ( $rxn_info->{'TTY'} eq 'GN' ) {
      logit ( "RXNorm (unexpected HICL id): tty='GN', name='$rxn_info->{'STR'}', code='$rxn_info->{'CODE'}'" );
      next;
    }
    # The name_id field is for informational purposes only.
    my $code = $rxn_info->{'TTY'} eq 'IN' ? sprintf ( '%06d', $rxn_info->{'CODE'} ) : int $rxn_info->{'CODE'};
    sql_execute ( $sth, $rxn_info->{'RXCUI'}, $rxn_info->{'TTY'}, $rxn_info->{'STR'}, $code, 0 );
    $ini_info->{$full_rxn_map}++;
  }
  $rxn_sth->finish;
  $sth->finish;

  # Prepare to create  NDC/DIN mapping table
  my $drug_code = $FDB_locale eq US() ? 'ndc' : 'din';
  my $full_rxn_code_rxcui = $FDB_db_name . '.dbo.rxn_' . $drug_code . '_rxcui';
  logit ( 'Create the rxn_' . $drug_code . '_rxcui table' );
  install_sql_safe_drop ( $db, \@install_sql, $full_rxn_code_rxcui );
  install_sql ( $db, \@install_sql, 'CREATE TABLE ' . $full_rxn_code_rxcui . ' (
    ' . $drug_code . ' VARCHAR(20),
    rxcui INT)'
  );
  install_sql ( $db, \@install_sql, '
    CREATE CLUSTERED INDEX rxcui ON ' . $full_rxn_code_rxcui . ' (
      rxcui ASC
    ) WITH (PAD_INDEX  = OFF, STATISTICS_NORECOMPUTE  = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS  = ON, ALLOW_PAGE_LOCKS  = ON) ON [PRIMARY]'
  );
  install_sql ( $db, \@install_sql, '
    CREATE NONCLUSTERED INDEX ' . $drug_code . ' ON ' . $full_rxn_code_rxcui . ' (
      ' . $drug_code . ' ASC
    ) WITH (PAD_INDEX  = OFF, STATISTICS_NORECOMPUTE  = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS  = ON, ALLOW_PAGE_LOCKS  = ON) ON [PRIMARY]'
  );

  # Map NDC codes to the RXCUI of an entry of the generic drug with the matching formulation
  if ( $FDB_locale eq US() ) {
    $sth = sql_prepare( $db, 'SELECT ndc,rxcui
      FROM fdb..RMINDC1_NDC_MEDID
      LEFT JOIN fdb..RMIID1_MED ON RMIID1_MED.MEDID = RMINDC1_NDC_MEDID.MEDID
      LEFT JOIN fdb..rxn_map ON rxn_map.drug_id = RMIID1_MED.GCN_SEQNO AND tty = ?
      WHERE rxcui IS NOT NULL
      ORDER BY rxcui' );
  }
  else {
    $sth = sql_prepare( $db, 'SELECT din,rxcui
      FROM fdb_ca..RICAIDC1_DRUG_PRODUCT
      LEFT JOIN fdb_ca..RMIID2_MED ON RMIID2_MED.GCN_SEQNO = RICAIDC1_DRUG_PRODUCT.GCN_SEQNO
      LEFT JOIN fdb_ca.dbo.rxn_map ON rxn_map.drug_id = RMIID2_MED.GCN_SEQNO AND tty = ?
      WHERE rxcui IS NOT NULL
      ORDER BY rxcui' );
  }
  sql_execute( $sth, 'CDA' );
  my @info;
  while ( my $rxn_info = sql_fetchrow( $sth ) ) {
    push @info, $rxn_info;
  }
  $sth->finish;
  $sth = sql_prepare( $db, 'INSERT INTO ' . $full_rxn_code_rxcui . ' VALUES(?,?)' );
  for ( @info ) {
    sql_execute ( $sth, $_->{$drug_code}, $_->{'rxcui'} );
    $ini_info->{$full_rxn_code_rxcui}++;
  }
  $sth->finish;
}


use constant PCL_ESCAPE => chr(27);
use constant PCL_BOLD   => PCL_ESCAPE . '(s1B';
use constant PCL_NORM   => PCL_ESCAPE . '(s0B';

sub create_leaflets {
  my $db = shift;

  logit ( 'Gather Patient Education Module info' );

  # Leaflet IDs: The hash key needs to match the IDs used in Multum
  my @mono_lang =  [ 'a1', 'PEMONO',    'RPEMMOE2_MONO' ];                                # English
#  push @mono_lang, [ 'a2', 'PEMONOFRA', 'FPEMMOE1_FRENCH_MONO' ] if $FDB_locale eq CA();  # French
# push @mono_lang, [ 'a3', 'PEMONOS',   'SPEMMOE1_MONO' ];       # Spanish ( Used in Multum - if we ever purchase Spanish),

  # Delete old leaflets
  mkdir 'leaflets' unless -e 'leaflets';
  unlink <leaflets/*>;

  # Gather the cross-reference for Routed Gen ID selectors to MONO selector codes (language based)
  my %pem_info;
  my $sth = sql_prepare( $db, qq[
      SELECT
        ROUTED_GEN_ID,
        (SELECT TOP 1 GCN_SEQNO FROM fdb..RRTGNGC0_RTD_GEN_GCNSEQNO_LNK WHERE ROUTED_GEN_ID = rggn.ROUTED_GEN_ID) AS GCN_SEQNO,
        m.*
      FROM fdb..RRTGNGC0_RTD_GEN_GCNSEQNO_LNK rggn
      LEFT JOIN $FDB_db_name..RPEMGC0_GCNSEQNO_LINK gl ON gl.GCN_SEQNO = rggn.GCN_SEQNO
      LEFT JOIN $FDB_db_name..RPEMMA5_MSTR m ON m.PEC = gl.PEC
      WHERE gl.PEC IS NOT NULL
    ]
  );
  sql_execute( $sth );
  while ( my $href = sql_fetchrow( $sth ) ) {
    $pem_info{$href->{'ROUTED_GEN_ID'}} = $href;
  }
  sql_finish ( $sth );

  # Generate the English leaflet (should cover every PEC)
  for ( @mono_lang ) {
    my ( $lang_id, $lang_field, $lang_table ) = @{$_};
    foreach my $routed_gen_id ( sort { $a <=> $b } keys %pem_info ) {
      my $pem = $pem_info{$routed_gen_id};
      next unless $pem->{$lang_field};

      my @hdr_text = (
        PCL_BOLD.$pem->{'DGNAME'}.PCL_NORM."\n\n",
        PCL_BOLD.$pem->{'LBLMSG1'}.' '.$pem->{'LBLMSG2'}.PCL_NORM."\n\n"
      );

      $sth = sql_prepare( $db, qq[
        	SELECT * FROM $FDB_db_name..$lang_table
        	WHERE $lang_field = ?
        	ORDER BY PEMONOE_SN
        ]
      );
      sql_execute( $sth, $pem->{$lang_field} );

      my @body_text;
      my $last_text_id;
      while ( my $href = sql_fetchrow( $sth ) ) {
        my $text = $href->{'PEMTXTE'} || '';
        if ( $href->{'PEMTXTEI'} eq 'A' || $href->{'PEMTXTEI'} eq 'T' ) {
          $text = PCL_BOLD.$text.PCL_NORM;
        } elsif ( $last_text_id && $href->{'PEMTXTEI'} ne $last_text_id ) {
          my @part = split /:/, $text, 2;
          $text = PCL_BOLD . $part[0] . PCL_NORM if @part > 0;
          $text .= ':' . $part[1] if @part == 2;
        }
        $last_text_id = $href->{'PEMTXTEI'};
        push @body_text, $text."\n";
      }
      sql_finish ( $sth );
      if ( @body_text ) {
        if ( open my $mono, ">leaflets\\$routed_gen_id$lang_id.txt" ) {
          print $mono @hdr_text, @body_text;
          close $mono;
        } else {
          logit ( "Failed to create leaflet file '$routed_gen_id$lang_id.txt'" );
        }
      }
      else {
        logit ( "No text for '$routed_gen_id$lang_id.txt' - '$pem->{'DGNAME'}'" );
      }
    }
  }
}

1;
