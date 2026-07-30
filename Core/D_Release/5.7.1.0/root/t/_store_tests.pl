use DBI;
use constant TABLES => ('daily_tests', 'single_tests');
use constant good_daily => 'All tests successful';
use constant single_fail => 'Failed test';

open my $test_results_fh, '<', "test-results-email.html" or die "Could not open test results log file: $!";

my @data = <$test_results_fh>;

#CREATE TABLE [single_tests] (
# [num] [int] IDENTITY (1, 1) NOT NULL ,
# [test_run_date] [datetime] NULL CONSTRAINT [DF_single_tests_test_run_date] DEFAULT (getdate()),
# [test_result] [text] NOT NULL ,
# [test_name] [varchar] (80) NOT NULL ,
# [ip_address] [varchar] (20) NOT NULL,
# [error] int NOT NULL,
# CONSTRAINT [PK_single_tests] PRIMARY KEY  CLUSTERED
# (
#   [num]
# )  ON [PRIMARY]
#) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]

#CREATE TABLE [daily_tests] (
# [num] [int] IDENTITY (1, 1) NOT NULL ,
# [test_run_date] [datetime] NULL CONSTRAINT [DF_daily_tests_test_run_date] DEFAULT (getdate()),
# [ip_address] [varchar] (20) NOT NULL,
#   [test_result] [text]  NOT NULL,
# [error] int NOT NULL,
# CONSTRAINT [PK_daily_tests] PRIMARY KEY  CLUSTERED
# (
#   [num]
# )  ON [PRIMARY]
#) ON [PRIMARY] TEXTIMAGE_ON [PRIMARY]

my $table = $ARGV[0];
my $test_name = $ARGV[1];
my $db = db_connect('pulsecheck_unit_testing');
$table = '' unless grep { $_ eq $table } TABLES;

# Format/remove data before storage
foreach(@data) {
  # Remove data that we don't care about
  if (/^\s*Can'?t de\w+ize, too big/ || /^\s*Enormous test number seen/ || /^\s*Use of uninitialized/) {
    $_ = undef;
    next;
  }
  s/\'//g;
  s/\.t\s*(\.+)\s*/$1/;
}
@data = grep { defined } @data;

if($table && $db) {
  my $sql = 'INSERT INTO ' . $table . ' (';
  my $data = join('', @data);
  my $ip = $ENV{'REMOTE_ADDR'} || 'localhost';
  my $error = -1;
  if($table eq 'daily_tests'){
    $error = 1;
    if(index($data,good_daily) > -1){
      $error = 0;
    }
    $sql .= "test_result,ip_address,error) VALUES ('$data','$ip',$error)"
  } else {
    $error = 0;
    if(index($data,single_fail) > -1){ $error=1; }
    $sql .= "test_name, test_result, ip_address,error) VALUES ('$test_name','$data','$ip',$error)";
  }
  $db->do($sql);
  $db->disconnect();
} elsif(!$table) {
  db_error("Invalid table spec: $ARGV[0]");
}

#store current test run in a flat file...because pulling the test data from the database is a pain in the butt
# when all you want to see is what happened last time
open my $CURRENT, '>', '_last_test_output.txt';
print $CURRENT @data;
close $CURRENT;


sub db_connect {
  my $dsn = shift;
  $db = DBI->connect('dbi:ODBC:' . $dsn, undef, undef, {
    'ChopBlanks'         => 1,
    'RaiseError'         => 1,
    'ShowErrorStatement' => 1,
    'HandleError'        => sub {
      db_error("Database Error! Error code: '$DBI::err' Error message: '$_[0]'");
    },
  });
  if ($db) {
    return $db;
  } else {
    db_error('Cannot connect to ' . $dsn . ' database');
    return undef;
  }
}

# Log a database error
sub db_error {
  my $msg = shift;

  unshift(@data, '<SPAN style="color:red;font-weight:bold;font-size:16px">' . $msg . '</SPAN>' . "\n");
}