package bil_format;

use strict;
use corelib;
use TPED::DB;
use outbound::PrintFormat;
use outbound::BillStatus;
use base qw(PrintFormat BillStatus);

sub new {
	my $class = shift;
	my $heap  = shift;
	my $self = {};
	bless($self,$class);

	(ref $self && $self->_init($heap)) ? $self : undef;
}

sub _init {
	my $self = shift;
	my $heap = shift;
	## Initialize object
	##
	for my $key (qw(data msgtrace logger options mshsite siteconf queuelist)) {
		$self->{$key} = $heap->{$key};
	}
	
	return 1;
}

sub process_message {
	my $self = shift;
	my $heap = shift;
	my $ibex = shift;
	my $now  = localtime();

	my ($sendresult,$sendmsg,%results);

	my $outfile = $heap->{queuelist}->{queue}.$IBEX::DIR.$ibex;
	my $patdata = $heap->{'data'}->{'fields'}->{'patient'};
	my $message = $heap->{'data'}->{'fields'}->{'message'};

	my $billtocode;
	my $ubs_obj;

	if (exists $heap->{'options'}->{'lynx'}) {
	  $billtocode = $heap->{'siteconf'}->{'gotecode'};         
	  $ubs_obj    = BillStatus->new($heap);
	}

	## hl7_signlog
	##
	if ( $self->{'options'}->{'requireanysig'}->{'val'} eq 'Y' && 
	     $self->{'options'}->{'outfmt'}->{'val'} ne 'text') {
		eval{
			require "$heap->{'paths'}->{'output'}\\hl7_signlog.pm";
		};

		if ($@) {
			print STDERR "[$now] Error require failed for hl7_signlog.pm\r\n";
			$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});
			return 0;
		}

		my $signlog_handle = hl7_signlog->new($heap);
		$signlog_handle->print_message($heap);
		$heap->{logger}->add_info($self->{message_id},'PE_65');

		if (exists $heap->{'options'}->{'lynx'}) {
			$ubs_obj->update_billstatus($heap,'NOS',$patdata->{'ibex'},$patdata->{'site'},$billtocode,$patdata->{'acctnum'});
		}
	}

	if (exists $heap->{'data'}->{'temp'}->{'patdocs'} &&
	    $heap->{'data'}->{'temp'}->{'patdocs'}) {
		$self->print_patdocs($heap);		    	
	}

	if($self->{options}->{'charts'}->{'val'} eq 'Y'){ 
		$results{'chart'} = $self->process_chart($heap);			
	}
	
	## need to move to format
	##
	if ($self->{'options'}->{'icd'}->{'val'} eq 'Y' || 
	    $self->{'options'}->{'cpt'}->{'val'} eq 'Y' || 		
	    $self->{'options'}->{'sendsvc'}->{'val'} eq 'Y' || 
	    $self->{'options'}->{'gotins'}->{'val'} eq 'Y' || 
	    $self->{'options'}->{'icdlist'}->{'val'} eq 'Y') {
			($results{'bill'},$sendmsg) = $self->set_file_format($heap);
			my $chargefile    = $self->{'options'}->{'chgoutfmt'}->{'val'}.'_charge';
			my $charge_module = $chargefile;
			
			eval {
				require "$heap->{'paths'}->{'output'}$charge_module.pm";
			};
			if ($@) {
				my $now = localtime();
				print STDERR "[$now] Error $charge_module module failed $@\r\n";
				$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});
				return 0;
			}

			my $charge_handle = $charge_module->new($heap);
			(undef,$sendmsg)  = $charge_handle->print_message($heap);

			$sendresult = 'Y';
			if( $self->{'options'}->{'protocol'}->{'val'} ne 'SOCKET'  &&
				$self->{'options'}->{'onecodefile'}->{'val'} eq 'Y'){
				$sendresult='P';
			}

			if ($self->{trace}->{trace_on}) {
				$self->{trace}->{add}->("FORMAT LAYER END OF DOOBXBILL and CHARGE-- ");
			}
	}

	## getimages will create a ps file from scaned images 
	##
	if ($self->{options}->{'sndimg'}->{'val'} eq 'Y'){ 
		if ($self->{options}->{'imageformat'}->{'val'} eq 'PDF' || 
		    $self->{options}->{'imageformat'}->{'val'} eq 'PS' || 
		    $self->{options}->{'imageformat'}->{'val'} eq 'JPG' ) {
			$self->process_images($heap->{paths}->{root}); 
		}	
	}

	$self->{'data'}->{'temp'}->{'uniqueibex'}->{$ibex} = $results{$self->{options}->{'unqueuetype'}->{'val'}};

	if ($self->{trace}->{trace_on}) {	
		$self->{trace}->{add}->("send ibxnum $self->{'data'}->{'temp'}->{'uniqueibex'}->{$ibex}");
	}
		
	if ($self->{options}->{'protocol'}->{'val'} ne 'SOCKET' &&
	    $self->{options}->{'sentlog'}->{'val'} eq 'Y') {
		$self->build_logs('SENTLOG.txt');
		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->("build sentlog");
		}
	}

	if ($self->{options}->{'billstatus'}->{'val'} eq 'Y') { 
		eval { my $results = $heap->{'dbh'}->exec_sql(
        		"UPDATE $self->{'data'}->{'temp'}->{'wherefound'} ".
        		"SET bilstatus = 'Y' ".
        		"WHERE ibex = '$ibex'");
        	};
		print STDERR (caller(0))[3]." - $@\r\n" if ($@);

		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->("updated $self->{'data'}->{'temp'}->{'wherefound'} bilstatus for: $ibex");
  	  	}         		    		
	}
	    
	my %other_data = (
		'message_type'    => $message->{'type'},
		'message_event'   => $message->{'event'},
	);

	$heap->{logger}->update_hl7($heap->{message_id}, $heap->{'path'}, \%other_data );

     	    
	if ($sendmsg) {
		if ($self->{trace}->{trace_on}) {
			$self->{trace}->{add}->("sendmsg value: $sendmsg");
		} 
		$self->{logger}->add_info($heap->{message_id},'PM_3', $sendmsg );    	  	
	} else {
		if (exists $heap->{'options'}->{'lynx'}) {
			$ubs_obj->update_billstatus($heap,'OTH',$patdata->{'ibex'},$patdata->{'site'},$billtocode,$patdata->{'acctnum'});  	    	
		}

		$heap->{logger}->add_info($heap->{message_id},'PM_2');
	  }
  	    
	## need to unlink always -- need to send file to sourcequeue first.
	## unqueue the patient if interface runs in real time #######
	##
	if (-e $outfile) {
		corelib::remove_file($outfile); 
	}

	$self->{trace}->{write}->((caller(0))[1..3]) if ($self->{trace}->{trace_on});

	return (-e $outfile ? 0 : 1);
}

1;
