## This is a common library module used by all 
## PIE core outbound modules 
##
package PIE::OUTBOUND;

use strict;

use Config;
use corelib;
use IBEX::DB;
use TPED::DB;
use IBEX::EMR;
use File::Copy;
use XML::Simple;
use MIME::Base64;
use IBEX::EMR::XML;
use IBEX::EMR::Print;
use IBEX::EMR::Print::Font_constants;
use IBEX::FinalDiagnosis;
use outbound::BillStatus;
use Win32::File qw/SetAttributes/;

# Constants 
use constant {
  LYNX => 'lynx',
  SUCCESS => 1,
  FAILURE => 0,
};

# Map core ICD values to interface
# option tag names
use constant CODE_SYSTEM_OPTIONS => {
  'ICD-9'     => 'icd9',
  'ICD-10'    => 'icd10',
  'ICD-10-CA' => 'icd10ca',
};

# Determine which primary diagnosis has precedence
# if patient has multiple primary diagnoses
use constant DIAGONSIS_PRIMARY_ORDER =>
  { LYNX() => [ IBEX::FinalDiagnosis::PROFEE, IBEX::FinalDiagnosis::FACILITY ], };

# DG1-6 Diagnosis type   
# Identifies the type of diagnosis being sent
use constant BILL_TYPE => {
  IBEX::FinalDiagnosis::PROFEE   => 'P',
  IBEX::FinalDiagnosis::FACILITY => 'F',
};

# DG1-15 Diagnosis priority
# Identifies the significance or priority of the diagnosis code
use constant DIAGONSIS_PRIORITIES => {
  'DEFAULT' => {
    IBEX::FinalDiagnosis::PRIMARY    => 1,
    IBEX::FinalDiagnosis::ADMITTING  => 2,
    IBEX::FinalDiagnosis::ADDITIONAL => 2,
  },
  LYNX() => {
    IBEX::FinalDiagnosis::PRIMARY    => 1,
    IBEX::FinalDiagnosis::ADMITTING  => 'A',
    IBEX::FinalDiagnosis::ADDITIONAL => 2,
  },
};

# Date of Service Options
use constant {
  'TRANSACTION_DATE' => 'trxdate',
  'SYSTEM_DATE'      => 'sysdate',
  'TRIAGE_DATE'      => 'ibex',
  'GREET_TIME'       => 'greet_time',
};

sub new {
	my $class  = shift;
	my $heap   = shift;
	my $path   = $heap->{paths};
	my $self   = {};
	bless($self,$class);

	ref($self) ? $self : undef;
}

## find which image types can be sent
## Init
##
sub get_image_data {
	my $self = shift;
	my @imgs = split(/:/,$self->{'options'}->{'imageinfo'}->{'val'});

	$self->{'data'}->{'imgs'}     = \@imgs;
	$self->{'data'}->{'validimg'} = {};

	foreach my $elem (@imgs) {
		$self->{'data'}->{'validimg'}->{$elem} = 'Y';
	}

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->('libcore02 getimagedata: populating VALIDIMG ARRAY');
	}
}

## define the number of line that can be sent in an obx
## turn off copy if the running in real time for txt
## Init
##
sub set_textoptions {
	my $self = shift;
	if ($self->{'options'}->{'obx'}->{'val'} ne 'N') {
		$self->{'options'}->{'obxnum'}->{'val'} = '';
	}
  
	if ($self->{'options'}->{'intervaltype'}->{'val'} ne 'Batch' && 
	    $self->{'path'} eq 'txt') {
		$self->{'options'}->{'copy'}->{'val'} = 'N';
	}
}
 
## Get the delay option	- may be more than on delay (2-4-10)
## convert days to minutes
## 1440 minutes in a day
##
sub get_delaytimes {
	my $self = shift;
	my @delaydays;
	if ($self->{'options'}->{'delaydays'}->{'val'} =~ /\-/g) {
		for my $delaydays (split(/-/,$self->{'options'}->{'delaydays'}->{'val'})) {
			push(@delaydays,($delaydays * 1440) ) ;
		}
	} else {
		$delaydays[0] = ($self->{'options'}->{'delaydays'}->{'val'} * 1440);
	  }	
  
	if ($self->{trace}->{trace_on}) {
		my $val = join "\tdelaymins ARRAY VALUE: ",@delaydays;
		$self->{trace}->{add}->("show delaymins array: $val");
	}

	return \@delaydays;
}

## define code sharing for all sites
## Init
##
sub get_codesharing {
	my $self = shift;
	my $list = shift;
	my $results   = [];
	my $fieldlist = join(',',@{$list});
	
	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->('populating code sharing hashes: '.$fieldlist);
	}

	eval {$results = $self->{'db'}->exec_sql("SELECT site,$fieldlist FROM org");};
      	if ($@) {
		print STDERR (caller())[3]." - $@\r\n";
	}
	
	foreach my $row (@{$results}) {
		foreach my $item (@{$list}) {
			$self->{'data'}->{$item}->{$row->{'site'}} = $row->{$item};
		}
	}

	if ($self->{trace}->{trace_on}) {
		foreach my $item (@{$list}) {	
			for my $key (keys %{$self->{$item}}) {
				$self->{trace}->{add}->(" code sharing: $key $self->{$item}->{$key}");
			}
		}
	}
}

## define the image title descriptions
## Init
##
sub get_image_descriptions {
	my $self    = shift; 
	my $results = [];

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->('populating image titles hash: ');
	}

	foreach my $site (keys %{$self->{'data'}->{'bilsites'}}){
		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->("site: $site");
		}

		eval { $results = $self->{'db'}->exec_sql(
				"SELECT id,name ".
				"FROM idx ".
				"WHERE type = 'AJ' ".
				"AND site   = $self->{'data'}->{'imgtlcs'}->{$site} ".
				"AND status ='A'");
		};	
      		if ($@) {
			print STDERR (caller())[3]." - $@\r\n";
		}
  
		for my $row (@{$results}) {
			my $name = lc($row->{'name'});
			$name =~ s/\'//g;
			$self->{'data'}->{'imgttl'}->{$site.$name} = $row->{'id'};
		}
	}

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->(join('Image titles: ',keys(%{$self->{'imgttl'}})));
	}
}

## get the doctor information  
## Init
##
sub get_doctorinfo {
	my $self    = shift; 
	my $results = [];

	$self->{trace}->{add}->('populating doctor hash:') if ($self->{trace}->{trace_on});	

	eval {$results = $self->{'db'}->exec_sql(
			"SELECT drs.num,drs.hospid,drs.first,drs.last,drs.type,drs.ordonly ".
			"FROM drs,org ".
			"WHERE org.site = drs.site"
	);};	
      	if ($@) {
		print STDERR (caller())[3]." - $@\r\n";
	}

	for my $row (@{$results}) {
		my $hospid = $row->{ 'hospid' };
		$hospid =~ s/^\s+//;
		$hospid =~ s/\s+$//;
		$self->{'data'}->{'doctors'}->{ $row->{ 'num' } }->{'name'} = $hospid . '^' . $row->{ 'last' } . '^' . $row->{ 'first' } . '^^^^';
		$self->{'data'}->{'doctors'}->{ $row->{ 'num' } }->{'type'} = $row->{ 'type' };
		if ($row->{ 'ordonly' } eq 'Y' ) {
			$self->{'data'}->{'doctors'}->{ $row->{ 'num' } }->{'type'} = 'OO';
		}
	}
 
	if ($self->{trace}->{trace_on}) {	
		$self->{trace}->{add}->('doctors hash values:');
		$self->{trace}->{write}->((caller(0))[1..3]);
	}
}

## Get alternate disposition codes 	
## Init
##
sub get_altdispocodes {
	my $self    = shift; 
	my $results = [];

	if ($self->{trace}->{trace_on}) {	
		$self->{trace}->{add}->('populating alternate dispo codes hash:');
	}

	eval {$results = $self->{'db'}->exec_sql(
			"SELECT misc,id,site ".
			"FROM idx ".
			"WHERE type='E'");
	};
      	if ($@) {
		print STDERR (caller())[3]." - $@\r\n";
	}

	for my $row (@{$results}) {
		my ($dispo_code,$misc) = split(/\|/,$row->{'misc'});
		$self->{'data'}->{'altdispocodes'}->{ $row->{ 'site' } }->{$row->{ 'id' }} = $dispo_code;
	}

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->('altdispocodes hash generated');
		$self->{trace}->{write}->((caller(0))[1..3]);
	}
}

## Build the SQL date range and status line
## build additional ranges from the array of delaymins 
##
sub _get_sqlrange {
	my $self     = shift;
	my $datetype = $self->{'options'}->{'batchselectdate'}->{'val'} || 'ibex';

	$self->{'billdatesql'} = "($datetype between '$self->{'data'}->{'logdate'}000000' and '$self->{'data'}->{'logdate'}999999')";

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->("\t".'bill delaymins[0]: '.$self->{'data'}->{'delaymins'}[0].
			"\t".'bill logdate: '.$self->{'data'}->{'logdate'}.
			"\t".'bill logtime: '.$self->{'data'}->{'logtime'}.
			"\t".'bill billdatesql: '.$self->{'billdatesql'}  	                                
		);
	}			

	my @bdst = ();
	foreach my $delaymins (@{$self->{'data'}->{'delaymins'}}){
		my $logdate  = substr( corelib::subtract_minutes($delaymins), 0, 8 );
		push(@bdst, "($datetype between '${logdate}000000' and '${logdate}999999')" );
		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->("\t".'delaymins: '.$delaymins.
				"\t".'startdate: '.${logdate}.'000000'. 
				"\t".'enddate:   '.${logdate}.'999999'                               
			);
		}			   	
	}

	if ( @bdst ) {
		$self->{'billdatesql'} = join(" OR ", @bdst);
	}
  
	$self->{'bilstatsql'} = "";

	if ($self->{'options'}->{'billstatus'}->{'val'} eq 'Y'){ 
		if ($self->{'path'} eq 'bil') {
			$self->{'bilstatsql'} = "AND (bilstatus2 <>'Y')";
		} else {
			$self->{'bilstatsql'} = "AND (bilstatus <>'Y')";
		  }
	}

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->('bill billdatesql: ',$self->{'billdatesql'});	 	  	      	  	        	
	}
}

## patients to process based on table entered 
## requires the sending of the table to read - pat or hst
## print to the 24 hour log all patients in the date range
##
sub get_batch_patients {
	my $self = shift;
	my $heap = shift;
	my $table = shift;
	my $results = [];

	eval {$results = $self->{'db'}->exec_sql(
			"SELECT ibex,site,medrec,acctnum,ssn,fname,lname ".
			"FROM $table ".
			"WHERE ( $self->{'billdatesql'} ) $self->{'bilstatsql'}");
	};
      	if ($@) {
		print STDERR (caller())[3]." - $@\r\n";
	}

	my $queuectr = 0;
	foreach my $row (@{$results}) {
		next unless($heap->{'data'}->{'bilsites'}->{$row->{'site'}});
		$heap->{'data'}->{'temp'}->{'uniqueibex'}->{$row->{'ibex'}} = 'N';
		$heap->{'data'}->{'temp'}->{'results'}->{$row->{'ibex'}}    = $row;
		$queuectr++;
	}
	return $queuectr;
}

## get each patients data 
##
sub get_patientdata {
	my $self  = shift; 
	my $ibex  = shift;
	my $results = [];
	my $table = $self->{data}->{'temp'}->{wherefound};


	$self->{'data'}->{'fields'} = {};
	my $addfields = '';
	if ($table eq 'hst') {
		$addfields = ',exitdate ';
	} elsif ($table eq 'pat') {
		$addfields = ',ward,bed ';
	}

	eval { $results = $self->{'db'}->exec_sql(
		"SELECT ibex,medrec,acctnum,fname,lname,mname,suffix,gender,race,".
		"ssn,dob,doctor,resident,complaint,age,ageunits,admitarea,admitroom,".
		"site,language,phone,person,dept,paycode,zip,unit,height,weight,".
		"attdoc,admdoc,refdoc,attid,admid,refid,exitcode,exittype".
		"$addfields".
		"FROM $table ".
		"WHERE ibex = '$ibex'");
	};	
      	if ($@) {
		print STDERR (caller())[3]." - $@\r\n";
	}
  	
	$self->{'data'}->{'temp'}->{'results'}->{$ibex} = $results->[0];

	## Need abs in case patient is inactivated
	## SQL will error if attempting to insert a 
	## negative value
	## if inactive, it will be checked at the  
	## core level where it will be noted in the 
	## log entry and processing will be skipped
	##
	my $site = abs($results->[0]->{site});

	if (exists $results->[0]->{site} && $results->[0]->{site}) {
		$self->{logger}->{siteid} = $results->[0]->{site};
		$self->{logger}->update_hl7($self->{message_id}, $self->{path},
				{'site' => $site,
				'patient_dob'     => $results->[0]->{dob},
				'patient_fname'   => $results->[0]->{fname},
				'patient_lname'   => $results->[0]->{lname},
				'patient_medrec'  => $results->[0]->{medrec},
				'patient_acctnum' => $results->[0]->{acctnum}}
		);
	}
 
	return $results;
}

## build the sitefile and patientfile formats 
##
sub build_filenames {
	my $self = shift;
	my $patdata = $self->{'data'}->{'fields'}->{'patient'};
	my $systime = corelib::timestamp();
	my $sitefileformat1 = $self->{'options'}->{'sitefile'}->{'val'};

 	$sitefileformat1 =~ s/\$\$SITEID\$\$/$self->{'data'}->{'bilsites'}->{$patdata->{'site'}}/g;
	$sitefileformat1 =~ s/\$\$LOGDATE\$\$/$self->{'data'}->{'logdate'}/g;
	$sitefileformat1 =~ s/\$\$LOGTIME\$\$/$self->{'data'}->{'logtime'}/g;
	$sitefileformat1 =~ s/\$\$SYSTIME\$\$/$systime/g;

	$self->{'data'}->{'temp'}->{'sitefileformat1'} = $sitefileformat1;
 
	## get the exitcode value only need if DISCHARGE is part of file format
	##
	my $exitcode = $self->_get_exitcode();

	my $servicedate        = substr($patdata->{'ibex'},0,8);
	my $patientfileformat1 = $self->{'options'}->{'patientfile'}->{'val'};

	$patientfileformat1 =~ s/\$\$SITEID\$\$/$self->{'data'}->{'bilsites'}->{$patdata->{'site'}}/g;
	$patientfileformat1 =~ s/\$\$SERVICEDATE\$\$/$servicedate/g;
	$patientfileformat1 =~ s/\$\$IBEX\$\$/$patdata->{'ibex'}/g;
	$patientfileformat1 =~ s/\$\$SYSTIME\$\$/$systime/g;
	$patientfileformat1 =~ s/\$\$ACCTNUM\$\$/$patdata->{'acctnum'}/g;
	$patientfileformat1 =~ s/\$\$MEDREC\$\$/$patdata->{'medrec'}/g;
	$patientfileformat1 =~ s/\$\$DISCHARGE\$\$/$exitcode/g; 

	$self->{'data'}->{'temp'}->{'patientfileformat1'} = $patientfileformat1;
}

## get the time the signature was done 
##
sub get_signaturetimes {
	my $self = shift;		
	my @doclist;
	my $results = [];

	my $patdata = $self->{'data'}->{'fields'}->{'patient'};
	
	my $doctors = ( exists $self->{'data'}->{'fields'}->{'patient'}->{'doctoriginfo'} ?
			$self->{'data'}->{'fields'}->{'patient'}->{'doctoriginfo'}	  :
			{ 'doctor'   => $patdata->{'doctor'},
			  'resident' => $patdata->{'resident'}
			} );
	
	push (@doclist, $doctors->{'doctor'}) if $doctors->{'doctor'};
	push (@doclist, $doctors->{'resident'}) if $doctors->{'resident'};
	my $usrlist = join ',', @doclist;
 	if ( $doctors->{'doctor'} || $doctors->{'resident'} ) {
		eval { $results = $self->{'db'}->exec_sql(
			"SELECT usr,trxdate ".
			"FROM trx ".
			"WHERE usr in ($usrlist) ".
			"AND service= '302' ".
			"AND ibex='$patdata->{'ibex'}'");
		};
      		if ($@) {
			print STDERR (caller())[3]." - $@\r\n";
		}

		for my $row (@{$results}) {
			if ($row->{'usr'} eq $doctors->{'doctor'}) {
				$self->{data}->{'dsigntime'} = ( substr( $row->{'trxdate'}, 8, 4 ) );
				$self->{data}->{'dsigndate'} = ( substr( $row->{'trxdate'}, 0, 8 ) );
			} elsif ($row->{'usr'} eq $doctors->{'resident'}) {
				$self->{data}->{'rsigntime'} = ( substr( $row->{'trxdate'}, 8, 4 ) );
				$self->{data}->{'rsigndate'} = ( substr( $row->{'trxdate'}, 0, 8 ) );
			}
		}
	}
}

##  doctors signature audit information
##
sub build_sigauditlist {
	my $self = shift;
	my @sigaud;
	my $results = [];
	my $patdata = $self->{'data'}->{'fields'}->{'patient'};

	eval { $results = $self->{'db'}->exec_sql(
			"SELECT usr ".
			"FROM sigaud ".
			"WHERE site= $patdata->{'site'} ".
			"AND ibex='$patdata->{'ibex'}'");
	};
      	if ($@) {
		print STDERR (caller())[3]." - $@\r\n";
	}
				   		
	for my $row (@{$results}) {
		next if($self->{'data'}->{'doctors'}->{$row->{'usr'}}->{'type'} eq 'OO');

		if ($self->{'options'}->{'siglist'}->{'val'} eq 'D' && 
		   $self->{'data'}->{'doctors'}->{$row->{'usr'}}->{'type'} ne 'D') {
			next;
		}	

		if ( $self->{'options'}->{'siglist'}->{'val'} eq 'N' && 
		     $self->{'data'}->{'doctors'}->{$row->{'usr'}}->{'type'} ne 'N') {
			next;
		}

		push @sigaud, $row->{'usr'};
	}	

	return \@sigaud;
}

## used for filename building
##
sub _get_exitcode {
	my $self = shift;
	my $patdata  = $self->{'data'}->{'fields'}->{'patient'};
	
	# Look for alternate code
	my $alternate_code =
	  $self->_get_alternate_dispo_code( $patdata->{ 'site' },
	  $patdata->{ 'exitcode' } );
	if ( defined $alternate_code ) {
	  $patdata->{ 'exitcode' } = $alternate_code;
	}
	my $exitcode = $patdata->{'exitcode'};
	
	if($self->{'options'}->{'alloweddispo'}->{'val'} gt ' ' && 
		$self->{'options'}->{'alloweddispo'}->{'val'} !~ /:v:/){
		$exitcode = 'NONE';
	}
	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->("EXITCODE value: $exitcode patcode: $patdata->{'exitcode'}");
	}

	return $exitcode;
}

## _get_alternate_dispo_code() - Returns the disposition's alternate code.  If
##                               code sharing is enabled, it will query the
##                               code sharing site if no match is found in the
##                               patient's current site.
##                               NOTE:  Because PulseCheck does not save which
##                               site the code sharing value was populated from,
##                               it assumes the code sharing site has not changed.
## parameters 2
##   1. patient's ibex
##   2. patient's dispo code
##
sub _get_alternate_dispo_code {
  my ( $self, $site, $exitcode ) = @_;

  # If the altdispocodes key is not defined
  # return undef
  if ( !defined $self->{ 'data' }->{ 'altdispocodes' } ) {
    return;
  }
  my $altdispocodes = $self->{ 'data' }->{ 'altdispocodes' };

  # Return an alternative dispo code if defined for
  # the current site. The dispo code cannot be a blank string.
  if ( defined $altdispocodes->{ $site }
    && defined $altdispocodes->{ $site }->{ $exitcode }
    && $altdispocodes->{ $site }->{ $exitcode } =~ /\S/ )
  {
    return $altdispocodes->{ $site }->{ $exitcode };
  }

  # Check to see if code sharing for Disposition is
  # enabled
  if ( defined $self->{ 'data' }->{ 'exitcs' }
    && defined $self->{ 'data' }->{ 'exitcs' }->{ $site }
    && $self->{ 'data' }->{ 'exitcs' }->{ $site } != $site )
  {

    # Set site to code sharing site
    $site = $self->{ 'data' }->{ 'exitcs' }->{ $site };

    # Return an alternative dispo code if defined for
    # the code sharing site. The dispo code cannot be a blank string.
    if ( defined $altdispocodes->{ $site }
      && defined $altdispocodes->{ $site }->{ $exitcode }
      && $altdispocodes->{ $site }->{ $exitcode } =~ /\S/ )
    {
      return $altdispocodes->{ $site }->{ $exitcode };
    }
  }

  # No valid alternative code is defined
  return;
}

## Get the insurance information for the PV1 segment 
##
sub get_insurancedata {
	my $self = shift;
	my $heap = shift;

	my (@inssegs,%segs);
	my $patdata = $self->{'data'}->{'fields'}->{'patient'};

	my @inslines = split(/:/,$self->{'options'}->{'inslines'}->{'val'});
	
	# Determine insurance filename
	# Old filename ($no_underscore) did not use an underscore to separate the site and account
	# number which could lead to false postives if the site's number was greater than one digit.
	# New filename ($underscore) uses an underscore to prevent a false postive.
	my $ins_directory = sprintf( '%slink\ins', $self->{'root'} );
	my $underscore    = sprintf( '%s\%s_%s.txt', $ins_directory, $patdata->{'site'}, $patdata->{'acctnum' } );
	my $no_underscore = sprintf( '%s\%s%s.txt', $ins_directory, $patdata->{'site'}, $patdata->{'acctnum' } );
	
	# Check first for old filename.  If no match, check using the new method with an underscore.
	# Return blank on no match
	my $ins_file =
            -e $no_underscore   ? $no_underscore
          : -e $underscore ? $underscore
          : '';

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->("open $ins_file");
	}

	foreach my $lines (@inslines){
		$segs{$lines} = 1;
	}

	if ( length($ins_file) && open( INS, $ins_file ) ) {
		while ( <INS> ) {
			chomp;
			my $LN = $_;
			my @FLDS=split(/\|/, $LN);
			if ($FLDS[0] eq 'PID') {
				my @SUBS = split(/\^/,$FLDS[11]);
				$self->{'data'}->{'fields'}->{'insurance'}->{'addr1'} = $SUBS[0]; 
				$self->{'data'}->{'fields'}->{'insurance'}->{'addr2'} = $SUBS[1]; 
				$self->{'data'}->{'fields'}->{'insurance'}->{'city'}  = $SUBS[2]; 
				$self->{'data'}->{'fields'}->{'insurance'}->{'state'} = $SUBS[3]; 
				if (! defined $patdata->{'zip'}) {
					$self->{'data'}->{'fields'}->{'insurance'}->{'zip'} =  $SUBS[4]; 
				}
			}

			if($FLDS[0] eq 'PV1'){
				$self->{'data'}->{'fields'}->{'insurance'}->{'class'} = $FLDS[2];
				$self->{'data'}->{'fields'}->{'insurance'}->{'attenddoctor'} = $FLDS[7];
				$self->{'data'}->{'fields'}->{'insurance'}->{'referdoctor'}= $FLDS[8];
				$self->{'data'}->{'fields'}->{'insurance'}->{'consultdoctor'} = $FLDS[9];
				$self->{'data'}->{'fields'}->{'patient'}->{'service'} = $FLDS[10];	
				$self->{'data'}->{'fields'}->{'insurance'}->{'ambulatorystatus'} = $FLDS[15];
				$self->{'data'}->{'fields'}->{'insurance'}->{'admitdoctor'} = $FLDS[17];
				$self->{'data'}->{'fields'}->{'insurance'}->{'type'} = $FLDS[18];	
			}

			if ( $segs{$FLDS[0]} == 1 ){
				push (@inssegs, $LN);
  			}
		}

		if (@inssegs) {
			$self->{'data'}->{'temp'}->{'chartaddons'}->{'inssegs'} = \@inssegs;   
		} else { 
			$self->{'data'}->{'temp'}->{'chartaddons'}->{'inssegs'} = [];   			
		  }
	} else {
		if ($self->{'options'}->{'gotins'}->{'val'} eq 'Y') {
			$self->{logger}->add_info($self->{message_id},'PM_18');   			
			if ($self->{trace}->{trace_on}) {
				$self->{trace}->{add}->("failure to open $ins_file");
			}
		}
	 }
}

sub get_pcp_doctors {
	my $self = shift;
	## update PCP defined in the database 	 
	my $patdata = $self->{'data'}->{'fields'}->{'patient'};	
  	my ($attdoc,$refdoc,$admdoc);
  	if ( $patdata->{'attid'} =~ /\S/ || $patdata->{'attdoc'} =~ /\S/) {
  		$attdoc = "$patdata->{'attid'}^$patdata->{'attdoc'}";
		$attdoc =~ s/\,\s*/^/;
		$self->{'data'}->{'fields'}->{'insurance'}->{'attenddoctor'} = $attdoc;
  	}

  	if ( $patdata->{'refid'} =~ /\S/ || $patdata->{'refdoc'} =~ /\S/) {
  		$refdoc = "$patdata->{'refid'}^$patdata->{'refdoc'}";
		$refdoc =~ s/\,\s*/^/;
		$self->{'data'}->{'fields'}->{'insurance'}->{'referdoctor'} = $refdoc;
  	}

  	if ( $patdata->{'admid'} =~ /\S/ || $patdata->{'admdoc'} =~ /\S/) {
  		$admdoc = "$patdata->{'admid'}^$patdata->{'admdoc'}";
		$admdoc =~ s/\,\s*/^/;
		$self->{'data'}->{'fields'}->{'insurance'}->{'admitdoctor'} = $admdoc;
  	}
	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->("attdoc ".$attdoc." refdoc ".$refdoc." admdoc ".$admdoc);
	}
}

## get the xml chart ibex5L process
##
sub get_xmlchart {
	my $self = shift;
	my $heap = shift;
        
	# Get patient's ibex number
	my $ibex = $self->{'data'}->{'fields'}->{'patient'}->{'ibex'}; 	

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->("Doing getxmlchart $ibex XML");
	}

	my $xml;

	## only need to get xml::simple object once
	##
	unless(exists $heap->{xmlsimple} && defined $heap->{xmlsimple}) {
		$heap->{xmlsimple} = new XML::Simple(KeyAttr=>[],
			ForceArray=>['image','data','entry','field_group','field','document'],
			SuppressEmpty=>'');
	}
	
	# Get XML chart for patient using ibex5l.ibx
	my $xml_file = $self->_get_xmlchart_ibex5l($heap);
	if (! defined $xml_file ) {
	  printf STDERR "[%s] Unable to retrieve patient's (%s) chart xml.\r\n",
	    corelib::errortime(), $ibex;
	  return FAILURE;
	}
	
	# Read XML chart using XML::Simple
	eval {
	  $xml = $heap->{xmlsimple}->XMLin($xml_file);
	};
	if ($@) {
	  printf STDERR "[%s] Unable to read patient's (%s) chart xml using XML::Simple: %s\r\n",
	    corelib::errortime(), $ibex, $@;
	  return FAILURE;
	}
	
	# Remove temporary XML file
	if (! unlink $xml_file) {
	   printf STDERR "[%s] Unable to delete patient's (%s) chart xml (%s): %s\r\n",
	    corelib::errortime(), $ibex, $xml_file, $!;
	  return FAILURE;
	}

	
	$self->{data}->{temp}->{xmlchart} = $xml;
	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->("xml is defined ");
	}

	if ($self->{'options'}->{'flowsht'}->{'val'} eq 'Y') { 
		if (exists $xml->{'ibex_medical_chart'}->{'flowsheet'} &&
		    ref($xml->{'ibex_medical_chart'}->{'flowsheet'}) eq 'HASH' ) {
			$self->{'data'}->{'temp'}->{'chartaddons'}->{'flowsheet'} = $self->_get_flowsheet($xml); 
		} else {
			$self->{'data'}->{'temp'}->{'chartaddons'}->{'flowsheet'} = []; 
		  }
	}

	if ($self->{'options'}->{'inst'}->{'val'} eq 'Y'){ 
		if (exists $xml->{'ibex_medical_chart'}->{'chart'} &&
		    ref($xml->{'ibex_medical_chart'}->{'chart'}) eq 'HASH' &&
		    exists $xml->{'ibex_medical_chart'}->{'chart'}->{entry}) {

			$self->{'data'}->{'temp'}->{'chartaddons'}->{'instructions'} = $self->_get_instructions($xml); 
		} else {
			$self->{'data'}->{'temp'}->{'chartaddons'}->{'instructions'} = [];
		  }
	}

	if ($self->{'options'}->{'patdocs'}->{'val'} eq 'Y') { 
		if (exists $xml->{'ibex_medical_chart'}->{'patient_documents'} &&
		    ref($xml->{'ibex_medical_chart'}->{'patient_documents'}) eq 'HASH' &&
		    exists $xml->{'ibex_medical_chart'}->{'patient_documents'}->{'document'}) {
			$self->{'data'}->{'temp'}->{'chartaddons'}->{'patdocs'} = $self->_get_patdocs($xml); 
		} else {
			$self->{'data'}->{'temp'}->{'chartaddons'}->{'patdocs'} = [];
		  }
	}

	if ($self->{'options'}->{'forms'}->{'val'} eq 'Y'){ 
		if (exists $xml->{'ibex_medical_chart'}->{'chart'} &&
		    ref($xml->{'ibex_medical_chart'}->{'chart'}) eq 'HASH' &&
		    exists $xml->{'ibex_medical_chart'}->{'chart'}->{'entry'}) { 
			$self->{'data'}->{'temp'}->{'chartaddons'}->{'forms'} = $self->_get_forms($xml); 
		} else {
			$self->{'data'}->{'temp'}->{'chartaddons'}->{'forms'} = [];
		  }
	}

	if($self->{'options'}->{'sndimg'}->{'val'} eq 'Y'){ 
		if (exists $xml->{'ibex_medical_chart'}->{'images'} &&
		    ref($xml->{'ibex_medical_chart'}->{'images'}) eq 'HASH' &&
		    exists $xml->{'ibex_medical_chart'}->{'images'}->{'image'}) { 
			$self->{'data'}->{'temp'}->{'chartaddons'}->{'images'}  = $self->_get_imagexml($xml);
		} else {
			$self->{'data'}->{'temp'}->{'chartaddons'}->{'images'} = {};
		  }
	}
	
	return SUCCESS;
}

## get the flowsheet information from xml Chart
##
sub _get_flowsheet{
	my $self = shift;
	my $xml = shift;
	my @parseln;
	my $prefix = $xml->{'ibex_medical_chart'}->{'flowsheet'}->{'entry'}; 
	foreach my $entryhash (@{$prefix}){
		my @timestamp = $entryhash->{'timestamp'}; 
		my $tyear = substr($timestamp[0],0,4);
		my $tmon  = substr($timestamp[0],4,2);
		my $tday  = substr($timestamp[0],6,2);
		my $thour = substr($timestamp[0],8,2);
		my $tmin  = substr($timestamp[0],10,2);
		my $tsec  = substr($timestamp[0],12,2);
		foreach my $typehash ( @{$entryhash->{'field_group'}} ){
			foreach my $fieldhash (@{$typehash->{'field'}}){
				my $name  = $fieldhash->{'name'};
				my $value = $fieldhash->{'value'};
				if (length($value)) {
					my $tpline= $tmon.'/'.$tday.'/'.$tyear.' '.$thour.':'.$tmin.':'.$tsec.' '.$name.' '.$value;
					push(@parseln,$tpline);
				}
			}
		}

		my $user   = $entryhash->{'user'}->{'content'};
		my $tpline = 'Entered By: '.$user;
		push(@parseln,$tpline)
	} 

	return \@parseln;

} ## end flowsheet

## get the instruction information from xml Chart
##
sub _get_instructions{
	my $self = shift;
	my $xml = shift;
	my @instructions;
	my $prefix = $xml->{'ibex_medical_chart'}->{'chart'}->{'entry'};
	foreach my $entryhash (@{$prefix}){
		my $num = $entryhash->{'num'};
		if ($num eq '17') {
			my $subsection = $entryhash->{'sub_section'}->{'content'};
			if ($subsection eq "INSTRUCTIONS") {
				my $data = $entryhash->{'data'}[0]->{'text'};
				$data =~ s/\n//g;
				push(@instructions,$data);
			}
		}
	} 

	return \@instructions;    
} ## end instructions

## get the patient documents information from xml Chart
##
sub _get_patdocs { ## consent forms
	my $self = shift;
	my $xml  = shift;
	my $patdata = $self->{'data'}->{'fields'}->{'patient'};
	my @patdocs;
	my $ctr = 0;
	my $prefix = $xml->{'ibex_medical_chart'}->{'patient_documents'}->{'document'}; 
	foreach my $sig (@{$prefix}) {
		my $encoding = $sig->{'data'}[0];
		$encoding =~ s/\x0D//g;
		$encoding =~ s/\x0A//g; 
		if($self->{'options'}->{'docformat'}->{'val'} eq 'Base64') {
			push (@patdocs,$encoding);
		} elsif ($self->{'options'}->{'docformat'}->{'val'} eq 'PDF') {
			$self->{'data'}->{'temp'}->{'patdocs'} = 1;
		  }
	}

	return \@patdocs;

} ## end patient documents

## get the forms information from xml Chart
##
sub _get_forms { 
	my $self = shift;
	my $xml = shift;
	my @forms;
	my $prefix = $xml->{'ibex_medical_chart'}->{'chart'}->{'entry'}; 
	foreach my $entryhash (@{$prefix}) {
		my $num = $entryhash->{'num'};
		my $section = $entryhash->{'section'};
		if ($num eq '20' && $section eq 'FORM') {
			my $data = $entryhash->{'data'}->[0]->{'text'};
			$data =~ s/\n//g;
			push(@forms,$data);
		}
	}  

	return \@forms;

} ## end forms 

## get the images information from xml Chart
##
sub _get_imagexml {
	my $self = shift;
	my $xml  = shift;

	my ($ipath,%images);
	my $prefix = $xml->{'ibex_medical_chart'}->{'images'}->{'image'}; 

	foreach my $imagehash (@{$prefix}){
		my $los      = $imagehash->{'id'};
		my $desc     = $imagehash->{'name'};
		my $page     = $imagehash->{'page'};
		my $ipath    = $imagehash->{'path'};
		my $encoding = $imagehash->{'content'};
		$ipath =~ s/\\\\/\\/g; 
		$images{$ipath.'|'.$los.'|'.$page.'|'.$desc} = $encoding;
	}

	return \%images;	
}

## get the chart data -- 4h
##
sub get_chart {
	my $self = shift;
	my $heap = shift;

	my (@prtchart,$billtocode,$ubs_obj); 	
	$self->{data}->{temp}->{prtchart} = [];

	my $ibex       = $heap->{'data'}->{'temp'}->{'currentibex'};
	my $patdata    = $self->{'data'}->{'fields'}->{'patient'};
	my $queuefile  = $heap->{queuelist}->{queue}.$IBEX::DIR.$patdata->{'ibex'};
	my $nct_chart  = IBEX::EMR->new($patdata->{'site'}, $patdata->{'ibex'});
 
	if (exists $heap->{'options'}->{'lynx'}) {
		$billtocode = $self->{'siteconf'}->{'gotecode'};
		if ($self->{'siteconf'}->{'gotecode'} ne 'N') {
			$ubs_obj = BillStatus->new($heap);
		}
	}

	if ( $nct_chart ) {  	
 
		return unless($self->_create_chart_file($heap));

		my $prtfile = $heap->{'data'}->{'temp'}->{'prtfile'};
	
		unless(-e $prtfile) {
			$self->{logger}->add_info($self->{message_id},'PE_50',"$!");   			    			      	
			corelib::remove_file($queuefile);
	
			if (exists $heap->{'options'}->{'lynx'}) {
	  			if ($self->{'siteconf'}->{'gotecode'} ne 'N' &&
	  				$self->{'options'}->{unqueuetype}->{'val'} eq 'chart') {
	  				$ubs_obj->update_billstatus($heap,'OTH',$patdata->{'ibex'},$patdata->{'site'},$billtocode,$patdata->{'acctnum'});  
	  			}
	  		}

			if ($self->{trace}->{trace_on}) {
				$self->{trace}->{add}->('returned error ibex4h '.
							 $!. " for ibex $ibex"
				);
			}

			return;
		}

		## chart postscript file
		##
		if ($self->{'options'}->{'outfmt'}->{'val'} =~ /(postscript|pdf|tiff)/i && 
		    $self->{'options'}->{'protocol'}->{'val'} ne 'SOCKET') {
			return;
		}

		## for ascii, text file and HL7 socket connection we proceed
		##
		unless(open( TMP, $prtfile )) {
			$self->{logger}->add_info($self->{message_id},'PE_39',"CHART: $prtfile");	        	      	     	
			corelib::remove_file($queuefile);
			return;
		}

		@prtchart = <TMP>;
		close TMP;

		unless (scalar(@prtchart)) {
			$self->{logger}->add_info($self->{message_id},'PE_25');	        	      	     	     	
			corelib::remove_file($queuefile);

			if (exists $heap->{'options'}->{'lynx'}) {
				if ($self->{'siteconf'}->{'gotecode'} ne 'N' &&     	
				    $self->{'options'}->{unqueuetype}->{'val'} eq 'chart') {
					$ubs_obj->update_billstatus($heap,'OTH',$patdata->{'ibex'},$patdata->{'site'},$billtocode,$patdata->{'acctnum'});  
				}
			}

			return;
		}

	} else {
		## if no 3.0 chart, stop processing
		##
		$self->{logger}->add_info($self->{message_id},'PE_11',"3.0 Chart");	        	      	
		corelib::remove_file($queuefile);
		if (exists $heap->{'options'}->{'lynx'}) {
  			if ($self->{'siteconf'}->{'gotecode'} ne 'N' &&    
				$self->{'options'}->{unqueuetype}->{'val'} eq 'chart') {
				$ubs_obj->update_billstatus($heap,'OTH',$patdata->{'ibex'},$patdata->{'site'},$billtocode,$patdata->{'acctnum'});  
  			}
		}

		return;
	  }

	$self->{data}->{temp}->{prtchart} = \@prtchart;

	return;
}

sub process_options {
	my $self = shift;
	my $heap = shift;
	my $path = $heap->{paths};
	my $results = [];

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->('PROCESS OPTIONS FOR : '.$self->{__PACKAGE__}."\n");
	}


	for my $opt (keys %{$self->{options}} ) {
		next if (ref($self->{options}->{$opt}) ne 'HASH'); 

		if ($self->{'code'} eq 'bil' || $self->{'code'} eq 'txt') {			
			if ( $opt =~ /^s(\d+)$/ && $self->{options}->{$opt}->{'val'} gt '' ) {
				$self->{'data'}->{bilsites}->{$1} = $self->{options}->{$opt}->{'val'};
  			}
		}		  	  			
	}

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->("PROCESS SITE INFO FOR $heap->{'code'}\n");
	}

	## LOAD ALL SITE INFO
	## loads all site information for the columns
	## from the org table for all sites
	##
	my $site_columns = join(',',qw( site mailroot smtpserver smtpport gotecode gotchg gotbil gothie gottxt name status ));			

	eval { $results = $self->{'db'}->exec_sql("SELECT DISTINCT $site_columns FROM org"); };

	if ($@) {
		print STDERR (caller(0))[3]."$@\r\n";
	}
	for my $siteinfo (@{$results}) {
		next if exists $self->{'siteconfall'}->{$siteinfo->{'site'}};
		$self->{'siteconfall'}->{$siteinfo->{'site'}} = $siteinfo; 
	}

	if ( $self->{trace}->{trace_on} && scalar(keys %{$self->{siteconfall}}) ) {
		$self->{trace}->{add}->("SITECONFALL SETTINGS for $heap->{'code'}");
		for my $site (keys %{$self->{siteconfall}}) {	
			$self->{trace}->{add}->("\tDisplaying site: $site");
			for my $col (keys %{$self->{siteconfall}->{$site}}) {	
				$self->{trace}->{add}->( "\t\tCOLUMN: $col \t VALUE: $self->{siteconfall}->{$site}->{$col}");
			}
		}
	}

	return;
}

## get the CPT codes to process
## used by hl7_charge.pm
##
sub get_cptcodes {
	my $self = shift;
	my $heap = shift;
	my $results = [];
	my $patdata = $self->{'data'}->{'fields'}->{'patient'};	

	my $service = "AND service = '220'";

	## only done for Lynx ecode site
	##
	if (exists $heap->{'options'}->{'lynx'}) {
		if ($self->{'siteconf'}->{'gotecode'} ne 'N' &&
		    $self->{'siteconf'}->{'gotecode'} ne 'F') {
  			$service = "AND (service = '220' or ( service = '210' and billto = 'P'))" 
		}
	}

	eval { $results = $self->{'db'}->exec_sql(
		"SELECT trx.service,trx.alienkey,trx.name,trx.qty,trx.dept,trx.losecs,".
		"trx.trxdate,trx.sysdate,trx.ibex, trx.cpt,svc.billto,svc.code ".
		"FROM trx ".
		"LEFT OUTER JOIN svc ON ".
		"svc.code=trx.alienkey ".
		"AND svc.site=$self->{'data'}->{'svccs'}->{$patdata->{'site'}} ".			
		"WHERE trx.status='A' ".
		"$service ".
		"AND trx.type='Q' ".
		"AND trx.ibex='$patdata->{'ibex'}'");
	};
      	if ($@) {
		print STDERR (caller())[3]." - $@\r\n";
	}

	my $pr1ctr = 0;
	my $ftctr  = $self->{data}->{temp}->{ftctrin};

	$self->{data}->{temp}->{cptcodesctr} = 0;
	if ( scalar(@{$results}) && scalar(keys %{$results->[0]})) {
		$self->{data}->{temp}->{cptcodesctr} = scalar(@{$results});
	}
	
	my $greet_time = $self->get_greet_time($patdata->{'site'}, $patdata->{'ibex'} );

	foreach my $row (@{$results}) {
	  
		# Add greet_time to results
		$row->{ GREET_TIME() } = $greet_time;
		
		if ($self->{'options'}->{'PR1segment'}->{'val'} eq 'Y') {
			$pr1ctr++;
			$self->{'data'}->{'fields'}->{'procedure'}->[$pr1ctr]->{'setid'} = $pr1ctr;
			$self->{'data'}->{'fields'}->{'procedure'}->[$pr1ctr]->{'practitioner'} = $self->{'data'}->{'doctors'}->{$patdata->{'doctor'}}->{'name'};
			if (length($row->{'cpt'}) >= 7) {	
				$self->{'data'}->{'fields'}->{'procedure'}->[$pr1ctr]->{'codemodifier'} = substr($row->{'cpt'},5,2) || '';
			}
			
			# If procedure is linked to diagnosis, send diagnosis information
			if ( exists $self->{ 'data' }->{ 'temp' }->{ 'linkedicds' }->{ $row->{ 'losecs' } } ) {
			    my $linked = $self->{ 'data' }->{ 'temp' }->{ 'linkedicds' }->{ $row->{ 'losecs' } };
			    $self->{'data'}->{'fields'}->{'procedure'}->[$pr1ctr]->{ 'diagnosis_code' } = $linked->{ 'code' };	
			    $self->{'data'}->{'fields'}->{'procedure'}->[$pr1ctr]->{ 'diagnosis_code_name' } = $linked->{ 'name' };	
			    $self->{'data'}->{'fields'}->{'procedure'}->[$pr1ctr]->{ 'diagnosis_code_type' } = $linked->{ 'code_type' };			
			}
			
			# Because the mapping field for the date of service is @procedure.trxdate, we
			# need to overwrite the trxdate value with the date of service which may 
			# be a value other than trxdate. The value will be truncated to
		        # 12 charactes to remain backwards compatible.  In previous version, we
		        # were sending trxdate which had a format of YYYYMMDDHHMM.
			$row->{ 'trxdate' } = substr( $self->get_date_of_service($heap, 'pr1_dos', $row), 0, 12);
	
			foreach my $key (keys %{$row} ) {
				$self->{'data'}->{fields}->{'procedure'}->[$pr1ctr]->{$key} = $row->{$key};
			}
		      
		} else {
			$ftctr++;
			foreach my $key (keys %{$row} ) {
				$self->{'data'}->{fields}->{'transaction'}->[$ftctr]->{$key} = $row->{$key};
			}
			
			$self->{'data'}->{fields}->{'transaction'}->[$ftctr]->{'setid'}           = $ftctr;
			
			# Get date of service for charges (FT1).  The value will be truncated to
			# 8 charactes to remain backwards compatible.  In previous versions, 
			# we were sending just the YYYYMMDD.
			$self->{'data'}->{fields}->{'transaction'}->[$ftctr]->{'transactiondate'} = substr( $self->get_date_of_service($heap, 'ft1_dos', $row) ,0,8); 
			
			$self->{'data'}->{fields}->{'transaction'}->[$ftctr]->{'transactiontype'} = $self->{'options'}->{'cptflag'}->{'val'};   	 
			$self->{'data'}->{fields}->{'transaction'}->[$ftctr]->{'orderedbycode'}   = $self->{'data'}->{'doctors'}->{$patdata->{'doctor'}}->{'name'};
			$self->{'data'}->{fields}->{'transaction'}->[$ftctr]->{'modifier'}        = substr($row->{'cpt'},5,2);
			
			# Set Primary Diagnosis
			if (defined $self->{ 'data' }->{ 'temp' }->{ 'primary_diagnosis' } ) {
			    $self->{ 'data' }->{ 'fields' }->{ 'transaction' }->[ $ftctr ]->{ 'diagnosis_code' } = $self->{ 'data' }->{ 'temp' }->{ 'primary_diagnosis' }->{ 'code' };	
			    $self->{ 'data' }->{ 'fields' }->{ 'transaction' }->[ $ftctr ]->{ 'diagnosis_code_name' } = $self->{ 'data' }->{ 'temp' }->{ 'primary_diagnosis' }->{ 'name' };	
			    $self->{ 'data' }->{ 'fields' }->{ 'transaction' }->[ $ftctr ]->{ 'diagnosis_code_type' } = $self->{ 'data' }->{ 'temp' }->{ 'primary_diagnosis' }->{ 'code_type' };		
			}
			
		  }

		if ($heap->{'code'} eq 'bil') {
			push(@{$self->{'data'}->{'temp'}->{'lstay'}},$row->{'losecs'});
		}

		$self->{'data'}->{'temp'}->{'discpts'} = $row->{'alienkey'}.','.$self->{'data'}->{'temp'}->{'discpts'};
		$self->{'data'}->{'temp'}->{'discpts'} =~ s/\,+$//;
		$self->{'data'}->{'temp'}->{'counts'}->{$self->{'options'}->{'cptflag'}->{'val'}}++;	
	}

	$self->{data}->{temp}->{ftctrin} = $ftctr;

	return;
}

## get the SVC codes to process
## used by hl7_charge.pm
##
sub get_svccodes {
	my $self    = shift; 
	my $heap    = shift;
	my $results = [];
	my %send_once;
	my %sent_charges; 	
	my $patdata = $self->{'data'}->{'fields'}->{'patient'};
	my $ftctr   = $self->{data}->{temp}->{ftctrin};
	
	## Find all services that are only sent once per visit
	##
	eval { $results = $self->{'db'}->exec_sql(
		"SELECT code,site ".
		"FROM svc ".
		"WHERE pervisit = 'Y' ".
		"AND site = $self->{'data'}->{'svccs'}->{$patdata->{'site'}}");
	};
      	if ($@) {
		print STDERR (caller())[3]." - $@\r\n";
	}

	foreach my $row (@{$results}) {    	    
		$send_once{$row->{'code'}}++;	
	}
 	
	## Find all transactions that have already been sent
	##
	eval { $results = $self->{'db'}->exec_sql(
		"SELECT alienkey ".
		"FROM trx ".
		"WHERE site  = $patdata->{'site'} ".
		"AND ibex    = '$patdata->{'ibex'}' ".
		"AND type    = 'Q' ".
		"AND service = 210 ".
		"AND face    = 'S' ".
		"AND status  = 'S' ".
		"AND (cr <> 'R' and cr <> 'Y')");
	};
      	if ($@) {
		print STDERR (caller())[3]." - $@\r\n";
	}

	foreach my $row (@{$results}) {    	    
		$sent_charges{$row->{'alienkey'}}++;
	}
    
	## add billto information
	##
	my $billto = '';
	if ($heap->{'code'} eq 'bil' ){
		my $billto_option = $self->{'options'}->{'billtocharges'}->{'val'};
		if (exists $heap->{'options'}->{'lynx'}) {
  			if ($self->{'siteconf'}->{'gotecode'} ne 'N') {
				$billto_option = $self->{'siteconf'}->{'gotecode'};				
  			} 
		}

		if ($billto_option eq 'F') {
			$billto = "AND svc.billto NOT IN ('P')";
		} elsif ($billto_option eq 'P') {
			$billto = "AND svc.billto IN ('P')"; 
		} 
	} 

	## find the services to send
	## unique charges accumulated to see 
	## which trx can not be resent
	##
	my %unique_charges;
	eval { $results = $self->{'db'}->exec_sql(
		"SELECT trx.name,trx.face,trx.trxdate,trx.sysdate,trx.ibex,trx.usr,trx.qty,".
		"trx.tid as dept,trx.alienkey,trx.losecs,trx.cr,".
		"svc.amt,svc.cptmods,trx.cpt,trx.service,svc.pervisit,svc.billto ".
		"FROM trx ".
		"LEFT OUTER JOIN svc ON ".
		"svc.code=trx.alienkey ".
		"AND svc.site=$self->{'data'}->{'svccs'}->{$patdata->{'site'}} ".
		"WHERE trx.site=$patdata->{'site'} ".
		"AND trx.ibex='$patdata->{'ibex'}' ".
		"$billto ".
		"AND trx.type='Q' ".
		"AND trx.service IN ('210') ".
		"AND svc.pervisit <> 'Z' ".		
		"AND (trx.face = 'S' OR trx.face IS NULL OR trx.face <= ' ') ".
		"AND trx.status='A' ".
		"AND trx.alienkey NOT LIKE 'PT%'");	
	};
      	if ($@) {
		print STDERR (caller())[3]." - $@\r\n";
	}

	$self->{data}->{temp}->{svccodesctr} = 0;
	if ( scalar(@{$results}) && scalar(keys %{$results->[0]})) {
		$self->{data}->{temp}->{svccodesctr} = scalar(@{$results});
	}
	
	my $greet_time = $self->get_greet_time($patdata->{'site'}, $patdata->{'ibex'} );

	foreach my $row (@{$results}) {    	        
		if($row->{'pervisit'} eq 'Z'){ 
			next; 
		}
		
		# Add greet_time to results
		$row->{ GREET_TIME() } = $greet_time;
		
		if( $row->{'cr'} eq 'Y'){
			$self->{'data'}->{'billing'}->{'flag'} = $self->{'options'}->{'creditflag'}->{'val'};
  			$self->{'data'}->{'temp'}->{'discredits'} = $row->{'alienkey'}.','.$self->{'data'}->{'temp'}->{'discredits'};
  			$self->{'data'}->{'temp'}->{'discredits'} =~ s/\,+$//;
		} else {
			$self->{'data'}->{'billing'}->{'flag'} = $self->{'options'}->{'chargeflag'}->{'val'};
			$self->{'data'}->{'temp'}->{'discharges'} = $row->{'alienkey'}.','.$self->{'data'}->{'temp'}->{'discharges'};
			$self->{'data'}->{'temp'}->{'discharges'} =~ s/\,+$//;
		}		
		## check if charge should only be sent 1 time
		if ($sent_charges{$row->{'alienkey'}} && 
		    $send_once{$row->{'alienkey'}}    && 
		    $self->{'data'}->{'billing'}->{'flag'} eq $self->{'options'}->{'chargeflag'}->{'val'} ) {
			$heap->{logger}->add_info($self->{message_id},'PM_12',"$row->{'name'} ($row->{'alienkey'})");   			
			if ($self->{trace}->{trace_on}) {
				$self->{trace}->{add}->("$row->{'name'} ($row->{'alienkey'}) has already been sent for patient $self->{'data'}->{'namedis'} medrec # $patdata->{'medrec'} acct # $patdata->{'acctnum'}");
			}
			$unique_charges{$row->{'alienkey'}}++;
			$self->{data}->{temp}->{svccodesctr}--;
			next;
		}

		$ftctr++;    
		$self->{'data'}->{'fields'}->{'transaction'}->[$ftctr]->{'setid'}           = $ftctr;
		
		# Get date of service for charges (FT1).  The value will be truncated to
		# 8 charactes to remain backwards compatible.  In previous versions, 
		# we were sending just the YYYYMMDD.
		$self->{'data'}->{'fields'}->{'transaction'}->[$ftctr]->{'transactiondate'} = substr( $self->get_date_of_service($heap, 'ft1_dos', $row) ,0,8); 	  
 		
		$self->{'data'}->{'fields'}->{'transaction'}->[$ftctr]->{'orderedbycode'}   = $self->{'data'}->{'doctors'}->{$patdata->{'doctor'}}->{'name'}; 
 		$self->{'data'}->{'fields'}->{'transaction'}->[$ftctr]->{'modifier'}        = substr($row->{'cpt'},5,2);
		
		# If procedure is linked to diagnosis, send diagnosis information
		if ( exists $self->{ 'data' }->{ 'temp' }->{ 'linkedicds' }->{ $row->{ 'losecs' } } ) {
		    my $linked = $self->{ 'data' }->{ 'temp' }->{ 'linkedicds' }->{ $row->{ 'losecs' } };
		    $self->{'data'}->{'fields'}->{'transaction'}->[$ftctr]->{ 'diagnosis_code' } = $linked->{ 'code' };	
		    $self->{'data'}->{'fields'}->{'transaction'}->[$ftctr]->{ 'diagnosis_code_name' } = $linked->{ 'name' };	
		    $self->{'data'}->{'fields'}->{'transaction'}->[$ftctr]->{ 'diagnosis_code_type' } = $linked->{ 'code_type' };			
		}
		
		foreach my $key (keys %{$row} ) {
			$self->{'data'}->{'fields'}->{'transaction'}->[$ftctr]->{$key} = $row->{$key};
		}		

		my $billtoval = $row->{'billto'} eq 'P' ? 'P' : 'F';
		$self->{'data'}->{'fields'}->{'transaction'}->[$ftctr]->{'descriptionalt'} = $billtoval;        
		## my $ORDDESC  = $row->{'name'}; ## not used	    		       		        	
		## my $ALIENKEY = $row->{'alienkey'}; ## not used

		if(length($row->{'cpt'}) >= 5){
			$self->{'data'}->{'fields'}->{'transaction'}->[$ftctr]->{'procedurecode'} = substr($row->{'cpt'},0,5) || $row->{'cpt'};
		}

		if(length($row->{'cpt'}) >= 7){	
			$self->{'data'}->{'fields'}->{'transaction'}->[$ftctr]->{'modifier'} = substr($row->{'cpt'},5,2) || '';
		}     		

		if ( $self->{'data'}->{'fields'}->{'transaction'}->[$ftctr]->{'qty'} < 1 ) { 
			$self->{'data'}->{'fields'}->{'transaction'}->[$ftctr]->{'qty'} = 1; 
		}

		$self->{'data'}->{'fields'}->{'transaction'}->[$ftctr]->{'transactiontype'} = $self->{'data'}->{'billing'}->{'flag'};    	
		$self->{'data'}->{'temp'}->{'counts'}->{$self->{'data'}->{'billing'}->{'flag'}}++;

		## ADD facility charges
		##
		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->("DOOBXBILL sendsvc SENT TO buildhl7: CNTR: $ftctr type = $self->{'data'}->{'billing'}->{'flag'}");
		}
	         
		$sent_charges{$row->{'alienkey'}}++;

		push(@{$self->{'data'}->{'temp'}->{'lstay'}},$row->{'losecs'});   
	}
	
	$self->{data}->{temp}->{ftctrin} = $ftctr;

	return; 
}

sub get_msh {
	my $self = shift;
	my $heap = shift;

	my $systime    = corelib::timestamp();
	my $patdata    = $self->{'data'}->{'fields'}->{'patient'};
	my $datafields = $self->{'data'}->{'fields'};
	my ($sendfacility,$receivefacility);

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->("CORE Build MSH DATA HASH");
	}

	if ($heap->{code} eq 'bil') {
		$receivefacility = $sendfacility = $self->{'data'}->{'bilsites'}->{$patdata->{'site'}};
		$datafields->{'patient'}->{'admitdatetime'}     = $patdata->{'ibex'};  
		$datafields->{'patient'}->{'servicingfacility'} = $self->{'data'}->{'bilsites'}->{$patdata->{'site'}};
	} elsif ($heap->{code} eq 'txt') {
		$receivefacility = $sendfacility = $self->{'data'}->{'bilsites'}->{$patdata->{'site'}};
		$datafields->{'event'}->{'recorddatetime'}  = $systime;
	}
	
	$datafields->{'message'}->{'sendfacility'}    = $sendfacility;
	$datafields->{'message'}->{'encodechars'}     = '^~\&';
	$datafields->{'message'}->{'receivefacility'} = $receivefacility;
	$datafields->{'message'}->{'controlid'}       = $patdata->{'ibex'};
	$datafields->{'message'}->{'datetime'}        = $systime;  
	$datafields->{'message'}->{'sequencenumber'}  = 1;

	if (exists $heap->{'options'}->{'lynx'} ) {
		my $epochtime = time();
		$datafields->{'message'}->{'controlid'} .= ($epochtime + $heap->{'lynxcontrolid'}->{'counter'});
		$heap->{'lynxcontrolid'}->{'counter'}++;
	}

	my $ctr = 0;
	my $segments = $heap->{'map rules'}->{$heap->{'path'}}->{'MSH'};
	foreach (@{$segments} ) {
		my $default = $segments->[$ctr]->{'default'}->{'val'};
		my $tofield = $segments->[$ctr]->{'to'}->{'field'}; 
		if ($tofield eq 'message.type') {
			$datafields->{'message'}->{'type'}  = $default;
		}
		if ($tofield eq 'message.event') {
			$datafields->{'message'}->{'event'} = $default;
		}    
		if ($tofield eq 'message.continuation') {
			$datafields->{'message'}->{'continuation'} = $default;
		} 
		if ($tofield eq 'message.receivefacility') {
			$datafields->{'message'}->{'receivefacility'} = ($default ? $default : $receivefacility);
		}   
		$ctr++;
	}

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->("END $heap->{code} GET MSH -- ");
		$self->{trace}->{write}->((caller(0))[1..3]);
	}	  

	## initialize temp arrays and key/value pairs ##
	## not needed by txt only pro, fac and ecode
	##
	unless($heap->{code} eq 'txt') {
		## Used for updating codes in trx table
		##
		$self->{'data'}->{'temp'}->{'lstay'}   = [];

		## Used to store the primary diagnosis 
		## Will be sent as part of a FT1 segement
		##
		$self->{'data'}->{'temp'}->{'primary_diagnosis'} = undef;

		## Variables for svc code build
		##
		$self->{'data'}->{'temp'}->{'discredits'} = '';
		$self->{'data'}->{'temp'}->{'discharges'} = '';

		## Variables for cpt and icd9 codes build
		##
		$self->{'data'}->{'temp'}->{'discpts'}    = '';

		## Used at format level for start and end point of
		## arrays being printed 
		##
		$self->{'data'}->{'temp'}->{'ftctrin'}    =  0;
		$self->{'data'}->{'temp'}->{'ftctrout'}   =  0;

		$self->{'data'}->{'temp'}->{'linkedicds'} = {};

		## Initialize counters
		## used with variables above discredits, discharges, discpts
		## 
		foreach my $flag ('chargeflag','creditflag','cptflag','icdflag') {
			if (exists $self->{'options'}->{$flag}) {
				$self->{'data'}->{'temp'}->{'counts'}->{$self->{'options'}->{$flag}->{'val'}} = 0;
			}
		}
	}

	return;
}

## used by hl7charge.pm and lynx_outbound
##
sub get_lynxpat {
	my $self = shift;
	my $heap = shift;
	my $results = [];
	my $patdata = $self->{'data'}->{'fields'}->{'patient'};
	my $ibex = $patdata->{'ibex'};
	my $site = $patdata->{'site'};
	my $buf;

	eval { $results = $self->{'db'}->exec_sql(
			"SELECT * ".
  			"FROM lynx_pat ".
			"WHERE ibex = '$ibex' ".
			"AND site = '$site' ".
			"ORDER BY trxdate DESC");
	};
      	if ($@) {
		print STDERR (caller())[3]." - $@\r\n";
	}

	my $lynxpatdata = $results->[0];
	$self->{'data'}->{'fields'}->{'lynxpat'} = [];

	if ($lynxpatdata->{'ibex'} gt '') { 
		my $ctr = 1;
    		for my $key (keys %{$lynxpatdata} ) {     	
			$self->{'data'}->{'fields'}->{'lynxpat'}->[$ctr]->{$key} = $lynxpatdata->{$key};
			if ($key eq 'usr') {  	
				my $code = $lynxpatdata->{$key};
				$self->{'data'}->{'fields'}->{'lynxpat'}->[$ctr]->{'user'} = 
				$self->{'data'}->{'doctors'}->{$code}->{'name'};        	
			}
		}
	
		$self->{'data'}->{'fields'}->{'lynxpat'}->[$ctr]->{'setid'} = $ctr;
	}

	return;     		
}

## The 24 hour log gets
## built regardless of patients being in the bil queue
## and if there are results returned from Qbuild
## For future revisions it may be better to create a child
## session that handles special processing like this
##
sub process_24hourlog {
	my $self = shift;
	my $heap = shift;
	my %other_data;

	## builds sql statement
	## $self->{bilstatsql}
	##
	$self->_get_sqlrange(); ## libcore02

	my $queuectr = $self->get_batch_patients($heap,'hst') || 0;
	$heap->{logger}->add_info($heap->{outbound_title},'PM_1',"$queuectr") if $queuectr;					

	## no option batchselectdate defined
	##
	if($heap->{'options'}->{'incpat'}->{'val'} eq 'Y') {
		if ($heap->{'options'}->{'batchselectdate'}->{'val'} eq 'ibex') {
			$queuectr += $self->get_batch_patients($heap,'pat');
			$heap->{logger}->add_info($heap->{outbound_title},'PM_9',"$queuectr") if $queuectr;
		} else {
			my $type = $heap->{'options'}->{'batchselectdate'}->{'val'};
			$heap->{logger}->add_info($heap->{outbound_title},'PM_15',$type);	
		  }
	}

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{write}->((caller(0))[1..3]);
	}
	
	return $queuectr;
}

## _create_chart_file() - Creates a Postscript chart file for the current patient 
##                        using ibex4h.mpex.
##                        NOTE: This version only supports postscript/pdf as an output option.
##                        Text/ASCII support has been removed because ecode/lynx only uses PDF
##                        output and does not accept Test/ASCII input.
##                        
## parameters 1
##   1. POE heap 
## 
## return: boolean (SUCCESS:1 or FAILURE:0)
##
sub _create_chart_file {
  my ($self, $heap)   = @_;
  
  # _create_chart_file only supports output as a postscript/pdf files.
  if ( $heap->{'options'}->{'outfmt'}->{'val'} ne 'pdf' ) {
   printf STDERR "[%s] Unable to create chart file. The format (%s) is not supported.\r\n",
      corelib::errortime(), $heap->{'options'}->{'outfmt'}->{'val'};
    return FAILURE;	
  }

  # Current Patient's ibex and site ID
  my $ibex = $heap->{'data'}->{'temp'}->{'currentibex'};
  my $site = $heap->{'data'}->{'temp'}->{'results'}->{$ibex}->{'site'};
	
  # File paths (ibex root, ibex4h.mpex)
  my $root    =  sprintf ('%s\root', File::Spec->canonpath( $heap->{'paths'}->{ 'local_root' } ) );
  my $ibex4h  =  sprintf ('%s\ibex4h.mpex', $root);
  
  # Verify ibex root exists
  if (! -d $root ) {
    printf STDERR "[%s] Unable to create chart file. IBEX root (%s) does not exist.\r\n",
      corelib::errortime(), $root;
    return FAILURE;	
  }
   
  # Verify ibex4h exists
  if (! -e $ibex4h ) {
    printf STDERR "[%s] Unable to create chart file. ibex4h.mpex (%s) does not exist.\r\n",
      corelib::errortime(), $ibex4h;
    return FAILURE;
  }
  
  # Create temp filename
  my $temporary_directory = File::Spec->canonpath($heap->{queuelist}->{tempdir});
  if (! -d $temporary_directory ) {
    printf STDERR "[%s] Unable to create chart file. Temporary directory (%s) does not exist.\r\n",
      corelib::errortime(), $temporary_directory;
    return FAILURE;	
  }
  my $filename = sprintf ('%s\%s_ibex4h.ps', $temporary_directory, $ibex);
  $heap->{'data'}->{'temp'}->{'prtfile'} = $filename;
  
  # Get Chart View interface
  my $chartview = 'i';
  if (defined $heap->{'options'}->{'chartview'} &&
      defined $heap->{'options'}->{'chartview'}->{'val'}
  ) {
    $chartview = $heap->{'options'}->{'chartview'}->{'val'};
  }
  
  # Create ibex4h parameter string
  # The parameter string is a query string (param1=value1&param2=value2, etc..)
  # w           - Output type
  # p           - ibex number
  # if_ps       - Output type (1 - Postscript, 0 - Text/ASCII)
  # line_length - Maximum line length
  my $parameters = sprintf ('w=B&if_ps=1&p=%s&line_length=%s&interface=%s',$ibex,
    IBEX::EMR::Print::Font_constants::PS_LINE_LENGTH(), $chartview);

  # Create command
  # perl -I[ibex root] [ibexh4h.mpex] [parameter list] [ibex root] [site] [output file]
  # Example:
  # perl -Ic:\ibex\root c:\ibex\root\ibex4h.mpex "w=B&if_ps=1&p=201201010101&line_length=72" c:\ibex\root 1 c:\temp\201201010101_ibex4h.ps
  my $command =  sprintf('%s -I%s %s "%s" %s %s %s',
    $Config{'perlpath'} ,$root, $ibex4h, $parameters, $root, $site, File::Spec->canonpath($filename) );
  
  # Run command
  if (my $error_code = system($command)) {
    printf STDERR "[%s] Unable to create chart file. Command (%s) returned an error code.\r\n",
      corelib::errortime(), $command, $error_code;
    return FAILURE;
  }
   
  return SUCCESS;
	
}

## parameters - 2
##    1. object
##    2. hash ref ( hospital site information )
##
## returns - array ref
##  - each index is a ascii text tripple underscore '___' delimited string
##
sub get_hie_patient_list {
  my ( $self, %args ) = @_;

  ## Hash of all site configuration settings
  ##
  my $siteconf = $args{'site_config'};

  my $tmp       = [];
  my $results   = [];
  my $separator = '___';
  my $site_string;

  if ($self->{trace}->{trace_on}) {
    $self->{trace}->{add}->('libcore02 get_hie_patient_list()');
  }

  for my $site ( sort keys %{ $siteconf } ) {
    if ( $siteconf->{$site}->{'status'} eq 'A' && $siteconf->{$site}->{'gothie'} eq 'Y' ) {
      $site_string .= "'".$site."',";
    }
  }

  $site_string =~ s/\,$//;

  ## No active sites enabled return empty array ref
  ##
  unless( $site_string =~ /\S/ ) {
    print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::get_hie_patient_list() - No gothie enabled active sites found\r\n";
    return $tmp;
  }

  eval { $results = $self->{'db'}->exec_sql(
    "SELECT site,acctnum,medrec,fname,lname,person,ibex FROM pat WHERE site in ( $site_string )");
  };

  if ($@) {
    print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::get_hie_patient_list() -- $@\r\n";
  }

  for my $row ( @{ $results } ) {
    ## person id needed for HIE requests and posts
    ##
    my $error;

    ## must have site,acctnum and person to do HIE query
    ##
    for my $key (qw( site acctnum person )) {
      unless( exists $row->{$key} && $row->{$key} =~ /\S/ ) {
        $error = 1;
      	if ( $self->{trace}->{trace_on} ) {
          print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::get_hie_patient_list() - HIE error unable to refresh ibex $row->{'ibex'} missing $key value\r\n";
        }
        last;
      }
    }

    my ( $filestring, $missingdata );
    unless( $error ) {
      for my $key (qw( site acctnum medrec fname lname person )) {
        unless( exists $row->{$key} && $row->{$key} =~ /\S/ ) {
          $missingdata .= $key.',';
        }
        $filestring .= $row->{$key}.$separator;
      }

      $filestring =~ s/\_+$//;
      push @{ $tmp }, $filestring;

      if ( $self->{trace}->{trace_on} ) {
        if ( $missingdata ) {
          print STDERR '['.corelib::errortime().'] '.__PACKAGE__."::get_hie_patient_list() - Error missing data for hie refresh data string $filestring\r\n";
        }
        $self->{trace}->{add}->( "\t- personID: $row->{'person'} Site: $row->{'site'} Ibex: $row->{'ibex'}" );
      }
    }
  }

  return $tmp;
}

#=== FUNCTION =============================================
#         NAME: get_icdcodes
#  DESCRIPTION: Populates primary diagnosis and if
#               option "Include diagnosis codes ( icd )" is Y
#               the diagnosis hashref
#               $self->{'data'}->{'fields'}->{'diagnosis'}
#               with the patient's diagnoses
#      RETURNS: nothing
#   PARAMETERS: $self - current object which contains the
#                 options hashref
#==========================================================
sub get_icdcodes {
  my $self = shift;
  my $heap = shift;

  # Current Patient's data
  my $patient_data = $self->{ 'data' }->{ 'fields' }->{ 'patient' };

  # Retrieve patient's final diagnoses
  my $final_diagnosis = IBEX::FinalDiagnosis->new(
    'org' => { site => $patient_data->{ 'site' } },
    'pat' => { ibex => $patient_data->{ 'ibex' } }
  );

  # Process each diagnois
  my $diagnoses = $final_diagnosis->get_diagnoses();

  # Primary diagnosis
  my $primaries = {
    IBEX::FinalDiagnosis::PROFEE   => undef,
    IBEX::FinalDiagnosis::FACILITY => undef,
  };

  # Create arrayref to store diagnosis information
  # The array $self->{'data'}->{'fields'}->{'diagnosis'} is NOT a zero-based array.
  # In other areas of the program, it expects the first item to be at index 1, not 0.
  if ( !exists $self->{ 'data' }->{ 'fields' }->{ 'diagnosis' } ) {
    $self->{ 'data' }->{ 'fields' }->{ 'diagnosis' } = [];
  }

  # Process each diagnosis
  foreach my $diagnosis ( @{ $diagnoses } ) {

    my $values = {
      'name'       => $diagnosis->{ description },
      'losecs'     => $diagnosis->{ losecs },
      'trxdate'    => $diagnosis->{ dx_time },
      'code'       => $diagnosis->{ code }->{ code },
      'name'       => $diagnosis->{ description },
      'code_type'  => $self->get_icd_code_type($diagnosis),
      'identifier' => $diagnosis->{ code }->{ code },
      'type'       => BILL_TYPE->{ $diagnosis->{ 'bill_type' } },
      'priority'   => $self->get_diagnosis_priority($diagnosis),
      'clinician'  => $self->get_clinician($diagnosis),
    };

    # Add DG1 segments (Include diagnosis codes ( icd ): Y )
    if ( $self->{ 'options' }->{ 'icd' }->{ 'val' } eq 'Y' ) {

      # Add $values to diagnosis array for futher processing.
      $values->{ 'setid' } =
        ( scalar @{ $self->{ 'data' }->{ 'fields' }->{ 'diagnosis' } } ) + 1;
      
      # Add DG1 segment to array 	
      push @{ $self->{ 'data' }->{ 'fields' }->{ 'diagnosis' } }, $values;

    }

    # If primary, save diagnosis
    if ( $diagnosis->{ 'type' } eq IBEX::FinalDiagnosis::PRIMARY ) {
      if ( $diagnosis->{ 'bill_type' } eq IBEX::FinalDiagnosis::PROFEE ) {
        $primaries->{ IBEX::FinalDiagnosis::PROFEE } = $values;
      }
      elsif ( $diagnosis->{ 'bill_type' } eq IBEX::FinalDiagnosis::FACILITY ) {
        $primaries->{ IBEX::FinalDiagnosis::FACILITY } = $values;
      }
    }

    # If losecslink is defined
    if ( $diagnosis->{ 'losecslink' } > 0 ) {
      $self->{ 'data' }->{ 'temp' }->{ 'linkedicds' }
        ->{ $diagnosis->{ 'losecslink' } } = $values;
    }

  }

  # Set primary diagnosis
  $self->{ 'data' }->{ 'temp' }->{ 'primary_diagnosis' } =
    $self->get_primary_diagnosis($primaries);

  # Update counters (Include diagnosis codes ( icd ): Y )
  if ( $self->{ 'options' }->{ 'icd' }->{ 'val' } eq 'Y' ) {
    $self->{ 'data' }->{ 'temp' }->{ 'counts' }
      ->{ $self->{ 'options' }->{ 'icdflag' }->{ 'val' } } =
      scalar @{ $diagnoses };
  }

}

#=== FUNCTION =============================================
#         NAME: is_lynx
#  DESCRIPTION: Determines if interface is a lynx/ecode interface
#               based on the option:
#                 Process the data as LYNX ( lynx )
#      RETURNS: 1: Yes undef: No
#   PARAMETERS: $self - current object which contains the
#                 options hashref
#==========================================================
sub is_lynx {
  my $self = shift;

  # If value was already set return property is_lynx value
  if ( exists $self->{ 'is_lynx' } ) {
    return $self->{ 'is_lynx' };
  }

  # Verify option is defined
  if ( exists $self->{ 'options' }->{ 'lynx' } ) {

    # Is a lynx interface
    if ( exists $self->{ 'options' }->{ 'lynx' }->{ 'val' }
      && $self->{ 'options' }->{ 'lynx' }->{ 'val' } eq 'Y' )
    {
      $self->{ 'is_lynx' } = 1;
    }

  }
  else {
    $self->{ 'is_lynx' } = undef;
  }

  # Return result
  return $self->{ 'is_lynx' };
}

#=== FUNCTION =============================================
#         NAME: get_primary_diagnosis
#  DESCRIPTION: Returns the primary diagnosis based on
#               the interface's precedence defined
#               in the constant DIAGONSIS_PRIMARY_ORDER
#      RETURNS: hashref containing primary diagnosis. If
#               no value is found, undef is returned
#   PARAMETERS: $self - current object
#               $primaries - hashref contain list of
#                 primaries
#==========================================================
sub get_primary_diagnosis {
  my $self      = shift;
  my $primaries = shift;

  # Intialize array with default values which is none
  my @order = ();

  # Ecode/Lynx
  if ( $self->is_lynx() ) {
    @order = @{ DIAGONSIS_PRIMARY_ORDER->{ LYNX() } };
  }

  # Walk through primaries sorted by interface's
  # precedence.  If match is found return match
  foreach my $key (@order) {
    if ( defined $primaries->{ $key } ) {
      return $primaries->{ $key };
    }
  }

  # No matching primary
  return undef;
}

#=== FUNCTION =============================================
#         NAME: get_diagnosis_priority
#  DESCRIPTION: Returns the diagnosis priority based on
#               the interface's priority defined
#               in the constant DIAGONSIS_PRIORITIES.  If
#               unable to determine type of interface, the
#               DEFAULT values are used
#      RETURNS: scalar containing match
#   PARAMETERS: $self - current object
#               $diagnosis - diagnosis hashref
#==========================================================
sub get_diagnosis_priority {
  my $self      = shift;
  my $diagnosis = shift;

  my $key = 'DEFAULT';

  # Lynx/Ecode
  if ( $self->is_lynx() ) {
    $key = LYNX();
  }

  return DIAGONSIS_PRIORITIES->{ $key }->{ $diagnosis->{ 'type' } };
}

#=== FUNCTION =============================================
#         NAME: get_icd_code_type
#  DESCRIPTION: Returns interfaces code system name
#      RETURNS: code system name
#   PARAMETERS: $self - current object
#               $diagnosis - diagnosis hashref
#==========================================================
sub get_icd_code_type {
  my $self      = shift;
  my $diagnosis = shift;

  # Verify type is defined
  if ( !exists $diagnosis->{ 'code' }->{ 'type' } ) {
    return '';
  }

  # Verify code system option is defined
  if ( !exists CODE_SYSTEM_OPTIONS->{ $diagnosis->{ 'code' }->{ 'type' } } ) {
    return '';
  }

  # Return options value
  my $key = CODE_SYSTEM_OPTIONS->{ $diagnosis->{ 'code' }->{ 'type' } };
  if ( exists $self->{ 'options' }->{ $key }
    && exists $self->{ 'options' }->{ $key }->{ 'val' } )
  {
    return $self->{ 'options' }->{ $key }->{ 'val' };
  }

  # Return blank if no value is defined
  return '';
}

#=== FUNCTION =============================================
#         NAME: get_clinician
#  DESCRIPTION: Returns the diagnosis clinican
#      RETURNS: code system name
#   PARAMETERS: $self - current object
#               $diagnosis - diagnosis hashref
#==========================================================
sub get_clinician {
  my $self      = shift;
  my $diagnosis = shift;

  if (
    exists $self->{ 'data' }->{ 'doctors' }
    ->{ $diagnosis->{ 'attending' }->{ 'user_id' } } )
  {
    return $self->{ 'data' }->{ 'doctors' }
      ->{ $diagnosis->{ 'attending' }->{ 'user_id' } }->{ name };
  }

  return '';

}

## _get_xmlchart_ibex5l() - Retrieves the current patient's XML chart using ibex5l.ibx
##                        
## parameters 1
##   1. POE heap 
## 
## return: xml filename.  In the event of an error, undef is returned.
##
sub _get_xmlchart_ibex5l {
  my ($self, $heap) = @_;
  
  # Default interface user
  my $user = 1;
  
  # Current patient's ibex
  my $ibex =  $self->{'data'}->{'fields'}->{'patient'}->{'ibex'};
	
  # File paths (ibex root, ibex5l.ibx)
  my $root    =  sprintf ('%s\root', File::Spec->canonpath( $heap->{'paths'}->{ 'local_root' } ) );
  my $ibex5l  =  sprintf ('%s\ibex5l.ibx', $root);
  
  # Verify ibex root exists
  if (! -d $root ) {
    printf STDERR "[%s] Unable to create XML chart file. IBEX root (%s) does not exist.\r\n",
      corelib::errortime(), $root;
    return;	
  }
   
  # Verify ibex5l exists
  if (! -e $ibex5l ) {
    printf STDERR "[%s] Unable to create XML chart file. ibex5l.ibx (%s) does not exist.\r\n",
      corelib::errortime(), $ibex5l;
    return;
  }
  
  # Create temp filename
  my $temporary_directory = File::Spec->canonpath($heap->{ 'paths' }->{ 'tempfiles' } );
  if (! -d $temporary_directory ) {
    printf STDERR "[%s] Unable to create XML chart file. Temporary directory (%s) does not exist.\r\n",
      corelib::errortime(), $temporary_directory;
    return;	
  }
  my $filename = sprintf ('%s\%s.xml', $temporary_directory, $ibex);
  
  # Create ibex5l parameter string
  # The parameter string is a query string (param1=value1&param2=value2, etc..)
  # p           - ibex number
  my $parameters = sprintf ('p=%s',$ibex);
  
  # Create command
  # perl -I[ibex root] [ibex5l.ibx] [parameters] [ibex root] [user] [output file]
  # Example:
  # perl -Ic:\ibex\root c:\ibex\root\ibex5l.ibx "p=201201010101" c:\ibex\root 1 c:\temp\201201010101_ibex4h.ps
  my $command =  sprintf('%s -I%s %s "%s" %s > %s', $Config{'perlpath'} , $root, $ibex5l, $parameters, $user, $filename);

  # Run command
  if (my $error_code = system($command)) {
    printf STDERR "[%s] Unable to create XML chart file. Command (%s) returned an error code.\r\n",
      corelib::errortime(), $command, $error_code;
    return;
  }
  
  return $filename;
	
}

#=== FUNCTION =============================================
#         NAME: get_option
#  DESCRIPTION: Returns the value for the current
#               interface option.  If it is unable to retrieve
#               the value, it returns undef by default.
#      RETURNS: option value (if defined)
#   PARAMETERS: $option - option name
#                         (PR1Segment, pr1_dos, etc ..)
#==========================================================
sub get_option {
  my ( $self, $option ) = @_;

  # Check if options are defined
  if ( !exists $self->{ 'options' } ) {
    printf STDERR "[%s] Unable to retrieve option '%s'. There are no options defined for this interface.\r\n",
        corelib::errortime(), $option;
    return;
  }

  # Check option is defined
  if ( !exists $self->{ 'options' }->{ $option } ) {
    printf STDERR "[%s] Unable to retrieve option '%s'. The option is not defined.\r\n",
        corelib::errortime(), $option;
    return;
  }

  # Check option has a value
  if ( !exists $self->{ 'options' }->{ $option }->{ 'val' } ) {
    printf STDERR "[%s] Unable to retrieve option '%s'. It has no 'val' tag defined.\r\n",
        corelib::errortime(), $option;
    return;
  }

  # Return option
  return $self->{ 'options' }->{ $option }->{ 'val' };

}

#=== FUNCTION =============================================
#         NAME: get_date_of_service
#  DESCRIPTION: Returns the date of service according to
#               the inteface's configuration.  If no value
#               is found, it returns the default of trxdate
#      RETURNS: scalar - date of service
#   PARAMETERS: $heap - PIE heap
#               $option - interface option name
#                         (ie ft1_dos or pr1_dos)
#               $row - transaction hashref
#==========================================================
sub get_date_of_service {
  my ( $self, $heap, $option, $row ) = @_;

  # Get date of service option and lookup value
  # in current row
  my $date_of_service = $row->{ $self->get_option($option) };

  # If $date_of service is not defined or blank,
  # use default value of trxdate
  if ( !defined $date_of_service || $date_of_service !~ /\S/ ) {
    $date_of_service = $row->{ TRANSACTION_DATE() };
  }

  return $date_of_service;

}

#=== FUNCTION =============================================
#         NAME: get_greet_time
#  DESCRIPTION: Get the patient's greet time.
#      RETURNS: Date of service or undef if no greet time
#               service is found.
#   PARAMETERS: $db - Win32::DBIODBC
#               $site - site number
#               $ibex - patient's ibex number
#==========================================================
sub get_greet_time {
  my ( $self, $site, $ibex ) = @_;

  # Create SQL
  my $sql = sprintf("SELECT trxdate FROM trx WHERE ibex='%s' AND site='%s' AND type='S' AND service='1'",
    $ibex, $site );

  # Get greet time service
  my $results;
  eval { $results = $self->{ 'db' }->exec_sql($sql); };

  # If an error occurs, print message and return undef
  if ($@) {
    printf STDERR ("%s - Unable to get greet time for '%s' at site '%s': %s",
      ( caller() )[3], $ibex, $site, $@
    );
    return;
  }

  # Found greet time service
  if ( scalar($results) > 0 ) {
    return $results->[0]->{ 'trxdate' };
  }

  # No greet time found
  return;
}

1;
