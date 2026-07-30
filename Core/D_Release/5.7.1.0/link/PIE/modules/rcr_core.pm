package rcr_core;

use corelib;
use base 'corelib';

sub new {
  my $class = shift;
  my $paths = shift;
  my $self  = {};
  bless( $self, $class );

  require $paths->{ 'local_root' } . "root\\" . 'lib05.ibx';
  require $paths->{ 'local_root' } . "root\\" . 'lib12.ibx';
  require $paths->{ 'local_root' } . "root\\" . 'lib34.ibx';

  return $self;
}



sub immutable_segments {
    my %segments = ('GT1' => "Guarantor (GT1)");
    return \%segments;
}

sub process_message{
	my $self = shift;
	my $heap = shift;
	my $traceobj = $heap->{'msgtrace'} if ($heap->{msgtrace}->{'trace_on'} );

	our $opts       = $heap->{'options'};
	our $logger     = $heap->{'logger'};
	our $fields     = $heap->{'message'}{'mapped'};
	our $message_id = $heap->{'message id'};
	our $DB         = $heap->{'dbh'};
	my %other_data = (
		'message_type'  => $fields->{'message'}{'type'},
		'message_event' => $fields->{'message'}{'event'},
		'patient_fname'   => $fields->{'patient'}{'fname'},
        	'patient_lname'   => $fields->{'patient'}{'lname'},
        	'patient_mname'   => $fields->{'patient'}{'mname'},
        	'patient_medrec'  => $fields->{'patient'}{'medrec'},
        	'patient_acctnum' => $fields->{'patient'}{'acctnum'},
        	'patient_dob'     => $fields->{'patient'}{'dob'}
	);
	
  $DBER = &exec_sql("use ibex", "use ibex", 1);
	$logger->update_hl7( $message_id, $heap->{'path'}, \%other_data );
	## tracing information ##
	$traceobj->{dump_opts_fields}->() if ($traceobj->{trace_on});

	#####################################################################
#	our $MSH_SITE = 1;
	our $ROOT     = $heap->{'paths'}{'root'};
	our $SYSTIME  = corelib::timestamp_no_seconds();
	our $entrydt  = corelib::timestamp();	
print STDERR  "going to process options\n";
	### get config options ############
	process_options($traceobj);

	##### site options added ####
	my @site_columns = ( 'orderentry', 'frmcs', 'name' );
#	my %siteconf = IBEX::OE::load_site_settings( $MSH_SITE, @site_columns );
#	if ( $SITE_MATCH eq 'N' ) {
#		$logger->add_info($message_id,'PE_31', $fields->{'message'}{'facility'} );
#		$logger->add_info($message_id,'PE_20', $siteconf{'name'} );
#		$traceobj->{add}->("\t".'PIE_ERROR_INVALID_SITE: '.$fields->{'message'}{'facility'},
#	            		"\t".'PIE_ERROR_DEFAULT_SITE: '.$siteconf{'name'}
#		) if ($traceobj->{trace_on});
#	}
	#RCR
	 if($fields->{'patient'}{'acctnum'} eq ''){
   	$DBER = &exec_sql("use ibex", "use ibex", 1);
	 	$logger->add_info($message_id,'PIE_ERROR_MISSING_ACCOUNTNUM', $fields->{'message'}{'acctnum'} );
	 	return;
      }
  print STDERR  "Checking acct and medrec\n"; 
   if( $fields->{'patient'}{'medrec'} eq ''){
   	$DBER = &exec_sql("use ibex", "use ibex", 1);   	
   	$logger->add_info($message_id,'PIE_ERROR_MISSING_ACCOUNTNUM', $fields->{'message'}{'medrec'} );
      return;
   }

   # add the mtech urn into the pat table
   my $SQLLN = "SELECT ibex,medrec,unit,acctnum,lname,fname,mname FROM pat WHERE medrec = '$fields->{'patient'}{'medrec'}'";	 
	print STDERR  "patsql $SQLLN\n"; 
   	$DBER = &exec_sql($SQLLN, "select pat", 1);	         	
	 $DB->FetchRow();
	 %PAT = $DB->DataHash;
	 $IBEX = $PAT{'ibex'};
	 if (($PAT{'ibex'} ne '') && ($PAT{'unit'} eq '')) {
	   $SQLLN="UPDATE pat SET unit='$fields->{'patient'}{'medrec'}' WHERE ibex = '$IBEX'";
     	   $DBER = &exec_sql($SQLLN, "update pat", 1);		
	 }
	 if ($fields->{'patient'}{'admitdt'} le ''){
	 	$SQLLN = "use mtech";
     		$DBER = &exec_sql($SQLLN, "use mtech", 1);		 	 
	   	$SQLLN = "SELECT visit_subscript FROM mri_pat_visits 
	            WHERE medical_record = '$fields->{'patient'}{'medrec'}' AND visit_admit_urn = '$fields->{'patient'}{'mtechvisit'}'";
	   	$DBER = &exec_sql($SQLLN, "select mri_pat_visits", 1);	
	   	$DB->FetchRow();
	   if ($DB->Data('visit_subscript') gt '') {
	     $fields->{'patient'}{'admitdt'} = ( substr($DB->Data('visit_subscript'), 0, 8) - 99999999 ) * -1;
	   }
	 }
	
	  print STDERR  "Check date $fields->{'patient'}{'admitdt'} and visit num $fields->{'patient'}{'mtechvisit'}\n";
	 if ( ($fields->{'patient'}{'admitdt'} gt '') &&
	      ($fields->{'patient'}{'mtechvisit'} gt '') ){
	      	$VISITFILE = $ROOT.'link'.$IBEX::DIR.'mtc'.$IBEX::DIR.$IBEX;
	 	 	if (-e $VISITFILE) {
	 	 		unlink $VISITFILE;
	 	 	}
	 	 
  	 &mtech_pat;
  	 if ($MSH_FACILITY eq 'LAB'){	
  	 	print STDERR  "going to mtech lab\n";
  	 	 &mtech_lab;
  	 }
  	 if ($MSH_FACILITY eq 'RAD'){	
  	 	print STDERR  "going to mtech rad\n";
  	 	 &mtech_rad;
  	 }
  	 if ($MSH_FACILITY eq 'PHA'){	
  	 	print STDERR  "going to mtech pha\n";
  	 	 &mtech_pha;
  	 }	  
  	 if ($MSH_FACILITY eq 'OE'){	
  	 	print STDERR  "going to mtech oe\n";
  	 	 &mtech_oe_rpt;
  	 }	
  	 if ($MSH_FACILITY eq 'PCI'){
  	 	pprint STDERR  "going to mtech pci\n";	
  	 	 &mtech_oe_rpt;
  	 }	   	  
   } 
 #  end rcr processing
}

sub process_options {
	our %MSGTYPES;
	our %MEDTYPES;
	our %interfaces;
	our $UPDATEORDCODES;
#	our $SITE_MATCH = 'N';

#	$_[-1]->{add}->("VAR UPDATEORDCODES: $UPDATEORDCODES","VAR SITE_MATCH: $SITE_MATCH") if ($_[-1]->{trace_on});
	$_[-1]->{add}->("VAR UPDATEORDCODES: $UPDATEORDCODES") if ($_[-1]->{trace_on});	
    #### site processing options ####

    foreach my $opt ( keys %{$opts} ) {
#        if (   $opt =~ /^s\d+$/
#            && $opts->{$opt}{'val'} eq $fields->{'message'}{'facility'} )
#        {
#            $MSH_SITE = $opt;
#            $MSH_SITE =~ s/s//g;
#            $SITE_MATCH = 'Y';
#        }
        if ( $opt =~ /^TYPE\-/ ) {
            my $event = $opt;
            $event =~ s/^TYPE\-//g;
            $MSGTYPES{ $opts->{$opt}->{'val'} } = $event;
        }
        if ( $opt =~ /^MEDTYPE\-/ ) {
            my $event = $opt;
            $event =~ s/^TYPE\-//g;
            $MEDTYPES{ $opts->{$opt}->{'val'} } = $event;
        }
        if ( $opt =~ /^depts-/ ) {
            my $face = $opt;
            $face =~ s/^depts-//g;
            my @depts = split( /:/, $opts->{$opt}->{'val'} );
            foreach (@depts) { $interfaces{$_} = $face; }
        }
    }

    if ( (
		$fields->{'version'}{'identifier'} eq 'CM'
		&& $opts->{'meditech'}{'val'}         eq 'Y'
        )
        || ( $opts->{'ordcodes'}{'val'} eq 'Y' )
      )
    {
        $UPDATEORDCODES = 'Y';
    }
	if ($_[-1]->{trace_on}) {
		$_[-1]->{add}->("VAR UPDATEORDCODES: $UPDATEORDCODES",
				'HASH %PL_6S'
		);
		for my $key (keys %interfaces) {
			$_[-1]->{add}->("\t\tKEY: $key\tVALUE: $interfaces{$key}");
		}

		$_[-1]->{write}->((caller(0))[1..3]);
	}
}

sub exec_sql {
	my ( $SQL, $TTL, $ernflag ) = @_;
	$SQL =~ s/"//g;
	my $returnval = 1;
	$_[-1]->{add}->("VAR SQL: $SQL","VAR TTL: $TTL","VAR ERNFLAG: $ernflag") if ($_[-1]->{trace_on});
	$_[-1]->{write}->((caller(0))[1..3]) if ($_[-1]->{trace_on});
	$DB->Sql($SQL);
	if ( $ernflag == 1 ) {
		my ( $ERN, $ERT, $ERC ) = $DB->Error();
		if ( $ERN ) {
			if ( ( $TTL !~ /insert/ ) || ( ( $TTL =~ /insert/ ) && ( $ERN != 2601 ) ) ) {
				$ERC = index( $ERT, 'SQL Server]' );
				if ( $ERC > 0 ) {
					$ERT = substr( $ERT, ( $ERC + 11 ) );
					if ($_[-1]->{trace_on}) {
						$_[-1]->{add}->("\tERN ERROR: $ERN","\tERT ERROR: $ERT");
					}
					print STDERR '['.localtime().'] - '."ERN ERROR: $ERN\tERT ERROR: $ERT\n" if ($ERN);
				}
				my $ER = $ERN . $ERT;
				# add debugging output
			} else {
				$returnval = 2;
			  }
		} else {
			$returnval = 2;
		  }
	} else {
		$returnval = 2;
	  }

	$_[-1]->{write}->((caller(0))[1..3]) if ($_[-1]->{trace_on});

	return $returnval;

    ############  1 - DB error, 2 - no error #########
}

sub techdte
{
	 my ($techtime) = @_;
	 my $startdte = 19800301;
	 my $year = substr( $startdte, 0, 4 );
   $year -= 1900;
   my $mon = substr( $startdte, 4, 2 );
   $mon--;
   my $mday  = substr( $startdte, 6,  2 );
   my $hours = 0;
   my $min   = 0;
   my $sec   = 0;
   my $caltime;
   $caltime = timelocal( $sec, $min, $hours, $mday, $mon, $year );
   $Diff = $caltime + ($techtime * 86400);
   my @time = localtime($Diff); 
   $time[5] += 1900; 
   $time[4]++; 
   for(1,2,3,4){ 
      if(length($time[$_])<2){
      	  $time[$_]='0'.$time[$_];
      }
   }    
   my $mtechdate = $time[5].$time[4].$time[3];
   return($mtechdate); 
}

sub mtech_pat
{
	
	 $SQLLN = "use mtech";
	 print STDERR  "in mtech pat $SQLLN\n";
   	 $DBER = &exec_sql($SQLLN, "use mtech", 1);		 	 
	 # mri_pat_main
	 $SQLLN = "SELECT medical_record,name,age,sex FROM mri_pat_main WHERE medical_record = '$fields->{'patient'}{'medrec'}'";
	 $DBER = &exec_sql($SQLLN, "select mri_pat_main", 1);	 	 
	 $DB->FetchRow();

	 # Get the age from birthdate
   	 if ( $DOB == 0 ) { $DOB = ' '; }
    	 if ( length($DOB) != 8 ) { $DOB = ' '; }
   	 my $CK = $DOB;
   	 if ( $CK =~ /\D/ ) { $DOB = ' '; }
   	 if ( $SYSDATE lt $DOB ) { $DOB = ' '; }
   	 $AGE      = 0;
   	 $AGEUNITS = ' ';
   	 if ( length($DOB) == 8 ) { ( $AGE, $AGEUNITS ) = &lib20dob($DOB); }
    	 $AGE .= $AGEUNITS;
       $PID_PATIENT_NAME = $fields->{'patient'}{'lname'}.', '.$fields->{'patient'}{'fname'}.' '.$fields->{'patient'}{'mname'};
	 
	 if ($DB->Data('medical_record') ne ''){
	 	$SQLLN ="UPDATE mri_pat_main 
             SET name='$PID_PATIENT_NAME',age='$AGE',sex='$fields->{'patient'}{'gender'}',entry_date='$entrydt'  
             WHERE medical_record ='$fields->{'patient'}{'medrec'}'";
             print STDERR  "in mtech pat $SQLLN\n";
     		 $DBER = &exec_sql($SQLLN, "update mri_pat_main", 1);		                
	 }else {
	 	$SQLLN="INSERT INTO mri_pat_main (medical_record,name,age,sex,entry_date)
	      values('$fields->{'patient'}{'medrec'}','$PID_PATIENT_NAME','$AGE','$fields->{'patient'}{'lname'}','$entrydt')";
	      print STDERR  "in mtech pat $SQLLN\n";
    		$DBER = &exec_sql($SQLLN, "insert mri_pat_main", 1);		             
	 }
	 
	 # mri_pat_unit_number
	 $SQLLN = "SELECT medical_record FROM mri_pat_unit_numbers WHERE medical_record = '$fields->{'patient'}{'medrec'}'";
	 print STDERR  "in mtech pat $SQLLN\n";
	 $DBER = &exec_sql($SQLLN, "select mri_pat_unit_numbers", 1);	
	 $DB->FetchRow();
	 if ($DB->Data('medical_record') eq '')  {
	 	$SQLLN="INSERT INTO mri_pat_unit_numbers (medical_record,px_unit_number,entry_date)
	      values('$fields->{'patient'}{'medrec'}','$fields->{'patient'}{'pidmedrec'}','$entrydt')";
	      print STDERR  "in mtech pat $SQLLN\n";
      	$DBER = &exec_sql($SQLLN, "insert mri_pat_unit_numbers", 1);		                   
	 } else {
	 	$SQLLN="UPDATE mri_pat_unit_numbers 
	      SET px_unit_number='$fields->{'message'}{'pidmedrec'}',entry_date='$entrydt'
	      WHERE medical_record ='$fields->{'patient'}{'medrec'}'";
	      print STDERR  "in mtech pat $SQLLN\n";
      	$DBER = &exec_sql($SQLLN, "update mri_pat_unit_numbers", 1);		        
	 }
	 
	 # mri_pat_visits
	 $SQLLN = "SELECT medical_record,visit_admit_urn FROM mri_pat_visits 
	 WHERE medical_record = '$fields->{'patient'}{'medrec'}' AND visit_admit_urn = '$fields->{'patient'}{'mtechvisit'}'";
	 print STDERR  "in mtech pat $SQLLN\n";
	 $DBER = &exec_sql($SQLLN, "select mri_pat_visits", 1);	
	 $DB->FetchRow();
	 
   	 my $AdmitDT =  ( substr($PV1_ADMIT_DATE_TIME, 0, 8) - 99999999 ) * -1;
   	 my $Subscript = $AdmitDT.'||'.$fields->{'patient'}{'acctnum'};
	 if ( $DB->Data('medical_record') eq '' ) {
	 	$SQLLN="INSERT INTO mri_pat_visits 
	      (medical_record,visit_subscript,visit_admit_urn,visit_doctor,
	       visit_location,visit_discharge_date,visit_reason,entry_date)
	       VALUES('$fields->{'patient'}{'medrec'}','$Subscript','$fields->{'patient'}{'mtechvisit'}','$fields->{'patient'}{'othrdrid'}',
	           '$fields->{'patient'}{'class'}','$fields->{'patient'}{'dischargedttime'}','$fields->{'patient'}{'visitreason'}','$entrydt')";
      	$DBER = &exec_sql($SQLLN, "insert mri_pat_visits", 1);		                      
	 }else {
	 	$SQLLN="UPDATE mri_pat_visits SET entry_date='$entrydt'
	      WHERE medical_record ='$fields->{'patient'}{'medrec'}' AND visit_admit_urn = '$fields->{'patient'}{'mtechvisit'}'";
      	$DBER = &exec_sql($SQLLN, "update mri_pat_visits", 1);		        
	  }	

	 # mis_doc_dict_main
	 $PV1_ATTDR_NAME = $fields->{'patient'}{'attdrlast'}.', '.$fields->{'patient'}{'attdrfirst'}.' '.$fields->{'patient'}{'attdrmid'};
	 $PV1_REFDR_NAME = $fields->{'patient'}{'refdrlast'}.', '.$fields->{'patient'}{'refdrfirst'}.' '.$fields->{'patient'}{'refdrmid'};
	 $PV1_ADMDR_NAME = $fields->{'patient'}{'admdrlast'}.', '.$fields->{'patient'}{'admdrfirst'}.' '.$fields->{'patient'}{'admdrmid'};
	 $PV1_OTHDR_NAME = $fields->{'patient'}{'othdrlast'}.', '.$fields->{'patient'}{'othdrfirst'}.' '.$fields->{'patient'}{'othdrmid'};
	 $RXO_ORDER_NAME = $fields->{'order'}{'orderidlast'}.', '.$fields->{'order'}{'orderidlast'};
	 add_doctor($fields->{'patient'}{'attdrid'},$PV1_ATTDR_NAME);
 	 add_doctor($fields->{'patient'}{'refdrid'},$PV1_REFDR_NAME);
	 add_doctor($fields->{'patient'}{'admdrid'},$PV1_ADMDR_NAME);
 	 add_doctor($fields->{'patient'}{'othdrid'},$PV1_OTHDR_NAME);
 	 add_doctor($fields->{'order'}{'orderid'},$RXO_ORDER_NAME);

   # adm_pat_allergies
   if ($AL1_ALLERGIES ne ' ') {
   	 @allergies = split(/\,/,$AL1_ALLERGIES);
	   foreach $allergy (@allergies) {   	 
	     $SQLLN = "SELECT urn,allergy FROM adm_pat_allergies 
	     WHERE urn = '$fields->{'patient'}{'mtechvisit'}' AND allergy = '$allergy'";
	     $DBER = &exec_sql($SQLLN, "select adm_pat_allergies", 1);	
	     $DB->FetchRow();
	     
	     if (( $DB->Data('urn') eq '') && ( $DB->Data('allergy') eq '')) {
	 	  $SQLLN="INSERT INTO adm_pat_allergies (urn,allergy,entry_date)
	           VALUES('$fields->{'patient'}{'mtechvisit'}','$allergy','$entrydt')";
        	     $DBER = &exec_sql($SQLLN, "insert adm_pat_allergies", 1);     
	     } else {
	 		$SQLLN="UPDATE adm_pat_allergies SET entry_date='$entrydt'
	             WHERE urn = '$fields->{'patient'}{'mtechvisit'}' AND allergy = '$allergy'";
         		 $DBER = &exec_sql($SQLLN, "update adm_pat_allergies", 1);		        
	      }	
	    }
	 }
}  #  end mtech_pat processing

sub mtech_lab
{
	 $SQLLN = "use mtech";
   	 $DBER = &exec_sql($SQLLN, "use mtech", 1);		 	 	  
	 # mis_doc_dict_main
	 $OBR_PROVIDER_NAME = $fields->{'results'}{'ordering provider lname'}.', ',$fields->{'results'}{'ordering provider fname'}.' '.$fields->{'results'}{'ordering provider mname'};
 	 add_doctor($fields->{'results'}{'ordering provider ID'},$OBR_PROVIDER_NAME);
	   	 	 
	   # lab_l_test_main   	   
	   if (($fields->{'results'}{'code'} ne '') && ($fields->{'results'}{'name'} ne '' ) ){	
	   	 add_test($fields->{'results'}{'code'},$fields->{'results'}{'department'});	   	   	
	     $SQLLN = "SELECT urn,collection_date,collection_time 
	          FROM lab_l_spec_main WHERE urn = '$fields->{'results'}{'order number'}'";
	     $DBER = &exec_sql($SQLLN, "select lab_l_spec_main", 1);	
	     $DB->FetchRow();
	     $DBCollectdate = $DB->Data('collection_date');
	     $DBtime = $DB->Data('collection_time');
	     $DBdate = substr($DBCollectdate,0,10);
	     $DBdate =~ s/-//g;
	     $Collectdate = substr($fields->{'results'}{'observation date'},0,8);
	     $Collecttime = substr($fields->{'results'}{'observation date'},8,4);
	     	
	     if (( $DB->Data('urn') eq ''  ) || 
	         ($DBdate ne $Collectdate) ||
	         ($DBtime ne $Collecttime) )
	     {
	 	     $SQLLN="INSERT INTO lab_l_spec_main 
	           (urn,patient,status,collection_date,collection_time,prefix,subm_doctor,entry_date)
	            VALUES('$fields->{'results'}{'order number'}','$fields->{'patient'}{'mtechvisit'}','$fields->{'results'}{'status description'}',
	            '$Collectdate','$Collecttime','$fields->{'results'}{'lab prefix'}','$fields->{'results'}{'ordering provider ID'}','$entrydt')";
         		$DBER = &exec_sql($SQLLN, "insert lab_l_spec_main", 1);
         			 
         if ($DBER == 1) {
         	$SQLLN = "use ibex";
   	 	$DBER = &exec_sql($SQLLN, "use ibex", 1);
	     	$logger->add_info($message_id,'Error inserting Lab results');
         	#&plg ("Error inserting Lab test");
         	return;
         	}
         	         
         # add the test title 
	 	     $SQLLN="INSERT INTO lab_l_spec_tests 
	               (urn,test,result,abnormal_flag,normal_range,units,entry_date)
	               VALUES('$fields->{'results'}{'order number'}','$fields->{'results'}{'code'}','','','','','$entrydt')";
         		   $DBER = &exec_sql($SQLLN, "insert lab_l_spec_tests", 1);                                     

    	 	 # lab_l_spec_tests	
    	 	 foreach $Test (@ALLOBX){	 	
    	 	 	 my ($TextNum,$TestName,$Result,$Units,$Range,$Flag) = split(/\|/,$Test);
    	 	 	 if (($TextNum ne '') && ($TestName ne '' ) ){	   	
    	   	   add_test($TextNum,$TestName);
    	 	     $SQLLN="INSERT INTO lab_l_spec_tests 
    	               (urn,test,result,abnormal_flag,normal_range,units,entry_date)
    	               VALUES('$fields->{'results'}{'order number'}','$TextNum','$Result','$Flag','$Range','$Units','$entrydt')";
             	   $DBER = &exec_sql($SQLLN, "insert lab_l_spec_tests", 1);		                        	  
    	     } 	 	
    	 	 }
    	 	 
    	 	 # lab_l_spec_comments
    	 	 foreach $Note (@ALLNTE){	
 	 	       $SQLLN="INSERT INTO lab_l_spec_comments 
 	           (urn,comment,entry_date)
 	            VALUES('$fields->{'results'}{'order number'}','$Note','$entrydt')";
           	      $DBER = &exec_sql($SQLLN, "insert lab_l_spec_comments", 1);	       		             	  
    	       } 
	     }else {
	 		 $SQLLN="UPDATE lab_l_spec_main SET entry_date='$entrydt'
	             WHERE urn = '$fields->{'results'}{'order number'}'";
         		 $DBER = &exec_sql($SQLLN, "update lab_l_spec_main", 1);		      
	 		 $SQLLN="UPDATE lab_l_spec_tests SET entry_date='$entrydt'
	             WHERE urn = '$fields->{'results'}{'order number'}'";
         		 $DBER = &exec_sql($SQLLN, "update lab_l_spec_tests", 1);		      
	 		 $SQLLN="UPDATE lab_l_spec_comments SET entry_date='$entrydt'
	             WHERE urn = '$fields->{'results'}{'order number'}'";
         		 $DBER = &exec_sql($SQLLN, "update lab_l_spec_comments", 1);		                          
	     }	  
	   } 	   
}  #  end mtech_lab processing

sub mtech_rad
{
	 $SQLLN = "use mtech";
   	 $DBER = &exec_sql($SQLLN, "use mtech", 1);		 	 	     
	 	 # trad_exam_main  	
	 	 my %TEMHASH;
	     $SQLLN = "SELECT exam_date,id FROM trad_exam_main 
                   WHERE patient = '$fields->{'patient'}{'medrec'}' AND account = '$fields->{'message'}{'pidmedrec'}'";
	     $DBER = &exec_sql($SQLLN, "select trad_exam_main", 1);	
	     while ($DB->FetchRow()){
  	     $TEMHASH{$DB->Data('id')} = $DB->Data('exam_date');
	     } 
	     @EXAMFLDS = split(/\-/,$MSH_CONTROL_ID);
	     if (scalar(@EXAMFLDS) ne '4'){
	     	$SQLLN = "use ibex";
   	 	$DBER = &exec_sql($SQLLN, "use ibex", 1);
	     	$logger->add_info($message_id,'Missing Exam and/or Exam Date -- not processed for', $fields->{'patient'}{'lname'}, $fields->{'patient'}{'fname'} );
	       #print_log( $LOG.$num, "Missing Exam and/or Exam Date -- not processed for $fields->{'patient'}{'lname'}, $fields->{'patient'}{'fname'}");
	       return;
	     }	     
#	       $EXAM_COUNT   = $EXAMFLDS[0];
#	       $EXAM_PATIENT = $EXAMFLDS[1];
	       $EXAM_DATE    = techdte($EXAMFLDS[2]);
	       $CHECK_DATE = substr($EXAM_DATE,0,4).'-'.substr($EXAM_DATE,4,2).'-'.substr($EXAM_DATE,6,2);
	       $EXAM         = $EXAMFLDS[3];	  

	     if ( $TEMHASH{$fields->{'results'}{'name'}} !~ m/^$CHECK_DATE/ ) {
	 	      $SQLLN="INSERT INTO trad_exam_main 
	           (patient,exam_date,exam,account,id,entry_date)
	            VALUES('$fields->{'message'}{'medrec'}','$EXAM_DATE',$EXAM,'$fields->{'patient'}{'pidmedrec'}','$fields->{'results'}{'name'}','$entrydt')";
          $DBER = &exec_sql($SQLLN, "insert trad_exam_main", 1);		
          if ($DBER == 1) {&plg ("Error inserting Radiology exam");return;}      
	     	}	else {
	     		$SQLLN="UPDATE trad_exam_main SET entry_date='$entrydt'
	             WHERE patient = '$fields->{'patient'}{'medrec'}' AND account = '$fields->{'patient'}{'acctnum'}'";
          		 $DBER = &exec_sql($SQLLN, "update trad_exam_main", 1);	
        }
 	 
	 	   # trad_exam_main_2
       my %TEM2HASH;    
	     $SQLLN = "SELECT report,exam_date FROM trad_exam_main_2 
                   WHERE patient = '$fields->{'message'}{'medrec'}'";
	     $DBER = &exec_sql($SQLLN, "select trad_exam_main_2", 1);	
	     while ($DB->FetchRow()){
  	     $TEM2HASH{$DB->Data('report')} = $DB->Data('exam_date');
	     } 
	     
	     $TXA_UNIQUE_REPORT = substr($fields->{'department'}{'unique doc num'},12); 
	     if ( ! $TEM2HASH{$TXA_UNIQUE_REPORT} ) {
	     	$date1 = substr($fields->{'department'}{'origindate'},0,8);	           	
          	$date2 = substr($fields->{'department'}{'transcriptdate'},0,8);	            			     		
	 	      $SQLLN="INSERT INTO trad_exam_main_2 
	           (patient,exam_date,exam,report,report_date_1,result_code,result_date,status,entry_date)
	            VALUES('$fields->{'patient'}{'medrec'}','$EXAM_DATE',$EXAM,'$fields->{'results'}{'report'}','$date1',
	            '$fields->{'results'}{'result code'}','$date2','$fields->{'results'}{'status description'}','$entrydt')";
          		$DBER = &exec_sql($SQLLN, "insert trad_exam_main", 1);
          				
          if ($DBER == 1) {
          	$SQLLN = "use ibex";
   	 	$DBER = &exec_sql($SQLLN, "use ibex", 1);
	     	$logger->add_info($message_id,'Error inserting Radiology results');
          	#&plg ("Error inserting Radiology results");
          	return;
          	} 
          	            	            
	     } else {
	     		$SQLLN="UPDATE trad_exam_main_2 SET entry_date='$entrydt'
	             WHERE patient = '$fields->{'message'}{'medrec'}'";
          		 $DBER = &exec_sql($SQLLN, "update trad_exam_main_2", 1);	
        }	 	 
	      	 	 
	 	 # trad_report_text
           my %TRTHASH;
	     $SQLLN = "SELECT report FROM trad_report_text 
                   WHERE report = '$TXA_UNIQUE_REPORT'";
                   
	     $DBER = &exec_sql($SQLLN, "select trad_report_text", 1);	
	     while ($DB->FetchRow()){
	     	  $TRTHASH{$DB->Data('report')} = 1;
	     }
	      
	     if ( ! $TRTHASH{$TXA_UNIQUE_REPORT} ) {
	     	  my @RPTLNS = split(/~/,$OBX_RESULT);
          	  my $CNT = 0;
          	  foreach $Line (@RPTLNS){
          	  	$CNT++;   	
	 		$SQLLN="INSERT INTO trad_report_text (report,line,report_line,entry_date)
	            VALUES('$fields->{'results'}{'report'}','$CNT','$Line','$entrydt')";
            	$DBER = &exec_sql($SQLLN, "insert trad_report_text", 1);	            
              }		            
	     } else {
	    	 $SQLLN="UPDATE trad_report_text SET entry_date='$entrydt'
	             WHERE report = '$TXA_UNIQUE_REPORT'";
          		 $DBER = &exec_sql($SQLLN, "update trad_report_text", 1);	
          }	 	  	 	 	 	 
}  #  end mtech_rad processing	 
	 
sub mtech_pha
{
   $SQLLN = "use mtech";
   $DBER = &exec_sql($SQLLN, "use mtech", 1);		 	 	   
   # pha_drug_main
   	 if (($fields->{'order'}{'code'} ne '') && ($fields->{'order'}{'name'} ne '' ) ){
	 	 add_drug($fields->{'order'}{'code'},$fields->{'order'}{'name'});
	 }	 	 
  
   # pha_rx_main
   $ORC_ENTER_DATE = substr($fields->{'results'}{'order date'},0,8);
   $ORC_ENTER_TIME = substr($fields->{'results'}{'order date'},9,4);
   $FMTDATE = substr($ORC_ENTER_DATE,0,4).'-'.substr($ORC_ENTER_DATE,4,2).'-'.substr($ORC_ENTER_DATE,6,2);
   $FMTTIME = '00:00:00.000';
   
   $SQLLN = "SELECT urn FROM pha_rx_main 
               WHERE patient = '$fields->{'patient'}{'mtechvisit'}' AND urn = '$fields->{'results'}{'order control'}'
               AND enter_date = '$FMTDATE $FMTTIME' AND enter_time = '$ORC_ENTER_TIME'";
   $DBER = &exec_sql($SQLLN, "select pha_rx_main", 1);	
   $DB->FetchRow();
   
   if ( ! $DB->Data('urn') ) {
     $SQLLN="INSERT INTO pha_rx_main 
         (urn,patient,enter_date,enter_time,schedule,route,physician,entry_date)
          VALUES('$fields->{'results'}{'order control'}','$fields->{'patient'}{'mtechvisit'}','$ORC_ENTER_DATE','$ORC_ENTER_TIME',
                 '$fields->{'results'}{'givepertimeunit'}','$fields->{'order'}{'route'}','$fields->{'order'}{'orderid'}','$entrydt')";
     $DBER = &exec_sql($SQLLN, "insert pha_rx_main", 1);			                
 	 	 	 	 	     
     # pha_rx_inp_meds
 	   $SQLLN="INSERT INTO pha_rx_inp_meds 
         (urn,med,entry_date)
          VALUES('$fields->{'results'}{'order control'}','$fields->{'order'}{'code'}','$entrydt')";
     $DBER = &exec_sql($SQLLN, "insert pha_rx_inp_meds", 1);	
   } else {
	   $SQLLN="UPDATE pha_rx_main SET entry_date='$entrydt'
         WHERE patient = '$fields->{'patient'}{'mtechvisit'}' AND urn = '$fields->{'results'}{'order control'}'";
	   $DBER = &exec_sql($SQLLN, "update pha_rx_main", 1);	
	   $SQLLN="UPDATE pha_rx_inp_meds SET entry_date='$entrydt'
             WHERE urn = '$fields->{'results'}{'order control'}'";
	   $DBER = &exec_sql($SQLLN, "update pha_rx_inp_meds", 1);		   
   } 
}  #  end mtech_pha processing	 
	 
sub mtech_oe_rpt
{
 	 $SQLLN = "use mtech";
   $DBER = &exec_sql($SQLLN, "use mtech", 1);   
   
   # mis_doc_dict_main	
   $TXA_DICTATED_NAME = $fields->{'department'}{'dictatedlast'}.',' .$fields->{'department'}{'dictatedfirst'}.' '.$fields->{'department'}{'dictatedmid'};
   add_doctor($fields->{'department'}{'dictatedid'},$TXA_DICTATED_NAME);
	 	 	 
   # oe_res_main
   my $trxdate = substr($fields->{'department'}{'origindate'},0,8);	            
   my $trxtime = substr($fields->{'department'}{'origindate'},8,4);	
	 if ($trxdate eq ''){
	 	$SQLLN = "use ibex";
   	 	$DBER = &exec_sql($SQLLN, "use ibex", 1);
	 	$logger->add_info($message_id,'Missing Report Date -- not processed for', $fields->{'patient'}{'lname'}, $fields->{'patient'}{'fname'} );
	      #print_log( $LOG.$num, "Missing Report Date -- not processed for $fields->{'patient'}{'lname'}, $fields->{'patient'}{'fname'}");
	    return;
	 }
   my $ord_urn = $fields->{'results'}{'order control'}.'_'.$fields->{'results'}{'order number'};   
   my $oe_urn = $fields->{'department'}{'type'}.'_'.$fields->{'department'}{'contenttype'};     
   $SQLLN = "SELECT urn FROM oe_res_main 
            WHERE patient = '$fields->{'patient'}{'mtechvisit'}' AND report = '$fields->{'department'}{'contenttype'}' 
             AND urn = '$ord_urn' AND draft_date = '$trxdate' 
             AND draft_time ='$trxtime'";
	 $DBER = &exec_sql($SQLLN, "select oe_res_main", 1);	 
	 $DB->FetchRow();

	 if ( $DB->Data('urn') le '' ) {
	 	$SQLLN="INSERT INTO oe_res_main 
         	(urn,dept,report,patient,status,draft_date,draft_time,dictated_by,entry_date)
          VALUES('$ord_urn','$fields->{'department'}{'type'}','$fields->{'department'}{'contenttype'}','$fields->{'patient'}{'mtechvisit'}',
                 '$fields->{'results'}{'status'}','$trxdate','$trxtime',
                 '$fields->{'department'}{'dictatedid'}','$entrydt')";
      		$DBER = &exec_sql($SQLLN, "insert oe_res_main", 1);	
      				   	 
      # oe_res_comp_txt
      my @RPTLNS = split(/~/,$fields->{'tests'}{'result'});
      my $CNT = 0;
      foreach $Line (@RPTLNS)
      {
      	$CNT++;
        $SQLLN="INSERT INTO oe_res_comp_txt (urn,line_number,compiled_text,entry_date)
          VALUES('$ord_urn','$CNT','$Line','$entrydt')";
          $DBER = &exec_sql($SQLLN, "insert oe_res_comp_txt", 1);	    	
      }	            
 	 	 	 	 	     
      # oe_report_main
 
      $SQLLN = "SELECT urn FROM oe_report_main WHERE urn = '$oe_urn'";
	    $DBER = &exec_sql($SQLLN, "select oe_report_main", 1);	
	    $DB->FetchRow();

	    if ( $DB->Data('urn') le '' ) {
	    	$SQLLN="INSERT INTO oe_report_main 
            (urn,department,mnemonic,name,entry_date)
            values('$oe_urn','$fields->{'department'}{'type'}','$fields->{'department'}{'contenttype'}','$TXA_REPORT_NAME','$entrydt')";
        	$DBER = &exec_sql($SQLLN, "insert oe_report_main", 1);		     
      }
	 } else {
	   $SQLLN="UPDATE oe_res_main SET entry_date='$entrydt'
             WHERE patient = '$fields->{'patient'}{'mtechvisit'}' AND report = '$fields->{'department'}{'contenttype'}' 
             AND urn = '$ord_urn' AND draft_date = '$trxdate' 
             AND draft_time ='$trxtime'";
             
	   $DBER = &exec_sql($SQLLN, "update oe_res_main", 1);
	   	
	   $SQLLN="UPDATE oe_res_comp_txt SET entry_date='$entrydt' WHERE urn = '$ord_urn'";
	   $DBER = &exec_sql($SQLLN, "update oe_res_comp_txt", 1);		   	  
	   $SQLLN="UPDATE oe_report_main SET entry_date='$entrydt' WHERE urn = '$oe_urn'";
	   $DBER = &exec_sql($SQLLN, "update oe_report_main", 1);		  	    
   } 	 	
}  #  end mtech_oe_rpt processing	 

sub add_doctor {
	 my $ID = shift;
	 my $NAME = shift;
	 $SQLLN = "use mtech";
   	 $DBER = &exec_sql($SQLLN, "use mtech", 1);   	 
	 if ($ID le ''){return;}
	 if (length($ID) > 10 ){
	 	$SQLLN = "use ibex";
	 	$DBER = &exec_sql($SQLLN, "use ibex", 1);
	 	$logger->add_info($message_id,'Invalid Physician ID', $ID,' for', $fields->{'patient'}{'lname'}, $fields->{'patient'}{'fname'} );
     		#print_log( $LOG.$num, "$BEGFONT Invalid Physician ID $ID for $NAME $ENDFONT" );	 	
	 	 return;
	 }	
	  
	 if ($NAME eq ',') {$NAME = '';}
	 $SQLLN = "SELECT mnemonic,name FROM mis_doc_dict_main WHERE mnemonic = '$ID'";
	 $DBER = &exec_sql($SQLLN, "select mis_doc_dict_main", 1);	
	 $DB->FetchRow();
	 if ( $DB->Data('mnemonic') eq ''  ) {
	 	 	$SQLLN="INSERT INTO mis_doc_dict_main 
	           (mnemonic,name)
	            VALUES('$ID','$NAME')";
      		$DBER = &exec_sql($SQLLN, "insert mis_doc_dict_main", 1);			            
	 }elsif ( $DB->Data('name') eq ''  ) {
	 	 	$SQLLN="UPDATE mis_doc_dict_main 
	            SET name='$NAME' WHERE mnemonic= '$ID'";
	     		$DBER = &exec_sql($SQLLN, "update mis_doc_dict_main", 1);			 
	 }
}

sub add_test {
	my $ID = shift;
	my $NAME = shift;	
	$SQLLN = "use mtech";
  	$DBER = &exec_sql($SQLLN, "use mtech", 1);   	 
	$SQLLN = "SELECT print_number FROM lab_l_test_main WHERE print_number = '$ID'";
	$DBER = &exec_sql($SQLLN, "select lab_l_test_main", 1);	
	$DB->FetchRow();
	if ( $DB->Data('print_number') eq ''  ) {
	   $SQLLN="INSERT INTO lab_l_test_main (print_number,name)
	           VALUES('$ID','$NAME')";
     		     $DBER = &exec_sql($SQLLN, "insert lab_l_test_main", 1);		           
	}	 	 
	
	sub add_drug {
	  my $ID = shift;
	  my $NAME = shift;	 
	  $SQLLN = "use mtech";
    	  $DBER = &exec_sql($SQLLN, "use mtech", 1 );   	   
	  $SQLLN = "SELECT mnemonic FROM pha_drug_main WHERE mnemonic = '$ID'";
	  $DBER = &exec_sql($SQLLN, "select pha_drug_main", 1);	
	  $DB->FetchRow();
	  if ( $DB->Data('mnemonic') eq ''  ) {
		  $STRENGTH = $fields->{'order'}{'giveamt'}.' '.$fields->{'order'}{'giveunit'};
	    	  $SQLLN="INSERT INTO pha_drug_main (mnemonic,name,strength)
	           VALUES('$ID','$NAME','$STRENGTH')";
      	     $DBER = &exec_sql($SQLLN, "insert pha_drug_main", 1);		           
	  }	 	 
  } 
}
 
sub supported_fields {
    my %fields = (
        'message.facility'         => 'Message code',
        'message.event'            => 'MSG event',
        'message.type' 		     => 'MSG Type',
        'patient.dob'              => "Patient's Date of Birth",
        'patient.fname'            => "Patient's First Name",
        'patient.mname'            => "Patient's Middle Name",
        'patient.lname'            => "Patient's Last Name",
        'patient.acctnum'          => "Patient Account Number",
        'patient.pidmedrec'        => "Patient's Medical Record Number",
        'patient.medrec'           => "Patient's Medical Record Number",
        'patient.person'           => "Patient's Person ID",
        'patient.race'             => "Patient's Race",
        'patient.gender'           => "Patient's Gender",
        'patient.language'         => "Patient's Language",
        'patient.addr1'            => "Patient's Street Address 1",
        'patient.addr2'            => "Patient's Street Address 2",
        'patient.city'             => "Patient's City",
        'patient.state'            => "Patient's State",
        'patient.zip'              => "Patient's Zip Code",
        'patient.county'           => "Patient's County",
        'patient.homephone'        => "Patient's Home Phone",
        'patient.workphone'        => "Patient's Work Phone",
        'patient.ssn'              => "Patient's Social Security Number",
        'patient.admitarea'        => "Patient's Admit Area",
        'patient.admitroom'        => "Patient's Admit Room",        
        'patient.admitcode'        => "Patient's Admission Source",
        'patient.attdrid'          => "Attending Doctor ID",
        'patient.attdrfirst'       => "Attending Doctor First Name",
        'patient.attdrlast'        => "Attending Doctor Last Name",
        'patient.attdrmid'         => "Attending Doctor Middle Name",
        'patient.admdrid'          => "Admitting Doctor ID",
        'patient.admdrfirst'       => "Admitting Doctor First Name",
        'patient.admdrlast'        => "Admitting Doctor Last Name",
        'patient.admdrmid'         => "Admitting Doctor Middle Name",
        'patient.refdrid'          => "Referring Doctor ID",
        'patient.refdrfirst'       => "Referring Doctor First Name",
        'patient.refdrlast'        => "Referring Doctor Last Name",
        'patient.refdrmid'         => "Referring Doctor Middle Name",
        'patient.othdrid'          => "Other Doctor ID",
        'patient.othdrfirst'       => "Other Doctor First Name",
        'patient.othdrlast'        => "Other Doctor Last Name",
        'patient.othdrmid'         => "Other Doctor Middle Name",
        'patient.admitdt'          => "Admit Date/time",
        'patient.mtechvisit'       => "Mtech Visit Num",
        'patient.class'            => "Patient Class",
        'patient.dischargedttime'  => "Discharge Date and time",
        'patient.visitreason'      => "Visit Reason",
        '@tests.name'              => 'Measurement Description',
        '@tests.range'             => 'Measurement Range',
        '@tests.result'            => 'Measurement Value',
        '@tests.status'            => 'Measurement Status',
        '@tests.units'             => 'Measurement Units',
        '@tests.text'              => 'Result Text Line',
        '@tests.flag'              => 'Measurement Abnormal Flag',
        '@tests.date'              => 'Measurement Date and Time',
        '@tests.comment'           => 'Result Comment Line',
        'result.facility'          => 'Site Code',
        'result.medrec'            => 'Medical Record Number',
        'result.lastname'          => "Patient's Last Name",
        'result.firstname'                 => "Patient's First Name",
        'result.account number'            => 'Account Number',
        'results.source'                   =>'Result Type',    
        'results.status'                   => 'Order Status Code',
        'results.order date'			 => 'Result Order Date',
        'results.order control'	       => 'Result Order Control',
        'results.order number'             => 'Result Order Number',
        'results.code'                     => 'Result ID',
        'results.result code'              => 'Result Code',
        'results.report'                   => 'Result Report',
        'results.name'                     => 'Result Description',
        'results.department'               => 'Result Department',
        'results.observation date'         => 'Result Collected Date and Time',
        'results.specimen date'            => 'Specimen Received Date and Time',
        'results.ordering provider ID'     => 'Ordering Provider Hospital ID',
        'results.ordering provider lname'  => 'Ordering Provider Last Name',
        'results.ordering provider fname'  => 'Ordering Provider First Name',
        'results.ordering provider mname'  => 'Ordering Provider Middle Name',
        'results.lab prefix'               => 'Lab Prefix',
        '@medication.type_code'    		 => "Medication Type",        
        '@medication.code'         		 => "Medication Code",
        '@medication.name'         		 => "Medication Name",
        '@ordcode.id'				 => "Order code id",
        '@ordcode.name'				 => "Order code name",
        '@allergy.type_code'               => "Allergy type Code",
        'department.type'                  => "Department",
        'department.unique doc num'        => "Unique Doctor Number",
        'department.dictatedid'            => "Dictating DR ID",
        'department.dictatedlast'          => "Dictating DR Last",
        'department.dictatedfirst'         => "Dictating DR FIRST",
        'department.dictatedmid'           => "Dictating DR Middle",
        'department.origindate'            => "Origin Date",
        'department.transcriptdate'        => "Transcription Date",
        'department.contenttype'           => "Content Type",
        'order.givecode'                   => "Order Give Code",
        'order.giveamt'                    => "Order Give Amt",
        'order.giveunit'                   => "Order Give Unit",
        'order.orderid'                    => "Order ID",
        'order.orderidlast'                => "Order ID Last",
        'order.orderidfirst'               => "Order ID First",
        'order.givepertimeunit'            => "Give Per Time Unit",
        'order.code'                       => "Order Code",
        'order.name'                       => "Order Name",
        'order.route'                      => "Order Route"
    );
    return \%fields;
}

1;