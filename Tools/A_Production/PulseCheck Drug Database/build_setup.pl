use strict;

sub dds_build_setup {
	my $db = shift;
	my $dds_sql = shift;

	my $error_message;
	my $do_sql = sub {
	  my $sql = shift;
	  my $fail_ok = shift;
	  
	  my $sth = $db->prepare($sql);
	  if ( $sth->err ) {
	  	$error_message = "Fail on 'prepare' of sql\n$sql\n" . $sth->errstr . "\n";
	  	return 0;
	  }
	  $sth->execute();
	  if ( $sth->err && $sth->errstr !~ /\Q$fail_ok\E/i ) {
		  $error_message = "Fail (" . $sth->err . ") on 'execute' of sql\n$sql\n" . $sth->errstr . "\n";
		  return 0;
		}
		return 1;
	};
	
	&$do_sql("IF EXISTS (SELECT dbid FROM master..sysdatabases WHERE name='dds_build')
	          BEGIN
	            DROP DATABASE dds_build
	          END", '(SQL-24000)') or return $error_message;
	&$do_sql("IF NOT EXISTS (SELECT dbid FROM master..sysdatabases WHERE name='dds_build')
	          BEGIN
	            CREATE DATABASE dds_build
	          END", '(SQL-24000)') or return $error_message;
	&$do_sql ( 'USE dds_build' ) or return $error_message;
	
	foreach ( 'Base', 'FDB', 'FDBDosing', 'MULTUM', 'SNOMED' ) {
		my $sql_file = 'dds_files/build SQL/BuildDatabaseSetup_' . $_ . '.sql';
		print "LOAD: '$sql_file'\n";
		open ( my $fp, $sql_file ) or return "Can't open '$sql_file'";
		my @sql_commands;
		foreach my $line ( <$fp> ) {
			if ( $line =~ /^\s*GO/ ) {
				next if $line !~ /\S/;
				&$do_sql ( join ( '', @sql_commands ), 'There is already an object named' ) or return $error_message;
				@sql_commands = (); 
			} elsif ( $line =~ /\S/ ) {
				push @sql_commands, $line;
			}
		}
		&$do_sql ( join ( '', @sql_commands ), 'There is already an object named' ) if @sql_commands;
		return if $error_message;
	}
	
	return $error_message;
}



## Specify the schemas for the DDS tables, with the table alters in a specific order
our @DDS_TABLES = (
  { 'table'   => 'dbo.server_database',
    'drop'    => 1,
    'columns' => [ {'name' => 'generic_database_nm', 'schema' => 'varchar(50) NOT NULL'},
                   {'name' => 'database_type', 'schema' => 'varchar(10) NOT NULL'},
                   {'name' => 'server_nm', 'schema' => 'varchar(30) NULL'},
                   {'name' => 'database_nm', 'schema' => 'varchar(50) NULL'},
                   {'name' => 'server_ip', 'schema' => 'varchar(30) NULL'},
                 ],
    'constraint' => {'PK_server_database' => 'PRIMARY KEY CLUSTERED ([generic_database_nm] ASC, [database_type] ASC)'}
  },
  { 'table'   => 'MDS.CDS_MODULE',
    'drop'    => 1,
    'columns' => [ {'name' => 'MODULE_ID', 'schema' => 'int NOT NULL'},
                   {'name' => 'NAME', 'schema'      => 'varchar(100) NOT NULL'},
                   {'name' => 'CODE', 'schema'      => 'varchar(20) NOT NULL'},
                   {'name' => 'ISACTIVE', 'schema'  => 'bit NOT NULL'},
                 ],
    'constraint' => {'PK_CDS_MODULE' => 'PRIMARY KEY CLUSTERED ([MODULE_ID] ASC)'}
  },
  { 'table' => 'MDS.CDS_UNIT',
    'drop'  => 1,
    'columns' => [ {'name' => 'UNIT', 'schema' => 'varchar(30) NOT NULL'},
                   {'name' => 'UNIT_TYPE_CODE', 'schema' => 'int NOT NULL'},
                   {'name' => 'WEIGHT_IS_REQUIRED', 'schema' => 'bit NOT NULL'},
                   {'name' => 'BSA_IS_REQUIRED', 'schema' => 'bit NOT NULL'},
                   {'name' => 'RESULT_UNIT', 'schema' => 'varchar(30) NOT NULL'},
                 ],
    'constraint' => {'PK_CDS_UNIT' => 'PRIMARY KEY CLUSTERED ([UNIT] ASC)'}
  },
  { 'table'   => 'MDS.CDS_UNIT_MAPPING',
    'drop'    => 1,
    'columns' => [ {'name' => 'UNIT_FROM', 'schema' => 'varchar(30) NOT NULL'},
                   {'name' => 'UNIT_TO', 'schema'   => 'varchar(30) NOT NULL'},
                   {'name' => 'CONVERSION_FACTOR', 'schema' => 'numeric(18,8) NOT NULL'},
                 ],
    'constraint' => {'PK_CDS_UNIT_MAPPING' => 'PRIMARY KEY CLUSTERED ([UNIT_FROM] ASC, [UNIT_TO] ASC)'}
  },
  { 'table' => 'MDS.CTS_BUILDINFO',
    'drop'  => 1,
    'columns' => [ {'name' => '[BUILDID]', 'schema' => 'int NOT NULL'},
                   {'name' => '[LASTBUILDDATE]', 'schema' => '[datetime] NULL'},
                 ],
    'constraint' => {'[PK_CTS_BUILDINFO]' => 'PRIMARY KEY CLUSTERED ([BUILDID] ASC)'}
  },
  { 'table'   => 'MDS.CTS_PRODUCT_TERM_LINK',
    'drop'    => 1,
    'columns' => [ {'name' => '[PRODUCT_ID]', 'schema' => '[varchar](50) NOT NULL'},
                   {'name' => '[GENERIC_TERMTYPEID]', 'schema' => '[int] NOT NULL'},
                   {'name' => '[GENERIC_TERMCODE]', 'schema' => '[varchar](50) NOT NULL'},
                 ],
    'constraint' => {'[PK_CTS_PRODUCT_TERM_LINK]' => 'PRIMARY KEY CLUSTERED ([PRODUCT_ID] ASC)'}
  },
  { 'table'   => 'MDS.CTS_TEMPTABLE',
    'drop'    => 1,
    'columns' => [ {'name' => '[ID]', 'schema' => '[uniqueidentifier] NOT NULL'},
                   {'name' => '[TERMTYPEID]', 'schema' => '[int] NOT NULL'},
                   {'name' => '[TERMCODE]', 'schema' => '[varchar](255) NOT NULL'},
                 ],
    'constraint' => {'[PK_CTS_TEMPTABLE]' => 'PRIMARY KEY CLUSTERED ([ID] ASC, [TERMTYPEID] ASC, [TERMCODE] ASC)'}
  },
  { 'table'   => 'MDS.CTS_TERM',
    'drop'    => 2,
    'columns' => [ {'name' => '[TERMTYPEID]', 'schema' => '[int] NOT NULL'},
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
    'alter' => [ {'table' => 'MDS.CTS_TERM', 'change' => 'WITH CHECK ADD CONSTRAINT [FK_CTS_TERM_01] FOREIGN KEY([TERMTYPEID]) REFERENCES [MDS].[CTS_TERMTYPE] ([TERMTYPEID])'},
                 {'table' => 'MDS.CTS_TERM', 'change' => 'CHECK CONSTRAINT [FK_CTS_TERM_01]'},
               ],
  },
  { 'table'   => 'MDS.CTS_TERMDOMAIN',
    'drop'    => 3,
    'columns' => [ {'name' => '[TERMDOMAINID]', 'schema' => '[int] NOT NULL'},
                   {'name' => '[NAME]', 'schema' => '[varchar](100) NOT NULL'},
                   {'name' => '[ISACTIVE]', 'schema' => '[bit] NOT NULL'},
                 ],
    'constraint' => {'[PK_CTS_TERMDOMAIN]' => 'PRIMARY KEY CLUSTERED ([TERMDOMAINID] ASC)'}
  },
  { 'table'   => 'MDS.CTS_TERMSEARCH',
    'drop'    => 1,
    'columns' => [ {'name' => '[TERMTYPEID]', 'schema' => '[int] NOT NULL'},
                   {'name' => '[TERMCODE]', 'schema' => '[varchar](50) NOT NULL'},
                   {'name' => '[SEARCHTERMCODE]', 'schema' => '[varchar](50) NOT NULL'},
                   {'name' => '[DISPLAYDESC]', 'schema' => '[varchar](255) NOT NULL'},
                   {'name' => '[SEARCHDESC]', 'schema' => '[varchar](255) NOT NULL'},
                   {'name' => '[METAPHONE1]', 'schema' => '[varchar](255) NULL'},
                   {'name' => '[METAPHONE2]', 'schema' => '[varchar](255) NULL'},
                   {'name' => '[SEARCHTERMTYPEID]', 'schema' => '[int] NOT NULL'},
                 ],
    'constraint' => {'[PK_CTS_TERMSEARCH]' => 'PRIMARY KEY CLUSTERED ([TERMTYPEID] ASC, [TERMCODE] ASC, [SEARCHTERMCODE] ASC)'},
    'alter' => [ {'table' => 'MDS.CTS_TERMSEARCH', 'change' => 'WITH NOCHECK ADD  CONSTRAINT [FK_CTS_TERMSEARCH_01] FOREIGN KEY([TERMTYPEID], [TERMCODE]) REFERENCES [MDS].[CTS_TERM] ([TERMTYPEID], [TERMCODE])'},
                 {'table' => 'MDS.CTS_TERMSEARCH', 'change' => 'CHECK CONSTRAINT [FK_CTS_TERMSEARCH_01]'},
                 {'table' => 'MDS.CTS_TERMSEARCH', 'change' => 'WITH NOCHECK ADD  CONSTRAINT [FK_CTS_TERMSEARCH_02] FOREIGN KEY([SEARCHTERMTYPEID]) REFERENCES [MDS].[CTS_SEARCHTERMTYPE] ([SEARCHTERMTYPEID])'},
                 {'table' => 'MDS.CTS_TERMSEARCH', 'change' => 'CHECK CONSTRAINT [FK_CTS_TERMSEARCH_02]'},
               ]
  },
  { 'table'   => 'MDS.CTS_TERMSOURCE',
    'drop'    => 3,
    'columns' => [ {'name' => '[TERMSOURCEID]', 'schema' => '[int] NOT NULL'},
                   {'name' => '[NAME]', 'schema' => '[varchar](100) NOT NULL'},
                   {'name' => '[ISACTIVE]', 'schema' => '[bit] NOT NULL'},
                 ],
    'constraint' => {'[PK_CTS_TERMSOURCE]' => 'PRIMARY KEY CLUSTERED ([TERMSOURCEID] ASC)'}
  },
  { 'table'   => 'MDS.CTS_TERMTYPE',
    'drop'    => 2,
    'columns' => [ {'name' => '[TERMTYPEID]', 'schema' => '[int] NOT NULL'},
                   {'name' => '[NAME]', 'schema' => '[varchar](100) NOT NULL'},
                   {'name' => '[ISACTIVE]', 'schema' => '[bit] NOT NULL'},
                   {'name' => '[TERMSOURCEID]', 'schema' => '[int] NOT NULL'},
                   {'name' => '[TERMDOMAINID]', 'schema' => '[int] NOT NULL'},
                 ],
    'constraint' => {'[PK_CTS_TERMTYPE]' => 'PRIMARY KEY CLUSTERED ([TERMTYPEID] ASC)'},
    'alter' => [ {'table' => 'MDS.CTS_TERMTYPE', 'change'  => 'WITH NOCHECK ADD  CONSTRAINT [FK_CTS_TERMTYPE_01] FOREIGN KEY([TERMSOURCEID]) REFERENCES [MDS].[CTS_TERMSOURCE] ([TERMSOURCEID])'},
                 {'table' => 'MDS.CTS_TERMTYPE', 'change' => 'CHECK CONSTRAINT [FK_CTS_TERMTYPE_01]'},
                 {'table' => 'MDS.CTS_TERMTYPE', 'change' => 'WITH NOCHECK ADD  CONSTRAINT [FK_CTS_TERMTYPE_02] FOREIGN KEY([TERMDOMAINID]) REFERENCES [MDS].[CTS_TERMDOMAIN] ([TERMDOMAINID])'},
                 {'table' => 'MDS.CTS_TERMTYPE', 'change' => 'CHECK CONSTRAINT [FK_CTS_TERMTYPE_02]'},
               ]
  },
  { 'table'   => 'MDS.CTS_TERMUSAGE',
    'drop'    => 1,
    'columns' => [ {'name' => '[TERMTYPEID]', 'schema' => '[int] NOT NULL'},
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
    'columns' => [ {'name' => '[SEARCHTERMTYPEID]', 'schema' => '[int] NOT NULL'},
                   {'name' => '[NAME]', 'schema' => '[varchar](100) NOT NULL'},
                   {'name' => '[ISACTIVE]', 'schema' => '[bit] NOT NULL'},
                  ],
    'constraint' => {'[PK_CTS_SEARCHTERMTYPE]' => 'PRIMARY KEY CLUSTERED ([SEARCHTERMTYPEID] ASC)'}
  },
  { 'table'   => 'MDS.CTS_UPDATEHISTORY',
    'drop'    => 1,
    'columns' => [ {'name' => '[HISTORYID]', 'schema' => '[int] IDENTITY(1,1) NOT NULL'},
                   {'name' => '[APPLIEDDATE]', 'schema' => '[datetime] NOT NULL'},
                   {'name' => '[BUILDDATE]', 'schema' => '[datetime] NOT NULL'},
                 ],
    'constraint' => {'[PK_CTS_UPDATEHISTORY]' => 'PRIMARY KEY CLUSTERED ([HISTORYID] ASC)'}
  },
  { 'table'   => 'MDS.CTS_USAGETYPE',
    'drop'    => 1,
    'columns' => [ {'name' => '[USAGETYPEID]', 'schema' => '[int] NOT NULL'},
                   {'name' => '[NAME]', 'schema' => '[varchar](100) NOT NULL'},
                   {'name' => '[ISACTIVE]', 'schema' => '[bit] NOT NULL'},
                 ],
    'constraint' => {'[PK_CTS_USAGETYPE]' => 'PRIMARY KEY CLUSTERED ([USAGETYPEID] ASC)'}
  },
  { 'table'   => 'MDS.CUS_DOSE_SINGLE',
    'drop'    => 2,
    'columns' => [ {'name' => '[CUSTOM_SET_ID]', 'schema' => '[varchar](50) NOT NULL'},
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
    'columns' => [ {'name' => '[CUSTOM_SET_ID]', 'schema' => '[varchar](50) NOT NULL'},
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
  { 'table'   => 'MDS.FDB_DOSE_SINGLE',
    'drop'    => 2,
    'columns' => [ {'name' => '[DRUG_ID]', 'schema' => '[varchar](50) NOT NULL'},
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
  { 'table'   => 'MDS.FDB_DOSE_SUMMARY',
    'drop'    => 2,
    'columns' => [ {'name' => '[DRUG_ID]', 'schema' => '[varchar](50) NOT NULL'},
                   {'name' => '[SUMMARY_XML]', 'schema' => '[varchar](max) NOT NULL'},
                 ],
    'constraint' => {'[PK_FDB_DOSE_SUMMARY]' => 'PRIMARY KEY CLUSTERED ([DRUG_ID] ASC)'}
  },
  { 'table'   => 'MDS.MUL_DOSE_SINGLE',
    'drop'    => 2,
    'columns' => [ {'name' => '[DRUG_ID]', 'schema' => '[varchar](50) NOT NULL'},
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
  { 'table'   => 'MDS.MUL_DOSE_SUMMARY',
    'drop'    => 2,
    'columns' => [ {'name' => '[DRUG_ID]', 'schema' => '[varchar](50) NOT NULL'},
                   {'name' => '[SUMMARY_XML]', 'schema' => '[varchar](max) NOT NULL'},
                 ],
   'constraint' => {'[PK_MUL_DOSE_SUMMARY]' => 'PRIMARY KEY CLUSTERED ([DRUG_ID] ASC)'}
  },
);

sub update_dds_tables {
	my ( $dbr, $log_fp, $dds_sql, $table_size ) = @_;
	
	use Cwd;

	my $logit = sub {
	  print scalar(localtime()),' ', @_, "\n";
	  #die( "Failed writing to log" ) unless 
	  print $log_fp scalar(localtime()), ' - ', @_, "\n";
	};

	use constant DDS_DB          => 'dosing_decision_support';
	use constant DDS_SCHEMA      => 'MDS';
	use constant DDS_FILES_DIR   => 'dds_files\\';
	use constant DDS_UPDATE_DIR  => DDS_FILES_DIR() . 'dds_update_files\\';
	use constant DDS_CHANGE_FILE => DDS_UPDATE_DIR() . 'RecordCounts.txt';
	
	# Prepare the Dosing Decision Support database
	my $sql = 'USE dosing_decision_support';
  push @{$dds_sql}, [ $sql ];
  $dbr->do( $sql ) or return $sql."\n".$dbr->errstr;
  
  my $sql = "IF NOT EXISTS (SELECT dbid FROM master..sysdatabases WHERE name='" . DDS_DB . "')
	  BEGIN
	    CREATE DATABASE dosing_decision_support;
	  END";
  push @{$dds_sql}, [ $sql ];
  $dbr->do( $sql ) or return $sql."\n".$dbr->errstr;
  
  $sql = 'alter database dosing_decision_support set RECOVERY SIMPLE';
  push @{$dds_sql}, [ $sql ];
  $dbr->do( $sql ) or return $sql."\n".$dbr->errstr;


  $dbr->do( $sql ) or return $sql."\n".$dbr->errstr;
	$sql = "IF NOT EXISTS(SELECT 1 FROM information_schema.schemata WHERE schema_name='" . DDS_SCHEMA . "') EXEC ('CREATE SCHEMA MDS AUTHORIZATION DBO');";
  push @{$dds_sql}, [ $sql ];
  $dbr->do( $sql ) or return $sql."\n".$dbr->errstr;


	## Drop the DDS tables
	for my $drop_level ( 1 .. 3 ) {
		foreach my $dds_table (@DDS_TABLES) {
			next unless $dds_table->{'drop'} == $drop_level;
			&$logit ( "DROP $drop_level - '$dds_table->{'table'}'" );
			my $table = $dds_table->{'table'};
	  	$sql = "IF EXISTS (SELECT * from sysobjects WHERE id = object_id('$table') and OBJECTPROPERTY(id, 'IsUserTable') = 1) DROP TABLE $table";
	    push @{$dds_sql}, [ $sql ];
	    $dbr->do( $sql ) or return $sql."\n".$dbr->errstr;
		}
	}
	## Build the DDS tables
	foreach my $dds_table (@DDS_TABLES) {
	  $table_size->{DDS_DB.'.'.$dds_table->{'table'}} = 0;
	  my @col_creates = map { $_->{'name'} . ' ' . $_->{'schema'} } @{$dds_table->{'columns'}};
	  my $constraint  = $dds_table->{'constraint'};
	  my @constraints = map { "CONSTRAINT $_ $constraint->{$_}" } keys %{$constraint};
	  $sql = "CREATE TABLE $dds_table->{'table'} (" . join ( ', ',  @col_creates, @constraints ) . ')';
    push @{$dds_sql}, [ $sql ];
    $dbr->do( $sql ) or return $sql."\n".$dbr->errstr;
	}

  ## build the 'prepare' statements that can be re-used for the 'execute' statements
  my $key_sth = $dbr->prepare("SELECT b.COLUMN_NAME
         FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS a, INFORMATION_SCHEMA.CONSTRAINT_COLUMN_USAGE b
         WHERE a.TABLE_CATALOG = b.TABLE_CATALOG and a.TABLE_SCHEMA = b.TABLE_SCHEMA and a.TABLE_NAME = b.TABLE_NAME
           and a.CONSTRAINT_CATALOG = b.CONSTRAINT_CATALOG and a.CONSTRAINT_SCHEMA = b.CONSTRAINT_SCHEMA
           and a.CONSTRAINT_NAME = b.CONSTRAINT_NAME and a.CONSTRAINT_TYPE = 'PRIMARY KEY'
           and a.TABLE_NAME = ? and a.TABLE_SCHEMA = ?");

  my $col_sth = $dbr->prepare('SELECT COLUMN_NAME, ORDINAL_POSITION
         FROM information_schema.columns
         WHERE TABLE_CATALOG = ? AND TABLE_NAME = ? and TABLE_SCHEMA = ?');

  ## Gather information and load the tables
  open my $dds_changes, '<', DDS_CHANGE_FILE or return 'Cannot find dosing decision support change file '.DDS_CHANGE_FILE.'.';
  while (<$dds_changes>) {
    chomp;

    ## RecordCounts.txt is in the following format:
    ## Counter | table name | table update file | row change count
    my (undef, $table, $file, $changes) = split '\|';
    &$logit("Bulk load table '$table'");
    
    $table_size->{DDS_DB.'.'.DDS_SCHEMA.'.'.$table} = $changes;

    my $full_table_name = DDS_SCHEMA . '.' . $table;
    my $file_path = cwd() . '/dds_files/dds_build/Export/Working/ALL_DOSING/' . $file;
    my $bulk_sql = "BULK INSERT $full_table_name
                    FROM '$file_path'
                    WITH (FIELDTERMINATOR='|', KEEPNULLS)";
    $dbr->do($bulk_sql) or return $dbr->errstr;
  }
  $key_sth->finish();

  &$logit("Alter DDS tables");
  my @dds_alters;
  foreach (@DDS_TABLES) {
    if (exists $_->{'alter'}) {
      push @dds_alters, @{$_->{'alter'}};
    }
  }
  foreach my $alter (@dds_alters) {
    $sql = "ALTER TABLE $alter->{'table'} $alter->{'change'}";
    push @$dds_sql, [ $sql ];
    $dbr->do($sql) or return $dbr->errstr;
  }
  
  return '';
}

1;