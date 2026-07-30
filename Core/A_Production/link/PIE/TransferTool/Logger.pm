use strict;

## Package: TransferTool::Logger
##
## Purpose: Provides functions to log messages for the transfer tool.  This includes the ability to
##          redirect STDOUT and STDERR to a file.  In addition, it can log messages to touchpoint
##          database tables pie_hl7_log and pie_info_log.
##
## Methods: new
##          DESTROY
##          _init
##          create_message_id
##          db
##          error
##          info
##          insert_pie_info_log
##          is_blank
##          log
##          logfile
##          redirect_output
##          timestamp
##
## Test:    TransferTool_Logger.t
package TransferTool::Logger;

use POSIX qw(strftime);
use Scalar::Util qw(blessed);
use IO::File;

use TransferTool::Constants qw(:all);

# Default arguments
use constant DEFAULT_ARGUMENTS => {
  'db'       => undef,
};

# Default arguments for TransferTool::Logger::create_message_id
use constant DEFAULT_CREATE_MESSAGE_ID => {
  'received_datetime' => undef,
  'received_hour'     => undef,
  'received_date'     => undef,
  'raw_message'       => undef,
  'ack_message'       => undef,
  'patient_fname'     => undef,
  'patient_lname'     => undef,
  'patient_mname'     => undef,
  'patient_medrec'    => undef,
  'patient_acctnum'   => undef,
  'patient_dob'       => undef,
  'instance_id'       => undef,
  'path'              => undef,
  'message_type'      => undef,
  'message_event'     => undef,
  'site'              => undef,
  'status'            => undef,
  'cache'             => FALSE(),
  'path3'             => undef,
};

# Default arguments for TransferTool::Logger::info
use constant PIE_INFO_LOG_FIELDS => {
  'additional_info' => undef,
  'info_date_time'  => undef,
  'instance_id'     => undef,
  'message_code'    => undef,
  'message_id'      => undef,
};

# Error messages
use constant {
  ERROR_DB_NOT_IBEX_DB =>
      'Unable to set TransferTool::Logger::db property. The object provided is not IBEX::DB.',
  ERROR_LOG_MESSAGE_SQL_ERROR =>
      'Unable to log message. The query (%s) using the following parameters (%s) produced the following error: %s',
  ERROR_CANNOT_CREATE_FILE =>
      'Unable to create log file (%s) because of the following error: %s',
};

## Method: new
## Purpose: Constructor
## Parameters: new object
sub new {
  my $class = shift;

  # Bless and initialize class
  my $self = bless {}, $class;
  $self->_init(@_);

  return $self;
}

# Method:  create_message_id
# Purpose: Inserts message into touchpoint.pie_hl7_log
#
# Params: 0: message hashref
#            ack_message        HL7 ACK response ( 'AA - OK' or 'AE - Error')
#            cache              Not used
#            instance_id        TouchPoint/Transfer Tool Instance
#            message_event      HL7 Message Event
#            message_type       HL7 Message Type
#            path               Configuration Path (adt, triage)
#            path3              Not Used
#            patient_acctnum    Patient's Account Number
#            patient_dob        Patient's DOB (YYYYMMDD)
#            patient_fname      Patient's First Name
#            patient_lname      Patient's Last Name
#            patient_medrec     Patient's Medical Record
#            patient_mname      Patient's Middle Name
#            raw_message        Raw Message
#            received_date      Date the message was received (YYYYMMDD)
#            received_datetime  Timest the message was received (YYYYMMDDHHMMSS)
#            received_hour      Hour the message was received
#            site               Patient's status
#            status             Message status (E = Error)
#
# Returns: message_id
sub create_message_id {
  my ( $self, $message_ref ) = @_;

  # Unpack arguments and set defaults
  my %message =
      ref $message_ref eq 'HASH'
      ? ( %{ DEFAULT_CREATE_MESSAGE_ID() }, %{ $message_ref } )
      : %{ DEFAULT_CREATE_MESSAGE_ID() };

  # Populate received_datetime
  if ( $self->is_blank( $message{ received_datetime } ) ) {
    $message{ received_datetime } = $self->timestamp('%Y%m%d%H%M%S');
    $message{ received_date } = substr( $message{ received_datetime }, 0, 8 );
    $message{ received_hour } = substr( $message{ received_datetime }, 8, 2 );
  }

  # Create Query
  my $query = sprintf(
    "INSERT INTO pie_hl7_log (%s) values (%s)",
    join( ',', keys %message ),
    join( ',', ('?') x keys %message )
  );

  # Append SELECT identify query to retrieve message_id
  # after insert is successful
  $query .= ';SELECT @@IDENTITY AS message_id;';

  # Execute Query and die error
  my $message_id =
      $self->db()->select_row( $query, @message{ keys %message } )
      ->{ 'message_id' };
  if ( $self->db()->error() ) {
    die sprintf(
      ERROR_LOG_MESSAGE_SQL_ERROR(),
      $query, join( ',', @message{ keys %message } ),
    );
  }

  return $message_id;

}

# Method: db
# Purpose: Database handle
#
# Params: IBEX::DB
# Returns: IBEX::DB
sub db {
  my ( $self, $db ) = @_;

  if ( defined $db ) {
    if ( blessed($db) ne 'IBEX::DB' ) {
      die ERROR_DB_NOT_IBEX_DB();
    }
    $self->{ 'db' } = $db;
  }

  return $self->{ 'db' };
}

# Method:  error
# Purpose: Log error message to touchpoint.pie_info_log
#          and log file
#
# Params: 0: either string or hashref
#            additional_info   Log message
#            info_date_time    Timestamp
#            instance_id       Instance ID
#            message_code      Message Code (optional)
#            message_id        Message ID (optional)
#         1: POE Session alias
#
# Returns:  nothing
sub error {
  my ( $self, $message_ref, $alias ) = @_;

  # Populate message with passed values if message_ref is
  # a HASH ref.  
  my %message = ( %{ PIE_INFO_LOG_FIELDS() }, %{ $message_ref } );
  
  # If no message code is provided, default to generic
  # error code PE_111
  if ( $self->is_blank( $message{ message_code } ) ) {
    $message{ message_code } = 'PE_111';       
  }

  # Log message to log file
  $self->log( $message{ additional_info }, 'ERROR', $alias, $message{ message_id } );
  
  # Log message to touchpoint.pie_info_log
  $self->insert_pie_info_log( \%message );

}

# Method:  info
# Purpose: Inserts info message into touchpoint.pie_info_log
#          and log file
#
# Params: 0: hashref
#            additional_info   Log message
#            info_date_time    Timestamp
#            instance_id       Instance ID
#            message_code      Message Code (optional)
#            message_id        Message ID (optional)
#         1: POE Session alias (optional)
# Returns:  nothing
sub info {
  my ( $self, $message_ref, $alias, $description) = @_;

  # Populate message with passed values if message_ref is
  my %message = ( %{ PIE_INFO_LOG_FIELDS() }, %{ $message_ref } );
  
  # If no message code is provided, default to generic
  # info code PM_60
  if ( $self->is_blank( $message{ message_code } ) ) {
    $message{ message_code } = 'PM_60';       
  }
  
  # Log message to log file
  $self->log( $message{ additional_info }, 'INFO', $alias, $message{ message_id } );
  
  # Log messge to touchpoint.pie_info_log
  $self->insert_pie_info_log( \%message );
  
  return;
}

# Method:  insert_pie_info_log
# Purpose: Inserts log message into touchpoint.pie_info_log
#
# Params: 0: message hashref
#            additional_info   Log message
#            info_date_time    Timestamp
#            instance_id       Instance ID
#            message_code      Message Code (optional)
#            message_id        Message ID (optional)
#
# Returns:  nothing
sub insert_pie_info_log {
  my ( $self, $message_ref ) = @_;

  # Populate message with touchpoint.pie_info_log fields
  my %message = ( %{ PIE_INFO_LOG_FIELDS() }, %{ $message_ref } );

  # Populate datetime
  if ( $self->is_blank( $message{ info_date_time } ) ) {
    $message{ info_date_time } = $self->timestamp('%Y%m%d%H%M%S');
  }

  # Create Query
  my $query = sprintf(
    "INSERT INTO pie_info_log (%s) values (%s)",
    join( ',', keys %message ),
    join( ',', ('?') x keys %message )
  );

  # Execute query and die if error occurs
  unless ( $self->db()->execute( $query, @message{ keys %message } ) ) {
    die sprintf(
      ERROR_LOG_MESSAGE_SQL_ERROR(),
      $query,
      join( ',', @message{ keys %message } ),
      $self->db()->error()
    );
  }
  return;

}

# Method:  is_blank
# Purpose: Return true if a scalar is not defined or
#          contains only non-whitespace
# Params:  string
# Returns: boolean
sub is_blank {
  my ( $self, $value ) = @_;

  return TRUE() unless defined $value;
  return TRUE() unless $value =~ /\S/;

  return FALSE();
}

# Method:  log
# Purpose: log message to either log file or STDOUT
#
# Params: 0: message
#         1: status (LOG, INFO, ...)
#         2: POE Session alias (optional)
#         3: message_id (optional)
# Returns:  nothing
sub log {
  my ( $self, $message, $status, $alias, $message_id ) = @_;
  
  # Prepend alias to message if defined
  if (! $self->is_blank($alias)) {
    $message = "$alias - $message";
  }
  
  # Append message to message if defined
  if (! $self->is_blank($message_id)) {
    $message .= " (MESSAGE ID: $message_id)";
  }

  # Format message
  my $output = sprintf( "[%s] [%s] %s\n",
    $self->timestamp('%Y-%m-%d %H:%M:%S'),
    defined $status ? $status : 'LOG', $message );

  if ( defined $self->{ _fh } ) {
    print { $self->{ _fh } } $output;
  } else {
    print $output;
  }
  
}

# Method:  logfile (readonly)
# Purpose: Log filename
#
# Params: string
# Returns: string
sub logfile {
  my ($self) = @_;

  return $self->{ '_logfile' };
}

# Method:  redirect_output
# Purpose: Redirect stdout and stdin to log file
#
# Params: 0: filename
# Returns:  nothing
sub redirect_output {
  my ( $self, $filename ) = @_;

  # Clear out logfile and filehandle
  delete $self->{ '_logfile' };
  if (defined $self->{ '_fh' } ) {
    close $self->{ '_fh' };
  }
  
  # Open filehandle
  $self->{ '_fh' } = IO::File->new($filename, "w");
  if (! defined $self->{ '_fh' }) {
    die sprintf( ERROR_CANNOT_CREATE_FILE(), $filename, $! );
  }
  $self->{ '_fh' }->autoflush(1);
  $self->{ '_logfile' } = $filename;
  
  # Redirect STDOUT and STDERR
  printf "Redirecting STDERR and STDOUT to %s\n", $filename;
  STDOUT->fdopen( $self->{ '_fh' }, 'w' ) or die $!;
  STDERR->fdopen( $self->{ '_fh' }, 'w' ) or die $!;

}

# Method:  timestamp 
# Purpose: Return formatted timestamp
#
# Params: 0: format
#         1: time (optional)
# Returns: string
sub timestamp {
  my ( $self, $format, @time ) = @_;

  return POSIX::strftime( $format, @time ? @time : localtime(time) );
}

# Method:  _init
# Purpose: Initializes object with default values
#          which are defined in DEFAULT_ARGUMENTS constant.
#
# Params:  string
# Returns: none
sub _init {
  my $self = shift;
  my $args_ref = ref $_[0] eq 'HASH' ? shift : { @_ };

  foreach my $property ( keys %{ $self->DEFAULT_ARGUMENTS() } ) {
    if ( defined $args_ref->{ $property } ) {
      $self->$property( $args_ref->{ $property } );
    }
    else {
      $self->$property( $self->DEFAULT_ARGUMENTS()->{ $property } );
    }
  }

}

sub DESTROY {
    my $self = shift;
    
    if (defined $self->{ '_fh' } ) {
        close $self->{ '_fh' };
    }
    
}

1;

