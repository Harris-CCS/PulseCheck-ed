#Makes the currently running process run in low priority (IDLE PRIORITY).
#This was originally written to enable a service to run in low priority.
#
#Simply perform 'use low_priority;' in your script to get it to run like that.
#Issuing a 'no low_priority;' would set the process priority to NORMAL. Though that is not lexical, so is of questionable use.
#
#For a Windows Service, just use a -Mlow_priority to load the module early in the Perl startup.
#Obviously, Perl will need to be able to find this module though.

package low_priority;
use lib40;
use Win32::Process;

#a closure... I don't want outside routines to call thise sub directly... protect it.
my $set_proc = sub {
  if ( $ENV{ 'MOD_PERL' } ) {
    die
      "You can't use the low_priority module under mod_perl. That could change the priority of the entire Apache process!!!";
  }
  if ( $ENV{ 'REQUEST_METHOD' } ) {
    warn(
      "low_priority.pm: Dubious use of the low_priority module in a web request. You probably do not want to be doing this because your web request would not be executing at full speed.\n"
        . IBEX::LIB40::stack_trace() );
  }
  my $level = shift;
  my $p;
  Win32::Process::Open( $p, $$, undef )
    or die "Can not open my own process $$!!!";
  $p->SetPriorityClass( $level );

  #there is no close process... wierd
};

sub import {
  $set_proc->( IDLE_PRIORITY_CLASS );
}

sub unimport {
  $set_proc->( NORMAL_PRIORITY_CLASS );
}

1;
