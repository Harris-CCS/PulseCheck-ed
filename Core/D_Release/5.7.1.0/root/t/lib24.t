####################################################################
#                                                                  #
#                             lib24.t                              #
#                                                                  #
#   This program uses the Test::More module to test lib24.  Lib24  #
#   isn't really much to test, and this test script shows it.      #
#                                                                  #
#   Program Flow:                                                  #
#      Open database                                               #
#      Make sure lib24progs returns a hash with keys in it         #
#      Make sure  program_name routine can retrieve descriptions   #
#                                                                  #
#   R. Rarey  07/31/2007                                           #
#                                                                  #
####################################################################

use Test::More 'no_plan';
use strict;
require_ok('lib24.ibx');

my %progs = lib24progs();
unless(ok(keys(%progs) > 0, "%progs has entries")) {
	diag("%progs hash does not have any entries in it.  Cannot continue.");
	exit;
}

my $file = $progs{(keys(%progs))[0]};
is(IBEX::PROGRAMS::program_name($file), $progs{$file}, "Got expected file description from program_name()");