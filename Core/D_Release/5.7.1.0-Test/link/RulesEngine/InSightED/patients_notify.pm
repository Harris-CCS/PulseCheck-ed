use strict;

package IBEX::PATIENT_NOTIFY::HANDLER;
  our @ISA = ('IBEX::MAIL');

  BEGIN {
    my $local_root = IBEX::UTILS::get_local_root();
    push @INC, $local_root . 'root\\';
    use IBEX::Time;
  }
  
  use IBEX::Time;
  my $timezone_package;
  {
    # site time processing only occurs when the new methods in the package exists
    my $tmpobj = bless( [], 'IBEX::Time' );
    $timezone_package = $tmpobj->can( 'site_time' ) ? 1 : 0;
  }
  
  use IBEX::EMR;
  use IBEX::EMR::Line;
  use IBEX::EMR::Line::DataSegment;
  use IBEX::PatientIndicators;

  require 'InsightED/utils.pm';
  require 'InsightED/mail.pm';  

  #
  # Method:
  #   notify
  #
  # Note:
  #   This routine processes rules that fire or have a syntax or context error
  #
  # Inputs:
  #   rule object
  #   statistics object
  #   status
  #
  # Returns:
  #   none
  #
  sub notify {
    my ( $self, $arule, $patient_object, $result ) = @_;
    
    my $ibex     = $patient_object->{'ibex'};
    my $patient  = $patient_object->{$ibex};
   
    $self->{'log'}->debug ( "notify operation entered" );

    IBEX::UTILS::check_timezone_change($self->{'log'});
    my %rul_info = (
      'ruleid'     => $arule->get_id(),
      'rulename'    => $arule->{'name'},                                         
      'exitflag'    => $arule->{'flags'}->{'flag_at_remove'} ? 'Y' : 'N',
      'rxflag'      => $arule->{'flags'}->{'flag_on_rx'}     ? 'Y' : 'N',
      'medflag'     => $arule->{'flags'}->{'flag_on_medsvc'} ? 'Y' : 'N',
      'ibex'        => $patient_object->{'ibex'},
      'site'        => $patient->{'site'},
      'trxdate'     => IBEX::Time::timestamp_no_seconds( $timezone_package ? IBEX::Time::site_time($patient->{'site'}) : time() ),
      'attview'     => 0,
      'rnview'      => 0,
      'type'        => 'P',
      'status'      => $result,
      'inact_by_id' => '',
      'inact_date'  => '',
      'haslinkedgroup' => $arule->get_meta_data('group_num') ? 'Y' : 'N',
    );
    
    # Each time the rule triggers, even if no other notification actions occur, the rules that were
    # selected to be cleared are cleared again. This will attempt to keep the selected rule inactive
    # as long as the conditions that triggered this rule are still in effect.
    my @negate_id_list = grep { $_ } $arule->get_meta_data('negate');
    if ( $result eq 'A' && @negate_id_list ) {
      my $ids = join ',', (('?') x @negate_id_list);
      IBEX::UTILS::sql_exec (
        'UPDATE rul SET status=?,inact_by_id=?,inact_date=? WHERE ibex=? AND site=? AND status=? AND type=? AND ruleid IN ('.$ids.')',
        'I', $rul_info{'ruleid'}, $rul_info{'trxdate'}, $rul_info{'ibex'}, $rul_info{'site'}, 'A', 'P', @negate_id_list );
    }

    # Determine if notification operations must be done or how to set the firing status
    my $rul = IBEX::UTILS::sql_hash (
      'SELECT TOP 1 status,trxdate FROM rul WHERE ibex=? AND site=? AND status<>? AND ruleid=? AND type=? ORDER BY trxdate DESC',
      $rul_info{'ibex'}, $rul_info{'site'}, 'I', $rul_info{'ruleid'}, 'P' );
    
    # Once a rule is recorded as having fired, nothing is done to change that status except a clearing
    # of the status by a separate rule.
    if ( $rul->{'status'} eq 'A' ) {
      $self->{'log'}->debug ( "notify operation - rule trigger is already active" );
      return ( 0 );
    }
    # if the current error result type (Syntax/Context) hasn't changed, we are done.
    return 0 if $rul->{'status'} eq $result;
    
    # Inactivate the previously recorded state when one exists and is not already inactive
    if ( $rul->{'status'} ne 'I' ) {
      # inactivate the entry with the syntax/context error
      IBEX::UTILS::sql_exec (
        'UPDATE rul SET status=?,inact_by_id=?,inact_date=? WHERE ibex=? AND site=? AND ruleid=? AND trxdate=? AND type=?',
        'I', $rul_info{'ruleid'}, $rul_info{'trxdate'}, $rul_info{'ibex'}, $rul_info{'site'}, $rul_info{'ruleid'}, $rul_info{'trxdate'}, 'P' );
    }
    
    my $mail_msg;
    if ( $result eq 'E' || $result eq 'C' ) {
      $mail_msg = ( $result eq 'E' ? 'Syntax' : 'Context' ) . " Error processing rule '$rul_info{'rulename'}'";
    } else { #  $result eq 'A'
      $mail_msg = $arule->{'long_description'};
    }
   
    # Create the new entry of the rule
    $self->{'log'}->debug ( "notify operation - rule triggered" );
        
    my $pat = IBEX::UTILS::sql_hash (
      'SELECT ord44 FROM pat WHERE ibex=? AND site=?', $rul_info{'ibex'}, $rul_info{'site'} );
    my $oldflags = $pat->{'ord44'};

    # build the fields and values associated with PulseCheck 5.1 and higher
    unless ( $self->{'mversion'} && $self->{'include_patname_mrn'} ) {
      require IBEX::OrgOptions;
      my $org = IBEX::UTILS::sql_hash ( 'SELECT mversion,substring(opts,'.(IBEX::OrgOptions::INSIGHT_EXT_EMAIL()+1).',1) as include_patname_mrn FROM org WHERE site=1' );
      $self->{'mversion'} = $org->{'mversion'};
      $self->{'include_patname_mrn'} = $org->{'include_patname_mrn'};
    }
    my $carebeacon_ord44;
    if ( $self->{'mversion'} ge '0501' ) {
      my $carebeacon = ( 
          $arule->get_flag('tsg_flag_on_tracking') && 
          ( $arule->get_flag('rn_flag_on_tracking') || $arule->get_flag('flag_on_tracking') )
        ) ? 'Y' : '';
      $rul_info{'risk_rule'} = $carebeacon;
      $carebeacon_ord44 = 
        ( ( $arule->get_flag('tsg_flag_on_tracking') && $arule->get_flag('flag_on_tracking') )
            ? 'Y' : ( substr($oldflags,2,1) || 'N' ) ) .
        ( ( $arule->get_flag('tsg_flag_on_tracking') && $arule->get_flag('rn_flag_on_tracking') )
            ? 'Y' : ( substr($oldflags,3,1) || 'N' ) );
    }
    
    # process the database info appropriately configured based on the version
    IBEX::UTILS::sql_exec (
      'INSERT INTO rul (' . join(',', keys %rul_info) . ') VALUES (' . join(',', map { '?' } keys %rul_info) . ')',
      values %rul_info );
    if ( $patient->{'is_tracking'} ) {
      my $flags =
        ( $arule->get_flag('flag_on_tracking') ? 'Y' : ( substr($oldflags,0,1) || 'N' ) ) .
        ( $arule->get_flag('rn_flag_on_tracking') ? 'Y' : ( substr($oldflags,1,1) || 'N' ) ) .
        $carebeacon_ord44;
      IBEX::UTILS::sql_exec (
        'UPDATE pat SET ord44=? WHERE ibex=? AND site=?', $flags, $rul_info{'ibex'}, $rul_info{'site'} );
    }
    
    if ($arule->get_meta_data('indicator') && $arule->get_meta_data('indicator_option')=~/\S/ ) {
      my @ind = split /-/, $arule->get_meta_data('indicator');
      my $ret = IBEX::PatientIndicators::set_customindicators(
        {'ibex'=>$ibex,'site'=>$patient->{'site'},'user'=>-2 }, 
        {'ibex'=>$ibex,'cs_site'=>$ind[0],'type'=>{$ind[1] => $arule->get_meta_data('indicator_option')}}
      );
      
      my $ci_obj = IBEX::CustomIndicators->new(IBEX::DB->allocate(), $ind[0]);
      my $ci = $ci_obj->get_ci_by_code($ind[1]);
      my $template = $ci_obj->get_code_data($ind[1], $arule->get_meta_data('indicator_option'), $ind[0]);
      my $chart_entry = $ci->{'description'} . ': ' . $template->{'description'} . ' by Insight ED Rule Name: ' . $arule->{'name'};
      my $EMR = IBEX::EMR->new($patient->{'site'}, $ibex);
      $EMR->write_lines(IBEX::EMR::Line->new({
            'sys_time' => IBEX::Time::timestamp(),
            'user'     => -2,  #InsightED user
            'nct'      => IBEX::EMR::NCT_PATIENT_DATA_CHANGE(),
            'section'  => IBEX::EMR::SECT_ADMIN(),
            'part'     => 'PATIENT DATA CHANGE',
            'data'     => IBEX::EMR::Line::DataSegment->new({
                            'type'  => IBEX::EMR::Line::DataSegment::TYPE_DROPDOWN(),
                            'value' => $chart_entry,
                          }),
      }));
    }
     
    my $pret_smtp = my $pret_pulsemail = 'The rule "' . $arule->{'name'} . '" has triggered on a patient';
    if ( $self->{'include_patname_mrn'} eq 'Y' ) {
      $pret_smtp = 'The rule "' . $arule->{'name'} . '" has triggered on patient "' . $patient->{'name'} . '"';
      if ( $patient->{'medrec'} =~ /\S/ ) {
        $pret_smtp .= ' with medical record number "' . $patient->{'medrec'} . '"';
      }
    } elsif ( $self->{'include_patname_mrn'} eq 'P' ) {
      $pret_smtp = 'The rule "' . $arule->{'name'} . '" has triggered on patient "' . $patient->{'name'} . '"';
    } elsif ( $self->{'include_patname_mrn'} eq 'M' && $patient->{'medrec'} =~ /\S/ ) {
      $pret_smtp = 'The rule "' . $arule->{'name'} . '" has triggered on medical record number "' . $patient->{'medrec'} . '"';
    }

    # get the server name
    my $mail_root = IBEX::UTILS::sql_hash ('SELECT @@servername as servername');
    my $server_name = $mail_root->{'servername'};
    if ($server_name !~ /\S/) { # if no server name (shouldn't happen but just in case), get server name from UNC path in mailroot
      $self->{'mailroot'}->{$rul_info{'site'}} =~ /^\s*[\/\\]+([^\/\\]+)[\/\\]+/;
      $server_name = $1;
    }

    my $bed_text = '';
    if ( $patient->{'is_tracking'} ) {
      my ($bed, $ward, $dept) = @{$patient}{'bed', 'ward', 'dept'};
      my ($ward_name, $dept_name);
      if ($ward) {
        require IBEX::Ward;
        $ward_name = IBEX::Ward::get_ward('site' => $patient->{'site'},
                                          'ward' => $ward,
                                          'dept' => $dept,
                                         )->{"$dept|$ward"}{'name'};
      }

      if ($dept) {
        require IBEX::Department;
        $dept_name = 'the ' . IBEX::Department::get_dept('site' => $patient->{'site'},
                                                         'dept' => $dept,
                                                        )->{$dept}{'name'};
      } else {
        $dept_name = 'an unspecified'; # this should never happen
      }

      $bed_text = "The patient is in $dept_name department";
      $bed_text .= ", ward $ward_name" if defined $ward_name;
      $bed_text .= ", bed $bed"        if defined $bed && $bed =~ /\S/; # 'bed' field is used as both name and code
      $bed_text .= '.';
    } else {
      $pret_pulsemail .= ' who was removed from the Tracking Board';
      $pret_smtp .= ' who was removed from the Tracking Board';
    }

    my $protocol = $ENV{'HTTPS'} ? 'https://' : 'http://'; #may want to revisit this
    my $pulse_link = '&nbsp;&nbsp;&nbsp;<a href="' . $protocol . $server_name . '/ibex70.mpex?f=d&w=r&p='
                  . $rul_info{'ibex'} . '">' . $arule->{'name'} . ' : ' . IBEX::Time::date2str($rul_info{'trxdate'}) . '</a>';

    my $postt = "This rule is set to notify you about this event. The details about this rule are listed below:";
    my $body_pulsemail = "\n" . $pret_pulsemail . ".\n\n" . $pulse_link . "\n\n" . ($bed_text ? $bed_text . "\n" : '') . $postt . "\n\n" . $mail_msg;
    my $body_smtp = "\n" . $pret_smtp . ".\n" . ($bed_text ? $bed_text . "\n" : '') . $postt . "\n\n" . $mail_msg;

    #
    # Process PulseMail and external email notifications
    #
    
    # gather the users checked to receive PulseMail if the rule fires
    my @pulsemail_users = $patient_object->get_all_notify ( grep{ $arule->get_flag($_) } (
        'notify_attending', 'notify_resident', 'notify_drextender',
        'notify_primarynurse', 'notify_extender', 'notify_other' ) );
    push @pulsemail_users, $arule->get_meta_data('pulsemail_users');
    
    # If the patient is no longer on the tracking board and the tracking board icons are set,
    # add the attending physician/nurse to PulseMail even if not checked to receive one
    unless ( $patient->{'is_tracking'} ) {
      if ( $arule->get_flag('flag_on_tracking') ) {
        unless ( grep { $patient->{'doctor'} == $_ } @pulsemail_users ) {
          push @pulsemail_users, $patient->{'doctor'};
        }
      }
      if ( $arule->get_flag('rn_flag_on_tracking') ) {
        unless ( grep { $patient->{'primarynurse'} == $_ } @pulsemail_users ) {
          push @pulsemail_users, $patient->{'primarynurse'};
        }
      }
    }
        
    # gather email addresses
    my @smtp_mail_users = split ( ';', $arule->get_meta_data('email') );
    push @smtp_mail_users, $self->_staff_pagers( $patient_object, $arule );
    
    $self->send_user_mail (
      # the site of the patient
      $rul_info{'site'},
      # recipients
      \@pulsemail_users, [],
      # the subject line
      ['Insight Notification: ' . $arule->{'name'}, ($arule->{'email_subject'} || $arule->get_meta_data('email_subject'))],
      # the smtp email header line
      ( $arule->{'email_msg_hdr'} || $arule->get_meta_data('email_msg_hdr') ),
      # the body of the mail
      $body_pulsemail
    );
    
    $self->send_user_mail (
      # the site of the patient
      $rul_info{'site'},
      # recipients
      [], \@smtp_mail_users,
      # the subject line
      ['Insight Notification: ' . $arule->{'name'}, ($arule->{'email_subject'} || $arule->get_meta_data('email_subject'))],
      # the smtp email header line
      ( $arule->{'email_msg_hdr'} || $arule->get_meta_data('email_msg_hdr') ),
      # the body of the mail
      $body_smtp
    );

    1;
  }
  
  #
  # Method:
  #   notify_false
  #
  # Note:
  #   This routine is only entered when there is no syntax or context error and the rule is not firing.
  #
  # Inputs:
  #   rule object
  #   patients statistics object
  #   result ( always 'I' )
  #
  # Note:
  #   When a rule hase the status of 'A' stored in the database, it retains the 'A' status
  #   The Syntax/Context error entries have the error status cleared and the status value
  #   is placed in the inact_by_id for reporting purposes.
  #
  # Returns:
  #   none
  #
  sub notify_false {
    my ( $self, $arule, $patient_object, $result ) = @_;    

    my $ibex     = $patient_object->{'ibex'};
    my $site     = $patient_object->{'site'};
    my $id       = $arule->get_id();
    my $rul = IBEX::UTILS::sql_hash (
      'SELECT TOP 1 status,trxdate FROM rul WHERE ibex=? AND site=? AND ruleid=? AND type=? ORDER BY trxdate DESC',
      $ibex, $site, $id, 'P' );
    if ( $rul->{'status'} eq 'E' || $rul->{'status'} eq 'C' ) {
      IBEX::UTILS::check_timezone_change($self->{'log'});
      my $trxdate  = IBEX::Time::timestamp_no_seconds( $timezone_package ? IBEX::Time::site_time($site) : time() );
      IBEX::UTILS::sql_exec (
        'UPDATE rul SET status=?,inact_by_id=?,inact_date=? WHERE ibex=? AND site=? AND ruleid=? AND trxdate=? AND type=?',
        'I', $id, $trxdate, $ibex, $site, $id, $rul->{'trxdate'}, 'P' );
    }
  }

  sub _staff_pagers {
    my $self = shift;
    my ( $patient_object, $arule ) = @_;
    my @out;
    foreach ( 'attending', 'resident', 'drextender', 'primarynurse', 'extender' ) {
      if ( $arule->{'flags'}->{"page_$_"} ) {
        my @att = $patient_object->get_all_notify ( "notify_$_" );
        my $drs = IBEX::UTILS::sql_hash ( 'SELECT apager FROM drs WHERE drs.num=?', $att[0] );
        push @out, $drs->{'apager'} if $drs->{'apager'};
      }
    }
    @out;
  }

1;
