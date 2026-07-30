use strict;

## Package: IBEX::Mail::Internal
##
## Purpose: Used to send internal mail (PulseMail)
##
## Methods: new
##          send_message 
##
## Tests: IBEX_Mail_Internal.t
package IBEX::Mail::Internal;
use base 'IBEX::Mail';

use IBEX::Time;
use IBEX::Utils;

use constant NEW => 'N';

## Method: new
##
## Purpose: Create a new IBEX::Mail::Internal object
##
## Parameters: 0 - a hash ref with the following required keys/values:
##                 db   - an IBEX::DB object
##                 site - user's site
##                 mailroot - the mail root in org
##
## Returns: a new IBEX::Mail::Internal object
sub new {
  my ($class, $self) = @_;

  unless (ref $self->{'db'} && $self->{'site'} && -d $self->{'mailroot'}) {
    die 'Invalid params';
  }

  $self->{'errors'} = [];

  bless $self, $class;
  return $self;
}

## Method: send_message
##
## Purpose: send an internal message (PulseMail)
##
## Parameters: 0 - a hash ref with the following keys/values:
##                 to      - Recipient user number
##                 subject - subject of message
##                 message -  Message being sent
##                 from    - Sender user number
##                 othersite (optional)     - Different SITE number other than current $SITE
##                 returnreceipt (optional) - A boolean return receipt
##
## Returns: a boolean indicating success of creating the PulseMail
sub send_message {
  my $self = shift;
  my $args = shift;
  
  unless ($self->_check_subject(\$args->{'subject'})) {
    $self->_build_errors('Subject is not correctly set');
    return;
  }

  $self->{'insertsite'} = $args->{'othersite'} =~ /^\d{1,3}$/ ? $args->{'othersite'} :
                                                           $self->{'site'};

  ## TODO: Get calling files to use a boolean for returnreceipt instead of Y, N, and n
  $args->{'returnreceipt'} = $args->{'returnreceipt'} ? 'Y' : 'N';

  my $mailfile = IBEX::Utils::crand( 8 );
  
  ## NOTE: Columns status and type have hard-coded values in MAL insert
  my $SQL = "INSERT INTO mal (mid, rec, fr, dateadd, subject, status, rr, site)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?)";
  $self->{'db'}->execute($SQL, 
                         $mailfile, $args->{'to'}, $args->{'from'},
                         IBEX::Time::timestamp_no_seconds( IBEX::Time::site_time( $self->{'insertsite'} ) ), 
                         $args->{'subject'}, NEW(), $args->{'returnreceipt'}, $self->{'insertsite'});
  
  my $error = $self->{'db'}->error();
  if ( $error->num() ) {
    IBEX::Utils::dtfl( $SQL, $error->text(), undef, $self->{'site'} );
    $self->_build_errors('Failed Insert Into MAL Table: ' . $error->text());
    return;
  }

  my $maildir = $self->{'mailroot'} . $IBEX::DIR . $args->{'to'};
  mkdir $maildir unless -d $maildir;

  my $user_mail_file = $maildir . $IBEX::DIR . $mailfile;
  if (open my $MF, '>', $user_mail_file) {      
    $args->{'message'} =~ s/<BR>/\n/ig;
    $args->{'message'} =~ s/\s+$//s;
    $args->{'message'} =~ s/\$\$MAILID\$\$/$mailfile/g;
    print $MF $args->{'message'};
    close $MF;
  }
  else {
    $self->_build_errors("Unable To Open File $user_mail_file: $!");
    return;
  }

  return 1;
}

1;  