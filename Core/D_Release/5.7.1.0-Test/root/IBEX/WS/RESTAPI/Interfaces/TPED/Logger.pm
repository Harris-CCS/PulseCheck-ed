## package IBEX::WS::RESTAPI::Interfaces::TPED::Logger - has functions to create TPED log entries for messages


package IBEX::WS::RESTAPI::Interfaces::TPED::Logger;

use constant {
  'TRUE'    => 1,
  'FALSE'   => 0,
  'FAILED'  => 0,
  'SUCCESS' => 1,
  'ERROR_STATUS_CODE' => 'E',
  'ERROR_LOG_MESSAGE_SQL_ERROR' => 'SQL Error for %s using values %s created error %s',
  'ERROR_MISSING_ARGUMENT'      => 'Missing required parameter < %s >',
  'REQUIRED_MESSAGE_ID_COLUMNS' => [ 'patient_fname', 'patient_lname', 'path', 'site' ],
  'MAX_LENGTH_FNAME' => 35, 
  'MAX_LENGTH_LNAME' => 35,
};

# core modules
use IBEX::DB;
use IBEX::Time;

sub new {
  my ( $class ) = @_;

  my $self = {};
  bless $self, $class;

  return $self;

}

# Method: log 
# Purpose: Create new touchpoint.dbo.pie_hl7_log entry and return message id
#
# Params:  0: Arguments hashref with the following keys:
#               db              - IBEX::DB
#               interface       - ie chg, bil, ...
#               site            - patients site
#		path            - instance path ie ADT,RESULTS,STATS ...
#		patient_fname   - patients first name
#		patient_lname   - patients last name
# returns integer
#
sub log {
  my ( $self, $params ) = @_;
  my $args = ( ref $params eq 'HASH' ? $params : { $params } );

  # set db handle property create if not argumented in
  if ( defined $args->{ 'db' } && ref $args->{ 'db' } eq 'IBEX::DB' ) {
    $self->db( $args->{ 'db' } );
  } else {
      $self->db( IBEX::DB->allocate() );
  }

  foreach my $required ( @{ REQUIRED_MESSAGE_ID_COLUMNS() } ) {
    next unless $self->is_blank( $args->{ $required } );
    $self->error(sprintf( ERROR_MISSING_ARGUMENT(), $required ) );
    return FAILED();
  }

  # addtional columns
  my $add_columns = [
    'message_type',
    'message_event',
    'patient_acctnum',
    'patient_medrec',
    'received_datetime',
    'received_hour', 
    'received_date',
    'instance_id'
  ];

  # build insert combo select statement
  my $insert = sprintf(
    "INSERT INTO touchpoint.dbo.pie_hl7_log (%s) VALUES (%s)" ,
    join( ',', @{ REQUIRED_MESSAGE_ID_COLUMNS() }, @{$add_columns} ),
    join(',', (('?') x ( @{ REQUIRED_MESSAGE_ID_COLUMNS() } + @{$add_columns} ) ))
  );
  $insert .= ';SELECT @@IDENTITY AS message_id;';
  
  # add column values for time entry and instance id
  $args->{ received_datetime } = IBEX::Time::timestamp(time());
  $args->{ received_hour }     = substr($args->{ received_datetime },8,2);
  $args->{ received_date }     = substr($args->{ received_datetime },0,8);

  my @vals;
  $args->{ 'patient_fname' } = substr( $args->{ 'patient_fname' }, 0, MAX_LENGTH_FNAME() ); 
  $args->{ 'patient_lname' } = substr( $args->{ 'patient_lname' }, 0, MAX_LENGTH_LNAME() );

  map { push(@vals,$args->{$_}) } @{ REQUIRED_MESSAGE_ID_COLUMNS() }, @{$add_columns};
  my $tped_message_id = $self->db()->select_row( $insert, @vals )->{ message_id };
  
  if ( $self->db()->error() ) {
    $self->error( sprintf(
      ERROR_LOG_MESSAGE_SQL_ERROR(),
      $insert, join( ',', @vals ), $self->db()->error()
    ) );
    return FAILED(); 
  }

  # set instance_id property
  $self->instance_id( $args->{ instance_id } );

  # touchpoint.dbo.pie_hl7_log message_id
  return $self->message_id( $tped_message_id );
}

# Method: log_entry 
#
# Purpose: Create new entry in touchpoint.dbo.pie_info_log table
#
# Params:
#         1. code    - String 
#	  2. message - log message 
#
# returns integer
#
sub log_entry {
  my ( $self, $code, $message ) = @_;

  # if log entry already created do not duplicate
  return SUCCESS() if $self->does_entry_exist( $message );

  my %fields = (
	'message_id' 	  => $self->message_id(),
	'info_date_time'  => IBEX::Time::timestamp(time()),
	'message_code'    => $code,
	'additional_info' => $message,
	'instance_id' 	  => $self->instance_id()
  );

  my $sql = sprintf( "INSERT INTO touchpoint.dbo.pie_info_log (%s) VALUES (%s)",
		join( ', ', ( sort keys %fields ) ),
		join( ', ', ( map { $self->db()->{ 'db' }->quote( $fields{ $_ } ) } sort keys %fields ) ) );

  my $status = $self->db()->execute( $sql );

  if ($message_code && $message_code =~ /^pe/i) {
    $self->update_hl7_status( ERROR_STATUS_CODE() );
  }

  if ( $self->db()->error() ) {
    $self->error( sprintf(
      ERROR_LOG_MESSAGE_SQL_ERROR(),
      $insert, '' , $self->db()->error()
    ) );
    return FAILED();
  }

  #return SUCCESS();
  return $self->message_id( $tped_message_id );
}

# Method:  does_entry_exist
#
# Purpose: Return true if info entry already created
#
# Params:  string
#
# Returns: boolean
#
sub does_entry_exist {
  my ( $self, $newentry ) = @_;

  while( my $res = $self->db()->select_rows( "SELECT additional_info FROM touchpoint.dbo.pie_info_log WHERE message_id =?", $self->message_id() ) ) {
    if ( lc( $res->{ additional_info } ) eq lc( $newentry ) ) {
      return TRUE();
    }
  }

  return FALSE();
}

# Method:  is_blank
# Purpose: Return true if a scalar is not defined or
#          contains only non-whitespace
#
# Params:  string
# Returns: boolean
sub is_blank {
  my ( $self, $value ) = @_;

  return TRUE() unless defined $value;
  return TRUE() unless $value =~ /\S/;

  return FALSE();
}

# Method: error 
# Purpose: Getter/Setter for error messages
#
# Params:  string
# Returns: property value
# 
sub error {
  my ( $self, $value ) = @_;

  # initialize error array
  unless( exists $self->{error} && ref $self->{error} eq 'ARRAY' ) {
    $self->{error} = [];
  }

  if ( defined $value ) {
    push( @ { $self->{error} }, $value );
  } else {
      return $self->{error};
  }
}

# Method: db 
# Purpose: Getter/Setter for property 
#
# Params: integer value 
# Returns: Property value 
#
sub db {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ db } = $value;
  } else {
      return $self->{ db };
  }
}

# Method: instance_id
# Purpose: Getter/Setter for property 
#
# Params: integer value 
# Returns: Property value 
#
sub instance_id {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ instance_id } = $value;
  } else {
      return $self->{ instance_id };
  }
}

# Method: message_id
# Purpose: Getter/Setter for property 
#
# Params: integer value 
# Returns: Property value 
#
sub message_id {
  my ( $self, $value ) = @_;

  if ( defined $value ) {
    $self->{ message_id } = $value;
  }

  return $self->{ message_id };
}

# Method: get_message_for_code() 
# Purpose: Getter/Setter for property 
#
# Params: 1: string 
# Returns: string or empty 
#
sub get_message_for_code {
  my ( $self, $code ) = @_;
  return $self->db()->select_row( "SELECT message FROM touchpoint.dbo.pie_messages WHERE code =?", $code )->{ 'message' };
}

# Method:  update_hl7_status()
# Purpose: Updates status column in touchpoint.dbo.pie_hl7_log
#
# Params: 1
#        1. string
# Returns: empty
#
sub update_hl7_status {
  my ( $self, $code ) = shift;

  my $sql = "UPDATE touchpoint.dbo.pie_hl7_log SET STATUS = '$code' WHERE MESSAGE_ID = '" . $self->message_id() . "'";

  eval { 
        my $results = $self->db()->execute( $sql );
  };

  return '';
}

1;
