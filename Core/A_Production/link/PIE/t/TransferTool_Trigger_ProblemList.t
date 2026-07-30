#!/usr/bin/perl
use strict;

use Test::More tests => 36;
use Test::Exception;
use File::Temp qw/ tempfile /;

# Add root and ibex\root\t to program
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
  'db'     => undef
};

use constant TEST_ARGUMENTS => {
  'type' => 'PROBLEMLIST_ADD',
  'db'   => undef,
  alias    => 'test',
  instance => 255,
  logger   => undef,
};

use_ok('TransferTool::Trigger::ProblemList');
use_ok('TransferTool::Logger');

my $problemlist;
lives_ok {
  $problemlist = TransferTool::Trigger::ProblemList->new();
}
'Constructor - No Arguments';
isa_ok( $problemlist, 'TransferTool::Trigger::ProblemList' );

# --- Verify default arguments are populated
my %defaults = %{ DEFAULT_ARGUMENTS() };
foreach my $key ( keys %defaults ) {
  is(
    $problemlist->$key(),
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
  lives_ok { $problemlist->$key( $arguments{ $key } ) }
  "Verifying ProblemList::$key setter";
  is(
    $problemlist->$key(),
    $arguments{ $key },
    "Verifying ProblemList::$key getter"
  );
}

# --- Verify fails when trigger does not contain any valid entries
my $patient = get_test_patient( site => get_test_site() );
my $hashref = {
  patient    => $patient,
  message_id => 9999,
  pulsecheck_trigger => bad_trigger_file(),
};
my $xml = '<root></root>';
lives_ok { $xml = $problemlist->convert($hashref) }
'Calling Generic::convert with valid arguments (hashref)';
is( $xml, undef, "convert returned undef because of errors" );
is_deeply(
  [ TransferTool::Trigger::ProblemList::ERROR_TRIGGER_NO_VALID_ENTRIES() ],
  $problemlist->errors(), 'Checking error returned.' );
my $invalid_segement =
    TransferTool::Trigger::ProblemList::ERROR_INVALID_XML_SEGEMENT();
my $invalid_element =
    TransferTool::Trigger::ProblemList::ERROR_INVALID_XML_ELEMENT();
is_deeply(
  [ sprintf( $invalid_segement, 1 ),
    sprintf( $invalid_segement, 2 ),
    sprintf( $invalid_element,  3 ),
  ],
  $problemlist->warnings(),
  'Checking warnings returned.'
);

$hashref->{ pulsecheck_trigger } = trigger_file();
delete $hashref->{ trigger_id };
lives_ok { $xml = $problemlist->convert($hashref) }
'Calling ProblemList::convert with valid arguments (hashref)';
is_deeply( [], $problemlist->errors(), 'Checking no error returned.' );
is( ref($xml), 'HASH', "ProblemList::convert returned hashref" );
is( keys %{ $xml },
  1, "ProblemList::convert returned a hashref contain 1 key" );

#print STDERR $xml;

# --- Verify convert fails when valid arguments are passed
my $xml_simple;
lives_ok { $xml_simple = XMLin( $xml->{ 9999 }, ForceArray => 1 ) }
'Verify results are valid XML';
is( $xml_simple->{ ID },   9999,                        'Checking ID' );
is( $xml_simple->{ Type }, TEST_ARGUMENTS()->{ type },  'Checking Type' );
is( $xml_simple->{ Site }, $patient->get_field('site'), 'Checking Site' );
is( $xml_simple->{ Patient }->[0]->{ IBEX }->[0],
  $patient->ibex(), 'Checking Patient IBEX' );
is(
  scalar(
    @{ $xml_simple->{ Data }->[0]->{ ProblemList }->[0]->{ problem } }
  ),
  3,
  'Checking problem count'
);
is_deeply( valid_problem_hashref(), $xml_simple->{ Data }->[0], 'Verifying <Data> was populated with XML');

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
  return <<VALID;
23702|
23702|<problem> <problem_code>I5043</problem_code> <problem_code_system>2.16.840.1.113883.6.3</problem_code_system> <problem_name>Acute on chronic combined systolic and diastolic hrt fail</problem_name><episodes><episode> <problem_display>Acute or chronic combined systolic and diastolic heart failure</problem_display> <status_code>ACTV</status_code> <status_display>Active</status_display> <status_code_system></status_code_system> <onset_date>20120224</onset_date> <resolution_date></resolution_date> <entered_by>Cecil Choi</entered_by> <notes></notes> <modify_date>20130422085438</modify_date> <encounter_id>24dec99d-8e0b-45b3-9bb0-dfd4f91e7f9c</encounter_id></episode></episodes>
23705|<unknown> <problem_code>M90631</problem_code> <problem_code_system>2.16.840.1.113883.6.3</problem_code_system> <problem_name>Osteitis deformans in neoplastic diseases, right forearm</problem_name><episodes><episode> <problem_display>Osteitis deformans in neoplastic diseases, right forearm</problem_display> <status_code>ACTV</status_code> <status_display>Active</status_display> <status_code_system></status_code_system> <onset_date>20120224</onset_date> <resolution_date></resolution_date> <entered_by>Cecil Choi</entered_by> <notes></notes> <modify_date>20130422085438</modify_date> <encounter_id>845d6224-fcb0-436f-b011-52dcee2e8d10</encounter_id></episode></episodes></unknown>
VALID

}

sub valid_entries {
  return <<VALID;
23702|<problem> <problem_code>I5043</problem_code> <problem_code_system>2.16.840.1.113883.6.3</problem_code_system> <problem_name>Acute on chronic combined systolic and diastolic hrt fail</problem_name><episodes><episode> <problem_display>Acute or chronic combined systolic and diastolic heart failure</problem_display> <status_code>ACTV</status_code> <status_display>Active</status_display> <status_code_system></status_code_system> <onset_date>20120224</onset_date> <resolution_date></resolution_date> <entered_by>Cecil Choi</entered_by> <notes></notes> <modify_date>20130422085438</modify_date> <encounter_id>24dec99d-8e0b-45b3-9bb0-dfd4f91e7f9c</encounter_id></episode></episodes></problem>
23705|<problem> <problem_code>M90631</problem_code> <problem_code_system>2.16.840.1.113883.6.3</problem_code_system> <problem_name>Osteitis deformans in neoplastic diseases, right forearm</problem_name><episodes><episode> <problem_display>Osteitis deformans in neoplastic diseases, right forearm</problem_display> <status_code>ACTV</status_code> <status_display>Active</status_display> <status_code_system></status_code_system> <onset_date>20120224</onset_date> <resolution_date></resolution_date> <entered_by>Cecil Choi</entered_by> <notes></notes> <modify_date>20130422085438</modify_date> <encounter_id>845d6224-fcb0-436f-b011-52dcee2e8d10</encounter_id></episode></episodes></problem>
23704|<problem> <problem_code>J153</problem_code> <problem_code_system>2.16.840.1.113883.6.3</problem_code_system> <problem_name>Pneumonia due to streptococcus, group B</problem_name><episodes><episode> <problem_display>Pneumonia, streptococcus, group B</problem_display> <status_code>ACTV</status_code> <status_display>Active</status_display> <status_code_system></status_code_system> <onset_date>20120224</onset_date> <resolution_date></resolution_date> <entered_by>Cecil Choi</entered_by> <notes></notes> <modify_date>20130422085438</modify_date> <encounter_id>c5b516db-1cd3-4073-9f85-374b7e396b8c</encounter_id></episode></episodes>
23703|<problem> <problem_code>J9801</problem_code> <problem_code_system>2.16.840.1.113883.6.3</problem_code_system> <problem_name>Acute bronchospasm</problem_name><episodes><episode> <problem_display>Acute bronchospasm</problem_display> <status_code>ACTV</status_code> <status_display>Active</status_display> <status_code_system></status_code_system> <onset_date>20120224</onset_date> <resolution_date></resolution_date> <entered_by>Cecil Choi</entered_by> <notes></notes> <modify_date>20130422085438</modify_date> <encounter_id>ed6f5551-c02d-40b2-b4eb-e90a38e46e8d</encounter_id></episode></episodes></problem>
VALID

}

sub valid_problem_hashref {
  return {
    'ProblemList' => [
      { 'problem' => [
          { 'problem_code_system' => [ '2.16.840.1.113883.6.3' ],
            'problem_code'        => [ 'I5043' ],
            'problem_name'        => [
              'Acute on chronic combined systolic and diastolic hrt fail'
            ],
            'episodes' => [
              { 'episode' => [
                  { 'encounter_id' =>
                        [ '24dec99d-8e0b-45b3-9bb0-dfd4f91e7f9c' ],
                    'status_display'  => [ 'Active' ],
                    'status_code'     => [ 'ACTV' ],
                    'problem_display' => [
                      'Acute or chronic combined systolic and diastolic heart failure'
                    ],
                    'status_code_system' => [ {} ],
                    'onset_date'         => [ '20120224' ],
                    'notes'              => [ {} ],
                    'entered_by'         => [ 'Cecil Choi' ],
                    'resolution_date'    => [ {} ],
                    'modify_date'        => [ '20130422085438' ]
                  }
                ]
              }
            ]
          },
          { 'problem_code_system' => [ '2.16.840.1.113883.6.3' ],
            'problem_code'        => [ 'M90631' ],
            'problem_name'        => [
              'Osteitis deformans in neoplastic diseases, right forearm'
            ],
            'episodes' => [
              { 'episode' => [
                  { 'encounter_id' =>
                        [ '845d6224-fcb0-436f-b011-52dcee2e8d10' ],
                    'status_display'  => [ 'Active' ],
                    'status_code'     => [ 'ACTV' ],
                    'problem_display' => [
                      'Osteitis deformans in neoplastic diseases, right forearm'
                    ],
                    'status_code_system' => [ {} ],
                    'onset_date'         => [ '20120224' ],
                    'notes'              => [ {} ],
                    'entered_by'         => [ 'Cecil Choi' ],
                    'resolution_date'    => [ {} ],
                    'modify_date'        => [ '20130422085438' ]
                  }
                ]
              }
            ]
          },
          { 'problem_code_system' => [ '2.16.840.1.113883.6.3' ],
            'problem_code'        => [ 'J9801' ],
            'problem_name'        => [ 'Acute bronchospasm' ],
            'episodes'            => [
              { 'episode' => [
                  { 'encounter_id' =>
                        [ 'ed6f5551-c02d-40b2-b4eb-e90a38e46e8d' ],
                    'status_display'     => [ 'Active' ],
                    'status_code'        => [ 'ACTV' ],
                    'problem_display'    => [ 'Acute bronchospasm' ],
                    'status_code_system' => [ {} ],
                    'onset_date'         => [ '20120224' ],
                    'notes'              => [ {} ],
                    'entered_by'         => [ 'Cecil Choi' ],
                    'resolution_date'    => [

                      {}
                    ],
                    'modify_date' => [ '20130422085438' ]
                  }
                ]
              }
            ]
          }
        ]
      }
    ]
  };
}
