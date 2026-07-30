## DB Abstraction Layer
##
## This is an abstraction class to be mainly used by TouchPoint. 
## The objective is to provide a central focus point where
## DB SQL statements are processed. 
##
## PUBLIC Methods
##
## DESTROY()         - Sets current singleton to empty hash ref
## Error()           - used for retrieving error status of sql execution "1 = fail", "(0|undef) = success"
## exec_sql()        - used for executing SQL commands
## new()             - constructor method creates singleton object
## quote()           - used for escaping values in sql statement
## execute()         - used to execute sql statement with place holders
## select_row()      - used to select a single table row returned as hash reference
## select_rows()     - used to select multiple table rows will be returned as an array ref each index is a hash ref
## set_trace()       - used for setting trace object attribute
## test_connection() - used for checking communication between server and DB server
##
## PRIVATE Methods
##
## _allocate()             - creates new DB handle connection
## _execute_sql()          - used to execute sql statement for IBEX::DB object and check for errors 
## _get_dbh()              - returns current active DB handle for SQL execution
## _get_dsn()              - returns DSN for connection i.e. ibex, touchpoint ...
## _check_db_handle()      - method for checking Critical DB errors 
## _init()                 - initializes key/values referenced by object
## _reset_db_error()       - resets attribute error keys to defaults
## _reset_db_handle()      - destroys current DB connection and creates a new connection
## _set_dsn()              - sets DSN for connection i.e. ibex, touchpoint ...
## _set_db_error()         - sets attribute error keys to error values
## _set_transaction_mode() - sets the transaction state for DB handle i.e. BEGIN, ROLLBACK or COMMIT
##
## class TPED::DB
##
##
package TPED::DB;

## Define singleton scoped in class namespace
## this prevents more than one instance being created
##
my $singleton;

use strict;
use IBEX::DB;
use Data::Dumper;

## Constants
##

## Used for return values from method calls
##
sub NO         { 0 };
sub YES        { 1 };
sub FAIL       { 0 };
sub SUCCESS    { 1 };

## Database names
##
sub IBEX       { 'ibex' };
sub MTECH      { 'mtech' };
sub RXNORM     { 'rxnorm' };
sub TOUCHPOINT { 'touchpoint' };

## constants for execute and selection
##
sub EXECUTE_SQL_STATEMENT { 'execute' };
sub SELECT_ROW  { 'select_row' };
sub SELECT_ROWS { 'select_rows' };

## Used as a threshold for attempting re-connections
##
sub CONNECTION_RETRY_LIMIT { 10 };

## new()
## 	creates new TPED::DB instance
##
## parameters 
## 	1. class
## 	2. dsn - optional, defaults to ibex
## 
## returns undef on failure
##
sub new {
	my $class = shift;

	unless ( ref $singleton eq 'TPED::DB' ) {
		$singleton  = {};
		bless( $singleton, $class );
	}

	return $singleton->_init();
}

## _init()
## 	Configures attribute key values for object
##
## Parameters - 2
## 	1. object
## 	2. dsn - optional
##
sub _init {
	my $self = shift;

	$self->{'trace'} = undef;

	$self->_set_dsn(IBEX);
	$self->_reset_db_error();
	$self->_close_handles();

	## Assign object dsn attribute with DB
	## handle IBEX odbc entries
	##
	for my $dsn ( IBEX, TOUCHPOINT ) {
		unless (
			exists $self->{$dsn}            &&
			ref $self->{$dsn} eq 'IBEX::DB' ) {
				eval { $self->{$dsn} = TPED::DB->_allocate($dsn);};

				if ($@) {
					die "_allocate() Failed to create IBEX::DB Handle for ODBC $dsn - $@";
				} elsif ( ref $self->{$dsn}->{'db'} ne 'DBI::db' ) {
					die "_allocate() Failed to create IBEX::DB DBI::db class for ODBC $dsn ";
				}
		}
	}

	## Cannot be sure if these odbc entries are setup at a client site
	## so we create a IBEX instance and change the DB with a "USE" statement
	##
	for my $dsn ( RXNORM, MTECH ) {
          my $error_message;
		unless (
			exists $self->{$dsn} &&
			ref $self->{$dsn} eq 'IBEX::DB' ) {
				$self->{$dsn} = TPED::DB->_allocate();
				eval {
				  unless ( $self->{ $dsn }->execute( "USE $dsn" ) ) {
                                    $error_message = uc( $dsn ) . ' Database not installed';
                                    die;
                                  };
				};

				if ( $@ ) {
					print STDERR __PACKAGE__. " - Info - $error_message\r\n";
					delete $self->{$dsn};
				}
		}
	}

	return $self;
}

## _allocate()
##	Creates the IBEX::DB instace
## 	ibex DSN is default
## 
## Parameters 
## 	1 - DSN example: 'ibex'
## 
## Usage:
##	my $dbh = TPED::DB->_allocate(IBEX);
## 
## returns database handle
## 
sub _allocate {
	my $class = shift;
	my $dsn   = shift;

	my $dbh;
	eval {
		my $dbi = IBEX::DB->opendb_DBI($dsn);
		if ( ref $dbi eq 'DBI::db' ) {
			$dbh = IBEX::DB->allocate( $dbi );
		};
	};

	if ( $@ || ref $dbh ne 'IBEX::DB' ) {
		die "_allocate() Failed to create IBEX::DB Handle - $@" if ($@);	
	}
	
	return $dbh;
}

## exec_sql()
## 	Main method of execution currently 
## 	used by TouchPoint modules
##
## Parameters
## 	1 - SQL Statement
## 	2 - Alternate DSN
##
## Usage:
##	my $results = $object->exec_sql("select * from table","test_database");
##
## Return
## 	An array list of hash references will be returned 
## 	where each hash ref is the row from a SQL select or
## 	a empty array list is returned.
##
sub exec_sql {
	my $self = shift;
	my $sql  = shift;
	my $dsn  = shift || IBEX;

	my $counter  =  0;
	my $results  = [];
	my $err_code =  1;
	my $err_mesg = '';

	## check to see if this handle was placed 
	## in transaction mode with previous call
	##
	unless ( $self->_get_transaction_mode() ) {
		unless ( $dsn =~ /\S/ && $dsn eq $self->_get_dsn() ) {
			$self->_set_dsn($dsn);
		}
	}

	## Log trace statement if trace is enabled
	##
	eval {
		if ( $self->_is_trace_enabled() ) {
			$self->{'trace'}->{'add'}->('TPED::DB::exec_sql() SQL:'.$sql."\n");
			$self->{'trace'}->{'write'}->((caller(0))[1..3]);
		}
	};
		
	## Special for BEGIN TRANSACTION, COMMIT and ROLLBACK actions
	##
	if ($sql =~ /^(BEGIN TRANSACTION|COMMIT|ROLLBACK)$/i ) {
		$self->_set_transaction_mode( $sql );
		return $results;
	}

	## Begin processing the SQL statement passed in
	##
	while ( $err_code ) {
		## Re-set object error attribute keys
		##
		$self->_reset_db_error();

		## Set DB Handle from DB
		##
		my $dbh = $self->_get_dbh();

		## Bad argument for DB handle or database not configured
		##
		unless ( defined $dbh ) {
			die __PACKAGE__."::exec_sql() Undefined DB Handle for DSN '$dsn'";
		}

		eval {
			## Either a selection or execution
			##
			$sql =~ s/^[^a-z]+//i;

			if ($sql =~ /^select/im) {
				while (my $res = $dbh->select_rows($sql)) {
					push (@{$results},$res);
					last if ( $dbh->error()->{'num'} );
				}
			} else {
				$dbh->execute($sql);
    			  }
		};

		## Add eval error message and set status
		##
		$err_code = $dbh->error()->{ 'num' };
		$err_mesg = $dbh->error()->{ 'text' } . $@;

		if ( $err_mesg =~ /\S/ ) {
			$counter++;
			$self->_set_db_error( $err_code, $err_mesg );

			## _check_db_handle() will make sure there is still a valid DB handle and connected to database 
			##
			if ( ! $self->_check_db_handle( $err_mesg, $err_code ) ) {
				## try to re-connect the DB handle the connection_retry_limit amount of times
				##
				if ( $counter == CONNECTION_RETRY_LIMIT ) {
					die __PACKAGE__."::exec_sql() SQL:$sql\r\nErrorCode: $err_code\r\nErrorMsg: $err_mesg\r\n".__PACKAGE__."->exec_sql() exceeded re-execution limit $counter attempts";
				}
			} else {
				die __PACKAGE__ . "::exec_sql() SQL: $sql\r\nErrorCode: $err_code\r\nErrorMsg: $err_mesg\r\n";
			}
		}
	}

	## Log trace sql statement results
	##
	eval {
		if ( $self->_is_trace_enabled() ) {
			$self->{'trace'}->{'add'}->( "-- RESULTS -- STATUS: ".$self->{'error_status'}."\n\t".Dumper($results));
			$self->{'trace'}->{'write'}->((caller(0))[1..3]);
		}
	};

	## Return results to caller
	##
	return $results;
}

## execute() - passes through parameters to IBEX::DB method execute()
##
## Parameters - 2 
## 	1. object 
##      2. sql    - SQL Statement with place holders "?"
##      3. values - array ref of values for place holders
##      4. dsn    - <Optional> uses ibex by default
##
## Returns boolean
##  true  - success
##  false - failure
##
sub execute {
  my ( $self, $sql, $values, $dsn ) = @_;

  ## execute update, insert type statements 
  return $self->_execute_sql( { 
                               'sql'    => $sql,
                               'values' => $values,
                               'dsn'    => $dsn,
                               'type'   => EXECUTE_SQL_STATEMENT()
                              }
                            ); 
}

## select_row() - passes through parameters to IBEX::DB method select_row()
##
## Parameters - 4 
## 	1. object 
##      2. sql    - SQL Statement with place holders "?"
##      3. values - array ref of values for place holders
##      4. dsn    - <Optional> uses ibex by default
##
## Returns 
##   1. success - populated hash reference which is the row columns/values from table
##   2. failure - empty hash ref
##
sub select_row {
  my ( $self, $sql, $values, $dsn ) = @_;

  ## execute single row selection
  return $self->_execute_sql( { 
                               'sql'    => $sql,
                               'values' => $values,
                               'dsn'    => $dsn,
                               'type'   => SELECT_ROW()
                              }
                            ); 
}

## select_rows() - passes through parameters to IBEX::DB method select_rows()
##
## Parameters - 4 
## 	1. object 
##      2. sql    - SQL Statement with place holders "?"
##      3. values - array ref of values for place holders
##      4. dsn    - <Optional> uses ibex by default
##
## Return 
##   1. success - array of hash references, each hash reference is a row of columns/values from table
##   1. failure - empty array reference
##
sub select_rows {
  my ( $self, $sql, $values, $dsn ) = @_;

  ## execute multi row selection
  return $self->_execute_sql( { 
                               'sql'    => $sql,
                               'values' => $values,
                               'dsn'    => $dsn,
                               'type'   => SELECT_ROWS()
                              }
                            ); 
}

## _execute_sql() - executes IBEX::DB method calls for select_rows(), select_row() and execute
##
## Parameters 1 hash ref with 4 key value pairs 
##      1. sql    - SQL Statement with place holders "?"
##      2. values - array ref of values for place holders
##      3. dsn    - name of IBEX::DB object to use 
##      4. type   - type of call 3 possible 
##         1. select_row
##         2. select_rows
##         3. execute
##
## Return  ( depends on $type parameter )
##   1. success
##     a. select_row  -  hash reference
##     b. select_rows - array of hash references, each hash reference is a row of columns/values from table
##     c. execute     - boolean
##   2. failure
##     a. die could be thrown
##     b. false boolean if $type is execute
##     c. empty array if $type is select_rows
##     d. empty hash ref if $type is select_row
##
sub _execute_sql {
  my ( $self, $args ) = @_;

  ## make sure values is passed in as array ref
  unless( ref $args->{ 'values' } eq 'ARRAY' ) {
    die __PACKAGE__."::$args->{ 'type' } invalid parameter for place holders must be array ref";
  }

  ## Set DB Handle for args->{'dsn'} or default IBEX() 
  ##
  my $dsn =  exists $args->{ 'dsn' } && $args->{ 'dsn' } =~ /\S/ ? $args->{ 'dsn' } : IBEX();
  my $dbh = $self->_get_dbh( $dsn );

  ## Bad argument for DB handle or database not configured
  ##
  unless ( defined $dbh ) {
    die sprintf( "%s Undefined DB Handle for DSN %s",scalar( ( caller(0) )[ 1 .. 3 ] ), $dsn );
  }

  # initialize local vars and return results
  my $results       = ( $args->{ 'type' } eq SELECT_ROWS() ? [] : ( $args->{ 'type' } eq EXECUTE_SQL_STATEMENT() ? '' : {} ) );
  my $counter       = 0;
  my $error_code    = 1;
  my $error_message = '';

 while( $error_code ) {
    ## Re-set object error attribute keys
    ##
    $self->_reset_db_error();

  	## send sql statement to trace log here, before execution, in case the statement errors;
  	## when sql statement tracing was after execution, we would see the sql statement
  	## if execution were successful, but wouldn't if execution failed; makes debugging easier
  	eval {
    	if ( $self->_is_trace_enabled() ) {
      	$self->{'trace'}->{'add'}->(__PACKAGE__ . '::' . $args->{ 'type' } . ' SQL:' . $args->{ 'sql' } . ' -- Place holder values: ' . join( ',', @ { $args->{ 'values' } } ) . "\n");
      	$self->{'trace'}->{'write'}->((caller(0))[1..3]);
    	}
  	};

     eval {
      if ( $args->{ 'type' } eq EXECUTE_SQL_STATEMENT() ) {
        $results = $dbh->execute( $args->{ 'sql' }, @ { $args->{ 'values' } } );

      } elsif ( $args->{ 'type' } eq SELECT_ROW() ) {
        $results = $dbh->select_row( $args->{ 'sql' }, @ { $args->{ 'values' } } );

      } elsif ( $args->{ 'type' } eq SELECT_ROWS() ) {
          ## select multiple rows, push each hash ref onto array
          while( my $row = $dbh->select_rows( $args->{ 'sql' }, @ { $args->{ 'values' } } ) ) {
            last if ( $dbh->error()->{'num'} );
            push( @ { $results }, $row );
          }
      }
    };

    ## error code and message for IBEX::DB object
    ##
    $error_code    = $dbh->error()->{ 'num' };
    $error_message = $dbh->error()->{ 'text' } . $@;

    if ( $error_message =~ /\S/ ) {
        $counter++;
        $self->_set_db_error( $error_code, $error_message );

        ## _check_db_handle() will make sure there is still a valid DB handle and connected to database 
        if ( ! $self->_check_db_handle() ) {
            ## try to re-connect the DB handle the connection_retry_limit amount of times
            if ( $counter == CONNECTION_RETRY_LIMIT() ) {
                die __PACKAGE__."::$args->{ 'type' } SQL:$args->{ 'sql' } - Place holder values" . join(',',@ { $args->{ 'value' } } ) . "\r\nErrorCode: $error_code\r\nErrorMsg: $error_message\r\n".__PACKAGE__."->$args->{ 'type' } exceeded re-execution limit $counter attempts";
            }
        } else {
            die __PACKAGE__ . "::$args->{ 'type'} SQL: $args->{ 'sql' } - Place holder values: " . join(',', @ { $args->{ 'values' } } ) . "\r\nErrorCode: $error_code\r\nErrorMsg: $error_message\r\n";
        }
    }
  }

  ## add tracing
  eval {
    if ( $self->_is_trace_enabled() ) {
      ## sql statement output to trace above; output the results here
      $self->{'trace'}->{'add'}->(__PACKAGE__ . '::' . $args->{ 'type' } . ' RESULTS:' . Dumper( $results ) . "\n");
      $self->{'trace'}->{'write'}->((caller(0))[1..3]);
    }
  };

  return $results;
}

## test_connection()
## 	Used for checking communication between 
## 	local server and the Database server.  
##
## Parameters - 2 
## 	1. object 
## 	2. database handle instance IBEX::DB (optional)
##
## Usage:
## 	method can be called directly passing in a IBEX::DB object
## 	to be checked or can use the singleton IBEX::DB object
##
## 	Examples:
##		$TPED_DB_OBJECT->test_connection(); ## IBEX default ##
##		$TPED_DB_OBJECT->test_connection('touchpoint');
##
sub test_connection {
	my $self = shift;
	my $dsn  = shift || IBEX;
	my $dbh  = $self->_get_dbh($dsn);

	## Make effort to re-set DB Handle
	## here if it is not defined or
	## connection is set to 0
	##
	unless ( defined $dbh ) {
		if ( ! $self->_reset_db_handle($dsn)) {
			print STDERR __PACKAGE__."::test_connection() DB Handle is undefined\r\n";
			return FAIL;
		} else {
			$dbh = $self->_get_dbh($dsn);
		  }
	}

	## IF DBI connection is closed it will throw
	## a perl.exe fatal error even if ping() is
	## wrapped in a eval{}
	##
	return ( $dbh->{'db'}->ping() ? SUCCESS : FAIL );
}

## Quote()
## 	- Escapes special characters in value
## Parameters 2
## 	1. object
## 	2. value being escaped
##
## returns escaped value
##
sub quote {
	my $self  = shift;
	my $value = shift;

	## Get IBEX dbh
	##
	my $dbh = $self->_get_dbh(IBEX);

	## This is not the best approach, IBEX::DB would 
	## need to create a accessor method() for the DBI quote method
	##
	return $dbh->{'db'}->quote($value);	
}

## _reset_db_handle()
## 	- Resets dbh instance attribute
## Parameters 1
## 	1. contructor
##
## returns (0|1)
## 	0 - FAIL
## 	1 - SUCCESS
##
sub _reset_db_handle {
	my $self = shift;
	my $dsn  = shift || $self->_get_dsn();

	## If dbh still a reference execute close
	## close() will close the connection to the
	## DB server
	## 
	if (ref $self->{$dsn} eq 'IBEX::DB') {
		eval {
			$self->{$dsn}->close();
		};
	}

	if ($dsn =~ /ibex/i) {
		## Known DSN connections
		##
		eval {
			$self->{$dsn} = TPED::DB->_allocate($dsn);
		};

	} else {
		$self->{$dsn} = TPED::DB->_allocate(IBEX);
		## Execute 'USE dsn"
		##
		eval {
			$self->exec_sql("USE $dsn",$dsn);
	  	};
	  }

	return ( ref $self->{$dsn} eq 'IBEX::DB' && ! $@ ? SUCCESS : FAIL);
}

## _check_db_handle()
##	This method will identify certain error types that require
##	a recovery of the current DB handle.  Also returning FAIL will cause
## 	the statement to be re-processed there is a retry limit of 10
## 	iterations before it will abort.
##
## Parameters 3
## 	1. object - class instance
##
## RETURNS (SUCCESS - 1 or FAIL - 0) to caller
## SUCCESS - represents a normal SQL error like a bad query or insert
##
sub _check_db_handle {
	my $self     = shift;
	my $counter  = 0;

	## Is DB Handle defined
	##
	unless ( defined $self->_get_dbh() ) {
		print STDERR __PACKAGE__."::_check_db_handle() DB handle is undefined attempting re-connect()\r\n" unless ($counter);
		until ( $self->_reset_db_handle() ) {
			$counter++;
			if ($counter == CONNECTION_RETRY_LIMIT) {
				print STDERR "\t- ".__PACKAGE__."::_check_db_handle() $counter re-connect attempts failed\r\n";
				return FAIL;
			}
		}
	}

	## Is handle connected? This is the most
	## important test, db handle dis-connections
	## have been the root of most touchpoint issues 
	## from previous SR tickets
	##
	$counter = 0;
	until ( $self->test_connection() ) {
		## Attempt re-connect for current DB Handle
		##
		last if ( $self->_reset_db_handle() );
		if ( $counter == CONNECTION_RETRY_LIMIT ) {
			print STDERR __PACKAGE__."::_check_db_handle() ERROR Connection Test\r\n\t- Failed database connection test $counter attempts\r\n".
			"\t- Exceeded connection retry limits - $counter attempts";
			return FAIL;
		}
		$counter++;
	}

	## Should be a normal SQL error at this point
	##
	return SUCCESS;
}

## _reset_db_error()
## 	Resets attribute values to false
## 	for DB SQL statement errors
##
## Parameters 1
## 	1. object
##
sub _reset_db_error {
	my $self        = shift;
	$self->{'erc'}  = '';
	$self->{'ern'}  = '';
	$self->{'dber'} = 0;
}

## _set_db_error()
## 	Sets attribute values to true 
## 	for calling program to check
##
## Parameters 3 
## 	1. object
## 	2. DB Error Code
## 	3. DB Error Message
##
sub _set_db_error {
	my $self        = shift;
	$self->{'erc'}  = shift;
	$self->{'ern'}  = shift;
	$self->{'dber'} = 1;
}

## _get_dbh()
## 	Returns the IBEX::DB object
##
## Parameters - 1 
## 	1. object
##
sub _get_dbh {
	my $self = shift;
	my $dsn  = shift || $self->_get_dsn();
	if ( exists $self->{$dsn} &&
	     ref $self->{$dsn} eq 'IBEX::DB' ) {
	    	return $self->{$dsn};
	} else {
		$self->_set_dsn($dsn);
		if ( $self->_reset_db_handle() ) {
	    		return $self->{$dsn};
		}
	  }

	return undef;
}

## _set_dsn()
## 	Sets DSN instance attribute
## 	DSN entries are lower case
##
## Parameters - 1 
## 	1. object
##
sub _set_dsn {
	my $self = shift;
	my $dsn  = shift || IBEX;
	$self->{'dsn'} = lc($dsn);
}

## _get_dsn()
## 	Returns DSN on object
##
## Parameters - 1 
## 	1. object
##
sub _get_dsn {
	my $self = shift;
	return $self->{'dsn'};
}

## Error()
## 	Returns class instance status attribute value
##
## Parameters 1
## 	1. object
##
## Returns (0|1)
##	1. (1) true - error occurred
##	2. (0) false - no error
##
sub Error {
	my $self = shift;
	return $self->{'dber'};
}

## _set_transaction_mode()
##	current method for changing between different databases
##
## Parameters 1
## 	1. SQL Statement
## 
## returns no value
## 
sub _set_transaction_mode {
	my $self = shift;
	my $mode = shift;
	my $dbh  = $self->_get_dbh();

	## Check DB connection
	##
	unless ( defined $dbh ) {
		return unless ( $self->_reset_db_handle() );
	}

	## Special for BEGIN TRANSACTION, COMMIT and ROLLBACK actions
	##
	return unless ($mode =~ /BEGIN TRANSACTION|COMMIT|ROLLBACK/i);

	my $rc;
	eval {	
		if ($mode =~ /BEGIN TRANSACTION/i) {
			$rc = $dbh->{'db'}->begin_work;
			$self->_set_transaction_mode_on();
		} elsif ($mode =~ /ROLLBACK/i) {
			$rc = $dbh->{'db'}->rollback;
			$self->_set_transaction_mode_off();
		} else {
			$rc = $dbh->{'db'}->commit;
			$self->_set_transaction_mode_off();
		  }
	};

	if ($@) {
		print STDERR __PACKAGE__."::_set_transaction_mode() Error $mode $@ -- DBI RC: $rc\r\n";
	}

	return;
}

sub _get_transaction_mode {
	my $self = shift;
	return $self->{'transaction_mode'};
}

sub _set_transaction_mode_off {
	my $self = shift;
	$self->{'transaction_mode'} = 0;
}

sub _set_transaction_mode_on {
	my $self = shift;
	$self->{'transaction_mode'} = 1;
}

## set_trace()
##	uses trace object passed in by caller program
##	Trace statements are wrapped in eval() because
##	a touchpoint instance can be running multiple
##	interfaces.  If one interface is setup for tracing
##	and another is not the TPED::DB object will test ok
##	for the interface that isn't enabled but then will 
##	throw an exception for the other instance
##
## Parameters 1
## 	1. trace object || undef
##
sub set_trace {
	my $self  = shift;
	my $trace = shift;
	$self->{'trace'} = ( defined $trace && ref $trace eq 'HASH' && $trace->{ 'trace_on' } ? $trace : undef);
}

## _is_trace_enabled - will check to see if tracing has been set for the instance
##
## Parameters 1
## 	1. TPED::DB object
## 
## returns ( boolean )
##   0 - NO 
##   1 - YES 
##
sub _is_trace_enabled {
	my $self  = shift;

        if (  defined $self->{ 'trace' } 
              && ref $self->{ 'trace' } eq 'HASH' 
              && $self->{ 'trace' }->{ 'trace_on' } ) {
                return YES();
        } else { 
            return NO();
        }
}

## DESTROY()
## 	Resets singleton to UNDEF 
##
## Parameters 1
## 	1. object
##
sub DESTROY {
	$_[0]      = undef;
	$singleton = undef;
}

## _close_handles()
##
## Parameters 1
## 	1. object
##
sub _close_handles {
	my $self = shift;

	## Closes all DB handles
	##
	for my $dsn ( IBEX, RXNORM, TOUCHPOINT, MTECH ) {
		if ( exists $self->{$dsn} ) {
			eval {
				$self->{$dsn}->close();
			};

			if ($@) {
				print STDERR __PACKAGE__."::_close_handles() ERROR - $@ \r\n";
			}
			
			delete $self->{$dsn};
		}
	}

	return;
}

1;
