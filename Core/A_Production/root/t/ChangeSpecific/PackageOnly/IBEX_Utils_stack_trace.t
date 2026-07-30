########################################################################
##                                                                    ##
##                                                                    ##
##                        stack_trace.t                               ##
##      Test to make sure the IBEX::Utils::stack_trace correctly      ##
##        reports the called packages and line numbers, back to       ##
##        the original caller.                                        ##
##                                                                    ##
##      Note: Since the stack_trace routine prints out the line       ##
##             numbers and those need to be checked, adding more      ##
##             tests or lines to this code will throw off the         ##
##             expected line numbers, so adjust the checking code     ##
##                                                                    ##
########################################################################
use strict;
use Test::More tests => 6;
use lib '..';
use_ok('IBEX::Utils');

my $returned_stack = split_it(st_sub());
ok ($returned_stack->[0] =~ /^called st_sub/ && 
    $returned_stack->[1] =~ /^\s\smain::st_sub.*line 20$/, 
    'Call a routine in main');## 1

$returned_stack = split_it(IBEX::stack_trace_test1::st1_sub());
ok ($returned_stack->[0] =~ /^called st1_sub/ && 
    $returned_stack->[1] =~ /^\s\sIBEX::stack_trace_test1::st1_sub.*line 25$/, 
    'Call a package routine');## 2

$returned_stack = split_it(call_st1_sub());
ok ($returned_stack->[0] =~ /^called st1_sub/ && 
    $returned_stack->[1] =~ /^\s\sIBEX::stack_trace_test1::st1_sub.*line 64$/ &&
    $returned_stack->[2] =~ /^\s\smain::call_st1_sub.*line 30$/, 
    'A routine in main calls a package routine');## 3

$returned_stack = split_it(IBEX::stack_trace_test1::call_st1_sub());
ok ($returned_stack->[0] =~ /^called st1_sub/ && 
    $returned_stack->[1] =~ /^\s\sIBEX::stack_trace_test1::st1_sub.*line 78$/ &&
    $returned_stack->[2] =~ /^\s\sIBEX::stack_trace_test1::call_st1_sub.*line 36$/, 
    'A package routine calls another package routine');## 4

$returned_stack = split_it(have_it_call_st2_sub());
ok ($returned_stack->[0] =~ /^called st2_sub/ && 
    $returned_stack->[1] =~ /^\s\sIBEX::stack_trace_test2::st2_sub.*line 82$/ &&
    $returned_stack->[2] =~ /^\s\sIBEX::stack_trace_test1::call_st2_sub.*line 68$/ &&
    $returned_stack->[3] =~ /^\s\smain::have_it_call_st2_sub.*line 42$/,
    'A routine in main calls a package routine which calls another package routine');## 5




sub split_it {
  my @array = split "\n", $_[0];
  return \@array; 
}


####sub routines for testing below
sub st_sub {
  return IBEX::Utils::stack_trace('called st_sub');
}

sub call_st1_sub {
  return IBEX::stack_trace_test1::st1_sub();
}

sub have_it_call_st2_sub {
  return IBEX::stack_trace_test1::call_st2_sub();
}

package IBEX::stack_trace_test1;

sub st1_sub {
  return IBEX::Utils::stack_trace('called st1_sub');
}

sub call_st1_sub {
  return IBEX::stack_trace_test1::st1_sub();
}

sub call_st2_sub {
  return IBEX::stack_trace_test2::st2_sub();
}

package IBEX::stack_trace_test2;

sub st2_sub {
  return IBEX::Utils::stack_trace('called st2_sub');
}