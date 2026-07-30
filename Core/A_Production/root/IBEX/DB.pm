use strict;

## Package: IBEX::DB
##
## Purpose: IBEX database handling package; provides several routines for running a statement with a DBI file handle
##
## Methods: allocate
##          close
##          create
##          DESTROY
##          error
##          execute
##          execute_sp
##          finish
##          get_dbhandle
##          get_dsn
##          is_DBI
##          opendb_DBI
##          safe_sql
##          select_result_sets_sp
##          select_row
##          select_row_sp
##          select_rows
##          select_rows_sp
##          try_to_create
##          using_cached
##          _clear_err
##          _db_connected
##          _prepare_and_execute
##          _prepare_and_execute_sp
##          _safe_sql_err
##          _set_error_handler
##
## Tests: IBEX_DB.t
##        IBEX_DB_bad_sql.t
##        IBEX_DB_error.t
##        IBEX_DB_need_object.t
##        IBEX_DB_safe_sql.t
##        IBEX_DB_select_row.t
##        IBEX_DB_select_row_no_while.t
##        IBEX_DB_try_to_create.t
package IBEX::DB;
use IBEX::AUTH;##this is needed only to get $IBEX::AUTH::GLPAGE
use IBEX::Utils;
use DBI;

*wlr = \&IBEX::Utils::wlr;
*loc = \&IBEX::Utils::loc;

use constant KEY_COLLIDE        => '2601';
use constant UNIQ_CONSTR        => '2627';
use constant INVALID_SQL_PREFIX => 'IBEX::DB::safe_sql - ';
use constant PULSECHECK_DSN     => 'ibex';

our $DB;

END {#will be run on every CGI or at process shutdown under MOD_PERL
  IBEX::DB::close($DB) if $DB;
}

## Method: allocate
##
## Purpose: Convert a passed-in handle to a DBI one or open a new DBI connection
##
## Parameters: 0 (optional) - an open DBI handle or IBEX::DB object
##             1 (optional) - the DSN to connect to
##
## Returns: an IBEX::DB object
sub allocate {
  my ( $class, $optional_db, $optional_dsn ) = @_;
  die __PACKAGE__ . '->allocate() must be called as an object instance' unless $class eq __PACKAGE__;

  my $globaldb;

  if (!$optional_db) {#don't need global check if we passed in a db
    $globaldb = ($DB && _db_connected($DB)) ? $DB : undef; #is globaldb valid?

    $globaldb = undef if $globaldb
                      && $optional_dsn
                      && $optional_dsn ne PULSECHECK_DSN; #did we ask for something other than default dsn (global db can not be used if we did)
  }
  elsif (ref $optional_db eq __PACKAGE__){ #in case we are handed an instance of this class. We want to make this legal to do.
    return $optional_db;
  }

  #no inheritance, open DBI by default, this will used a cached db connection if called with no param 0
  my $db =
       $optional_db
    || $globaldb
    || __PACKAGE__->opendb_DBI( $optional_dsn );

  my $self = { db => $db };
  bless $self, $class;

  $self->_set_error_handler();

  return $self;
}

## Method: close
##
## Purpose: close a database handle
##
## Parameters: 0 (optional) - open DBI handle
##
## Returns: flag indicating if the disconnect was successful
sub close {
  my $self;
  if (ref $_[0] eq __PACKAGE__ ) {
    $self = shift;
    $self->{ 'sth' } = undef;
  }

  return if $self && $self->using_cached();#instance, if cached, never closes global DB

  my $db = $self->{ 'db' } || shift; #get db from instance, parameter 0, package global DB

  #clear global DB if no db passed or passed db IS global DB
  if ( !$db || $db eq $DB ) {
    $db = $DB;
    $DB = undef;
  }

  return $db->disconnect();
}

## Method: create
##
## Purpose: Create a new object instance, guaranteed to open new database connection
##
## Parameters: 0 (optional) - DSN
##
## Returns: allocated IBEX::DB object
##
## Note: must call as an object instance (IBEX::DB->create)
sub create {
  my ( $class, $optional_dsn ) = @_;
  die __PACKAGE__ . '->create() must be called as an object instance' unless $class eq __PACKAGE__;

  my $self = $class->allocate( __PACKAGE__->opendb_DBI( $optional_dsn ) );
  $self->{ 'do_destroy' } = 1;    #markup to auto cleanup in DESTROY
  return $self;
}

## Method: DESTROY
##
## Purpose: close the DB handle
##
## Parameters: None
##
## Returns: None
sub DESTROY {
  my $self = shift;

  #if ->create(), then cleanup here
  $self->close() if $self->{'do_destroy'};
  return;
}
## Method: drop_temp_table
##
## Purpose: Drop a temporary table in the database (table name begins with temp_)
##
## Parameters: table name
##
## Returns: 1 on success, 0 on error
sub drop_temp_table {
  my $self = shift;
  my $table = shift;

  unless ($table =~ /^temp_/) {
    return 0; # Invalid table name, MUST begin with temp_
  }

  # Table name can only contain a-zA-Z0-9 and _
  $table =~ s/[^a-zA-Z0-9_]//g;

  my $sql = "IF OBJECT_ID('$table', 'U') IS NOT NULL DROP TABLE $table";

  my $success = $self->_prepare_and_execute($self->{'db'}, $sql);

  if ($success == 0) {
    return 0; # Error, use $db->error() to get the details
  }
  return 1;

}


## Method: error
##
## Purpose: Return the last error
##
## Parameters: None
##
## Returns: An IBEX::_smart_error object, which has ->text() and ->num() as functions,
##          but returns both of them when called as a string (or blank if there is no
##          error.
sub error {
  my $self = shift;
  return IBEX::_smart_error->new(${$self->{'err_num'}}, ${$self->{'err_text'}});
}

## Method: execute
##
## Purpose: execute a single, non result-set SQL statement (INSERT, UPDATE, DELETE)
##
## Parameters: 0 - open database handle DBI
##             1 - SQL INSERT, UPDATE, DELETE, or DDL
##
##             As OO method:
##             0 - SQL INSERT, UPDATE, DELETE, or DDL
##             1+ - Values to be used in DBI when using a statement with placeholders
##
## Returns: return true if success
sub execute {
  my $self = {};
  if (ref $_[0] eq __PACKAGE__) {
    $self = shift;
    $self->_clear_err();
  }

  #get db from instance, parameter 0, package global $DB
  my $db = $self->{ 'db' }
        || shift
        || $DB;

  return unless ref $db;
  my $sql = safe_sql(shift);


  return _prepare_and_execute($self, $db, $sql, 0, @_);
}

## Method: execute_sp
##
## Purpose: execute a stored procedure
##
## Parameters: 0 - the stored procedure to execute
##             1 - a hash ref or array ref of the parameters for the procedure
##
## Returns: return true if successful
sub execute_sp {
  my $self = shift;

  return $self->_prepare_and_execute_sp(@_, 1);
}

## Method: finish
##
## Purpose: Indicate that no more data will be fetched from an IBEX::DB object's
##          statement handle, finishing and undef'ing the current statement
##          handle.
##
## Parameters: None
##
## Returns: Return value from calling 'finish' on the object's statement
##          handle, if the statement handle is defined. Otherwise '1'.
sub finish {
  my $self = shift;

  my $ret = 1;
  if ($self->{'sth'}) {
    $ret = $self->{'sth'}->finish;
    undef $self->{'sth'};
  }

  return $ret;
}

## Method: get_dbhandle
##
## Purpose: Get the database handle for the object
##
## Parameters: None
##
## Returns: The underlying database handle
sub get_dbhandle {
  my $self = shift;
  return $self->{'db'};
}

## Method: get_dsn
##
## Purpose: Gets the PulseCheck dsn
##
## Parameters: None
##
## Returns: The dsn for PulseCheck
sub get_dsn {
  return PULSECHECK_DSN;
}

## Method: is_DBI
##
## Purpose: determine if an object handle is a DBI handle or not
##
## Parameters: 0 - database handle
##
## Returns: true if handle is DBI (which all IBEX::DB should be, as of 8/24/09)
sub is_DBI {
  return index( ref $_[0], 'DBI' ) > -1;
}

## Method: opendb_DBI
##
## Purpose: return a fresh DBI database handle connected to ibex DSN
##
## Parameters: 0 (optional) - DSN to connect to
##
## Returns: DBI handle
sub opendb_DBI {
  my $instance;
  if ( ref $_[0] eq __PACKAGE__ ) {
    shift;
  }
  elsif ( $_[0] eq __PACKAGE__ ) { #if called from allocate()
    $instance = 1;
    shift;
  }

  my $db;
  my $dsn = $_[0] || get_dsn();
  for ( 1 .. 30 ) {#retry/timeout connect
    $db = DBI->connect( 'dbi:ODBC:' . $dsn,
                        undef, undef, { PrintError => 0 } );
    last if $db;
    sleep( 1 );
  }

  IBEX::Utils::wlr( 'D' )
    if !$db
      and $ENV{ 'REQUEST_METHOD' }
      and $IBEX::AUTH::GLPAGE ne 'ibex00';

  if ( $db ) {
    $db->{ 'ChopBlanks' }  = 1;
    $db->{ 'AutoCommit' }  = 1;
    $db->{ 'PrintError' }  = 0;
    $db->{ 'LongReadLen' } = 65536;

    $DB = $db if !$instance && $dsn eq get_dsn(); #store package global for global access, unless being called as an instance and if default DSN
  }
  return $db;
}

## Method: safe_sql
##
## Purpose: try to avoid unsafe SQL statements and SQL injection attacks
##
## Parameters: 0 - SQL statement
##
## Returns: unmodified SQL statement or dies upon invalid SQL found
sub safe_sql {
  shift if ref $_[0] eq __PACKAGE__;
  my $sql = $_[0];

  #look for Microsoft supplied stored procs stored procedures
  #we have two tables that start with xp_ in multum... skip those
  if ($sql =~ /\bxp_(.+)\b|\bsp_(?:.+)\b/io) {
    my $trap = $1;
    if ($trap !~ /^clinical_text/io) {
      _safe_sql_err( 'Suspect Stored Proc', $_[0] );
    }
  }

  $sql =~ s/"[^"]*"|'[^']*'//go;  #strip characters to aid in further matching

  #unsafe keywords
  if ($sql =~ /\b(?:exec|drop\stable|drop\sdatabase|alter|dbcc)\b/io) {
    _safe_sql_err( 'Unsafe keywords', $sql, $_[0] );
  }

  #double keywords
  if ($sql =~ /\b(?:select|delete|insert|update)\b.+\b(?:delete|insert|update)\b/io){
    _safe_sql_err( 'Double keywords', $sql, $_[0] );
  }

  #prohibited characters
  if ($sql =~ /--/o) {
    _safe_sql_err( 'Prohibited characters', $sql, $_[0] );
  }

  return $_[0];
}

## Method: select_row
##
## Purpose: lookup a single row from the database (SELECT statement) and return results as hash reference
##
## Parameters: 0 - SQL statement
##             1+ - Values to be used in DBI when using a statement with placeholders
##
##             Non-OO:
##             0 - open DBI handle
##             1 - SQL statement
##             2+ - Values to be used in DBI when using a statement with placeholders
##
## Returns: A hash reference with the results
##
## Note: This is guaranteed to return a hashref even if the select statement fails or returns no rows.
##       In the instance of a bad or failed SQL, you should be able to check ->error() AFTER the fetch
##        AND still get the error of the original prepare.
sub select_row {
  my $self = {};
  if (ref $_[0] eq __PACKAGE__) {
    $self = shift;
    $self->_clear_err();
  }

  #get db from instance, parameter 0, package global $DB
  my $db = $self->{'db'}
        || shift
        || $DB;

  return unless ref $db;

  my $sql = safe_sql(shift);
  my ($res, $flds);

  if(_prepare_and_execute($self, $db, $sql, 1, @_)) {
    $res = $self->{ 'sth' }->fetchrow_hashref;
    $flds = $self->{ 'sth' }->{ NAME } if wantarray;
    finish($self);
  }

  $res  ||= {};
  $flds ||= [];

  return wantarray ? ($res, @{$flds}) : $res;
}

## Method: select_row_sp
##
## Purpose: lookup a single row from the database via a stored procedure and return results as hash reference
##
## Parameters: 0 - stored procedure name
##             1 - a hash ref or array ref of the parameters for the procedure
##
## Returns: A hash reference with the results
##
## Note: This is guaranteed to return a hashref even if the select statement fails or returns no rows.
##       In the instance of a bad or failed SQL, you should be able to check ->error() AFTER the fetch
##        AND still get the error of the original prepare.
sub select_row_sp {
  my $self = shift;
  my $proc_name = shift;
  my $proc_params = shift;

  $self->_clear_err();

  my ($res, $flds);
  if ($self->_prepare_and_execute_sp($proc_name, $proc_params)) {
    $res = $self->{'sth'}->fetchrow_hashref;
    $flds = $self->{'sth'}->{ NAME } if wantarray;
    $self->finish();
  }

  $res  ||= {};
  $flds ||= [];

  return wantarray ? ($res, @{$flds}) : $res;
}

## Method: select_result_sets_sp
##
## Purpose: Run a stored procedure that will return multiple result sets
##
## Parameters: 0 - stored procedure name
##             1 - a hash ref or array ref of the parameters for the procedure
##
## Returns: An array ref of hash references with the results
##
## Note: This should not be run in a while statement like some other functions.
##       It will return
sub select_result_sets_sp {
  my $self = shift;
  my $proc_name = shift;
  my $proc_params = shift;

  $self->_clear_err();
  my @table_results;
  my $table_cnt = 0;
  if ($self->_prepare_and_execute_sp($proc_name, $proc_params)) {
    do {
      while (my $res = $self->{'sth'}->fetchrow_hashref()) {
        if (scalar(@table_results) == $table_cnt) {
          push @table_results, [];
        }
        push @{$table_results[$table_cnt]}, $res;
      }
      $table_cnt++;
    } while ($self->{'sth'}->{'odbc_more_results'});

    $self->finish();
  }

  return \@table_results;
}

## Method: select_rows
##
## Purpose: lookup multiple rows from the given SQL statement
##
## Parameters: 0 - SQL statement
##             1+ - Values to be used in DBI when using a statement with placeholders
##
## Returns:a hashref of the fetched row or undef when all rows have been fetched
##
## Note: You do NOT have to fetch ALL rows from a SQL, but if you don't, be
##        sure to call $object->finish().
##
##       This routines assumes if the SQL statment changes in the middle of a fetch,
##        then it should start a new prepare, execute, fetch sequence.
##
##       It is appropriate to use in a while statment like: while(my $res = $db->select_rows($sql)){ }
##
##       In the instance of a bad or failed SQL, you should be able to check ->error()
##        AFTER the fetch AND still get the error of the original prepare.
sub select_rows {
  my $self = shift;
  my $sql  = shift;

  ## If we don't have a handle or the sql statement is different,
  ## we should make a new statement handle
  unless ($self->{'sth'} && $self->{'sql'} eq $sql) {
    $self->_clear_err();
    $self->{'sql'} = $sql;
    return unless $self->_prepare_and_execute($self->{'db'}, safe_sql($sql), 1, @_);
  }

  my $res = $self->{'sth'}->fetchrow_hashref;
  unless ($res) {
    $self->finish();
    $self->{'sql'} = undef;
  }

  return $res;
}

## Method: select_rows_sp
##
## Purpose: lookup multiple rows from the given stored procedure
##
## Parameters: 0 - stored procedure name
##             1 - a hash ref or array ref of the parameters for the procedure
##
## Returns:a hashref of the fetched row or undef when all rows have been fetched
##
## Note: You do NOT have to fetch ALL rows from SQL, but if you don't, be
##        sure to call $object->finish().
##
##       This routines assumes if the stored procedure name changes in the middle of a fetch,
##        then it should start a new prepare, execute, fetch sequence.
##
##       It is appropriate to use in a while statment like: while(my $res = $db->select_rows_sp($sp_name, $sp_params)){ }
##
##       In the instance of a bad or failed SQL, you should be able to check ->error()
##        AFTER the fetch AND still get the error of the original prepare.
sub select_rows_sp {
  my $self = shift;
  my $proc_name = shift;
  my $proc_params = shift;

  ## If we don't have a handle or the sql statement is different,
  ## we should make a new statement handle
  unless ($self->{'sth'} && $self->{'sp_name'} eq $proc_name) {
    $self->_clear_err();
    $self->{'sp_name'} = $proc_name;
    return unless $self->_prepare_and_execute_sp($proc_name, $proc_params);
  }

  my $res = $self->{'sth'}->fetchrow_hashref;
  unless ($res) {
    $self->finish();
    $self->{'sp_name'} = undef;
  }

  return $res;
}


## Method: try_to_create
##
## Purpose: Create a new object instance
##
## Parameters: 0 (optional) - DSN name
##
## Returns: new object instance, guaranteed to open new database connection AND return undef if the database can not be opened
##
## Note: NORMALLY YOU DO NOT WANT TO BE USING THIS METHOD, use create() instead
##
##       We had an instance in lib06 where we were trying to open a database DSN called 'mtech'.
##       If opening failed, different logic was triggered. The normal create() would not allow
##       that becuase it would IBEX::Utils::wlr() on the caller. This code was in a sensitive
##       place that could cause all medrec updates to fail IF the mtech DSN was not properly setup.
##       That would be bad, thus this new constructor.
sub try_to_create {
  my ( $class, $optional_dsn ) = @_;
  if ( $class ne __PACKAGE__ ) {
    die __PACKAGE__ . '->create() must be called as an object instance';
  }

  my $new_db;
  {
    local $ENV{ 'REQUEST_METHOD' } = undef; #trick opendb_DBI into not calling IBEX::Utils::wlr(), but don't hurt anything permanently
    local $IBEX::AUTH::GLPAGE = 'ibex00';
    $new_db = __PACKAGE__->opendb_DBI( $optional_dsn );
  }

  #If the database open fails, the resulting caller will be slow because of the 30 second retry
  # built into the opendb_DBI and the underlying library
  #unlike the normal constructor, you need to check the return value of this one
  return unless $new_db;

  my $self = $class->allocate( $new_db );
  $self->{ 'do_destroy' } = 1;    #markup to auto cleanup in DESTROY
  return $self;
}

## Method: using_cached
##
## Purpose: check if using a cached DB handle
##
## Parameters: None
##
## Returns: return true or false if the created connection is using the cached
##          connection of the package (which allocate() CAN do)
sub using_cached {
  my $self = shift;
  return ref $DB && $self->{ 'db' } eq $DB;
}

## Method: _check_return
##
## Purpose: check the return of an executed statement,
##          and set values if there was an error
##
## Parameters: 0 - the return value from the statement
##
## Returns: 0 on error, the statement's return value otherwise
sub _check_return {
  my $self = shift;
  my $return = shift;

  unless ($return) {
    my $db = $self->{'db'} || $DB;
    my $err = $db->errstr();
    $self->{'sql'} = undef;
    $self->finish();
    $db->{'odbc_err_handler'}->(undef, $err, 1);
    return 0;
  }

  return $return;
}

## Method: _clear_err
##
## Purpose: clear the object's eror
##
## Parameters: None
##
## Returns: None
sub _clear_err {
  my $self = shift;
  ${$self->{'err_num'}}  = 0;
  ${$self->{'err_text'}} = '';
  return;
}

## Method: _db_connected
##
## Purpose: Check to see if the DB is connected
##
## Parameters: 0 - a DBI handle
##
## Returns: value of ping()
sub _db_connected {
  my $db = shift;
  return $db ? $db->ping() : undef;
}

## Method: _prepare_and_execute
##
## Purpose: Prepare a statement and execute it with optional provided
##          parameters.  Errors encountered during this execution are passed
##          to the DB object's error handler.
##
## Parameters: 0  - Optional IBEX::DB object
##             1  - a DBI handle
##             2  - SQL statement
##             3  - Select flag - Set if doing a select statement
##             4+ - Optional bind parameters
##
## Returns: 0 for failure, 1 for success
sub _prepare_and_execute {
  my ($self, $db, $sql, $select_flag, @params) = @_;

  my $ret;
  if (@params || $select_flag) {
    $self->{'sth'} = $db->prepare($sql);

    $ret = $self->{'sth'}->execute(@params) if $self->{'sth'};
  }
  else {
    $ret = $db->do($sql);
  }

  return _check_return($self, $ret);
}

## Method: _prepare_and_execute_sp
##
## Purpose: execute a stored procedure
##
## Parameters: 0 - the stored procedure to execute
##             1 - a hash ref or array ref of the parameters for the procedure
##             2 - a boolean indicating there won't be results expected
##
## Returns: return true if successful
sub _prepare_and_execute_sp {
  my $self = shift;
  my $proc_name = shift;
  my $proc_params = shift;
  my $execute_only = shift;

  my $db = $self->{'db'} || $DB;

  my ($param_holders, @params);
  if (ref $proc_params eq ref {}) {
    $param_holders = join ', ', map { '@' . $_ . '=?'} keys %{$proc_params};
    @params = values %{$proc_params};
  }
  elsif (ref $proc_params eq ref []) {
    @params = @{$proc_params};
    if (@params && ref $params[0] eq ref {}) {
      my (@ordered_param_names, @ordered_param_vals);

      foreach my $param (@params) {
        push @ordered_param_names, '@' . $param->{'name'} . '=?';
        push @ordered_param_vals, $param->{'value'};
      }
      $param_holders = join ', ', @ordered_param_names;

      my $sql = "exec $proc_name $param_holders";
      $self->{'sth'} = $db->prepare($sql);

      my $ret;
      if ($self->{'sth'}) {
        my $param_pos = 1;
        foreach my $param (@params) {
          $self->{'sth'}->bind_param($param_pos, $param->{'value'}, $param->{'type'});
          $param_pos++;
        }
        $ret = $self->{'sth'}->execute() if $self->{'sth'};
      }

      return $self->_check_return($ret);
    }
    else {
      $param_holders = join ', ', ('?') x scalar @params;
    }
  }

  my $sql = "exec $proc_name $param_holders";

  return $self->_prepare_and_execute($db, $sql, !$execute_only, @params);
}


## Method: _safe_sql_err
##
## Purpose: Die when an unsafe sql statement is attempted
##
## Parameters: 0 - error message
##             1 - attempted (modified) SQL
##             2 - original (unmodified) SQL
##
## Returns:
#report unsafe SQL error
sub _safe_sql_err {
  my ( $message, $tried_sql, $orig_sql ) = @_;
  if ( $orig_sql ) { $orig_sql = " (passed SQL: $orig_sql)" }

  #If there is a left over single quote... then likely the original SQL had a unmatched single quote syntax error...
  #thereby screwing up my regular expression checking.
  #Report that finding. Techinically this would be more of a dtfl problem than a fatal problem.
  #But, I don't want to fire a dtfl from here.
  if ( $tried_sql =~ /\'/ ) {
    $message .= ' (There seems to be a mismatched single quote. There is likely a syntax error in the original SQL statement.)';
  }
  die INVALID_SQL_PREFIX . $message . ': ' . $tried_sql . $orig_sql;#yes, we are dieing so the fatal.log will have the error stored
}

## Method: _set_error_handler
##
## Purpose: odbc error handler to get the database specific errors from DBI
##
## Parameters: None
##
## Returns: None
##
## Note: this handler USUALLY gets called twice for every error. Once with a specific message, once with a generic message
our ($err_text, $err_num);
sub _set_error_handler {
  my $self = shift;

  ##If we aren't using the global database handle, we want to scope
  ## new variables for tracking the errors so that the global's errors
  ## aren't replaced
  my ($local_err_text, $local_err_num, $use_local);

  if (defined $DB && $self->{'db'} ne $DB) {
    $self->{'err_text'} = \$local_err_text;
    $self->{'err_num'}  = \$local_err_num;
    $use_local = 1;
  }
  else {
    $self->{'err_text'} = \$err_text;
    $self->{'err_num'}  = \$err_num;
  }

  $self->{'db'}->{'odbc_err_handler'} = sub {
    my ($state, $msg, $native) = @_;

    #This handler will get called with the specific ODBC error and the generic ODBC error,
    #we only care about the specific SQL error not the generic 'statement could nto be prepared' error
    if ($msg !~ /could not be prepared/io && $msg !~ /The statement has been terminated/ && $msg !~ /changed database context/i) {
      if ($use_local) {
        $local_err_text = $msg;
        $local_err_num = $native;
      }
      else {
        $err_text = $msg;
        $err_num = $native;
      }
    }
    return 1;
  };
  return;
}

## Package: IBEX::_smart_error
##
## Purpose: Error object for use by IBEX::DB
##
## Methods: new
##          num
##          text
##
## Tests:
package IBEX::_smart_error;

#overload stringification to automatically dereference the code reference... all other operations do what they normally do
use overload
  '""'     => sub {
                    my $self = shift;
                    return $self->{'num'} ? $self->{'num'} . ' ' . $self->{'text'} : '';
                  },
  fallback => 1;

## Method: new
##
## Purpose: create a new IBEX::_smart_error object
##
## Parameters: 0 - error number
##             1 - error text
##
## Returns: a new IBEX::_smart_error object
sub new {
  my ($class, $num, $text) = @_;

  my $self = {};
  bless $self, $class;

  $self->{'num'}  = $num;
  $self->{'text'} = $text;

  return $self;
}

## Method: num
##
## Purpose: Get the error number
##
## Parameters: None
##
## Returns: The number of the DB error
sub num {
  my $self = shift;
  return $self->{'num'};
}

## Method: text
##
## Purpose: Get the text of the DB error
##
## Parameters: None
##
## Returns: The text of the DB number
sub text {
  my $self = shift;
  return $self->{'text'};
}

1;
