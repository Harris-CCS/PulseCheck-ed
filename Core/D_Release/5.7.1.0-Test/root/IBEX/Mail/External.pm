use strict;

## Package: IBEX::Mail::External
##
## Purpose: Send out e-mail messages
##
## Methods: new
##          send_message
##          sendmsg
##          _send_smtp
##
## Tests: IBEX_Mail_External.t
package IBEX::Mail::External;
use base 'IBEX::Mail';

use IBEX::AUTH;
use IBEX::Utils;
use IBEX::Time;
require 'lib34.ibx';
use IO::Socket;

use constant DEFAULT_PORT => 25;

## Method: new
##
## Purpose: create a new IBEX::Mail::External object
##
## Parameters: 0 - a hash ref with the following keys/values:
##                 smtpserver - mail server IP address or DNS name (mail1.picis.com)
##                 smtpport   - PORT where SMTP is responding from, defaults to DEFAULT_PORT()
##
## Returns: an IBEX::Mail::External object
sub new {
  my $class = shift;
  my $self = shift;

  die 'Missing SMTP server' unless $self->{'smtpserver'};

  bless $self, $class;

  $self->{'errors'} = [];

  $self->{'smtpport'} = DEFAULT_PORT unless $self->{'smtpport'} =~ /^\d+$/;## use a default port of 25

  return $self;
}

## Method: send_message
##
## Purpose: Sends an external mail message
##
## Parameters: 0 - a hash ref with the following keys/values:
##                 to - email address for reciever
##                 subject   - subject of email 
##                 message   - email message
##                 from    - sending email address
##
## Returns: a boolean indicating the success of sending the message
##
## NOTE: If both to and from reside on same domain then the to and from
##   does not need the domain suffix ie:(@domain.com) it can be ommitted
sub send_message {
  my $self = shift;
  my $args = shift;

  $self->clear_errors();

  my $failed_pre_checks;  
  # If any of these 3 checks fail, don't try to send the message but
  # do fall through to the logging routine.
  unless ($self->_check_subject(\$args->{'subject'})) {
    $self->_build_errors("Subject is not correctly set");
    $failed_pre_checks = 1;
  }

  if (!$args->{'to'}) {
    $self->_build_errors("to value not valid to = [$args->{to}]" );
    $failed_pre_checks = 1;    
  }

  if (!$args->{'from'}) {
    $self->_build_errors("from value not valid from = [$args->{from}]");
    $failed_pre_checks = 1;    
  }

  if (!$failed_pre_checks && !$self->_send_smtp($args)) {
    $self->_build_errors("Failed To Send SMTP Message");
  }
  
  my $ROOT = IBEX::Utils::get_root();
  my $SITE = $IBEX::AUTH::USER_SITE;
  my $USER = $IBEX::AUTH::USER || 'UNKNOWN';
  
  my $type = 'success';
  my $error_line;
  
  my $errors = $self->geterrors();
  if ($errors =~ /\S/) {
    # Indent error lines and convert HTML breaks to newlines
    $errors =~ s/<br>/\n  /gi;    
    $error_line = "Errors:\n $errors\n";
    $type = 'errors encountered';
  }
  
  # Remove the message from the stack trace, then restore it in case a
  # calling program might want it
  my $original_message = $args->{'message'};
  $args->{'message'} = '[REMOVED]';
  my $stack_trace = IBEX::Utils::stack_trace();
  $args->{'message'} = $original_message;
  
  my $log_file = $ROOT . $IBEX::DIR . 'temp' . $IBEX::DIR . substr(IBEX::Time::timestamp(), 0, 8) . '_mail_log.txt';
  open my $log_fh, '>>', $log_file;
  IBEX::CHART::file_lock($log_fh);
      
  print $log_fh 
    scalar(localtime()), "\tExternal mail $type\n",
    $stack_trace,
    "User:    $USER\n",
    "Site:    $SITE\n",
    "Server:  '$self->{'smtpserver'}'\n",
    "Port:    '$self->{'smtpport'}'\n",
    "Subject: '$args->{'subject'}'\n",
    "From:    '$args->{'from'}'\n",
    "To:      '$args->{'to'}'\n",
    "$error_line\n";
  close $log_fh;
  
  return ($errors ? undef : 1);
}

## Method: _send_smtp
##
## Purpose: "internal" routine which actually sends the external messages
##
## Parameters: 0 - a hash ref with the following keys/values:
##                 to - email address for reciever
##                 subject   - subject of email - Optional if Message has been passed in
##                 message   - email message - Optional if Subject has been passed in
##                 from    - sending email address
##
## Returns: a boolean indicating the success of sending the message
sub _send_smtp {
  my $self = shift;
  my $args = shift;

  my $CR = chr( 13 ) . chr( 10 ); ## \r\n 

  my $msgheaders = 'To: ' . $args->{'to'}    . $CR
                 . 'From: ' . $args->{'from'}     . $CR
                 . 'Reply-to: ' . $args->{'from'} . $CR
                 . 'Subject: ' . $args->{'subject'} . $CR;

  my $sock = new IO::Socket::INET(
          PeerAddr => $self->{'smtpserver'} . ':' . $self->{'smtpport'},
          Proto    => 'TCP',
          Type     => SOCK_STREAM
  );

  unless ( $sock ) {
    $self->_build_errors("IO::Socket::INET Constructor Failed - $@");
    return;
  }

  my $result;
  ## Check the Greet from the server. ##
  chomp( $result = <$sock> );
  if ( $result !~ /^22\d/ ) { ## Valid response
    $self->_build_errors( 'Server Greet failed ' . $result );
    return;
  }

  my $hostname = $ENV{'COMPUTERNAME'};
  print $sock 'HELO ' . $hostname . $CR;
  chomp( $result = <$sock> );
  if ( $result !~ /^25\d/ ) { ## Valid response
    $self->_build_errors( 'HELO ' . $hostname . ' failed ' . $result );
    return;
  }

  ## MAIL FROM ##
  print $sock 'MAIL FROM: ' . $args->{'from'} . $CR;
  chomp( $result = <$sock> );
  if ( $result !~ /^25\d/ ) { ## Valid response
    $self->_build_errors(   'MAIL FROM from = ['
                          . $args->{'from'}
                          . '], failed '
                          . $result );
    return;
  }

  ## RCPT ##
  print $sock 'RCPT TO: ' . $args->{'to'} . $CR;
  chomp( $result = <$sock> );
  if ( $result !~ /^25\d/ ) { ## Valid response
    $self->_build_errors(   'RCPT TO: to = ['
                          . $args->{'to'}
                          . '], failed '
                          . $result );
    return;                          
  }

  ## DATA ##
  print $sock 'DATA' . $CR;
  chomp( $result = <$sock> );
  if ( $result !~ /^354/ ) { ## 354 - enter mail
    $self->_build_errors( 'DATA Write Failed ' . $result );
    return;
  }

  ## HEADERS && MESSAGE  ##
  print $sock $msgheaders . $CR . $args->{'message'};
  print $sock $CR . '.' . $CR;
  chomp( $result = <$sock> );
  if ( $result !~ /^250/ ) { ## 250 - Command Completed
    $self->_build_errors('HEADERS and MESSAGE write failed ' . $result);
    return;
  }

  print $sock 'QUIT' . $CR;
  chomp( $result = <$sock> );
  if ( $result !~ /^221/ ) { ## 221 - Closing Connection
    $self->_build_errors( 'Goodbye failed. ' . $result );
    return;
  }

  $sock->close();

  return 1;
}

1;