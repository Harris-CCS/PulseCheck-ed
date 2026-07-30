use strict;
##===============================================================================
## Package: IBEX::Results::ProcessResultsFiles
##
## Purpose:  Processes all the results files and adds any new data to the
##           results storage table. It also will notify specific users of any
##           failures during processing. This program can also be run as a
##           scheduled task.
##
## Methods: get_config_file
##          get_config_object
##          get_posted_results
##          get_log_files
##          get_results_name_type
##          load_results_to_db
##          log_file_content
##          move_db_results
##          queue
##          remove_posted_results_from_db
##          remove_results_from_db
##          update_column_results
##          update_results
##          _check_account_number
##          _db_connect
##          _db_execute
##          _db_select_row
##          _db_select_rows
##          _exit_script
##          _get_db
##          _get_hl7_entry_names
##          _get_patient_info
##          _get_results_directory
##          _get_results_file
##          _get_root
##          _load_results
##          _log_directory
##          _log_notify
##          _need_to_process_file
##          _send_mail
##          _set_variables
##          _start_logging
##
## Tests: IBEX_Results_ProcessResultsFiles.t
##===============================================================================
package IBEX::Results::ProcessResultsFiles;

use IBEX::DB;

use constant {

  # Regular expressions that match results file names
  NEW_RESULT_FILE_FORMAT => qr/^\d+\-.+/,
  OLD_RESULT_FILE_FORMAT => qr/^\d+.+/,

  LOG_FILE_SUFFIX => 'process_results_files',

  # Name of database where results are stored
  # TODO: This may change in the future, possibly based on a site setting. Which
  #       means it will have to be a variable that is determined at load time
  RESULTS_DB => 'ibex',
  RESULTS_ARCHIVE_DB => 'ibex_archive',

  # Name of database table where results are stored
  RESULTS_TABLE => 'ord_results',

  # Name of database table where results are stored
  RESULTS_POSTED_TABLE => 'ord_results_post',

  # SQL for retrieving schema information
  SCHEMA_SQL => 'SELECT COLUMN_NAME, CHARACTER_MAXIMUM_LENGTH
                 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = ?',

  # Columns in RESULTS_TABLE that should not change size
  SKIP_COLUMNS => {
    'ibex'      => 1,
    'line_feed' => 1,
    'line_num'  => 1,
    'segment'   => 1,
    'site'      => 1,
  },
};

our ( $root, $results_dir, $log_file, $db, %configs, %sites ) = ();

##===============================================================================
##
##  Method: get_config_file
##
##  Input: 1 - site id
##
##  Return: The location of the configresults.xml file.
##
##  Description: Gets the location of configresults.xml.
##
##===============================================================================
sub get_config_file {
  my $site = shift;

  _set_variables();

  my $config = $root . $IBEX::DIR . 'inc' . $IBEX::DIR . $site . $IBEX::DIR . 'configresults.xml';
  if ( !-e $config ) {
    $config = $root . $IBEX::DIR . 'inc' . $IBEX::DIR . '1' . $IBEX::DIR . 'configresults.xml';
  }

  return $config;
}

##===============================================================================
##
##  Method: get_config_object
##
##  Input: 1 - site id
##
##  Return: The IBEX::Results::Config object.
##
##  Description: Gets an IBEX::Results::Config object to use.
##
##===============================================================================
sub get_config_object {
  my $site = shift;

  require IBEX::Results::Config;
  return IBEX::Results::Config->new( { config_file => get_config_file($site) } );
}

##===============================================================================
##
##  Method: get_posted_results
##
##  Input: 1 - ibex number
##         2 - site id
##
##  Return: Hash reference where the keys are the line numbers of the results
##          that have been posted to the chart and the value is the order number.
##
##  Description: Gets the line numbers for the results that have been posted to
##               the chart and the value is the order number.
##
##===============================================================================
sub get_posted_results {
  my ( $ibex, $site ) = @_;

  _set_variables();

  my %posted_results;
  my $sql = 'SELECT line_num, order_number FROM ' . RESULTS_POSTED_TABLE . ' WHERE ibex = ? AND site = ?';
  while ( my $res = $db->select_rows( $sql, $ibex, $site ) ) {
    $posted_results{ $res->{'line_num'} } = $res->{'order_number'};
  }

  return \%posted_results;
}

##===============================================================================
##
##  Method: get_log_files
##
##  Input: 1 - optional root location
##
##  Return: A reference to a list of hash references with text and file keys
##          where text points to a formatted name to use for a link to the file,
##          and file is the name of the log file
##
##  Description: Get the log files available for the processor
##
##===============================================================================
sub get_log_files {
  $root = shift || _get_root();

  require IBEX::Time;
  my $log_dir = _log_directory();

  my @files;
  opendir( my $dir, $log_dir );
  my @log_files = sort { (stat "$log_dir\\$a")[9] <=> (stat "$log_dir\\$b")[9] } grep { /^\d+_${\LOG_FILE_SUFFIX()}\.txt$/ } readdir $dir;
  foreach(@log_files) {
    /^(\d+)_/;
    push(@files, {'text' => IBEX::Time::date2str($1, 1), 'file' => $_});
  }
  close $dir;

  return \@files;
}

##===============================================================================
##
##  Method: get_results_name_type
##
##  Input: N/A
##
##  Return: A reference to a hash of column names and their sizes
##
##  Description: Retrieves the field names and types from the RESULTS_TABLE table.
##
##===============================================================================
sub get_results_name_type {
  my $database = shift;
  $database ||= RESULTS_DB;

  _set_variables();
  my %lengths;
  _db_execute("USE $database");
  my $results = _db_select_rows(SCHEMA_SQL, RESULTS_TABLE);
  foreach my $res (@{$results}) {
    ## skip columns that data is not gotten from the configresults.xml file
    next if exists SKIP_COLUMNS->{$res->{'COLUMN_NAME'}};

    $lengths{ $res->{'COLUMN_NAME'} } = $res->{'CHARACTER_MAXIMUM_LENGTH'};
  }

  return \%lengths;
}

##===============================================================================
##
##  Method: load_results_to_db
##
##  Input: If no inputs are given all results files will be processed.
##         1 - ibex number
##         2 - account number
##         3 - table name (hst or pat)
##         4 - site id
##
##  Return: 1 if successful
##          0 if unsuccessful
##
##  Description: If given no input all results files will be processed. When
##               given all the options only that particular results files
##               will be processed. All or no inputs are allowed.
##
##===============================================================================
sub load_results_to_db {
  my $patient = {};

  if (@_ == 4) {
    @{$patient}{'ibex','acct_num','table','site'} = @_;
  } elsif (@_ != 0) {  ## invalid arguments
    return 0;
  }

  _set_variables();

  ## open a log file
  my $log_file_modify_date = _start_logging();

  ## Store all active sites in a hash, with the value being the flag for
  ## whether the site is using database results
  unless(%sites) {
    my $results = _db_select_rows('SELECT site, SUBSTRING(opts, 22, 1) AS DR FROM org WHERE status = ?', 'A' );
    foreach my $res (@{$results}) {
      $sites{$res->{'site'}} = ($res->{'DR'} eq 'Y');
    }
  }

  my @results_files;
  if ( %{$patient} ) {
    @results_files = _get_results_file(@{$patient}{'acct_num','site'});
  } else {
    ## get the list of results files
    opendir( my $dir, $results_dir );
    @results_files =
      sort { (stat "$results_dir\\$b")[9] <=> (stat "$results_dir\\$a")[9] } grep { /\.txt$/ && -f "$results_dir\\$_" } readdir $dir;
    close $dir;
  }

  _log_notify("No results files found to process.") unless @results_files;

  my( $total_results, $inserted_results, $total_patients, $db_error );
  foreach my $result_file (@results_files) {
    ## extract the site and account number from the results file name
    unless ( $patient->{'ibex'} ) {
      ## if the results file hasn't been modified since the last run of the script then skip it
      if ( $log_file_modify_date && (stat "$results_dir\\$result_file")[9] < $log_file_modify_date ) {
        last;
      }

      $patient = _get_patient_info($result_file);
    }
    
    ## skip file if 'Database Results' set to 'N'
    unless ( $sites{$patient->{'site'}} ) {
      $patient = {};
      next;
    }

    if ( $patient->{'ibex'} =~ /\S/ ) {
      _log_notify("Processing result file $result_file.");
    } else {
      _log_notify("The results file $result_file cannot be associated with a patient. Results file may be invalid.");
      next;
    }

    ## process file if file has changed
    my $line_number = _need_to_process_file( "$results_dir\\$result_file", $patient);
    if ( $line_number =~ /\S/ ) {
      ## add the queue file so the rules engine nows to process the results
      ## rules for archived patients
      if ( $patient->{'table'} eq 'hst' ) {
        open my $queue_file, '>', $root . $IBEX::DIR . 'link' . $IBEX::DIR . 'rul' . $IBEX::DIR . $patient->{'ibex'};
        close $queue_file;
      }

      # If the configuration information for this site has not yet been created,
      # or if it has been created and it has recently been modified or the script
      # just started... Set up configuration information.
      if (
           !exists $configs{ $patient->{'site'} } ||
           ( exists $configs{ $patient->{'site'} } &&
             ( stat $configs{ $patient->{'site'} }->{'file'} )[9] > $log_file_modify_date )
        ) {

        my $site = $patient->{'site'};
        my( %hl7_entry_field_position, %hl7_entry_field_subfield );

        if ( !exists $configs{$site}->{'file'} ||
             !exists $configs{$site}->{'object'} ||
             ref $configs{$site}->{'object'} ne 'IBEX::Results::Config' ||
             $configs{$site}->{'file'} !~ /configresults\.xml$/ ) {
          $configs{$site}->{'file'} = get_config_file($site);
          $configs{$site}->{'object'} = get_config_object( $site );
        }

        my @hl7_entries = _get_hl7_entry_names( $configs{$site}->{'file'}, $site );

        ## return 0 if the _get_hl7_entry_names failed
        _exit_script() if !$hl7_entries[0];
        $configs{$site}->{'hl7_entries'} = \@hl7_entries;

        ## check and see if the RESULTS_TABLE table needs to be updated then update it
        ## identify what each segment of the results line contain
        foreach my $segment_name (@hl7_entries) {
          my $name_underscore = $segment_name;
          $name_underscore =~ s/\W+/_/g;

          my $segment = $configs{$site}->{'object'}->get_hl7_entry( $segment_name, 'segment' );
          my $field   = $configs{$site}->{'object'}->get_hl7_entry( $segment_name, 'field' );

          $hl7_entry_field_position{$segment}->{$name_underscore} = $field;
          $hl7_entry_field_subfield{$segment}->{$name_underscore}->{$field} =
            $configs{$site}->{'object'}->get_hl7_entry( $segment_name, 'subfield' ) || 0;
        }

        $configs{$site}->{'hl7_entry_field_position'} = \%hl7_entry_field_position;
        $configs{$site}->{'hl7_entry_field_subfield'} = \%hl7_entry_field_subfield;

        my $update_results_params = {
                                            'hl7_entries'          => $configs{$site}->{'hl7_entries'},
                                            'site'                 => $site,
                                            'patient'              => $patient,
                                            'config_results_obj'   => $configs{$site}->{'object'},
        };

        ## return 0 if the table could not be updated
        _exit_script() unless update_results($update_results_params);
      }

      my($tmp_inserted_results, $tmp_total_results, $db_error_flag) = _load_results({
        'results_file' => "$results_dir\\$result_file",
        'patient'      => $patient,
        'line_num'     => $line_number,
        'hl7_position' => $configs{$patient->{'site'}}->{'hl7_entry_field_position'},
        'hl7_subfield' => $configs{$patient->{'site'}}->{'hl7_entry_field_subfield'},
      });

      # turn db error to true if db flag returns true 
      $db_error = 1 if $db_error_flag;

      ## keep a tally of the number of patients updated and the amount of results looked at
      $inserted_results += $tmp_inserted_results;
      $total_results    += $tmp_total_results;
      $total_patients++;
    }
    else {
      _log_notify("No data to process for account number $patient->{'acct_num'} on site $patient->{'site'}.");
    }

    # Reset this after each results file is checked
    $patient = {};
  }

  if ($total_patients) {
    _log_notify("$inserted_results out of $total_results were added for a total of $total_patients patients.");
  }

  _log_notify( "Completed\n" );

  close $log_file if $log_file;

  return ( $db_error ? 0 : 1);
}

##===============================================================================
##
##  Method: log_file_content
##
##  Input:  1 - individual log file name to load
##          2 - optional root location
##
##  Return: A reference to an array of content, where each element is a line
##          from the provided results file. Assuming of course that the log file
##          exists.
##
##  Description: Get the content of an individual log file
##
##===============================================================================
sub log_file_content {
  my $log_file = shift;
  $root = shift || _get_root();

  my $log_dir = _log_directory();
  my $log_file_name = $log_dir . $log_file;

  my @log_content;
  if (-e $log_file_name) {
    open my $l, '<', $log_file_name;
    @log_content = <$l>;
    close $l;
  }

  return \@log_content;
}

##===============================================================================
##
##  Method: move_db_results
##
##  Input: 1 - old account number
##         2 - new account number
##         3 - site id
##         4 - ibex number
##
##  Return: The result of the SQL statement that should delete the results
##
##  Description: Given a patient's account number information, site id, and ibex
##               number, this routine will move results from one account number
##               to the other.
##
##===============================================================================
sub move_db_results {
  my( $old_acct_num, $new_acct_num, $site, $ibex ) = @_;

  _set_variables();
  _db_execute( 'UPDATE ' . RESULTS_DB . '..' . RESULTS_TABLE . ' SET account_number=?, ibex=? WHERE account_number=? AND site=?',
               $new_acct_num, $ibex, $old_acct_num, $site );

  return;
}

##===============================================================================
##
##  Method: queue
##
##  Input: 1 - account number
##         2 - site id
##
##  Return: N/A
##
##  Description: Given a patient's account number and site, this routine
##               will queue a patient's results file for processing by this
##               module
##
##===============================================================================
sub queue {
  my( $acct_num, $site ) = @_;

  _set_variables();

  my $file = _get_results_file($acct_num, $site);
  if ($file) {
    my $t = time();
      utime($t, $t, "$results_dir\\$file");
  }

  return;
}

##===============================================================================
##
##  Method: remove_posted_results_from_db
##
##  Input: 1 - upper limit ibex number or if line number provided ibex number
##         2 - site id
##         3 - line number (Optional). Can be a reference to an array of line
##             numbers if you want to delete multiple lines at once.
##
##  Return: The result of the SQL statement that should delete the posted results
##
##  Description: Given a patient's ibex number and site this routine will remove
##               the posted results for that patient from the database and if a
##               line number is passed then just the line number for that patient
##               will be removed from the database.
##
##===============================================================================
sub remove_posted_results_from_db {
  my( $ibex, $site, $line_num ) = @_;

  _set_variables();

  my $delete = 'DELETE FROM ' . RESULTS_DB . '..' . RESULTS_POSTED_TABLE . ' WHERE site = ? AND ibex < ?';

  my $return;
  if ( $line_num ) {
    my @line_numbers = (ref $line_num eq ref []) ? @{$line_num} : ($line_num);
    $delete = 'DELETE FROM ' . RESULTS_DB . '..' . RESULTS_POSTED_TABLE . ' WHERE site = ? AND ibex = ? AND line_num IN (' . join(',', (('?') x @line_numbers)) . ')';
    $return = _db_execute($delete, $site, $ibex, @line_numbers);
  }
  else {
    $return = _db_execute($delete, $site, $ibex);
  }

  return $return;
}

##===============================================================================
##
##  Method: remove_results_from_db
##
##  Input: 1 - upper limit ibex number to be deleted or ibex number if single
##             flag passed
##         2 - site id
##         3 - account number
##         4 - single flag 1 = indicates that a single ibex number is being deleted
##
##  Return: The result of the SQL statement that should delete the results
##
##  Description: Given a patient's account number and site, this routine
##               will remove any results for that patient from the database
##
##===============================================================================
sub remove_results_from_db {
  my( $ibex, $site, $acct_num, $single ) = @_;

  _set_variables();

  my $delete = 'DELETE FROM ' . RESULTS_DB . '..' . RESULTS_TABLE . ' WHERE site = ? AND ibex < ?';

  if ( $single ) {
    $delete = 'DELETE FROM ' . RESULTS_DB . '..' . RESULTS_TABLE . ' WHERE site = ? AND ibex = ? AND account_number = ?';

    return _db_execute($delete, $site, $ibex, $acct_num);
  }

  return _db_execute($delete, $site, $ibex);
}

##===============================================================================
##
##  Method: update_column_results
##
##  Input: 1 - column name
##         2 - length of value to be placed in column
##         3 - patient   - hash ref of patient information
##            - site     - site id
##            - acct_num - account number
##            - ibex     - ibex number
##            - table    - database table
##         4 - archive
##             1 to indicate working with ibex_archive database
##
##  Return: 1 - successful
##          0 - unsuccessful
##
##  Description: Updates the column size for the results table either in ibex or
##               ibex_archive database.
##
##===============================================================================
sub update_column_results {
  my ( $column, $length, $patient, $archive ) = @_;

  my $database = RESULTS_DB;
  $database = RESULTS_ARCHIVE_DB if $archive;

  my $successful = 1;
  require DBI;


  # TODO: We create and close the DB handle every time a column must be changed.
  # Can we make it better?
  my $dbh = DBI->connect( 'dbi:ODBC:' . RESULTS_DB );

  if ( $dbh->err ) {
    if ( $archive ) {
      _log_notify( "Cannot connect to $database database: " . $dbh->errstr );
    } else {
      _log_notify( "Cannot connect to $database database: " . $dbh->errstr, 1, $patient );
    }
    $successful = 0;
  }

  $dbh->do( "USE $database" ) unless $database eq RESULTS_DB;
  $dbh->do( "ALTER TABLE $database.." . RESULTS_TABLE . " ALTER COLUMN $column VARCHAR($length) NULL" );
  if ( $dbh->err ) {
    if ( $archive ) {
      _log_notify( "Cannot execute column size modification statement: " . $dbh->errstr );
    } else {
      _log_notify( "Cannot execute column size modification statement: " . $dbh->errstr, 1, $patient );
    }
    $successful = 0;
  }
  $dbh->disconnect();

  return $successful;
}

##===============================================================================
##
##  Method: update_results
##
##  Input: Hash reference with the following keys:
##          hl7_entries        - array reference to the list of names
##                               in the configresults.xml
##          config_results_obj - IBEX::Results::Config object
##          site               - site id
##          patient            - hash ref of patient information
##                               site     - site id
##                               acct_num - account number
##                               ibex     - ibex number
##                               table    - database table
##          archive            - 1 to indicate working with ibex_archive database
##          config_file        - complete pathe to configresults.xml (cleanup script)
##
##  Return: 1 - successful
##          0 - unsuccessful
##
##  Description: Adds the new column as a varchar with the size and name taken
##               from the configresults.xml.
##
##===============================================================================
sub update_results {
  my($arguments) = @_;

  _set_variables();

  if ( !exists $arguments->{'config_results_obj'} ||
       ref $arguments->{'config_results_obj'} ne 'IBEX::Results::Config' ) {
    $arguments->{'config_results_obj'} = get_config_object( $arguments->{'site'} );
  }

  my $database = RESULTS_DB;
  if ( exists $arguments->{'archive'} && $arguments->{'archive'} ) {
    $database = RESULTS_ARCHIVE_DB;
    @{ $arguments->{'hl7_entries'} } = _get_hl7_entry_names( $arguments->{'config_file'}, $arguments->{'site'} );
  }

  ## get the table column sizes
  my $results_details = get_results_name_type($database);
  foreach my $name ( @{ $arguments->{'hl7_entries'} } ) {
    next if $name eq 'account number';

    my $name_underscore = $name;
    $name_underscore =~ s/\W+/_/g;

    if ( !exists $results_details->{$name_underscore} ) {
      _log_notify("Adding $name_underscore column to the $database.." . RESULTS_TABLE . " table.");

      ## add column
      require DBI;
      my $dbh = DBI->connect("dbi:ODBC:" . RESULTS_DB);
      if ($dbh->errstr) {
        if ( exists $arguments->{'archive'} && $arguments->{'archive'} ) {
          _log_notify( "Cannot connect to $database database: " );
        }
        else {
          _log_notify( "Cannot connect to $database database: " . $dbh->errstr, 1, $arguments->{'patient'} );
        }

        return _exit_script();
      }

      # TODO: We create and close the DB handle every time a new column is
      # necessary. Move this out of the loop
      $dbh->do( "USE $database" ) unless $database eq RESULTS_DB;
      $dbh->do( "ALTER TABLE $database.." . RESULTS_TABLE . " ADD $name_underscore VARCHAR(" .
                $arguments->{'config_results_obj'}->get_hl7_entry( $name, 'max_size' ) . ') NULL' );

      if ($dbh->errstr) {
        if ( exists $arguments->{'archive'} && $arguments->{'archive'} ) {
          _log_notify( "Cannot execute add column to table statement: " );
        }
        else {
          _log_notify( "Cannot execute add column to table statement: " . $dbh->errstr, 1, $arguments->{'patient'} );
        }

        return _exit_script();
      }

      $dbh->disconnect();
    }
  }

  return 1;
}

##===============================================================================
##
##  Method: _check_account_number
##
##  Input: 1 - account number
##         2 - site id
##
##  Return: ibex number and the table it was found in
##          undef if invalid
##
##  Description: Takes an account number and checks to see if it is valid by
##               checking to see if it can be associated with a patient in the system.
##               If it is valid it returns the ibex number and the table it was
##               was found in else it returns undef
##
##===============================================================================
sub _check_account_number {
  my( $acct_num, $site ) = @_;

  ## get patient's ibex number
  foreach my $table ('pat', 'hst') {
    my $sql = "SELECT $table.ibex FROM $table WHERE $table.acctnum = ? AND $table.site = ?";
    my $ibex = _db_select_row($sql, $acct_num, $site)->{'ibex'};
    if ($ibex) {
      return ($ibex, $table);
    }
  }
}

##===============================================================================
##
##  Method: _db_connect
##
##  Input: Optional IBEX::_smart_error object
##
##  Return: 1 if the error indicates that the db connection was lost and the
##          routine is able to re-establish it. 0 otherwise.
##
##  Description: Attempts to re-establish a database connection when it is lost
##
##===============================================================================
sub _db_connect {
  my $err = shift;

  if ($err && $err->text =~ /link failure/i) {
    $db->close();
    $db = undef;
    while(!$db) {
      $db = IBEX::DB->allocate();
    }
    return 1;
  }

  return 0;
}

##===============================================================================
##
##  Method: _db_execute
##
##  Input: 1 - SQL statement to execute
##         2 - Optional placeholder values for the SQL statement
##
##  Return: IBEX::_smart_error object returned from IBEX::DB::execute
##
##  Description: Executes a SQL statement
##
##===============================================================================
sub _db_execute {
  my ($sql, @params) = @_;

  $db->execute($sql, @params);
  my $err = $db->error();
  _db_execute($sql, @params) if _db_connect($err);

  return $err;
}

##===============================================================================
##
##  Method: _db_select_row
##
##  Input: 1 - SQL statement to execute
##         2 - Optional placeholder values for the SQL statement
##
##  Return: A hash reference returned from IBEX::DB::select_row
##
##  Description: Selects a single row from a database table
##
##===============================================================================
sub _db_select_row {
  my ($sql, @params) = @_;

  my $res = $db->select_row($sql, @params);
  my $err = $db->error();
  _db_select_row($sql, @params) if _db_connect($err);

  return $res;
}

##===============================================================================
##
##  Method: _db_select_rows
##
##  Input: 1 - SQL statement to execute
##         2 - Optional placeholder values for the SQL statement
##
##  Return: A reference to a list of results returned from IBEX::DB::select_rows
##
##  Description: Selects multiple rows from a database table
##
##===============================================================================
sub _db_select_rows {
  my ($sql, @params) = @_;

  my @results;
  while(my $res = $db->select_rows($sql, @params)) {
    my $err = $db->error();
    if ($err) {
      $db->finish();
      _db_select_rows($sql, @params);
    } else {
      push(@results, $res);
    }
  }

  return \@results;
}

##===============================================================================
##
##  Method: _exit_script
##
##  Input: N/A
##
##  Return: N/A
##
##  Description: Adds 'Terminated with Errors'
##               to the log file then returns a 0.
##
##===============================================================================
sub _exit_script {
  _log_notify("Terminated with Errors\n");
  close $log_file;

  return 0;
}

##===============================================================================
##
##  Method: _get_db
##
##  Input: N/A
##
##  Return: The IBEX::DB object used by this package.
##
##  Description: Gets an IBEX::DB object for this package to use, allocating one
##               if necessary.
##
##===============================================================================
sub _get_db {
  unless ($db && ref $db eq 'IBEX::DB') {
    $db = IBEX::DB->allocate();
  }

  return $db;
}

##===============================================================================
##
##  Method: _get_hl7_entry_names
##
##  Input: 1 - full path to configresults.xm file
##         2 - site id
##
##  Return: An array containing the name attribute value.
##
##  Description: Parses the configresults.xml file and returns an array of the
##               name attribute.
##
##===============================================================================
sub _get_hl7_entry_names {
  my( $config_results, $site ) = @_;

  my @hl7_entries;
  if ( -e $config_results ) {
    require XML::Simple;

    my $xml;
    if ( !eval { $xml = XML::Simple::XMLin( $config_results, KeyAttr => { HL7_entry => 'name' } ); 1; } ) {
      _log_notify( "configresults.xml file could not be parsed: $@", 1, {'site' => $site});

      return _exit_script();
    }

    my %name_list;
    foreach my $HL7_entry ( ( @{ $xml->{'default'} }, @{ $xml->{'site'} } ) ) {
      foreach my $key ( keys %{ $HL7_entry->{'HL7_entry'} } ) {
        $name_list{$key}++;
      }
    }

    @hl7_entries = keys %name_list;
  }
  else {
    _log_notify( 'configresults.xml file does not exist. Unable to update the ' . RESULTS_TABLE . ' table.', 1, {'site' => $site});

    return _exit_script();
  }

  return @hl7_entries;
}

##===============================================================================
##
##  Method: _get_patient_info
##
##  Input: 1 - name of results file
##
##  Return: A hash reference containing the patient's site, ibex number, account
##          number, and database table.
##
##  Description: Takes a results file name and finds site and account number in
##               it, then finds the ibex number for the patient associated with
##               the account number on the site, and the database table the
##               patient is stored in.
##
##===============================================================================
sub _get_patient_info {
  my $result_file = shift;

  my ($site, $account_number, $ibex, $table);

  $result_file =~ s/\.txt$//;

  if ( $result_file =~ NEW_RESULT_FILE_FORMAT ) {
    ( $site, $account_number ) = split(/\-/, $result_file);
    ( $ibex, $table ) = _check_account_number( $account_number, $site );
  }
  elsif ( $result_file =~ OLD_RESULT_FILE_FORMAT ) {
    foreach my $position ( 1 .. 3 ) {
      ($site, $account_number) = unpack("A${position}A*", $result_file);
      next unless exists $sites{$site};
      ( $ibex, $table ) = _check_account_number( $account_number, $site );
      last if $ibex;
    }
  }

  return {
    'site'     => $site,
    'acct_num' => $account_number,
    'ibex'     => $ibex,
    'table'    => $table,
  };
}

##===============================================================================
##
##  Method: _get_results_directory
##
##  Input: N/A
##
##  Return: Scalar for results directory
##
##  Description: Retrieves the results directory location, looking it up first if
##               it is not already known.
##
##===============================================================================
sub _get_results_directory {
  unless($results_dir) {
    $results_dir = _get_root() . $IBEX::DIR . 'link' . $IBEX::DIR . 'ord';
  }

  return $results_dir;
}

##===============================================================================
##
##  Method: _get_results_file
##
##  Input: 1 - account number
##         2 - site id
##
##  Return: Scalar for result file name, if found. Undef otherwise.
##
##  Description: Given a patient's account number and site, this routine
##               will return the name of the existing results file for the
##               patient.
##
##===============================================================================
sub _get_results_file {
  my( $acct_num, $site ) = @_;

  foreach my $file ($site . '-' . $acct_num . '.txt', $site . $acct_num . '.txt') {
    return $file if -e "$results_dir\\$file";
  }

  return;
}

##===============================================================================
##
##  Method: _get_root
##
##  Input: N/A
##
##  Return: Scalar for root directory
##
##  Description: Retrieves the root directory location, looking it up first if
##               it is not already known.
##
##===============================================================================
sub _get_root {
  unless ($root) {
    $root = _get_db()->select_row('SELECT root FROM org WHERE site = ?', 1)->{'root'};
  }
  return $root;
}

##===============================================================================
##
##  Method: _load_results
##
##  Input: 1 - hash reference containing the following key - value pairs
##          results_file - complete path/name to results file
##          patient      - hash ref of patient information
##            - site     - site id
##            - acct_num - account number
##            - ibex     - ibex number
##            - table    - database table
##          line_num     - line number of the last processed line
##          hl7_position - hash reference where the keys are the segment names
##                         and field names and the values are the position in
##                         the results file line.
##          hl7_subfield - hash reference where the keys are the segment names
##                         and field names and the values are the subfield
##
##  Return: N/A
##
##  Description: Parses the results files and determines what data needs to be
##               loaded into the results table and loads the data.
##
##===============================================================================
sub _load_results {
  my $arguments = shift;

  my( $lines_inserted, $total_attempted_inserts, $db_error_flag );
  if ( open my $rslt_file, '<', $arguments->{'results_file'} ) {
    my @content = <$rslt_file>;
    close $rslt_file;

    my $results_details = get_results_name_type();

    ## get column names for the RESULTS_TABLE table
    my %results_col_names;
    foreach my $segment ( keys %{ $arguments->{'hl7_position'} } ) {
      foreach my $name ( keys %{ $arguments->{'hl7_position'}->{$segment} } ) {
        $results_col_names{$name} = '';
      }
    }

    my @column_names = keys %results_col_names;

    my $line_count;
    my $field_delimiter = '|';
    my $subfield_delimiter = '^';
    my $line_feed = '~';
    my $order_number;

    foreach my $line (@content) {
      chomp $line;
      $line_count++;

      ## find the MSH lines to determine field delimiter, subfield delimiter, and line feed
      if ( $line =~ /^MSH/ ) {
        $field_delimiter    = substr $line, 3, 1;
        $subfield_delimiter = substr $line, 4, 1;
        $line_feed          = substr $line, 5, 1;
      }

      ## not at the new data get next line
      next unless $line_count > $arguments->{'line_num'};

      _log_notify("Processing line number $line_count in $arguments->{'results_file'}");

      $lines_inserted++;
      $total_attempted_inserts++;

      my @line_content = split /\Q$field_delimiter/, $line;

      foreach my $name ( @column_names ) {
        $results_col_names{$name} = '';

        if ( exists $arguments->{'hl7_position'}->{ $line_content[0] }->{$name} ) {
          my @value = split /\Q$subfield_delimiter/, $line_content[ $arguments->{'hl7_position'}->{ $line_content[0] }->{$name} ];

          $results_col_names{$name} =
            $value[ $arguments->{'hl7_subfield'}->{ $line_content[0] }->{$name}
            ->{ $arguments->{'hl7_position'}->{ $line_content[0] }->{$name} } ];
        }
      }

      ## if line begins with OBR then the order number needs to be saved for results_file
      if ( $line =~ /^OBR/ ){
        $order_number = $results_col_names{'order_number'};
      }
      elsif ( $line =~ /^OBX/ ) {
        $results_col_names{'order_number'} = $order_number;
      }

      my @column_values;
      my $altered_size = 1;
      foreach my $element (@column_names) {
        my $value = $results_col_names{$element};

        my $length_value = length $value;
        if ( exists $results_details->{$element} && $results_details->{$element} < $length_value ) {
          _log_notify(
                  "Updating column size of $element column from $results_details->{$element}" .
                  " to $length_value"
          );

          ## update size of column
          $altered_size = update_column_results($element, $length_value, $arguments->{'patient'});
          last unless $altered_size;

          $results_details = get_results_name_type();
        }

        if ( $element eq 'account_number' ) {
          push @column_values, $arguments->{'patient'}->{'acct_num'};
        }
        else {
          push @column_values, $value;
        }
      }

      next unless $altered_size;

      my $insert =
        'INSERT INTO ' . RESULTS_DB . '..' . RESULTS_TABLE .  ' ( ibex, line_num, line_feed, segment, site, ' .
        ( join ', ', @column_names ) . ' ) ' . 'VALUES ( ?, ?, ?, ?, ?, ' .
        ( join ', ', ( ('?') x @column_values ) ) . ' )';
      my $db_error = _db_execute($insert, $arguments->{'patient'}->{'ibex'}, $line_count,
        $line_feed, $line_content[0], $arguments->{'patient'}->{'site'}, @column_values
      );
      if ($db_error) {
        unless ($db_error->num() eq IBEX::DB::KEY_COLLIDE()) {
          # Only notify if $db_error is NOT key collide.
          $db_error_flag = 1;
          $lines_inserted--;
          _log_notify('Insert into ' . RESULTS_TABLE . " failed: $db_error");
        }
      }
    }

    _log_notify("For patient $arguments->{'patient'}->{'ibex'}: $lines_inserted out of $total_attempted_inserts inserted.");

    ## Notify users and set database flag if there were any failures in inserting any results
    if ( $lines_inserted < $total_attempted_inserts ) {
      _log_notify(
        "Notifying users for patient with ibex number $arguments->{'patient'}->{'ibex'} and account number $arguments->{'patient'}->{'acct_num'}.", 2, $arguments->{'patient'}
      );
    }
  }
  else {
    _log_notify("$arguments->{'results_file'} file could not be opened to be loaded into the database.");
  }

  return ( $lines_inserted, $total_attempted_inserts, $db_error_flag );
}

##===============================================================================
##
##  Method: _log_directory
##
##  Input: N/A
##
##  Return: The path to the location of processor log files. Assumes $root has
##          already been set.
##
##  Description: Retrieves the filesystem location of the processor log files.
##
##===============================================================================
sub _log_directory {
  $root = _get_root() unless $root;
  return $root . $IBEX::DIR . 'link' . $IBEX::DIR;
}

##===============================================================================
##
##  Method: _log_notify
##
##  Input: 1 - error message
##         2 - account number used in notify message which determines whether
##             anyone needs to be notified
##         3 - hash ref of patient information
##               - site     - site id
##               - acct_num - account number
##               - ibex     - ibex number
##               - table    - database table
##
##  Return: N/A
##
##  Description: Prints the error message to the log including the timestamp
##               and notifies the appropriate people of the error.
##
##===============================================================================
sub _log_notify {
  my( $message, $notify, $patient ) = @_;

  require IBEX::Time;

  my( $sec, $min, $hour, $day, $month, $year ) = (localtime)[ 0, 1, 2, 3, 4, 5 ];
  my $timestamp = sprintf '[ %02d:%02d:%02d %02d %s %04d ] ', $hour, $min, $sec, $day, IBEX::Time::full_months($month),
    $year + 1900;

  _start_logging() unless $log_file;
  print $log_file $timestamp, $message, "\n";

  if ($notify) {
    my $mail_content =
      "The results file on Account number: $notify failed to import into the database as expected." .
      ' Access to the results will still be viewable to end users but some investigation should be' .
      ' done to determine why the interface is not configured as expected.';

    ## if notifying users for anything other than a failure of insert
    if ( $notify == 1 ) {
      $mail_content = "The results file processing tool failed: $message";
    }

    my $notify_list = _db_select_row( 'SELECT * FROM pmt_notice_cfg WHERE site = ?', $patient->{'site'} );
    _send_mail( $notify_list, $mail_content );

    if ( $notify > 1 ) {
      _db_execute( "UPDATE $patient->{'table'} SET db_results_failure = ? WHERE ibex = ? AND site = ?", 'Y', @{$patient}{'ibex','site'});
    }
  }

  return;
}

##===============================================================================
##
##  Method: _need_to_process_file
##
##  Input: 1 - complete path/name to results file
##         2 - reference to a hash of patient information
##
##  Return: the last line that was processed
##          undef if results file has no data to process
##
##  Description: Checks to see if the results file passed in has any new data
##               that needs to be added to the database, RESULTS_TABLE table.
##
##===============================================================================
sub _need_to_process_file {
  my( $results, $patient ) = @_;

  if ( open my $rslt_file, '<', $results ) {
    my @content = <$rslt_file>;
    close $rslt_file;

    my $file_line_count = scalar @content;
    my $last_line_processed = _db_select_row(
      'SELECT MAX(line_num) AS max_line FROM ' . RESULTS_DB . '..' . RESULTS_TABLE .
      ' WHERE account_number = ? AND site = ?',
       @{$patient}{'acct_num','site'})->{'max_line'};
    $last_line_processed ||= 0;
    if ( $file_line_count > $last_line_processed ) {
      return $last_line_processed;
    }
  }
  else {
    _log_notify("$results file could not be opened to be checked if processing was needed.");
  }

  return;
}

##===============================================================================
##
##  Method: _send_mail
##
##  Input: 1 - hash reference to the pmt_notice_cfg table record for the site
##             the patient is from
##         2 - message to be sent in the email
##
##  Return: N/A
##
##  Description: Sends email or pulse mail to the users in the list of recipients
##               in the process monitoring tool. If notification could not be
##               sent
##
##===============================================================================
sub _send_mail {
  my( $recipients, $message ) = @_;

  my $site = $recipients->{'site'};

  # Site was not found in read from pmt_notice_cfg, which means nobody is configured
  # to receive PMT messages
  if (!$site) {
    _log_notify("Users cannot be notified, because no recipients have been configured through the PMT");
    return;
  }

  my $site_info_href = _db_select_row('SELECT mailroot, smtpserver, smtpport, gotmail FROM org WHERE site = ?', $site);

  if ( $site_info_href->{'smtpserver'} !~ /\S/ && $site_info_href->{'gotmail'} eq 'N' ) {
    _log_notify("$site is not setup to send external emails or ED PulseCheck mail.");
    return;
  }

  my $subject = 'ED PulseCheck: Results File Processing Script has Errors';

  if ( $site_info_href->{'gotmail'} eq 'N' ) {
    _log_notify("$site is not setup to send ED PulseCheck mail.");
  }
  else {
    require IBEX::Mail::Internal;

    my $internal_mail = IBEX::Mail::Internal->new(
                                                   {
                                                     db       => $db,
                                                     site     => $site,
                                                     mailroot => $site_info_href->{'mailroot'}
                                                   }
    );

    if ($internal_mail) {
      my %send_info = (
                        from    => 0,
                        subject => $subject,
                        message => $message,
      );

      foreach my $to ( split /\|/, $recipients->{'pulsecheck_mail_receiver'} ) {
        $send_info{'to'} = $to;

        unless ( $internal_mail->send_message( \%send_info ) ) {
          _log_notify( "Error sending PulseMail to $send_info{'to'}: " . $internal_mail->geterrors() );
        }
      }
    }
  }

  if ( $site_info_href->{'smtpserver'} =~ /\S/ ) {
    require IBEX::Mail::External;

    my $external_mail = IBEX::Mail::External->new(
                                                   {
                                                     db         => $db,
                                                     site       => $site,
                                                     smtpserver => $site_info_href->{'smtpserver'},
                                                     smtpport   => $site_info_href->{'smtpport'}
                                                   }
    );

    if ($external_mail) {
      foreach my $email ( split /;\s*/, $recipients->{'email_receiver'} ) {
        unless (
                 $external_mail->send_message(
                                               {
                                                 'to'      => $email,
                                                 'from'    => 'ED PulseCheck',
                                                 'subject' => $subject,
                                                 'message' => $message
                                               }
                 )
          ) {
          _log_notify( "Error sending email to $email: " . $external_mail->geterrors() );
        }
      }
    }
  }
  else {
    _log_notify("$site is not setup to send external emails.");
  }


  return;
}

##===============================================================================
##
##  Method: _set_variables
##
##  Input: N/A
##
##  Return: N/A
##
##  Description: Sets variables required by some of the routines in this module
##
##===============================================================================
sub _set_variables {
  $db = _get_db();
  $root = _get_root();
  $results_dir = _get_results_directory();

  return;
}

##===============================================================================
##
##  Method: _start_logging
##
##  Input: N/A
##
##  Return: The date of the last modification to the log file
##
##  Description: Creates the log file and opens it for printing
##
##===============================================================================
sub _start_logging {
  ## create timestamp
  my( $sec, $min, $hour, $day, $month, $year ) = (localtime)[ 0, 1, 2, 3, 4, 5 ];
  my $timestamp = sprintf '%04d%02d%02d_', $year + 1900, $month + 1, $day;

  my $log_file_name        = _log_directory() . $timestamp . LOG_FILE_SUFFIX . '.txt';
  my $log_file_modify_date = (stat $log_file_name)[9];
  open $log_file, '>>', $log_file_name;
  {
    my $ofh = select $log_file;
    $| = 1;
    select $ofh;
  }

  _log_notify("Started");

  return $log_file_modify_date;
}

1;
