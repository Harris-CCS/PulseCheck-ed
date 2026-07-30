#!/usr/bin/perl
use strict;

use Test::More tests => 53;
use Test::Exception;
use File::Temp qw/ tempfile /;

# Add link\pie\modules and ibex\root\t to program
use lib '..\..\..\root\t';
use lib '..\..\..\root';

use IBEX::DB;
use IBEX::Patient;

use XML::Simple;
use TestMethods;
use TransferTool::Constants qw(:all);

use constant DEFAULT_ARGUMENTS => {
  alias    => undef,
  instance => undef,
  logger   => undef,
  'type'   => undef,
  'db'     => undef,
  'document_type' => 'CCDA',
};

use constant TEST_ARGUMENTS => {
  alias    => 'test',
  instance => 255,
  logger   => undef,
  'type'   => 'HIE_PROVIDE_AND_REGISTER',
  'db'     => undef,
  'document_type' => 'CCD',
};

use_ok('TransferTool::Logger');
use_ok('TransferTool::Trigger::HIEProvideAndRegister');

my $hie_pnr;
lives_ok {
  $hie_pnr = TransferTool::Trigger::HIEProvideAndRegister->new();
}
'Constructor - No Arguments';
isa_ok( $hie_pnr, 'TransferTool::Trigger::HIEProvideAndRegister' );

# --- Verify default arguments are populated
my %defaults = %{ DEFAULT_ARGUMENTS() };
foreach my $key ( keys %defaults ) {
  is(
    $hie_pnr->$key(),
    $defaults{ $key },
    "Verifying default value of $key is correct"
  );
}

# --- Verify getters/setters
my %arguments = %{ TEST_ARGUMENTS() };
my %arguments = %{ TEST_ARGUMENTS() };
$arguments{ db } = IBEX::DB->create();
lives_ok {
  $arguments{ logger } =
      TransferTool::Logger->new( 'db', IBEX::DB->create('touchpoint') );
};

foreach my $key ( keys %arguments ) {
  lives_ok { $hie_pnr->$key( $arguments{ $key } ) }
  "Verifying HIEProvideAndRegiser::$key setter";
  is(
    $hie_pnr->$key(),
    $arguments{ $key },
    "Verifying HIEProvideAndRegiser::$key getter"
  );
}

# --- Verify fails when trigger does not contain any valid entries
my $patient = get_test_patient( site => get_test_site() );
my $hashref = {
  patient            => $patient,
  message_id         => create_message_id(\%arguments, $patient),
  pulsecheck_trigger => empty_trigger_file(),
};
my $xml = '<root></root>';
lives_ok { $xml = $hie_pnr->convert($hashref) }
'Calling HIEProvideAndRegister::convert with invalid arguments (hashref)';
is( $xml, undef,
  "HIEProvideAndRegister::convert returned undef because of errors" );
is_deeply(
  [ TransferTool::Trigger::HIEProvideAndRegister::ERROR_EMPTY_TRIGGER_FILE()
  ],
  $hie_pnr->errors(),
  'Checking error returned.'
);

$hashref->{ pulsecheck_trigger } = bad_trigger_file_multiple_entries();
lives_ok { $xml = $hie_pnr->convert($hashref) }
'Calling Generic::convert with invalid arguments (hashref)';
is( $xml, undef,
  "HIEProvideAndRegister::convert returned undef because of errors" );
is_deeply(
  [ TransferTool::Trigger::HIEProvideAndRegister::ERROR_INVALID_TRIGGER_FILE_MULTIPLE_ENTRIES(
    )
  ],
  $hie_pnr->errors(),
  'Checking error returned.'
);

$hashref->{ pulsecheck_trigger } = bad_trigger_file_invalid_entry();
lives_ok { $xml = $hie_pnr->convert($hashref) }
'Calling Generic::convert with invalid arguments (hashref)';
is( $xml, undef,
  "HIEProvideAndRegister::convert returned undef because of errors" );
is_deeply(
  [ TransferTool::Trigger::HIEProvideAndRegister::ERROR_INVALID_TRIGGER_FILE_INVALID_ENTRY(
    )
  ],
  $hie_pnr->errors(),
  'Checking error returned.'
);

$hashref->{ pulsecheck_trigger } = trigger_file();
$hie_pnr->document_type('CCDA');
lives_ok { $xml = $hie_pnr->convert($hashref) }
'Calling Generic::convert with valid arguments (hashref)';
is( ref($xml), 'HASH', "HIEProvideAndRegister::convert returned hashref" );
is( keys %{ $xml },
  1, "HIEProvideAndRegister::convert returned a hashref contain 1 keys" );
is_deeply( [], $hie_pnr->errors(), 'Checking no error returned.' );

# --- Verify convert fails when valid arguments are passed
my $xml_simple;
my $valid_results = valid_document_results('CCDA');

foreach my $key ( sort sort { $a <=> $b } keys %{ $xml } ) {
  lives_ok { $xml_simple = XMLin( $xml->{ $key }, ForceArray => 1 ) }
  "Verify results are valid XML for $key";
  is( $xml_simple->{ ID },   $key,                        'Checking ID' );
  is( $xml_simple->{ Type }, TEST_ARGUMENTS()->{ type },  'Checking Type' );
  is( $xml_simple->{ Site }, $patient->get_field('site'), 'Checking Site' );
  is( $xml_simple->{ Patient }->[0]->{ IBEX }->[0],
    $patient->ibex(), 'Checking Patient IBEX' );
  is_deeply(
    $xml_simple->{ Data }->[0]->{ ProvideAndRegister }->[0],
    shift @{ $valid_results },
    'Checking Document'
  );
}

$hashref->{ pulsecheck_trigger } = trigger_file();
$hie_pnr->document_type('CCD');
lives_ok { $xml = $hie_pnr->convert($hashref) }
'Calling Generic::convert with valid arguments (hashref)';
is( ref($xml), 'HASH', "HIEProvideAndRegister::convert returned hashref" );
is( keys %{ $xml },
  1, "HIEProvideAndRegister::convert returned a hashref contain 1 keys" );
is_deeply( [], $hie_pnr->errors(), 'Checking no error returned.' );

# --- Verify convert fails when valid arguments are passed
my $xml_simple;
my $valid_results = valid_document_results('CCD');

foreach my $key ( sort sort { $a <=> $b } keys %{ $xml } ) {
  lives_ok { $xml_simple = XMLin( $xml->{ $key }, ForceArray => 1 ) }
  "Verify results are valid XML for $key";
  is( $xml_simple->{ ID },   $key,                        'Checking ID' );
  is( $xml_simple->{ Type }, TEST_ARGUMENTS()->{ type },  'Checking Type' );
  is( $xml_simple->{ Site }, $patient->get_field('site'), 'Checking Site' );
  is( $xml_simple->{ Patient }->[0]->{ IBEX }->[0],
    $patient->ibex(), 'Checking Patient IBEX' );
  is_deeply(
    $xml_simple->{ Data }->[0]->{ ProvideAndRegister }->[0],
    shift @{ $valid_results },
    'Checking Document'
  );
}

sub trigger_file {
  my ( $filehandler, $trigger_filename ) = tempfile();

  print $filehandler valid_entries();
  close($filehandler);

  return $trigger_filename;
}

sub bad_trigger_file_invalid_entry {
  my ( $filehandler, $trigger_filename ) = tempfile();

  print $filehandler invalid_entry();
  close($filehandler);

  return $trigger_filename;
}

sub bad_trigger_file_multiple_entries {
  my ( $filehandler, $trigger_filename ) = tempfile();

  print $filehandler multiple_entries();
  close($filehandler);

  return $trigger_filename;
}

sub empty_trigger_file {
  my ( $filehandler, $trigger_filename ) = tempfile();
  close($filehandler);

  return $trigger_filename;
}

sub invalid_entry {
  return <<INVALID;
38|D|217|BAD
INVALID
}

sub multiple_entries {
  return <<MULTIPLE;
38|D|3217
38|D|3217
MULTIPLE
}

sub valid_entries {
  return <<VALID;
38|D|3217
VALID
}

sub valid_document_results {
  my $type = shift;
  
  return [
    { 'Document' => [
        { 'Type'   => $type,
          'UserID' => '3217'
        }
      ]
    }
  ];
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