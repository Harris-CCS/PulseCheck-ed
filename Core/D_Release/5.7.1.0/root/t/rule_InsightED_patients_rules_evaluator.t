use strict;

use Test::More tests => 66;

use lib '..';
use_ok ('TestMethods');
use_ok ('Parse::RecDescent');

my $key = 'HKEY_LOCAL_MACHINE\\SYSTEM\\CurrentControlSet\\Services\\';
my $end = '\\Parameters\\AppParameters';
use Win32::TieRegistry( TiedHash => '%reg' );
my $rules_root = $reg{$key.'InSight ED Rules Engine'.$end};
$rules_root =~ s^\/+^\\^g;
$rules_root =~ s/\\+link\\+.*/\\/;
$rules_root .= '\\link\\RulesEngine';
ok ( -d $rules_root, "Location of InSight ED rules folder found ($rules_root)" );
push @INC, $rules_root;

use_ok( 'RULE::LOGGING' );
use_ok( 'InSightED::patients_data' );
use_ok( 'InSightED::patients_rule_evaluator' );

my $log = RULE::LOGGING->new (
          { 'config_set' => 'Automated Test',
            'debug'      => 0,
            'log_id'     => 'auto_rul',
            'trace'      => 0,
          } );

my %pat_args = ( 'log' => $log );
my $pat = IBEX::PATIENT->new( \%pat_args );

my %eval_args = ( 'log' => $log );
my $eval_obj  = IBEX::PATIENT_RULE::EVALUATOR->new();
$eval_obj->{'data_object'} = $pat;
$eval_obj->{'log'} = $log;

$pat->{'ibex'} = 'TESTIBEX';
$pat->{'TESTIBEX'} = {
  'age' => 20,
  
  'chart_types' => {
    'CORE' => [ 1, 2, 3 ],
    'SYS'  => [ 10, 11, 12 ]
  },
  'template' => { 
    '2'  => { 'normal_chart_text' => ' T1 ' },
    '11' => { 'normal_chart_text' => ' T2 ' },
    '20' => {
      'normal_chart_text'   => ' T3  T10 ',
      'abnormal_chart_text' => ' T11 '
    },
    '30' => { 'normal_chart_text' => ' T4 ' },
  },
  'template_nct' => {
    'NAMED_NCT' => 30
  },
  
  'cpt_list' => {
    'CPTID' => 1
  },
  'icd_list' => {
    'ICDID' => 1
  },
  'svc_list' => {
    'SVCID' => 1
  },
  'cbd_group' => {
    'CBDID' => 1
  },
  'svc_count' => {
    'SVCID' => 12
  },
  'svc_query' => {
    'SVCQUERYID' => {
      'QUERYNAME' => {
        'QUERYVAL' => 1
      }
    }
  },

  'complaint' => 'SEVERE HEADACHE',
  
  'fd_code'   => 'FD_CODE',
  'fd_text'   => 'FD_NAME',
  
  'alg_drugs'   => [ 'DRUG' ],
  'alg_cats'    => [ 'CAT' ],
  'alg_classes' => [ 'CLASS' ],
  
  'current_meds_drugs'   => [ 'DRUG' ],
  'current_meds_cats'    => [ 'CAT' ],
  'current_meds_classes' => [ 'CLASS' ],
  
  'gender' => 'F',
  
  'idx' => { 'CUSTOM' => 'CODE' },
  
  'lab_results' => {'R1' => {
    'out_of_range' => 1,
    'flag' => 'A',
    'value' => 'very high'
  } },
  
  'los' => 10,
  
  'rr' => [ 'N' ],
  'rg' => [ 'Y' ],
  
  'snomed_list' => [ 100, 200 ],
  
  'timer'         => { 'timer a' => 30 },
  'timer_elapsed' => { 'timer e' => 40 },
  'system_timer'  => { 'timer s' => 50, 'timer l' => 0 },
  
  'is_tracking' => 0,
  
  'last_vs_flags' => { 'vsys' => 2 },
  
  'vsys' => 90,
  
  'weight' => 240,
  
  'problem' => {
    'exists' => 5,
    'name_count' => {
      'COUNT 1' => 1,
      'COUNT 2' => 2,
    },
    'name_status' => {
      'STATUS 1' => {
        'ACTIVE' => 1,
        'ACT' => 1,
      },
      'STATUS 2' => {
        'RESOLVED' => 1,
        'RES' => 1,
      },
    },
    'system_code_exists' => {
      'SNOMED' => {
        'STATUS 1' => 2,
        'STATUS 2' => 1,
      },        
    },
    'system_code_status' => {
      'SNOMED' => {
        'STATUS 1' => {
          'ACTIVE'  => 1,
          'CHRONIC' => 1,
        },
        'STATUS 2' => {
          'RESOLVED' => 1,
        },
      },        
    },
  },
  
};

ok ( $eval_obj->rule_compare ( 0, 'age', '==', 20 ), 'age evaluation (=)' );
is ( $eval_obj->rule_compare ( 0, 'age', '>', 20 ), 0, 'age evaluation (>)' );
is ( $eval_obj->rule_compare ( 0, 'age', '<', 20 ), 0, 'age evaluation (<)' );

ok ( $eval_obj->rule_compare ( 0, 'chart', 'T1',  undef, 'CORE' ), 'chart evaluation (CORE)' );
ok ( $eval_obj->rule_compare ( 0, 'chart', 'T2',  undef, 'SYS'  ), 'chart evaluation (SYS)' );
ok ( $eval_obj->rule_compare ( 0, 'chart', 'T3',  undef, 20     ), 'chart evaluation (nct #)' );
ok ( $eval_obj->rule_compare ( 0, 'chart', 'T4',  undef, 30     ), 'chart evaluation (nct name)' );
ok ( $eval_obj->rule_compare ( 0, 'chart', 'T10', 'normal_chart_text',   20 ), 'chart evaluation (normal_chart_text)' );
ok ( $eval_obj->rule_compare ( 0, 'chart', 'T11', 'abnormal_chart_text', 20 ), 'chart evaluation (abnormal_chart_text)' );

ok ( $eval_obj->rule_compare ( 0, 'code_list', 'cbd_group', 'CBDID' ), 'cbd evaluation' );
ok ( $eval_obj->rule_compare ( 0, 'code_list', 'cpt_list',  'CPTID' ), 'cpt evaluation' );
ok ( $eval_obj->rule_compare ( 0, 'code_list', 'icd_list',  'ICDID' ), 'icd evaluation' );
ok ( $eval_obj->rule_compare ( 0, 'code_list', 'svc_list',  'SVCID' ), 'svc evaluation' );
ok ( $eval_obj->rule_compare ( 0, 'code_list', 'svc_count', 'SVCID', '==', 12 ), 'svc count evaluation' );
ok ( $eval_obj->rule_compare ( 0, 'code_list', 'svc_query', 'SVCQUERYID', 'QUERYNAME', 'QUERYVAL' ), 'svc evaluation' );

ok ( $eval_obj->rule_compare ( 0, 'complaint', 'eq', 'SEVERE HEADACHE' ), 'complaint evaluation (is)' );
ok ( $eval_obj->rule_compare ( 0, 'complaint', '=~', 'HEADACHE' ), 'complaint evaluation (conntains)' );

ok ( $eval_obj->rule_compare ( 0, 'diagnosis', 'eq', 'FD_CODE' ), 'diagnosis evaluation (code)' );
ok ( $eval_obj->rule_compare ( 0, 'diagnosis', 'eq', 'FD_NAME' ), 'diagnosis evaluation (name)' );

ok ( $eval_obj->rule_compare ( 0, 'drug_list', 'alg_drugs',   'D1', 'DRUG' ), 'allergy evaluation (drug)' );
ok ( $eval_obj->rule_compare ( 0, 'drug_list', 'alg_cats',    'CAT' ),        'allergy evaluation (cat)' );
ok ( $eval_obj->rule_compare ( 0, 'drug_list', 'alg_classes', 'CLASS' ),      'allergy evaluation (class)' );

ok ( $eval_obj->rule_compare ( 0, 'drug_list', 'current_meds_drugs',   'D1', 'DRUG' ), 'home meds evaluation (drug)' );
ok ( $eval_obj->rule_compare ( 0, 'drug_list', 'current_meds_cats',    'CAT' ),        'home meds evaluation (cat)' );
ok ( $eval_obj->rule_compare ( 0, 'drug_list', 'current_meds_classes', 'CLASS' ),      'home meds evaluation (class)' );

ok ( $eval_obj->rule_compare ( 0, 'gender', 'eq', 'F' ), 'gender evaluation' );

ok ( $eval_obj->rule_compare ( 0, 'idx', 'CUSTOM', 'eq', 'CODE' ), 'custom code evaluation' );

ok ( $eval_obj->rule_compare ( 0, 'lab_exist',  'R1' ), 'lab exists  evaluation' );
ok ( $eval_obj->rule_compare ( 0, 'lab_range',  'R1', '== 0' ), 'lab range evaluation' );
ok ( $eval_obj->rule_compare ( 0, 'lab_status', 'R1', 'eq', 'A' ), 'lab status evaluation' );
ok ( $eval_obj->rule_compare ( 0, 'lab_value',  'R1', 'eq', 'very high' ), 'lab value evaluation (is)' );
ok ( $eval_obj->rule_compare ( 0, 'lab_value',  'R1', '=~', 'high' ), 'lab value evaluation (contains)' );

ok ( $eval_obj->rule_compare ( 0, 'los', '==', 10 ), 'los evaluation (==)' );

ok ( $eval_obj->rule_compare ( 0, 'problem', 'exists' ), 'problem exists' );
ok ( $eval_obj->rule_compare ( 0, 'problem', 'name_count', 'COUNT 1', '==', '1' ), "problem 'count 1' exists and is 1" );
ok ( $eval_obj->rule_compare ( 0, 'problem', 'name_count', 'COUNT 2', '==', '2' ), "problem 'count 2' exists and is 3" );
ok ( $eval_obj->rule_compare ( 0, 'problem', 'name_count', 'COUNT', '>', '2' ),    "problem 'count 1' + 'count 2' combine" );
ok (!$eval_obj->rule_compare ( 0, 'problem', 'name_count', 'COUNT', '>', '3' ),    "problem 'count 1' + 'count 2' combine (false)" );
ok ( $eval_obj->rule_compare ( 0, 'problem', 'name_status', 'STATUS 1', 'ACT' ),    "problem 'status 1' / ACT exists" );
ok ( $eval_obj->rule_compare ( 0, 'problem', 'system_code_exists','SNOMED','STATUS 1' ), "problem 'system_code_status' check OK" );
ok ( $eval_obj->rule_compare ( 0, 'problem', 'system_code_status','SNOMED','STATUS 1','ACTIVE' ), "problem 'system_code_status' check OK" );
ok (!$eval_obj->rule_compare ( 0, 'problem', 'system_code_status','SNOMED','STATUS 1','ACT' ), "problem 'system_code_status' no status OK" );
ok (!$eval_obj->rule_compare ( 0, 'problem', 'system_code_status','ICD-10','STATUS 1','ACT' ), "problem 'system_code_status' no entry OK" );
ok (!$eval_obj->rule_compare ( 0, 'problem', 'system_code_exists','ICD-10','STATUS 1' ), "problem 'system_code_status' no status auto-vivicate OK" );

ok ( $eval_obj->rule_compare ( 0, 'risk', 'N', 'rr' ), 'risk evaluation (red)' );
ok ( $eval_obj->rule_compare ( 0, 'risk', 'Y', 'rg' ), 'risk evaluation (green)' );

ok ( $eval_obj->rule_compare ( 0, 'snomed', '200;300' ), 'snomed evaluation' );

ok ( $eval_obj->rule_compare ( 0, 'template', '5,11,15' ), 'template evaluation (list)' );
ok ( $eval_obj->rule_compare ( 0, 'template', '8..12' ), 'template evaluation (range)' );

ok ( $eval_obj->rule_compare ( 0, 'timer', 'exists',     'timer a' ),           'timer evaluation (exists)' );
ok ( $eval_obj->rule_compare ( 0, 'timer', 'not_exists', 'timer b' ),           'timer evaluation (not exists)' );
ok ( $eval_obj->rule_compare ( 0, 'timer', 'elapsed',    'timer e', 40, '==' ), 'timer evaluation (elapsed)' );
ok ( $eval_obj->rule_compare ( 0, 'timer', '==',         'timer a', 30 ),       'timer evaluation (normal)' );
ok ( $eval_obj->rule_compare ( 0, 'timer', '==',         'timer s', 50  ),      'timer evaluation (system - triggered)' );
ok ( $eval_obj->rule_compare ( 0, 'timer', '==',         'timer l', 10  ),      'timer evaluation (system - los)' );

ok ( $eval_obj->rule_compare ( 0, 'tracking_board', 0 ), 'tracking board evaluation (=)' );

ok ( $eval_obj->rule_compare ( 0, 'vs', 'vsys', '==', 1 ), 'vital signs evaluation (oor)' );
ok ( $eval_obj->rule_compare ( 0, 'vs', 'vsys', '==', 2 ), 'vital signs evaluation (very oor)' );

ok ( $eval_obj->rule_compare ( 0, 'vs_val', 'vsys', '>', 80 ), 'vital signs value evaluation' );

ok ( $eval_obj->rule_compare ( 0, 'weight', '>', 200 ), 'vital signs value evaluation' );
