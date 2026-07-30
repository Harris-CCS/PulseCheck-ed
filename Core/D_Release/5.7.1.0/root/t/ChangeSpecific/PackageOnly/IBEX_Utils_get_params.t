#################################################################
#                                                               #
#                  IBEX_Utils_get_parms.t                       #
#                                                               #
#   This program uses the Test::More module to test the         #
#   lib40_get_parms module. This module is used to retrieve     #
#   screen parameters. Three main tests are performed.          #
#   1. Call get_params with a short file                        #
#   2. Call get_params with a large file                        #
#   3. Spawn a process to call get_params for a Get method with #
#      no query string                                          #
#                                                               #
#    Program Flow:                                              # 
#   Open file and redirect to short file                        #
#   Set method to POST                                          #
#   Call get_params module                                      #
#   Verify data length read                                     #
#   Open file and redirect to long file                         #
#   Call get_params module                                      #
#   Verify data length read                                     #
#   Create spawn process                                        #
#   Verify spawned process did not hang                         #
#                                                               #
#   P. Milindawad  6/21/2007                                    #
#                                                               #
#################################################################
 
use strict;
use Config;
use Time::Local;
use Win32::Process;
use Win32;
use Test::More tests => 24;
push(@INC, '..');
use_ok('IBEX::Utils');
my $read_length;
my $file_flag;
my $text_file;
my $perl_path = $Config{'perlpath'};


###################################################
###   Verify that short test text file exists   ###
###################################################

$text_file = 'test_text_short.txt';
if ((-e $text_file) && (-s $text_file)) {
    $file_flag = 'y';
  }

ok($file_flag, "$text_file exists");

open STDIN, "<$text_file";
$ENV{'REQUEST_METHOD'} = 'POST';
$ENV{'CONTENT_LENGTH'} = 620;
my $params=IBEX::Utils::get_params();
$read_length = length($params);
ok(length($params) == 620, "Expected 620 bytes, read $read_length");

open SHORT_FILE, "<$text_file";
my $short_file = <SHORT_FILE>;
close SHORT_FILE;
ok($short_file eq $params, "Data read in as expected");


##################################################
###   Verify that long test text file exists   ###
##################################################

$text_file = 'test_text_long.txt';
ok((-e $text_file) && (-s $text_file), "$text_file exists");

open STDIN, "<$text_file";
$ENV{'REQUEST_METHOD'} = 'POST';
$ENV{'CONTENT_LENGTH'} = 88058;
$params=IBEX::Utils::get_params();
$read_length = length($params);
ok(length($params) == 88058, "Expected 88058 bytes, read $read_length");

open LONG_FILE, "<$text_file";
my $long_file = <LONG_FILE>;
close LONG_FILE;
ok($long_file eq $params, "Data read in as expected");


##############################################################
###  Verify that the array processing of parameters works  ###
##############################################################

$text_file = 'test_text_parms.txt';
ok((-e $text_file) && (-s $text_file), "$text_file exists");

open PARM_FILE, "<$text_file";
my $parm_file = <PARM_FILE>;
close PARM_FILE;

open STDIN, "<$text_file";
$ENV{'REQUEST_METHOD'} = 'POST';
$ENV{'CONTENT_LENGTH'} = length($parm_file);
my @params=IBEX::Utils::get_params();

ok ( @params == 6, "The correct number of parameters was read" );

ok ( $params[0]->{'name'} eq 'a', "The first parm name is correct" );
ok ( $params[0]->{'val'}  eq 1,   "The first parm value is correct" );

ok ( $params[1]->{'name'} eq 'b', "The second parm name is correct" );
ok ( $params[1]->{'val'}  eq 2,   "The second parm value is correct" );

ok ( $params[2]->{'name'} eq 'c', "The third parm name is correct" );
ok ( $params[2]->{'val'}  eq 3,   "The third parm value (with convertion text) is correct" );

ok ( $params[3]->{'name'} eq 'd', "The fourth parm name (with convertion text) is correct" );
ok ( $params[3]->{'val'}  eq 4,   "The fourth parm value is correct" );

ok ( $params[4]->{'name'} eq 'e', "The fifth parm name (with convertion text) is correct" );
ok ( $params[4]->{'val'}  eq 5,   "The fifth parm value (with convertion text) is correct" );

ok ( $params[5]->{'name'} eq 'f', "The first parm name is correct" );
ok ( $params[5]->{'val'}  eq 6,   "The first parm value is correct" );



################################################################
###   Create separate process to call get_params for a Get   ###
###   method with no query string                            ###
################################################################

my $proc_obj;
my $create_rc = Win32::Process::Create($proc_obj,
                                       $perl_path,
                                       "perl get_param_test.pl",
                                       0,
                                       NORMAL_PRIORITY_CLASS,
                                       "."
                                      );

sleep 5;
ok($create_rc, "Process spawned to call get_params routine");
ok((open INPUT_FILE, "<test_output.txt"), "Spawned process created output file");
close INPUT_FILE;

ok((unlink 'test_output.txt'), "Test file deletion");

