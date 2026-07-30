## RXNorm DB Setup
##
use strict;

use Archive::Zip qw( :ERROR_CODES );
use Cwd;
use DBI;
use DDB::utils;

sub rxnorm_install {
  my $rxn_db = shift;
  my $rxn_location = shift;
  my $rxn_no_download = shift;
  
  my $current_date = substr( formatted_time(), 0, 8 );
  logit ( "current_date  = '$current_date'" );
  
  my $sth = $rxn_db->prepare( "
    IF (OBJECT_ID('[rxnorm].[dbo].[database_info]', 'U') IS NULL)
    BEGIN
      CREATE TABLE [rxnorm].[dbo].[database_info](
        [revision_date] [varchar](20)
      )
    END;"
  );
  sql_execute( $sth ) || my_die( "Failure creating 'rxnorm..database_info'" );
  
  
  my $sth = $rxn_db->prepare( 'SELECT revision_date FROM rxnorm..database_info' ) || my_die( "Failure accessing 'database_info'" );
  $sth->execute() || my_die( "Failure reading 'database_info'" );
  my $res = $sth->fetchrow_hashref();
  my $revision_date = $res ? $res->{'revision_date'} : '00000000';
  logit ( "revision_date = '$revision_date'" );
  if ( substr( $current_date, 0, 6 ) eq substr( $revision_date, 0, 6 ) ) {
    logit ( 'RXNorm database is current' ); 
    return;
  }

  chdir 'NIH_curl';
  system ( 'dir' );
  
  unless ( $rxn_no_download ) {
    for ( 'prescribe', 'rrf', 'scripts' ) {
      system( 'rd /S /Q ' . $_ )  if -e $_;
    }

    system( "curl-uts-download.bat" );

    my $zipfile = 'RxNorm_full_current.zip';
    logit ( "Un-zip '$zipfile'" );
    
    my_die( "Cannot open FDB zip archive " . $zipfile ) unless -e $zipfile;
    my $ZIP = Archive::Zip->new( $zipfile ) || my_die ( "Failure to open zip file '$zipfile'" );
    $| = 1;  # non-buffered output
    foreach my $full_name ( $ZIP->memberNames() ) {
      logit ( "file = '$full_name'" );
      if ($ZIP->extractMemberWithoutPaths( $full_name, $full_name ) ne AZ_OK) {
        my_die( "Failed to extract '$full_name' from  '$zipfile '" );
      }
    }
  }

  my @rrf_info = (
    [ 'rrf/', 'RXNCONSO', 'RXNDOC', 'RXNREL', 'RXNSAB', 'RXNSAT', 'RXNSTY', 'RXNATOMARCHIVE', 'RXNCUICHANGES', 'RXNCUI' ],
    [ 'prescribe/rrf/', 'RXNCONSO', 'RXNREL', 'RXNSAT' ],
  );
  
  # make sure all files are available before processing.
  my $error;
  for my $sql_folder ( 'scripts/mysql/', 'prescribe/scripts/mysql/' ) {
    for my $sql_file ( 'Table_scripts_mysql_rxn.sql', 'Indexes_mysql_rxn.sql' ) {
      unless ( -e $sql_folder.$sql_file ) {
        logit ( $sql_folder . $sql_file . ' not found' );
        $error = 1;
      }
    }
  }
  for ( @rrf_info ) {
    my ( $folder, @files ) = @{$_};
  
    my %filehash;
    for my $file ( @files ) {
      $filehash{$file} = 1;
      unless ( -e $folder.$file.'.RRF' ) {
        logit ( $folder.$file . '.RRF not found' );
        $error = 1;
      }
    }
    opendir my $dh, $folder;
    for ( readdir( $dh ) ) {
      next if substr ( $_, 0, 1 ) = '.';
      next if $filehash{$_};
      logit ( $folder . $_ . ' unexpected file' );
      $error = 1;
    }
  }

  my_die(  'Cannot continue' ) if $error;
  
  logit ( 'All required update files found' );
  
  # process the Sql statements to create the tables.
  for my $sql_folder ( 'scripts/mysql/', 'prescribe/scripts/mysql/' ) {
    for my $sql_file ( 'Table_scripts_mysql_rxn.sql' ) { #, 'Indexes_mysql_rxn.sql' ) {
      my $key;
      open my $fp, '<', $sql_folder.$sql_file or die "OPEN of '$sql_folder.$sql_file' failed";
      my $sql_cmd;
      while ( <$fp> ) {
        $sql_cmd .= $_;
        if ( $_ =~ /;$/ ) {
           logit ( '----- execute Sql -----', $sql_cmd, '-----------------------' );
           
          if ( $sql_cmd =~ /DROP\s+TABLE IF EXISTS\s+(\w*)/ ) {
            $sql_cmd = "IF EXISTS (SELECT * from sysobjects WHERE id = object_id('$1') and OBJECTPROPERTY(id, 'IsUserTable') = 1) DROP TABLE $1";
          }
        
          my $sth;
          unless ( $sth = $rxn_db->prepare( $sql_cmd ) ) {
            my_die( "Failed to prepare the Sql command:\n- '$sql_cmd'\n- $DBI::errstr" );
          }
          $sth->execute();
          if ( $sth->err ) {
            my_die( "Failed to execute the Sql command:\n- $sql_cmd\n* " . $sth->errstr);
            return $sth->err;
          }

          $sql_cmd = '';
        }
      }
      close $fp;
    }
  }
  
  # bcp all the data into the tables.
  for ( @rrf_info ) {
    my ( $folder, @tables ) = @{$_};
    
    for my $table ( @tables ) {
      ## Modify data with new line
      logit ( "Prepare '$folder$table.bcp' for processing" );
      open my $fi, '<', $folder.$table.'.RRF' or my_die ( "failed to open $folder$table.'.RRF'\n - $!" );
      open my $fo, '>', $folder.$table.'.bcp' || my_die ( "failed to open $folder$table.'.bcp'\n - $!" );
      while ( <$fi> ) {
        my $in = $_;
        $in =~ s/\x0d//g;
        $in =~ s/\x0a//g;
        $in .= "\x0a";
        print $fo $in;
      }
      close $fo;
      close $fi;
      
      my $bcp_hostparm = '-S"'.$rxn_location.'"';
      logit ( "execute: bcp rxnorm..$table in $folder$table.bcp -c -t^| -T $bcp_hostparm" );
      system "bcp rxnorm..$table in $folder$table.bcp -c -t^| -T $bcp_hostparm";
      while ( <$fo> ) {
        my_die ( $_ ) if $_ =~ /error\:/i;
      }
      close $fo;
      unlink $folder.$table.'.bcp';
    }
  }
  
  unlink 'RxNorm_full_current.zip' if -e 'RxNorm_full_current.zip';
  chdir '..';
  
  $sth = sql_prepare( $rxn_db, 'UPDATE rxnorm..database_info SET revision_date=?' );
  sql_execute( $sth, $current_date ) || my_die( "Failure updating 'revision_date'" );
}

1;
