package lynx_outbound_core;

use strict;
use POE;
use Config;
use corelib;
use TPED::DB;
use libcore02;
use base qw(PIE::OUTBOUND);

sub new {
	my $class = shift;
	my ($kernel,$heap,$alias) = (@_[KERNEL,HEAP],$_[KERNEL]->alias_list($_[SESSION]));
	my $paths = $heap->{paths};
	my $self  = {};
	bless( $self, $class );

	eval{
		require "$paths->{'outbound'}BillStatus.pm";
	};

	## Load TouchPoint and PulseCheck Libs
	##
	if ($@) {
		my $now = localtime();
		print STDERR "[$now] Error: require failed $@\r\n";
		$self = undef;
		$kernel->post($alias,'schedule');
	}

	return $self;
}

sub process_message {
	my $self  = shift;
	my ($kernel,$heap,$alias) = (@_[KERNEL,HEAP],$_[KERNEL]->alias_list($_[SESSION]));

	$self->{'db'}         = (defined $heap->{'dbh'} ? $heap->{'dbh'} : TPED::DB->new());
	$self->{'path'}       = $heap->{'path'};
	$self->{'root'}       = $heap->{'paths'}->{'root'};
	$self->{'trace'}      = $heap->{'msgtrace'};
	$self->{'logger'}     = $heap->{'logger'};
	$self->{'options'}    = $heap->{'options'};
	$self->{'msh_site'}   = $heap->{'msh_site'};
	$self->{'message_id'} = $heap->{'message_id'} if ($heap->{'message_id'});

	## all assigned by reference
	##	
	$self->{'data'}     = $heap->{data};
	$self->{'imgttl'}   = $heap->{imgttl};
	$self->{'siteconf'} = $heap->{siteconf};

	## standard queue processing
	##
	$heap->{'data'}->{'results'} = {};
	$heap->{'data'}->{'temp'}->{'currentibex'} = shift(@{$heap->{queuefiles}});

	unless($self->process_billing($heap)) {
		if (scalar(@{$heap->{queuefiles}})) {
			$kernel->post($alias,'process outbound');
		} else {
			if ($self->{trace}->{trace_on}) {
				$self->{trace}->{add}->("Scheduling next run");
			}

			## Patient failed but are there files that still need routing?
			## the $heap->{'data'}->{'files'} hash holds all file information
			## until they are transported and DBUpdates are performed. Once 
			## DBUpdates are performed the files are removed from the hash
			##
			if ( scalar(keys %{$heap->{'data'}->{'files'}}) ) {
				$kernel->post($alias,'route message');
			} else { 	
				$kernel->post($alias,'schedule');
			  }

			## Chart file cleanup in event of failure
			##
			$kernel->post($alias,'remove files',$heap->{queuelist}->{tempdir});
		  }

		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->("FAILED process billing for $heap->{'data'}->{'temp'}->{'currentibex'}");
			$self->{trace}->{add}->("-- END TRACE MESSAGE --");
			$self->{trace}->{write}->((caller(0))[1..3]);
			$heap->{msgtrace}->{reset_trace}->();
		}

		return;
	}

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->("yielding to outbound transform ");
		$self->{trace}->{write}->((caller(0))[1..3]);
	}

	$kernel->post($alias,'transform outbound'); 	
}

sub process_billing {
	my $self = shift;
	my $heap = shift;
	my $now  = localtime();
	my $ibex = $heap->{'data'}->{'temp'}->{'currentibex'};

	my $billtocode = $heap->{'siteconf'}->{'gotecode'};
	$heap->{'data'}->{'temp'}->{'uniqueibex'}->{$ibex} = 'N';

	## reassign siteid to instance id at this point for add_hl7
	## and get message id for log entries
	##
	$heap->{logger}->{siteid} = $heap->{logger}->{instance_id};
	$heap->{'message id'} = $heap->{message_id} = $self->{message_id} = $heap->{logger}->add_hl7('',$heap->{'path'});

	## Tracing is set at this level due to the event loop
	##
	if ($heap->{msgtrace}->{trace_on}) {
		if (! $heap->{trace_object}->set_tracefile($heap)) {
			$self->{trace}->{trace_on}    = 0;
			$heap->{msgtrace}->{trace_on} = 0;
			print STDERR "[$now] Unable to set tracefile for $self->{message_id}\r\n";
		} else { 
			$self->{trace} = $heap->{'msgtrace'};
			$self->{trace}->{trace_on} = 1;
			$self->{logger}->{msgtrace}->{trace_on} = 1;
			$self->{trace}->{add}->("** START OUTBOUND MESSAGE TRACE *");
		  }
	}

	if ( length($ibex) != 14 ) {
		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->("Error process billing failed for ibex $ibex in $heap->{'path'} incorrect length");
			$self->{trace}->{write}->((caller(0))[1..3]);
		}

		print STDERR "[$now] Error billing process failed for ibex $ibex in $heap->{'path'} incorrect length\r\n";
		return 0;
	}

	my $outfile    = $heap->{queuelist}->{queue}."\\\\".$ibex;
	my $ubs_object = BillStatus->new($heap);

	if (! ref($ubs_object)) {
		print STDERR "[$now] Error billing process failed for ibex $ibex incorrect length\r\n";
		return 0;
	}

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->("process billing sub routine start\n\t\tOutfile: $outfile");
	}

	## send only charts signed by the attending
	## attempt to get the patient data from hst
	##

	$self->{'data'}->{'temp'}->{'wherefound'} = 'hst';
	my $results = $self->get_patientdata($ibex);

	if($results->[0]->{ibex} eq '') {
		## attempt to get the patient data from pat
		$self->{'data'}->{'temp'}->{'wherefound'} = 'pat';
		$results = $self->get_patientdata($ibex);
	}

	my $patdata = $results->[0];

	$heap->{'data'}->{'temp'}->{'results'}->{$ibex} = $results->[0];

	## unlink if no site or inactivated patient
	##
	if ($patdata->{'site'} < 1) {
		my ($error_code, $error_message);
		if($patdata->{'site'}) {
			$error_code = 'PE_64';
			$error_message = "patient $ibex is inactivated ($heap->{path})";
		}
		else {
			$error_code = 'PE_31';
			$error_message = "patient $ibex site is not defined ($heap->{path})";
		}
		printf STDERR "[%s] Error: %s\r\n", $now, $error_message;
		$self->{logger}->add_info($self->{message_id},$error_code);
		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->($error_message);
		}
		corelib::remove_file($outfile);
		
		return 0;
	}

	## unlink if invalid bill site
	## 
	if(! $heap->{'data'}->{'bilsites'}->{$patdata->{'site'}} ) {
		my $error_message = sprintf "patient %s has invalid billing site '%d'", $ibex, $patdata->{'site'};
		printf STDERR "[%s] Error: %s\r\n", $now, $error_message;
		$self->{logger}->add_info($self->{message_id},'PE_31');
		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->($error_message);
		}		
		corelib::remove_file($outfile);
		
		return 0;
	}
	
	$heap->{'siteconf'} = $self->{'siteconf'} = $heap->{'siteconfall'}->{$patdata->{'site'}};

	## add all the patient data to the fields hash
	##
	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{add}->('move patdata hash to fields');
	}

	## creates patient data hash
	##
	foreach my $key (keys %{$patdata} ) {	  
		$self->{'data'}->{'fields'}->{'patient'}->{$key} = $patdata->{$key};
		if ($self->{trace}->{trace_on}) {
 			$self->{trace}->{add}->(
  				"\t".'KEY: '. $key .'  VALUE: '.$patdata->{$key}
  			);
		}      	
	}
	if ($self->{'data'}->{'doctors'}->{$patdata->{'doctor'}}) {
		$self->{'data'}->{'fields'}->{'patient'}->{'doctoriginfo'} = {
					'doctor'   => $patdata->{'doctor'},
					'resident' => $patdata->{'resident'}
		};
		$self->{'data'}->{'fields'}->{'patient'}->{'erdoctor'} = $self->{'data'}->{'doctors'}->{$patdata->{'doctor'}}->{'name'} || '';
	}	
	$self->{'data'}->{'namedis'} = $patdata->{'lname'}.', '.$patdata->{'fname'};
 	$self->{'data'}->{'fields'}->{'patient'}->{'homephone'} = $patdata->{'phone'};
	## if the acctnum is not defined
	## if the patient is not in the queue (daylog) and remove from queue > 0
	## add patient to the queue if not there
	##
	if ($patdata->{'acctnum'} le ' ') {
		$self->{logger}->add_info($self->{message_id},'PE_40');
		#  if the patient is not in the queue 
		#  patient was seleced because of daylog and the remove from queue > 0
		#  add patient to the queue       
		if (! -e $outfile) {
			if( $self->{options}->{'daylog'}->{'val'} eq 'Y' && 
			    $self->{options}->{'acctnumqueue'}->{'val'}) {
				if (! open(FO, ">$outfile")) {
					print STDERR "[$now] Error: failed to create $outfile $!\r\n";
				} else {
					print FO " ";
					close FO;
				  }  	
				$ubs_object->update_billstatus($heap,'NOR',$patdata->{'ibex'},$patdata->{'site'},$billtocode,$patdata->{'acctnum'});                   	
				$self->{logger}->add_info($self->{message_id},'PM_21',"$outfile");        		
			}
		} else {
			## check to remove from queue
			## this would be like a bil1, bil2 ..
			##
			my $num     = substr($heap->{'path'},3,1);
			my $diff    = 0;
			my $datenow = corelib::timestamp();
			unless(open(FL, $outfile)) {
				print STDERR "[$now] Error: failed to open $outfile $!\r\n";
				return 0;
			}
	
			my $prog = <FL>;
			close(FL);

			my $lastmodified_time = (stat("$outfile"))[9] || corelib::timestamp();

			if ($num ne '') {
				($lastmodified_time,undef) = split(/:/,$prog,2);
   			}

			$diff = $datenow - $lastmodified_time;
                			
			if($diff > $self->{options}->{'acctnumqueue'}->{'val'} && -e $outfile){
				corelib::remove_file($outfile);
			}
		  }

		return 0;
	}

	$heap->{'data'}->{'results'}->{$ibex} = $patdata;

	## creates 2 hash key/values 
	## $self->{'data'}->{'temp'}->{'sitefileformat1'}
	## $self->{'data'}->{'temp'}->{'patientfileformat1'}
	##
	$self->build_filenames();

	## creates $self->{'data'}->{'fields'}->{'insurance'} hash
	##
	if ( $self->{options}->{'gotins'}->{'val'} eq 'Y') {
		$self->get_insurancedata();
	}

	## update PCP defined in the database
	## 	
	$self->get_pcp_doctors();  
	  	
	## get doctor/resident signature information 
	## self->{dsigntime,dsigndate,rsigntime,rsigndate} 
	##
	$self->get_signaturetimes(); 
    
	## new signature lookup
	##
	if ($self->{options}->{'requireanysig'}->{'val'} eq 'Y') {
		$heap->{data}->{'temp'}->{sigaud} = $self->build_sigauditlist();
	}

	## process missing signatures to generate HL7 message file for non HL7 output
	## outfmt is for chart print -- 
	## Chgs do not send charts !!!  do not get signature option ??!!??
	## Also at format layer
	##	
	if ( $self->{'options'}->{'requireanysig'}->{'val'} eq 'Y' && 
	     $self->{'options'}->{'outfmt'}->{'val'} ne 'text') {
		my $outfle = $self->{'data'}->{'temp'}->{'sitefileformat1'};
		if ($self->{'options'}->{'onechartfile'}->{'val'} ne 'Y') {
			$outfile = $self->{'data'}->{'temp'}->{'patientfileformat1'};
		}

		$self->{'data'}->{'temp'}->{'outfile'} = $outfile;

		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->("OUTFILE = $outfile");
		}
	}

	if ( $self->{'options'}->{'flowsht'}->{'val'} eq 'Y' || 
	     $self->{'options'}->{'inst'}->{'val'} eq 'Y'    || 
	     $self->{'options'}->{'patdocs'}->{'val'} eq 'Y' || 
	     $self->{'options'}->{'forms'}->{'val'} eq 'Y'   || 
	     $self->{'options'}->{'sndimg'}->{'val'} eq 'Y') {
		return 0 unless($self->get_xmlchart($heap));		    	
	}

	if($self->{options}->{'charts'}->{'val'} eq 'Y'){
		$self->get_chart($heap);
	}

	if ($self->{'options'}->{'icd'}->{'val'} eq 'Y' || 
	    $self->{'options'}->{'cpt'}->{'val'} eq 'Y' || 		
	    $self->{'options'}->{'sendsvc'}->{'val'} eq 'Y' || 
	    $self->{'options'}->{'gotins'}->{'val'} eq 'Y') {
		$self->get_msh($heap);

		# Populate primary diagnosis
		# Populate DG1 segments (Include diagnosis codes ( icd ): Y)
		$self->get_icdcodes($heap);

		if($self->{'options'}->{'cpt'}->{'val'} eq 'Y' ) {
			$self->get_cptcodes($heap);
		}

		if($self->{'options'}->{'sendsvc'}->{'val'} eq 'Y' ) {
			$self->get_svccodes($heap);
		}
	}

	## Applies to ecode only used for
	## getting epoint calculater data
	##
	$self->get_lynxpat($heap) if ($billtocode ne 'N');

	if ($self->{trace}->{trace_on}) {
		$self->{trace}->{write}->((caller(0))[1..3]);
	}
	return 1;
}

1;
