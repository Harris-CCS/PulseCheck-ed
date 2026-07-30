use strict;

# PMT Packages create the Data objects to allow operations with the PulseCheck Process Monitor
# This is a minimal version of what is required for any Rules Engine Ruleset
package PMT::DATA;
  use DBI;
  my $DB;
  
  my $server = $ENV{'COMPUTERNAME'} || (gethostbyname('localhost'))[0] || '';

  use constant PROCESS_NAME  => 'Insight';
  use constant STATUS_ACTIVE => 'A';
	sub new {
		my ( $class, $args ) = @_;
		my $self = bless {}, $class;
		$self->{'args'} = $args;
		$self;
	}
	# The basic code to perform the Process Monitor Tool operation
	#  1) Get a $DB handle if one has not yet been created
	#  2) If the create fails wait for the next iteration of InSightPMT to try again
	#  3) Determine whether the PMT entry already exists to either create an entry or update the existing entry.
	#  4) If the INSERT/UPDATE operation fails, clear the $DB handle to force a re-connect
	sub notify {
	  my $self = shift;
	  $DB = DBI->connect('dbi:ODBC:ibex') unless $DB;
	  return 1 unless $DB;
	  if ( my $res = $self->_sql_hash ( 'SELECT * FROM pmt WHERE process_name=?', PROCESS_NAME ) ) {
	    unless ( $self->_sql_exec ( 'UPDATE pmt SET pid=?,status=?,server=? WHERE process_name=?', $$, STATUS_ACTIVE, $server, PROCESS_NAME ) ) {
	      $DB = 0
	    };  
	  } else {
	    unless ( $self->_sql_exec ( 'INSERT INTO pmt VALUES (?,?,?,?,0)', PROCESS_NAME, $$, $server, STATUS_ACTIVE ) ) {
	      $DB = 0;
	    }
	  }
		1;
	}
	# Process an INSERT or UPDATE command
	sub _sql_exec {
	  my $self = shift;
	  my $cmd  = shift;
		my $sth = $DB->prepare( $cmd ) || return 0;
		$sth->execute( @_ ) || return 0;
  	$sth->finish();
	}
	# Process a SELECT command and return 1 row of information
	# If the database is not responding, the INSERT that will occur will detect the problem
	sub _sql_hash {
	  my $self = shift;
	  my $cmd  = shift;
		my $sth = $DB->prepare( $cmd ) || return 0;
		$sth->{ChopBlanks} = 1;
		$sth->execute( @_ ) || return 0;
		my $res = $sth->fetchrow_hashref();
		$sth->finish();
		$res
	}
	
# Create a dummy rule to satisfy the base Rules Engine code that there are rules to process
package PMT::RULESET;
	sub new {
		my ( $class, $args ) = @_;
		my $self = bless {}, $class;
		$self->{'args'} = $args;
    $self->{'rules'} = RULE::RULESET->new();
    $self->{'rules'}->add_rule ( RULE::RULE->new ( { 'name' => "PMT rule", 'rule' => 'x', 'type' => 'tmp_rule' } ) );
		$self;
	}
	sub get_applicable_ruleset {
	  my $self = shift;
	  $self->{'rules'}
	}
  sub get_all_rulesets {
		my $self = shift;
		$self->{'rules'};
	}

# The following 3 packages provide objects for the Rules Engine bur do no work
package PMT::GRAMMAR;
	sub new {
		my ( $class, $args ) = @_;
		my $self = bless {}, $class;
		$self->{'args'} = $args;
		$self;
	}
	sub compile {
		1;
	}
	
package PMT::EVALUATE;
	sub new {
		my ( $class, $args ) = @_;
		my $self = bless {}, $class;
		$self->{'args'} = $args;
		$self;
	}
	sub compare {
		1;
	}

package PMT::NOTIFY;
	sub new {
		my ( $class, $args ) = @_;
		my $self = bless {}, $class;
		$self->{'args'} = $args;
		$self;
	}
	sub notify {
		1;
	}

1;