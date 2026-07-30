use strict;

use TestMethods;
use Test::More 'no_plan';

our $ROOT = get_root();

push @INC, "${ROOT}link//RulesEngine";
require "${ROOT}link//RulesEngine//RULE//CONFIG.pm";

my $fp;
my $FILE = $ROOT.'temp\\rule_engine_test.cfg';
my ( $year, $month, $day ) = (localtime())[5,4,3];
my $DATE = sprintf '%d%02d%02d', $year+1900, $month+1, $day;
my $LOGROOT = $ROOT.'temp\\';
my $FILENAME = $DATE . 'rul.txt';
my $LOGFILE = $ROOT.'temp\\'.$FILENAME;

my @config = <DATA>;
@config = ( (@config)[0..3], "<log_root>$LOGROOT</log_root>", (@config)[4..27] );

{
  open $fp, ">$FILE";
  print $fp (@config)[0..8,28];
  close $fp;
  my ( $config, @errors ) = RULE::CONFIG::load_config ( $FILE );
  ok ( $config, 'Configuration loaded' );
  is ( @errors, 0, 'No Errors' );
  ok ( $config->{'settings'}, 'settings loaded' );
  ok ( $config->{'config_set'}, 'config_set exists' );
  ok ( @{$config->{'config_set'}} == 0, 'no config_set loaded' );
  is ( $config->{'settings'}->{'service'}, 'Insight ED Rules Engine', 'service OK' );
  is ( $config->{'settings'}->{'root'}, 'C:/ibex/link/RulesEngine', 'root OK' );
  is ( $config->{'settings'}->{'log_root'}, $LOGROOT, 'log_root OK' );
  is ( $config->{'settings'}->{'log_suffix'}, 'rul', 'log_suffix OK' );
  is ( $config->{'settings'}->{'debug'}, '0', 'debug OK' );
  is ( $config->{'settings'}->{'priority'}, 'low', 'priority OK' );
}

{
  open $fp, ">$FILE";
  print $fp (@config)[0,1], "<JUNK>Junk</JUNK>\n", (@config)[8,28];
  close $fp;
  my ( $config, @errors ) = RULE::CONFIG::load_config ( $FILE );
  ok ( $config, 'Configuration loaded' );
  is ( @errors, 4, 'Expected Errors' );
  foreach ( @errors ) {
    $_ =~ s/ in config file .*//;
  }
  is ( $errors[0], "Unexpected setting 'JUNK' found", 'Unexpected tag error OK' );
  is ( $errors[1], "Required setting 'root' missing",     "Required 'root' error OK" );
  is ( $errors[2], "Required setting 'log_root' missing", "Required 'log_root' error OK" );
  is ( $errors[3], "'Priority' must be 'low', 'medium' or 'high'", "Required 'priority' error OK" );
  is ( $errors[4], undef, "no more errors OK" );
  is ( $config->{'settings'}->{'log_suffix'}, 'rul', 'default log_suffix OK' );
  is ( $config->{'settings'}->{'debug'}, 0, 'default debug OK' );
  is ( $config->{'settings'}->{'log_suffix'}, 'rul', 'default log_suffix OK' );
}

{
  open $fp, ">$FILE";
  print $fp @config;
  close $fp;
  my ( $config, @errors ) = RULE::CONFIG::load_config ( $FILE );
  ok ( $config, 'Full Configuration loaded' );
  is ( @errors, 0,  'No Errors' );
  ok ( @{$config->{'config_set'}} == 2, 'config_set, 2 loaded' );
  my $sel = (@{$config->{'config_set'}})[0];
  is ( $sel->{'name'}, "pulsecheck dept 1", 'config_set 1, name loaded' );
  is ( $sel->{'load'}, 1, 'config_set 1, load flag loaded' );
  is ( $sel->{'site'}, 1, 'config_set 1, site loaded' );
  is ( $sel->{'process'}->{'fire_on_false'}, 'true', 'config_set 1, process->fire_on_false loaded' );
  is ( $sel->{'process'}->{'interval'}, 60, 'config_set 1, process->interval loaded' );
  is ( $sel->{'grammar_file'}, 'dept.gra', 'config_set 1, grammar_file loaded' );
  is ( $sel->{'data_handler'}->{'require_file'}, 'rules_dept.ibx', 'config_set 1, data_handler->require_file loaded' );
  is ( $sel->{'data_handler'}->{'parameter_cache'}, 1, 'config_set 1, data_handler->parameter_cache loaded' );
  is ( $sel->{'data_handler'}->{'site'}, 1, 'config_set 1, data_handler->site loaded' );
  is ( $sel->{'data_handler'}->{'class'}, 'IBEX::STATS', 'config_set 1, data_handler->class loaded' );
}

{
  open $fp, ">$FILE";
  print $fp (@config)[0..10], (@config)[27..28];
  close $fp;
  my ( $config, @errors ) = RULE::CONFIG::load_config ( $FILE );
  ok ( $config, 'Configuration loaded' );
  is ( @errors, 2, '2 Errors' );
  is ( $errors[0], 'Either a ruleset handler class or a ruleset file must be specified', 'Required Ruleset Error OK' );
  is ( $errors[1], 'Either a grammar handler class or a grammar file must be specified', 'Required Grammar Error OK' );
  ok ( $config->{'log'}, 'LOGGING object created' );
}

{
  open $fp, ">$FILE";
  print $fp (@config)[0..9], '<process type="queue" />', (@config)[11..16], (@config)[27..28];
  close $fp;
  my ( $config, @errors ) = RULE::CONFIG::load_config ( $FILE );
  ok ( $config, 'Configuration loaded' );
  is ( @errors, 2, '1 Errors' );
  is ( $errors[0], "pulsecheck dept 1: 'dataport' required for 'queue' process type", 'Required Queue Error OK' );
  is ( $errors[1], "pulsecheck dept 1: 'interval' required for 'queue' process type", 'Required Intrval Error OK' );
}

{
  open $fp, ">$FILE";
  print $fp (@config)[0..9], '<process type="mixed" />', (@config)[11..16], (@config)[27..28];
  close $fp;
  my ( $config, @errors ) = RULE::CONFIG::load_config ( $FILE );
  ok ( $config, 'Configuration loaded' );
  is ( @errors, 3, '1 Errors' );
  is ( $errors[0], "pulsecheck dept 1: 'dataport' required for 'mixed' process type", 'Required Queue Error OK' );
  is ( $errors[1], "pulsecheck dept 1: 'interval' required for 'mixed' process type", 'Required Interval Error OK' );
  is ( $errors[2], "pulsecheck dept 1: 'mixed' process type requires an 'interval_handler' class specified", 'Required Interval CLASS Error OK' );
}


{
  open $fp, ">$FILE";
  print $fp (@config)[0..9], '<process type="periodic" />', (@config)[11..16], '<ruleset_file>'.$ROOT.'temp\\rule_engine_bogus_ruleset</ruleset_file>', (@config)[27..28];
  close $fp;
  my ( $config, @errors ) = RULE::CONFIG::load_config ( $FILE );
  ok ( $config, 'Configuration loaded' );
  is ( @errors, 2, '2 Errors' );
  is ( $errors[0], "pulsecheck dept 1: 'periodic' process type requires an interval to be set", 'Required Queue Error OK' );
  is ( $errors[1], "Specified ruleset file '${ROOT}temp\\rule_engine_bogus_ruleset' does not exist", 'Bogus Ruleset Error OK' );
}

{
  open $fp, ">$FILE";
  print $fp (@config)[0..9], (@config)[11..16], (@config)[27..28];
  close $fp;
  my ( $config, @errors ) = RULE::CONFIG::load_config ( $FILE );
  ok ( $config, 'Configuration loaded' );
  is ( @errors, 1, '1 Errors' );
  is ( $errors[0], "pulsecheck dept 1: Missing 'process' information", 'Required Queue Error OK' );
  $config->{'log'}->print ( 'print' );
}

open $fp, $LOGFILE;
my @info = map { s/^[[].+[]] //; chomp; $_; } <$fp>;
close $fp;
is ( @info, 1, '1 Logged Line' );
is ( $info[0], 'print', "'print' output exists" );

unlink $LOGFILE;
ok ( ! -e $LOGFILE, "log file deleted '$LOGFILE'" );
my $other_log = $ROOT . '\\root\\t\\' . $FILENAME;
if (-e $other_log) {
  unlink $other_log;
  ok( ! -e $other_log, "log file deleted '$other_log'" );
}
unlink $FILE;


__DATA__
<ibex_rules_config>
  <settings>
    <service>Insight ED Rules Engine</service>
    <root>C:/ibex/link/RulesEngine</root>
    <log_suffix>rul</log_suffix>
    <debug>0</debug>
    <priority>low</priority>
  </settings>
  <config_set name="pulsecheck dept 1" load="1" site="1">
    <process fire_on_false="true" interval="60" testport="30400" type="periodic" />
    <grammar_file>dept.gra</grammar_file>
    <grammar_handler require_file="rules_dept.ibx" site="1">IBEX::DEPT_GRAMMAR::HANDLER</grammar_handler>
    <action_handler require_file="rules_dept.ibx">IBEX::DEPT_NOTIFY::HANDLER</action_handler>
    <data_handler parameter_cache="1" require_file="rules_dept.ibx" site="1">IBEX::STATS</data_handler>
    <rule_evaluator require_file="rules_dept.ibx">IBEX::DEPT_RULE::EVALUATOR</rule_evaluator>
    <ruleset_handler require_file="rules_dept.ibx" site="1">IBEX::DEPT_RULESET::HANDLER</ruleset_handler>
  </config_set>
  <config_set name="pulsecheck patients" load="true">
    <process interval="30" dataport="20200" testport="30200" type="mixed" />
    <data_handler require_file="rules_patients.ibx">IBEX::PATIENT</data_handler>
    <grammar_file>patients.gra</grammar_file>
    <grammar_handler require_file="rules_patients.ibx">IBEX::PATIENT_GRAMMAR::HANDLER</grammar_handler>
    <action_handler require_file="rules_patients.ibx">IBEX::PATIENT_NOTIFY::HANDLER</action_handler>
    <interval_handler require_file="rules_patients.ibx">IBEX::PATIENT_INTERVAL::HANDLER</interval_handler>
    <rule_evaluator require_file="rules_patients.ibx">IBEX::PATIENT_RULE::EVALUATOR</rule_evaluator>
    <ruleset_handler require_file="rules_patients.ibx">IBEX::PATIENT_RULESET::HANDLER</ruleset_handler>
  </config_set>
</ibex_rules_config>
