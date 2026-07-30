use strict;

use Test::More qw/no_plan/;

use_ok('TestMethods');
use_ok('IBEX::DB');
use_ok('IBEX::OrgOptions');
use_ok('IBEX::Time');
use_ok('IBEX::Results::ProcessResultsFiles');

use constant {
  ## result file content
  ORDER_1 => 'MSH|^~&|LAB|300|IBEX|300|200609290110||ORM^O01|20062720000289|P|2.3
PID|||33877997||JOY^JOAN^F||19522806|F||||||||||338773997
PV1||E|9X^9000||||77777^GROUP^^EMERGENCY
ORC|SC|21174888
OBR||21174888||POCTRO^POC TROPONIN||||FGB||||||||77777||||F18409|||||||^^^^^R',

  ORDER_2 => 'MSH|^~&|LAB|300|IBEX|300|200609282354||ORM^O01|20062710021365|P|2.3
PID|||00154333||JOY^JOAN^F||19522806|F||||||||||8996453
PV1||E|9X^9000||||77777^GROUP^^EMERGENCY
ORC|SC|21174607|||||||||||9X
OBR||21174607||CBC^Complete Blood Count||||||||||||122^GARY^JONES||||H63688|||||||^^^^^ED',

  ORDER_3 => 'MSH|^~&|LAB|300|IBEX||200609290001||ORU^R01|20062720000001|P|2.3
PID|||00154333||JOY^JOAN^F||19522806|F||||||||||8996453
PV1||E
OBR||21174888||POCTRO^POC TROPONIN||||FGB||||||||77777||||F18409|||||||^^^^^R
OBR||21174537||CBC^COULT|||200609282320|FGB|||||||B|2682^KENNEDY||||H63648||200609290001||HM|F||^^^^^S
OBX|1|ST|WBC^WBC|1|8.7|K/cmm|5.0-10.0||||F|||200609290001|LM^LR MAIN LAB|20033^BILL^BRIAN
OBX|2|ST|RBC^RBC|1|4.71|M/cumm|4.10-5.00||||F|||200609290001|LM^LR MAIN LAB|20033^BILL^BRIAN
OBX|3|ST|HGB^HGB|1|13.3|g/dl|12.0-16.0||||F|||200609290001|LM^LR MAIN LAB|20033^BILL^BRIAN
OBX|4|ST|HCT^HCT|1|39.0|%|36.0-48.0||||F|||200609290001|LM^LR MAIN LAB|20033^BILL^BRIAN
OBX|5|ST|MCV^MCV|1|83|fl|81.0-99.0||||F|||200609290001|LM^LR MAIN LAB|20033^BILL^BRIAN
OBX|6|ST|MCH^MCH|1|28|uug|27.0-31.0||||F|||200609290001|LM^LR MAIN LAB|20033^BILL^BRIAN
OBX|7|ST|MCHC^MCHC|1|34|g/dl|32.0-36.0||||F|||200609290001|LM^LR MAIN LAB|20033^BILL^BRIAN
OBX|8|ST|PLT^Platelet ct.|1|274|K/cmm|120-450||||F|||200609290001|LM^LR MAIN LAB|20033^BILL^BRIAN
OBX|9|ST|RDW^RDW|1|13.9|%|11.5-14.5||||F|||200609290001|LM^LR MAIN LAB|20033^BILL^BRIAN',

  ORDER_4 => 'MSH|^~&|LAB|300|IBEX||200606050459||ORU^R01|20062720000299|P|2.1
PID|||00154333||JOY^JOAN^F||19522806|F||||||||||8996453
PV1||E
OBR||00017^00001||BASIC^BASIC METABOLIC PANEL|||200606050423|||BROTH||||200606050423^RESULT_LOINC||||||||200606050450|||F||^^^^^T
OBX|1|NM|LABNA^SODIUM^^NA^TEST_LOINC||148|MMOL/L|133-145|H|||F|||200606050450
OBX|2|NM|LABK^POTASSIUM^^K||3.8|MMOL/L|3.3-5.1||||F|||200606050450
OBX|3|NM|LABCL^CHLORIDE^^CL||109|MMOL/L|96-108|H|||F|||200606050450
OBX|4|NM|LABCARB^CARBON DIOXIDE^^CARB||30|MMOL/L|23-30||||F|||200606050450
OBX|5|NM|LABANION^ANION GAP^^ANION||9|MMOL/L|7-16||||F|||200606050450
OBX|6|NM|LABGLU^GLUCOSE^^GLU||103|MG/DL|70-105||||F|||200606050450
NTE|1||Please note: The above result was done from a serum specimen.
NTE|2||As per ADA guidelines, only Fasting Plasma Glucose (FPG) values
NTE|3||greater than 100 mg/dL indicate impaired fasting glucose.
OBX|7|NM|LABBUN^BUN^^BUN||15|MG/DL|6-21||||F|||200606050450
OBX|8|NM|LABCREA^CREATININE^^CREA||1.0|MG/DL|0.6-1.1||||F|||200606050450
OBX|9|NM|LABCA^CALCIUM^^CA||8.2|MG/DL|8.3-10.2|L|||F|||200606050450',

  ORDER_5 => 'MSH|^~&|LAB|300|IBEX||200609290110||ORU^R01|20062720000298|P|2.3
PID|||00154333||JOY^JOAN^F||19522806|F||||||||||8996453
PV1||E
OBR||21174888||POCTRO^POC TROPONIN|||200609290120||||||||B|77777^GROUP||||F18409||200609290110||HM|F||^^^^^R
OBX|1|ST|TROP^Troponin I|1|0.01|ng/ml|0.0-0.79||||F|||200609290109|R^ROUTINE LAB|108^TELCOR^INTERFACE BLR
OBX|2|ST|TROCOM^Reference Range|1|Reference ranges for TROPONIN are||||||F|||200609290109|R^ROUTINE LAB|108^TELCOR^INTERFACE BLR
NTE|||<=0.08 ng/ml Negative|
NTE|||0.09-0.79 ng/ml Indeterminate|
NTE|||>=0.80 ng/ml Consistent with AMI|',

  ## database entries after adding content
  ORDER_1_ROWS => 5,
  ORDER_2_ROWS => 10,
  ORDER_3_ROWS => 24,
  ORDER_4_ROWS => 40,
  ORDER_5_ROWS => 49,
};

use constant {
  CONTENT          => [ ORDER_1,      ORDER_2,      ORDER_3,      ORDER_4,      ORDER_5 ],
  ARRAY_ORDER_ROWS => [ ORDER_1_ROWS, ORDER_2_ROWS, ORDER_3_ROWS, ORDER_4_ROWS, ORDER_5_ROWS ],
};

my $site              = get_test_site();
my $root              = get_root();
my $ibex              = IBEX::Time::timestamp();
my $db                = IBEX::DB->create();
my $acct_num          = 'ResultFiles';
my $new_acct_num      = 'FilesResult';
my $results_dir       = "$root$IBEX::DIR" . "link$IBEX::DIR" . 'ord';
my $results_path_file = "$results_dir$IBEX::DIR$site-ResultFiles.txt";
my( @restore_content, $log_file );

## clean up data
END {
  clean_up({
    site     => $site,
    ibex     => $ibex,
    db       => $db,
    acctnum  => $acct_num,
    acctnum2 => $new_acct_num,
    file     => $results_path_file,
    final    => 1,
  });
}
$SIG{__DIE__} = undef;
$SIG{INT}     = sub { exit; };
$SIG{BREAK}   = sub { exit; };
$SIG{TERM}    = sub { exit; };

## And now to test the methods/subroutines.
## test method get_log_files()
my $log_dir = "$root\\link";
if ( opendir( my $dir, $log_dir ) ) {
  my @log_files = grep { /^\d+_process_results_files\.txt$/ && -f "$log_dir\\$_" } readdir $dir;
  close $dir;

  my %list_logs;
  foreach my $ele (@log_files) {
    $list_logs{$ele}++;
  }

  foreach my $dir ($root, undef) {
    my @return_logs = @{ IBEX::Results::ProcessResultsFiles::get_log_files($dir) };
    $log_file = $return_logs[$#return_logs]->{'file'};
    if ( ok( @return_logs == @log_files, scalar @return_logs . ' == ' . scalar @log_files . ' log file counts match' ) ) {
      my $previous_file = '';
      my $log_order     = 1;
      foreach my $log (@return_logs) {
        ok( exists $list_logs{ $log->{'file'} }, "$log->{'file'} exists in return from get_log_files" );

        if ( $previous_file ne $log->{'file'} ) {
          if ( $previous_file gt $log->{'file'} ) {
            $log_order = 0;
            last;
          }
          $previous_file = $log->{'file'};
        }
      }
      ok( $log_order, 'log files returned in the correct order' );
    }
  }
  my $ts = substr($ibex, 0, 8);
  # Save current day's log file content to restore later. But if this is the
  # first run of the day, we don't care and the file should be removed after testing.
  if ($log_file =~ /^$ts/) {
    @restore_content = @{IBEX::Results::ProcessResultsFiles::log_file_content($log_file)};
  }
}

## test method load_results_to_db()
## get patient
my $patient = get_test_patient({
  ibex    => $ibex,
  site    => $site,
  acctnum => $acct_num,
});

## clear the sites cache
%IBEX::Results::ProcessResultsFiles::sites = ();

## rename the configresults.xml file from 255
my $config = "$root$IBEX::DIR" . "inc$IBEX::DIR" . "$site$IBEX::DIR" . 'configresults.xml';
rename $config, $config . '.bak';

## Set the load results to database flag  to 'N'
set_field('org', "site=$site", 'opts', IBEX::OrgOptions::NO(), IBEX::OrgOptions::DATABASE_RESULTS());

for ( my $i = 0; $i < scalar @{ CONTENT() }; $i++ ) {
  add_results({
    file => $results_path_file,
    data => $i,
  });

  verify_content({
    ibex       => $ibex,
    acctnum    => $acct_num,
    db_count   => 0,
    file_count => (ARRAY_ORDER_ROWS)->[$i],
    db         => $db,
    site       => $site,
    db_results => 0,
    file       => $results_path_file,
  });
}

## Set the load results to database flag  to 'Y'
unlink $results_path_file;
ok( !-e $results_path_file, "$results_path_file deleted" );

## clear the sites cache
%IBEX::Results::ProcessResultsFiles::sites = ();

set_field('org', "site=$site", 'opts', IBEX::OrgOptions::YES(), IBEX::OrgOptions::DATABASE_RESULTS());
for ( my $i = 0; $i < ( scalar @{ CONTENT() } - 1 ); $i++ ) {
  add_results({
    file => $results_path_file,
    data => $i,
  });

  verify_content({
    ibex       => $ibex,
    acctnum    => $acct_num,
    db_count   => (ARRAY_ORDER_ROWS)->[$i],
    file_count => (ARRAY_ORDER_ROWS)->[$i],
    db         => $db,
    site       => $site,
    db_results => 1,
    file       => $results_path_file,
  });
}

## test processing an single results file
add_results({
  ibex    => $ibex,
  site    => $site,
  acctnum => $acct_num,
  file    => $results_path_file,
  data    => 4,
});

verify_content({
  ibex       => $ibex,
  acctnum    => $acct_num,
  db_count   => (ARRAY_ORDER_ROWS)->[4],
  file_count => (ARRAY_ORDER_ROWS)->[4],
  db         => $db,
  site       => $site,
  db_results => 1,
  file       => $results_path_file,
});

## use configresults.xml file for site 255
clean_up({
  site      => $site,
  ibex      => $ibex,
  db_res    => IBEX::OrgOptions::NO(),
  db        => $db,
  acctnum   => $acct_num,
  acctnum2  => $new_acct_num,  
  file      => $results_path_file,
  no_config => 1,
});

if ( ok ( (open my $config_file, '>', $config), "open $config" ) ) {
  while ( <DATA> ) {
    print $config_file $_;
  }
  close $config_file;

  for ( my $i = 0; $i < scalar @{ CONTENT() }; $i++ ) {
    add_results({
      file => $results_path_file,
      data => $i,
    });

    verify_content({
      ibex       => $ibex,
      acctnum    => $acct_num,
      db_count   => (ARRAY_ORDER_ROWS)->[$i],
      file_count => (ARRAY_ORDER_ROWS)->[$i],
      db         => $db,
      site       => $site,
      db_results => 1,
      file       => $results_path_file,
    });
  }
}

my $test_config = $config;
my $test_site = 1000;
$test_config =~ s/(\W+)$site(\W+)/${1}1${2}/;
is(IBEX::Results::ProcessResultsFiles::get_config_file($site), $config, 'Got expected config file path');
is(IBEX::Results::ProcessResultsFiles::get_config_file($test_site), $test_config, 'Got config for site 1 when using invalid site');

## call load_results_to_db with missing parameters
ok( !IBEX::Results::ProcessResultsFiles::load_results_to_db( $ibex, $acct_num ),
    'can call load_results_to_db() with missing parameters' );

## call load_results_to_db with no results files to process
rename $results_dir, $results_dir . 'TEST';
mkdir $results_dir;
ok( IBEX::Results::ProcessResultsFiles::load_results_to_db(),
    'can call load_results_to_db() with no results files to process' );
rmdir $results_dir;
rename $results_dir . 'TEST', $results_dir;

## test method log_file_content()
$IBEX::Results::ProcessResultsFiles::root = undef;
my @content = @{ IBEX::Results::ProcessResultsFiles::log_file_content( $log_file ) };
ok( @content, 'log_file_content() returns content from file' );

@content = @{ IBEX::Results::ProcessResultsFiles::log_file_content( $log_file, $root ) };
ok( @content, 'log_file_content() returns content from file and root' );

@content = @{ IBEX::Results::ProcessResultsFiles::log_file_content( 'foo.txt', $root ) };
ok(!@content, 'log_file_content() does not return content from invalid file and root' );

## test method move_db_results()
my $old_acct_num = $acct_num;

my $old_count =
  $db->select_row( 'SELECT COUNT(*) AS count FROM ' . IBEX::Results::ProcessResultsFiles::RESULTS_TABLE()  . ' WHERE ibex = ? AND site = ? AND account_number = ?',
                   $ibex, $site, $old_acct_num )->{'count'};

IBEX::Results::ProcessResultsFiles::move_db_results( $old_acct_num, $new_acct_num, $site, $ibex );

my $new_count =
  $db->select_row( 'SELECT COUNT(*) AS count FROM ' . IBEX::Results::ProcessResultsFiles::RESULTS_TABLE()  . ' WHERE ibex = ? AND site = ? AND account_number = ?',
                   $ibex, $site, $new_acct_num )->{'count'};

ok( $old_count == $new_count, "$old_count == $new_count - $new_acct_num account number was updated successfully" );

IBEX::Results::ProcessResultsFiles::move_db_results( $new_acct_num, $old_acct_num, $site, $ibex );

$new_count =
  $db->select_row( 'SELECT COUNT(*) AS count FROM ' . IBEX::Results::ProcessResultsFiles::RESULTS_TABLE()  . ' WHERE ibex = ? AND site = ? AND account_number = ?',
                   $ibex, $site, $acct_num )->{'count'};

ok( $old_count == $new_count, "$old_count == $new_count - $old_acct_num account number was updated successfully" );

## test method queue()
my $old_modify_time = ( stat $results_path_file )[9];
sleep 5;    ## sleep to allow for time to pass before queuing file

IBEX::Results::ProcessResultsFiles::queue( $acct_num, $site );

my $new_modify_time = ( stat $results_path_file )[9];

ok( $new_modify_time > $old_modify_time,
    "$new_modify_time > $old_modify_time - results file has been queued for processing" );

IBEX::Results::ProcessResultsFiles::queue( $acct_num . 'abcdef', $site );

## test method remove_posted_results_from_db()
my @results;
my $sql = 'SELECT * FROM ' . IBEX::Results::ProcessResultsFiles::RESULTS_TABLE() . ' WHERE ibex=? AND site=?';
while(my $res = $db->select_rows($sql, $ibex, $site)) {
  push(@results, $res);
}

my $posted_insert_sql = 'INSERT INTO ' . IBEX::Results::ProcessResultsFiles::RESULTS_POSTED_TABLE() . ' (site, ibex, line_num, order_number) VALUES (?,?,?,?)';
my $posted_count_sql = 'SELECT COUNT(*) AS count FROM ' . IBEX::Results::ProcessResultsFiles::RESULTS_POSTED_TABLE() . ' WHERE ibex=? AND site=?';
my $record_to_remove = $results[0]->{'line_num'};

# Test with a specific line number
$db->execute($posted_insert_sql, $site, $ibex, $record_to_remove, 'FOO');
my $count = $db->select_row($posted_count_sql, $ibex, $site)->{'count'};
ok($count, 'Inserted posted result to ' . IBEX::Results::ProcessResultsFiles::RESULTS_POSTED_TABLE());

IBEX::Results::ProcessResultsFiles::remove_posted_results_from_db($ibex, $site, $record_to_remove);
$count = $db->select_row($posted_count_sql, $ibex, $site)->{'count'};
ok(!$count, 'Posted result removed from ' . IBEX::Results::ProcessResultsFiles::RESULTS_POSTED_TABLE());

# Test with an ibex number cutoff
my $new_ibex = '19790101000000';
$db->execute($posted_insert_sql, $site, $new_ibex, $record_to_remove, 'FOO');
$count = $db->select_row($posted_count_sql, $new_ibex, $site)->{'count'};
ok($count, 'Inserted posted result to ' . IBEX::Results::ProcessResultsFiles::RESULTS_POSTED_TABLE());

IBEX::Results::ProcessResultsFiles::remove_posted_results_from_db($new_ibex + 100, $site);
my $count = $db->select_row($posted_count_sql, $new_ibex, $site)->{'count'};
ok(!$count, 'Posted result removed from ' . IBEX::Results::ProcessResultsFiles::RESULTS_POSTED_TABLE());

my $records =
  $db->select_row( 'SELECT COUNT(*) AS count FROM ' . IBEX::Results::ProcessResultsFiles::RESULTS_TABLE() . ' WHERE ibex = ? AND site = ? AND account_number = ?',
                   $ibex, $site, $acct_num )->{'count'};
cmp_ok($records, '>', 0, "$records rows were added to the " . IBEX::Results::ProcessResultsFiles::RESULTS_TABLE() . " table for account $acct_num");

## test method remove_results_from_db()
IBEX::Results::ProcessResultsFiles::remove_results_from_db( $ibex + 100, $site, $acct_num );

$records =
  $db->select_row( 'SELECT COUNT(*) AS count FROM ' . IBEX::Results::ProcessResultsFiles::RESULTS_TABLE() . ' WHERE ibex = ? AND site = ? AND account_number = ?',
                   $ibex, $site, $acct_num )->{'count'};

ok( $records == 0, "data was removed from the " . IBEX::Results::ProcessResultsFiles::RESULTS_TABLE() . " table for account $acct_num" );

foreach(@results) {
  my $sql = 'INSERT INTO ' . IBEX::Results::ProcessResultsFiles::RESULTS_TABLE() . ' (' . join(',', keys %{$_}) . ') VALUES (' . join(',', (('?') x keys %{$_} )) . ')';
  $db->execute($sql, values %{$_});
}
$count = $db->select_row('SELECT COUNT(*) AS count FROM ' . IBEX::Results::ProcessResultsFiles::RESULTS_TABLE() . ' WHERE ibex=? AND site=?', $ibex, $site)->{'count'};
ok($count, 'Inserted results to ' . IBEX::Results::ProcessResultsFiles::RESULTS_TABLE());
IBEX::Results::ProcessResultsFiles::remove_results_from_db($ibex, $site, $acct_num, 1);

$records =
  $db->select_row( 'SELECT COUNT(*) AS count FROM ' . IBEX::Results::ProcessResultsFiles::RESULTS_TABLE() . ' WHERE ibex = ? AND site = ? AND account_number = ?',
                   $ibex, $site, $acct_num )->{'count'};

ok( $records == 0, "data was removed from the " . IBEX::Results::ProcessResultsFiles::RESULTS_TABLE() . " table for account $acct_num" );

# Test update_column_results
my %column_lengths;
my $sql = "SELECT column_name, character_maximum_length FROM information_schema.columns WHERE table_name = '" . IBEX::Results::ProcessResultsFiles::RESULTS_TABLE(). "' AND character_maximum_length IS NOT NULL";
while(my $res = $db->select_rows($sql)) {
  $column_lengths{$res->{'column_name'}} = $res->{'character_maximum_length'};
}
my $test_col = 'name';
my $old_length = $column_lengths{$test_col};
my $new_length = $old_length + 20;
my $patient = {'site' => $site, 'ibex' => $ibex, 'acctnum' => $acct_num, 'table' => 'pat'};

# Test first in the standard DB
ok(IBEX::Results::ProcessResultsFiles::update_column_results($test_col, $new_length, $patient), 'update_column_results() worked');
while(my $res = $db->select_rows($sql)) {
  $column_lengths{$res->{'column_name'}} = $res->{'character_maximum_length'};
}
is($column_lengths{$test_col}, $new_length, "Length of $test_col column increased");

ok(IBEX::Results::ProcessResultsFiles::update_column_results($test_col, $old_length, $patient), 'update_column_results() worked');
while(my $res = $db->select_rows($sql)) {
  $column_lengths{$res->{'column_name'}} = $res->{'character_maximum_length'};
}
is($column_lengths{$test_col}, $old_length, "Length of $test_col column restored to $old_length");

# Now test in the archived results DB
$db->execute('USE ' . IBEX::Results::ProcessResultsFiles::RESULTS_ARCHIVE_DB());
ok(IBEX::Results::ProcessResultsFiles::update_column_results($test_col, $new_length, $patient, 1), 'update_column_results() worked');
while(my $res = $db->select_rows($sql)) {
  $column_lengths{$res->{'column_name'}} = $res->{'character_maximum_length'};
}
is($column_lengths{$test_col}, $new_length, "Length of $test_col column increased");

ok(IBEX::Results::ProcessResultsFiles::update_column_results($test_col, $old_length, $patient, 1), 'update_column_results() worked');
while(my $res = $db->select_rows($sql)) {
  $column_lengths{$res->{'column_name'}} = $res->{'character_maximum_length'};
}
is($column_lengths{$test_col}, $old_length, "Length of $test_col column restored to $old_length");

$db->execute('USE ibex');

# Test some private routines
# TODO: These routines need better testing, and/or should be made public
# because technically they are private and we shouldn't be testing them
# this way.
is(IBEX::Results::ProcessResultsFiles::_exit_script(), 0, 'Expected false return from _exit_script');

# I think _send_mail may be more testable, we just have to set up
# users on site 255 and check the internal mail database after sending.
my $recipients = {};
my $message = 'ProcessResultsFiles failed!';
is(IBEX::Results::ProcessResultsFiles::_send_mail($recipients, $message), undef, '_send_mail did not fail');

$recipients = {'site' => $site};
is(IBEX::Results::ProcessResultsFiles::_send_mail($recipients, $message), undef, '_send_mail did not fail with site');

##===============================================================================
##
##  Subroutine: add_results
##
##  Input: hash reference
##         file       => results file
##         data       => data to be loaded element id
##         OPTIONAL:
##         ibex       => ibex number
##         site       => site id
##         acctnum    => account number
##
##  Return: N/A
##
##  Description: Adds results data to the results file and database table then
##               calls the routine to check the data.
##
##===============================================================================
sub add_results {
  my($params) = @_;

  if ( ok( ( open my $results_file, '>>', $params->{'file'} ), 'adding a results file' ) ) {
    print $results_file (CONTENT)->[ $params->{'data'} ], "\n";
    close $results_file;

    if ( exists $params->{'ibex'} && exists $params->{'acctnum'} && exists $params->{'site'} ) {
      ok(
          IBEX::Results::ProcessResultsFiles::load_results_to_db(
                                                       $params->{'ibex'}, $params->{'acctnum'}, 'pat', $params->{'site'}
          ),
          'can call load_results_to_db() with parameters'
      );
    }
    else {
      ok( IBEX::Results::ProcessResultsFiles::load_results_to_db(),
          'can call load_results_to_db()' );
    }

  }

  return;
}

##===============================================================================
##
##  Subroutine: clean_up
##
##  Input: hash reference
##         ibex      => ibex number
##         site      => site id
##         acctnum   => account number
##         db        => database handle
##         file      => results file
##         opts      => org.opts
##         no_config => don't restore configresults.xml
##
##  Return: N/A
##
##  Description: Removes the data from the database table and deletes the
##               results file. Also renames the configresults.xml file and deletes
##               the test configresults.xml.
##
##===============================================================================
sub clean_up {
  my($params) = @_;

  ## remove results file
  if ( -e $params->{'file'} ) {
    unlink $params->{'file'};
  }

  ## restore configresults.xml file
  my $config_file = "$root$IBEX::DIR" . "inc$IBEX::DIR" . "$params->{'site'}$IBEX::DIR" . 'configresults.xml';
  if ( -e $config_file . '.bak' && !$params->{'no_config'} ) {
    unlink $config_file;
    rename $config_file . '.bak', $config_file;
  }

  ## clear test data from database table
  my $count =
    $params->{'db'}
    ->select_row( 'SELECT COUNT(*) AS count FROM ' . IBEX::Results::ProcessResultsFiles::RESULTS_TABLE() . ' WHERE ibex = ? AND site = ? AND account_number = ?',
                  @{$params}{ 'ibex', 'site', 'acctnum' } )->{'count'};

  if ($count) {
    $params->{'db'}->execute( 'DELETE FROM ' . IBEX::Results::ProcessResultsFiles::RESULTS_TABLE() . ' WHERE ibex = ? AND site = ? AND account_number = ?',
                              @{$params}{ 'ibex', 'site', 'acctnum' } );
  }
  
  if ($params->{'db_res'}) {
    set_field('org', "site=$site", 'opts', $params->{'db_res'}, IBEX::OrgOptions::DATABASE_RESULTS());    
  }

  my $log_path = IBEX::Results::ProcessResultsFiles::_log_directory() . substr($ibex, 0, 8) . '_process_results_files.txt';
  if (@restore_content) {
    open my $logfile, '>', $log_path;
    print $logfile @restore_content;
    close $logfile;
  } else {
    unlink $log_path;
  }
  
  # Remove test patients
  if ($params->{'final'}) {
    foreach my $tbl ('pat', 'hst') {
      foreach my $acct ('acctnum', 'acctnum2') {
        next unless $params->{$acct} =~ /\S/;
        $params->{'db'}->execute("DELETE FROM $tbl WHERE acctnum=?",  $params->{$acct});
      }
    }
  }

  return;
}

##===============================================================================
##
##  Subroutine: verify_content
##
##  Input: hash reference
##         db_count   => total number of rows
##         file_count => total number of lines
##         file       => full path of file (optional)
##         ibex       => ibex number
##         db         => database handle
##         site       => site id
##         acctnum    => account number
##         db_results => results are going to database
##                       1 - Yes, 0 - No
##
##  Return: N/A
##
##  Description: Verifies that the correct number of lines were added to the
##               results file. If no file path/name was passed then verify
##               that the database table has the correct number of entries.
##
##===============================================================================
sub verify_content {
  my($params) = @_;

  if ( ok( ( open my $results, '<', $params->{'file'} ), 'reading a results file' ) ) {
    @_ = <$results>;
    is($., $params->{'file_count'}, "number of rows added to file are correct" );
    close $results;
  }

  my $table_count =
    $db->select_row( 'SELECT COUNT(*) AS count FROM ' . IBEX::Results::ProcessResultsFiles::RESULTS_TABLE() . ' WHERE ibex = ? AND site = ? AND account_number = ?',
                     @{$params}{ 'ibex', 'site', 'acctnum' } )->{'count'};

  if ( $params->{'db_results'} ) {
    is($table_count, $params->{'db_count'}, "number of rows added to " . IBEX::Results::ProcessResultsFiles::RESULTS_TABLE()  . " are correct for ibex $params->{'ibex'}" );
  } else {
    is($table_count, $params->{'db_count'}, "number of rows added to " . IBEX::Results::ProcessResultsFiles::RESULTS_TABLE()  . " are correct for ibex $params->{'ibex'}");
  }

  return;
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
    <HL7_entry name="tests^loinc" column_name="" column_order="" field="4" max_size="200" repeat_code="" repeat_special="" replace="" segment="OBX" subfield="4">
      <display_type>LAB</display_type>
      <display_type>RAD</display_type>
    </HL7_entry>
    <HL7_entry name="tests^flag" column_name="" column_order="" field="8" max_size="20" repeat_code="R" repeat_special="" replace="" segment="OBX" subfield="0">
      <display_type>LAB</display_type>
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
    <entry name="ENTERRAD" desc="switch to enter rad results into chart or not (Y/N)" value="Y" />
    <entry name="OMITPRELIMINARY" desc="omit preliminary results (Y/N)" value="N" />
    <entry name="PRINTSTATUS" desc="switch to enter test status into chart or not (Y/N)" value="N" />
    <entry name="RESULT_DIAGNOSIS" desc="display result diagnosis (Y/N)" value="Y" />
    <entry name="abnormalarrow" desc="switch to display the abnormal flag arrows or not (Y/N)" value="Y" />
    <entry name="abnormalchart" desc="switch to print the abnormal codes on the chart or not (Y/N)" value="N" />
    <entry name="abnormalflag" desc="switch to display the abnormal flag with results or not (Y/N)" value="N" />
    <entry name="abnormalonly" desc="switch to display option for the critical only or not (Y/N)" value="Y" />
    <entry name="checkbox perm" desc="Users allowed to check/uncheck 'Most Current' checkbox or not (1 or 0)" value="1" />
    <entry name="default checkbox" desc="Default setting for 'Most Current' checkbox or not (Y/N)" value="N" />
    <entry name="default test name" desc="Default test name(department1&amp;test name1^department2&amp;test name2...)">
      <entry_key name="LAB" value="Lab Result" />
      <entry_key name="MIC" value="Other Result" />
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
    <entry name="overwrite" desc="enable switch from most current to all results/display all results always (1 or 0)" value="1" />
    <entry name="preserve comment format" desc="preserve comment format or not (1 or 0) " value="1" />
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
    <HL7_entry name="loinc" column_name="" column_order="" field="14" max_size="12" repeat_code="" repeat_special="" replace="" segment="OBR" subfield="1">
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
  </site>
  <site name="global_settings">
    <entry name="ENTERRAD" desc="switch to enter rad results into chart or not (Y/N)" value="Y" />
    <entry name="OMITPRELIMINARY" desc="omit preliminary results (Y/N)" value="N" />
    <entry name="PRINTSTATUS" desc="switch to enter test status into chart or not (Y/N)" value="N" />
    <entry name="RESULT_DIAGNOSIS" desc="display result diagnosis (Y/N)" value="Y" />
    <entry name="abnormalarrow" desc="switch to display the abnormal flag arrows or not (Y/N)" value="Y" />
    <entry name="abnormalchart" desc="switch to print the abnormal codes on the chart or not (Y/N)" value="Y" />
    <entry name="abnormalflag" desc="switch to display the abnormal flag with results or not (Y/N)" value="N" />
    <entry name="abnormalonly" desc="switch to display option for the critical only or not (Y/N)" value="Y" />
    <entry name="checkbox perm" desc="Users allowed to check/uncheck 'Most Current' checkbox or not (1 or 0)" value="1" />
    <entry name="default checkbox" desc="Default setting for 'Most Current' checkbox or not (Y/N)" value="N" />
    <entry name="default test name" desc="Default test name(department1&amp;test name1^department2&amp;test name2...)">
      <entry_key name="LAB" value="Lab Result" />
      <entry_key name="MIC" value="Other Result" />
      <entry_key name="NOVLAB" value="Lab Result" />
      <entry_key name="RAD" value="Radiology Result" />
    </entry>
    <entry name="dept names" desc="Department descriptions for different results (chart description&amp;dept value)">
      <entry_key name="LAB" value="LABORATORY" />
      <entry_key name="MIC" value="MICROBIOLOGY" />
      <entry_key name="NOVLAB" value="LABORATORY" />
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
      <entry_key name="MIC" value="LAB" />
      <entry_key name="NOVLAB" value="LAB" />
      <entry_key name="RAD" value="RAD" />
      <entry_key name="RMS" value="RAD" />
    </entry>
    <entry name="message types" desc="HL7 message type values for statuses and results">
      <entry_key name="ORM" value="status" />
      <entry_key name="ORU" value="result" />
      <entry_key name="OSU" value="status" />
    </entry>
    <entry name="overwrite" desc="enable switch from most current to all results/display all results always (1 or 0)" value="1" />
    <entry name="preserve comment format" desc="preserve comment format or not (1 or 0) " value="1" />
    <entry name="preserve result format" desc="preserve result format or not (1 or 0)" value="0" />
    <entry name="print table format" desc="print lab results in table format or not (1 or 0) " value="1" />
    <entry name="status_color" desc="status update flag values and display styles (value1&amp;color1^value2&amp;color2...)">
      <entry_key name="CA" value="#FFFF80" />
      <entry_key name="NW" value="#FF0000" />
      <entry_key name="OC" value="#FFFF80" />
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
  </site>
</results_config>

