package TransferTool::Trigger::Generic;
use strict;

## Package: TransferTool::Trigger::Generic
##
## Purpose: Convert PulseCheck trigger file into XML format that Ensemble can consume
##          and process to send outbound messages.
##
## Methods: new
##          alias
##          convert
##          convert_epoch_to_datetime
##          convert_timestamp_to_datetime
##          db
##          errors
##          get_org
##          instance
##          logger
##          type
##          warnings
##          _add_data
##          _add_error
##          _add_warning
##          _clone_message_id
##          _create_trigger
##          _init
##          _reset_errors
##
## Test:    t/TransferTool_Trigger_Generic.t

use XML::Writer;
use File::Spec;
use Scalar::Util qw(blessed);
use Date::Format;
use Time::Local;

# Import Constants
use TransferTool::Util qw(is_blank);
use TransferTool::Constants qw(:all);

use IBEX::Org;
use IBEX::OrgOptions;


# Default arguments
use constant DEFAULT_ARGUMENTS => { alias => undef, instance => undef, logger => undef, 'type' => undef, 'db' => undef };

use constant INCLUDE_PATIENT => TRUE();

use constant PIE_HL7_LOG_FIELDS => [
    'ack_message',   'cache',
    'instance_id',   'message_event',
    'message_type',  'path',
    'path3',         'patient_acctnum',
    'patient_dob',   'patient_fname',
    'patient_lname', 'patient_medrec',
    'patient_mname', 'raw_message',
    'received_date', 'received_datetime',
    'received_hour', 'site',
    'status'
];

# Database types
use constant {
  MULTUM_DB  => 'MULTUM',
  FDB_DB     => 'FDB',
  CAN_FDB_DB => 'FDB',
  MEDISPAN => 'MEDISPAN',
};

# Error messages
use constant {
  ERROR_INVALID_OBJECT =>
      "Unable to set property '%s' because it is not a valid '%s' object.",
  ERROR_INVALID_PATIENT_OBJECT => 'Invalid IBEX::Patient object (%s)',
  ERROR_INVALID_PATIENT_OBJECT_NO_IBEX =>
      'Invalid IBEX::Patient. No IBEX number loaded',
  ERROR_INVALID_TRIGGER_FILE_NO_USER =>
      'Invalid source trigger file (%s).  No user id found.',
  ERROR_INVALID_MESSAGE_ID          => 'Invalid PulseCheck trigger message id (%s).',
  ERROR_INVALID_PULSECHECK_TRIGGER  => 'Invalid PulseCheck trigger file (%s).',
  ERROR_MISSING_PATIENT_OBJECT      => 'Missing IBEX::Patient object.',
  ERROR_MISSING_MESSAGE_ID          => 'Missing PulseCheck trigger message ID.',
  ERROR_MISSING_PULSECHECK_TRIGGER     => 'Missing PulseCheck trigger file.',
  ERROR_UNABLE_TO_OPEN_PULSECHECK_TRIGGER =>
      'Unable to open PulseCheck trigger file (%s): %s',
  ERROR_INVALID_INSTANCE_NUMBER =>
      'Instance number (%s) is not valid.  It must be a number.',
  ERROR_LOG_MESSAGE_SQL_ERROR =>
      'Unable to clone message. The query (%s) using the following parameters (%s) produced the following error: %s',
  ERROR_UNABLE_TO_CLONE_MESSAGE_ID =>
      'Unable to clone message (%s) because of unknown error.'
};

# Method:  new
# Purpose: Create a new TransferTool::Trigger::Generic object
#
# Params:  0: hashref containing DEFAULT_ARGUMENT
# Returns: self
sub new {
  my $class = shift;

  # Bless and initialize class
  my $self = bless {}, $class;
  $self->_init(@_);

  return $self;
}

## Method:  alias
## Purpose: POE session's alias.
## Params:  none
## Returns: POE session's alias
sub alias {
  my ($self, $alias) = @_;

  $self->{ alias } = $alias if defined $alias;
  return $self->{ alias };

}

## Method:  convert
## Purpose: Converts PulseCheck trigger file into Trigger XML document(s).
##          The PulseCheck trigger file is first parsed and separated into individual
##          entries. Each entry is passed to $self->_create_trigger.  All trigger XMl 
##          files are saved in the %triggers hash (trigger id is the hash key).
##          If an error occurs while creating the XML document, it will
##          populate $self->errors() with any errors and return undef.
##
## Params:  0: hash or hashref containing parameters:
##                 patient             IBEX::Patient
##                 pulsecheck_trigger  Source PulseCheck trigger filename
##                 message_id          PulseCheck Message ID
## Returns: hashref { trigger_id => xml }  : On error, undef is retured
sub convert {
  my $self = shift;
  my $arguments = ref $_[0] eq ref {} ? shift : {@_};
  
  # Reset $self->errors() and $self->warnings() array
  $self->_reset();
  
  # Check PulseCheck Message ID
  if (! defined $arguments->{message_id}) {
    $self->_add_error(ERROR_MISSING_MESSAGE_ID());
    return;
  } elsif ( $arguments->{message_id} !~ /^\d+$/) {
    $self->_add_error(sprintf (ERROR_INVALID_MESSAGE_ID(), $arguments->{message_id}));
    return;
  }
  
  # Check source file
  if (! defined $arguments->{pulsecheck_trigger}) {
    $self->_add_error(ERROR_MISSING_PULSECHECK_TRIGGER());
    return;
  } elsif (! -e $arguments->{pulsecheck_trigger}) {
    $self->_add_error(sprintf (ERROR_INVALID_PULSECHECK_TRIGGER(), $arguments->{pulsecheck_trigger}));
    return;
  }
  
  # Check patient object
  if ($self->INCLUDE_PATIENT() ) {
    if (! defined $arguments->{patient}) {
      $self->_add_error(ERROR_MISSING_PATIENT_OBJECT());
      return;
    } elsif (blessed($arguments->{patient}) ne 'IBEX::Patient') {
      $self->_add_error(sprintf (ERROR_INVALID_PATIENT_OBJECT(), blessed($arguments->{patient})));
      return;
    } elsif ( $arguments->{patient}->ibex() !~ /^\d{14}$/) {
      $self->_add_error(ERROR_INVALID_PATIENT_OBJECT_NO_IBEX());
      return;
    }
  }
  
  # Parse PulseCheck trigger file into separate files
  my @entries = $self->_parse_pulsecheck_trigger( $arguments );
  unless (@entries) {
    return;
  }
  
  my %triggers;
  foreach my $entry (@entries) {
    $arguments->{ entry } = $entry;
    
    # When creating the first XML trigger file, use the PulseCheck trigger
    # message_id.  Generate a new message_id for any additional XML trigger files
    if (! defined $arguments->{ trigger_id }) {
        $arguments->{ trigger_id } = $arguments->{ message_id };
    } else {
        $arguments->{ trigger_id } = $self->_clone_message_id( $arguments->{ message_id } );
    }
    
    # Save valid XML
    if (defined (my $xml = $self->_create_trigger( $arguments ) )) {
        $triggers{ $arguments->{trigger_id} } = $xml;
    }
  }
  
  return keys %triggers  ? \%triggers : undef;
  
}

## Method:     convert_epoch_to_datetime
## Purpose:    Converts epoch timetamp to valid xsd:dateTime string
## Parameters: 0: epoch timestamp
##
## Returns:    xsd:dateTime string
sub convert_epoch_to_datetime {
    my ($self, $epoch, $offset) = @_;
    
    unless (defined $offset) {
      $offset = time2str('%z', $epoch);  
    }
    return sprintf ('%s%s:%s', time2str('%Y-%m-%dT%H:%M:%S', $epoch), substr($offset, 0, 3), substr($offset, 3, 2));
}

## Method:  _add_data
## Purpose: Adds the //Trigger/Data XML element to the outgoing XML using the
##          contents from the current PulseCheck trigger entry ($arguments->{ entry })
##
## Parameters: 0: XML Writer
##             1: hashref
##                patient            trigger patient info (IBEX::Patient)
##                pulsecheck_trigger Pulsecheck trigger File (source)
##                message_id         Pulsecheck trigger message id
##                trigger_id         Trigger XML message id
##                entry              PulseCheck trigger file entry
## Returns: boolean
sub _add_data {
  my ($self, $writer, $arguments) = @_;

  # Start //Trigger/Data
  $writer->startTag('Data');

  # Add //Trigger/Data/UserID
  my $user_id = '';
  my @lines = split (/\n/, $arguments->{ entry } );
  if (@lines && $lines[0] =~ /^\d+$/) {
    $user_id = $lines[0];
  }

  my $drs = IBEX::Drs->new( $user_id );

  my $drs_fields = $drs->get_all_fields();

  $writer->dataElement( 'UserID', $user_id );
  $writer->dataElement( 'UserFirstName', $drs_fields->{ 'first' } );
  $writer->dataElement( 'UserLastName', $drs_fields->{ 'last' } );
  $writer->dataElement( 'DEA', $drs_fields->{ 'dea' } );
  $writer->dataElement( 'NPI', $drs_fields->{ 'npi' } );
  $writer->dataElement( 'HospID', $drs_fields->{ 'hospid' } );
  $writer->dataElement( 'SecondID', $drs_fields->{ 'hospid2' } );
  $writer->dataElement( 'UserRole', $drs_fields->{ 'type' } );

  # End //Trigger/Data
  $writer->endTag('Data');

  return SUCCESS();
}

## Method:  errors
## Purpose: List of errors
## Params:  None
## Returns: errors
sub errors {
  my ($self) = @_;

  if ( defined $self->{ errors } ) {
    return $self->{ errors };
  }
  return [];

}

## Method: get_org
##
## Purpose: Get the IBEX::Org object for a given site.  It
##          will cache the object after it is initialized
##          the first time.
##
## Parameters: site
##
## Returns: Returns the IBEX::Org object for a given site
sub get_org {
  my ($self, $site) = @_;
  
  unless (defined $site) {
    die "Unable to get_org.  No site defined."  
  }
  
  # Return cached verion (if defined)
  if (defined $self->{ org }->{ $site } ) {
    return $self->{ org }->{ $site };
  }
  
  $self->{ org }->{ $site } = IBEX::Org->new( $site );
  return $self->{ org }->{ $site };
}

## Method:  instance
## Purpose: Interface's instance number
## Params:  interface number
## Returns: interface number
sub instance {
  my ( $self, $instance ) = @_;

  if ( defined $instance ) {
    if ( $instance !~ /^\d+$/ ) {
      die sprintf( ERROR_INVALID_INSTANCE_NUMBER(), $instance );
    }
    $self->{ instance } = $instance;
  }

  return $self->{ instance };
}

## Method:  logger
## Purpose: Instance's TransferTool::Logger
##
## Params:  TransferTool::Logger
## Returns: TransferTool::Logger
sub logger {
  my ( $self, $logger ) = @_;

  if ( defined $logger ) {
    if ( blessed($logger) ne 'TransferTool::Logger' ) {
      die ERROR_INVALID_LOGGER_OBJECT();
    }
    $self->{ 'logger' } = $logger;
  }

  return $self->{ 'logger' };
}


## Method:  drug_db
## Purpose: Checks site's org options to determine
## what drug database is used
## Params:  site
## Returns: drug database (MULTUM/FDB)
sub drug_db {
  my ($self, $site) = @_;
  
  unless (defined $site) {
    die "Unable to get_org.  No site defined."  
  }
  
  my $vendor = $self->get_org($site)->org_options()
    ->get_option(IBEX::OrgOptions::DRUG_DB_VENDOR);

  if ( $vendor eq IBEX::OrgOptions::FDB ){
    return FDB_DB();

  } 
  elsif ( $vendor eq IBEX::OrgOptions::MULTUM ) {
    return MULTUM_DB();
  }
  elsif ( $vendor eq IBEX::OrgOptions::CAN_FDB() ) {
    return CAN_FDB_DB();
  }
  elsif ( $vendor eq IBEX::OrgOptions::MEDISPAN() ) {
    return MEDISPAN();
  }


  die sprintf "Unknown Drug DB Vendor: %s", $vendor;
}

## Method:  db
## Purpose: IBEX::DB
##
## Params:  0: IBEX::DB
## Returns: IBEX::DB
sub db {
  my ( $self, $db ) = @_;

  if ( defined $db ) {
    if ( blessed($db) ne 'IBEX::DB' ) {
      die sprintf( ERROR_INVALID_OBJECT(), 'db', 'IBEX::DB' );
    }
    $self->{ 'db' } = $db;
  }

  return $self->{ 'db' };
}

## Method:  type
## Purpose: Trigger type
##
## Params:  0: type
## Returns: type
sub type {
  my ( $self, $type ) = @_;

  $self->{ 'type' } = $type if defined $type;

  return $self->{ 'type' };
}

## Method:  warnings
## Purpose: List of warnings
##
## Params:  None
## Returns: warnings
sub warnings {
  my ($self) = @_;

  if ( defined $self->{ warnings } ) {
    return $self->{ warnings };
  }
  return [];

}

## Method:  _add_error
## Purpose: Adds error message to generic_transfer::errors
## Params:  string
## Returns: Nothing
sub _add_error {
  my ( $self, $error ) = @_;

  if ( !defined $self->{ errors } ) {
    $self->{ errors } = [];
  }

  push @{ $self->{ errors } }, $error;
}

## Method:  _add_warning
## Purpose: Adds warning message to generic_transfer::warnings
## Params:  string
## Returns: Nothing
sub _add_warning {
  my ( $self, $warning ) = @_;

  if ( !defined $self->{ warnings } ) {
    $self->{ warnings } = [];
  }

  push @{ $self->{ warnings } }, $warning;
}

## Method:  _clone_message_id
## Purpose: Clones an entry from touchpoint.pie_hl7_log and returns
##          a new message id.
##
## Params:  None
## Returns: source_message_id
sub _clone_message_id {
  my ( $self, $source_message_id ) = @_;
  
  # Create Query
  my $query = sprintf(
    "INSERT INTO touchpoint..pie_hl7_log (%s) " .
    "SELECT %s FROM touchpoint..pie_hl7_log WHERE message_id = ?",
    join( ',', @{ PIE_HL7_LOG_FIELDS() } ),
    join( ',', @{ PIE_HL7_LOG_FIELDS() } ),
  );
  
  # Append SELECT identify query to retrieve message_id
  # after insert is successful
  $query .= ';SELECT @@IDENTITY AS message_id;';

  # Execute Query and die error
  my $message_id =
      $self->db()->select_row( $query, $source_message_id )
      ->{ 'message_id' };
  if ( $self->db()->error() ) {
    die sprintf(
      ERROR_LOG_MESSAGE_SQL_ERROR(),
      $query, join( ',', $source_message_id ), $self->db()->error()
    );
  }
  elsif ( is_blank($message_id) ) {
    die sprintf(
      ERROR_UNABLE_TO_CLONE_MESSAGE_ID(), $source_message_id 
    );  
  }
  
  return $message_id;
}

## Method:  _create_trigger
## Purpose: Creates Trigger XML file.  All elements except <Data> are populated.
##          The <Data> element is added by _add_data method which can be overridden
##          to add any special processing. If an error occurs while creating
##          the XML document, it will populate $self->errors() with any errors and return undef.
##
## Params:  0: hash or hashref containing parameters:
##              patient            trigger patient info (IBEX::Patient)
##              doctor             trigger doctor info (IBEX::Drs)
##              pulsecheck_trigger Pulsecheck trigger File (source)
##              message_id         Pulsecheck trigger message id
##              trigger_id         Trigger XML message id
##              entry              PulseCheck trigger file entry
##
## Returns: XML string
sub _create_trigger {
  my ( $self, $arguments ) = @_;

  # Create XML
  my $xml;
  my $writer = XML::Writer->new( OUTPUT => \$xml, UNSAFE => 1 );
  $writer->xmlDecl('ISO-8859-1');

  # Start <Trigger>
  my %attributes;
  $attributes{ 'ID' }   = $arguments->{ trigger_id };
  $attributes{ 'Type' } = $self->type();
  
  my $site; 
  if (defined $arguments->{ patient }) {
    $site = $arguments->{ patient }->get_field('site');  
  } else {
    $site = $arguments->{ doctor }->get_field('site'); 
  }
  $attributes{ 'Site' } = $site;
  
  my $epoch_timestamp = ( stat( $arguments->{ pulsecheck_trigger } ) )[9];
  $attributes{ 'Timestamp' } =
      $self->convert_epoch_to_datetime($epoch_timestamp);

  $writer->startTag( 'Trigger', %attributes );

  # Add Drug Database Information
  $writer->startTag('DrugDB');
  $writer->dataElement( 'Name', $self->drug_db( $site ) );
  $writer->endTag('DrugDB');

  
  if ($self->INCLUDE_PATIENT() ) {
    my $patient = $arguments->{ patient };
    
    # Start <Patient>
    $writer->startTag('Patient');

    # <AccountNumber>
    $writer->startTag('AccountNumber');
    $writer->characters( $patient->get_field('acctnum') );
    $writer->endTag('AccountNumber');

    # <IBEX>
    $writer->startTag('IBEX');
    $writer->characters( $patient->ibex() );
    $writer->endTag('IBEX');

    # <EMPI>
    $writer->startTag('EMPI');
    $writer->characters( $patient->get_field('person') );
    $writer->endTag('EMPI');

    # <MedicalRecordNumber>
    $writer->startTag('MedicalRecordNumber');
    $writer->characters( $patient->get_field('medrec') );
    $writer->endTag('MedicalRecordNumber');

    # End <Patient>
    $writer->endTag('Patient');
  }
    
  # Add //Trigger/Data element
  if ( $self->_add_data( $writer, $arguments ) != SUCCESS() ) {
    return;
  }

  # End <Trigger>
  $writer->endTag('Trigger');

  return $xml;

}

## Method:  _init
## Purpose: Initializes object with default values
##          which are defined in DEFAULT_ARGUMENTS constant.
##
## Params:  string
## Returns: none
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

## Method:  _reset
## Purpose: Resets the errors and warnings array
## Params:  none
## Returns: none
sub _reset {
  my $self = shift;

  $self->{ errors }   = [];
  $self->{ warnings } = [];
}

## Method:  _parse_pulsecheck_trigger
## Purpose: Parse the PulseCheck trigger into separate entries.
##          Each entry represents a separate Trigger XML file.
##
## Params:  none
## Returns: none
sub _parse_pulsecheck_trigger {
  my ( $self, $arguments ) = @_;

  # Source PulseCheck trigger file
  my $fh;
  unless ( open( $fh, '<', $arguments->{ pulsecheck_trigger } ) ) {
    $self->_add_error(
      sprintf(
        ERROR_UNABLE_TO_OPEN_PULSECHECK_TRIGGER(),
        $arguments->{ pulsecheck_trigger }, $!
      )
    );
    return;
  }

  # Slurp all of file contents
  # into one entry
  local $/ = undef;
  my $string = <$fh>;
  close $fh;

  return ($string);

}

1;
