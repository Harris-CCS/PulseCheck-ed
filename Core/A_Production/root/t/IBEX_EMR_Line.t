use strict;

use Test::More qw/no_plan/;

use_ok('Test::Exception');
use_ok('TestMethods');
use_ok('IBEX::EMR');
use_ok('IBEX::Escape');
use_ok('IBEX::Time');

my %header = (
  'sys_time'   => IBEX::Time::timestamp(),
  'user'       => 1, ## user doesn't actually matter
  'losecs'     => 123456,
  'level'      => 'Y', ## indicate a level II part was used
  'doc_id'     => 'fd9b5e23',
  'status'     => IBEX::EMR::INACTIVE(),
  'no_link'    => 1,
  'table_xref' => 'alg',
  'chart_xref' => 88133687,
  'user_time'  => IBEX::Time::subtract_minutes(30),
);

my %params = (%header, 'nct' => IBEX::EMR::NCT_ALLERGY(), 'section' => 'testing', 'part' => 'testing part', 'data' => '^C=junk',);

## Test for name-side cbd and clinical ID
my $line = test_object('IBEX::EMR::Line', \%params);

foreach my $line_part (keys %params) {
  next if $line_part eq 'data';
  is($line->$line_part(), $params{$line_part}, "$line_part was properly set");
}

my $data = $line->data();
is(scalar(@{$data}), 1, 'data has one entry');
isa_ok($data->[0], 'IBEX::EMR::Line::DataSegment', 'the object in data is an IBEX::EMR::Line::DataSegment');

dies_ok(sub { $data->junk() }, 'Calling a property that does not exist dies');

my $header = join IBEX::EMR::Line::DELIMITER_HEADER(), @header{ @{IBEX::EMR::Line::HEADER_SEGMENTS()} };
my $text = join IBEX::EMR::Line::DELIMITER_LINE(), $header, @params{ @{IBEX::EMR::Line::PART_SEGMENTS()}, 'data' };

is($line->get_text(), $text, 'Text of line is correct');

## Test passing in a line from the chart
$line = test_object('IBEX::EMR::Line', $text);
foreach my $line_part (keys %params) {
  next if $line_part eq 'data';
  is($line->$line_part(), $params{$line_part}, "$line_part was properly set");
}
is($line->get_text(), $text, 'Text of line is correct');

my $vs_data = '120/80^^^98^^^6/2/2009 09:00';
$line = IBEX::EMR::Line->new({'nct' => IBEX::EMR::NCT_FLOWSHEET(), 'data' => $vs_data});
is($line->emr_line()->{'data'}, $vs_data, 'The data array returns the string we sent in for a Flowsheet entry');

$vs_data = 'something^attributes^would^look^like';
$line = IBEX::EMR::Line->new({'nct' => IBEX::EMR::NCT_FLOWSHEET_VS(), 'data' => $vs_data});
is($line->emr_line()->{'data'}, $vs_data, 'The data array returns the string we sent in for a Flowsheet attributes entry');

## Check that writing the line will set the sys_time (handle the possibility that the seconds change, and assume we aren't at 00 seconds)
$line->get_text();
my $now = IBEX::Time::timestamp();
ok(($line->sys_time() == $now || $line->sys_time() eq ($now - 1)), 'getting the text sets the sys_time correctly');


$line = IBEX::EMR::Line->new();
my $fake_data_segment_1 = IBEX::EMR::Line::DataSegment->new({'type' => IBEX::EMR::Line::DataSegment::TYPE_CHECKBOX(), 'value' => 6});
my $fake_data_segment_2 = IBEX::EMR::Line::DataSegment->new({'type' => IBEX::EMR::Line::DataSegment::TYPE_TEXT(), 'value' => 'some text'});

$line->data($fake_data_segment_1);
is($line->data()->[0], $fake_data_segment_1, 'Can set data to an IBEX::EMR::Line::DataSegment properly');

my @total_data = ($fake_data_segment_1, $fake_data_segment_2);
$line->data(\@total_data);
is_deeply($line->data(), \@total_data, 'Can set data to an array of IBEX::EMR::Line::DataSegment objects properly');
