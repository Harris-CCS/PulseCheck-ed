use strict;

package IBEX::MAIL;

  require 'InsightED/utils.pm';

  my $root;
  unless ( $root ) {
    my $root = IBEX::UTILS::get_root();
    push @INC, $root . 'root';
    require 'lib02.ibx';
    require 'IBEX' . $IBEX::DIR . 'DB.pm';
  }

  sub new {
    my ( $class, $rargs ) = @_;
    my $self = bless { },$class;
    my $org = IBEX::UTILS::sql_list ( "SELECT site,mailroot,smtpserver,smtpport,name FROM org WHERE status='A'" );
    foreach ( @{$org} ) {
      my $s = $_->{'site'};
      $self->{'mailroot'}->{$s}   = $_->{'mailroot'};
      $self->{'smtpserver'}->{$s} = $_->{'smtpserver'};
      $self->{'smtpport'}->{$s}   = $_->{'smtpport'};
      $self->{'site_names'}->{$s} = $_->{'name'};
    }
    $self->{'log'}  = $rargs->{'log'};
    $self->{'args'} = $rargs;
    $self->{'root'} = $root;
    $self->{'db'}   = IBEX::DB->create('ibex');
    $self;
  }

  sub get_mail_objects {
    my $self = shift;
    my ( $site ) = @_;
    
    $self->_db_connection_check();
    my $i = IBEX::MAIL::INTERNAL->new( {
      'db'       => $self->{'db'},
      'site'     => $site,
      'mailroot' => $self->{'mailroot'}->{$site}
    } );
    $self->{'log'}->print(
      "Fail to create PulseMail object for Site = $site : " .
      join ( ';', @IBEX::MAIL::INTERNAL::errors ) ) if ! $i;
    my $e;
    if ( $self->{'smtpserver'}->{$site} && $self->{'smtpport'}->{$site} ) {
      $e = IBEX::MAIL::EXTERNAL->new( {
        'site'       => $site,
        'smtpserver' => $self->{'smtpserver'}->{$site},
        'smtpport'   => $self->{'smtpport'}->{$site}
      } );
      $self->{'log'}->print(
        "Fail to create SMTP Mail object for Site = $site : " .
        join ( ';', @IBEX::MAIL::EXTERNAL::errors ) ) if ! $e;
    }
    ( $i, $e );
  }

  sub send_user_mail {
    my ( $self, $site, $pulsemail_users, $smtp_mail_users, $mail_subject, $mail_header, $mail_body ) = @_;
    my( $imail, $email ) = $self->get_mail_objects( $site );
    my @subjects = (ref $mail_subject eq ref []) ? @{$mail_subject} : ($mail_subject);
    push(@subjects, $subjects[0]) if (@subjects < 2);
    my %mail_settings = (
      'sender'    => 0,
      'subject'   => $subjects[0],
      'message'   => $mail_body,
      'othersite' => $site,   # The site where the mail will will be saved 
    );
    my @mail_failed;
    foreach my $user ( @{$pulsemail_users} ) {
      next if !$user;
      $mail_settings{'recipient'} = $user;
      if ( ! $imail ) {
        push @mail_failed, "Pulsemail user $user : Pulsemail error";
      } else {
        while ( 1 ) {
          $imail->{'errors'} = [];
          last if $imail->sendmsg( \%mail_settings );
          # Pulsemail can fail due to Sql Database server communication loss
          # if the connection is OK, then the message cannot be sent for some other reason
          if ( $self->_db_connection_check($imail) ) {
            push @mail_failed, "Pulsemail user $user : " . $imail->geterrors();
            last;
          } else {
            # the new DB handle has been established
            # create a new mail object using the re-connected db handle
            $imail = IBEX::MAIL::INTERNAL->new( {
              'db'       => $self->{'db'},
              'site'     => $site,
              'mailroot' => $self->{'mailroot'}->{$site},
            } );
          }
        }
      }
    }
    if ( $self->{'smtpserver'}->{$site} && $self->{'smtpport'}->{$site} ) {
      $mail_settings{'message'} = "$mail_header\n\n$mail_body";
      $mail_settings{'subject'} = $subjects[1];
      foreach my $user ( @{$smtp_mail_users} ) {
        next if ! $user;
        $mail_settings{'sender'} = $mail_settings{'recipient'} = $user;
        $email->{'errors'} = [];
        if ( ! $email || ! $email->sendmsg( \%mail_settings ) ) {
          push @mail_failed, "$user : " . ( $email ? $email->geterrors() : 'SMTP mail error' );
        }
      }
    }
    if ( @mail_failed ) {
      $self->{'log'}->print(
        "\nFailed to send notification(s) for '$subjects[0]' :\n" .
        "--------------------------\n" .
        $mail_header . "\n" . $mail_body . "\n",
        "--------------------------\n" .
        " for the following recipients\n - " .
        join ( "\n - ", @mail_failed )
      );
    }
  }
  
  sub _db_connection_check {
    my $self = shift;
    return 1 if $self->{'db'}->execute ( 'USE ibex' );
    # Attempt to reconnect
    $self->{'log'}->print( 'Insight Mail Database communication lost' );
    $self->{'db'}->close();
    while  ( 1 ) {
      last if $self->{'db'} = IBEX::DB->create('ibex');
    }
    $self->{'log'}->print( 'Insight Mail Database communication restored' );
    return 0;
  }

1;
