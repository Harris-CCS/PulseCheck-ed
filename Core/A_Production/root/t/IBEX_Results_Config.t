#===============================================================================
#
#         FILE:  IBEX_Results_Config.t
#
#  DESCRIPTION:  This tests the IBEX::Results::Config module
#
#       AUTHOR:  Nick D'Andrea (ND), <Nick_D'Andrea@picis.com>
#      COMPANY:  PICIS, Inc.
#      VERSION:  1.0
#===============================================================================
use strict;
no strict 'refs';

use Test::More 'no_plan';
use_ok('XML::Simple');
use_ok('IBEX::Results::Config');
use TestMethods;
use File::Copy;

my $site = 255;
my $root = get_root();

my( %get_entry, %get_hl7_column_value, %get_hl7_entry, %get_hl7_field );

# Overwrite config file with a known file
my $config = $root . '\\inc\\' . $site . '\\configresults.xml';
if (-e $config) {
  move($config, $config.'.bak');
}

my @config_lines;
open my $f, '>', $config;
while(<DATA>) {
  push(@config_lines, $_);
  print $f $_;
}
close($f);

parse_configresults_xml( $config, \%get_entry, \%get_hl7_column_value, \%get_hl7_entry, \%get_hl7_field );

my $config_obj;
$config_obj = IBEX::Results::Config->new();
ok( !$config_obj, "can't create object IBEX::Results::Config because no options passed" );

$config_obj = IBEX::Results::Config->new( { noconfig_file => $config } );
ok( !$config_obj, "can't create object IBEX::Results::Config because config_file parameter is required" );

$config_obj = IBEX::Results::Config->new( { config_file => $config . '.xml' } );
ok( !$config_obj, 'can\'t create object IBEX::Results::Config with missing configresults.xml' );
like($IBEX::Results::Config::errstr, qr/\S/, "Package error string set");

$config_obj = IBEX::Results::Config->new( { noconfig_file => $config } );
ok( !$config_obj, 'can\'t create object IBEX::Results::Config' );

ok( $config_obj = IBEX::Results::Config->new( { config_file => $config } ), 'can create object IBEX::Results::Config' );

isa_ok( $config_obj, 'IBEX::Results::Config', 'object $config_obj' );

can_ok( $config_obj,       '_build_hl7_data', 'config_info',   'get_config_xml',  'get_entry', 'get_hl7_column_value',
        'get_hl7_columns', 'get_hl7_entry',   'get_hl7_field', 'save_config_xml', 'set_entry' );

my( $key, $subkey, $index, $type, $placer, $data, $level, $val, $default );

my $dne_name = 'does_not_exist';

# And now to test the methods/subroutines.
my $return_val;

## test config_info()
ok( $return_val = $config_obj->config_info(), 'can call $obj->config_info() without params' );
ok( $return_val, '$config_obj->config_info() returned results' );

## test get_config_xml()
ok( $return_val = $config_obj->get_config_xml(), 'can call $config_obj->get_config_xml() without params' );
ok( $return_val, '$config_obj->get_config_xml() returned results' );

## test get_entry()
foreach $key ( keys %get_entry ) {
  foreach $subkey ( keys %{ $get_entry{$key} }, $dne_name ) {
    next if $subkey eq '';
    $return_val = $config_obj->get_entry( $key, $subkey );
    my $expected = $get_entry{$key}->{$subkey}->{'value'};
    $expected = '' unless $expected =~ /\S/;
    is( $return_val, $expected, "\$config_obj->get_entry() returned '$return_val' for '$key', '$subkey'" );
  }
}

$key = 'flags';
$return_val = $config_obj->get_entry($key, '');
ok( $return_val, 'can call $config_obj->get_entry() without params without $subkey' );

$return_val = $config_obj->get_entry();
ok( !$return_val, 'can\'t call $config_obj->get_entry() without params' );

## test get_hl7_column_value()
foreach $key ( keys %get_hl7_column_value ) {
    ok( $return_val = $config_obj->get_hl7_column_value($key), "can call \$config_obj->get_hl7_column_value() with parameter '$key'" );
    is( $return_val, $get_hl7_column_value{$key}, "\$config_obj->get_entry() returned '$return_val' for '$key'" );
}

$return_val = $config_obj->get_hl7_column_value();
ok( !$return_val, 'can\'t call $config_obj->get_hl7_column_value() without params' );

## test get_hl7_columns()
my @hl7_columns = ( '', 'Measurement', 'Result', 'Units', 'Range', 'Date', 'S' );
my $compare = join ' ', @hl7_columns;
$compare =~ s/^\s+//;

foreach $index ( 1 .. 6 ) {
    ok( $return_val = $config_obj->get_hl7_columns($index), "can call \$config_obj->get_hl7_columns() with parameter '$index'" );
    is( $return_val, $hl7_columns[$index], "\$config_obj->get_entry() returned '$return_val' for '$index'" );

}
$return_val = join ' ', $config_obj->get_hl7_columns();
$return_val =~ s/^\s+//;
is( $return_val, $compare, "can call \$config_obj->get_hl7_columns() without params returned '$return_val'" );

## test get_hl7_entry()
foreach $key ( keys %get_hl7_entry, $dne_name ) {

  foreach my $db_format (0, 1) {
    $return_val = $config_obj->get_hl7_entry($key, undef, $db_format);
    next if !$return_val;

    unless ($key eq $dne_name) {
      ok( $return_val, "can call \$config_obj->get_hl7_entry() with parameter '$key'" );
    }

    isa_ok($return_val, ref {}, 'Return value from $config_obj->get_hl7_entry()');
    is_deeply( $return_val, $get_hl7_entry{$key}, "\$config_obj->get_hl7_entry() returned '$return_val' for '$key'" );

    foreach $subkey ( keys %{ $get_hl7_entry{$key} }, $dne_name ) {
      next if $subkey eq 'display_type';

      $return_val = $config_obj->get_hl7_entry( $key, $subkey, $db_format );
      next if !$return_val;

      unless($subkey eq $dne_name) {
        ok( $return_val, "can call \$config_obj->get_hl7_entry() with parameters '$key', '$subkey'" );
      }
      my $expected_value = $get_hl7_entry{$key}->{$subkey};
      $expected_value =~ s/\W+/_/g if $db_format;
      is( $return_val, $expected_value, "\$config_obj->get_hl7_entry() returned '$return_val' for '$key', '$subkey'" );
    }
  }
}
$return_val = $config_obj->get_hl7_entry();
ok( !$return_val, 'can\'t call $config_obj->get_hl7_entry() without params' );

my (%info, %order, %placers, %seen);
foreach my $test_type (keys(%get_hl7_field)) {
  foreach my $placer (keys(%{ $get_hl7_field{$test_type} })) {
    my ($type, $position) = split(/-/, $placer);
    my ($field, $subfield) = split(/\./, $position);
    my ($name, $len) = split(/\:/, $get_hl7_field{$test_type}->{$placer});

    unless($seen{"$test_type-$type-$name"}++) {
      $placers{$test_type}->{$type}->{$name} = $placer;
    }
    $info{$test_type}->{$type}->{$name} = {'name' => $name, 'field' => $field, 'subfield' => $subfield};
  }
}
foreach my $test_type (keys(%info)) {
  foreach my $message_type (keys(%{ $info{$test_type} })) {
    $order{$test_type}{$message_type} = [
      sort {
          $info{$test_type}{$message_type}{$a}->{'field'}    <=> $info{$test_type}{$message_type}{$b}->{'field'} ||
          $info{$test_type}{$message_type}{$a}->{'subfield'} <=> $info{$test_type}{$message_type}{$b}->{'subfield'}
        }
        keys %{ $info{$test_type}{$message_type} }
    ];
  }
}

## test get_hl7_column_placer
foreach my $test_type (keys(%placers)) {
  foreach my $message_type (keys(%{ $placers{$test_type} })) {
    foreach my $column_name (keys(%{ $placers{$test_type}->{$message_type} }), $dne_name) {
      my $expected_value = $placers{$test_type}->{$message_type}->{$column_name};
      is($expected_value, $config_obj->get_hl7_column_placer($test_type, $message_type, $column_name), "got expected placer for $test_type-$message_type-$column_name from get_hl7_placer");
    }
  }
}

## test get_hl7_column_order
foreach my $test_type (keys(%order), $dne_name) {
  foreach my $message_type (keys(%{$order{$test_type}}), $dne_name) {
    my $value = $config_obj->get_hl7_column_order($test_type, $message_type);
    if ($test_type eq $dne_name || $message_type eq $dne_name) {
      isa_ok($value, ref [], 'correct return type from get_hl7_column_order');
      is(@{$value}, 0, 'empty return from get_hl7_column_order');
    } else {
      is_deeply($value, $order{$test_type}->{$message_type}, 'got expected column order');
    }
  }
}

## test get_hl7_field()
foreach $type ( keys %get_hl7_field, undef ) {
    foreach $placer ( keys %{ $get_hl7_field{$type} }, undef, $dne_name ) {
        my $return_val = $config_obj->get_hl7_field( $type, $placer );
        if (defined $type && defined $placer && $placer ne $dne_name) {
          ok( $return_val, "can call \$config_obj->get_hl7_field() with parameters '$key', '$subkey'" );
          is( $return_val, $get_hl7_field{$type}->{$placer}, "\$config_obj->get_hl7_field() returned $return_val for '$key', '$subkey'" );
        } elsif ($placer ne $dne_name) {
          ok( !$return_val, "can't call \$config_obj->get_hl7_field() with parameters '$key', '$subkey'");
        }
    }
}
$return_val = $config_obj->get_hl7_field();
ok( !$return_val, 'can\'t call $config_obj->get_hl7_field() without params' );
$return_val = $config_obj->get_hl7_field($type, '');
ok( !$return_val, 'can\'t call $config_obj->get_hl7_field() without params' );
$return_val = $config_obj->get_hl7_field('', $placer);
ok( !$return_val, 'can\'t call $config_obj->get_hl7_field() without params' );

## test save_config_xml()
ok( $config_obj->save_config_xml(), 'can call $obj->save_config_xml()' );
unlike($IBEX::Results::Config::errstr, qr/\S/, 'No error string set from $obj->save_config_xml()');

## test set_entry()
$key     = 'abnormalarrow';
$val     = 'N';
$default = 1;
ok( $config_obj->set_entry( $key, $val, $default ), 'can call $config_obj->set_entry()' );
$return_val = check_set_entry( $config_obj, $default, $key, $val );
is( $return_val, 1, '$config_obj->set_entry() entry set' );

$key = 'abnormalarrow3';
ok( $config_obj->set_entry( $key, $val, $default ), 'can call $config_obj->set_entry()' );
$return_val = check_set_entry( $config_obj, $default, $key, $val );
is( $return_val, 1, '$config_obj->set_entry() repeat entry set' );

$key = 'abnormalarrow2';
$val = ['a', 'b', 'c'];
is($config_obj->set_entry( $key, $val, $default ), undef, "can't call set_entry with an incorrect reference" );

$val = { 'a' => 1, 'b' => 2, 'c' => 3 };
$default = 0;
$config_obj->set_entry( $key, $val, $default );
$return_val = check_set_entry( $config_obj, $default, $key, $val );
is($return_val, 1, '$config_obj->set_entry() hash ref entry set');

$val = { 'a' => 2, 'b' => 3, 'c' => 4};
$config_obj->set_entry( $key, $val, $default );
$return_val = check_set_entry( $config_obj, $default, $key, $val );
is($return_val, 1, '$config_obj->set_entry() hash ref entry set');

$return_val = 1;
$return_val = $config_obj->set_entry();
ok( $return_val !~ /\S/, 'can\'t call $config_obj->set_entry() without params $key, $val,' );

$return_val = 1;
$return_val = $config_obj->set_entry($key);
ok( $return_val !~ /\S/, 'can\'t call $config_obj->set_entry() without params $key, $val,' );

$return_val = 1;
$return_val = $config_obj->set_entry( '', $val );
ok( $return_val !~ /\S/, 'can\'t call $config_obj->set_entry() without params $key, $val,' );

# Restore original configresults.xml file
unlink($config);
if (-e $config . '.bak') {
  move($config.'.bak', $config);
}

################################################################################
##
##  Subname: parse_configresults_xml
##
##  Input: $file_name                - path to configresults.xml
##         $get_entry_ref            - reference to %get_entry
##         $get_hl7_column_value_ref - reference to %get_hl7_column_value
##         $get_hl7_entry_ref        - reference to %get_hl7_entry
##         $get_hl7_field_ref        - reference to %get_hl7_field
##
##  Return: N\A
##
##  Description: parses the configresults.xml file and initializes hashes
##               for testing
##
################################################################################
sub parse_configresults_xml {
    my( $file_name, $get_entry_ref, $get_hl7_column_value_ref, $get_hl7_entry_ref, $get_hl7_field_ref ) = @_;

    my $xml = new XML::Simple;
    my $data = $xml->XMLin( $file_name, ForceArray => ['display_type'] );

    my %seen;
    foreach my $key1 ( ( 'site', 'default' ) ) {
        foreach my $key2 ( ( 'global_settings', 'HL7_settings' ) ) {
            foreach my $key3 ( ( 'entry', 'HL7_entry' ) ) {
                if ( $key3 eq 'HL7_entry' ) {
                    foreach my $hl7_key ( keys %{ $data->{$key1}->{$key2}->{$key3} } ) {
                        next if $seen{$hl7_key}++;
                        if ( $data->{$key1}->{$key2}->{$key3}->{$hl7_key} ) {
                            $get_hl7_entry_ref->{$hl7_key} = $data->{$key1}->{$key2}->{$key3}->{$hl7_key};
                            foreach my $dtype ( @{ $data->{$key1}->{$key2}->{$key3}->{$hl7_key}{'display_type'} } ) {
                                my $segment  = $data->{$key1}->{$key2}->{$key3}->{$hl7_key}->{'segment'};
                                my $field    = $data->{$key1}->{$key2}->{$key3}->{$hl7_key}->{'field'};
                                my $subfield = $data->{$key1}->{$key2}->{$key3}->{$hl7_key}->{'subfield'};
                                my $max_size = $data->{$key1}->{$key2}->{$key3}->{$hl7_key}->{'max_size'};

                                $get_hl7_field_ref->{$dtype}->{"$segment-$field.$subfield"} = "$hl7_key:$max_size";
                            }
                        }
                    }
                }
                foreach my $ky ( keys %{ $data->{$key1}->{$key2}->{$key3} } ) {
                    foreach my $key4 ( ( 'default test name', 'dept names', 'flags', 'lab sources', 'message types', 'graph match', 'date labels' ) )
                    {
                        if ( exists $data->{$key1}->{$key2}->{$key3}->{$key4}->{'entry_key'} ) {
                            $get_entry_ref->{$key4} = $data->{$key1}->{$key2}->{$key3}->{$key4}->{'entry_key'};
                        }

                        next if $data->{$key1}->{$key2}->{$key3}->{$ky}->{'column_name'} !~ /\S/;
                        $get_hl7_column_value_ref->{ $data->{$key1}->{$key2}->{$key3}->{$ky}->{'column_name'} } = $ky;
                    }
                }
            }
        }
    }
    return;
}

################################################################################
##
##  Subname: check_set_entry
##
##  Input: $obj - Reference to object
##         $def - default flag
##         $key - item to change
##         $val - value to change
##
##  Return: 1 = success
##          0 = fail
##
##  Description: checks the call to set_entry
##
################################################################################
sub check_set_entry {
    my( $obj, $def, $key, $val ) = @_;

    my $section = 'site';
    $section = 'default' if $def == 1;
    if (ref $val) {
      foreach my $sub_key (keys %{$val}) {
        return 0 if ($obj->{'config_info'}->{$section}->{'global_settings'}->{'entry'}->{$key}->{'entry_key'}->{$sub_key}->{'value'} != $val->{$sub_key});
      }
      return 1;
    } else {
      return 1 if $obj->{'config_info'}->{$section}->{'global_settings'}->{'entry'}->{$key}->{'value'} == $val;
    }
    return 0;
}

__DATA__
<results_config>
  <default name="HL7_settings">
    <HL7_entry name="account number" column_name="" column_order="" field="18" max_size="14" repeat_code="" repeat_special="" replace="" segment="PID" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="message type" column_name="" column_order="" field="8" max_size="3" repeat_code="" repeat_special="" replace="" segment="MSH" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="name" column_name="" column_order="" field="4" max_size="80" repeat_code="" repeat_special="" replace="" segment="OBR" subfield="1">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="observation date" column_name="" column_order="" field="7" max_size="12" repeat_code="" repeat_special="date" replace="" segment="OBR" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="order number" column_name="" column_order="" field="2" max_size="20" repeat_code="" repeat_special="" replace="" segment="OBR" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="order number 1" column_name="" column_order="" field="4" max_size="20" repeat_code="" repeat_special="" replace="" segment="OBR" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="ordering provider fname" column_name="" column_order="" field="16" max_size="20" repeat_code="" repeat_special="" replace="" segment="OBR" subfield="1">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="ordering provider lname" column_name="" column_order="" field="16" max_size="20" repeat_code="" repeat_special="" replace="" segment="OBR" subfield="2">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="source" column_name="" column_order="" field="2" max_size="20" repeat_code="" repeat_special="" replace="" segment="MSH" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="specimen date" column_name="" column_order="" field="14" max_size="12" repeat_code="" repeat_special="date" replace="" segment="OBR" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="status" column_name="" column_order="" field="1" max_size="20" repeat_code="" repeat_special="" replace="" segment="ORC" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="status description" column_name="" column_order="" field="25" max_size="20" repeat_code="" repeat_special="" replace="" segment="OBR" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="tests^comment" column_name="" column_order="" field="3" max_size="200" repeat_code="A" repeat_special="" replace="" segment="NTE" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="tests^date" column_name="Date" column_order="5" field="14" max_size="12" repeat_code="R" repeat_special="date" replace="observation date" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="tests^flag" column_name="" column_order="" field="8" max_size="20" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
    </HL7_entry>
    <HL7_entry name="tests^link" column_name="" column_order="" field="2" linkref="OBX-5.0" max_size="200" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="tests^name" column_name="Measurement" column_order="1" field="3" max_size="80" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="1">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="tests^range" column_name="Range" column_order="4" field="7" max_size="20" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
    </HL7_entry>
    <HL7_entry name="tests^result" column_name="Result" column_order="2" field="5" max_size="20" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
    </HL7_entry>
    <HL7_entry name="tests^status" column_name="S" column_order="6" field="11" max_size="2" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
    </HL7_entry>
    <HL7_entry name="tests^text" column_name="" column_order="" field="5" max_size="200" repeat_code="A" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="tests^units" column_name="Units" column_order="3" field="6" max_size="20" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
    </HL7_entry>
  </default>
  <default name="global_settings">
    <entry name="ENTER ON CHART" desc="display Enter button to write results to chart (Y/N)" value="Y" />
    <entry name="ENTERRAD" desc="switch to enter rad results into chart or not (Y/N)" value="Y" />
    <entry name="OMITPRELIMINARY" desc="omit preliminary results (Y/N)" value="N" />
    <entry name="PRINTSTATUS" desc="switch to enter test status into chart or not (Y/N)" value="N" />
    <entry name="RESULT_DIAGNOSIS" desc="display result diagnosis (Y/N)" value="Y" />
    <entry name="abnormalarrow" desc="switch to display the abnormal flag arrows or not (Y/N)" value="Y" />
    <entry name="abnormalchart" desc="switch to print the abnormal codes on the chart or not (Y/N)" value="N" />
    <entry name="abnormalflag" desc="switch to display the abnormal flag with results or not (Y/N)" value="N" />
    <entry name="abnormalonly" desc="switch to display option for the critical only or not (Y/N)" value="Y" />
    <entry name="date labels" desc="labels for OBR result dates">
      <entry_key name="observation" value="Observe DT: " />
      <entry_key name="specimen" value="Collection DT: " />
    </entry>
    <entry name="default test name" desc="Default test name(department1&amp;test name1^department2&amp;test name2...)">
      <entry_key name="" value="Other Result" />
      <entry_key name="LAB" value="Lab Result" />
      <entry_key name="RAD" value="Radiology Result" />
    </entry>
    <entry name="dept names" desc="Department descriptions for different results (chart description&amp;dept value)">
      <entry_key name="LAB" value="LABORATORY" />
      <entry_key name="MIC" value="MICROBIOLOGY" />
      <entry_key name="RAD" value="RADIOLOGY" />
    </entry>
    <entry name="flags" desc="abnormal flag values and descriptions (value1&amp;desc1^value2&amp;desc2...)">
      <entry_key name="A" value="ABNORMAL" />
      <entry_key name="H" value="HIGH" />
      <entry_key name="HH" value="HIGH CRITICAL" />
      <entry_key name="L" value="LOW" />
      <entry_key name="LL" value="LOW CRITICAL" />
    </entry>
    <entry name="graph match" desc="Fields we use to match result values for graphing (result/test - field_name1:field_name2)">
      <entry_key name="result" value="name" />
      <entry_key name="test" value="name" />
    </entry>
    <entry name="highlight entire row" desc="tests that have flags will get their entire row highlighted (1 or 0)" value="1" />
    <entry name="lab sources" desc="Department flags for different results (display type&amp;dept value)">
      <entry_key name="LAB" value="LAB" />
      <entry_key name="MIC" value="RAD" />
      <entry_key name="RAD" value="RAD" />
    </entry>
    <entry name="less_prominent_columns" desc="named columns will appear less prominent in results screen">
      <entry_key name="Date" />
      <entry_key name="Diagnosis" />
      <entry_key name="S" />
    </entry>
    <entry name="message types" desc="HL7 message type values for statuses and results">
      <entry_key name="ORM" value="status" />
      <entry_key name="ORU" value="result" />
      <entry_key name="OSU" value="status" />
    </entry>
    <entry name="overwrite" desc="enable switch from most current to all results/display all results always (1 or 0)" value="1" />
    <entry name="preserve comment format" desc="preserve comment format or not (1 or 0) " value="1" />
    <entry name="preserve fixed format" desc="preserve fixed format or not (1 or 0)" value="0" />
    <entry name="preserve result format" desc="preserve result format or not (1 or 0)" value="1" />
    <entry name="print table format" desc="print lab results in table format or not (1 or 0) " value="1" />
    <entry name="status_color" desc="status update flag values and display styles (value1&amp;color1^value2&amp;color2...)">
      <entry_key name="CA" value="#FFFF80" />
      <entry_key name="NW" value="#FF0000" />
      <entry_key name="OC" value="#0080FF" />
      <entry_key name="RC" value="#757575" />
      <entry_key name="SC" value="#FF80FF" />
    </entry>
    <entry name="status_flags" desc="status update flag values and descriptions (value1&amp;desc1^value2&amp;desc2...)">
      <entry_key name="CA" value="Cancel Order" />
      <entry_key name="NW" value="New Order" />
      <entry_key name="OC" value="Completed Order" />
      <entry_key name="RC" value="Receive Order" />
      <entry_key name="SC" value="Status Change" />
    </entry>
    <entry name="status_style_class" desc="status update flag values and display styles (value1&amp;color1^value2&amp;color2...)">
      <entry_key name="CA" value="background-color: #FFFF80;" />
      <entry_key name="NW" value="background-color: #FF0000;" />
      <entry_key name="OC" value="background-color: #0080FF;" />
      <entry_key name="RC" value="background-color: #757575;" />
      <entry_key name="SC" value="background-color: #FF80FF;" />
    </entry>
  </default>
  <site name="HL7_settings">
    <HL7_entry name="account number" column_name="" column_order="" field="18" max_size="14" repeat_code="" repeat_special="" replace="" segment="PID" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="message type" column_name="" column_order="" field="8" max_size="3" repeat_code="" repeat_special="" replace="" segment="MSH" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="name" column_name="" column_order="" field="4" max_size="80" repeat_code="" repeat_special="" replace="" segment="OBR" subfield="1">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="observation date" column_name="" column_order="" field="7" max_size="12" repeat_code="" repeat_special="date" replace="" segment="OBR" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="order number" column_name="" column_order="" field="2" max_size="20" repeat_code="" repeat_special="" replace="" segment="OBR" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="order number 1">
    </HL7_entry>
    <HL7_entry name="ordering provider fname" column_name="" column_order="" field="16" max_size="20" repeat_code="" repeat_special="" replace="" segment="OBR" subfield="1">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="ordering provider lname" column_name="" column_order="" field="16" max_size="20" repeat_code="" repeat_special="" replace="" segment="OBR" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="source" column_name="" column_order="" field="2" max_size="20" repeat_code="" repeat_special="" replace="" segment="MSH" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="specimen date" column_name="" column_order="" field="14" max_size="12" repeat_code="" repeat_special="date" replace="" segment="OBR" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="status" column_name="" column_order="" field="1" max_size="20" repeat_code="" repeat_special="" replace="" segment="ORC" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="status description">
    </HL7_entry>
    <HL7_entry name="tests^comment" column_name="" column_order="" field="3" max_size="200" repeat_code="A" repeat_special="" replace="" segment="NTE" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="tests^date" column_name="Date" column_order="5" field="14" max_size="12" repeat_code="R" repeat_special="date" replace="observation date" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="tests^flag" column_name="" column_order="" field="8" max_size="20" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
    </HL7_entry>
    <HL7_entry name="tests^link" column_name="" column_order="" field="2" linkref="OBX-5.0" max_size="200" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="tests^name" column_name="Measurement" column_order="1" field="3" max_size="80" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="1">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="tests^range" column_name="Range" column_order="4" field="7" max_size="20" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
    </HL7_entry>
    <HL7_entry name="tests^result" column_name="Result" column_order="2" field="5" max_size="20" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
    </HL7_entry>
    <HL7_entry name="tests^status" column_name="S" column_order="6" field="11" max_size="2" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
    </HL7_entry>
    <HL7_entry name="tests^text" column_name="" column_order="" field="5" max_size="200" repeat_code="A" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="tests^units" column_name="Units" column_order="3" field="6" max_size="20" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
    </HL7_entry>
  </site>
  <site name="global_settings">
    <entry name="ENTERRAD" desc="to enter rad results (Y/N)" value="Y" />
    <entry name="OMITPRELIMINARY" desc="omit prelim results (Y/N)" value="N" />
    <entry name="PRINTSTATUS" desc="switch to enter test status into chart or not (Y/N)" value="N" />
    <entry name="RESULT_DIAGNOSIS" desc="display result diagnosis (Y/N)" value="Y" />
    <entry name="abnormalarrow" desc="switch to display the abnormal flag arrows or not (Y/N)" value="Y" />
    <entry name="abnormalchart" desc="switch to print the abnormal codes on the chart or not (Y/N)" value="N" />
    <entry name="abnormalflag" desc="switch to display the abnormal flag with results or not (Y/N)" value="N" />
    <entry name="abnormalonly" desc="switch to display option for the critical only or not (Y/N)" value="Y" />
    <entry name="date labels" desc="labels for OBR result dates">
      <entry_key name="observation" value="Observe DT: " />
      <entry_key name="specimen" value="Collection DT: " />
    </entry>
    <entry name="default test name" desc="Default test name(department1&amp;test name1^department2&amp;test name2...)">
      <entry_key name="" value="Other Result" />
      <entry_key name="LAB" value="Lab Result" />
      <entry_key name="RAD" value="Radiology Result" />
    </entry>
    <entry name="dept names" desc="Department descriptions for different results (chart description&amp;dept value)">
      <entry_key name="LAB" value="LABORATORY" />
      <entry_key name="MIC" value="MICROBIOLOGY" />
      <entry_key name="RAD" value="RADIOLOGY" />
    </entry>
    <entry name="flags" desc="abnormal flag values and descriptions (value1&amp;desc1^value2&amp;desc2...)">
      <entry_key name="A" value="ABNORMAL" />
      <entry_key name="H" value="HIGH" />
      <entry_key name="HH" value="HIGH CRITICAL" />
      <entry_key name="L" value="LOW" />
      <entry_key name="LL" value="LOW CRITICAL" />
    </entry>
    <entry name="graph match" desc="Fields we use to match result values for graphing (result/test - field_name1:field_name2)">
      <entry_key name="result" value="name" />
      <entry_key name="test" value="name" />
    </entry>
    <entry name="lab sources" desc="Department flags for different results (display type&amp;dept value)">
      <entry_key name="LAB" value="LAB" />
      <entry_key name="MIC" value="RAD" />
      <entry_key name="RAD" value="RAD" />
    </entry>
    <entry name="message types" desc="HL7 message type values for statuses and results">
      <entry_key name="ORM" value="status" />
      <entry_key name="ORU" value="result" />
      <entry_key name="OSU" value="status" />
    </entry>
    <entry name="overwrite" desc="option to overwrite old results or not (1 or 0)" value="1" />
    <entry name="preserve comment format" desc="preserve comment format or not (1 or 0) " value="1" />
    <entry name="preserve fixed format" desc="preserve fixed format or not (1 or 0)" value="0" />
    <entry name="preserve result format" desc="preserve result format or not (1 or 0)" value="1" />
    <entry name="print table format" desc="print lab results in table format or not (1 or 0) " value="1" />
    <entry name="status_color" desc="status update flag values and display colors (value1&amp;color1^value2&amp;color2...)">
      <entry_key name="CA" value="#FFFF80" />
      <entry_key name="NW" value="#FF0000" />
      <entry_key name="OC" value="#0080FF" />
      <entry_key name="RC" value="#757575" />
      <entry_key name="SC" value="#FF80FF" />
    </entry>
    <entry name="status_flags" desc="status update flag values and descriptions (value1&amp;desc1^value2&amp;desc2...)">
      <entry_key name="CA" value="Cancel Order" />
      <entry_key name="NW" value="New Order" />
      <entry_key name="OC" value="Completed Order" />
      <entry_key name="RC" value="Receive Order" />
      <entry_key name="SC" value="Started Order" />
    </entry>
  </site>
</results_config>