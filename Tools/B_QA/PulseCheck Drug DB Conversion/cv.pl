use strict;
use Win32::ODBC;

my $DB = new Win32::ODBC('ibex');
do_sql('SELECT root FROM org WHERE site=1');
unless ( $DB->FetchRow() ) {
  print "Cannot open database - no log file can be generated\n";
  exit;
}
my $root = $DB->Data('root') . '\\';
$root =~ s/\\+/\\/g;
$root =~ s/^\\/\\\\/;
mkdir $root . 'logs' unless -e $root . 'logs';
my $log_root = $root . 'logs\\FDB Update';
mkdir $root . $log_root unless -e $log_root;

#
# Create the log file
#
my $run_date_time = formatted_times();
my $log           = $root . 'logs\\FDB Update\\' . $run_date_time . '.log';
open my $LOG, '>', $log or die("Cannot open log file '$log'");

logit('Create the fdb_data database ');
if ( do_sql('USE fdb_data') ) {
  do_sql('DROP TABLE multum_ndc_codes');
  do_sql('DROP TABLE multum_denorm');
  do_sql('DROP TABLE multum_cat');
}
else {
  unless ( do_sql('CREATE DATABASE fdb_data') ) {
    logit('Failed to create fdb_data database');
    exit 0;
  }
}

logit('Create database tables');
open( my $FI, '<', "tables\\install.sql" ) || die("Unable to open primary update file install.sql");
my $statement;
while ( chomp( my $in = <$FI> ) ) {
  if ( uc($in) eq 'GO' ) {    ## go execute it ##
    do_sql($statement);
    $statement = '';
  }
  else {
    $statement .= $in;
  }
}
close $FI;

logit('Load table data');
my %table_size;
open( $FI, '<', 'tables\\install.ini' ) || die("Unable to open primary update file install.ini");
while (<$FI>) {
  chomp;
  my( $table, $val ) = split '=';
  $table_size{$table} = $val;
}
close $FI;

$DB->Sql('select @@servername AS servername');
$DB->FetchRow();
my $server_name = $DB->Data('servername');
foreach my $table ( 'multum_cat', 'multum_denorm', 'multum_ndc_codes' ) {
  next unless -e "tables\\$table.dat";

  my $command;
  if ( $root =~ /^[\/\\]+(\d+\.\d+\.\d+\.\d+)[\/\\]/ ) {
    logit("bcp to server '$server_name'");
    $command = "bcp multum.dbo.$table in tables\\$table.dat -T -n -E -S$server_name > \"$log_root\\bcp_$table.log\"";
    logit("Running - $command");
    system($command);
  }
  else {
    logit("bcp to localhost");
    $command = "bcp multum.dbo.$table in tables\\$table.dat -T -n -E > \"$log_root\\bcp_$table.log\"";
    logit("Running - $command");
    system($command);
  }

  do_sql("SELECT count(*) AS cnt FROM $table");
  $DB->FetchRow();

  my $cnt = $DB->Data('cnt');
  if ( $cnt != $table_size{$table} ) {
    logit("FAILED -- BCP Data Load: $table - $cnt/$table_size{$table}\n");
  }
  else {
    logit("Load of '$table' Complete\n");
  }
}

sub do_sql {
  my $sql = shift;
  $DB->Sql($sql);
  my( $ERN, $ERT, $ERC ) = $DB->Error();
  logit("Sql failed: '$sql'\n$ERN / $ERT / $ERC\n") if $ERN > 0;
  return $ERN ? 0 : 1;
}

#log information to the file log and screen
sub logit {
  print_log(@_);
  print scalar( localtime() ), ': ', @_, "\n";
}

#internal log routine
sub print_log {
  die "Failed writing to log" unless print $LOG scalar( localtime() ), ': ', @_, "\n";
}

#get formatted time in the pattern YYYYMMDDHHmmSS
sub formatted_times {
  my( $SS, $MN, $HH, $DD, $MM, $YY ) = ( localtime( $_[0] || time ) )[ 0 .. 5 ];
  $MM++;
  $YY += 1900;
  $MM = sprintf "%02d", $MM;
  $DD = sprintf "%02d", $DD;
  $HH = sprintf "%02d", $HH;
  $MN = sprintf "%02d", $MN;
  return ( $YY . $MM . $DD . $HH . $MN );
}

