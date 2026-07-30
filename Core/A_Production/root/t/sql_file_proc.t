#################################################################
#                                                               #
#                    sql_file_proc.t                            #
#                                                               #
#   This program uses the Test::More module to determine if     #
#   an invalidsql.log file exists in the root directory.        #
#   if it exists and is not empty, the test will fail.          #
#                                                               #
#   Debug Mode: set value of $debug to 1 and the log file will  #
#      not be rolled over.                                      #
#                                                               #
#   Program Flow:                                               # 
#      Open database                                            #
#      Retrieve root dir from org table                         #
#      Check for invalidsql.log in root directory               #
#      If invalidsql.log exists and is not empty,               #
#         process file                                          #
#                                                               #
#   P. Milindawad  7/20/2006                                    #
#                                                               #
#################################################################
 
use strict;
use Time::Local;
use Test::More tests => '3';
use TestMethods;
my $debug = 0;

my $root = get_root();
ok($root,'$root has value');
ok(-e $root, '$root exists');
my $root_root = $root . 'root';
my $error_flag=undef;

$debug && print "\n\nApplication Root directory is [$root_root]\n\n";

#  Verify that invalidsql.log exists and contains something
my $sql_log_file = $root_root.'\\invalidsql.log';
if ((-e $sql_log_file) && (-s $sql_log_file)) {
    $error_flag = 'y';
  }

ok(!$error_flag, "$sql_log_file does not exist or is empty");

#  If a valid file exists, call routine to write out the contents  
if ($error_flag) {
    &write_log_msgs($sql_log_file);
  }


sub write_log_msgs {

   my $sql_log_file = shift;
   my ($SS, $MN, $HH, $DD, $MM, $YYYY,,,) = localtime(time);
   $MM++;
   $YYYY +=1900;
   my $log_date = sprintf "%4d%02d%02d%02d%02d%02d",$YYYY,$MM,$DD,$HH,$MN,$SS;

   ###  Rename invalidsql.log by appending date and time  ###
   my $log_file_out=$sql_log_file.'.'.$log_date;
   rename $sql_log_file, $log_file_out;

   open LOG_FILE, "$log_file_out" || die "Cannot open $log_file_out";

   while (<LOG_FILE>) {
     chomp;
     diag($_);
    }

   close LOG_FILE;
   ###  In debug mode, the log file will be renamed back to fatal.log  ###
   $debug && rename $log_file_out, $sql_log_file;

}
