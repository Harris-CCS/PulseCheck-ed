package mon_core;

use strict;
use lib41;
use corelib;
use TPED::DB;
use libcore01;
use Time::Local;
use Fcntl qw(:flock);
use base qw(PIE::CORELIBS);

use constant {
  MEDICAL_RECORD => 'MedRec',
  ACCOUNT_NUMBER => 'AcctNum',  
  BED_ID => 'BedID', 
  MONITOR_ID => 'MonitorID',
  # Bed types 
  BED => 'B',
  # Status 
  INACTIVE => 'I',
  # Error status 
  TRUE => 1,
  FALSE => 0,
};

# Maps identifier configuration option to
# incoming message key/field.  
use constant MAP_IDENTIFIER_KEYS => {
  ACCOUNT_NUMBER() => 'pid_acctnum',
  BED_ID()         => 'pv1_bed',
  MEDICAL_RECORD() => 'pid_medrec',
  MONITOR_ID()     => 'pv1_monitor',
};


##
## Method: new() 
## Purpose: Used to create the monitor_core class instance
##
## Parameters: 1 - class
##             2-  paths 
##
## Returns: object
##
sub new {
  my $class = shift;
  my $paths = shift;
  my $self  = {};
  bless( $self, $class );

  require $paths->{ 'local_root' } . "root\\" . 'lib02.ibx';
  require $paths->{ 'local_root' } . "root\\" . 'lib12.ibx';

  return $self;
}

##
## Method: _match_account_number
## Purpose: Find the patient which matches the account number sent in the HL7 message
##
## Parameters: 1 - object
##
## Returns: ibex number or undef if an error
##
sub _match_account_number {
  my $self = shift;
  my ( $ibex, $error ); 

  eval { $ibex = $self->{'db'}->exec_sql(
		"SELECT pat.ibex FROM dbo.pat WHERE pat.acctnum = '$self->{pid_acctnum}' ".
		"AND pat.site = $self->{msh_site}")->[0]->{ibex};
  };
  $error .= $@."\r\n" if ($@);
  unless ($ibex) {
    eval { $ibex = $self->{'db'}->exec_sql(
		"SELECT hst.ibex FROM dbo.hst WHERE hst.acctnum = '$self->{pid_acctnum}' ".
		"AND hst.site = $self->{msh_site}")->[0]->{ibex};
    };
  	$error .= $@."\r\n" if ($@);
  }
  unless ($ibex) {
    $self->{logger}->add_info($self->{message_id},'PE_99');
    $self->{trace}->{add}->('PIE_ERROR_NO_ACCTNUM_MATCH') if ($self->{trace}->{trace_on});
    $self->{'error'} = TRUE ; 
    print STDERR (caller(0))[3]." - $error" if $error;
    return;
  }  
  return $ibex;
} 

##
## Method: _match_bed_id
## Purpose: Find the patient which matches using the dept,ward, and bed information sent in the HL7 message
##
## Parameters: 1 - object
##
## Returns: ibex number or undef if an error
##
sub _match_bed_id {
  my $self = shift;
  my ( $ibex, $error ); 
  
  eval { $ibex = $self->{'db'}->exec_sql(
		"SELECT pat.ibex FROM dbo.pat WHERE pat.dept = '$self->{'pv1_dept'}' ".
		"AND pat.ward = '$self->{'pv1_ward'}' ".
		"AND pat.bed = '$self->{'pv1_bed'}' ".
		"AND pat.site = $self->{'msh_site'}")->[0]->{'ibex'};
  };
  $error .= $@."\r\n" if ($@);

  unless ($ibex) {
    $self->{logger}->add_info($self->{'message_id'},'PE_101');
    $self->{'trace'}->{'add'}->('PIE_ERROR_NO_BEDID_MATCH') if ($self->{'trace'}->{'trace_on'});
    $self->{'error'} = TRUE ; 
    print STDERR (caller(0))[3]." - $error" if $error;
    return;
  }  
  return $ibex;  
}

##
## Method: _match_medical_record
## Purpose: Find the patient which matches the medical record number sent in the HL7 message
##
## Parameters: 1 - object
##
## Returns: ibex number or undef if an error
##
sub _match_medical_record {
  my $self = shift;
  my ( $ibex, $error );
      
  eval { $ibex = $self->{'db'}->exec_sql(
		"SELECT pat.ibex FROM dbo.pat WHERE pat.medrec = '$self->{pid_medrec}' ".
		"AND pat.site = $self->{msh_site}")->[0]->{ibex};
  };
  $error .= $@."\r\n" if ($@);
  unless ($ibex) {
    eval { $ibex = $self->{'db'}->exec_sql(
		"SELECT hst.ibex FROM dbo.hst WHERE hst.medrec = '$self->{pid_medrec}' ".
		"AND hst.site = $self->{msh_site}")->[0]->{ibex};
    };
    $error .= $@."\r\n" if ($@);
  }
  unless ($ibex) {
    $self->{logger}->add_info($self->{message_id},'PE_100');
    $self->{trace}->{add}->('PIE_ERROR_NO_MEDREC_MATCH') if ($self->{trace}->{trace_on});
    $self->{'error'} = TRUE ; 
    print STDERR (caller(0))[3]." - $error" if $error;
    return;
  }  
  return $ibex;
}

##
## Method: _match_monitor_id
## Purpose: Find the patient which matches the monitor identifier sent in the HL7 message
##
## Parameters: 1 - object
##
## Returns: ibex number or undef if an error
##
sub _match_monitor_id {
  my $self = shift;
  my ( $ibex, $results );
  
  eval { $results = $self->{'db'}->exec_sql(
		"SELECT bed.monitor, bed.dept, bed.ward, bed.bed FROM dbo.bed WHERE bed.monitor = '$self->{'pv1_monitor'}' ".
		"AND bed.site = $self->{'msh_site'} ".
		"AND bed.status <> '".INACTIVE."'");
  };

  if ($@) {
    $self->{logger}->add_info($self->{'message_id'},'PE_111',"Monitor lookup failed: $self->{'pv1_monitor'}");
    $self->{'trace'}->{'add'}->('Monitor lookup failed') if ($self->{'trace'}->{'trace_on'});
    $self->{'error'} = TRUE ; 
    print STDERR (caller(0))[3]." - ".$@."\r\n";
    return;
  }
  
  if (scalar @{$results} == 0 ) {
    $self->{logger}->add_info($self->{'message_id'},'PE_111',"Unconfigured or inactive monitor ($self->{'pv1_monitor'}) for site: $self->{'msh_site'}");
    $self->{'trace'}->{'add'}->('Monitor not found') if ($self->{'trace'}->{'trace_on'});
    $self->{'error'} = TRUE ;    	
    return;
  } elsif (scalar @{$results} > 1) {
    $self->{logger}->add_info($self->{'message_id'},'PE_111',"Monitor attached to multiple beds or patients: $self->{'pv1_monitor'}");
    $self->{'trace'}->{'add'}->('Monitor is attached to multiple beds') if ($self->{'trace'}->{'trace_on'});
    $self->{'error'} = TRUE ;    	
    return;
  } 
    
  my $bed = $results->[0];
  eval { $results = $self->{'db'}->exec_sql(
		"SELECT pat.ibex, pat.lname, pat.fname FROM dbo.pat ".
		"WHERE pat.dept = '$bed->{'dept'}' AND pat.ward = '$bed->{'ward'}' ".
		"AND pat.bed = '$bed->{'bed'}' ".
		"AND pat.site = $self->{'msh_site'}");
  };

  if ($@) {
    $self->{logger}->add_info($self->{'message_id'},'PE_101', "Monitor: $self->{'pv1_monitor'}");
    $self->{'trace'}->{'add'}->('PIE_ERROR_NO_BEDID_MATCH') if ($self->{'trace'}->{'trace_on'});
    $self->{'error'} = TRUE ; 
    print STDERR (caller(0))[3]." - " .$@."\r\n";
    return;
  }    	

  if (scalar @{$results} == 0) {
    $self->{logger}->add_info($self->{'message_id'},'PE_111', "No patient assiged to bed: for monitor, $self->{'pv1_monitor'}");                 
    $self->{'error'} = TRUE ; 
    return;
  }
  elsif (scalar @{$results} == 1) {
  	$ibex = $results->[0]->{'ibex'};
    $self->{logger}->add_info($self->{'message_id'},'PM_60', 
       " $results->[0]->{'lname'}, $results->[0]->{'fname'} ($ibex) is using monitor: $self->{'pv1_monitor'}");                 
  }
  else {
    $self->{logger}->add_info($self->{'message_id'},'PE_111', "Bed for monitor, $self->{'pv1_monitor'}, is being shared"); 
    $self->{'error'} = TRUE ;     
    return;          
  }

  return $ibex;
}

##
## Method: crand
## Purpose: Build a random unique character string to identify the vital sign entry
##
## Parameters: 1 - object
##             2- number of characters
## Returns: random unique character string
##
sub crand {
	my $self = shift;
  my ($numchar) = shift;
  $numchar = $numchar || 6;
  my ($i);
  my ($tmpNum);
  my ($tmpChar);
  my ($buildChar);
  for ($i = 0 ; $i <= ($numchar / 2) - 1 ; $i++) {
    $tmpNum    = int(rand(255));
    $tmpChar   = chr($tmpNum);
    $buildChar = $buildChar . $tmpChar;
  }
  $buildChar = unpack('H*', $buildChar);
  $buildChar;
}

## Method: process_message
## Purpose: Process and store the vital sign information received in the HL7 message
##
## Parameters: 1 - object
##             2 - heap
## Returns: 
## 
sub process_message {
	my $self        = shift;
	my $heap        = shift;

	$self->{__PACKAGE__} = __PACKAGE__;

	## SET GLOBALS FOR OBJECT USED IN MODULE AND LIBCORE ##

	$self->{'db'}         = (defined $heap->{'dbh'} ? $heap->{'dbh'} : TPED::DB->new());
	$self->{'root'}       = $heap->{'paths'}->{'root'};
	$self->{'trace'}      = $heap->{'msgtrace'};
	$self->{'fields'}     = $heap->{'message'}->{'mapped'};
	$self->{'logger'}     = $heap->{'logger'};
	$self->{'options'}    = $heap->{'options'};
	$self->{'msh_site'}   = $heap->{'msh_site'};
	$self->{'message_id'} = $heap->{'message id'};
	$self->{'site_match'} = 'N';
	$self->{'systime'}    = corelib::timestamp_no_secs();
	$self->{'error'}		= 0;
	## LOCAL GLOBALS ##

	$self->{'lns'}         = [split( /\x0D\s*/, $heap->{'message'}->{'raw'} )];
	$self->{'delim'}       = $heap->{'message'}->{'delimiters'}->{'field'};
	$self->{'subdelim'}    = $heap->{'message'}->{'delimiters'}->{'component'};
	$self->{'pv1_bed'}     = $self->{fields}->{'monitor'}->{'bed'};
	$self->{'pv1_ward'}    = $self->{fields}->{'monitor'}->{'ward'};	
	$self->{'pv1_dept'}    = $self->{fields}->{'monitor'}->{'dept'};
	$self->{'pv1_monitor'} = $self->{fields}->{'monitor'}->{'monitor'};	
	$self->{'pid_medrec'}  = $self->{fields}->{'monitor'}->{'medrec'};
	$self->{'pid_acctnum'} = $self->{fields}->{'monitor'}->{'account'};

	$self->{vitals}      = {};

	my %other_data = (
		'patient_fname'   => $self->{fields}->{'monitor'}->{'firstname'},
		'patient_lname'   => $self->{fields}->{'monitor'}->{'lastname'},
		'patient_medrec'  => $self->{fields}->{'monitor'}->{'medrec'},
		'patient_acctnum' => $self->{fields}->{'monitor'}->{'account'},
		'message_type'    => $self->{fields}->{'message'}->{'type'},
		'message_event'   => $self->{fields}->{'message'}->{'event'},
	);

	$self->{logger}->update_hl7($self->{message_id}, $heap->{'path'}, \%other_data );
	$self->{trace}->{dump_opts_fields}->() if ($self->{trace}->{trace_on});
	$self->process_options();

  if ( $self->{site_match} eq 'N' ) {
    $self->{logger}->add_info($self->{message_id},'PE_31',
      $self->{fields}->{'monitor'}->{'facility'} );
    $self->{logger}->add_info($self->{message_id},'PE_20',
      $self->{siteconf}->{'name'} );
	  if ($self->{trace}->{trace_on} ) {
     	$self->{trace}->{add}->('PIE_ERROR_INVALID_SITE',
        'PIE_ERROR_DEFAULT_SITE: '.$self->{siteconf}->{'name'}
      );
    }
  }

	$self->{trace}->{add}->('VAR $self->{pid_acctnum}: '.$self->{pid_acctnum},
				'VAR $self->{pid_medrec}: '.$self->{pid_medrec}
	) if ($self->{trace}->{trace_on});

  #####################################

  # get current select vendor
  my $vendor = $self->{options}->{'vendor'}->{'val'};

  foreach my $vital ( @{ $self->{fields}->{'vitals'} } ) {
    my @bpcodes    = split(/:/, $self->{options}->{'vendor'}->{'drilldown'}->{$vendor}->{'BP'}->{'val'});
    my @bpscodes   = split(/:/, $self->{options}->{'vendor'}->{'drilldown'}->{$vendor}->{'BPS'}->{'val'});
    my @bpdcodes   = split(/:/, $self->{options}->{'vendor'}->{'drilldown'}->{$vendor}->{'BPD'}->{'val'});
    my @hrcodes    = split(/:/, $self->{options}->{'vendor'}->{'drilldown'}->{$vendor}->{'Pulse'}->{'val'});
    my @rrcodes    = split(/:/, $self->{options}->{'vendor'}->{'drilldown'}->{$vendor}->{'RR'}->{'val'});
    my @tempcodes  = split(/:/, $self->{options}->{'vendor'}->{'drilldown'}->{$vendor}->{'Temp'}->{'val'});
    my @o2satcodes = split(/:/, $self->{options}->{'vendor'}->{'drilldown'}->{$vendor}->{'O2Sat'}->{'val'});
    my @etco2codes = split(/:/, $self->{options}->{'vendor'}->{'drilldown'}->{$vendor}->{'EtCO2'}->{'val'});
    my @mapcodes   = split(/:/, $self->{options}->{'vendor'}->{'drilldown'}->{$vendor}->{'MAP'}->{'val'});

  
    # if the BP is sent in one segment, but in two field 
    if ($self->{options}->{'vendor'}{'drilldown'}{$vendor}{'OBX4'}{'val'} eq 'Y') {  
      foreach my $bp (@bpcodes) {
        if ($vital->{'code'} eq $bp) {
          foreach my $bps (@bpscodes) {
            if ($vital->{'bpcode'} eq $bps) {
              $self->{vitals}->{'BPS'} = $vital->{'value'};
            }
          }
          foreach my $bpd (@bpdcodes) {
            if ($vital->{'bpcode'} eq $bpd) {
              $self->{vitals}->{'BPD'} = $vital->{'value'};
            }
          }
        }
      }
    } else {
    	# if the BP is sent in the same field -- ex: Care Fusion
      foreach my $bp (@bpcodes) {    	
      	if ($vital->{'code'} eq $bp && $vital->{'value'} =~ /\//)  {
      		my ($BPS,$BPD) = split('/',$vital->{'value'});
      		$self->{vitals}->{'BPS'} = $BPS;
      		$self->{vitals}->{'BPD'} = $BPD;      		
      	} 
      }
    	  
  		# if the BP is sent in separate segments
      foreach my $bps (@bpscodes) {
        if ($vital->{'code'} eq $bps) {
          $self->{vitals}->{'BPS'} = $vital->{'value'};
        }
      }
      foreach my $bpd (@bpdcodes) {
        if ($vital->{'code'} eq $bpd) {
          $self->{vitals}->{'BPD'} = $vital->{'value'};
        }
      }
    }
    foreach my $hr (@hrcodes) {
      if ($vital->{'code'} eq $hr) {
        $self->{vitals}->{'Pulse'} = $vital->{'value'};
      }
    }
    foreach my $rr (@rrcodes) {
      if ($vital->{'code'} eq $rr) {
        $self->{vitals}->{'RR'} = $vital->{'value'};
      }
    }
    foreach my $temp (@tempcodes) {
      if ($vital->{'code'} eq $temp) {
        $self->{vitals}->{'Temp'} = $vital->{'value'};
      }
    }

    foreach my $o2sat (@o2satcodes) {
      if ($vital->{'code'} eq $o2sat) {
        $self->{vitals}->{'O2Sat'} = $vital->{'value'};
      }
    }

    foreach my $etc02 (@etco2codes) {
      if ( $vital->{'code'} eq $etc02 ) {
        $self->{vitals}->{'EtCO2'} = $vital->{'value'};
      }
    }

    foreach my $map (@mapcodes) {
      if ( $vital->{'code'} eq $map ) {
        $self->{vitals}->{'MAP'} = $vital->{'value'};
      }
    }
  }

  ###################################
  ## Write message to Monitor File ##
  ###################################
  ## time =  monitor.time (OBR 7) else the current timestamp for posting the data.
  ###################################
  my $time = $self->{fields}->{'monitor'}->{'time'};
  if (length($time) > 11 && $time !~ /\D/) {
    eval { $time = timelocal(0, substr($time, 10, 2), substr($time, 8, 2), substr($time, 6, 2), substr($time, 4, 2) - 1, substr($time, 0, 4) - 1900); };
  }else {
    $time = 0;
  }
  if (!$time || $@) { $time = time(); }  

  my $line = join('|', $self->crand(), $time, $self->{vitals}->{'BPS'}, $self->{vitals}->{'BPD'}, $self->{vitals}->{'Pulse'}, $self->{vitals}->{'RR'}, $self->{vitals}->{'Temp'}, '', $self->{vitals}->{'O2Sat'},$self->{vitals}->{'MAP'},$self->{vitals}->{'EtCO2'});
  my $monerr = $self->print_vitals( $line );  
  if($self->{error} == 0){	
  	$self->{logger}->add_info($self->{message_id},'PM_26','Monitor record from '.$self->{options}->{'vendor'}{'val'});
  }
  $self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});
  	
}

##
## Method: print_vitals
## Purpose: Print the vital sign information to the MON directory and the TMP directory if needed
##
## Parameters: 1 - object
##             2 - vital sign information
##
## Returns: 
##
sub print_vitals {
  my $self = shift;
  my $line = shift;
  
  $self->{trace}->{add}->("ARG LNS: $self->{lns}","ARG SITECONF: $self->{siteconf}") if ($self->{trace}->{trace_on});
  my $ibex   = '';
  my @lines  = ();
  my $error  = '';
  my $vendor = $self->{options}->{'vendor'}->{'val'};
  my $match_val = $self->{options}->{'vendor'}->{'drilldown'}->{$vendor}->{'match'}->{'val'};

  # Verify the identifier is populated
  if (! $self->is_identifier_populated( $match_val )) {
    $self->{logger}->add_info($self->{message_id},'PE_111',sprintf ('Cannot process message. Missing identifer (%s)', $match_val));
    $self->{error} = 1;
    return;
  }
  
  # Verify the message contains vital sign data 
  if (! $self->has_vitals($line)) {
    $self->{logger}->add_info($self->{message_id},'PM_60','Cannot process message. Message does not contain any vital signs data.');
    $self->{error} = 1;
    return;
  }
  
  if ($match_val eq ACCOUNT_NUMBER) {
  	if (! defined ( $ibex = $self->_match_account_number() ) ) {
      return; 
    } 
  } 
  elsif ($match_val eq MEDICAL_RECORD) {
  	if (! defined ( $ibex = $self->_match_medical_record() ) ) {
      return; 
    } 
  } 
  elsif ($match_val eq BED_ID) {
  	if (! defined ( $ibex = $self->_match_bed_id() ) ) {
      return; 
    } 
  } 
  elsif ($match_val eq MONITOR_ID ) {
  	if (! defined ($ibex = $self->_match_monitor_id) ){
      return; 
    } 	
  } 
  else {
    $self->{logger}->add_info($self->{'message_id'},'PE_111',"Invalid match value: $match_val");
    $self->{'trace'}->{'add'}->("Invalid match value: $match_val") if ($self->{'trace'}->{'trace_on'});
    $self->{'error'} = TRUE ; 
    return;	
  }
  
  ###########################################################  
  ## when 'Blood Pressure triggers posting' (drive)  equal Y
  ##   and  BP is blank  
  ##     -or- 
  ##  time > 0 
  ##     store last known values
  ############################################################  
  my $tmpfile = $self->{root} . 'link' . $IBEX::DIR . 'mon' . $IBEX::DIR . $ibex . '.tmp';  
  my @linevals = split(/\|/, $line);

 	###########################
  ## linevals[2] = BPS value 
  ##########################
  if ( ($self->{options}->{'drive'}{'val'} eq 'Y' and $linevals[2] eq '') or 
        ($self->{options}->{'last'}{'val'} eq 'Y' ) ) { 
    if ( -e $tmpfile) {
     	###########################################
     	## open for read, unlink the file when done 
     	###########################################
       unless(open( TMP, "< $tmpfile" ) ){
     	  $self->{logger}->add_info($self->{message_id},'PE_13', $tmpfile, ' 1');
     	  $self->{error} = 1;
          print STDERR (caller(0))[3]." - $error" if $error;
     	  return;
      }	
     	#########################################################
     	## if posting 'Only last known values post' (last)
      ##   save the undefined values with the last known values 
      ## else 
      ##   save the only the current values sent 
     	#########################################################  
      if ($self->{options}->{'last'}{'val'} eq 'Y' and my $last = <TMP>) {
        chomp($last);
        my @tmpvals = split(/\|/, $last);
        for (my $i = 2; $i < 9; $i++) {
          if ($tmpvals[$i] and not $linevals[$i]) {
            $tmpvals[$i] =~ s/-//g;
            $linevals[$i] = "-$tmpvals[$i]-";
          }
        }
        $line = join('|', @linevals);
        close(TMP);
        unlink($tmpfile);
      }
    }
    #############################################
    ## open for write, save only the most current 
    #############################################  
    unless(open( TMP, "> $tmpfile" ) ){
      $self->{logger}->add_info($self->{message_id},'PE_13', $tmpfile, ' 2' );
      $self->{error} = 1;
      print STDERR (caller(0))[3]." - $error" if $error;
      return;
    }	  
    print (TMP "$line\n");
    close(TMP);
  }
 
  ###########################################################  
  ## when 'Blood Pressure triggers posting' (drive)  equal Y
  ##   if BP is blank post return 
  ##   else  
  ##      if vitals are not digits  return 
  ##      else continue processing
  ############################################################     
  if ($self->{options}->{'drive'}{'val'} eq 'Y') {
  	if ($linevals[2] eq '') {
  	  $self->{logger}->add_info($self->{message_id},'PM_2','BP is blank, saving other stats');
      $self->{trace}->{add}->('PIE_MESSAGE_NO_BP_SENT') if ($self->{trace}->{trace_on});      
      print STDERR (caller(0))[3]." - $error" if $error;
      return;
    } else {
    ##########################################
   	## when a BP is sent verify that is digits
   	##########################################    	
   	  if ($linevals[2] !~ /^\d+/ || $linevals[3] !~ /^\d+/ ) {
   	    $self->{logger}->add_info($self->{message_id},'PE_36','BP values are not digits');
   	    if ($self->{trace}->{trace_on}) {
          $self->{trace}->{add}->('PIE_MESSAGE_BP_STAT_NOT_DIGITS',
          'BPS: '.$linevals[3], '  BPD: '. $linevals[4]);
          print STDERR (caller(0))[3]." - $error" if $error;
          return;
        }
   	  }
    }
  }
 
  my $MONFILE = $self->{root} . 'link' . $IBEX::DIR . 'mon' . $IBEX::DIR . $ibex;
  
  ###################################
  ## when the mon file already exists
  ###################################  
  if (-e $MONFILE && -s $MONFILE > 0) {
  	unless(open( MON, $MONFILE ) ){
  		$self->{logger}->add_info($self->{message_id},'PE_11', $MONFILE, ' 1' );
  		$self->{error} = 1;
                print STDERR (caller(0))[3]." - $error" if $error;
  		return;
  	}

    ###################################
    ## get the last posting 
    ## - will be first line in mon file
    ###################################
    my $lastpost = <MON>;
    chomp($lastpost);    
    my $lasttime;
    my @lastvals = split /\|/, $lastpost;
    $lasttime = $lastvals[1];
      
    #################################################
    ## Minutes between posting (time) 
    ##   Compares current time to last posted time
    ##   if < limit do not post the new information
    #################################################  
    if ($self->{options}->{'time'}{'val'} > 0 and $lasttime) {
    	my $limit = $self->{options}->{'time'}{'val'} * 60;
    	my $diff = time() - $lasttime;
    	#if ((time() - $lasttime) < $self->{options}->{'time'}{'val'}) {}
    	if ($diff < $limit) {    	
    		close(MON);
    		$self->{logger}->add_info($self->{message_id},'PE_36','redundant data, skipping' );
    		if ($self->{trace}->{trace_on}) {
    			$self->{trace}->{add}->('PIE_MESSAGE_TIME_POSTING_OPTION',
    			'current time: '.time(), '  lastposted: '. $lasttime, '  diff: '. $diff );  
    		}
                print STDERR (caller(0))[3]." - $error" if $error;
    		return;
    	}
    }

    ##################################################
    ## if posting 'Only last known values post' (last)
    ###################################################    
    if ($self->{options}->{'last'}{'val'} eq 'Y' ) {
    	
    	##################################################
      ## if a temp file exist and posting on BP 
      ###################################################   
    	if ( ($self->{options}->{'drive'}{'val'} eq 'Y') and (-e $tmpfile)) {  
    		my @tmpvals;
    		
    		####################################################
    		## get current tmp values, unlink the file when done 
    		## BP values will be present
    		####################################################   
    		open(TMP, $tmpfile);
    		my $tmpline = (<TMP>);
        chomp($tmpline); 
    		@tmpvals = split /\|/, $tmpline;
    		close(TMP);
    		unlink($tmpfile);
    		####################################################
    		## start at 4 -- do not overwrite the new BP values
    		####################################################    		
      	for (my $i = 4; $i < 9; $i++) {	
      		if ($tmpvals[$i] and not $linevals[$i]) {
      			$tmpvals[$i] =~ s/-//g;
      			$linevals[$i] = "-$tmpvals[$i]-";
      		}
      	}
      } else {
      	###################################################
      	# get any values from last posting that are blank
      	###################################################      	
      	for (my $i = 2; $i < 9; $i++) {
      		if ($lastvals[$i] and not $linevals[$i]) {
      			$lastvals[$i] =~ s/-//g;
      			$linevals[$i] = "-$lastvals[$i]-";
      		}
      	}
      }
      ##########################################################
      ## saving updated values and the late posting unchanged
      ##########################################################         
      $line = join('|', @linevals);
      push(@lines, $line);
      push(@lines, $lastpost);      
    } else {
      ##########################################################
      ## saving current values sent and last posting unchanged
      ##########################################################       	
  	  push(@lines, $line);
      push(@lines, $lastpost);  	  
    }
    ##################################################
    ## save the rest of the posting in the mon file
    ###################################################         
    while ($line = <MON>) {
    	chomp($line);
    	push(@lines, $line);
    }
    close(MON);
    ###############################################################
    ## lock the file and rebuild the mon file with all the postings
    ###############################################################      
    unless(open( MON, ">$MONFILE" )){
  	  $self->{logger}->add_info($self->{message_id},'PE_11', $MONFILE );
  	  $self->{error} = 1;
    }	
                  
    flock(MON, LOCK_EX);
    seek(MON, 0, 0);
    
    foreach $line (@lines) {
      print(MON "$line\n");
    }
    close(MON);

  } else {
    ########################################
    ## when the file does not already exists
    ## create add populate 
    #########################################     	
  	unless(open( MON, ">$MONFILE" ) ){
  		$self->{logger}->add_info($self->{message_id},'PE_11', $MONFILE, ' 2' );
  		$self->{error} = 1;
      print STDERR (caller(0))[3]." - $error" if $error;
  		return;
  	}
    my @tmpvals;
    if ($self->{options}->{'drive'}{'val'} eq 'Y') {  
      if (-e $tmpfile) {
    		###########################################
      	## open for read, unlink the file when done 
      	############################################	      	
        open(TMP, $tmpfile);        
        my $tmpline = (<TMP>);
    	  chomp($tmpline);        
        @tmpvals = split /\|/, $tmpline;
        close(TMP);
        unlink($tmpfile);
      }
      #####################################################
      ## start at 4 -- so new BP values are not overwritten
      #####################################################      
      for (my $i = 4; $i < 9; $i++) {   	
  			if ($tmpvals[$i] and not $linevals[$i]) { 
  				$tmpvals[$i] =~ s/-//g;
      	  $linevals[$i] = "-$tmpvals[$i]-" ;
      	}
    	}
    	$line = join('|', @linevals);
    }
    #################################
    ## add values to mon file
    #################################        
    flock(MON, LOCK_EX);
    seek(MON, 0, 0);	
    print MON $line;
    close(MON);
    print STDERR (caller(0))[3]." - $error" if $error;
    return;
  }

	if ($self->{trace}->{trace_on} ) {
		if (-e "$MONFILE") {
      		$self->{trace}->{add}->('VAR $MONFILE: '.$MONFILE);
		} else {
      		$self->{trace}->{add}->('PIE_ERROR_CANNOT_OPEN_FILE');
		}  
		$self->{trace}->{write}->((caller(0))[1..3]);
	}
 
  print STDERR (caller(0))[3]." - $error" if $error;
}

# Method:  is_identifier_populated
# Purpose: Return true if the identifier key is populated with
#          a valid value
# Params:  identifer option
# Returns: boolean
sub is_identifier_populated {
  my ($self, $identifer_option) = @_;
  
  if (! defined MAP_IDENTIFIER_KEYS()->{ $identifer_option }) {
    die sprintf("Invalid operation key '%s'", $identifer_option);
  }
  
  # Return false if identifier key is not defined 
  return FALSE() unless defined $self->{ MAP_IDENTIFIER_KEYS()->{ $identifer_option } };
  
  # Return false is identifier key is defined but the value is empty
  return FALSE() unless $self->{ MAP_IDENTIFIER_KEYS()->{ $identifer_option } } =~ /\S/;
  
  # Identifer populated
  return TRUE();
  
}

# Method:  has_vitals
# Purpose: Return true if the vital sign entry contains
#          any vital sign data
# Params:  vital sign file entry.  A piped "|" delimeted string
#          that contains the following fields:
#          	0: random string
#               1: timestamp
#               2: BPS
#               3: BPD
#               4: Pulse
#               5: RR
#               6: Temp
#               7: empty
#               8: O2Sat
#               9: MAP 
#              10: EtCO2 
# Returns: boolean
sub has_vitals {
  my ( $self, $line ) = @_;

  # Split line and check fields for data.  It will skip
  # the first two fields (random string, timestamp)
  my @fields = split( /\|/, $line );
  foreach my $index ( 2 .. 10 ) {

    # Return true if value is either an integer 
    # or float and is greater than zero.
    return TRUE()
        if $fields[$index] =~ /^\d+(\.+\d+)?$/
          && ( $fields[$index] > 0 )

  }

  # Does not contain any vital sign data
  return FALSE();

}
1;
