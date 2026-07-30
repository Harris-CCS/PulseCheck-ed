##########################################################################
## DDS routines
use strict;

use Cwd;
use Win32::File qw( SetAttributes );
use Data::Dumper;

use DDB::utils;

use constant {
  FDB_ZIP_FILE        => 'NDDF PLUS DB.ZIP',
  FDB_PRODUCT_INFO    => 'NDDF_PRODUCT_INFO.TXT',
  FDB_INPUT_DIRECTORY => 'NDDF PLUS DB',
  FDB_FILES_PREFIX    => 'FDB_US_files/',

  MULTUM_MDB_NAME     => 'VantageRx.mdb',
  MULTUM_FILES        => 'Multum_US_files/',

  DDS_DB              => 'dosing_decision_support',
  DDS_SCHEMA          => 'MDS',
  DDS_FILES_DIR       => 'DDS_files/',  
};
use constant DDS_UPDATE_DIR  => DDS_FILES_DIR() . 'dds_update_files/';
use constant DDS_CHANGE_FILE => DDS_UPDATE_DIR() . 'RecordCounts.txt';

sub dds_build {
  my ( $db, $ini_info, $dds_type, $db_vendor ) = @_;
  
  my $dds_sql = [];

  logit( 'Prepare the Dosing Decision Support build configuration for ' . "'$db_vendor'" );
  
  my $fdb_input_path;
  my $product_version;
  if ( $dds_type eq 'fdb' || $dds_type eq 'full' ) {
    # locate the FDB data files
    if ( -e FDB_FILES_PREFIX . FDB_INPUT_DIRECTORY . '/' . FDB_ZIP_FILE
      && -e FDB_FILES_PREFIX . '/' . FDB_PRODUCT_INFO
    ) {
      $fdb_input_path = cwd() . '/' . FDB_FILES_PREFIX;
    } else {
      while ( 1 ) {
        foreach my $adrive ( 'C' .. 'Z' ) {
          if ( -e $adrive . ':/' . FDB_INPUT_DIRECTORY . '/' . FDB_ZIP_FILE ) {
            $fdb_input_path = $adrive . ':/';
            last;
          }
        }
        last if $fdb_input_path;
        print "FDB 'Med Knowledge' Disk not found\nInsert the 'Med Knowledge' disk, then type 'Enter'\n";
        readline STDIN;
      }
    }

    my $filename = $fdb_input_path . FDB_PRODUCT_INFO;
    open my $fp, $filename or logit ( "Failure loading FDB file '$filename'" );
    $product_version = <$fp>;
    chomp $product_version;
    close $fp;
  }

  my $multum_mdb_path;
  my $mdb_info;
  if ( $dds_type eq 'multum' || $dds_type eq 'full' ) {
    # DDS is only built for US implementations.
    
    # locate the path to the Multum - VantageRx.mdb file
    if ( -e cwd() . '/' . MULTUM_FILES . '/' . MULTUM_MDB_NAME ) {
      $multum_mdb_path = cwd() . '/' . MULTUM_FILES;
    }
    my_die( 'Cannot find Multum ' . MULTUM_MDB_NAME . ' file' ) unless $multum_mdb_path;

    use Win32::ODBC;
    use Win32::OLE;
    # Include the constants for the Microsoft Access "Data Access Object".
    use Win32::OLE::Const 'Microsoft DAO';
    my $DSN      = 'MyVantageRx';
    my @Drivers  = ( 'Microsoft Access Driver (*.mdb, *.accdb)', 'Microsoft Access Driver (*.mdb)' );
    my $Fullname = $multum_mdb_path . '/' . MULTUM_MDB_NAME;
    Win32::ODBC::ConfigDSN(ODBC_REMOVE_DSN, '', "DSN=$DSN") if Win32::ODBC::DataSources($DSN);
    my $Access = Win32::OLE->new('Access.Application', 'Quit');
    my $Workspace = $Access->DBEngine->CreateWorkspace('', 'Admin', '');
    my $Database = $Workspace->CreateDatabase($Fullname, dbLangGeneral);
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
    print "Using Driver '$Driver'\n";
    Win32::ODBC::ConfigDSN ( ODBC_ADD_DSN, $Driver, "DSN=$DSN", "Description=Multum", "DBQ=$Fullname", "DEFAULTDIR=$multum_mdb_path", "UID=", "PWD=" ) 
      or my_die ( 'Failed to create ODBC connection for the Access database' );

    my $vrx_db = DBI->connect('dbi:ODBC:'.$DSN) or my_die ( "Cannot connect to '$DSN' database: ", $DBI::errstr );
    
    my $vrx_sth = sql_prepare( $vrx_db, 'SELECT * FROM database_info');
    sql_execute($vrx_sth);
    $mdb_info = sql_fetchrow( $vrx_sth );
    sql_finish ( $vrx_sth );
    my_die ( "Unable to load Multum 'data_version'" ) unless $mdb_info->{'data_version'};
    my_die ( "Multum domain '$mdb_info->{'domain_name'}' is not valid" ) unless lc $mdb_info->{'domain_name'} eq 'united states';
    logit ( "Build DDS for Multum - Version $mdb_info->{'data_version'} / $mdb_info->{'domain_name'})" );
  }
  
  dds_build_setup( $db );
  
  # Process the Dosing Decision Support database 
  while ( 1 ) {
    unlink './dds_files/dds_update_files/RecordCounts.txt';
    run_dds_builder( {
      'dds_type'        => $dds_type,
      'fdb_input_path'  => $fdb_input_path,
      'multum_mdb_path' => $multum_mdb_path,
      'multum_mdb_name' => MULTUM_MDB_NAME,
    } );
    last if -e 'dds_files/dds_update_files/RecordCounts.txt';
  }
  
  update_dds_tables( $db, $ini_info, $dds_sql, $dds_type );
  
  logit ( 'Create DDS Drug Database version information (database_info)' );
  sql_do ( $db, 'USE ' . DDS_DB  );
  my $sql = "IF EXISTS (SELECT * from sysobjects WHERE id = object_id('database_info') and OBJECTPROPERTY(id, 'IsUserTable') = 1) DROP TABLE database_info";
  push @{$dds_sql}, [ $sql ];
  sql_do ( $db, $sql );
  $sql = "CREATE TABLE dbo.database_info( vendor VARCHAR(40) NOT NULL, data_version CHAR(20) NOT NULL, change_date VARCHAR(20) NOT NULL, domain_name VARCHAR(30) NOT NULL, date_loaded DATETIME, disclaimer VARCHAR(2000) )";
  push @{$dds_sql}, [ $sql ];
  sql_do ( $db, $sql ); 
  if ( $dds_type eq 'fdb' || $dds_type eq 'full' ) {
    my $sth = sql_prepare ( $db, 'INSERT INTO database_info(vendor,data_version,change_date,domain_name) VALUES(?,?,?,?)' );
    sql_execute ( $sth, 'FDB', $product_version, $product_version, 'United States'  );
    sql_finish ( $sth );
    $ini_info->{'dosing_decision_support.dbo.database_info'}++;
  }
  if ( $dds_type eq 'multum' || $dds_type eq 'full' ) {
    my $sth = sql_prepare ( $db, 'INSERT INTO database_info(vendor,data_version,change_date,domain_name) VALUES(?,?,?,?)' );
    sql_execute ( $sth, 'Multum', $mdb_info->{'data_version'}, $mdb_info->{'change_date'}, $mdb_info->{'domain_name'} );
    sql_finish ( $sth );
    $ini_info->{'dosing_decision_support.dbo.database_info'}++;
  }
  
  logit ( "Create 'install_dds.sql' file" );
  open my $install_sql, '>', 'tables\install_dds.sql' or my_die( "ERROR: Cannot create 'install_dds.sql' file" );
  print $install_sql Dumper ( $dds_sql );
  close $install_sql;
  
}


sub run_dds_builder {
  my $options = shift;
  
  logit( "Configure the 'DDS Builder'" );
  my $cwd = cwd();
  $cwd =~ s/\//\\/g;

  SetAttributes( 'dds_files\\dds_build\\BulkLoad\\CDS_UNIT.txt', 0 );
  SetAttributes( 'dds_files\\dds_build\\BulkLoad\\CDS_UNIT_MAPPING.txt', 0 );
  SetAttributes( 'dds_files\\TerminologyDataBuilder.exe.config', 0 );

  my @xml_info;  
  open my $FP, '<', DDS_FILES_DIR() . 'TerminologyDataBuilder.exe.config';
  while ( <$FP> ) {
    chomp;
    $_ =~ s/value=".*\\dds_files\\/value="$cwd\\dds_files\\/;
    $_ =~ s/output_path=".*\\dds_files\\/output_path="$cwd\\dds_files\\/;
    $_ =~ s/Multum SourceDirectory="[^"]*"/Multum SourceDirectory="$options->{'multum_mdb_path'}"/; #"
    $_ =~ s/AccessDBFileName="[^"]*"/AccessDBFileName="$options->{'multum_mdb_name'}"/; #"
    $_ =~ s/FirstDataBank SourceDirectory="[^"]*"/FirstDataBank SourceDirectory="$options->{'fdb_input_path'}"/; #"
    $_ =~ s/FirstDataBankDosing SourceDirectory="[^"]*"/FirstDataBankDosing SourceDirectory="$options->{'fdb_input_path'}"/; #"
    if ( $options->{'dds_type'} eq 'fdb' || $options->{'dds_type'} eq 'full' ) {
      # enable FDB processing
      $_ =~ s/<!-- FirstDataBankBuildStart\s*$/<!-- FirstDataBankBuildStart -->/;
      $_ =~ s/^\s*FirstDataBankBuildEnd -->/<!-- FirstDataBankBuildEnd -->/;
    } else {
      # disable Multum processing
      $_ =~ s/<!-- FirstDataBankBuildStart -->/<!-- FirstDataBankBuildStart/;
      $_ =~ s/^<!-- FirstDataBankBuildEnd -->/FirstDataBankBuildEnd -->/;
    }
    if ( $options->{'dds_type'} eq 'multum' || $options->{'dds_type'} eq 'full' ) {
      # enable Multum processing
      $_ =~ s/<!-- MultumBuildStart\s*$/<!-- MultumBuildStart -->/;
      $_ =~ s/^\s*MultumBuildEnd -->/<!-- MultumBuildEnd -->/;
    } else {
      # disable Multum processing
      $_ =~ s/<!-- MultumBuildStart -->/<!-- MultumBuildStart/;
      $_ =~ s/<!-- MultumBuildEnd -->/MultumBuildEnd -->/;
    }
    push @xml_info, $_."\n";
  }
  close $FP;
  open $FP, '>', DDS_FILES_DIR() . 'TerminologyDataBuilder.exe.config';
  print $FP @xml_info;
  close $FP;
  logit("Run the 'DDS builder'");
  my $data_builder = DDS_FILES_DIR() . 'TerminologyDataBuilder.exe';
  my $run_exec = `$data_builder`;
}

sub dds_build_setup {
  my $db = shift;

  logit ( 'Create DDS Drug Database version information (database_info)' );

	sql_do( $db,
    "IF EXISTS (SELECT dbid FROM master..sysdatabases WHERE name='dds_build')
	   BEGIN
	     DROP DATABASE dds_build
	   END");
	sql_do( $db,
    "IF NOT EXISTS (SELECT dbid FROM master..sysdatabases WHERE name='dds_build')
	   BEGIN
	     CREATE DATABASE dds_build
	   END");
	sql_do ( $db, 'USE dds_build' );

	foreach ( 'Base', 'FDB', 'FDBDosing', 'MULTUM', 'SNOMED' ) {
		my $sql_file = 'dds_files/build SQL/BuildDatabaseSetup_' . $_ . '.sql';
		logit ( "LOAD: '$sql_file'" );
		open ( my $fp, $sql_file ) or return "Can't open '$sql_file'";
		my @sql_commands;
		foreach my $line ( <$fp> ) {
			if ( $line =~ /^\s*GO/ ) {
				next if $line !~ /\S/;
				sql_do ( $db, join ( '', @sql_commands ), 'There is already an object named' );
				@sql_commands = (); 
			} elsif ( $line =~ /\S/ ) {
				push @sql_commands, $line;
			}
		}
		sql_do ( $db, join ( '', @sql_commands ), 'There is already an object named' ) if @sql_commands;
	}
}

## Specify the schemas for the DDS tables, with the table alters in a specific order
our @DDS_TABLES = (
  { 'table'   => 'dbo.database_info',
    'drop'    => 1,
    'columns' => [
      {'name' => 'vendor', 'schema' => 'VARCHAR(40) NOT NULL'},
      {'name' => 'data_version', 'schema' => 'CHAR(4) NOT NULL'},
      {'name' => 'change_date', 'schema' => 'VARCHAR(20) NOT NULL'},
      {'name' => 'domain_name', 'schema' => 'VARCHAR(30) NOT NULL'},
      {'name' => 'date_loaded', 'schema' => 'DATETIME NULL'},
      {'name' => 'disclaimer', 'schema' => 'VARCHAR(2000) NULL'},
    ],
  },
  { 'table'   => 'dbo.server_database',
    'drop'    => 1,
    'columns' => [
      {'name' => 'generic_database_nm', 'schema' => 'varchar(50) NOT NULL'},
      {'name' => 'database_type', 'schema' => 'varchar(10) NOT NULL'},
      {'name' => 'server_nm', 'schema' => 'varchar(30) NULL'},
      {'name' => 'database_nm', 'schema' => 'varchar(50) NULL'},
      {'name' => 'server_ip', 'schema' => 'varchar(30) NULL'},
    ],
    'constraint' => {'PK_server_database' => 'PRIMARY KEY CLUSTERED ([generic_database_nm] ASC, [database_type] ASC)'}
  },
  { 'table'   => 'MDS.CDS_MODULE',
    'drop'    => 1,
    'columns' => [
      {'name' => 'MODULE_ID', 'schema' => 'int NOT NULL'},
      {'name' => 'NAME', 'schema'      => 'varchar(100) NOT NULL'},
      {'name' => 'CODE', 'schema'      => 'varchar(20) NOT NULL'},
      {'name' => 'ISACTIVE', 'schema'  => 'bit NOT NULL'},
    ],
    'constraint' => {'PK_CDS_MODULE' => 'PRIMARY KEY CLUSTERED ([MODULE_ID] ASC)'}
  },
  { 'table' => 'MDS.CDS_UNIT',
    'drop'  => 1,
    'columns' => [
      {'name' => 'UNIT', 'schema' => 'varchar(30) NOT NULL'},
      {'name' => 'UNIT_TYPE_CODE', 'schema' => 'int NOT NULL'},
      {'name' => 'WEIGHT_IS_REQUIRED', 'schema' => 'bit NOT NULL'},
      {'name' => 'BSA_IS_REQUIRED', 'schema' => 'bit NOT NULL'},
      {'name' => 'RESULT_UNIT', 'schema' => 'varchar(30) NOT NULL'},
    ],
    'constraint' => {'PK_CDS_UNIT' => 'PRIMARY KEY CLUSTERED ([UNIT] ASC)'}
  },
  { 'table'   => 'MDS.CDS_UNIT_MAPPING',
    'drop'    => 1,
    'columns' => [
      {'name' => 'UNIT_FROM', 'schema' => 'varchar(30) NOT NULL'},
      {'name' => 'UNIT_TO', 'schema'   => 'varchar(30) NOT NULL'},
      {'name' => 'CONVERSION_FACTOR', 'schema' => 'numeric(18,8) NOT NULL'},
    ],
    'constraint' => {'PK_CDS_UNIT_MAPPING' => 'PRIMARY KEY CLUSTERED ([UNIT_FROM] ASC, [UNIT_TO] ASC)'}
  },
  { 'table' => 'MDS.CTS_BUILDINFO',
    'drop'  => 1,
    'columns' => [
      {'name' => '[BUILDID]', 'schema' => 'int NOT NULL'},
      {'name' => '[LASTBUILDDATE]', 'schema' => '[datetime] NULL'},
    ],
    'constraint' => {'[PK_CTS_BUILDINFO]' => 'PRIMARY KEY CLUSTERED ([BUILDID] ASC)'}
  },
  { 'table'   => 'MDS.CTS_PRODUCT_TERM_LINK',
    'drop'    => 1,
    'columns' => [
      {'name' => '[PRODUCT_ID]', 'schema' => '[varchar](50) NOT NULL'},
      {'name' => '[GENERIC_TERMTYPEID]', 'schema' => '[int] NOT NULL'},
      {'name' => '[GENERIC_TERMCODE]', 'schema' => '[varchar](50) NOT NULL'},
    ],
    'constraint' => {'[PK_CTS_PRODUCT_TERM_LINK]' => 'PRIMARY KEY CLUSTERED ([PRODUCT_ID] ASC)'}
  },
  { 'table'   => 'MDS.CTS_TEMPTABLE',
    'drop'    => 1,
    'columns' => [
      {'name' => '[ID]', 'schema' => '[uniqueidentifier] NOT NULL'},
      {'name' => '[TERMTYPEID]', 'schema' => '[int] NOT NULL'},
      {'name' => '[TERMCODE]', 'schema' => '[varchar](255) NOT NULL'},
    ],
    'constraint' => {'[PK_CTS_TEMPTABLE]' => 'PRIMARY KEY CLUSTERED ([ID] ASC, [TERMTYPEID] ASC, [TERMCODE] ASC)'}
  },
  { 'table'   => 'MDS.CTS_TERM',
    'drop'    => 2,
    'columns' => [
      {'name' => '[TERMTYPEID]', 'schema' => '[int] NOT NULL'},
      {'name' => '[TERMCODE]', 'schema' => '[varchar](50) NOT NULL'},
      {'name' => '[DISPLAYDESC]', 'schema' => '[varchar](255) NOT NULL'},
      {'name' => '[ISINITIALSUBSET]', 'schema' => '[bit] NOT NULL'},
      {'name' => '[PREFERREDSYNONYM]', 'schema' => '[varchar](255) NULL'},
      {'name' => '[UMLS_CUI]', 'schema' => '[varchar](50) NULL'},
      {'name' => '[ISRETIRED]', 'schema' => '[bit] NOT NULL'},
      {'name' => '[RETIREDATE]', 'schema' => '[datetime] NULL'},
      {'name' => '[ISREPLACED]', 'schema' => '[bit] NOT NULL'},
      {'name' => '[REPLACEMENTTERMCODE]', 'schema' => '[varchar](50) NULL'},
      {'name' => '[ADDDATE]', 'schema' => '[datetime] NOT NULL'},
      {'name' => '[CHANGEDATE]', 'schema' => '[datetime] NOT NULL'},
    ],
    'constraint' => {'[PK_CTS_TERM]' => 'PRIMARY KEY CLUSTERED ([TERMTYPEID] ASC, [TERMCODE] ASC)'},
    'alter' => [
      {'table' => 'MDS.CTS_TERM', 'change' => 'WITH CHECK ADD CONSTRAINT [FK_CTS_TERM_01] FOREIGN KEY([TERMTYPEID]) REFERENCES [MDS].[CTS_TERMTYPE] ([TERMTYPEID])'},
      {'table' => 'MDS.CTS_TERM', 'change' => 'CHECK CONSTRAINT [FK_CTS_TERM_01]'},
    ],
  },
  { 'table'   => 'MDS.CTS_TERMDOMAIN',
    'drop'    => 3,
    'columns' => [
      {'name' => '[TERMDOMAINID]', 'schema' => '[int] NOT NULL'},
      {'name' => '[NAME]', 'schema' => '[varchar](100) NOT NULL'},
      {'name' => '[ISACTIVE]', 'schema' => '[bit] NOT NULL'},
    ],
    'constraint' => {'[PK_CTS_TERMDOMAIN]' => 'PRIMARY KEY CLUSTERED ([TERMDOMAINID] ASC)'}
  },
  { 'table'   => 'MDS.CTS_TERMSEARCH',
    'drop'    => 1,
    'columns' => [
      {'name' => '[TERMTYPEID]', 'schema' => '[int] NOT NULL'},
      {'name' => '[TERMCODE]', 'schema' => '[varchar](50) NOT NULL'},
      {'name' => '[SEARCHTERMCODE]', 'schema' => '[varchar](50) NOT NULL'},
      {'name' => '[DISPLAYDESC]', 'schema' => '[varchar](255) NOT NULL'},
      {'name' => '[SEARCHDESC]', 'schema' => '[varchar](255) NOT NULL'},
      {'name' => '[METAPHONE1]', 'schema' => '[varchar](255) NULL'},
      {'name' => '[METAPHONE2]', 'schema' => '[varchar](255) NULL'},
      {'name' => '[SEARCHTERMTYPEID]', 'schema' => '[int] NOT NULL'},
    ],
    'constraint' => {'[PK_CTS_TERMSEARCH]' => 'PRIMARY KEY CLUSTERED ([TERMTYPEID] ASC, [TERMCODE] ASC, [SEARCHTERMCODE] ASC)'},
    'alter' => [
      {'table' => 'MDS.CTS_TERMSEARCH', 'change' => 'WITH NOCHECK ADD  CONSTRAINT [FK_CTS_TERMSEARCH_01] FOREIGN KEY([TERMTYPEID], [TERMCODE]) REFERENCES [MDS].[CTS_TERM] ([TERMTYPEID], [TERMCODE])'},
      {'table' => 'MDS.CTS_TERMSEARCH', 'change' => 'CHECK CONSTRAINT [FK_CTS_TERMSEARCH_01]'},
      {'table' => 'MDS.CTS_TERMSEARCH', 'change' => 'WITH NOCHECK ADD  CONSTRAINT [FK_CTS_TERMSEARCH_02] FOREIGN KEY([SEARCHTERMTYPEID]) REFERENCES [MDS].[CTS_SEARCHTERMTYPE] ([SEARCHTERMTYPEID])'},
      {'table' => 'MDS.CTS_TERMSEARCH', 'change' => 'CHECK CONSTRAINT [FK_CTS_TERMSEARCH_02]'},
    ]
  },
  { 'table'   => 'MDS.CTS_TERMSOURCE',
    'drop'    => 3,
    'columns' => [
      {'name' => '[TERMSOURCEID]', 'schema' => '[int] NOT NULL'},
      {'name' => '[NAME]', 'schema' => '[varchar](100) NOT NULL'},
      {'name' => '[ISACTIVE]', 'schema' => '[bit] NOT NULL'},
    ],
    'constraint' => {'[PK_CTS_TERMSOURCE]' => 'PRIMARY KEY CLUSTERED ([TERMSOURCEID] ASC)'}
  },
  { 'table'   => 'MDS.CTS_TERMTYPE',
    'drop'    => 2,
    'columns' => [
      {'name' => '[TERMTYPEID]', 'schema' => '[int] NOT NULL'},
      {'name' => '[NAME]', 'schema' => '[varchar](100) NOT NULL'},
      {'name' => '[ISACTIVE]', 'schema' => '[bit] NOT NULL'},
      {'name' => '[TERMSOURCEID]', 'schema' => '[int] NOT NULL'},
      {'name' => '[TERMDOMAINID]', 'schema' => '[int] NOT NULL'},
    ],
    'constraint' => {'[PK_CTS_TERMTYPE]' => 'PRIMARY KEY CLUSTERED ([TERMTYPEID] ASC)'},
    'alter' => [
      {'table' => 'MDS.CTS_TERMTYPE', 'change'  => 'WITH NOCHECK ADD  CONSTRAINT [FK_CTS_TERMTYPE_01] FOREIGN KEY([TERMSOURCEID]) REFERENCES [MDS].[CTS_TERMSOURCE] ([TERMSOURCEID])'},
      {'table' => 'MDS.CTS_TERMTYPE', 'change' => 'CHECK CONSTRAINT [FK_CTS_TERMTYPE_01]'},
      {'table' => 'MDS.CTS_TERMTYPE', 'change' => 'WITH NOCHECK ADD  CONSTRAINT [FK_CTS_TERMTYPE_02] FOREIGN KEY([TERMDOMAINID]) REFERENCES [MDS].[CTS_TERMDOMAIN] ([TERMDOMAINID])'},
      {'table' => 'MDS.CTS_TERMTYPE', 'change' => 'CHECK CONSTRAINT [FK_CTS_TERMTYPE_02]'},
    ],
  },
  { 'table'   => 'MDS.CTS_TERMUSAGE',
    'drop'    => 1,
    'columns' => [
      {'name' => '[TERMTYPEID]', 'schema' => '[int] NOT NULL'},
      {'name' => '[TERMCODE]', 'schema' => '[varchar](50) NOT NULL'},
      {'name' => '[USAGETYPEID]', 'schema' => '[int] NOT NULL'},
    ],
    'constraint' => {'[PK_CTS_TERMUSAGE]' => 'PRIMARY KEY CLUSTERED ([TERMTYPEID] ASC, [TERMCODE] ASC, [USAGETYPEID] ASC)'},
    'alter' => [ {'table' => 'MDS.CTS_TERMUSAGE', 'change' => 'WITH NOCHECK ADD  CONSTRAINT [FK_CTS_TERMUSAGE_01] FOREIGN KEY([TERMTYPEID], [TERMCODE]) REFERENCES [MDS].[CTS_TERM] ([TERMTYPEID], [TERMCODE])'},
                 {'table' => 'MDS.CTS_TERMUSAGE', 'change' => 'CHECK CONSTRAINT [FK_CTS_TERMUSAGE_01]'},
                 {'table' => 'MDS.CTS_TERMUSAGE', 'change' => 'WITH NOCHECK ADD  CONSTRAINT [FK_CTS_TERMUSAGE_02] FOREIGN KEY([USAGETYPEID]) REFERENCES [MDS].[CTS_USAGETYPE] ([USAGETYPEID])'},
                 {'table' => 'MDS.CTS_TERMUSAGE', 'change' => 'CHECK CONSTRAINT [FK_CTS_TERMUSAGE_02]'},
               ]
  },
  { 'table'   => 'MDS.CTS_SEARCHTERMTYPE',
    'drop'    => 2,
    'columns' => [
      {'name' => '[SEARCHTERMTYPEID]', 'schema' => '[int] NOT NULL'},
      {'name' => '[NAME]', 'schema' => '[varchar](100) NOT NULL'},
      {'name' => '[ISACTIVE]', 'schema' => '[bit] NOT NULL'},
    ],
    'constraint' => {'[PK_CTS_SEARCHTERMTYPE]' => 'PRIMARY KEY CLUSTERED ([SEARCHTERMTYPEID] ASC)'}
  },
  { 'table'   => 'MDS.CTS_UPDATEHISTORY',
    'drop'    => 1,
    'columns' => [
      {'name' => '[HISTORYID]', 'schema' => '[int] IDENTITY(1,1) NOT NULL'},
      {'name' => '[APPLIEDDATE]', 'schema' => '[datetime] NOT NULL'},
      {'name' => '[BUILDDATE]', 'schema' => '[datetime] NOT NULL'},
    ],
    'constraint' => {'[PK_CTS_UPDATEHISTORY]' => 'PRIMARY KEY CLUSTERED ([HISTORYID] ASC)'}
  },
  { 'table'   => 'MDS.CTS_USAGETYPE',
    'drop'    => 1,
    'columns' => [
      {'name' => '[USAGETYPEID]', 'schema' => '[int] NOT NULL'},
      {'name' => '[NAME]', 'schema' => '[varchar](100) NOT NULL'},
      {'name' => '[ISACTIVE]', 'schema' => '[bit] NOT NULL'},
    ],
    'constraint' => {'[PK_CTS_USAGETYPE]' => 'PRIMARY KEY CLUSTERED ([USAGETYPEID] ASC)'}
  },
  { 'table'   => 'MDS.CUS_DOSE_SINGLE',
    'drop'    => 2,
    'columns' => [
      {'name' => '[CUSTOM_SET_ID]', 'schema' => '[varchar](50) NOT NULL'},
      {'name' => '[TERMTYPEID]', 'schema' => '[int] NOT NULL'},
      {'name' => '[TERMCODE]', 'schema' => '[varchar](50) NOT NULL'},
      {'name' => '[DOSE_ROUTE_ID]', 'schema' => '[varchar](10) NOT NULL'},
      {'name' => '[AGE_DAYS_LOW]', 'schema' => '[int] NOT NULL'},
      {'name' => '[AGE_DAYS_HIGH]', 'schema' => '[int] NOT NULL'},
      {'name' => '[SINGLE_DOSE_MAX_STR]', 'schema' => '[numeric](16, 6) NULL'},
      {'name' => '[SINGLE_DOSE_MAX_STR_UNIT]', 'schema' => '[varchar](30) NULL'},
      {'name' => '[SINGLE_DOSE_NTE_STR]', 'schema' => '[numeric](16, 6) NULL'},
      {'name' => '[SINGLE_DOSE_NTE_STR_UNIT]' , 'schema'=> '[varchar](30) NULL'},
      {'name' => '[SINGLE_DOSE_MAX_QTY]', 'schema' => '[numeric](16, 6) NULL'},
      {'name' => '[SINGLE_DOSE_MAX_QTY_UNIT]', 'schema' => '[varchar](30) NULL'},
      {'name' => '[SINGLE_DOSE_NTE_QTY]', 'schema' => '[numeric](16, 6) NULL'},
      {'name' => '[SINGLE_DOSE_NTE_QTY_UNIT]', 'schema' => '[varchar](30) NULL'},
      {'name' => '[RENAL_IND]', 'schema' => '[bit] NOT NULL'},
      {'name' => '[HEPATIC_IND]', 'schema' => '[bit] NOT NULL'},
      {'name' => '[WEIGHT_REQUIRED_IND]', 'schema' => '[bit] NOT NULL'},
      {'name' => '[BSA_REQUIRED_IND]', 'schema' => '[bit] NOT NULL'},
      {'name' => '[DOSE_ROUTE_DESC]', 'schema' => '[varchar](100) NULL'},
      {'name' => '[ADD_DATE]', 'schema' => '[datetime] NULL'},
      {'name' => '[CHANGE_DATE]', 'schema' => '[datetime] NULL'},
      {'name' => '[CHANGE_USERNAME]', 'schema' => '[varchar](100) NULL'},
    ],
    'constraint' => {'[PK_CUS_DOSE_SINGLE]' => 'PRIMARY KEY CLUSTERED ([CUSTOM_SET_ID] ASC, [TERMTYPEID] ASC, [TERMCODE] ASC, [DOSE_ROUTE_ID] ASC, [AGE_DAYS_LOW] ASC, [AGE_DAYS_HIGH] ASC)'}
  },
  { 'table'   => 'MDS.CUS_DOSE_SUMMARY',
    'drop'    => 2,
    'columns' => [
      {'name' => '[CUSTOM_SET_ID]', 'schema' => '[varchar](50) NOT NULL'},
      {'name' => '[TERMTYPEID]', 'schema' => '[int] NOT NULL'},
      {'name' => '[TERMCODE]', 'schema' => '[varchar](50) NOT NULL'},
      {'name' => '[SUMMARY_DATA]', 'schema' => '[varchar](max) NOT NULL'},
      {'name' => '[SUMMARY_FORMAT_CODE]', 'schema' => '[int] NOT NULL'},
      {'name' => '[ADD_DATE]', 'schema' => '[datetime] NULL'},
      {'name' => '[CHANGE_DATE]', 'schema' => '[datetime] NULL'},
      {'name' => '[CHANGE_USERNAME]', 'schema' => '[varchar](100) NULL'},
    ],
    'constraint' => {'[PK_CUS_DOSE_SUMMARY]' => 'PRIMARY KEY CLUSTERED ([CUSTOM_SET_ID] ASC, [TERMTYPEID] ASC, [TERMCODE] ASC)'}
  },
  { 'dds_type' => 'fdb',
    'table'    => 'MDS.FDB_DOSE_SINGLE',
    'drop'     => 2,
    'columns'  => [
      {'name' => '[DRUG_ID]', 'schema' => '[varchar](50) NOT NULL'},
      {'name' => '[DOSE_ROUTE_ID]', 'schema' => '[varchar](3) NOT NULL'},
      {'name' => '[AGE_DAYS_LOW]', 'schema' => '[int] NOT NULL'},
      {'name' => '[AGE_DAYS_HIGH]', 'schema' => '[int] NOT NULL'},
      {'name' => '[SINGLE_DOSE_MAX_STR]', 'schema' => '[numeric](16, 6) NULL'},
      {'name' => '[SINGLE_DOSE_MAX_STR_UNIT]', 'schema' => '[varchar](30) NULL'},
      {'name' => '[SINGLE_DOSE_NTE_STR]', 'schema' => '[numeric](16, 6) NULL'},
      {'name' => '[SINGLE_DOSE_NTE_STR_UNIT]', 'schema' => '[varchar](30) NULL'},
      {'name' => '[SINGLE_DOSE_MAX_QTY]', 'schema' => '[numeric](16, 6) NULL'},
      {'name' => '[SINGLE_DOSE_MAX_QTY_UNIT]', 'schema' => '[varchar](30) NULL'},
      {'name' => '[SINGLE_DOSE_NTE_QTY]', 'schema' => '[numeric](16, 6) NULL'},
      {'name' => '[SINGLE_DOSE_NTE_QTY_UNIT]', 'schema' => '[varchar](30) NULL'},
      {'name' => '[RENAL_IND]', 'schema' => '[bit] NOT NULL'},
      {'name' => '[HEPATIC_IND]', 'schema' => '[bit] NOT NULL'},
      {'name' => '[WEIGHT_REQUIRED_IND]', 'schema' => '[bit] NOT NULL'},
      {'name' => '[BSA_REQUIRED_IND]', 'schema' => '[bit] NOT NULL'},
      {'name' => '[DOSE_ROUTE_DESC]', 'schema' => '[varchar](100) NULL'},
    ],
    'constraint' => {'[PK_FDB_DOSE_SINGLE]' => 'PRIMARY KEY CLUSTERED ([DRUG_ID] ASC, [DOSE_ROUTE_ID] ASC, [AGE_DAYS_LOW] ASC, [AGE_DAYS_HIGH] ASC)'}
  },
  { 'dds_type' => 'fdb',
    'table'    => 'MDS.FDB_DOSE_SUMMARY',
    'drop'     => 2,
    'columns'  => [
      {'name' => '[DRUG_ID]', 'schema' => '[varchar](50) NOT NULL'},
      {'name' => '[SUMMARY_XML]', 'schema' => '[varchar](max) NOT NULL'},
    ],
    'constraint' => {'[PK_FDB_DOSE_SUMMARY]' => 'PRIMARY KEY CLUSTERED ([DRUG_ID] ASC)'}
  },
  { 'dds_type' => 'multum',
    'table'    => 'MDS.MUL_DOSE_SINGLE',
    'drop'     => 2,
    'columns'  => [
      {'name' => '[DRUG_ID]', 'schema' => '[varchar](50) NOT NULL'},
      {'name' => '[DOSE_ROUTE_ID]', 'schema' => '[varchar](10) NOT NULL'},
      {'name' => '[AGE_DAYS_LOW]', 'schema' => '[int] NOT NULL'},
      {'name' => '[AGE_DAYS_HIGH]', 'schema' => '[int] NOT NULL'},
      {'name' => '[WEIGHT_KG_LOW]', 'schema' => '[numeric](6, 2) NOT NULL'},
      {'name' => '[WEIGHT_KG_HIGH]', 'schema' => '[numeric](6, 2) NOT NULL'},
      {'name' => '[SINGLE_DOSE_MAX_STR]', 'schema' => '[numeric](16, 6) NULL'},
      {'name' => '[SINGLE_DOSE_MAX_STR_UNIT]', 'schema' => '[varchar](30) NULL'},
      {'name' => '[SINGLE_DOSE_MAX_QTY]', 'schema' => '[numeric](16, 6) NULL'},
      {'name' => '[SINGLE_DOSE_MAX_QTY_UNIT]', 'schema' => '[varchar](30) NULL'},
      {'name' => '[RENAL_IND]', 'schema' => '[bit] NOT NULL'},
      {'name' => '[HEPATIC_IND]', 'schema' => '[bit] NOT NULL'},
      {'name' => '[WEIGHT_REQUIRED_IND]', 'schema' => '[bit] NOT NULL'},
      {'name' => '[BSA_REQUIRED_IND]', 'schema' => '[bit] NOT NULL'},
      {'name' => '[DOSE_ROUTE_DESC]', 'schema' => '[varchar](100) NULL'},
    ],
    'constraint' => {'[PK_MUL_DOSE_SINGLE]' => 'PRIMARY KEY CLUSTERED ([DRUG_ID] ASC, [DOSE_ROUTE_ID] ASC,  [AGE_DAYS_LOW] ASC, [AGE_DAYS_HIGH] ASC, [WEIGHT_KG_LOW] ASC, [WEIGHT_KG_HIGH] ASC)'}
  },
  { 'dds_type'  => 'multum',
    'table'   => 'MDS.MUL_DOSE_SUMMARY',
    'drop'    => 2,
    'columns' => [
      {'name' => '[DRUG_ID]', 'schema' => '[varchar](50) NOT NULL'},
      {'name' => '[SUMMARY_XML]', 'schema' => '[varchar](max) NOT NULL'},
    ],
   'constraint' => {'[PK_MUL_DOSE_SUMMARY]' => 'PRIMARY KEY CLUSTERED ([DRUG_ID] ASC)'}
  },
);

sub update_dds_tables {
	my ( $db, $ini_info, $dds_sql, $dds_type ) = @_;
	
	# Prepare the Dosing Decision Support database  
  my $sql = "IF NOT EXISTS (SELECT dbid FROM master..sysdatabases WHERE name='" . DDS_DB . "')
	  BEGIN
	    CREATE DATABASE dosing_decision_support;
	  END";
  push @{$dds_sql}, [ $sql ];
  sql_do( $db, $sql );
 	$sql = 'USE ' . DDS_DB;
  push @{$dds_sql}, [ $sql ];
  sql_do( $db, $sql );

  $sql = 'alter database dosing_decision_support set RECOVERY SIMPLE';
  push @{$dds_sql}, [ $sql ];
  sql_do( $db, $sql );

	$sql = "IF NOT EXISTS(SELECT 1 FROM information_schema.schemata WHERE schema_name='" . DDS_SCHEMA . "') EXEC ('CREATE SCHEMA MDS AUTHORIZATION DBO');";
  push @{$dds_sql}, [ $sql ];
  sql_do( $db, $sql );


	## Drop the DDS tables
	for my $drop_level ( 1 .. 3 ) {
		foreach my $dds_table ( @DDS_TABLES ) {
      if ( exists $dds_table->{'dds_type'} ) {
        # create the vendor specific tables based on the build type selected 
        next if $dds_type ne 'full' && $dds_type ne $dds_table->{'dds_type'};
      }
			next unless $dds_table->{'drop'} == $drop_level;
			logit ( "DROP --- $drop_level - '$dds_table->{'table'}'" );
			my $table = $dds_table->{'table'};
	  	$sql = "IF EXISTS (SELECT * from sysobjects WHERE id = object_id('$table') and OBJECTPROPERTY(id, 'IsUserTable') = 1) DROP TABLE $table";
      
	    push @{$dds_sql}, [ $sql ];
	    sql_do( $db, $sql );
		}
	}

	## Build the DDS tables
	foreach my $dds_table ( @DDS_TABLES ) {
    if ( exists $dds_table->{'dds_type'} ) {
      # create the vendor specific tables based on the build type selected 
      next if $dds_type ne 'full' && $dds_type ne $dds_table->{'dds_type'};
    }
	  $ini_info->{DDS_DB.'.'.$dds_table->{'table'}} = 0;
	  my @col_creates = map { $_->{'name'} . ' ' . $_->{'schema'} } @{$dds_table->{'columns'}};
	  $sql = "CREATE TABLE $dds_table->{'table'} (" . join ( ', ',  @col_creates ) . ')';
    push @{$dds_sql}, [ $sql ];
    sql_do( $db, $sql );
	}

  ## Gather information and load the tables
  open my $dds_changes, '<', DDS_CHANGE_FILE or return 'Cannot find dosing decision support change file '.DDS_CHANGE_FILE.'.';
  while (<$dds_changes>) {
    chomp;

    ## RecordCounts.txt is in the following format:
    ## Counter | table name | table update file | row change count
    my (undef, $table, $file, $changes) = split '\|';
    next unless exists $ini_info->{DDS_DB.'.'.DDS_SCHEMA.'.'.$table};
    logit( "Bulk load table '$table'" );
    
    $ini_info->{DDS_DB.'.'.DDS_SCHEMA.'.'.$table} = $changes;

    my $full_table_name = DDS_SCHEMA . '.' . $table;
    my $file_path = cwd() . '/dds_files/dds_build/Export/Working/ALL_DOSING/' . $file;
    my $bulk_sql = "BULK INSERT $full_table_name
                    FROM '$file_path'
                    WITH (FIELDTERMINATOR='|', KEEPNULLS)";
    sql_do( $db, $bulk_sql );
  }

  # If the MDS.CDS_MODULE table does not contain both Multum and FDB entries,
  # create the missing entry.
  my %cds_module_info = (
    3 => [ 'FDB Dose Range Check',    'FDB_DRC'    ],
    4 => [ 'Multum Dose Range Check', 'MULTUM_DRC' ],
  );
  
  my %info_exists;
  my $sth = sql_prepare ( $db, 'SELECT MODULE_ID FROM MDS.CDS_MODULE' );
  sql_execute ( $sth );
  while ( my $href = sql_fetchrow( $sth ) ) {
    $info_exists{$href->{'MODULE_ID'}} = 1;
  }
  sql_finish ( $sth );
  for my $module_id ( keys %cds_module_info ) {
    unless ( $info_exists{$module_id} ) {
      my $sth = sql_prepare( $db, 'INSERT INTO MDS.CDS_MODULE (MODULE_ID,NAME,CODE,ISACTIVE) VALUES (?,?,?,?)' );
      sql_execute ( $sth, $module_id, @{$cds_module_info{$module_id}}, 1 );
      sql_finish ( $sth );
    }
  }
  $ini_info->{DDS_DB.'.'.DDS_SCHEMA.'.CDS_MODULE'} = 2;
  
  # If the MDS.CTS_TERMTYPE table does not contain both Multum and FDB entries,
  # create the missing entry.
  my %cts_termtype_info = (
    1	=> [ 'FDB Generic Drug (HICL)',         1, 1, 1 ],
    2	=> [ 'FDB Brand Med Name',              1, 1,	1 ],
    3	=> [ 'FDB Allergen Group',              1, 1, 1 ],
    4	=> [ 'FDB Ingredient (HIC)',            1, 1, 1 ],
    5	=> [ 'SNOMED-CT Disorder',              1, 2, 2 ],
    6	=> [ 'SNOMED-CT Finding',               1, 2, 2 ],
    7	=> [ 'SNOMED-CT Procedure',             1, 2, 2 ],
    8	=> [ 'Multum Main Drug Code (MMDC)',    1, 3, 1 ],
    9	=> [ 'FDB Dispensable Drug (GCNSeqNo)', 1, 1, 1 ],
  );
  
  # verify that the content matches what we expect
  my %info_exists;
  my $sth = sql_prepare ( $db, 'SELECT * FROM MDS.CTS_TERMTYPE' );
  sql_execute ( $sth );
  while ( my $href = sql_fetchrow( $sth ) ) {
    my ( $name, $isactive, $termsourceid, $termdomainid ) = @{$cts_termtype_info{$href->{'TERMTYPEID'}}};
    unless ( $name eq $href->{'NAME'} &&
             $isactive == $href->{'ISACTIVE'} &&
             $termsourceid == $href->{'TERMSOURCEID'} &&
             $termdomainid == $href->{'TERMDOMAINID'}
    ) {
      my_die ( 'Mismatch for MDS.CTS_TERMTYPE',
        Dumper ( $href, $cts_termtype_info{$href->{'TERMTYPEID'}} )
      );
    }
  }
  sql_finish ( $sth );
  sql_do ( $db, 'TRUNCATE TABLE MDS.CTS_TERMTYPE' );
  my $sth = sql_prepare( $db, 'INSERT INTO MDS.CTS_TERMTYPE (TERMTYPEID,NAME,ISACTIVE,TERMSOURCEID,TERMDOMAINID) VALUES (?,?,?,?,?)' );
  for my $sel ( 1 .. 9 ) {
    sql_execute ( $sth, $sel, @{$cts_termtype_info{$sel}} );
  }
  sql_finish ( $sth );
  $ini_info->{DDS_DB.'.'.DDS_SCHEMA.'.CTS_TERMTYPE'} = 9;

  
  logit( 'Add constraints to DDS tables' );
  for my $dds_table (@DDS_TABLES) {
    if ( exists $dds_table->{'dds_type'} ) {
      # create the vendor specific tables based on the build type selected 
      next if $dds_type ne 'full' && $dds_type ne $dds_table->{'dds_type'};
    }
    if (exists $dds_table->{'constraint'}) {
      my $constraint = $dds_table->{'constraint'};
      for my $name ( keys %{$constraint} ) {
        $sql = "ALTER TABLE $dds_table->{'table'} ADD CONSTRAINT $name $constraint->{$name}";
        push @$dds_sql, [ $sql ];
        sql_do( $db, $sql );
      }
    }
  }
  
  logit( 'Alter DDS tables' );
  for my $dds_table (@DDS_TABLES) {
    if ( exists $dds_table->{'dds_type'} ) {
      # create the vendor specific tables based on the build type selected 
      next if $dds_type ne 'full' && $dds_type ne $dds_table->{'dds_type'};
    }
    if (exists $dds_table->{'alter'}) {
      for my $alter ( @{$dds_table->{'alter'}} ) {
        $sql = "ALTER TABLE $alter->{'table'} $alter->{'change'}";
        push @$dds_sql, [ $sql ];
        sql_do( $db, $sql );
      }
    }
  }
  
}

1;