#!/usr/bin/perl
use strict;

#use Test::More tests => 33;
use Test::More tests => 36;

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
use TransferTool::Trigger::GenericXML;

use constant DEFAULT_ARGUMENTS => {
  alias    => undef,
  instance => undef,
  logger   => undef,
  'type'   => undef,
  'db'     => undef
};

use constant TEST_ARGUMENTS => {
  'type' => 'UPDATE_INSTRUCTIONS',
  'db'   => undef,
    alias    => 'test',
  instance => 255,
  logger   => undef,
};

use_ok('TransferTool::Trigger::GenericXML');
use_ok('TransferTool::Logger');

my $generic_xml;
lives_ok {
  $generic_xml = TransferTool::Trigger::GenericXML->new();
}
'Constructor - No Arguments';
isa_ok( $generic_xml, 'TransferTool::Trigger::GenericXML' );

# --- Verify default arguments are populated
my %defaults = %{ DEFAULT_ARGUMENTS() };
foreach my $key ( keys %defaults ) {
  is(
    $generic_xml->$key(),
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
  lives_ok { $generic_xml->$key( $arguments{ $key } ) }
  "Verifying GenericXML::$key setter";
  is(
    $generic_xml->$key(),
    $arguments{ $key },
    "Verifying GenericXML::$key getter"
  );
}

# --- Verify fails when trigger does not contain any valid entries
my $patient = get_test_patient( site => get_test_site() );
my $xml;
my $hashref = {
  patient    => $patient,
  message_id => 9999,
  pulsecheck_trigger     => invalid_trigger_file(),
};

lives_ok { $xml = $generic_xml->convert($hashref) }
'Calling GenericXML::convert with invalid XML';
is( $xml, undef, "GenericXML::convert returned undef because of errors" );
is_deeply( [TransferTool::Trigger::GenericXML::ERROR_INVALID_XML],
  $generic_xml->errors(), 'Checking errors returned.' );

$hashref->{ pulsecheck_trigger } = valid_trigger_file();
delete $hashref->{ trigger_id };
lives_ok { $xml = $generic_xml->convert($hashref) }
'Calling GenericXML::convert with valid XML';
is_deeply( [], $generic_xml->errors(), 'Checking no errors are returned.' );
is( ref($xml), 'HASH', "Instructions::convert returned hashref" );
is( keys %{ $xml },
  1, "Instructions::convert returned a hashref contain 1 key" );


# --- Verify convert fails when valid arguments are passed
my $xml_simple;
lives_ok { $xml_simple = XMLin( $xml->{ 9999 }, ForceArray => 1 ) }
'Verify results are valid XML';
is( $xml_simple->{ ID },   9999,                        'Checking ID' );
is( $xml_simple->{ Type }, TEST_ARGUMENTS()->{ type },  'Checking Type' );
is( $xml_simple->{ Site }, $patient->get_field('site'), 'Checking Site' );
is( $xml_simple->{ Patient }->[0]->{ IBEX }->[0],
  $patient->ibex(), 'Checking Patient IBEX' );
is_deeply( valid_flowsheet(), $xml_simple->{ Data }->[0], 'Verifying <Data> was populated with XML');

# --- Billing Trigger Tests

my $bill_hashref = {
  patient    => $patient,
  message_id => 9999,
  pulsecheck_trigger     => valid_bill_trigger_file(),
};

my $generic_xml_billing = TransferTool::Trigger::GenericXML->new( db => IBEX::DB->create() );

my $converted_xml = $generic_xml_billing->convert($bill_hashref);

lives_ok { $converted_xml } 'Calling GenericXML::convert with valid billing xml';

my $billing_xml = XMLin( $converted_xml->{ 9999 }, ForceArray => 1 );

is_deeply( valid_billing(), $billing_xml->{ Data }->[0], 'Verifying billing trigger <Data> was populated with XML');



sub valid_bill_trigger_file {
  my ( $filehandler, $trigger_filename ) = tempfile();

  print $filehandler valid_billing_trigger_xml();
  close($filehandler);

  return $trigger_filename;
}

sub valid_billing_trigger_xml {
  return <<VALID;
<Data>
    <InterfaceTrigger Action="REMOVE_FROM_ED" Timestamp="2013-10-15T09:22:45-05:00" UserID="19824" />
    <InterfaceTrigger Action="CHART_CODING" Timestamp="2013-10-15T09:24:00-05:00" UserID="19824" />
    <InterfaceTrigger Action="CHART_CODING" Timestamp="2013-10-15T15:24:41-05:00" UserID="1181" />
    <InterfaceTrigger Action="CHART_CODING" Timestamp="2013-10-15T15:24:48-05:00" UserID="1181" />
    <InterfaceTrigger Action="MANUAL" Timestamp="2013-10-15T15:24:52-05:00" UserID="1181" />
</Data>
VALID

}


sub valid_trigger_file {
  my ( $filehandler, $trigger_filename ) = tempfile();

  print $filehandler valid_xml();
  close($filehandler);

  return $trigger_filename;
}

sub invalid_trigger_file {
  my ( $filehandler, $trigger_filename ) = tempfile();

  print $filehandler invalid_xml();
  close($filehandler);

  return $trigger_filename;
}

sub invalid_xml {
  return <<INVALID;
<flowsheet>
	<entry num="10">
		<timestamp>20130415102745</timestamp>
		<user npi="" first="Shirley" hospid="" num="5699" last="Corpus Rn" medical_license="" init="SCOR">Corpus Rn, Shirley</user>
		<entry_timestamp>20130415102717</entry_timestamp>
INVALID

}

sub valid_xml {
  return <<VALID;
<flowsheet>
	<entry num="10">
		<timestamp>20130415102745</timestamp>
		<user npi="" first="Shirley" hospid="" num="5699" last="Corpus Rn" medical_license="" init="SCOR">Corpus Rn, Shirley</user>
		<entry_timestamp>20130415102717</entry_timestamp>
		<losecs />
		<field_group name="VITAL SIGNS">
			<field>
				<name>BP</name>
				<desc>Blood Pressure (Systolic/Diastolic)</desc>
				<value>109/92</value>
				<attribute_name>Doing the robot</attribute_name>
				<attribute_id>ROBOT</attribute_id>
				<unit>mmHg</unit>
			</field>
			<field>
				<name>O2</name>
				<desc>O2 Saturation</desc>
				<value>96</value>
				<attribute_name>Room Air</attribute_name>
				<attribute_id>RA</attribute_id>
				<unit>%</unit>
			</field>
			<field>
				<name>PAIN</name>
				<desc>Pain</desc>
				<value>5</value>
				<attribute_name>High</attribute_name>
				<attribute_id>HIGH</attribute_id>
				<unit/>
			</field>
			<field>
				<name>PULSE</name>
				<desc>Pulse</desc>
				<value>78</value>
				<attribute_name>Sitting</attribute_name>
				<attribute_id>ST</attribute_id>
				<unit>BPM</unit>
			</field>
			<field>
				<name>RESP</name>
				<desc>Respiration</desc>
				<value>13</value>
				<attribute_name>Bad breath</attribute_name>
				<attribute_id>1234</attribute_id>
				<unit>breaths per minute</unit>
			</field>
			<field>
				<name>TEMP</name>
				<desc>Temperature</desc>
				<value>98</value>
				<attribute_name>forehead</attribute_name>
				<attribute_id>FH</attribute_id>
				<unit>F</unit>
			</field>
		</field_group>
	</entry>
	<entry num="10">
		<timestamp>20130415102745</timestamp>
		<user npi="" first="Shirley" hospid="" num="5699" last="Corpus Rn" medical_license="" init="SCOR">Corpus Rn, Shirley</user>
		<entry_timestamp>20130415102717</entry_timestamp>
		<losecs />
		<field_group name="VITAL SIGNS">
			<field>
				<name>BP</name>
				<desc>Blood Pressure (Systolic/Diastolic)</desc>
				<value>109/92</value>
				<attribute_name>Doing the robot</attribute_name>
				<attribute_id>ROBOT</attribute_id>
				<unit>mmHg</unit>
			</field>
			<field>
				<name>O2</name>
				<desc>O2 Saturation</desc>
				<value>96</value>
				<attribute_name>Room Air</attribute_name>
				<attribute_id>RA</attribute_id>
				<unit>%</unit>
			</field>
			<field>
				<name>PAIN</name>
				<desc>Pain</desc>
				<value>5</value>
				<attribute_name>High</attribute_name>
				<attribute_id>HIGH</attribute_id>
				<unit/>
			</field>
			<field>
				<name>PULSE</name>
				<desc>Pulse</desc>
				<value>78</value>
				<attribute_name>Sitting</attribute_name>
				<attribute_id>ST</attribute_id>
				<unit>BPM</unit>
			</field>
			<field>
				<name>RESP</name>
				<desc>Respiration</desc>
				<value>13</value>
				<attribute_name>Bad breath</attribute_name>
				<attribute_id>1234</attribute_id>
				<unit>breaths per minute</unit>
			</field>
			<field>
				<name>TEMP</name>
				<desc>Temperature</desc>
				<value>98</value>
				<attribute_name>forehead</attribute_name>
				<attribute_id>FH</attribute_id>
				<unit>F</unit>
			</field>
		</field_group>
	</entry>
</flowsheet>
VALID

}


sub valid_billing {
  return {
          'InterfaceTrigger' => [
                                {
                                  'Timestamp' => '2013-10-15T09:22:45-05:00',
                                  'Action' => 'REMOVE_FROM_ED',
                                  'UserID' => '19824'
                                },
                                {
                                  'Timestamp' => '2013-10-15T09:24:00-05:00',
                                  'Action' => 'CHART_CODING',
                                  'UserID' => '19824'
                                },
                                {
                                  'Timestamp' => '2013-10-15T15:24:41-05:00',
                                  'Action' => 'CHART_CODING',
                                  'UserID' => '1181'
                                },
                                {
                                  'Timestamp' => '2013-10-15T15:24:48-05:00',
                                  'Action' => 'CHART_CODING',
                                  'UserID' => '1181'
                                },
                                {
                                  'Timestamp' => '2013-10-15T15:24:52-05:00',
                                  'Action' => 'MANUAL',
                                  'UserID' => '1181'
                                }
                              ]
        };
}      

sub valid_flowsheet {
  return {
    'flowsheet' => [
      { 'entry' => [
          { 'timestamp'       => [ '20130415102745' ],
            'num'             => '10',
            'losecs'          => [ {} ],
            'entry_timestamp' => [ '20130415102717' ],
            'user'            => [
              { 'first'           => 'Shirley',
                'num'             => '5699',
                'content'         => 'Corpus Rn, Shirley',
                'last'            => 'Corpus Rn',
                'init'            => 'SCOR',
                'npi'             => '',
                'medical_license' => '',
                'hospid'          => ''
              }
            ],
            'field_group' => {
              'VITAL SIGNS' => {
                'field' => [
                  { 'unit'           => [ 'mmHg' ],
                    'attribute_name' => [ 'Doing the robot' ],
                    'value'          => [ '109/92' ],
                    'desc' => [ 'Blood Pressure (Systolic/Diastolic)' ],
                    'name' => [ 'BP' ],
                    'attribute_id' => [ 'ROBOT' ]
                  },
                  { 'unit'           => [ '%' ],
                    'attribute_name' => [ 'Room Air' ],
                    'value'          => [ '96' ],
                    'desc'           => [ 'O2 Saturation' ],
                    'name'           => [ 'O2' ],
                    'attribute_id'   => [ 'RA' ]
                  },
                  { 'unit'           => [ {} ],
                    'attribute_name' => [ 'High' ],
                    'value'          => [ '5' ],
                    'desc'           => [ 'Pain' ],
                    'name'           => [ 'PAIN' ],
                    'attribute_id'   => [ 'HIGH' ]
                  },
                  { 'unit'           => [ 'BPM' ],
                    'attribute_name' => [ 'Sitting' ],
                    'value'          => [ '78' ],
                    'desc'           => [ 'Pulse' ],
                    'name'           => [ 'PULSE' ],
                    'attribute_id'   => [ 'ST' ]
                  },
                  { 'unit'           => [ 'breaths per minute' ],
                    'attribute_name' => [ 'Bad breath' ],
                    'value'          => [ '13' ],
                    'desc'           => [ 'Respiration' ],
                    'name'           => [ 'RESP' ],
                    'attribute_id'   => [ '1234' ]
                  },
                  { 'unit'           => [ 'F' ],
                    'attribute_name' => [ 'forehead' ],
                    'value'          => [ '98' ],
                    'desc'           => [ 'Temperature' ],
                    'name'           => [ 'TEMP' ],
                    'attribute_id'   => [ 'FH' ]
                  }
                ]
              }
            }
          },
          { 'timestamp'       => [ '20130415102745' ],
            'num'             => '10',
            'losecs'          => [ {} ],
            'entry_timestamp' => [ '20130415102717' ],
            'user'            => [
              { 'first'           => 'Shirley',
                'num'             => '5699',
                'content'         => 'Corpus Rn, Shirley',
                'last'            => 'Corpus Rn',
                'init'            => 'SCOR',
                'npi'             => '',
                'medical_license' => '',
                'hospid'          => ''
              }
            ],
            'field_group' => {
              'VITAL SIGNS' => {
                'field' => [
                  { 'unit'           => [ 'mmHg' ],
                    'attribute_name' => [ 'Doing the robot' ],
                    'value'          => [ '109/92' ],
                    'desc' => [ 'Blood Pressure (Systolic/Diastolic)' ],
                    'name' => [ 'BP' ],
                    'attribute_id' => [ 'ROBOT' ]
                  },
                  { 'unit'           => [ '%' ],
                    'attribute_name' => [ 'Room Air' ],
                    'value'          => [ '96' ],
                    'desc'           => [ 'O2 Saturation' ],
                    'name'           => [ 'O2' ],
                    'attribute_id'   => [ 'RA' ]
                  },
                  { 'unit'           => [ {} ],
                    'attribute_name' => [ 'High' ],
                    'value'          => [ '5' ],
                    'desc'           => [ 'Pain' ],
                    'name'           => [ 'PAIN' ],
                    'attribute_id'   => [ 'HIGH' ]
                  },
                  { 'unit'           => [ 'BPM' ],
                    'attribute_name' => [ 'Sitting' ],
                    'value'          => [ '78' ],
                    'desc'           => [ 'Pulse' ],
                    'name'           => [ 'PULSE' ],
                    'attribute_id'   => [ 'ST' ]
                  },
                  { 'unit'           => [ 'breaths per minute' ],
                    'attribute_name' => [ 'Bad breath' ],
                    'value'          => [ '13' ],
                    'desc'           => [ 'Respiration' ],
                    'name'           => [ 'RESP' ],
                    'attribute_id'   => [ '1234' ]
                  },
                  { 'unit'           => [ 'F' ],
                    'attribute_name' => [ 'forehead' ],
                    'value'          => [ '98' ],
                    'desc'           => [ 'Temperature' ],
                    'name'           => [ 'TEMP' ],
                    'attribute_id'   => [ 'FH' ]
                  }
                ]
              }
            }
          }
        ]
      }
    ]
  };
}

