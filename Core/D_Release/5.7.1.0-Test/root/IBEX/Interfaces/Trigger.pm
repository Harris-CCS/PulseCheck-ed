## Package: IBEX::Interfaces::Trigger
##
## Purpose: Write new entry to patient's interface trigger file
##
## Methods: append_to_trigger
##          check_directory
##          create
##          file_lock
##          get_filehandle
##          get_formats
##          get_timestamp
##          get_trigger_directory
##          is_blank
##          is_interface_enabled
##          parse_trigger_xml
##          write_trigger_text
##          write_trigger_xml
##
## Tests: IBEX_Interfaces_Trigger.t
package IBEX::Interfaces::Trigger;

use strict;
use warnings;

use DBI qw{:sql_types};
use File::Path qw(make_path);
use File::Spec;
use IBEX::DB;
use IBEX::Utils;
use IBEX::Org;
use IBEX::OrgOptions;
use XML::Simple;
use Fcntl qw(:flock);
use IBEX::Time;
use Date::Format;
use Time::Local;
use XML::Writer;
use IBEX::Patient;

use constant {
  ADMIN_UPDATE => 'admin',

  # this dummy ibex number is used for admin updates;
  # in order to send admin update messages to HSF,
  # our Service Broker app requires an ibex number
  # be included in the PulseCheck trigger xml
  # since conversations are created by patient;
  # our Service Broker app stores this information
  # in the interface_events_conversations table
  # as records that relate ibex number to
  # conversation handle;
  # NOTE: as of 8/13/2015, using '11111111111111'
  # as the dummy value instead of '99999999999999';
  # doing this to avoid conflicts if core goes
  # forward with using a standard autoincrement id
  # field instead of the ibex number as patient id
  DUMMY_IBEX_FOR_ADMIN_UPDATE => '11111111111111',

  LOCK_TIMEOUT => 30,
  TRUE         => 1,
  FALSE        => 0,

  FORMAT_DB   => 2,
  FORMAT_TEXT => 1,
  FORMAT_XML  => 2,

  DISCRETE           => 'cln',
  ECODE              => 'ecd',
  EXTRANET           => 'extranet',
  FACILITY_BILLING   => 'chg',
  HIE                => 'hie',
  PHYSICIAN_BILLING  => 'bil',
  PULSEVIEW          => 'pvw',
  EMR_TEXT           => 'txt',
  MEDICATION_SERVICE_HL7   => 'medhl7',
  MEDICATION_SERVICE_IMAGE => 'medimage',

  # source application for custom triggers
  MED_SVC_CUSTOM_CODES => 'medsvc_custom_status',

  FDB_DB    => 'FDB',
  MULTUM_DB => 'MULTUM',
  MEDISPAN_DB => 'MEDISPAN',
  CAN_FDB_DB => 'FDB',

  ECTAS_USER => -1,
  INTERFACE_USER => 1,
};

# Custom trigger types used for updates in HSF i.e. option for a interface
# source application for custom triggers
use constant CUSTOM_TRIGGERS_SOURCE => {
  MED_SVC_CUSTOM_CODES() => 1,
};

# descriptions need to be prefixed with values
use constant CUSTOM_TRIGGERS_DESCRIPTION_PREFIX => {
  MED_SVC_CUSTOM_CODES() => 'Order Control (ORC-1) for - '
};

# option names need to be prefixed with values
use constant CUSTOM_TRIGGERS_OPTION_NAME_PREFIX => {
  MED_SVC_CUSTOM_CODES() => 'CustomOrderControl'
};

# option names need to be prefixed with values
use constant EVENT_ACTIONS => {
  MED_SVC_CUSTOM_CODES() => 'ADMIN_UPDATE'
};

# Interfaces that can create DB trigger files.
use constant TRIGGER_DB_INTERFACES => {
  FACILITY_BILLING()  => 1,
  EMR_TEXT() => 1,
  PHYSICIAN_BILLING() => 1,
  MEDICATION_SERVICE_HL7() => 1,
  MEDICATION_SERVICE_IMAGE() => 1,
};

# Interfaces message id path
use constant MESSAGE_ID_PATH => {
  FACILITY_BILLING()  => 'FacilityBilling',
  EMR_TEXT() => 'EMRText',
  PHYSICIAN_BILLING() => 'PhysicianBilling',
  MEDICATION_SERVICE_HL7() => 'MedicationServiceHL7',
  MEDICATION_SERVICE_IMAGE() => 'MedicationServiceImage',
};

# Trigger DB status entries
use constant TRIGGER_DB_STATUS => {
  QUEUED     => 'QUEUED',
  INCOMPLETE => 'INCOMPLETE',
};

# Used for pie_hl7_log insert_id column value
use constant INSTANCE_ID_BY_INTERFACE => {
  ADMIN_UPDATE()  => 0,
  FACILITY_BILLING()  => 200,
  EMR_TEXT()          => 300,
  PHYSICIAN_BILLING() => 400,
  MEDICATION_SERVICE_HL7()   => 500,
  MEDICATION_SERVICE_IMAGE() => 500,
};

# trigger interface type ie chg, bil, ...
use constant INTERFACE_TYPES => {
  FACILITY_BILLING()  => 'FACBIL',
  EMR_TEXT() => 'EMRTEXT',
  PHYSICIAN_BILLING() => 'PHYBIL',
  MEDICATION_SERVICE_HL7()   => 'MEDSERVICES',
  MEDICATION_SERVICE_IMAGE() => 'MEDSERVICES',
  MED_SVC_CUSTOM_CODES() => 'ADMIN_UPDATE',
};

# used to link to interface types in HSF, one update can affect multiple interfaces
use constant HSF_INTERFACE_TYPES => {
  MED_SVC_CUSTOM_CODES() => [ 'MEDICATION_SERVICES_INBOUND', 'MEDICATION_SERVICES_HL7' ]
};

# used to link to interface types in HSF
use constant HSF_UPDATE_TYPES => {
  MED_SVC_CUSTOM_CODES() => 'OPTION',
};

# needs to be moved to options
use constant HSF_TRIGGER_TYPES => {
  MED_SVC_CUSTOM_CODES()     => 'ADMIN_UPDATE',
  FACILITY_BILLING()         => 'FACILITY_BILLING',
  EMR_TEXT()                 => 'EMR_TEXT',
  PHYSICIAN_BILLING()        => 'PHYSICIAN_BILLING',
  MEDICATION_SERVICE_HL7()   => 'MEDICATION_SERVICES_HL7',
  MEDICATION_SERVICE_IMAGE() => 'MEDICATION_SERVICES_IMAGE',
};

# needs to be moved to options
use constant HSF_EVENT_TYPES => {
  MED_SVC_CUSTOM_CODES()     => 'ADMIN_UPDATE',
  FACILITY_BILLING()         => 'FACILITY_BILLING',
  EMR_TEXT()                 => 'EMR_TEXT',
  PHYSICIAN_BILLING()        => 'PHYSICIAN_BILLING',
  MEDICATION_SERVICE_HL7()   => 'MEDICATION_SERVICES',
  MEDICATION_SERVICE_IMAGE() => 'MEDICATION_SERVICES',
};

# Interfaces that can create trigger files.
use constant TRIGGER_FORMATS => {
  DISCRETE()          => IBEX::OrgOptions::TRIGGER_CLN(),
  ECODE()             => IBEX::OrgOptions::TRIGGER_ECD(),
  FACILITY_BILLING()  => IBEX::OrgOptions::TRIGGER_CHG(),
  PHYSICIAN_BILLING() => IBEX::OrgOptions::TRIGGER_BIL(),
  EMR_TEXT()          => IBEX::OrgOptions::TRIGGER_TXT(),
  MEDICATION_SERVICE_HL7()   => IBEX::OrgOptions::TRIGGER_MED_HSF(),
  MEDICATION_SERVICE_IMAGE() => IBEX::OrgOptions::TRIGGER_MED_HSF(),
};

# Interfaces that only create DB triggers, no file triggers
use constant DB_ONLY_TRIGGERS => {
  MEDICATION_SERVICE_HL7()   => 1,
  MEDICATION_SERVICE_IMAGE() => 1,
};

# Interfaces that can create trigger files.
use constant SUPPORTED_INTERFACES => {
  DISCRETE()          => 1,
  ECODE()             => 1,
  EXTRANET()          => 1,
  HIE()               => 1,
  FACILITY_BILLING()  => 1,
  PHYSICIAN_BILLING() => 1,
  PULSEVIEW()         => 1,
  EMR_TEXT()          => 1,
  MEDICATION_SERVICE_HL7()   => 1,
  MEDICATION_SERVICE_IMAGE() => 1,
};

# Interfaces that can create trigger files.
use constant INTERFACE_ORG_FIELDS => {
  ECODE()             => 'gotecode',
  EXTRANET()          => 'gotextra',
  HIE()               => 'gothie',
  FACILITY_BILLING()  => 'gotchg',
  PHYSICIAN_BILLING() => 'gotbil',
  PULSEVIEW()         => 'gotpulseview',
  EMR_TEXT()          => 'gottxt',
  MEDICATION_SERVICE_HL7()   => 'gotmeds',
  MEDICATION_SERVICE_IMAGE() => 'gotmeds',
};

use constant INTERFACE_ORG_OPTIONS =>
    { DISCRETE() => IBEX::OrgOptions::CLINICAL_INF(), };

# mime types
use constant MIME_TYPES => {
	'xml' => 'text/xml'
};

# Trigger file
use constant TRIGGER_DIRECTORIES => {
  DISCRETE()          => join( $IBEX::DIR, 'link', DISCRETE() ),
  ECODE()             => join( $IBEX::DIR, 'link', ECODE() ),
  EXTRANET()          => join( $IBEX::DIR, 'link', EXTRANET() ),
  HIE()               => join( $IBEX::DIR, 'link', HIE() ),
  FACILITY_BILLING()  => join( $IBEX::DIR, 'link', FACILITY_BILLING() ),
  PHYSICIAN_BILLING() => join( $IBEX::DIR, 'link', PHYSICIAN_BILLING() ),
  PULSEVIEW()         => join( $IBEX::DIR, 'link', PULSEVIEW() ),
  EMR_TEXT()          => join( $IBEX::DIR, 'link', EMR_TEXT() ),
};

use constant MAP_INTERFACE_SOURCE_TO_ACTION => {
  38         => 'REMOVE_FROM_ED',
  91         => 'MANUAL',
  '5a:M'     => 'MANUAL',
  92         => 'CHART_CODING',
  'digsig:A' => 'CHART_SIGNATURE',
  'digsig:D' => 'MD_SIGNATURE',
  '4c'       => 'CHART_ENTRY',
  '4q'       => 'MANUAL',
  '84'       => 'MANUAL',
};

use constant REQUIRED_CREATE_ARGUMENTS =>
    [ 'ibex', 'interface', 'userid', 'org' ];

use constant REQUIRED_CUSTOM_OPTION_ARGUMENTS =>
    [ 'source', 'name', 'value', 'sites', 'status', 'userid' ];

use constant TRIGGER_DB_COLUMNS =>
    [ 'status'           , 'ibex',
      'site'             , 'interface_type',
      'event_action'     , 'event_type',
      'complete_trigger' , 'mime_type',
      'event_user'       , 'tped_message_id'
    ];

use constant TRIGGER_DB_COLUMN_TYPES => {
    'status' => SQL_VARCHAR,
    'ibex' => SQL_CHAR,
    'site' => SQL_TINYINT,
    'interface_type' => SQL_VARCHAR,
    'event_action' => SQL_VARCHAR,
    'event_type' => SQL_VARCHAR,
    'complete_trigger' => SQL_VARCHAR,
    'mime_type' => SQL_VARCHAR,
    'event_user' => SQL_INTEGER,
    'tped_message_id' => SQL_INTEGER,
};

use constant REQUIRED_WRITE_TRIGGER_TEXT_ARGUMENTS =>
    [ 'ibex', 'interface', 'append' ];

use constant REQUIRED_WRITE_TRIGGER_XML_ARGUMENTS =>
    [ 'ibex', 'interface', 'source','userid' ];

use constant REQUIRED_MESSAGE_ID_COLUMNS =>
  [ 'patient_fname', 'patient_lname', 'path', 'site' ];

# Error messages
use constant {
  ERROR_GENERAL => "Error (%s)",
  ERROR_INTERFACE_NOT_SUPPORTED =>
      "Unable to create interface trigger.  Interface '%s' is not supported.",
  ERROR_INVALID_VALUE =>
      "Unable to create trigger missing %s",
  ERROR_CANNOT_CREATE_DIRECTORY =>
      "Unable to create interface trigger file.  Cannot create directory '%s'.",
  ERROR_INVALID_SOURCE =>
      "Unable to write interface trigger file.  Interface source '%s' is invalid.",
  ERROR_INVALID_TRIGGER_MISSING_ELEMENT =>
      "Unable to write interface trigger file.  Missing XML element %s.",
  ERROR_INVALID_XML =>
      'Unable to write interface trigger file.  Existing trigger file contains invalid XML: %s.',
  ERROR_LOG_MESSAGE_SQL_ERROR =>
      "Unable to create trigger in database table. Sql (%s) with values (%s) created error (%s).",
  ERROR_UNABLE_TO_GET_FILE_LOCK =>
      'Unable to write interface trigger file.  Unable to file lock for trigger file %s.',
  ERROR_UNABLE_TO_OPEN_TRIGGER =>
      "Unable to write interface trigger file.  Unable to read/open trigger file: %s.",
  ERROR_MISSING_ARGUMENT =>
      "Unable to create interface trigger.  Method %s is missing required argument %s.",

};

# Method:  append_to_trigger
# Purpose: Append trigger entry to existing trigger hashref.  If successful,
#          the updated trigger hashref will be return. If an error occcurs,
#          undef will be returned and an error message will populated the $error scalar
#
# Params:  trigger - trigger hashref
#          entry - trigger entry hashref
#          error - error message (passed by reference)
#
# Returns: updated trigger hashref
sub append_to_trigger {
  my ( $trigger, $entry, $error ) = @_;

  # Verify incoming trigger has correct elements
  unless ( defined $trigger->{ 'Data' } ) {
    $$error = sprintf( ERROR_INVALID_TRIGGER_MISSING_ELEMENT(), '//Data' );
    return;
  }
  unless ( defined $trigger->{ 'Data' }->{ 'InterfaceTrigger' } ) {
    $$error = sprintf(
      ERROR_INVALID_TRIGGER_MISSING_ELEMENT(),
      '//Data/InterfaceTrigger'
    );
    return;
  }

  # Append new entry
  push @{ $trigger->{ 'Data' }->{ 'InterfaceTrigger' } }, $entry;

  return $trigger;

}

# Method:  check_directory
# Purpose: Checks directory. If it exists, it returns undef.
#          If it does not exist, it will attempt to create the directory.
#          If it is unable to create the directory, it will return the error.
#
# Params:  directory path
# Returns: error message
sub check_directory {
  my $directory = shift;

  return if -d $directory;

  # Create directory
  make_path( $directory, { error => \my $error } );
  if (@$error) {
    return sprintf( ERROR_CANNOT_CREATE_DIRECTORY(), $directory );
  }

  return;
}

## Method:     convert_epoch_to_datetime
## Purpose:    Converts epoch timetamp to valid xsd:dateTime string
## Parameters: 0: epoch timestamp
##
## Returns:    xsd:dateTime string
sub convert_epoch_to_datetime {
    my ($epoch, $offset) = @_;

    unless( defined $epoch ) {
      $epoch = time();
    }

    unless (defined $offset) {
      $offset = time2str('%z', $epoch);
    }
    return sprintf ('%s%s:%s', time2str('%Y-%m-%dT%H:%M:%S', $epoch), substr($offset, 0, 3), substr($offset, 3, 2));
}

# Method:  create
# Purpose: Create or update interface trigger file according to
#          interface and action performed.  If the method fails, an
#          error message will be returned to caller.
#          On success, undef will be returned.
#
# Params:  0: hashref
#              interface - Interface type (ie bil)
#              ibex - patient's ibex
#              userid - drs.num for current user
#              source - what is requesting the trigger (ie 38, 91 ..)
# Returns: error message
sub create {
  my $args = ref $_[0] eq 'HASH' ? shift : { @_ };

  # Unpack arguments and set defaults
  foreach my $required ( @{ REQUIRED_CREATE_ARGUMENTS() } ) {
    next unless is_blank( $args->{ $required } );
    return sprintf( ERROR_MISSING_ARGUMENT(), 'create', $required );
  }

  # Interface is not supported
  return sprintf( ERROR_INTERFACE_NOT_SUPPORTED(), $args->{ interface } )
      unless ( SUPPORTED_INTERFACES()->{ $args->{ interface } } );

  # Only process if interface is enabled
  return unless is_interface_enabled( $args->{ org }, $args->{ interface } );

  my $formats = get_formats( $args->{ interface }, $args->{ org } );

  # If there is no IBEX::DB parameter create a instance
  unless( exists $args->{db} && ref $args->{db} eq 'IBEX::DB' ) {
    $args->{db} = IBEX::DB->allocate();
  }

  # are these only DB interface triggers?  No trigger files..
  if ( exists DB_ONLY_TRIGGERS()->{ lc($args->{ interface }) } ) {
      # return write_trigger_db($args);
      my $error = write_trigger_db($args);
      return $error if defined $error;
  }

  if ( $formats & FORMAT_TEXT() ) {
    my $error = write_trigger_text($args);
    return $error if defined $error;
  }

  # check to see if this is a new DB trigger in interface_events
  if ( exists  TRIGGER_DB_INTERFACES()->{ lc($args->{ interface }) } ) {
    if ( $formats & FORMAT_DB() ) {
      my $error = write_trigger_db($args);
      return $error if defined $error;
    }
  } else {
      if ( $formats & FORMAT_XML() ) {
        my $error = write_trigger_xml($args);
        return $error if defined $error;
      }
  }

  # No errors
  return;
}

# Method:  create_custom_options
# Purpose: Create custom HSF trigger to add options to HSF interfaces dynamically from PulseCheck changes
#
# Params:  0: hashref
#              source - what is requesting the trigger (ie: medsvc_custom_status, ... )
#              name - name of option
#              value - value of option
#              sites - array of site ids
#              description - description of option
#              status - active A or inactive I
#
# Returns: error message
sub create_custom_options {
  my $args = ref $_[0] eq 'HASH' ? shift : { @_ };

  # Unpack arguments and set defaults
  foreach my $required ( @{ REQUIRED_CUSTOM_OPTION_ARGUMENTS() } ) {
    next unless is_blank( $args->{ $required } );
    return sprintf( ERROR_MISSING_ARGUMENT(), 'create_custom_options', $required );
  }

  unless( exists $args->{db} && ref $args->{db} eq 'IBEX::DB' ) {
    $args->{db} = IBEX::DB->allocate();
  }

  # modify parameter description if defined
  if ( ( exists CUSTOM_TRIGGERS_DESCRIPTION_PREFIX()->{ $args->{ source } } ) && ( exists $args->{ description } ) ) {
    my $description = CUSTOM_TRIGGERS_DESCRIPTION_PREFIX()->{ $args->{ source } } . $args->{ description };
    $args->{description} = $description;
  }

  # modify parameter name if defined
  if ( ( exists CUSTOM_TRIGGERS_OPTION_NAME_PREFIX()->{ $args->{ source } } ) && ( exists $args->{ name } ) ) {
    my $name = CUSTOM_TRIGGERS_OPTION_NAME_PREFIX()->{ $args->{ source } } . $args->{ name };
    $args->{name} = $name;
  }

  return write_custom_trigger_db($args);
}

# Method:  write_custom_trigger_db
# Purpose: Create new custom trigger in interface_events table,
#
# Params:  0: Arguments hashref with the following keys:
#              db     - IBEX::DB
#              source - what is requesting the trigger (ie: medsvc_custom_status, ... )
#              name - name of option
#              value - value of option
#              sites - array of site ids
#              description - description of option
#              status - active A or inactive I
# Returns: error
sub write_custom_trigger_db {
  my $args = ref $_[0] eq 'HASH' ? shift : { @_ };

  my $patient;
  my ( $error, $trigger_status, $raw_xml) = ('','','');

  # get patient site
  my $site = $args->{'site'};

  #[ 'patient_fname', 'patient_lname', 'path', 'site' ];
  # populate message id arguments
  my $tped_message_id_args = {
    'db'              => $args->{ db },
    'interface'       => ADMIN_UPDATE(),
    'path'            => ADMIN_UPDATE(),
    'patient_fname'   => 'Admin',
    'patient_lname'   => 'Update',
    'patient_acctnum' => '',
    'patient_medrec'  => '',
    'site'            => $args->{'site'},
  };

  my $return = "";
  # iterate through all interface types
  for my $interface_type ( @ { HSF_INTERFACE_TYPES()->{ $args->{ source } } } ) {

    # get trigger ID / message id
    my $tped_message_id = get_tped_message_id( $tped_message_id_args );

    if ( $tped_message_id !~ /\d+/ ) {
      return sprintf( ERROR_GENERAL,"Unable to get unique trigger id" . $tped_message_id );
    }

    $trigger_status = TRIGGER_DB_STATUS()->{ QUEUED };

    my %trigger_xml_args = %{$args};
    $trigger_xml_args{ trigger_id } = $tped_message_id;
    $trigger_xml_args{ interface_type } = $interface_type;

    # build xml trigger
    $raw_xml = create_custom_trigger_db_xml( \%trigger_xml_args );

    # Populate new trigger entry argument values
    my $trigger_args = {};
    $trigger_args->{db}               = $args->{db};
    $trigger_args->{site}             = $site;
    $trigger_args->{status }          = $trigger_status;
    $trigger_args->{ibex }            = DUMMY_IBEX_FOR_ADMIN_UPDATE();
    $trigger_args->{interface_type}   = INTERFACE_TYPES()->{ $args->{ source } };
    $trigger_args->{event_action}     = EVENT_ACTIONS()->{ $args->{ source } };
    $trigger_args->{event_type}       = HSF_EVENT_TYPES()->{ $args->{ source } };
    $trigger_args->{complete_trigger} = $raw_xml;
    $trigger_args->{mime_type}        = MIME_TYPES()->{ xml };
    $trigger_args->{event_user}       = $args->{ userid };
    $trigger_args->{tped_message_id}  = $tped_message_id;

    $return .= create_trigger_db_insert($trigger_args);
  }

  return $return
}

# Method:  create_trigger_db_insert
# Purpose: Create new database trigger entry
#
# Params:  0: Arguments hashref with the following keys:
#		db   - IBEX::DB
#		site - patients site
#		status - QUEUED or INCOMPLETE
#		ibex - patients ibex
#		interface_type - ie FACBIL
#		event_action - MANUAL, ARCHIVE_CHART_CODING, REMOVE_FROM_ED, ORDERS
#		event_type - FACILITY_BILLING, EMR_TEXT, PHYSICIAN_BILLING
#		complete_trigger - Full XML trigger
#		mime_type - text/plain, text/xml
#		event_user - User drs num performing action
#		tped_message_id - TPED log entry also trigger ID attribute value
sub create_trigger_db_insert {
  my $args = ref $_[0] eq 'HASH' ? shift : { @_ };

  # set db handle
  my $db = $args->{'db'};

  my @vals = map { {'name' => $_, 'value' => $args->{$_}, 'type' => TRIGGER_DB_COLUMN_TYPES->{$_}} } @{ TRIGGER_DB_COLUMNS() };

  my $sp = 'pc_interface_trigger_create';
  my $result = $db->execute_sp($sp, \@vals);

  if ( $db->error() ) {
    return sprintf(
      ERROR_LOG_MESSAGE_SQL_ERROR(),
      $sp, join( ',', map { qq[$_->{'name'}=$_->{'value'}] } @vals ), $db->error()
    );
  }

  return;
}

# Method:  create_trigger_db_xml
# Purpose: Create new XML trigger content
#
# Params:  0: Arguments hashref with the following keys:
#               event_action - CHART_CODING, ARCHIVE_CHART_CODING, MANUAL, ...
#               source       - Trigger source (ie 38, 91 etc...)
#               userid       - User ID
#               ibex         - patient's IBEX
#               interface    - interface name (ie bil, chg)
#		trigger_id   - pie_hl7_log message_id
#		patient      - IBEX::Patient
#		drug_db      - Drug database name
#		data         - If defined populate <Data/> section
#
# Returns: error
sub create_trigger_db_xml {
  my $args = ref $_[0] eq 'HASH' ? shift : { @_ };

  my $drs = IBEX::Drs->new( $args->{ 'userid' } );

  my $drs_fields = $drs->get_all_fields();

  # Create XML
  my $xml;
  my $writer = XML::Writer->new( OUTPUT => \$xml, UNSAFE => 1 );
  #$writer->xmlDecl('ISO-8859-1'); #creates database insert error

  # Start <Trigger>
  my %attributes;
  $attributes{ 'ID' }   = $args->{ trigger_id };
  $attributes{ 'Type' } = HSF_TRIGGER_TYPES()->{ $args->{ interface } };
  $attributes{ 'Site' } = $args->{ patient }->get_field('site');
  my $timestamp = convert_epoch_to_datetime();
  $attributes{ 'Timestamp' } = $timestamp;

  $writer->startTag( 'Trigger', %attributes );

  # Add Drug Database Information
  $writer->startTag('DrugDB');
  $writer->dataElement( 'Name', $args->{ drug_db } );
  $writer->endTag('DrugDB');

  my $patient = $args->{ patient };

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

  # Create <Data/> section
  $writer->startTag('Data');

  # If $args->{ data } defined add XML to <Data/> section
  if ( exists $args->{ data } && $args->{ data } =~ /^\<.*\>$/m ) {
    $writer->raw( $args->{ data } );
  } else {
    # Data attributes
    my %data_attributes;
    $data_attributes{'Action'}    = $args->{ event_action };
    $data_attributes{'Timestamp'} = $timestamp;
    $data_attributes{'UserID'}    = $args->{ userid };
    $data_attributes{'UserFirstName'} = $drs_fields->{ 'first' };
    $data_attributes{'UserLastName'}    = $drs_fields->{ 'last' };
    $data_attributes{'DEA'}    = $drs_fields->{ 'dea' };
    $data_attributes{'NPI'}    = $drs_fields->{ 'npi' };
    $data_attributes{'HospID'}    = $drs_fields->{ 'hospid' };
    $data_attributes{'SecondID'}    = $drs_fields->{ 'hospid2' };
    $data_attributes{'UserRole'}    = $drs_fields->{ 'type' };

    # Add //Trigger/Data element
    $writer->startTag('InterfaceTrigger',%data_attributes);
    $writer->endTag('InterfaceTrigger');
  }

  # end <Data/> tag
  $writer->endTag('Data');

  # End <Trigger>
  $writer->endTag('Trigger');

  return $xml;
}

# Method:  create_custom_trigger_db_xml
# Purpose: Create new custom XML trigger content
#
# Params:  0: Arguments hashref with the following keys:
#               source    - interface name ( ie: admin )
#		trigger_id   - pie_hl7_log message_id
#		site   - users site id
#		sites   - list of site ids to update
#		name   - name of option
#		description   - description of option
#		value   - value of option
#		userid   - users id
#
# Returns: xml string
sub create_custom_trigger_db_xml {
  my $args = ref $_[0] eq 'HASH' ? shift : { @_ };

  # Create XML
  my $xml;
  my $writer = XML::Writer->new( OUTPUT => \$xml, UNSAFE => 1 );

  # create root tag attributes
  my %attributes;
  $attributes{ 'ID' }   = $args->{ trigger_id };
  $attributes{ 'Type' } = HSF_TRIGGER_TYPES()->{ $args->{ source } };
  $attributes{ 'Site' } = $args->{ 'site' };
  $attributes{ 'Timestamp' } = convert_epoch_to_datetime();

  # Start <Trigger>
  $writer->startTag( 'Trigger', %attributes );

  # Add Drug Database Information
  $writer->startTag('DrugDB');
  $writer->endTag('DrugDB');

  # Start <Patient>
  $writer->startTag('Patient');
    # <AccountNumber>
    $writer->startTag('AccountNumber');
    $writer->endTag('AccountNumber');

    # <IBEX>
    # our Service Broker app sends messages by patient;
    # since there is no patient associated with an admin update,
    # use a dummy ibex number for our Service Broker app to
    # associate with the conversation handle in
    # interface_events_conversations table
    $writer->startTag('IBEX');
  	$writer->characters( DUMMY_IBEX_FOR_ADMIN_UPDATE() );
    $writer->endTag('IBEX');

    # <EMPI>
    $writer->startTag('EMPI');
    $writer->endTag('EMPI');

    # <MedicalRecordNumber>
    $writer->startTag('MedicalRecordNumber');
    $writer->endTag('MedicalRecordNumber');

   # End <Patient>
  $writer->endTag('Patient');

  # Create <Data/> section
  $writer->startTag('Data');
    # build data elements dynamically
    _build_data($args,$writer);
  # end <Data/> tag
  $writer->endTag('Data');

  # End <Trigger>
  $writer->endTag('Trigger');

  return $xml;
}


# Method: _build_data
# Purpose: Creates <Data/> elements dynamically depending on source
#
# No Return
#
sub _build_data {
  my ($args,$writer) = @_;

  if ( $args->{'source'} == MED_SVC_CUSTOM_CODES() ) {
    my %attributes;
    $attributes{ 'Type' } = HSF_UPDATE_TYPES()->{ $args->{ source } };

    # this is a med svc custom code option update
    $writer->startTag('Update',%attributes);
      # create site id list
      $writer->startTag('Sites');
      for my $site_id ( @{$args->{'sites'}}) {
        $writer->startTag('ID');
        $writer->characters( $site_id );
        $writer->endTag('ID');
      }
      $writer->endTag('Sites');

      # create status
      $writer->startTag('Status');
      $writer->characters( $args->{'status'} );
      $writer->endTag('Status');

      # create interface type
      $writer->startTag('InterfaceType');
      $writer->characters( $args->{'interface_type'} );
      $writer->endTag('InterfaceType');

      # create option name
      $writer->startTag('OptionName');
      $writer->characters( $args->{'name'} );
      $writer->endTag('OptionName');

      # create option description
      $writer->startTag('OptionDescription');
      $writer->characters( $args->{'description'} );
      $writer->endTag('OptionDescription');

      # create option value
      $writer->startTag('OptionValue');
      $writer->characters( $args->{'value'} );
      $writer->endTag('OptionValue');

    $writer->endTag('Update');
  }

}

# Method:  drug_db
# Purpose: Return which drug database a site uses
# Params:  0: site - Patients PulseCheck site ID
# Returns: drug database name (MULTUM/FDB)
sub drug_db {
  my $site = shift;

  unless (defined $site) {
    return sprintf( ERROR_GENERAL,"Unable to get_org.  No site defined.");
  }

  my $vendor = IBEX::Org->new( $site )->org_options()->get_option(IBEX::OrgOptions::DRUG_DB_VENDOR);
  if ( $vendor eq IBEX::OrgOptions::FDB )
  {
    return FDB_DB();
  } elsif ( $vendor eq IBEX::OrgOptions::MULTUM ) {
    return MULTUM_DB();
  }
  elsif ( $vendor eq IBEX::OrgOptions::CAN_FDB() ) {
    return CAN_FDB_DB();
  }
  elsif ( $vendor eq IBEX::OrgOptions::MEDISPAN() ) {
    return MEDISPAN_DB();
  }

  return sprintf(ERROR_GENERAL,"Unknown Drug DB Vendor: $vendor");
}

# Method:  file_lock
# Purpose: Gets file lock for filehandle.  If it is unable to get
#          a lock and exceeds the timeout, it will return FAILURE.
#
# Params:  fh - filehandle
#
# Returns: boolean
sub file_lock {
  my $fh = shift;

  # Wait for file lock
  my $timeout = 0;
  while ( !flock( $fh, LOCK_EX() | LOCK_NB() ) ) {
    sleep 1;
    if ( ++$timeout >= LOCK_TIMEOUT() ) {
      close($fh);
      return FALSE();
    }
  }

  return TRUE();
}

# Method:  get_tped_message_id
# Purpose: Create new pie_hl7_log entry and return message id
#
# Params:  0: Arguments hashref with the following keys:
#               db              - IBEX::DB
#               interface       - ie chg, bil, ...
#               site            - patients site
#		path            - instance path ie FacilityBilling, ...
#		patient_fname   - patients first name
#		patient_lname   - patients last name
# returns integer
#
sub get_tped_message_id {
  my $args = ref $_[0] eq 'HASH' ? shift : { @_ };

  # set db handle
  my $db = $args->{'db'};

  foreach my $required ( @{ REQUIRED_MESSAGE_ID_COLUMNS() } ) {
    next unless is_blank( $args->{ $required } );
    return sprintf( ERROR_MISSING_ARGUMENT(), 'get_tped_message_id', $required );
  }

  # addtional columns
  my $add_columns = [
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
  $args->{ instance_id }       = INSTANCE_ID_BY_INTERFACE()->{ $args->{ interface } };
  $args->{ received_datetime } = IBEX::Time::timestamp(time());
  $args->{ received_hour }     = substr($args->{ received_datetime },8,2);
  $args->{ received_date }     = substr($args->{ received_datetime },0,8);

  my @vals;
  map { push(@vals,$args->{$_}) } @{ REQUIRED_MESSAGE_ID_COLUMNS() }, @{$add_columns};
  my $tped_message_id = $db->select_row( $insert, @vals )->{ message_id };
  if ( $db->error() ) {
    return sprintf(
      ERROR_LOG_MESSAGE_SQL_ERROR(),
      $insert, join( ',', @vals ), $db->error()
    );
  }

  # no error then return tped_message_id aka trigger_id
  return $tped_message_id;
}

# Method:     get_timestamp
# Purpose:    Returns current time as a xsd:dateTime string
# Parameters: None
#
# Returns:    xsd:dateTime string
sub get_timestamp {
  my $epoch = time();
  my $offset = time2str( '%z', $epoch );

  return sprintf( '%s%s:%s',
    time2str( '%Y-%m-%dT%H:%M:%S', $epoch ),
    substr( $offset, 0, 3 ),
    substr( $offset, 3, 2 ) );
}

# Method:  get_trigger_directory
# Purpose: Get trigger directory for interface
#
# Params:  interface
# Returns: directory path
sub get_trigger_directory {
  my ( $interface, @sub_directories ) = @_;

  @sub_directories = () unless @sub_directories;
  return File::Spec->canonpath(
    join( $IBEX::DIR,
      IBEX::Utils::get_root(), TRIGGER_DIRECTORIES()->{ $interface },
      @sub_directories )
  );
}

# Method:  is_blank
# Purpose: Return true if a scalar is not defined or
#          contains only non-whitespace
#
# Params:  string
# Returns: boolean
sub is_blank {
  my $value = shift;

  return TRUE() unless defined $value;
  return TRUE() unless $value =~ /\S/;

  return FALSE();
}

# Method:  is_interface_enabled
# Purpose: Queries IBEX:Org options to check if
#          interface is enabled.
#
# Params:  0: IBEX:Org options
#          1: interface name (ie bil, chg)
# Returns: boolean
sub is_interface_enabled {
  my ( $org, $interface ) = @_;

  if ( defined INTERFACE_ORG_FIELDS()->{ $interface  } ) {
    return 1
        if ( $org->get_field( INTERFACE_ORG_FIELDS()->{ $interface  } ) ne
      IBEX::OrgOptions::NO );
  }
  elsif ( defined INTERFACE_ORG_OPTIONS()->{ $interface  } ) {
    return 1
        if ( $org->get_org_option( INTERFACE_ORG_OPTIONS()->{ $interface } ) ne
      IBEX::OrgOptions::NO );
  }

  return;

}

# Method:  parse_trigger_xml
# Purpose: Reads existing trigger file and converts
#          it to an XML::Simple hashref.  If an error, occcurs
#          the $error variable will be populated with an error message.
#
# Params:  fh - trigger filehandle
#          error - error message (passed by reference)
#
# Returns: trigger hashref
sub parse_trigger_xml {
  my ( $fh, $error ) = @_;

  # Move to the beginning file
  seek( $fh, 0, 0 );

  my $parser = new XML::Simple(
    'KeyAttr'       => '',
    'KeepRoot'      => 1,
    'ForceArray'    => ['InterfaceTrigger'],
    'SuppressEmpty' => 1,
  );

  # Parse XML and return hashref
  my $trigger;
  eval { $trigger = $parser->XMLin($fh); };
  if ($@) {
    $$error = sprintf( ERROR_INVALID_XML(), $@ );
    return;
  }

  return $trigger;

}

# Method:  get_filehandle
# Purpose: Open filehandle to file.  On success it will return the
#          open filehandle.  On error, the $error scalar will be
#          populated with an error.
#
# Params:  0: filename
#          1: mode (ie '<', '>')
#          2: reference to error scalar
# Returns: filehandle
sub get_filehandle {
  my ( $filename, $mode, $error ) = @_;

  # Open filehandle with mode +> which
  my $fh;
  unless ( open( $fh, $mode, $filename ) ) {
    $$error = sprintf( ERROR_UNABLE_TO_OPEN_TRIGGER(), $! );
    return;
  }
  unless ( file_lock($fh) ) {
    close($fh);
    $$error = ERROR_UNABLE_TO_GET_FILE_LOCK();
    return;
  }

  return $fh;

}

# Method:  get_formats
# Purpose: Retrieves what formats to populate when a
#          trigger is created
#
# Params:  0: interface - interface name (ie bil, chg)
#          1: IBEX::Org
#
# Returns: error
sub get_formats {
  my ( $interface, $org ) = @_;

  my $format = 0;
  if ( defined TRIGGER_FORMATS()->{ $interface } ) {
   my $t = TRIGGER_FORMATS()->{ $interface } ;
    my $option = $org->get_org_option( TRIGGER_FORMATS()->{ $interface } );
    if ( $option eq IBEX::OrgOptions::TRIGGER_TEXT() ) {
      $format = FORMAT_TEXT();
    }
    elsif ( $option eq IBEX::OrgOptions::TRIGGER_DB() ) {
      $format = FORMAT_DB();
    }
    elsif ( $option eq IBEX::OrgOptions::TRIGGER_XML() ) {
      $format = FORMAT_XML();
    }
    elsif ( $option eq IBEX::OrgOptions::TRIGGER_BOTH() ) {
      $format = FORMAT_XML() + FORMAT_TEXT();
    }
  } else {
    $format = FORMAT_TEXT();
  }

  return $format;
}

# Method:  write_trigger_db
# Purpose: Create new trigger in interface_events table,
#          On success, it returns undef. If an error occurs,
#          the method will return the error message.
#          status - Queued
#          ibex - patients ibex
#          site - patients site
#          interface_type - i.e. bil, chg, ...
#          event_source - source that created trigger ie 38, 91, etc...
#          event_type -
#          complete_trigger - full XML trigger
#          mime_type - mimeType of complete_trigger
#          event_user - user who created trigger
#
# Params:  0: Arguments hashref with the following keys:
#               archive - OPT boolean true if patient was from archive
#               db     - IBEX::DB
#               source - Trigger source (ie 38, 91 etc...)
#               userid - User ID
#               ibex - patient's IBEX
#               interface - interface name (ie bil, chg)
# Returns: error
sub write_trigger_db {
  my $args = ref $_[0] eq 'HASH' ? shift : { @_ };

  # Unpack arguments and set defaults
  foreach my $required ( @{ REQUIRED_WRITE_TRIGGER_XML_ARGUMENTS() } ) {
    next unless is_blank( $args->{ $required } );
    return sprintf( ERROR_MISSING_ARGUMENT(), 'write_trigger_db', $required );
  }
  # Verify source valid
  return sprintf( ERROR_INVALID_SOURCE(), $args->{ source } )
      unless defined MAP_INTERFACE_SOURCE_TO_ACTION()->{ $args->{ source } };

  # create patient object and validate acctnum, medrec
  my $patient = IBEX::Patient->new( { 'ibex'=>$args->{ ibex },'user'=>$args->{ userid } } );

  my ( $error, $trigger_status, $raw_xml) = ('','','');

  if ( ref $patient eq 'IBEX::Patient' ) {
    if (  is_blank( $patient->get_field('acctnum') ) ) {
      $error .= sprintf( ERROR_INVALID_VALUE, 'patient account number');
    }
    if ( is_blank( $patient->get_field('medrec') ) ) {
      $error .= sprintf( ERROR_INVALID_VALUE, 'patient medical record number');
    }
  }

  # determine event action and account for chart_coding vs archive_chart_coding
  my $event_action;
  if (  exists $args->{ archive }  && $args->{ archive } && MAP_INTERFACE_SOURCE_TO_ACTION()->{ $args->{ source } } =~ /CHART_CODING/ ) {
    $event_action = 'ARCHIVE_' . MAP_INTERFACE_SOURCE_TO_ACTION()->{ $args->{ source } };
  } else {
    $event_action =  MAP_INTERFACE_SOURCE_TO_ACTION()->{ $args->{ source } };
  }

  # get patient site
  my $site = $patient->get_field('site');

  # populate message id arguments
  my $tped_message_id_args = {
    'db'              => $args->{ db },
    'interface'       => $args->{ interface },
    'path'            => MESSAGE_ID_PATH()->{ $args->{ interface } },
    'patient_fname'   => $patient->get_field('fname'),
    'patient_lname'   => $patient->get_field('lname'),
    'patient_acctnum' => $patient->get_field('acctnum'),
    'patient_medrec'  => $patient->get_field('medrec'),
    'site'            => $site,
  };

  # get trigger ID / message id
  my $tped_message_id = get_tped_message_id( $tped_message_id_args );

  if ( $tped_message_id !~ /\d+/ ) {
    return sprintf( ERROR_GENERAL,"Unable to get unique trigger id" . $tped_message_id );
  }

  # Decide which status to assign to XML trigger
  if ( $error ) {
    # at this point the only possible error is that patient is missing acctnum and/or medrec;
    # set the status of the record we'll insert in the interface_events table to INCOMPLETE
    # but still create the trigger xml
    $trigger_status = TRIGGER_DB_STATUS()->{ INCOMPLETE };
  } else {
    $trigger_status = TRIGGER_DB_STATUS()->{ QUEUED };
  }

  my %trigger_xml_args = %{$args};
  $trigger_xml_args{ event_action } = $event_action;
  $trigger_xml_args{ trigger_id }   = $tped_message_id;
  $trigger_xml_args{ patient }      = $patient;
  $trigger_xml_args{ drug_db }      = drug_db( $site );

  $raw_xml = create_trigger_db_xml( \%trigger_xml_args );

  # Populate new trigger entry argument values
  my $trigger_args = {};
  $trigger_args->{db}               = $args->{db};
  $trigger_args->{site}             = $site;
  $trigger_args->{status }          = $trigger_status;
  $trigger_args->{ibex }            = $patient->ibex();
  $trigger_args->{interface_type}   = INTERFACE_TYPES()->{ $args->{interface} };
  $trigger_args->{event_action}     = $event_action;
  $trigger_args->{event_type}       = HSF_EVENT_TYPES()->{ $args->{ interface } };
  $trigger_args->{complete_trigger} = $raw_xml;
  $trigger_args->{mime_type}        = MIME_TYPES()->{ xml };
  $trigger_args->{event_user}       = $args->{ userid };
  $trigger_args->{tped_message_id}  = $tped_message_id;

  return create_trigger_db_insert($trigger_args);
}

# Method:  write_trigger_text
# Purpose: Create text trigger file with new entry.  If an existing trigger
#          file exists, it will append to the file if the argument append is set to 1.
#          On success, it returns undef. If an error occurs, the method will
#          return the error message.
#
# Params:  0: Arguments hashref with the following keys:
#               append - Append to file (default: 0)
#               userid - User ID
#               ibex   - patient's IBEX
#               interface - interface name (ie bil, chg)
#               text      - Text to add to trigger file
#               site      - patient's site
# Returns: error
sub write_trigger_text {
  my $args = ref $_[0] eq 'HASH' ? shift : { @_ };

  # Set default append to false.
  $args->{ append } = 0 unless defined $args->{ append };

  # Unpack arguments and set defaults
  foreach my $required ( @{ REQUIRED_WRITE_TRIGGER_TEXT_ARGUMENTS() } ) {
    next unless is_blank( $args->{ $required } );
    return sprintf( ERROR_MISSING_ARGUMENT(), 'write_trigger_text', $required );
  }

  # For HIE interface, site is required because trigger files are stored by site
  if ($args->{ interface } eq HIE() && ! defined  $args->{ site }) {
    return sprintf( ERROR_MISSING_ARGUMENT(), 'write_trigger_text', 'site' );
  }

  # Get trigger directory
  my $directory = get_trigger_directory( $args->{ interface },
    $args->{ interface } eq HIE() ? $args->{ site } : () );
  my $error = check_directory($directory);
  if ( defined $error ) {
    return $error;
  }

  # Write Trigger File
  my $filename = File::Spec->canonpath( join( $IBEX::DIR, $directory, $args->{ ibex } ) );
  my $mode = $args->{ append } ? '+>>' : '>';
  my $fh = get_filehandle( $filename, $mode, \$error );
  return $error unless defined $fh;

  # If defined, write any text or source to file
  if (defined $args->{ text } ) {
    print $fh $args->{ text };
  }
  elsif (defined $args->{ source } ) {
    print $fh $args->{ source };
  }

  # Remove lock and close filehandle
  flock( $fh, LOCK_UN );
  close($fh);

  return;

}

# Method:  write_trigger_xml
# Purpose: Create XML trigger file with new entry.  If an existing trigger
#          file exists, it will append the new entry to <Data> elements.  On success,
#          it returns undef. If an error occurs, the method will
#          return the error message.
#
# Params:  0: Arguments hashref with the following keys:
#               source - Trigger source (ie 38, 91 etc...)
#               userid - User ID
#               ibex - patient's IBEX
#               interface - interface name (ie bil, chg)
# Returns: error
sub write_trigger_xml {
  my $args = ref $_[0] eq 'HASH' ? shift : { @_ };

  # Unpack arguments and set defaults
  foreach my $required ( @{ REQUIRED_WRITE_TRIGGER_XML_ARGUMENTS() } ) {
    next unless is_blank( $args->{ $required } );
    return sprintf( ERROR_MISSING_ARGUMENT(), 'write_trigger_xml', $required );
  }

  # Verify source valid
  return sprintf( ERROR_INVALID_SOURCE(), $args->{ source } )
      unless defined MAP_INTERFACE_SOURCE_TO_ACTION()->{ $args->{ source } };

  # Create new trigger entry
  my $entry = {
    'Timestamp' => get_timestamp(),
    'Action'    => MAP_INTERFACE_SOURCE_TO_ACTION()->{ $args->{ source } },
    'UserID'    => $args->{ userid },
  };

  # Get trigger directory
  my $directory = get_trigger_directory( $args->{ interface }, 'xml' );
  my $error     = check_directory($directory);
  if ( defined $error ) {
    return $error;
  }

  # Get trigger filename
  my $filename = File::Spec->canonpath( join( $IBEX::DIR, $directory, $args->{ ibex } . '.xml') );
  my $fh = get_filehandle( $filename, '+>>', \$error );
  return $error unless defined $fh;

  # Either create new trigger file or append entry
  # to existing file.
  my $trigger = { 'Data' => { 'InterfaceTrigger' => [] } };
  if ( -s $filename ) {

    # Read existing trigger file and convert to hashref
    $trigger = parse_trigger_xml( $fh, \$error );
    unless ( defined $trigger ) {
      return $error;
    }

  }

  # Append new entry to hashref
  $trigger = append_to_trigger( $trigger, $entry, \$error );
  if ( defined $error ) {
    return $error;
  }

  # Convert trigger to XML
  my $xml = XMLout( $trigger, KeepRoot => 1 );

  # Clear contents of file and write new XML
  truncate( $fh, 0 );
  print $fh $xml;

  # Unlock and close filehandle
  flock( $fh, LOCK_UN );
  close($fh);


  return;

}

1;
