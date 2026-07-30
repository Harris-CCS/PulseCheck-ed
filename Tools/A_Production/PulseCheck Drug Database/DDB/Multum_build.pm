use strict;

use DBI;
use Cwd;
use File::Basename;
use Data::Dumper;
use Win32::ODBC;
use Win32::OLE;
use Win32::OLE::Const 'Microsoft DAO';
use File::Path qw(rmtree);
use HTML::Parser;
use Fcntl qw/:DEFAULT :flock/;
use Win32::File qw(SetAttributes);

use DDB::utils;

# Added for PC-24941 where we have to rename the .accdb file from the .zip archive to VantageRx.accdb.
# Winston Murdock, 04/29/2019.
use File::Copy;

# Remove the colon for now.
# Later on, when we put the sourcedrive and this together, we'll see if we need it or not.
# Winston Murdock, 05/06/2019.
use constant {
  MULTUM_ZIP_LOCATION  => '\\Drug Databases\\Multum\\Downloads\\',
  VANTAGE_RX       => 'VantageRx',
  VANTAGE_RX_CAN   => 'VantageRXCan',
  SAFE_DROP_TABLE_SQL  => "IF EXISTS (SELECT * from sysobjects WHERE id = object_id('%s') and OBJECTPROPERTY(id, 'IsUserTable') = 1) DROP TABLE %s",
};

my ( $db_vendor, $db_name, $domain, $multum_files, $multum_type, $multum_accdb, $multum_mdb );
sub initialize {
  $db_name = shift;
  $db_vendor = shift;
  
  $domain       = $db_name eq 'vantagerx' ? 'US' : 'CA';
  $multum_files = 'Multum_' . $domain . '_files/';
  $multum_type  = $db_name eq 'vantagerx' ? VANTAGE_RX : VANTAGE_RX_CAN;
  $multum_accdb = $multum_files . $multum_type . '.accdb';
  $multum_mdb   = $multum_files . $multum_type . '.mdb';
}

sub extract_files {
  my $sourcedrive = shift;
  
  # Don't allow anything to be done if an update is in progress  
  my_die ( 'Cannot create Multum database if a create is in progress' ) if -e  '- Create in Progress';

  if ( -e $multum_mdb ) {
    my $answer = '';
    while ( $answer ne 'y' && $answer ne 'n' ) {
      print "Do you want to use the current '$multum_mdb' file and existing folders ('y' or 'n')? ";
      $answer = lc readline STDIN;
      chomp $answer;
    }
    SetAttributes( $multum_mdb, 0 );
    return if $answer eq 'y';
  }
  elsif ( -e $multum_accdb ) {
    my $answer = '';
    while ( $answer ne 'y' && $answer ne 'n' ) {
      print "Do you want to use the current '$multum_accdb' file and existing folders ('y' or 'n')? ";
      $answer = lc readline STDIN;
      chomp $answer;
    }
    if ( $answer eq 'y' ) {
      SetAttributes( $multum_accdb, 0 );
      while ( ! -e $multum_mdb ) {
        create_mdb_file();
      }
      return;
    }
  }

  # locate the Multum zip files and allow the user to select which one to run
  # After "upgrading" this server to Windows Server 2012 (per Harris CIT requirements),
  # this does not list the available updated on F: anymore.
  # Greg and I tested this out.  If we use the full path (\\ros-fs-p01.harriscomputer.com\common$)
  # rather than F: to access the files, we're good.
  # Thusly, we need to edit this.  If the length of sourcedrive is one,
  # then it's just a drive letter, and we'll need to append the colon.
  # If the length is greater than one, then it's a fullly qualified path
  # and we won't need to specify the colon.
  # Winston Murdock, 05/06/2019.
  # print "trying '$sourcedrive" . MULTUM_ZIP_LOCATION() . '\\Access Files\\' . "'\n";
  # my @zip_files;
  # if ( opendir ( my $dp, $sourcedrive . MULTUM_ZIP_LOCATION() . '\\Access Files\\'  ) ) {
  my $dirtoopen = "";
  if (length($sourcedrive) eq 1)
  {
    # drive letter, need to use the colon.
    $dirtoopen = $sourcedrive . ":" . MULTUM_ZIP_LOCATION();
  }
  else
  {
    # Full path, do not need to use the colon.
    $dirtoopen = $sourcedrive . MULTUM_ZIP_LOCATION();
  } # end if (length sourcedrive)
  print "trying '$dirtoopen" . '\\Access Files\\' . "'\n";
  my @zip_files;
  if ( opendir ( my $dp, $dirtoopen . '\\Access Files\\'  ) ) {
    @zip_files = grep { /$domain\_[^.]*\.zip$/i } readdir $dp;
    closedir $dp;
  } else {
     my_die( "Unable to locate Multum Zip file location\n - $@" );
  }
  
  # order files by date;
  my %month = ( 'Jan' => 1, 'Feb' => 2, 'Mar' => 3, 'Apr' => 4, 'May' => 5, 'Jun' => 6, 'Jul' => 7, 'Aug' => 8, 'Sep' => 9, 'Oct' => 10, 'Nov' => 11, 'Dec' => 12 );
  my %zip_hash;
  for ( @zip_files ) {
    if ( $_ =~ /(\w)_(\w{3})(\d{2})\.zip/ ) {
      $zip_hash{$1}{$3}{$month{$2}} = $_;
    }
  }
  @zip_files = ();
  for my $locale ( sort keys %zip_hash ) {
    for my $year ( sort keys %{$zip_hash{$locale}} ) {
      for my $month_sel ( sort { $a <=> $b } keys %{$zip_hash{$locale}{$year}} ) {
        push @zip_files, $zip_hash{$locale}{$year}{$month_sel};
      }
    }
  }
  
  my $zip_sel = 1;
  for ( @zip_files ) {
    printf "%2d - %s\n", $zip_sel, $zip_files[$zip_sel-1];
    $zip_sel++;
  }
  $zip_sel = 0;
  while ( 1 ) {
    print 'Select Multum package to process (0 to exit): ';
    $zip_sel = readline STDIN;
    exit if $zip_sel == 0;
    last if $zip_sel > 0 && $zip_sel <= @zip_files;
  }

  rmtree ( $multum_files );
  my_die ( 'Initialization failed' ) if -e $multum_files;
  
  my $multum_zip_file = my $multum_zip_sql = my $multum_sql_data = $zip_files[$zip_sel-1];
  $multum_zip_sql =~ s/Access/SQL/;
  $multum_sql_data =~ s/Rx_Access/SQL/;
  
  print "Un-zip '$multum_zip_file'\n";
  my $ZIP = Archive::Zip->new( $sourcedrive . MULTUM_ZIP_LOCATION() . 'Access Files\\' . $multum_zip_file );
  my_die( "Cannot open Multum zip archive ", $multum_zip_file ) unless $ZIP;
  $| = 1; # non-buffered output
  foreach my $full_name ( $ZIP->memberNames() ) {
    my $member = $full_name;
    $member =~ s{^[^\/]*\/}{};
    next unless $member;
    next if $member =~ /^Images/;
    next if $member =~ /^Update/;
    next if $member =~ /^Leaflets\/(?:RTF|SGML|HTMLICONS)/;
    print "file = '$member'", '                                               ', "\r";
    if ($ZIP->extractMemberWithoutPaths( $full_name, $multum_files.$member ) ne AZ_OK) {
      my_die( 'Failed to extract ', $member, ' from Multum zip ', $multum_zip_file );
    }
    else{
      # We were able to extract the file successfully.
      # If it's the one file that has an extension of ".accdb", rename it to "VantageRx.accdb".
      # Also delete any existing VantageRx.accdb before doing the rename.
      # If it's "VantageRxQueries.accdb" then don't change anything.
      # Winston Murdock, 04/29/2019. PC-24941.
      # $multum_files is the path to the Multum_US_files folder.
      # If this file is named "VantageRxQueries.accdb", then skip these checks.
      if ($member ne "VantageRxQueries.accdb")
      {
        my $string_len = 0;
        my $extension = "";

        # Get the string length.
        $string_len = length($member);

        # Confirm the length of the filename is at least six (since there are six characters in ."accdb").
        if ($string_len >= 6)
        {	
          # Confirm the last six characters are ".accdb". 
          $extension = substr $member, -6;
          if ($extension eq ".accdb")
          {
            # See if "VantageRx.accdb" already exists.
            if (-e $multum_accdb)
            {
              # It exists.  Delete it.
              logit("Deleting existing copy of VantageRX.accdb");
              unlink $multum_accdb;
            } # end if VantageRX.accdb already exists?
            
            # Rename the existing file to "VantageRx.accdb"
            # Accomplish this by moving the file.
            logit("Renaming " . $member . " to VantageRx.accdb");
            move($multum_files  . $member, $multum_accdb);
          } # end if extension = ".accdb"?
        } # end if string length <= 6?
      } # end if (file not "VantageRxQueries.accdb")
    } # end if (did we successfully extract the file?)
  } # end foreach
  
  print "Un-zip '$multum_zip_sql'\n";
  my $ZIP = Archive::Zip->new( $sourcedrive . MULTUM_ZIP_LOCATION() . 'SQL Files\\' . $multum_zip_sql );
  my_die( "Cannot open Multum zip archive ", $multum_zip_sql ) unless $ZIP;
  $| = 1; # non-buffered output
  foreach my $full_name ( $ZIP->memberNames() ) {
    my $member = $full_name;
    $member =~ s{^[^\/]*\/}{};
    next unless $member eq $multum_sql_data;
    print "file = '$member'", '                                               ', "\n";
    if ($ZIP->extractMemberWithoutPaths( $full_name, $multum_files.$member ) ne AZ_OK) {
      my_die( 'Failed to extract ', $member, ' from Multum zip ', $multum_zip_file );
    }
  }
  
  print "Un-zip '$multum_sql_data'\n";
  my $ZIP = Archive::Zip->new( $multum_files.$multum_sql_data );
  my_die( "Cannot open Multum zip archive ", $multum_sql_data ) unless $ZIP;
  $| = 1; # non-buffered output
  foreach my $full_name ( $ZIP->memberNames() ) {
    my $member = $full_name;
    $member =~ s{^[^\/]*\/}{};
    print "file = '$member'", '                                               ', "\n";
    if ($ZIP->extractMemberWithoutPaths( $full_name, $multum_files.$member ) ne AZ_OK) {
      my_die( 'Failed to extract ', $member, ' from Multum zip ', $multum_zip_file );
    }
  }
  
  if ( -e $multum_accdb ) {
    SetAttributes( $multum_accdb, 0 );
    while ( ! -e $multum_mdb ) {
      create_mdb_file();
    }
  }
  elsif ( -e $multum_mdb ) {
    SetAttributes( $multum_mdb, 0 );
  }
  else {
    my_die ( 'Multum Access Database file (.mdb or .accdb) not found' );
  }      
}

sub create_mdb_file {
  my $cwd = cwd();
  print "\n\n# Creating the Multum.mdb data file is a manual process.";
  print "\n\n# The following steps require Access 2010 - older versions will not work.";
  print "\n# You must complete the following steps in order to continue.\n";
  print "\n  1) Wait for the 'MS Access' program to start.";
  print "\n  2) In 'Access', select the 'FILE' tab at the top.";
  print "\n  3) Select the 'Save As' option.";
  print "\n  4) Under 'File Types', make sure 'Save Database As' is highlighted.";
  print "\n  5) Under the 'Save Database As' section, select'Access 2002-2003 Database (*.mdb)'";
  print "\n  6) Click the 'Save As' button.";
  print "\n  7) On the 'Save As' pop-up screen, navigate to '$cwd/$multum_files'.";
  print "\n  8) Click the 'Save' button.";
  print "\n  9) When the save is complete (progress is displayed in the status bar), exit the 'Access' Progeam.\n\n";

  chdir $multum_files;
  while ( ! -e $multum_type . '.mdb' ) {
    system ( $multum_type . '.accdb' );
    if ( ! -e $multum_type . '.mdb' ) {
      print "$multum_type.mdb not found - be sure to save in the proper folder.\nTry again.......";
    }
  }
  chdir $cwd;
}

our @found_files;
our @needed_files;
our @datafiles;
our %tables;
our @install_sql;

sub create_tables {
  create_multum_odbc();
  create_vantagerx( @_ );
  create_rxnorm( @_ );
  
  open my $install_sql, '>', 'tables\install.sql' or my_die( "Cannot create 'install.sql' file" );
  print $install_sql Dumper ( \@install_sql );
  close $install_sql;
}

sub create_multum_odbc {
  # locate the path to the Multum - VantageRx.mdb or VantageCanRx.mdb file
  my $multum_mdb_path = $multum_files;
  my $multum_mdb_name_used;


  # Verify that the Access database file is actually a VantageRx database.
  use Win32::ODBC;
  use Win32::OLE;
  # Include the constants for the Microsoft Access "Data Access Object".
  use Win32::OLE::Const 'Microsoft DAO';
  my $DSN      = 'MyVantageRx';
  my @Drivers  = ( 'Microsoft Access Driver (*.mdb, *.accdb)', 'Microsoft Access Driver (*.mdb)' );
  Win32::ODBC::ConfigDSN(ODBC_REMOVE_DSN, '', "DSN=$DSN") if Win32::ODBC::DataSources($DSN);
  my $Access = Win32::OLE->new('Access.Application', 'Quit');
  my $Workspace = $Access->DBEngine->CreateWorkspace('', 'Admin', '');
  my $Database = $Workspace->CreateDatabase($multum_mdb, dbLangGeneral);
  my $Driver;
  foreach my $check_driver ( @Drivers ) {
    foreach ( Win32::ODBC->Drivers() ) {
      if ( $_ =~ /\Q$check_driver\E$/ ) {
        $Driver = $check_driver;
        last;
      }
    }
    last if $Driver;
  }
  my_die ( 'Failed to find an ODBC driver for the Access database' ) unless $Driver;
  print "Using Driver '$Driver'\n - for DB='$multum_mdb'\n";
  Win32::ODBC::ConfigDSN ( ODBC_ADD_DSN, $Driver, "DSN=$DSN", "Description=Multum", "DBQ=$multum_mdb", "DEFAULTDIR=$multum_files", "UID=", "PWD=" ) 
    or my_die ( 'Failed to create ODBC connection for the Access database' );
}


sub create_vantagerx {
  my $ddb          = shift;
  my $rxn_location = shift;
  my $ini_info     = shift;
  
  my $vrx_db = sql_connect('MyVantageRx');
  my $vrx_sth = sql_prepare( $vrx_db, 'SELECT * FROM database_info');
  sql_execute($vrx_sth);
  my $mdb_info = sql_fetchrow( $vrx_sth );
  sql_finish ( $vrx_sth );
  my_die ( "Unable to load Multum 'data_version'" )
    unless $mdb_info->{'data_version'};
  my_die ( "Multum domain '$mdb_info->{'domain_name'}' is not valid ($mdb_info->{'domain_name'}" )
    unless ( lc $mdb_info->{'domain_name'} eq lc 'United States' && $db_name eq 'vantagerx' )
        || ( lc $mdb_info->{'domain_name'} eq lc 'Canada' && $db_name eq 'vantagerx_ca' );  

  print "\n\n# $multum_type content appears to be valid.";
  print "\n\n# Creating the Sql implementation of the Multum data is a manual process.";
  print "\n\n# The following steps require 'MS Sql Server 2012' - older/Newer versions will not work.";
  print "\n# Or, the data must be the Database Backup.";
  
  my $source_type = 0;
  print "\n1 - .mdb data.";
  print "\n2 - DB backup.";
  while ( 1 ) {
    print "\n# Select Multum package to process: ";
    $source_type = readline STDIN;
    chomp $source_type;
    print "source_type = '$source_type'";
    last if $source_type == 1 || $source_type == 2;
  }

  my $ddb_sth = sql_prepare( $ddb, 'USE ibex' );
  sql_execute($ddb_sth);
  $ddb_sth = sql_prepare( $ddb, "IF (EXISTS (SELECT name FROM master.dbo.sysdatabases WHERE [name] = '$db_name' )) DROP DATABASE " . $db_name  );
  sql_execute($ddb_sth);
  
  print "\n\n# You must complete the following steps in order to continue.\n";
  if ($source_type == 1 ) {
    my $ddb_sth = sql_prepare( $ddb, 'CREATE DATABASE ' . $db_name );
    sql_execute($ddb_sth);
    print "\n  1) Wait for the 'Import and Export Data (32-bit)' to start";
    print "\n  2) Click 'Next >' on the starting page.";
    print "\n  3) Select 'Microsoft Access (Microsoft Jet Database Engine) for the 'Data Source'.";
    print "\n  4) Click 'Browse...' to select the Access Database file.";
    print "\n  5) Select and open the '$multum_type.mdb' file in the pop-up window.";
    print "\n  6) Click 'Next >'.";
    print "\n  7) Type a '.' in the 'Server name' field.";
    print "\n  8) Select '$db_name' in the Database dropdown.";
    print "\n  9) Click 'Next > without any changes.";
    print "\n 10) Click 'Next >'.";
    print "\n 11) Check the 'Source' checkbox to select all tables.";
    print "\n 12) Click 'Next >' without any changes.";
    print "\n 13) Click 'Next >' or 'Finish >>'.";
    print "\n 13) Click 'Finish'.";
    print "\n 15) Wait until operation is complete and if there are no Errors click 'Close'.";
    print "\n     Otherwise, generate a report for analysis of the Errors, then click 'Close.\n\n";
    
    system ( '"C:\Program Files (x86)\Microsoft SQL Server\110\DTS\Binn\DTSWizard.exe"' );
  }
  else {
    print "\n  1) Wait for the 'Sql Server Management Studio' to start.";
    print "\n  2) Connect to your Sql Server.";
    print "\n  5) Right click on 'Databases'";
    print "\n  6) Click on 'Restore Database...'.";
    print "\n  7) Select 'Device'.";
    print "\n  8) Click the '...' button";
    print "\n  9) Click the 'Add' button.";
    print "\n 10) Navigate to the folder containing the database backup.";
    print "\n 11) Select the database backup file";
    print "\n 12) Click 'OK' in the 'Select backup devices' window.";
    print "\n 13) Change the 'Database' name from 'Global_Vantage' to '$db_name'.";
    print "\n 14) Click 'OK' in the 'Restore Database' window.";
    print "\n 15) Wait until operation is complete and if there are no Errors click 'Close'.";
    print "\n     Otherwise, generate a report for analysis of the Errors, then click 'Close.\n\n";

    system ( '"C:\Program Files (x86)\Microsoft SQL Server\110\Tools\Binn\ManagementStudio\Ssms.exe"' );
  }
  $ddb_sth = sql_prepare( $ddb, 'USE ' . $db_name );
  sql_execute($ddb_sth);
    
  my $cwd = cwd();
  chdir $multum_files;

  # verify that the version number matches in the Access and Sql DBs.
  sql_do ( $ddb, 'USE ' . $db_name );
  my $sth = sql_prepare( $ddb, 'SELECT * FROM database_info' );
  sql_execute ( $sth );
  my $href = sql_fetchrow( $sth );
  sql_finish( $sth );
  my_die ( "Mismatch between Multum MDB file ($mdb_info->{'data_version'}) and Sql stored data ( $href->{'data_version'})" ) unless $mdb_info->{'data_version'} == $href->{'data_version'};
  
  install_sql ( $ddb, \@install_sql, 'USE ' . $db_name );
  
  # Add the additional PulseCheck columns and information for the database_info table
  
  $sth = sql_prepare ( $ddb, 'SELECT * FROM database_info' );
  sql_execute ( $sth );
  my $db_info = sql_fetchrow( $sth );
  sql_finish ( $sth );
  unless ( exists $db_info->{'vendor'} ) {
    sql_do ( $ddb, 'ALTER TABLE database_info ADD vendor VARCHAR(40) NULL' );
    sql_do ( $ddb, 'ALTER TABLE database_info ADD date_loaded DATETIME NULL' );
    sql_do ( $ddb, 'ALTER TABLE database_info ADD disclaimer VARCHAR(2000)' );
  }
  $sth = sql_prepare ( $ddb, 'UPDATE database_info SET vendor=?, domain_name=?' );
  
  if ( $href->{'domain_name'} eq 'UNITED STATES' ||  $href->{'domain_name'} eq 'CANADA' ) {
    sql_execute ( $sth, $db_vendor, ( $href->{'domain_name'} eq 'UNITED STATES' ? 'United States' : 'Canada' ) );
  }
  sql_finish ( $sth );

  # Get the list of tables and create the info for the .ini file
  $sth = sql_prepare ( $ddb, 'SELECT name FROM dbo.sysobjects WHERE xtype=?' );
  sql_execute ( $sth, 'U' );
  my @tables;
  while ( my $href = sql_fetchrow( $sth ) ) {
    push @tables, $href->{'name'};
  }
  sql_finish ( $sth );
  for my $tablename ( @tables ) {
    my $sth = sql_prepare ( $ddb, "SELECT count(*) as cnt FROM $db_name.dbo.$tablename" );
    sql_execute ( $sth );
    my $href = sql_fetchrow( $sth );
    $ini_info->{"$db_name.dbo.$tablename"} = $href->{'cnt'};
    sql_finish( $sth );
  }

  # generate .sql files to drop/create the tables
  mkdir 'TableScripts' unless -e 'TableScripts';
  unlink <TableScripts/*>;
  my $tablescripts_cmd = 'type "../DDB/TableScripts.ps" | sqlps.exe -Command -';
  $tablescripts_cmd =~ s|/|\\|g;
  logit ( 'Generate .sql files to create the tables', $tablescripts_cmd );
  system ( $tablescripts_cmd );
  
  # build the sql commands for the install command list to be used by the updater package
  for my $scriptfile ( <./TableScripts/*.sql> ) {
    open my $fp, '<', $scriptfile;
    my $sql_cmd;
    for ( <$fp> ) {
      next if substr ( $_, 0, 1 ) eq '/'; # skip comments
      next if substr ( $_, 0, 17 ) eq 'SET ANSI_NULLS ON';
      if ( $sql_cmd && ( substr ( $_, 0, 4 ) eq 'SET ' || substr ( $_, 0, 7 ) eq 'CREATE ' ) ) {
        if ( $_ =~ /CREATE\s* TABLE\s*([^\(]*)/ ) {
          push @install_sql, [ sprintf ( SAFE_DROP_TABLE_SQL, $1, $1 ) ];
        }
        chomp $sql_cmd;
        push @install_sql, [ $sql_cmd ];
        $sql_cmd = undef;
      }
      $sql_cmd .= $_;
    }
    push @install_sql, [ $sql_cmd ];
  }
  unlink <TableScripts/*>;
  rmdir 'TableScripts';
  
  # include any addidional Sql that needs to be processed
  
  # # Make drug_id_<1/2> NOT NULL so they can be  used in the primary key
  # push @install_sql, [ 'ALTER TABLE dbo.int_drug_interactions ALTER COLUMN drug_id_1 nvarchar(12) NOT NULL' ];
  # push @install_sql, [ 'ALTER TABLE dbo.int_drug_interactions ALTER COLUMN drug_id_2 nvarchar(12) NOT NULL' ];
  # # Create the primary key
  # push @install_sql, [ 'ALTER TABLE dbo.int_drug_interactions ADD PRIMARY KEY (drug_id_1, drug_id_2)' ];
  # # Create the index
  # push @install_sql, [ 'CREATE INDEX XPKint_drug_interactions ON dbo.int_drug_interactions(drug_id_2)' ];
  
  # push @install_sql, [ 'CREATE INDEX [IX_ndc_denorm_brand_description] ON [dbo].[ndc_denorm] ([brand_description]) INCLUDE ([drug_id])' ];
  # push @install_sql, [ 'CREATE CLUSTERED INDEX ndc_code ON dbo.ndc_denorm (ndc_code ASC)' ]; 
  
  chdir $cwd;
}

sub create_rxnorm {
  my $ddb = shift;
  my $rxn_location = shift;
  my $ini_info = shift;

  logit ( "Start 'RXNorm' Table creation" );

  #
  # Except where specified, the 'tty' is identifier from the generic RXNorm database
  #
  # The 'GN' tty will represent the HICL selector which is equivalent to the 'dnum' in Multum and
  # could change if the generic RXNorm starts including codes for HICL values using a different tty
  #
  logit ( 'Create the rxn_xref table' );
  install_sql_safe_drop ( $ddb, \@install_sql, 'rxn_xref' );
  install_sql ( $ddb, \@install_sql, 'CREATE TABLE dbo.rxn_xref (
    tty VARCHAR(16),
    code_type VARCHAR(20),
    preference INT)'
  );
  my $sth = sql_prepare ( $ddb, 'INSERT rxn_xref VALUES(?,?,?)' );
  sql_execute ( $sth, 'SBD',         'form_id',     1 ); # MMDC (from Multum)
  sql_execute ( $sth, 'BPCK',        'form_id',     2 ); # MMDC (from Multum)
  sql_execute ( $sth, 'MTH_RXN_CDC', 'form_id',     3 ); # MMDC
  sql_execute ( $sth, 'BD',          'form_id',     4 ); # MMDC
  sql_execute ( $sth, 'SCD',         'form_id',     5 ); # MMDC (from Multum)
  sql_execute ( $sth, 'CD',          'form_id',     6 ); # MMDC
  sql_execute ( $sth, 'GN',          'alg_drug_id', 7 ); # dnum/drug
  sql_finish ( $sth ); # dnum/drug
  $ini_info->{$db_name.'.dbo.rxn_xref'} = 7;

  logit ( 'Create the rxn_map table' );
  install_sql_safe_drop ( $ddb, \@install_sql, 'rxn_map' );
  install_sql ( $ddb, \@install_sql, '
    CREATE TABLE dbo.rxn_map (
      rxcui INT,
      tty VARCHAR(16),
      rxn_description VARCHAR(2048),
      drug_id VARCHAR(20),
      name_id INT
    )'
  ); 
  install_sql ( $ddb, \@install_sql, '
    CREATE NONCLUSTERED INDEX [rxcui] ON [dbo].[rxn_map] (
      [rxcui] ASC
    ) WITH (PAD_INDEX  = OFF, STATISTICS_NORECOMPUTE  = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS  = ON, ALLOW_PAGE_LOCKS  = ON) ON [PRIMARY]'
  );
  install_sql ( $ddb, \@install_sql, '
    CREATE CLUSTERED INDEX [tty_drugid] ON [dbo].[rxn_map] (
      [tty] ASC,
      [drug_id] ASC
    ) WITH (PAD_INDEX  = OFF, STATISTICS_NORECOMPUTE  = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS  = ON, ALLOW_PAGE_LOCKS  = ON) ON [PRIMARY]'
  );

  logit('Load generic RXNorm database information');
  my $ddb_sth = sql_prepare( $ddb, 'INSERT rxn_map VALUES(?,?,?,?,?)' );
  #
  # Connect to the Sql Server that provides the generic RXNorm information
  #
  my $rxn_db  = sql_connect( 'rxnorm', $rxn_location );
  sql_do ( $rxn_db, 'USE rxnorm' );
  
  my $rxn_sth = sql_prepare( $rxn_db, 'SELECT * FROM RXNCONSO WHERE sab=?' );  
  sql_execute( $rxn_sth, 'MMSL' );
  my $mmsl_cnt;
  while ( my $rxn_info = sql_fetchrow( $rxn_sth ) ) {
    next if $rxn_info->{'TTY'} eq 'BN';
    next if $rxn_info->{'TTY'} eq 'IN';
    next if $rxn_info->{'TTY'} eq 'MS';
    next if $rxn_info->{'TTY'} eq 'SC';
    sql_execute ( $ddb_sth, $rxn_info->{'RXCUI'}, $rxn_info->{'TTY'}, $rxn_info->{'STR'}, $rxn_info->{'CODE'}, 0 );
    $mmsl_cnt++;
  }
  sql_finish ( $rxn_sth ); 
  
  logit('Load vendor RXNorm database information');
  #
  # Connect to the Sql Server that provides the generic RXNorm information
  #
  my $vrx_cnt;
  my $vrx_db = sql_connect('MyVantageRx');
  $vrx_db->{ 'LongReadLen' } = 65536;
  my $vrx_sth = sql_prepare( $vrx_db, 'SELECT * FROM rxn_multum_map ORDER BY rxcui' );  
  sql_execute( $vrx_sth );
  while ( my $rxn_info = sql_fetchrow( $vrx_sth ) ) {
    next unless $rxn_info->{'mmdc'};
    sql_execute ( $ddb_sth, $rxn_info->{'rxcui'}, $rxn_info->{'tty'}, $rxn_info->{'rxn_description'}, $rxn_info->{'mmdc'}, $rxn_info->{'drug_synonym_id'} );
    $vrx_cnt++;
  }
  sql_finish ( $vrx_sth ); 
  sql_finish ( $ddb_sth ); 
  $ini_info->{$db_name.'.dbo.rxn_map'} = $mmsl_cnt + $vrx_cnt;

  logit("Cross-reference ndc codes to RXCUI codes based on mmdc/brand_code");
  install_sql_safe_drop ( $ddb, \@install_sql, 'rxn_ndc_rxcui' );
  install_sql ( $ddb, \@install_sql, 'CREATE TABLE dbo.rxn_ndc_rxcui (
    ndc VARCHAR(20),
    rxcui INT)'
  );
  install_sql ( $ddb, \@install_sql, '
    CREATE CLUSTERED INDEX [rxcui] ON [dbo].[rxn_ndc_rxcui] (
      [rxcui] ASC
    ) WITH (PAD_INDEX  = OFF, STATISTICS_NORECOMPUTE  = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS  = ON, ALLOW_PAGE_LOCKS  = ON) ON [PRIMARY]'
  );
  install_sql ( $ddb, \@install_sql, '
    CREATE NONCLUSTERED INDEX [ndc] ON [dbo].[rxn_ndc_rxcui] (
      [ndc] ASC
    ) WITH (PAD_INDEX  = OFF, STATISTICS_NORECOMPUTE  = OFF, SORT_IN_TEMPDB = OFF, IGNORE_DUP_KEY = OFF, DROP_EXISTING = OFF, ONLINE = OFF, ALLOW_ROW_LOCKS  = ON, ALLOW_PAGE_LOCKS  = ON) ON [PRIMARY]'
  );
  
  $ddb_sth = sql_prepare ( $ddb, 'INSERT rxn_ndc_rxcui VALUES(?,?,?)' );

  $vrx_sth = sql_prepare ( $vrx_db, 'SELECT DISTINCT ncd.ndc_code,ncd.main_multum_drug_code,ncd.brand_code,nd.brand_description' .
    ' FROM ndc_core_description AS ncd, ndc_denorm AS nd' .
    ' WHERE ncd.ndc_code=nd.ndc_code ORDER BY ncd.ndc_code' );
  my  %rxcui_found;
  my $entry_count = 0;
  sql_execute( $vrx_sth );
  my @drug_info;
  while ( my $rxn_info = sql_fetchrow( $vrx_sth ) ) {
    push @drug_info, $rxn_info;
  }
  for my $rxn_info ( @drug_info ) {
    my $ndc = $rxn_info->{'ndc_code'};
    my $multum =   $rxn_info->{'main_multum_drug_code'};
    my $brand_code =  $rxn_info->{'brand_code'};
    my $brand_description = $rxn_info->{'brand_ description'};
 
    my $rxcui;
    if ( exists $rxcui_found{$brand_description}{$multum} ) {
      $rxcui = $rxcui_found{$brand_description}{$multum};
    }
    else {
      my $rxcui_sth = sql_prepare ( $ddb, 
       'SELECT TOP 1 rxcui FROM rxn_map WHERE tty in (?,?,?) AND drug_id=? AND ( name_id=? OR
          name_id IN (SELECT derived_drug_synonym_id FROM multum_drug_name_derivation where base_drug_synonym_id=?))'
      );
      sql_execute( $rxcui_sth, 'SBD', 'BD', 'MTH_RXN_BD', $multum, $brand_code, $brand_code ) || my_die($DBI::errstr);
      my $res = sql_fetchrow( $rxcui_sth );
      $rxcui = $res->{'rxcui'} if $res;
      $rxcui_found{$brand_description}{$multum} = $rxcui;
      sql_finish ( $rxcui_sth );
    }
    unless ( $rxcui ) {
      # Atempt to  supply the rxcui code for the generic description of the drug.
      my $cd_sth = sql_prepare ( $ddb, "SELECT TOP 1 rxcui FROM rxn_map WHERE drug_id=? AND tty=?" );
      sql_execute( $cd_sth, $multum, 'CD' ) || my_die($DBI::errstr);
      my $res = sql_fetchrow( $cd_sth );
      $rxcui = $res->{'rxcui'} if $res;
      $rxcui_found{$brand_description}{$multum} = $rxcui;
      sql_finish ( $cd_sth );
    }
    if ( $rxcui ) {
      $ddb_sth = sql_prepare ( $ddb, 'INSERT INTO rxn_ndc_rxcui VALUES (?,?)' );
      sql_execute( $ddb_sth, $ndc, $rxcui ) || my_die($DBI::errstr);
      $entry_count++;
    }
  }
  $ini_info->{$db_name.'.dbo.rxn_ndc_rxcui'} = $entry_count;
  sql_finish ( $ddb_sth );
  sql_finish ( $vrx_sth );
}


##############################################################################
# load the Multum leaflet files. Leaflets are medicatino instruction sheets
# meant to give patients information about the drugs they have been given
##############################################################################
use constant LEAFLETS_INPUT_DIRECTORY     => 'leaflets\\HTML\\';
use constant LEAFLETS_OUTPUT_DIRECTORY    => 'leaflets';

use constant PCL_ESCAPE => chr(27);
use constant PCL_BOLD   => PCL_ESCAPE . '(s1B';
use constant PCL_NORM   => PCL_ESCAPE . '(s0B';
my $do_text = 1; # needs to be visible in the HTML::Parser processing methods
sub create_leaflets {

  if ( $db_name eq 'vantagerx_ca' ) {
    logit ( 'There are no leaflets for Canadian Multum' );
    return;
  }
  
  logit("Begin leaflets");
  
  my $leaflet_source = $multum_files . LEAFLETS_INPUT_DIRECTORY;

  if( -d  LEAFLETS_OUTPUT_DIRECTORY){ # clear local directory if it exists
    opendir my $leaflet_fp,  LEAFLETS_OUTPUT_DIRECTORY;
    foreach my $aold (grep{ ! -d $_ }readdir($leaflet_fp)){
      unlink( LEAFLETS_OUTPUT_DIRECTORY . '\\' . $aold);
    }
    closedir($leaflet_fp);
  } else {
    if(! mkdir( LEAFLETS_OUTPUT_DIRECTORY)){
      my_die("Cannot create leaflets directory ",  LEAFLETS_OUTPUT_DIRECTORY);
    }
  }

  unless ( -e $leaflet_source ) {
    logit("Cannot find leaflets... skipping");
    return(0);
  }

  opendir my $fileIN, $leaflet_source;
  my @logData = grep !/^\./, readdir $fileIN;
  close $fileIN;

  my $TOTALLEAFLETS = scalar(@logData);

  #use HTML::PARSER to process the HTML leaflets
  my $parser = HTML::Parser->new( 'api_version' => 3 );
  $parser->handler( 'start' => \&start, 'tagname' );
  $parser->handler( 'text'  => \&text,  'text'    );
  $parser->handler( 'end'   => \&end,   'tagname' );
#  $parser->handler( '--' => [""]);

  foreach my $aleaf (@logData){
    $aleaf =~ tr/A-Z/a-z/;
    $aleaf =~ s/.htm//g;
    my $filename = $leaflet_source.$aleaf . '.htm';
    unless( -e $filename ) {my_die("$filename does not exist");}
    open( OUT, '>'. LEAFLETS_OUTPUT_DIRECTORY.'\\'.$aleaf.'.txt' );
    $parser->parse_file( $filename );
    close OUT;
  }
  $TOTALLEAFLETS;
}

##############################################################################
#HTML parser routines
##############################################################################
{ #HTML Parser routines closure
  my $UPPERCASE;
  sub start {
    my $tagname = shift;
    if (lc $tagname eq 'tr') {
      print OUT "\n";
    }
    elsif (lc $tagname eq 'strong') {
      print OUT PCL_BOLD, "\n";
    }
    elsif (lc $tagname eq 'html') {
      $UPPERCASE = 1;
    }
    elsif ( lc $tagname eq 'style') {
      $do_text = 0;
    }
  }

  sub text {
    my $text = shift;
    
    return unless $do_text;
    
    my %replace = (
      "&#149;"   => '',
      "&iquest;" => '',
      "&aacute;" => 'a',
      "&iacute;" => 'i',
      "&oacute;" => 'o',
      "&eacute;" => 'e',
      "&uacute;" => 'u',
      "&ntilde;" => 'n',
    );
    $text =~ s/\s+$//gi;
    $text =~ s/^\s+//gi;
    foreach my $arep (keys %replace) {
      $text =~ s/\Q$arep/$replace{$arep}/gi;
    }

    if ($text =~ m/Copyright/) {
      print OUT "\n\n",PCL_BOLD;
    }
    if ($text =~ m/nbsp/) {
      print OUT ' ';
      return;
    }
    if (length $text > 0) {
      if ($UPPERCASE) {
        print OUT uc $text;
      }
      else {
        print OUT $text;
      }
    }
  }

  sub end {
    my $tagname = shift;
    if (lc $tagname eq 'strong') {
      print OUT PCL_NORM,"\n";
    }
    elsif ( lc $tagname eq 'p') {
      $UPPERCASE=0;
    }
    elsif ( lc $tagname eq 'html') {
      print OUT PCL_NORM,"\n";
    }
    elsif ( lc $tagname eq 'style') {
      $do_text = 1;
    }
  }
} #end HTML parser routines closure

1;
