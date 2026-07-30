use strict;

package IBEX::DEPT_NOTIFY::HANDLER;

  our @ISA = ('IBEX::MAIL'); # Provide access to the 'new' and 'send_user_mail' methods

  BEGIN {
    my $local_root = &IBEX::UTILS::get_local_root();
    push @INC, $local_root . 'root\\';
  }
  
  use IBEX::Time;
  my $timezone_package;
  {
    # site time processing only occurs when the new methods in the package exists
    my $tmpobj = bless( [], 'IBEX::Time' );
    $timezone_package = $tmpobj->can( 'site_time' ) ? 1 : 0;
  }

  require 'InsightED/utils.pm';
  require 'InsightED/mail.pm';

  use XML::Parser;

  use constant MAX_TRACKING    => 5;
  use constant RULE_MESSAGE_ID => 'rule_message_id';
  use constant RULE_MESSAGE    => 'rule_message';

  sub notify {
    my ( $self, $arule, $stats, $result ) = @_;

    my $id   = $arule->{'id'};
    my $name = $arule->{'name'};
    my $site = $stats->{'site'};

    IBEX::UTILS::check_timezone_change($self->{'log'});
    my $ibex = IBEX::Time::timestamp();
    my $trxdate = IBEX::Time::timestamp_no_seconds(  $timezone_package ? IBEX::Time::site_time($site) : time() );
    
    my ( $msg, $mail_msg );
    if ( $result eq 'E' || $result eq 'C' ) {
      $msg = $mail_msg = ( $result eq 'E' ? 'Syntax' : 'Context' ) . " Error processing rule '$name' on site $self->{'site_names'}->{$site}";
      $self->{'log'}->print ( $msg );
    } else {
      $msg = $arule->get_meta_data('track_brd_msg');
      $mail_msg = $arule->get_long_description();
      $self->{'log'}->print ( "Triggering rule '$name' on site $self->{'site_names'}->{$site}" );
      # The level will be updated in the org table and the audit is done every iteration the rule fires
      # when a department level is specified
      my $em = $arule->get_meta_data('dept_level');
      if ( $em ne 'n' && length($em) == 1 ) {
        my $org = IBEX::UTILS::sql_hash ( 'SELECT opts,gotextel FROM org WHERE site=?', $site);
        substr ( $org->{'opts'}, 111, 1 ) = $em;
        IBEX::UTILS::sql_exec ( 'UPDATE org SET opts=? WHERE site=?', $org->{'opts'}, $site );
        if ( $org->{'gotextel'} eq 'Y' ) {
          IBEX::UTILS::sql_exec ( 'INSERT INTO etl_emstate_audit (site,state) VALUES (?,?)', $site, $em );
        }
      }
    }

    # Get the status of the previous entry for this rule
    my $rul = IBEX::UTILS::sql_hash (
      'SELECT TOP 1 status,trxdate FROM rul WHERE site=? AND ruleid=? AND type=? ORDER BY trxdate DESC',
      $site, $id, 'D' );

    # If the status of the last entry was an active/error status, inactivate it before creating the new entry
    if ( $rul->{'status'} ne $result ) {
      $self->notify_false( $arule, $stats, 'I' ) if $rul->{'status'} && $rul->{'status'} ne 'I';
    }

    # tracking board message - messages cycle when there are more messages than allowed to display
    if ( $msg ) {
      # Gather the previous messages
      my $do_message = 1;
      my $cols = join( ',', 'opts', map { RULE_MESSAGE . $_ . ', ' . RULE_MESSAGE_ID . $_ } ( 1 .. MAX_TRACKING ) );
      my $org = IBEX::UTILS::sql_hash ( 'SELECT ' . $cols . ' FROM org WHERE site=?', $site);
      for ( 1 .. MAX_TRACKING ) {
        if ( $org->{RULE_MESSAGE_ID.$_} eq $id ) {
          $do_message = 0;
          last;
        }
      }
      if ( $do_message ) {
        # The new id/message become item #1
        my @info  = ( $id, $msg );
        # add the remaining id/message pairs to the list - drop the last message if the list was full
        for ( 1 .. MAX_TRACKING ) {
          next unless $org->{RULE_MESSAGE_ID.$_};
          push @info, $org->{RULE_MESSAGE_ID.$_}, $org->{RULE_MESSAGE.$_};
          last if @info == ( MAX_TRACKING * 2 );
        }
        while ( @info < ( MAX_TRACKING * 2 ) ) {
          # add empty id/message pairs to match the max number of messages.
          push @info, '', '';
        }
        $cols = join( ',', map { RULE_MESSAGE_ID . $_ . '=?,' . RULE_MESSAGE . $_ . '=?' } ( 1 .. MAX_TRACKING ) );
        IBEX::UTILS::sql_exec ( 'UPDATE org SET ' . $cols . ' WHERE site=?', @info, $site );
      }
    }

    # Do not enter the rule or send email/pulsemail if the status has not changed
    return 1 if $rul->{'status'} eq $result;    

    # store the fact that the rule fired
    IBEX::UTILS::sql_exec (
        'INSERT INTO rul (ibex,site,ruleid,rulename,trxdate,attview,rnview,exitflag,type,status) VALUES (?,?,?,?,?,?,?,?,?,?)',
        $ibex, $site, $id, $name, $trxdate, 0, 0, '', 'D', $result );

    # pulsemail/email designated users
    my @pulsemail_users = $arule->get_meta_data('pulsemail_users');
    my @smtp_mail_users = split ( ';', $arule->get_meta_data('email') );
    $self->send_user_mail (
      # the site for the rules
      $site,
      # recipients
      \@pulsemail_users, \@smtp_mail_users,
      # the subject line
      ['Insight Notification: ' . $name, ($arule->{'email_subject'} || $arule->get_meta_data('email_subject'))],
      # the smtp email header line
      ( $arule->{'email_msg_hdr'} || $arule->get_meta_data('email_msg_hdr') ),
      # the body of the mail
      "The rule '$name' has triggered on site $self->{'site_names'}->{$site}.\n" .
      "This rule is set to notify you about this event. The details about this rule are listed below:\n" .
      $mail_msg
    );

    1;
  }

  sub notify_false {
    my ( $self, $arule, $stats, $result ) = @_;

    # Get the status of the previous entry for this rule
    my $id = $arule->{'id'};
    my $site = $stats->{'site'};
    my $rul = IBEX::UTILS::sql_hash (
      'SELECT status,trxdate FROM rul WHERE site=? AND ruleid=? AND type=? ORDER BY trxdate DESC',
      $site, $id, 'D' );
      
    # Don't process an inactivation if there are no previous entries or the last entry was an inactivation
    return unless $rul->{'status'} && $rul->{'status'} ne 'I';

    IBEX::UTILS::check_timezone_change($self->{'log'});
    my $inact_date = IBEX::Time::timestamp_no_seconds(  $timezone_package ? IBEX::Time::site_time($site) : time() );
    
    # Inactivate the rule
    IBEX::UTILS::sql_exec (
      'UPDATE rul SET status=?,inact_date=?,inact_by_id=? WHERE site=? AND ruleid=? AND trxdate=?',
      'I', $inact_date, $rul->{'status'}, $site, $id, $rul->{'trxdate'} );

    # log and pulsemail/email designated users with a message that the conditions for the firing of the rule have cleared.
    my $name = $arule->{'name'};
    my @pulsemail_users = $arule->get_meta_data('pulsemail_users');
    my @smtp_mail_users = split ( ';', $arule->get_meta_data('email') );

    my $msg =  
      $rul->{'status'} eq 'E' ? 'Syntax Error' :
      $rul->{'status'} eq 'C' ? 'Context Error' :
                                'The condition';
    $msg .= " for rule '$name' on site $self->{'site_names'}->{$site} is cleared.";
    $self->{'log'}->print ( $msg );      
    $self->send_user_mail (
      # the site for the rules
      $site,
      # recipients
      \@pulsemail_users, \@smtp_mail_users,
      # the subject line
      ['Insight Notification: ' . $name . ' (CLEARED)', ($arule->{'email_subject'} || $arule->get_meta_data('email_subject'))],
      # the smtp email header line
      ( $arule->{'email_msg_hdr'} || $arule->get_meta_data('email_msg_hdr') ),
      # the body of the mail
      $msg, "\n"
    );

    # Remove the message from display on the tracking board if it exists there
    my $ids = join ', ', map{ RULE_MESSAGE_ID . $_ } ( 1 .. MAX_TRACKING );
    my $org = IBEX::UTILS::sql_hash ( 'SELECT ' . $ids . ' FROM org WHERE site=?', $site );
    for ( 1 .. MAX_TRACKING ) {
      if ( $org->{RULE_MESSAGE_ID.$_} eq $id ) {
        IBEX::UTILS::sql_exec (
          'UPDATE org SET ' . RULE_MESSAGE_ID . $_ . '=?, ' . RULE_MESSAGE . $_ . '=? WHERE site=?',
          '', '', $site );
        last;
      }
    }
  }

1;