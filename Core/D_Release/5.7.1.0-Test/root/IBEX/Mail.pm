## Package: IBEX::Mail
##
## Purpose: base package for sending mail from PulseCheck
##
## Methods: clear_errors
##          get_errors
##          get_last_error
##          _build_errors
##          _check_subject
##
## Tests: IBEX_Mail.t
package IBEX::Mail;
use strict;

## Method: clear_errors
##
## Purpose: Used clear all errors before doing another mail operation
##
## Parameters: None
##
## Returns: None
sub clear_errors {
  my $self = shift;
  delete $self->{'errors'};
}

## Method: get_errors
##
## Purpose: Used to reveal all errors
##
## Parameters: None
##
## Returns: a <br>- or \n-delimited string of errors
sub geterrors {
  my $self = shift;
  my $delim = exists $ENV{'REQUEST_METHOD'} ? '<br>' : "\n";
  return $self->{'errors'} ? join $delim, @{$self->{'errors'}} : undef;
}

## Method: get_last_error
##
## Purpose: Used to reveal last reported error
##
## Parameters: None
##
## Returns: The last error the object had
sub get_last_error {
  my $self = shift;
  return $self->{'errors'} ? ${$self->{'errors'}}[-1] : undef;
}

## Method: sendmsg (deprecated)
##
## Purpose: see send_message
##
## Parameters: see send_message
##
## Returns: see send_message
##
## Note: This method is here for backwards compatibility only, 
##       send_message should be used for sending internal/external mail
sub sendmsg {
  my $self = shift;
  my %args = ref $_[0] eq ref {} ? %{$_[0]} : @_;
  
  $args{'to'} = $args{'recipient'};
  $args{'from'} = $args{'sender'};
  
  return $self->send_message(\%args);
}

## Method: _build_errors
##
## Purpose: add a new error onto the object's list of errors
##
## Parameters: 0 - the error message
##
## Returns: None
sub _build_errors {
  my $self    = shift;
  my $errmsg  = shift;
  push @{$self->{'errors'}}, $errmsg;
  return;
}

## Method: _check_subject
##
## Purpose: Verify a subject has been provided, 
##          substringing the subject, if necessary
##
## Parameters: 0 - the subject of the message
##
## Returns: a boolean indicating whether subject exists
##
## Note: the subject also gets substringed to 80 characters
sub _check_subject {
  my $self = shift;
  my $subject = shift;

  return unless ${$subject} =~ /\S/;
  
  if ( length( ${$subject} ) > 80 ) {
    ${$subject} = substr( ${$subject}, 0, 80 );
  }

  return 1;
}

1;