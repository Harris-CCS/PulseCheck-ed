#!/usr/bin/perl
use strict;

use Test::More tests => 48;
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

my $site = get_test_site();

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
use_ok('TransferTool::Trigger::BedTransfer');

my $transfer;
lives_ok {
  $transfer = TransferTool::Trigger::BedTransfer->new();
}
'Constructor - No Arguments';
isa_ok( $transfer, 'TransferTool::Trigger::BedTransfer' );

# --- Verify default arguments are populated
my %defaults = %{ DEFAULT_ARGUMENTS() };
foreach my $key ( keys %defaults ) {
  is(
    $transfer->$key(),
    $defaults{ $key },
    "Verifying default value of $key is correct"
  );
}

# --- Verify getters/setters
my %arguments = %{ TEST_ARGUMENTS() };
$arguments{ db } = IBEX::DB->create();
lives_ok {
  $arguments{ logger } =
      TransferTool::Logger->new( 'db', IBEX::DB->create('touchpoint') );
};

foreach my $key ( keys %arguments ) {
  lives_ok { $transfer->$key( $arguments{ $key } ) }
  "Verifying ProblemList::$key setter";
  is(
    $transfer->$key(),
    $arguments{ $key },
    "Verifying ProblemList::$key getter"
  );
}

# --- Verify fails when trigger does not contain any valid entries
my $patient = get_test_patient( site => $site );
my $hashref = {
  patient            => $patient,
  message_id         => create_message_id(\%arguments, $patient),
  pulsecheck_trigger => bad_trigger_file(),
};
my $xml = '<root></root>';
lives_ok { $xml = $transfer->convert($hashref) }
'Calling Generic::convert with invalid arguments (hashref)';
is( $xml, undef, "covert returned undef because of errors" );
is_deeply(
  [ TransferTool::Trigger::BedTransfer::ERROR_TRIGGER_NO_VALID_ENTRIES() ],
  $transfer->errors(), 'Checking error returned.' );
my $invalid_entry = TransferTool::Trigger::BedTransfer::ERROR_INVALID_ENTRY();
is_deeply(
  [ sprintf( $invalid_entry, 1 ),
    sprintf( $invalid_entry, 2 ),
    sprintf( $invalid_entry, 3 ),
    sprintf( $invalid_entry, 4 ),
  ],
  $transfer->warnings(),
  'Checking warnings returned.'
);

$hashref->{ pulsecheck_trigger } = trigger_file();

diag("Note that the test below will only work on ross-57-patch. Bug ticket created (PC-24527) to lookup a valid user rather than hardcoding the drs.num to 10168");

lives_ok { $xml = $transfer->convert($hashref) }
'Calling Generic::convert with valid arguments (hashref)';
is( ref($xml), 'HASH', "BedTransfer::convert returned hashref" );
is( keys %{ $xml },
  3, "BedTransfer::convert returned a hashref contain 3 keys" );
is_deeply( [], $transfer->errors(), 'Checking no error returned.' );
is_deeply(
  [ sprintf( $invalid_entry, 3 ) ],
  $transfer->warnings(),
  'Checking warnings returned.'
);

# --- Verify convert fails when valid arguments are passed
my $xml_simple;
my $valid_results = valid_bedtransfer_results();

foreach my $key ( sort sort { $a <=> $b } keys %{ $xml } ) {
  lives_ok { $xml_simple = XMLin( $xml->{ $key }, ForceArray => 1 ) }
  "Verify results are valid XML for $key";
  is( $xml_simple->{ ID },   $key,                        'Checking ID' );
  is( $xml_simple->{ Type }, TEST_ARGUMENTS()->{ type },  'Checking Type' );
  is( $xml_simple->{ Site }, $patient->get_field('site'), 'Checking Site' );
  is( $xml_simple->{ Patient }->[0]->{ IBEX }->[0],
    $patient->ibex(), 'Checking Patient IBEX' );
  is_deeply(
    $xml_simple->{ Data }->[0]->{ BedTransfer }->[0],
    shift @{ $valid_results },
    'Checking BedTransfer'
  );
}

#is(
#  scalar(
#    @{ $xml_simple->{ Data }->[0]->{ ProblemList }->[0]->{ problem } }
#  ),
#  3,
#  'Checking problem count'
#);
#is_deeply( valid_problem_hashref(), $xml_simple->{ Data }->[0], 'Verifying <Data> was populated with XML');

sub trigger_file {
  my ( $filehandler, $trigger_filename ) = tempfile();

  print $filehandler valid_entries();
  close($filehandler);

  return $trigger_filename;
}

sub bad_trigger_file {
  my ( $filehandler, $trigger_filename ) = tempfile();

  print $filehandler invalid_entries();
  close($filehandler);

  return $trigger_filename;
}

sub invalid_entries {
  return <<INVALID;
10168|ED^Holding^|^|
10168|ED^Holding|^|

10168|ED^ED^59|ED^ED^30|INVALID
INVALID
}

sub valid_entries {
  return <<VALID;
10168|ED^Holding^|ED^ED^17|
10168|ED^ED^17|ED^ED^59|
10168|ED^|ED^ED^59|
10168|ED^ED^59|ED^ED^30|
VALID

}

sub valid_bedtransfer_results {
  return [
    { 'User'  => '10168',
      'Prior' => [
        { 'Department' => ['ED'],
          'Bed'        => [ {} ],
          'Ward'       => ['Holding']
        }
      ],
      'Assigned' => [
        { 'Department' => ['ED'],
          'Bed'        => ['17'],
          'Ward'       => ['ED']
        }
      ]
    },
    { 'User'  => '10168',
      'Prior' => [
        { 'Department' => ['ED'],
          'Bed'        => ['17'],
          'Ward'       => ['ED']
        }
      ],
      'Assigned' => [
        { 'Department' => ['ED'],
          'Bed'        => ['59'],
          'Ward'       => ['ED']
        }
      ]
    },
    { 'User'  => '10168',
      'Prior' => [
        { 'Department' => ['ED'],
          'Bed'        => ['59'],
          'Ward'       => ['ED']
        }
      ],
      'Assigned' => [
        { 'Department' => ['ED'],
          'Bed'        => ['30'],
          'Ward'       => ['ED']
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

