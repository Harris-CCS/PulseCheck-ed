# Automated tests for IBEX::Results::Levels
use strict;

use Test::More 'no_plan';
use_ok('IBEX::Results::Levels');

my $levels_obj;
ok( $levels_obj = IBEX::Results::Levels->new({}), 'can create object IBEX::Results::Levels passing in $self' );

ok( $levels_obj = IBEX::Results::Levels->new(), 'can create object IBEX::Results::Levels' );
isa_ok( $levels_obj, 'IBEX::Results::Levels', 'object $levels_obj' );

can_ok( $levels_obj, 'get_level', 'get_style_class' );

## test get_level()
$levels_obj->{'codes'}->{'H'} = IBEX::Results::Levels::HIGH_CRITICAL_RESULT_FLAG();
my $data = {
          'status' => 'F',
          'range'  => '133-145',
          'flag'   => 'H',
          'result' => '148',
        };
my $return_val = $levels_obj->get_level($data);
is( $return_val, IBEX::Results::Levels::HIGH_CRITICAL_RESULT_FLAG(), 'can call $levels_obj->get_level() where codes key exists' );
delete $levels_obj->{'codes'};

$return_val = $levels_obj->get_level($data);
is( $return_val, IBEX::Results::Levels::HIGH_CRITICAL_RESULT_FLAG(), "can call \$levels_obj->get_level() where range is $data->{'range'} and result is $data->{'result'}" );

$data->{'result'} = '130';
$return_val = $levels_obj->get_level($data);
is( $return_val, IBEX::Results::Levels::LOW_CRITICAL_RESULT_FLAG(), "can call \$levels_obj->get_level() where range is $data->{'range'} and result is $data->{'result'}" );

$data->{'result'} = '140';
$return_val = $levels_obj->get_level($data);
is( $return_val, undef, "can call \$levels_obj->get_level() where range is $data->{'range'} and result is $data->{'result'}" );

$data->{'range'} = 'A-B';
$return_val = $levels_obj->get_level($data);
is( $return_val, undef, "can call \$levels_obj->get_level() where range is $data->{'range'} and result is $data->{'result'}" );

$data->{'result'} = 'A';
$return_val = $levels_obj->get_level($data);
is( $return_val, undef, "can call \$levels_obj->get_level() where range is $data->{'range'} and result is $data->{'result'}" );

$data->{'range'} = '140-A';
$return_val = $levels_obj->get_level($data);
is( $return_val, undef, "can call \$levels_obj->get_level() where range is $data->{'range'} and result is $data->{'result'}" );

$data->{'range'} = 'B-160';
$return_val = $levels_obj->get_level($data);
is( $return_val, undef, "can call \$levels_obj->get_level() where range is $data->{'range'} and result is $data->{'result'}" );

$data->{'range'} = '133-145';
$data->{'result'} = '130';
$return_val = $levels_obj->get_level($data);
is( $return_val, IBEX::Results::Levels::LOW_CRITICAL_RESULT_FLAG(), "can call \$levels_obj->get_level() where range is $data->{'range'} and result is $data->{'result'}" );

$data->{'result'} = '-148';
$return_val = $levels_obj->get_level($data);
is( $return_val, IBEX::Results::Levels::LOW_CRITICAL_RESULT_FLAG(), "can call \$levels_obj->get_level() where range is $data->{'range'} and result is $data->{'result'}" );

$data->{'range'} = '133-';
$data->{'result'} = '130';
$return_val = $levels_obj->get_level($data);
is( $return_val, undef, "can call \$levels_obj->get_level() where range is $data->{'range'} and result is $data->{'result'}" );

$data->{'range'} = '<145';
$return_val = $levels_obj->get_level($data);
is( $return_val, undef, "can call \$levels_obj->get_level() where range is $data->{'range'} and result is $data->{'result'}" );

$data->{'result'} = '160';
$return_val = $levels_obj->get_level($data);
is( $return_val, IBEX::Results::Levels::HIGH_CRITICAL_RESULT_FLAG(), "can call \$levels_obj->get_level() where range is $data->{'range'} and result is $data->{'result'}" );

$data->{'result'} = 'A';
$return_val = $levels_obj->get_level($data);
is( $return_val, undef, "can call \$levels_obj->get_level() where range is $data->{'range'} and result is $data->{'result'}" );

$data->{'range'} = '<B';
$return_val = $levels_obj->get_level($data);
is( $return_val, undef, "can call \$levels_obj->get_level() where range is $data->{'range'} and result is $data->{'result'}" );

$data->{'range'} = '>145';
$data->{'result'} = '130';
$return_val = $levels_obj->get_level($data);
is( $return_val, IBEX::Results::Levels::LOW_CRITICAL_RESULT_FLAG(), "can call \$levels_obj->get_level() where range is $data->{'range'} and result is $data->{'result'}" );

$data->{'result'} = '160';
$return_val = $levels_obj->get_level($data);
is( $return_val, undef, "can call \$levels_obj->get_level() where range is $data->{'range'} and result is $data->{'result'}" );

$data->{'result'} = 'A';
$return_val = $levels_obj->get_level($data);
is( $return_val, undef, "can call \$levels_obj->get_level() where range is $data->{'range'} and result is $data->{'result'}" );

$data->{'range'} = '>B';
$return_val = $levels_obj->get_level($data);
is( $return_val, undef, "can call \$levels_obj->get_level() where range is $data->{'range'} and result is $data->{'result'}" );

$data = {
  'status' => 'F',
  'range'  => 'NEG',
  'flag'   => 'H',
  'result' => '130',
};

$return_val = $levels_obj->get_level($data);
is( $return_val, IBEX::Results::Levels::ABNORMAL_RESULT_FLAG(), 'can call $levels_obj->get_level() where range is NEG and result is 130' );

$return_val = $levels_obj->get_level();
ok( !$return_val, 'can call $levels_obj->get_level() without params' );

## test get_style_class()
my %classes = (
                'll' => 'results_low_critical',
                'l'  => 'results_low',
                'a'  => 'results_abnormal',
                'h'  => 'results_high',
                'hh' => 'results_high_critical'
              );

my @extra_checks = (
  $data,
  { 'status' => 'F', 'range' => 'POS', 'flag' => 'H', 'result' => '130' },
  { 'status' => 'F', 'range' => 'POS', 'flag' => 'H', 'result' => 'POS' },
  { 'status' => 'F', 'range' => 'NEG', 'flag' => 'H', 'result' => 'NEG' },
);

my $level;
foreach $level ( keys %classes, @extra_checks ) {
    $return_val = $levels_obj->get_style_class($level);
    if (ref $level) {
      my $expected_value = ($level->{'range'} eq $level->{'result'} ? undef : $classes{IBEX::Results::Levels::ABNORMAL_RESULT_FLAG()});
      is( $return_val, $expected_value, "can call \$levels_obj->get_style_class() with hash ref with a return '$return_val'");
    } else {
      is( $return_val, $classes{$level}, "can call \$levels_obj->get_style_class() with parameters '$level' with a return '$return_val'" );
    }
}
$return_val = $levels_obj->get_style_class($level);
ok( !$return_val, 'can\'t call $levels_obj->get_style_class() without params' );

