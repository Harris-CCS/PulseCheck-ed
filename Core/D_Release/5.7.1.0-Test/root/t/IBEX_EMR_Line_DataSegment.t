use strict;

use Test::More qw/no_plan/;

use_ok('Test::Exception');
use_ok('TestMethods');
use_ok('IBEX::EMR::Line::DataSegment');
use_ok('IBEX::Escape');

my $unescaped_value = "1|2^3&4\n5<6";
my $escaped_value = IBEX::Escape::chart_escape($unescaped_value);

#NAME_SEGMENTS  => [qw(inactivate_line chart_writer javascript cbd risk clinical_id)],
#VALUE_SEGMENTS => [qw(value cbd abnormal clinical_id)],

my $delimiter = IBEX::EMR::Line::DataSegment::DELIMITER();
my $name_val_delimiter = IBEX::EMR::Line::DataSegment::NAME_VAL_DELIMITER();

my $cbd = 'fake_cbd';
my $risk = 2;
my $clinical_id = 'test_id';
my $type = IBEX::EMR::Line::DataSegment::TYPE_TEXT();

lives_ok(sub { IBEX::EMR::Line::DataSegment->new(); }, 'new() lives without any parameters');
  
my %params = ('cbd' => $cbd, 'risk' => $risk, 'clinical_id' => $clinical_id, 'value' => $unescaped_value, 'type' => $type);

## Test for name-side cbd and clinical ID
my $segment = test_object('IBEX::EMR::Line::DataSegment', \%params, 1);
my $text = $delimiter . $type . $delimiter . $delimiter . $cbd . $delimiter . $risk . $delimiter . $clinical_id . $name_val_delimiter . $escaped_value;
isnt($segment->value(), $escaped_value, 'Value was not escaped');
is($segment->get_text(), $text, 'String representation of segment is correct');

## Test for value-side cbd and clinical ID
$type = IBEX::EMR::Line::DataSegment::TYPE_CHECKBOX();
$params{'type'} = $type;

$segment = IBEX::EMR::Line::DataSegment->new(\%params, 1);
my $text_with_trailing_delimiter = $delimiter . $type . $delimiter . $delimiter . $delimiter . $risk . $delimiter. $name_val_delimiter . $escaped_value . $delimiter . $cbd . $delimiter . $delimiter . $clinical_id;
my $text_wo_trailing_delimiter = $delimiter . $type . $delimiter . $delimiter . $delimiter . $risk . $name_val_delimiter . $escaped_value . $delimiter . $cbd . $delimiter . $delimiter . $clinical_id;
isnt($segment->value(), $escaped_value, 'Value was not escaped');
is($segment->get_text(), $text_wo_trailing_delimiter, 'String representation of segment is correct w/o trailing delimiter');
$segment->keep_trailing_delimiter(1);
is($segment->get_text(), $text_with_trailing_delimiter, 'String representation of segment is correct w/ trailing delimiter');

$segment = IBEX::EMR::Line::DataSegment->new({
  'type' => IBEX::EMR::Line::DataSegment::TYPE_TEXT(),
  'score' => IBEX::EMR::Line::DataSegment::ADD_TO_SCORE(),
});

is($segment->type(), IBEX::EMR::Line::DataSegment::TYPE_TEXT(), 'type() was not changed when the entry should add to the score');
is($segment->chart_writer(), uc IBEX::EMR::Line::DataSegment::TYPE_TEXT(), 'type is capitalized in chart_writer when added to the score');

my $label = 'this is a test';
$segment->label($label);
is($segment->chart_writer(), uc(IBEX::EMR::Line::DataSegment::TYPE_TEXT()) . $label, 'chart_writer properly has the label when it is a text type');

$segment->type(IBEX::EMR::Line::DataSegment::TYPE_CHECKBOX());
is($segment->chart_writer(), uc IBEX::EMR::Line::DataSegment::TYPE_CHECKBOX(), 'chart_writer changed after type changed and checkbox type does not have a label');

$segment->score('');
is($segment->chart_writer(), IBEX::EMR::Line::DataSegment::TYPE_CHECKBOX(), 'chart_writer changed after score changed');

$segment->score(IBEX::EMR::Line::DataSegment::FORCE_HIGH_SCORE());
is($segment->chart_writer(), IBEX::EMR::Line::DataSegment::TYPE_EM_CAVEAT(), 'Forcing a high score gets the EM Caveat set in chart_writer');

$segment->score(IBEX::EMR::Line::DataSegment::FORCE_HIGH_ROS());
my $high_ros_chart_writer = IBEX::EMR::Line::DataSegment::TYPE_HIGH_ROS() . IBEX::EMR::Line::DataSegment::MODIFIER_HIGH_ROS();
is($segment->chart_writer(), $high_ros_chart_writer, 'High ROS checkbox has the proper value in chart_writer');

$segment->value('junk');
is($segment->chart_writer(), $high_ros_chart_writer, 'changing the value did not change the chart_writer');

$segment->type(IBEX::EMR::Line::DataSegment::TYPE_CALENDAR());
$segment->abnormal(1);
$segment->label('');
is($segment->chart_writer(), IBEX::EMR::Line::DataSegment::TYPE_ABNORMAL(), 'Setting a calendar entry to be abnormal has an abnormal chart_writer type');

my $cbd_value_side = $cbd . ' on the value side';
my $clin_id_value_side = $clinical_id . ' on the value side';

## Test things that can happen on either name or value side
$segment = IBEX::EMR::Line::DataSegment->new("^^^$cbd^^$clinical_id=^$cbd_value_side^U^$clin_id_value_side");
is($segment->cbd(), $cbd_value_side, 'A cbd on the value side takes precendence over one on the name side');
is($segment->clinical_id(), $clin_id_value_side, 'A clinical id on the value side takes precendence over one on the name side');
ok($segment->abnormal(), 'Abnormal is set when done only on the value side');

$segment = IBEX::EMR::Line::DataSegment->new({'type' => IBEX::EMR::Line::DataSegment::TYPE_CHECKBOX(), 'abnormal' => 1});
like($segment->get_text(), qr/\Q$delimiter$delimiter\EU$/, 'Setting abnormal to 1 on a value-side type marks the value side correctly');

$segment = IBEX::EMR::Line::DataSegment->new({'type' => IBEX::EMR::Line::DataSegment::TYPE_CALENDAR(), 'label' => $label});
like($segment->chart_writer(), qr/$label$/, 'label appears in chart_writer for a calendar type');
$segment->abnormal(1);
my $abnormal_type = IBEX::EMR::Line::DataSegment::TYPE_ABNORMAL();
like($segment->chart_writer(), qr/^$abnormal_type/, 'Setting type to calendar and making it abnormal has chart_writer return an abnormal type');