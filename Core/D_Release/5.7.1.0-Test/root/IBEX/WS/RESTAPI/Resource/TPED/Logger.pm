## Package: IBEX::WS::RESTAPI::Resource::TPED::Logger
##
## Purpose: Parses XML request 
##
## Methods: 
##      new              - class constructor
##      db               - getter for IBEX::DB handle
##      error            - getter for errors * comma separated *
##      is_blank         - tests parameter value for value
##	update_info      - updates pie_info_log for a message id
##      _add_error {
##	_get_instance_id - returns instance id value from pie_hl7_log for message id
##
package IBEX::WS::RESTAPI::Resource::TPED::Logger;

use strict;
use IBEX::DB;
use IBEX::WS::RESTAPI::Constants qw(:all);

use constant {
  PIE_INFO_LOG_ERROR_CODE => 'PE_111',
  PIE_INFO_LOG_INFO_CODE  => 'PM_60',
  ERROR_MISSING_ARGUMENT =>
      "Unable to create pie_info_log entry.  Method %s is missing required argument %s.", 
  ERROR_MISSING_INSTANCE_ID =>
      "Method %s was unable to retrieve pie_hl7_log instance id for message id (%s) due to (%s).",
  ERROR_LOG_MESSAGE_PIE_INFO_SQL_ERROR =>
      "Unable to create message entry in pie_info_hl7 database table. Sql (%s) with values (%s) created error (%s).",
};

use constant REQUIRED_UPDATE_INFO_PARAMETERS => 
  [ 'message_id', 'is_error', 'raw_message' ];

use constant PIE_INFO_LOG_COLUMNS => 
  [ 'additional_info', 'info_date_time', 'message_code', 'instance_id', 'message_id' ];

# Method: new 
# Purpose: Creates object and initializes DB property
#
# Params:  0: Arguments hashref with the following keys:
#
# returns integer
#
sub new {
  my $class = shift;
  my $args  = ref $_[0] eq 'HASH' ? shift : { @_ };

  # create db handle populate properties
  my $class_ref = { 
    db     => ( ref $args->{'db'} eq 'IBEX::DB' ? $args->{'db'} : IBEX::DB->allocate() ),
    errors => [],
  };

  # Bless class
  my $self = bless $class_ref, $class;

  return $self;

}

# Method: db 
# Purpose: Returns property value 'db'
#
# Params: 0
# Returns: property value 'db'
sub db {
  my $self = shift;
  return $self->{db};
}

# Method: update_info 
# Purpose: Update pie_info_log for message id
#
# Params:  0: Arguments hashref with the following keys:
#               message_id  - Integer
#               is_error    - boolean
#               raw_message - string
#               instance_id - integer <optional>
#
# returns boolean 
#
sub update_info {
  my $self = shift;
  my $args = ref $_[0] eq 'HASH' ? shift : { @_ };

  return SUCCESS() if $self->does_entry_exist( $args->{ raw_message },  $args->{ message_id } );

  foreach my $required ( @{ REQUIRED_UPDATE_INFO_PARAMETERS() } ) {
    next unless $self->is_blank( $args->{ $required } );
    return sprintf( ERROR_MISSING_ARGUMENT(), 'update_info', $required );
  }

  # intialize instance_id column value
  my $instance_id = ( exists $args->{ instance_id } && defined $args->{ instance_id } ? $args->{ instance_id } : undef );

  # if instance_id was passed in use it otherwise retrieve it using message id
  unless( defined $instance_id ) { 
    # get instance id for message id
    $instance_id = $self->_get_instance_id( $args->{ message_id } );
    unless( defined $instance_id ) {
      return sprintf( ERROR_MISSING_INSTANCE_ID(), 'update_info', $args->{ message_id }, $self->db()->error() );
    }
  }

  # pie_info_log column/values hash
  my $column_name_values = {
    'additional_info' => $args->{ raw_message },
    'info_date_time'  => IBEX::Time::timestamp(time()),
    'message_code'    => ( $args->{ is_error } ? PIE_INFO_LOG_ERROR_CODE() : PIE_INFO_LOG_INFO_CODE() ), 
    'instance_id'     => $instance_id,
    'message_id'      => $args->{ message_id },
  };

  # build sql insert
  my $insert = sprintf(
    "INSERT INTO touchpoint.dbo.pie_info_log (%s) VALUES (%s)" ,
    join( ',', @{ PIE_INFO_LOG_COLUMNS() } ),
    join(',', (('?') x ( @{ PIE_INFO_LOG_COLUMNS() } ) ))
  );

  my @vals;
  map { push(@vals,$column_name_values->{$_}) } @{ PIE_INFO_LOG_COLUMNS() };
  my $status = $self->db()->execute( $insert, @vals );
  
  if ( $self->db()->error() ) {
    $self->_add_error(
      sprintf(
        ERROR_LOG_MESSAGE_PIE_INFO_SQL_ERROR(),
        $insert, join( ',', @vals ), $self->db()->error()
      )
    );
    return FAILURE();
  }

  # successful entry
  return SUCCESS();
}

# Method:  does_entry_exist
#
# Purpose: Return true if info entry already created
#
# Params: 1. string
#         2. integer
#
# Returns: boolean
#
sub does_entry_exist {
  my ( $self, $newentry, $message_id ) = @_;

  while( my $res = $self->db()->select_rows( "SELECT additional_info FROM touchpoint.dbo.pie_info_log WHERE message_id =?", $message_id ) ) {
    if ( lc( $res->{ additional_info } ) eq lc( $newentry ) ) {
      return TRUE();
    }
  }

  return FALSE();
}

# Method: _get_instance_id 
# Purpose: gets instance id from pie_hl7_log
#
# Params:  0: Arguments hashref with the following keys:
#               db          - IBEX::DB
#               message_id  - Integer
#
# returns integer
#
sub _get_instance_id {
  my ( $self, $message_id ) = @_;

  my $select = sprintf(
    "SELECT instance_id FROM touchpoint.dbo.pie_hl7_log WHERE message_id = ?" ,
  );

  return $self->db()->select_row( $select, $message_id )->{ instance_id };
}

# Method: _add_error
# Purpose: adds error message to instance errors property array ref
#
# Params:  0: String error message
sub _add_error {
  my $self = shift;
  my $error = shift;

  return unless( defined $error );
  push( @ { $self->{errors} }, $error );

}

# Method: error
# Purpose: returns comma separated list of errors
#
# Params:  0: String error message
sub error {
  my $self = shift;

  return join( ',', @ { $self->{errors} });

}

# Method:  is_blank
# Purpose: Return true if a scalar is not defined or
#          contains only non-whitespace
#
# Params:  string
# Returns: boolean
#
sub is_blank {
  my ($self, $value) = @_;

  return TRUE() unless defined $value;
  return TRUE() unless $value =~ /\S/;

  return FALSE();
}

1;
