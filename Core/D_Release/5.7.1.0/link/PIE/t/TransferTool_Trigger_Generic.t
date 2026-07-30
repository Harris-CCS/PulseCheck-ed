#!/usr/bin/perl
use strict;

use Test::More tests => 91;
use Test::Exception;
use File::Temp qw/ tempfile /;

# Add link\pie\modules and ibex\root\t to program
use lib '..\..\..\root\t';
use lib '..\..\..\root';

use IBEX::DB;
use IBEX::Patient;

use TestMethods;
use TransferTool::Constants qw(:all);

use constant DEFAULT_ARGUMENTS => {
  alias    => undef,
  instance => undef,
  logger   => undef,
  'type'   => undef,
  'db'     => undef
};

use constant TEST_ARGUMENTS => {
  alias    => 'test',
  instance => 255,
  logger   => undef,
  'type'   => 'TRIAGE',
  'db'     => undef,
};

use_ok('TransferTool::Logger');
use_ok('TransferTool::Trigger::Generic');

my $generic;
lives_ok { $generic = TransferTool::Trigger::Generic->new() }
'Constructor - No Arguments';
isa_ok( $generic, 'TransferTool::Trigger::Generic' );

# --- Verify default arguments are populated
my %defaults = %{ DEFAULT_ARGUMENTS() };
foreach my $key ( keys %defaults ) {
  is(
    $generic->$key(),
    $defaults{ $key },
    "Verifying default value of $key is correct"
  );
}

# --- Verify db must be IBEX::DB
dies_ok { $generic->db($generic) }
'Verify Generic::db() only accepts IBEX:DB';
dies_ok { $generic->logger($generic) }
'Verify logger() only accepts TransferTool::Logger';
dies_ok { $generic->instance('one') }
'Verify instance() only accepts integers';

# --- Verify getters/setters
my %arguments = %{ TEST_ARGUMENTS() };
$arguments{ db } = IBEX::DB->create();
lives_ok {
  $arguments{ logger } =
      TransferTool::Logger->new( 'db', IBEX::DB->create('touchpoint') );
}
'Creating TransferTool::Logger object';
foreach my $key ( keys %arguments ) {
  lives_ok { $generic->$key( $arguments{ $key } ) }
  "Verifying Generic::$key setter";
  is( $generic->$key(), $arguments{ $key },
    "Verifying Generic::$key getter" );
}

# --- Verify arguments passed to constructor as hash are populated
lives_ok { $generic = TransferTool::Trigger::Generic->new(%arguments) }
'Constructor - Arguments (hash)';
isa_ok( $generic, 'TransferTool::Trigger::Generic' );
foreach my $key ( keys %arguments ) {
  lives_ok { $generic->$key( $arguments{ $key } ) }
  "Verifying Generic::$key setter";
  is( $generic->$key(), $arguments{ $key },
    "Verifying Generic::$key getter" );
}

# --- Verify arguments passed to constructor hashref are populated
lives_ok { $generic = TransferTool::Trigger::Generic->new( \%arguments ) }
'Constructor - Arguments (hashref)';
isa_ok( $generic, 'TransferTool::Trigger::Generic' );
foreach my $key ( keys %arguments ) {
  lives_ok { $generic->$key( $arguments{ $key } ) }
  "Verifying Generic::$key setter";
  is( $generic->$key(), $arguments{ $key },
    "Verifying Generic::$key getter" );
}

# --- Verify _add_errors does lazy initialization with errors
is_deeply( [], $generic->errors(), 'Checking errors' );
lives_ok { $generic->_add_error("something bad happened") }
'Verify _add_errors does lazy initialization with error';
is_deeply( ["something bad happened"],
  $generic->errors(), 'Checking error returned.' );

# --- Verify _add_errors does lazy initialization with warnings
is_deeply( [], $generic->warnings(), 'Checking warnings' );
lives_ok { $generic->_add_warning("something bad may have happened") }
'Verify _add_errors does lazy initialization with error';
is_deeply( ["something bad may have happened"],
  $generic->warnings(), 'Checking warning returned.' );

# --- Verify convert fails when no trigger file is provided
my $xml = '<root></root>';
lives_ok { $xml = $generic->convert() }
'Calling Generic::convert without trigger id';
is( $xml, undef, "Verifying Generic::convert return undef" );
is_deeply( [ TransferTool::Trigger::Generic::ERROR_MISSING_MESSAGE_ID() ],
  $generic->errors(), 'Checking error returned.' );

# --- Verify convert fails when no trigger file is provided
my $xml = '<root></root>';
lives_ok { $xml = $generic->convert( message_id => 'abcd' ) }
'Calling Generic::convert with invalid trigger id';
is( $xml, undef, "Verifying Generic::convert return undef" );
is_deeply(
  [ sprintf(
      TransferTool::Trigger::Generic::ERROR_INVALID_MESSAGE_ID(),
      'abcd'
    )
  ],
  $generic->errors(),
  'Checking error returned.'
);

# --- Create message_id
my $message_id;
my $patient = get_test_patient( { site => 1 } ); #get_test_site()
lives_ok{ $message_id = create_message_id(\%arguments, $patient) } 'Creating new message_id';

# --- Verify convert fails when no trigger file is provided
my $xml = '<root></root>';
lives_ok { $xml = $generic->convert( message_id => $message_id ) }
'Calling Generic::convert without trigger file';
is( $xml, undef, "Verifying Generic::convert return undef" );
is_deeply( [ TransferTool::Trigger::Generic::ERROR_MISSING_PULSECHECK_TRIGGER() ],
  $generic->errors(), 'Checking error returned.' );

# --- Verify convert fails when invalid trigger file is provided
$xml = '<root></root>';
lives_ok {
  $xml =
      $generic->convert( message_id => $message_id, pulsecheck_trigger => 'c:\invalid\path' );
}
'Calling Generic::convert with invalid pulsecheck file';
is( $xml, undef, "Verifying Generic::convert return undef" );
is_deeply(
  [ sprintf(
      TransferTool::Trigger::Generic::ERROR_INVALID_PULSECHECK_TRIGGER(),
      'c:\invalid\path'
    )
  ],
  $generic->errors(),
  'Checking error returned.'
);

# --- Verify convert fails when on IBEX::Patient is not defined
$xml = '<root></root>';
lives_ok {
  $xml = $generic->convert(
    message_id => $message_id,
    pulsecheck_trigger    => valid_pulsecheck_trigger()
  );
}
'Calling Generic::convert with no IBEX::Patient';
is( $xml, undef, "Verifying Generic::convert return undef" );
is_deeply( [ TransferTool::Trigger::Generic::ERROR_MISSING_PATIENT_OBJECT() ],
  $generic->errors(), 'Checking error returned.' );

# --- Verify convert fails when invalid object is passed as patient
$xml = '<root></root>';
lives_ok {
  $xml = $generic->convert(
    message_id => $message_id,
    pulsecheck_trigger => valid_pulsecheck_trigger(),
    patient    => $generic
  );
}
'Calling Generic::convert with invalid IBEX::Patient object';
is( $xml, undef, "Verifying Generic::convert return undef" );
is_deeply(
  [ sprintf(
      TransferTool::Trigger::Generic::ERROR_INVALID_PATIENT_OBJECT(),
      'TransferTool::Trigger::Generic'
    )
  ],
  $generic->errors(),
  'Checking error returned.'
);

# --- Verify convert fails when valid arguments are passed
$xml = '<root></root>';
lives_ok {
  $xml = $generic->convert(
    message_id => $message_id,
    pulsecheck_trigger => valid_pulsecheck_trigger(),
    patient    => IBEX::Patient->new()
  );
}
'Calling Generic::convert with IBEX::Patient with no IBEX loaded.';
is( $xml, undef, "Verifying Generic::convert return undef" );
is_deeply(
  [ sprintf(
      TransferTool::Trigger::Generic::ERROR_INVALID_PATIENT_OBJECT_NO_IBEX(),
      'TransferTool::Trigger::Generic'
    )
  ],
  $generic->errors(),
  'Checking error returned.'
);

# --- Verify convert fails when valid arguments are passed
$xml = '<root></root>';
my $invalid_patient = IBEX::Patient->new();
$invalid_patient->ibex('1234');
lives_ok {
  $xml = $generic->convert(
    message_id => $message_id,
    pulsecheck_trigger     => valid_pulsecheck_trigger(),
    patient    => $invalid_patient
  );
}
'Calling Generic::convert with IBEX::Patient with invalid IBEX number.';
is( $xml, undef, "Verifying Generic::convert return undef" );
is_deeply(
  [ sprintf(
      TransferTool::Trigger::Generic::ERROR_INVALID_PATIENT_OBJECT_NO_IBEX(),
      'TransferTool::Trigger::Generic'
    )
  ],
  $generic->errors(),
  'Checking error returned.'
);

# --- Verify convert is successful when valid arguments are passed
lives_ok {
  $xml = $generic->convert(
    message_id => $message_id,
    pulsecheck_trigger => valid_pulsecheck_trigger(),
    patient    => $patient
  );
}
'Calling Generic::convert with valid arguments';
is( ref($xml), 'HASH', 'Generic::convert returned hashref' );
is_deeply( [], $generic->errors(), 'Checking no error returned.' );

# --- Verify convert is successful when empty file is passed.
# Certain PulseCheck Trigger files are empty (UPDATE_STAFF_INFORMATION)
lives_ok {
  $xml = $generic->convert(
    message_id => $message_id,
    pulsecheck_trigger     => blank_pulsecheck_trigger(),
    patient    => $patient
  );
}
'Calling Generic::convert with valid arguments';
is( ref($xml), 'HASH', 'Generic::convert returned hashref' );
is_deeply( [], $generic->errors(), 'Checking no error returned.' );

# --- Verify convert is successful when empty file is passed.
# Certain PulseCheck Trigger files are empty (UPDATE_STAFF_INFORMATION)
lives_ok {
  $xml = $generic->convert(
    message_id => $message_id,
    pulsecheck_trigger     => valid_pulsecheck_trigger_no_userid(),
    patient    => $patient
  );
}
'Calling Generic::convert with valid arguments';
is( ref($xml), 'HASH', 'Generic::convert returned hashref' );
is_deeply( [], $generic->errors(), 'Checking no error returned.' );

# --- Create Message ID
my $clone_message_id;
dies_ok { $clone_message_id = $generic->_clone_message_id( '9876987698769876' ) } ' Calling generic::_create_message_id()';

lives_ok { $clone_message_id = $generic->_clone_message_id( $message_id ) } ' Calling generic::_create_message_id()';
my $result;
lives_ok {
  $result = $arguments{ db }->select_row(
    'select site, path, instance_id, patient_fname, patient_lname, patient_mname, patient_medrec, patient_acctnum, patient_dob from touchpoint..pie_hl7_log where message_id = ?',
    $clone_message_id
  );
}
'Retrieve message id info from pie_hl7_log';
is_deeply(
  { 'instance_id'     => $arguments{ instance },
    'patient_lname'   => $patient->get_field('lname'),
    'patient_fname'   => $patient->get_field('fname'),
    'path'            => $arguments{ alias },
    'patient_dob'     => $patient->get_field('dob'),
    'patient_medrec'  => $patient->get_field('medrec'),
    'patient_mname'   => $patient->get_field('mname'),
    'patient_acctnum' => $patient->get_field('acctnum'),
    'site'            => $patient->get_field('site'),
  },
  $result,
  'Comparing values from create_message_id'
);

sub valid_pulsecheck_trigger {
  my ( $filehandler, $valid_trigger ) = tempfile();

  print $filehandler <<TRIGGER;
1234
TRIGGER
  close($filehandler);

  return $valid_trigger;
}

sub blank_pulsecheck_trigger {
  my ( $filehandler, $valid_trigger ) = tempfile();

  print $filehandler <<TRIGGER;
TRIGGER
  close($filehandler);

  return $valid_trigger;
}

sub valid_pulsecheck_trigger_no_userid {
  my ( $filehandler, $valid_trigger ) = tempfile();

  print $filehandler <<TRIGGER;
onetwothree
TRIGGER
  close($filehandler);

  return $valid_trigger;
}

sub create_message_id {
  my ($arguments, $patient) = @_;
  
    # Add initial entry to touchpoint.pie_hl7_log
  return $arguments->{logger}->create_message_id(
      { 'site'            => $patient->get_field('site'),
        'path'            => $arguments{ alias },
        'instance_id'     => $arguments{ instance },
        'patient_fname'   => $patient->get_field('fname'),
        'patient_lname'   => $patient->get_field('lname'),
        'patient_mname'   => $patient->get_field('mname'),
        'patient_medrec'  => $patient->get_field('medrec'),
        'patient_acctnum' => $patient->get_field('acctnum'),
        'patient_dob'     => $patient->get_field('dob'),
      });
  
}
