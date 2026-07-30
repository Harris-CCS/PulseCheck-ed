use strict;
use lib '..';
use IBEX::Utils;

###   Test a Get method with no query string   ###
$ENV{'REQUEST_METHOD'} = 'GET';
my $params = IBEX::Utils::get_params();

###   Write to an output file to indicate we did not hang   ###
open OUTPUT_FILE, ">test_output.txt" || die "Cannot open output file";
print OUTPUT_FILE "Created process is writing to output file\n";
print OUTPUT_FILE "Created process is writing second line";
close OUTPUT_FILE;
